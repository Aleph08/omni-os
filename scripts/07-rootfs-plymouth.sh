#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

THEME_DIR="/usr/share/plymouth/themes/omni-paper"

echo "[*] Installing Omni Paper Plymouth theme..."

mkdir -p "$THEME_DIR"

if [ ! -f /opt/omni-theme/plymouth/omni-splash.png ]; then
    echo "[!] Missing /opt/omni-theme/plymouth/omni-splash.png"
    echo "    Copy the splash PNG into the rootfs before running this script."
    exit 1
fi

cp /opt/omni-theme/plymouth/omni-splash.png "$THEME_DIR/omni-splash.png"

cat > "$THEME_DIR/omni-paper.plymouth" <<'EOF'
[Plymouth Theme]
Name=Omni Paper
Description=Omni OS paper-style boot splash
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/omni-paper
ScriptFile=/usr/share/plymouth/themes/omni-paper/omni-paper.script
EOF

cat > "$THEME_DIR/omni-paper.script" <<'EOF'
# Omni Paper Plymouth Theme
# Static v0.1 splash: paper background + centered Omni mark.

Window.SetBackgroundTopColor(0.945, 0.925, 0.863);
Window.SetBackgroundBottomColor(0.945, 0.925, 0.863);

logo_image = Image("omni-splash.png");
logo_sprite = Sprite(logo_image);

logo_sprite.SetX(Window.GetWidth() / 2 - logo_image.GetWidth() / 2);
logo_sprite.SetY(Window.GetHeight() / 2 - logo_image.GetHeight() / 2);
logo_sprite.SetZ(100);
EOF

echo "[*] Registering Plymouth theme..."

plymouth-set-default-theme omni-paper || true

if command -v update-initramfs >/dev/null 2>&1; then
    echo "[*] Rebuilding initramfs..."
    plymouth-set-default-theme -R omni-paper
else
    echo "[!] update-initramfs not found; theme installed but initramfs not rebuilt."
fi

echo "[+] Omni Paper Plymouth theme installed."
