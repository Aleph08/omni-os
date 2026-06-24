#!/usr/bin/env bash
set -e

SUITE="bookworm"
ARCH="i386"
ROOTFS_DIR="$HOME/omni-os/rootfs/${SUITE}-${ARCH}"

if [ ! -d "$ROOTFS_DIR" ]; then
  echo "Rootfs not found: $ROOTFS_DIR"
  exit 1
fi

echo "[*] Mounting pseudo-filesystems into $ROOTFS_DIR..."

sudo mount --bind /dev  "$ROOTFS_DIR/dev"
sudo mount --bind /dev/pts "$ROOTFS_DIR/dev/pts"
sudo mount -t proc proc "$ROOTFS_DIR/proc"
sudo mount -t sysfs sys "$ROOTFS_DIR/sys"
sudo mount -t tmpfs tmp "$ROOTFS_DIR/run"

echo "[+] Entering chroot..."
sudo chroot "$ROOTFS_DIR" /bin/bash

