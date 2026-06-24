#!/usr/bin/env bash
set -e #If any command fails, the script stops immediately. Prevents “half-built OS” mess

# === Settings ===
SUITE="bookworm"            # Debian stable (12)
ARCH="i386"                 # 32-bit
MIRROR="http://deb.debian.org/debian" #pkg src
ROOTFS_DIR="$HOME/omni-os/rootfs/${SUITE}-${ARCH}" #output folder

echo "[*] Creating rootfs at: $ROOTFS_DIR"
mkdir -p "$ROOTFS_DIR"

# === Run debootstrap === Prints the target and creates the directory (safe even if it exists).
sudo debootstrap \
  --arch="$ARCH" \
  "$SUITE" \
  "$ROOTFS_DIR" \
  "$MIRROR"

echo "[+] Rootfs created successfully."
