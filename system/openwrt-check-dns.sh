#!/bin/bash

# --- Install ---
# Add with crontab -e: * * * * * ash /etc/monitoring/check.sh
# or via luci /cgi-bin/luci/admin/system/crontab
# requires: apk add curl

# --- Configuration ---
DOMAIN="nas-server"
SERVER="10.0.0.100"
LOCKFILE="/tmp/dns_check.lock"

SERVICE_URL='https://mon.nas.jklr.org/api/health'
SERVICE_LOCKFILE="/tmp/service_check.lock"

# Should contain BOT_TOKEN, CHAT_ID
source /etc/monitoring/tg.cred

# --- Functions ---
# Function to send Telegram alerts
send_telegram() {
    local message="$1"
    curl -s -X POST "https://api.telegram.org/bot${BOT_TOKEN}/sendMessage" \
        -d chat_id="${CHAT_ID}" \
        -d text="${message} ${last_log}"
}

# DNS failover to builtin resolver
enable_custom_dns() {
    uci set firewall.cfg103837.enabled='1'
    # uci set dhcp.lan.dhcp_option="6,$SERVER"
    uci commit
    /sbin/reload_config
}
disable_custom_dns() {
    uci set firewall.cfg103837.enabled='0'
    # uci delete dhcp.lan.dhcp_option
    uci commit
    /sbin/reload_config
}

# Function to check DNS resolution
check_dns() {
    # Perform nslookup and suppress output; we only care about the exit code
    last_log=$(nslookup -retry=1 "$DOMAIN" "$SERVER")
    return $?
}

# Function to check full chain of tls, proxy, docker service and db
check_service() {
    # silet, show err, timeout 5s, fail http codes
    last_log=$(curl -sS -m 5 -f "$SERVICE_URL" 2>&1)
    return $?
}

# Main Logic
if check_dns; then
    # If DNS is working and a lockfile exists, it just recovered
    if [[ -f "$LOCKFILE" ]]; then
        send_telegram "✅ RESOLVED: DNS resolution for ${DOMAIN} is back up."
        enable_custom_dns
        rm "$LOCKFILE"
    fi
else
    # If DNS failed and no lockfile exists, this is a new outage
    if [[ ! -f "$LOCKFILE" ]]; then
        send_telegram "🚨 ALERT: DNS resolution for ${DOMAIN} failed!"
        disable_custom_dns
        touch "$LOCKFILE"
    fi
fi


if check_service; then
    if [[ -f "$SERVICE_LOCKFILE" ]]; then
        send_telegram "✅ RESOLVED: Homeserver Service is back up."
        rm "$SERVICE_LOCKFILE"
    fi
else
    if [[ ! -f "$SERVICE_LOCKFILE" ]]; then
        send_telegram "🚨 ALERT: Homeserver Service failed!"
        touch "$SERVICE_LOCKFILE"
    fi
fi
