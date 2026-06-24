#!/usr/bin/env bash
set -euo pipefail

# Omni core applications pass.
#
# This script installs a minimal usable desktop app set:
#   - text editor
#   - image viewer
#   - PDF viewer
#   - archive manager
#   - lightweight browser
#   - screenshot tool
#   - calculator
#   - basic NetworkManager GUI tools
#
# It also sets default applications for common file types.

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni core applications..."

export DEBIAN_FRONTEND=noninteractive

apt-get update

apt-get install -y --no-install-recommends \
    thunar \
    xfce4-terminal \
    mousepad \
    ristretto \
    atril \
    xarchiver \
    thunar-archive-plugin \
    thunar-volman \
    gvfs \
    gvfs-backends \
    gvfs-fuse \
    udisks2 \
    netsurf-gtk \
    ca-certificates \
    xdg-utils \
    desktop-file-utils \
    shared-mime-info \
    network-manager-gnome \
    xfce4-screenshooter \
    galculator

echo "[*] Updating desktop and MIME databases..."

update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
update-mime-database /usr/share/mime >/dev/null 2>&1 || true
gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true

SKEL_CONFIG="/etc/skel/.config"
PRIME_CONFIG="/home/prime/.config"

SKEL_XFCE="$SKEL_CONFIG/xfce4"
PRIME_XFCE="$PRIME_CONFIG/xfce4"

echo "[*] Detecting installed desktop launchers..."

desktop_id() {
    for id in "$@"; do
        if [ -f "/usr/share/applications/$id" ]; then
            echo "$id"
            return 0
        fi
    done

    echo "$1"
}

TEXT_APP="$(desktop_id org.xfce.mousepad.desktop mousepad.desktop)"
IMAGE_APP="$(desktop_id org.xfce.ristretto.desktop ristretto.desktop)"
PDF_APP="$(desktop_id org.mate.Atril.desktop atril.desktop)"
ARCHIVE_APP="$(desktop_id xarchiver.desktop)"
BROWSER_APP="$(desktop_id netsurf-gtk.desktop netsurf.desktop)"
FILE_APP="$(desktop_id thunar.desktop org.xfce.Thunar.desktop)"

echo "[*] Writing default application associations..."

write_mimeapps() {
    local target_dir="$1"

    mkdir -p "$target_dir"

    cat > "$target_dir/mimeapps.list" <<EOF
[Default Applications]
text/plain=$TEXT_APP
text/x-python=$TEXT_APP
text/x-c=$TEXT_APP
text/x-c++=$TEXT_APP
text/x-shellscript=$TEXT_APP
application/json=$TEXT_APP
application/xml=$TEXT_APP

image/png=$IMAGE_APP
image/jpeg=$IMAGE_APP
image/jpg=$IMAGE_APP
image/gif=$IMAGE_APP
image/webp=$IMAGE_APP
image/svg+xml=$IMAGE_APP

application/pdf=$PDF_APP

application/zip=$ARCHIVE_APP
application/x-tar=$ARCHIVE_APP
application/gzip=$ARCHIVE_APP
application/x-gzip=$ARCHIVE_APP
application/x-bzip2=$ARCHIVE_APP
application/x-xz=$ARCHIVE_APP
application/vnd.rar=$ARCHIVE_APP
application/x-7z-compressed=$ARCHIVE_APP

text/html=$BROWSER_APP
application/xhtml+xml=$BROWSER_APP
x-scheme-handler/http=$BROWSER_APP
x-scheme-handler/https=$BROWSER_APP

inode/directory=$FILE_APP
EOF
}

write_mimeapps "$SKEL_CONFIG"
write_mimeapps "$PRIME_CONFIG"

echo "[*] Updating browser launcher if Omni panel exists..."

BROWSER_CMD="netsurf-gtk"

if ! command -v netsurf-gtk >/dev/null 2>&1; then
    BROWSER_CMD="x-www-browser"
fi

write_browser_launcher() {
    local launcher_dir="$1"

    mkdir -p "$launcher_dir"

    cat > "$launcher_dir/browser.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Browser
Comment=Open the web browser
Exec=$BROWSER_CMD
Icon=web-browser
Terminal=false
StartupNotify=true
EOF
}

write_browser_launcher "$SKEL_XFCE/panel/launcher-4"
write_browser_launcher "$PRIME_XFCE/panel/launcher-4"

echo "[*] Setting browser alternatives when possible..."

if [ -x /usr/bin/netsurf-gtk ]; then
    update-alternatives --set x-www-browser /usr/bin/netsurf-gtk >/dev/null 2>&1 || true
    update-alternatives --set www-browser /usr/bin/netsurf-gtk >/dev/null 2>&1 || true
fi

echo "[*] Cleaning package cache and temporary build leftovers..."

apt-get autoremove --purge -y
apt-get clean

rm -rf /var/lib/apt/lists/*
rm -rf /tmp/*
rm -rf /var/tmp/*

find /var/log -type f -exec truncate -s 0 {} \; 2>/dev/null || true

echo "[*] Fixing ownership for prime..."

chown -R prime:prime /home/prime/.config

echo "[+] Omni core applications installed."
