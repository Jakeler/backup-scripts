echo "Unlocking main storage x2"
cryptsetup open /dev/nvme0n1 luks0
cryptsetup open /dev/nvme1n1 luks1

mount /dev/mapper/luks0 /mnt

#btrfs fi du /mnt
btrfs dev stats /mnt/
btrfs dev usage /mnt
btrfs fi show /mnt


echo "Unlocking archive storage x2"
cryptsetup open /dev/sdb luks-sdb
cryptsetup open /dev/sdc luks-sdc

mount /dev/mapper/luks-sdb /mnt/archive

#btrfs fi du /mnt
btrfs dev stats /mnt/archive
btrfs dev usage /mnt/archive
btrfs fi show /mnt/archive


echo "Setting hdd power management and spin down"
# -B (APM level) >127 does not allow standby, <64 ignores standby time and uses always about 90 secs, 72 is ok for less than 8 mins
# -S (standby time) value * 5 sec: 72 = 6 mins
hdparm -B 72 -S 72 /dev/sdb /dev/sdc
hdparm -y /dev/sdb /dev/sdc


echo "Unlocking deploy keys"
cryptsetup open /mnt/software/backup-scripts/docker/certs/deploy_keys keys
mount /dev/mapper/keys /root/keys


echo "Launching docker services"
systemctl start docker.service
systemctl start telegraf.service
