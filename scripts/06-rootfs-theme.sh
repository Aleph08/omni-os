#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni Paper theme assets..."

mkdir -p /usr/share/backgrounds/omni
mkdir -p /etc/lightdm/lightdm.conf.d
mkdir -p /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml
mkdir -p /home/prime/.config/xfce4/xfconf/xfce-perchannel-xml

echo "[*] Installing wallpaper if present..."
if [ -f /opt/omni-theme/wallpapers/omni-paper.png ]; then
    cp /opt/omni-theme/wallpapers/omni-paper.png /usr/share/backgrounds/omni/omni-paper.png
fi

echo "[*] Configuring LightDM greeter..."
cat > /etc/lightdm/lightdm.conf.d/60-omni-theme.conf <<'EOF'
[Seat:*]
greeter-hide-users=true
greeter-show-manual-login=true
allow-guest=false
greeter-setup-script=/usr/local/bin/omni-lightdm-setup
EOF

cat > /usr/local/bin/omni-lightdm-setup <<'EOF'
#!/usr/bin/env bash
xsetroot -solid "#efe9df" || true
EOF

chmod +x /usr/local/bin/omni-lightdm-setup

echo "[*] Applying XFCE desktop config..."
cat > /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>

<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitorVirtual-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="/usr/share/backgrounds/omni/omni-paper.png"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>
    </property>
  </property>
</channel>
EOF

cp /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml \
   /home/prime/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml

chown -R prime:prime /home/prime/.config

echo "[+] Omni Paper theme applied."
