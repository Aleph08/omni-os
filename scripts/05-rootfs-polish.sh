#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Applying Omni installed-system polish..."

echo "[*] Installing desktop support service for LightDM..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y accountsservice

echo "[*] Removing obvious X11 demo/documentation packages..."
apt-get purge -y x11-apps xorg-docs-core || true
apt-get autoremove -y

echo "[*] Configuring LightDM greeter..."
mkdir -p /etc/lightdm/lightdm.conf.d

cat > /etc/lightdm/lightdm.conf.d/50-omni-greeter.conf <<'EOF'
[Seat:*]
greeter-hide-users=true
greeter-show-manual-login=true
allow-guest=false
EOF

echo "[*] Ensuring LightDM data directory exists..."
mkdir -p /var/lib/lightdm/data
chown -R lightdm:lightdm /var/lib/lightdm
chmod 755 /var/lib/lightdm
chmod 700 /var/lib/lightdm/data

echo "[*] Disabling surprise APT background timers..."
systemctl disable apt-daily.timer apt-daily-upgrade.timer 2>/dev/null || true

echo "[*] Removing temporary Omni source copy from runtime image..."
rm -rf /opt/omni-src

echo "[*] Cleaning APT cache and package lists..."
apt-get clean
rm -rf /var/lib/apt/lists/*
mkdir -p /var/lib/apt/lists/partial

echo "[+] Omni rootfs polish complete."
