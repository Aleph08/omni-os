#!/usr/bin/env bash
set -euo pipefail

# Omni Control Center installation pass.
#
# This script:
#   1. installs PyQt5 runtime
#   2. installs Omni Control Center files
#   3. creates /usr/bin/omni-control-center
#   4. creates a desktop launcher
#   5. pins Control Center to the XFCE panel
#   6. cleans apt/build leftovers

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni Control Center..."

export DEBIAN_FRONTEND=noninteractive

SRC_DIR="/opt/omni-control-center-src"
APP_DIR="/usr/share/omni-control-center"

SKEL_CONFIG="/etc/skel/.config"
PRIME_CONFIG="/home/prime/.config"

SKEL_XFCE="$SKEL_CONFIG/xfce4"
PRIME_XFCE="$PRIME_CONFIG/xfce4"

OMNI_EMBLEM_SRC="$SRC_DIR/omni-o-emblem-burgundy.svg"
OMNI_APP_ICON_SRC="$SRC_DIR/app_icon.svg"

OMNI_MENU_ICON="/usr/share/icons/hicolor/scalable/apps/omni-o-emblem.svg"
OMNI_CC_ICON="/usr/share/icons/hicolor/scalable/apps/omni-control-center.svg"

echo "[*] Checking source files..."

for file in main.py omni_control_center.ui omni-o-emblem-burgundy.svg app_icon.svg; do
    if [ ! -f "$SRC_DIR/$file" ]; then
        echo "[!] Missing source file: $SRC_DIR/$file"
        exit 1
    fi
done

echo "[*] Installing PyQt5 runtime..."

apt-get update

apt-get install -y --no-install-recommends \
    python3 \
    python3-pyqt5 \
    desktop-file-utils \
    hicolor-icon-theme

echo "[*] Installing Control Center application files..."

mkdir -p "$APP_DIR"

install -m 0644 "$SRC_DIR/main.py" "$APP_DIR/main.py"
install -m 0644 "$SRC_DIR/omni_control_center.ui" "$APP_DIR/omni_control_center.ui"
install -m 0644 "$SRC_DIR/omni-o-emblem-burgundy.svg" "$APP_DIR/omni-o-emblem-burgundy.svg"
install -m 0644 "$SRC_DIR/app_icon.svg" "$APP_DIR/app_icon.svg"

echo "[*] Creating executable wrapper..."

cat > /usr/bin/omni-control-center <<'EOF'
#!/usr/bin/env bash
exec python3 /usr/share/omni-control-center/main.py "$@"
EOF

chmod 0755 /usr/bin/omni-control-center

echo "[*] Installing icons..."

mkdir -p /usr/share/icons/hicolor/scalable/apps

cp "$OMNI_EMBLEM_SRC" "$OMNI_MENU_ICON"
cp "$OMNI_APP_ICON_SRC" "$OMNI_CC_ICON"

gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true

echo "[*] Creating desktop entry..."

cat > /usr/share/applications/omni-control-center.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Control Center
Comment=View and manage Omni system settings
Exec=omni-control-center
Icon=omni-control-center
Terminal=false
Categories=Settings;System;
StartupNotify=true
EOF

update-desktop-database /usr/share/applications >/dev/null 2>&1 || true

echo "[*] Rebuilding Omni panel with Control Center pinned..."

rm -rf "$SKEL_XFCE/panel"
rm -rf "$PRIME_XFCE/panel"

mkdir -p "$SKEL_XFCE/panel/launcher-2"
mkdir -p "$SKEL_XFCE/panel/launcher-3"
mkdir -p "$SKEL_XFCE/panel/launcher-4"
mkdir -p "$SKEL_XFCE/panel/launcher-5"
mkdir -p "$SKEL_XFCE/panel/launcher-10"

mkdir -p "$PRIME_XFCE/panel/launcher-2"
mkdir -p "$PRIME_XFCE/panel/launcher-3"
mkdir -p "$PRIME_XFCE/panel/launcher-4"
mkdir -p "$PRIME_XFCE/panel/launcher-5"
mkdir -p "$PRIME_XFCE/panel/launcher-10"

mkdir -p "$SKEL_XFCE/xfconf/xfce-perchannel-xml"
mkdir -p "$PRIME_XFCE/xfconf/xfce-perchannel-xml"

cat > "$SKEL_XFCE/panel/launcher-2/terminal.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Terminal
Comment=Open a terminal
Exec=xfce4-terminal
Icon=utilities-terminal
Terminal=false
StartupNotify=true
EOF

cat > "$SKEL_XFCE/panel/launcher-3/files.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Files
Comment=Open the file manager
Exec=thunar
Icon=system-file-manager
Terminal=false
StartupNotify=true
EOF

cat > "$SKEL_XFCE/panel/launcher-4/browser.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Browser
Comment=Open the web browser
Exec=netsurf-gtk
Icon=web-browser
Terminal=false
StartupNotify=true
EOF

cat > "$SKEL_XFCE/panel/launcher-5/control-center.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Control Center
Comment=Open Omni Control Center
Exec=omni-control-center
Icon=omni-control-center
Terminal=false
StartupNotify=true
EOF

cat > "$SKEL_XFCE/panel/launcher-10/session.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Session
Comment=Log out, restart, or shut down
Exec=xfce4-session-logout
Icon=system-shutdown
Terminal=false
StartupNotify=true
EOF

