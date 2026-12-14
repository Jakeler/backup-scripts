# request_key() only searches the session keyring; link root's user keyring
# into it so systemd-cryptsetup can see the cached passphrase when run via sudo
# (pam_keyinit only does this for real logins)
keyctl link @u @s

echo "Unlocking main storage x2"
# password-cache=yes: type the passphrase once per group; the second volume
# of the pair is then unlocked from the kernel keyring
systemd-cryptsetup attach luks0 /dev/nvme0n1 - password-cache=yes
systemd-cryptsetup attach luks1 /dev/nvme1n1 - password-cache=yes

mount /dev/mapper/luks0 /mnt

#btrfs fi du /mnt
btrfs dev stats /mnt/
btrfs dev usage /mnt
btrfs fi show /mnt


echo "Unlocking archive storage x2"
systemd-cryptsetup attach luks-sdb /dev/sdb - password-cache=yes
systemd-cryptsetup attach luks-sdc /dev/sdc - password-cache=yes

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
systemd-cryptsetup attach keys /mnt/software/backup-scripts/docker/certs/deploy_keys - password-cache=no
mount /dev/mapper/keys /root/keys


echo "Launching docker services"
systemctl start docker.service
systemctl start telegraf.service
