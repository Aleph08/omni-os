#!/usr/bin/env bash
set -euo pipefail #crash if failed

# Omni OS - QEMU runner (32-bit target)
# Usage examples:
#   ./scripts/04-run-qemu.sh
#   CPU=pentium3 RAM=512 ./scripts/04-run-qemu.sh
#   CPU=qemu32   RAM=1024 ./scripts/04-run-qemu.sh

ISO="build/omni-live.iso"

# Defaults (you can override by setting CPU=... RAM=...)
CPU="${CPU:-qemu32}"      # safest/most compatible on basically all QEMU builds
RAM="${RAM:-1024}"        # MB

# Acceleration / CPU selection:
# - KVM = hardware-assisted virtualization, much faster, but requires /dev/kvm access.
# - TCG = software emulation, slower, but works almost everywhere.
#
# You can override manually:
#   ACCEL=tcg CPU=qemu32 ./scripts/04-run-qemu.sh
#   ACCEL=kvm CPU=host   ./scripts/04-run-qemu.sh
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    ACCEL="${ACCEL:-kvm}"
    CPU="${CPU:-host}"
else
    ACCEL="${ACCEL:-tcg}"
    CPU="${CPU:-qemu32}"
fi

if [[ ! -f "$ISO" ]]; then
  echo "[!] Missing ISO: $ISO"
  echo "    Build it first: ./scripts/03-build-iso.sh"
  exit 1
fi

echo "[*] Booting ISO: $ISO"
echo "[*] Accel:       $ACCEL"
echo "[*] CPU model:   $CPU"
echo "[*] RAM:         ${RAM} MB"

# Explanation of the important flags:
# - qemu-system-i386         : runs a 32-bit x86 machine (matches i386 target)
# -m <MB>                    : sets RAM size
# -cpu <model>               : choose emulated CPU model (must exist in `-cpu help`)
# -cdrom <iso>               : boot from the ISO like a real CD
# -boot d                    : boot from CD first
# -accel tcg                 : software emulation (safe in WSL; KVM usually not available)
# -display gtk               : windowed display via WSLg (what is already used)


exec qemu-system-i386 \
    -m "$RAM" \
    -cpu "$CPU" \
    -cdrom "$ISO" \
    -boot d \
    -accel "$ACCEL" \
    -display gtk
