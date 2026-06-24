#!/usr/bin/env bash
set -e

SUITE="bookworm"
ARCH="i386"
ROOTFS_DIR="$HOME/omni-os/rootfs/${SUITE}-${ARCH}"

echo "[*] Unmounting pseudo-filesystems from $ROOTFS_DIR..."

sudo umount -lf "$ROOTFS_DIR/run" || true
sudo umount -lf "$ROOTFS_DIR/sys" || true
sudo umount -lf "$ROOTFS_DIR/proc" || true
sudo umount -lf "$ROOTFS_DIR/dev/pts" || true
sudo umount -lf "$ROOTFS_DIR/dev" || true

echo "[+] Unmounted"
