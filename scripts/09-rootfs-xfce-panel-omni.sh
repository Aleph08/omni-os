#!/usr/bin/env bash
set -euo pipefail

# Omni XFCE panel identity pass.
#
# This script replaces the default XFCE panel/dock layout with:
#   - one clean top panel
#   - Omni O emblem as the Applications/start button
#   - simple launchers
#   - task list
#   - tray, clock, one session button
#
# It writes both:
#   /etc/skel      -> defaults for future users
#   /home/prime   -> current live user

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni panel defaults..."

ICON_SRC="/opt/omni-theme/logo/omni-o-emblem-burgundy.svg"
ICON_DST="/usr/share/icons/hicolor/scalable/apps/omni-o-emblem.svg"

SKEL_CONFIG="/etc/skel/.config"
PRIME_CONFIG="/home/prime/.config"

SKEL_XFCE="$SKEL_CONFIG/xfce4"
PRIME_XFCE="$PRIME_CONFIG/xfce4"

echo "[*] Installing Omni O emblem icon..."

if [ ! -f "$ICON_SRC" ]; then
    echo "[!] Missing Omni emblem: $ICON_SRC"
    exit 1
fi

mkdir -p /usr/share/icons/hicolor/scalable/apps
cp "$ICON_SRC" "$ICON_DST"

gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true

echo "[*] Resetting old XFCE panel launcher config..."

rm -rf "$SKEL_XFCE/panel"
rm -rf "$PRIME_XFCE/panel"

mkdir -p "$SKEL_XFCE/panel/launcher-2"
mkdir -p "$SKEL_XFCE/panel/launcher-3"
mkdir -p "$SKEL_XFCE/panel/launcher-4"
mkdir -p "$SKEL_XFCE/panel/launcher-9"

mkdir -p "$PRIME_XFCE/panel/launcher-2"
mkdir -p "$PRIME_XFCE/panel/launcher-3"
mkdir -p "$PRIME_XFCE/panel/launcher-4"
mkdir -p "$PRIME_XFCE/panel/launcher-9"

mkdir -p "$SKEL_XFCE/xfconf/xfce-perchannel-xml"
mkdir -p "$PRIME_XFCE/xfconf/xfce-perchannel-xml"

echo "[*] Writing launcher desktop files..."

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
Exec=exo-open --launch WebBrowser
Icon=web-browser
Terminal=false
StartupNotify=true
EOF

cat > "$SKEL_XFCE/panel/launcher-9/session.desktop" <<'EOF'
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
cp "$SKEL_XFCE/panel/launcher-9/session.desktop" "$PRIME_XFCE/panel/launcher-9/session.desktop"

echo "[*] Writing Omni XFCE panel layout..."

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

    <property name="plugin-5" type="string" value="tasklist">
      <property name="show-handle" type="bool" value="false"/>
      <property name="show-labels" type="bool" value="true"/>
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="show-only-minimized" type="bool" value="false"/>
    </property>

    <property name="plugin-6" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>

    <property name="plugin-7" type="string" value="systray">
      <property name="names-visible" type="array"/>
    </property>

    <property name="plugin-8" type="string" value="clock">
      <property name="digital-format" type="string" value="%a, %H:%M"/>
      <property name="mode" type="uint" value="2"/>
    </property>

    <property name="plugin-9" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="session.desktop"/>
      </property>
    </property>

  </property>
</channel>
EOF

cp "$SKEL_XFCE/xfconf/xfce-perchannel-xml/xfce4-panel.xml" \
   "$PRIME_XFCE/xfconf/xfce-perchannel-xml/xfce4-panel.xml"

echo "[*] Writing Omni panel GTK styling..."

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

echo "[*] Fixing ownership for prime..."

chown -R prime:prime /home/prime/.config

echo "[+] Omni XFCE panel defaults installed."