cp "$SKEL_XFCE/panel/launcher-2/terminal.desktop" "$PRIME_XFCE/panel/launcher-2/terminal.desktop"
cp "$SKEL_XFCE/panel/launcher-3/files.desktop" "$PRIME_XFCE/panel/launcher-3/files.desktop"
cp "$SKEL_XFCE/panel/launcher-4/browser.desktop" "$PRIME_XFCE/panel/launcher-4/browser.desktop"
cp "$SKEL_XFCE/panel/launcher-5/control-center.desktop" "$PRIME_XFCE/panel/launcher-5/control-center.desktop"
cp "$SKEL_XFCE/panel/launcher-10/session.desktop" "$PRIME_XFCE/panel/launcher-10/session.desktop"

cat > "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfce4-panel.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>

<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>

  <property name="panels" type="array">
    <value type="int" value="1"/>

    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=6;x=0;y=0"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="length" type="uint" value="100"/>
      <property name="size" type="uint" value="30"/>
      <property name="mode" type="uint" value="0"/>
      <property name="autohide-behavior" type="uint" value="0"/>

      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
        <value type="int" value="10"/>
      </property>
    </property>
  </property>

  <property name="plugins" type="empty">

    <property name="plugin-1" type="string" value="applicationsmenu">
      <property name="show-button-title" type="bool" value="false"/>
      <property name="button-title" type="string" value="Omni"/>
      <property name="button-icon" type="string" value="omni-o-emblem"/>
    </property>

    <property name="plugin-2" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="terminal.desktop"/>
      </property>
    </property>

    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="files.desktop"/>
      </property>
    </property>

    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="browser.desktop"/>
      </property>
    </property>

    <property name="plugin-5" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="control-center.desktop"/>
      </property>
    </property>

    <property name="plugin-6" type="string" value="tasklist">
      <property name="show-handle" type="bool" value="false"/>
      <property name="show-labels" type="bool" value="true"/>
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="show-only-minimized" type="bool" value="false"/>
    </property>

    <property name="plugin-7" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>

    <property name="plugin-8" type="string" value="systray">
      <property name="names-visible" type="array"/>
    </property>

    <property name="plugin-9" type="string" value="clock">
      <property name="digital-format" type="string" value="%a, %H:%M"/>
      <property name="mode" type="uint" value="2"/>
    </property>

    <property name="plugin-10" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="session.desktop"/>
      </property>
    </property>

  </property>
</channel>
EOF

cp "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfce4-panel.xml" \
   "$PRIME_XFCE/xfconf/xfce-perchannel-xml/xfce4-panel.xml"

echo "[*] Keeping Omni panel GTK styling..."

mkdir -p "$SKEL_CONFIG/gtk-3.0"
mkdir -p "$PRIME_CONFIG/gtk-3.0"

cat > "$SKEL_CONFIG/gtk-3.0/gtk.css" <<'EOF'
/* Omni Paper GTK quick identity pass */

#XfcePanelWindow,
.xfce4-panel {
    background-color: #3a352f;
    color: #f1ecdc;
    font-family: Serif;
    font-size: 10pt;
    border-bottom: 2px solid #800020;
}

#XfcePanelWindow button,
.xfce4-panel button {
    background-image: none;
    background-color: transparent;
    color: #f1ecdc;
    border: none;
    border-radius: 0;
    box-shadow: none;
    padding: 0 7px;
    margin: 0 1px;
}

#XfcePanelWindow button:hover,
.xfce4-panel button:hover {
    background-color: #b5532f;
    color: #fbf8ef;
}

#XfcePanelWindow button:checked,
.xfce4-panel button:checked {
    background-color: #800020;
    color: #fbf8ef;
}

#XfcePanelWindow label,
.xfce4-panel label {
    color: #f1ecdc;
}

#XfcePanelWindow menu,
.xfce4-panel menu {
    background-color: #fbf8ef;
    color: #3a352f;
    border: 1px solid #d8cfbd;
}

#XfcePanelWindow menuitem,
.xfce4-panel menuitem {
    color: #3a352f;
}

#XfcePanelWindow menuitem:hover,
.xfce4-panel menuitem:hover {
    background-color: #800020;
    color: #fbf8ef;
}
EOF

cp "$SKEL_CONFIG/gtk-3.0/gtk.css" \
   "$PRIME_CONFIG/gtk-3.0/gtk.css"

echo "[*] Running lightweight validation..."

python3 -m py_compile "$APP_DIR/main.py"

if [ ! -x /usr/bin/omni-control-center ]; then
    echo "[!] Wrapper was not created correctly."
    exit 1
fi

if [ ! -f /usr/share/applications/omni-control-center.desktop ]; then
    echo "[!] Desktop entry was not created correctly."
    exit 1
fi

echo "[*] Cleaning temporary source files and package cache..."

rm -rf "$SRC_DIR"

apt-get autoremove --purge -y
apt-get clean

rm -rf /var/lib/apt/lists/*
rm -rf /tmp/*
rm -rf /var/tmp/*

find /var/log -type f -exec truncate -s 0 {} \; 2>/dev/null || true

echo "[*] Fixing ownership for prime..."

chown -R prime:prime /home/prime/.config

echo "[+] Omni Control Center installed and pinned."
