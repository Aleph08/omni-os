#!/usr/bin/env bash
set -euo pipefail

# Omni OS - ISO Builder (BIOS/GRUB i386-pc)
# This "freezes" the current ./iso/ directory into a bootable .iso file.
# IMPORTANT: If you change anything inside ./iso (kernel, initrd, squashfs, grub.cfg),
#            you MUST rebuild the ISO again for QEMU/USB to see the changes.

ISO_DIR="iso"
OUT_DIR="build"
OUT_ISO="${OUT_DIR}/omni-live.iso"
ROOTFS="rootfs/bookworm-i386"
KERNEL_VERSION="6.1.0-42-686-pae"
GRUB_CONFIG="configs/grub/grub.cfg"

echo "[*] Syncing kernel and initrd into ISO boot directory..."
mkdir -p iso/boot
cp "$ROOTFS/boot/vmlinuz-$KERNEL_VERSION" iso/boot/vmlinuz
cp "$ROOTFS/boot/initrd.img-$KERNEL_VERSION" iso/boot/initrd.img

echo "[*] Copying GRUB config..."
mkdir -p "$ISO_DIR/boot/grub"
cp "$GRUB_CONFIG" "$ISO_DIR/boot/grub/grub.cfg"

# --- Required files inside the ISO tree ---
REQ_FILES=(
  "${ISO_DIR}/boot/vmlinuz"
  "${ISO_DIR}/boot/initrd.img"
  "${ISO_DIR}/boot/grub/grub.cfg"
  "${ISO_DIR}/boot/grub/i386-pc/eltorito.img"
  "${ISO_DIR}/live/filesystem.squashfs"
)

echo "[*] Checking required files..."
for f in "${REQ_FILES[@]}"; do
  if [[ ! -f "$f" ]]; then
    echo "[!] Missing: $f"
    echo "    Fix the ISO tree first (or rebuild squashfs/kernel/initrd), then rerun."
    exit 1
  fi
done

mkdir -p "${OUT_DIR}"

echo "[*] Building ISO -> ${OUT_ISO}"
# Explanation of the important flags:
# -as mkisofs                 : mkisofs-compatible mode
# -o <file>                   : output ISO file
# -b <path>                   : BIOS El Torito boot image path INSIDE the ISO
# -no-emul-boot               : raw boot image (not floppy emulation)
# -boot-load-size 4           : standard load size (GRUB expects this)
# -boot-info-table            : patch boot info into the ISO (common for BIOS boot)
# -V "OMNI_OS"                : volume label (shows up as the "disc name")

xorriso -as mkisofs \
  -V "OMNI_OS" \
  -o "${OUT_ISO}" \
  -b boot/grub/i386-pc/eltorito.img \
  -no-emul-boot \
  -boot-load-size 4 \
  -boot-info-table \
  "${ISO_DIR}"

echo "[+] Done. ISO created:"
ls -lh "${OUT_ISO}"

echo "[*] Quick boot record report (check):"
xorriso -indev "${OUT_ISO}" -report_el_torito as_mkisofs
