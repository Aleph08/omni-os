#!/usr/bin/env bash
#find bash from the env
set -euo pipefail

# Omni XFCE desktop identity pass.
#
# This script is meant to be run INSIDE the Omni chroot as root.
#
# It installs:
#   1. Omni wallpaper into /usr/share/backgrounds/omni
#   2. LightDM greeter background config
#   3. XFCE desktop wallpaper config
#   4. XFCE desktop icon hiding
#   5. XFCE terminal dark Omni Paper colors
#   6. Basic GTK/XFCE font defaults
#
# It writes both:
#   /etc/skel       -> defaults for future users
#   /home/prime    -> current live user

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni XFCE desktop defaults..."

WALLPAPER_SRC="/opt/omni-theme/wallpapers/omni-paper-wallpaper-1440x900.png"
WALLPAPER_DST="/usr/share/backgrounds/omni/omni-paper-wallpaper.png"

SKEL_XFCE="/etc/skel/.config/xfce4"
PRIME_XFCE="/home/prime/.config/xfce4"

echo "[*] Creating config directories..."

mkdir -p /usr/share/backgrounds/omni

mkdir -p "$SKEL_XFCE/xfconf/xfce-perchannel-xml"
mkdir -p "$PRIME_XFCE/xfconf/xfce-perchannel-xml"

mkdir -p "$SKEL_XFCE/terminal"
mkdir -p "$PRIME_XFCE/terminal"

echo "[*] Installing wallpaper..."

if [ -f "$WALLPAPER_SRC" ]; then
    cp "$WALLPAPER_SRC" "$WALLPAPER_DST"
else
    echo "[!] Missing wallpaper: $WALLPAPER_SRC"
    exit 1
fi

echo "[*] Configuring LightDM greeter background..."

mkdir -p /etc/lightdm

cat > /etc/lightdm/lightdm-gtk-greeter.conf <<EOF
[greeter]
background=$WALLPAPER_DST
theme-name=Adwaita
icon-theme-name=gnome
font-name=Serif Regular 10
xft-antialias=true
hide-user-image=true
indicators=~host;~spacer;~clock;~spacer;~session;~language;~a11y;~power
clock-format=%a, %H:%M
EOF

echo "[*] Writing XFCE desktop wallpaper config..."

# value 5 image style: scaled/zoomed
# XFCE stores wallpaper settings per monitor name.
# QEMU commonly uses Virtual-1.
# Older laptops commonly use LVDS-1 or LVDS1.
# Newer laptops commonly use eDP-1 or eDP1.
cat > "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfce4-desktop.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>

<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">

      <property name="monitorVirtual-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorVirtual1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorLVDS-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorLVDS1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitoreDP-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitoreDP1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorVGA-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorVGA1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorHDMI-1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

      <property name="monitorHDMI1" type="empty">
        <property name="workspace0" type="empty">
          <property name="last-image" type="string" value="$WALLPAPER_DST"/>
          <property name="image-style" type="int" value="5"/>
        </property>
      </property>

    </property>
  </property>

  <property name="desktop-icons" type="empty">
    <!-- Hide desktop icons -->
    <property name="style" type="int" value="0"/>
  </property>
</channel>
EOF

cp "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfce4-desktop.xml" \
   "$PRIME_XFCE/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"

echo "[*] Writing basic GTK/XFCE font settings..."

cat > "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>

<channel name="xsettings" version="1.0">
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="Serif Regular 10"/>
    <property name="MonospaceFontName" type="string" value="Monospace Regular 10"/>
  </property>
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Adwaita"/>
    <property name="IconThemeName" type="string" value="gnome"/>
  </property>
</channel>
EOF

cp "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xsettings.xml" \
   "$PRIME_XFCE/xfconf/xfce-perchannel-xml/xsettings.xml"

echo "[*] Writing XFWM4 window manager settings..."

cat > "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>

<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="title_font" type="string" value="Serif Bold 10"/>
    <property name="theme" type="string" value="Default"/>
# compositing is needed for transparent bgs, window effects...
    <property name="use_compositing" type="bool" value="true"/>
  </property>
</channel>
EOF

cp "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfwm4.xml" \
   "$PRIME_XFCE/xfconf/xfce-perchannel-xml/xfwm4.xml"

echo "[*] Writing XFCE terminal Omni Paper theme..."

cat > "$SKEL_XFCE/terminal/terminalrc" <<'EOF'
[Configuration]
FontName=Monospace Regular 10
FontUseSystem=FALSE

MiscAlwaysShowTabs=FALSE
MiscBell=FALSE
MiscBordersDefault=TRUE
MiscCursorBlinks=FALSE
MiscCursorShape=TERMINAL_CURSOR_SHAPE_BLOCK
MiscDefaultGeometry=90x28
MiscMenubarDefault=TRUE
MiscToolbarDefault=FALSE
ScrollingBar=TERMINAL_SCROLLBAR_RIGHT

BackgroundMode=TERMINAL_BACKGROUND_TRANSPARENT
BackgroundDarkness=0.80

ColorForeground=#f1ecdc
ColorBackground=#302c27
ColorCursor=#b5532f
ColorCursorUseDefault=FALSE

ColorSelectionBackground=#800020
ColorSelectionForeground=#f1ecdc
ColorSelectionUseDefault=FALSE

ColorBold=#fbf8ef
ColorBoldUseDefault=FALSE

ColorPalette=#302c27;#800020;#66755d;#b5532f;#6f675d;#a8472a;#c7bba6;#f1ecdc;#6f675d;#a8472a;#7d8b72;#d06a3a;#8a8177;#b5532f;#d8cfbd;#fbf8ef
EOF

cp /etc/skel/.config/xfce4/terminal/terminalrc \
   /home/prime/.config/xfce4/terminal/terminalrc
echo "[*] Fixing ownership for prime..."

chown -R prime:prime /home/prime/.config

echo "[+] Omni XFCE desktop defaults installed."
