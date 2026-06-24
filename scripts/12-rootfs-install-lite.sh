#!/usr/bin/env bash
set -euo pipefail

# Omni Install Lite installation pass.
#
# This script DOES NOT install Omni to a disk.
# It only places the installer command inside the Omni rootfs:
#
#   /usr/sbin/omni-install-lite
#
# The installed command is later run from the live system.

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Run this inside the Omni chroot as root."
    exit 1
fi

echo "[*] Installing Omni Install Lite command..."

cat > /usr/sbin/omni-install-lite <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

TARGET_DISK="${1:-}"
TARGET_MOUNT="/mnt/omni-target"

die() {
    echo "[!] $*" >&2
    exit 1
}

info() {
    echo "[*] $*"
}

success() {
    echo "[+] $*"
}

need_root() {
    if [ "$(id -u)" -ne 0 ]; then
        die "Run this installer with sudo."
    fi
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "Required command missing: $1"
}

show_usage() {
    cat <<USAGE
Usage:
  sudo omni-install-lite /dev/sdX

Example:
  sudo omni-install-lite /dev/sda

WARNING:
  This installer erases the entire target disk.
  It is intended for BIOS/legacy boot systems.
USAGE
}

show_disks() {
    echo
    echo "Available disks:"
    echo
    lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MODEL,TRAN,MOUNTPOINTS
    echo
}

# --- SAFETY CHECK: WHOLE DISK ---
# Prevents the user from accidentally targeting a specific partition 
# (like /dev/sda1) instead of the required whole physical drive (/dev/sda).
is_whole_disk() {
    local dev="$1"
    [ -b "$dev" ] || return 1
    [ "$(lsblk -dn -o TYPE "$dev" 2>/dev/null)" = "disk" ]
}

# --- HARDWARE QUIRK HANDLER ---
# Accounts for Linux block device naming rules. Standard drives append 
# a number (sda -> sda1), but NVMe and SD cards inject a 'p' (nvme0n1 -> nvme0n1p1).
partition_name_for_disk() {
    local disk="$1"

    case "$disk" in
        /dev/nvme*n*|/dev/mmcblk*)
            echo "${disk}p1"
            ;;
        *)
            echo "${disk}1"
            ;;
    esac
}
# --- LIVE ENVIRONMENT LOCATORS ---
# Scans common temporary RAM directories used by live-boot environments 
# to locate the currently running kernel and initrd files.
find_live_kernel() {
    for path in \
        /run/live/medium/boot/vmlinuz \
        /lib/live/mount/medium/boot/vmlinuz \
        /boot/vmlinuz
    do
        if [ -f "$path" ]; then
            echo "$path"
            return 0
        fi
    done

    return 1
}

find_live_initrd() {
    for path in \
        /run/live/medium/boot/initrd.img \
        /lib/live/mount/medium/boot/initrd.img \
        /boot/initrd.img
    do
        if [ -f "$path" ]; then
            echo "$path"
            return 0
        fi
    done

    return 1
}

confirm_destruction() {
    show_disks

    echo "Target disk selected:"
    echo "  $TARGET_DISK"
    echo
    echo "This will ERASE the entire disk above."
    echo "All existing partitions and data on it will be destroyed."
    echo
    echo "To continue, type exactly:"
    echo "  INSTALL OMNI"
    echo
##-p defines the prompt text. -r stops the user from using backslashes
    read -r -p "Confirmation: " answer

    if [ "$answer" != "INSTALL OMNI" ]; then
        die "Confirmation did not match. Aborting without changes."
    fi
}
# --- EVICTION SCRIPT ---
# Forcefully unmounts any partitions on the target disk that the live OS 
# may have auto-mounted in the background, preventing 'parted' from locking up.
unmount_target_partitions() {
    info "Unmounting any mounted partitions on $TARGET_DISK..."

    while read -r part mountpoint; do
        if [ -n "$mountpoint" ]; then
            umount "$part" 2>/dev/null || true
        fi
    done < <(lsblk -nr -o PATH,MOUNTPOINT "$TARGET_DISK" | tail -n +2)
}

main() {
    need_root

    if [ -z "$TARGET_DISK" ]; then
        show_usage
        exit 1
    fi

    require_command lsblk
    require_command parted
    require_command mkfs.ext4
    require_command rsync
    require_command blkid
    require_command grub-install
    require_command sync

    is_whole_disk "$TARGET_DISK" || die "$TARGET_DISK is not a whole disk. Use something like /dev/sda, not /dev/sda1."

    ROOT_SOURCE="/"
    TARGET_PART="$(partition_name_for_disk "$TARGET_DISK")"
    KERNEL_VERSION="$(uname -r)"

    LIVE_KERNEL="$(find_live_kernel)" || die "Could not find live kernel."
    LIVE_INITRD="$(find_live_initrd)" || die "Could not find live initrd."

    confirm_destruction

    unmount_target_partitions
# ------------------------------------------
    # 2. DISK PARTITIONING (THE SURVEYOR)
    # Wipe the drive and draw a new MBR (Legacy BIOS) partition table.
    # Start the partition at 1MiB to leave physical space for GRUB to embed.
    # ------------------------------------------
    info "Creating new MBR partition table on $TARGET_DISK..."
    parted -s "$TARGET_DISK" mklabel msdos

    info "Creating one ext4 root partition..."
    parted -s "$TARGET_DISK" mkpart primary ext4 1MiB 100%
    parted -s "$TARGET_DISK" set 1 boot on

    info "Waiting for kernel to detect the new partition..."
    partprobe "$TARGET_DISK" 2>/dev/null || true
    sleep 2

    [ -b "$TARGET_PART" ] || die "Expected partition not found: $TARGET_PART"
# ------------------------------------------
    # 3. FORMAT & MOUNT (THE CONSTRUCTION)
    # Build the ext4 filesystem inside the new boundaries and mount it
    # to the temporary /mnt/omni-target workspace.
    # ------------------------------------------
    info "Formatting $TARGET_PART as ext4..."
    mkfs.ext4 -F -L OMNI_ROOT "$TARGET_PART"

    info "Mounting target system..."
    mkdir -p "$TARGET_MOUNT"
    mount "$TARGET_PART" "$TARGET_MOUNT"
# ------------------------------------------
    # 4. SYSTEM CLONE (THE MOVE-IN)
    # Copy the live OS to the hard drive. 
    # CRITICAL: Exclude virtual RAM filesystems (/proc, /sys, /dev) 
    # and live CD mounts to prevent infinite copy loops.
    # ------------------------------------------
    info "Copying Omni system files to target disk..."
    rsync -aAXH --numeric-ids \
        --exclude=/dev/* \
        --exclude=/proc/* \
        --exclude=/sys/* \
        --exclude=/tmp/* \
        --exclude=/run/* \
        --exclude=/mnt/* \
        --exclude=/media/* \
        --exclude=/cdrom/* \
        --exclude=/lost+found \
        --exclude=/lib/live/mount/* \
        "$ROOT_SOURCE" "$TARGET_MOUNT/"
# ------------------------------------------
    # 5. ENVIRONMENT REBUILD
    # Recreate the empty system folders we just excluded. 
    # Apply the sticky bit (1777) to /tmp for multi-user security.
    # ------------------------------------------
    info "Creating required runtime directories..."
    mkdir -p "$TARGET_MOUNT"/{dev,proc,sys,run,tmp,mnt,media,boot}
    chmod 1777 "$TARGET_MOUNT/tmp"

    ROOT_UUID="$(blkid -s UUID -o value "$TARGET_PART")"
    [ -n "$ROOT_UUID" ] || die "Could not read UUID for $TARGET_PART"

    info "Writing fstab..."
    cat > "$TARGET_MOUNT/etc/fstab" <<FSTAB
UUID=$ROOT_UUID / ext4 defaults,noatime 0 1
FSTAB

    info "Copying kernel and initrd for $KERNEL_VERSION..."
    cp "$LIVE_KERNEL" "$TARGET_MOUNT/boot/vmlinuz-$KERNEL_VERSION"
    cp "$LIVE_INITRD" "$TARGET_MOUNT/boot/initrd.img-$KERNEL_VERSION"

    if [ -f "/boot/config-$KERNEL_VERSION" ]; then
        cp "/boot/config-$KERNEL_VERSION" "$TARGET_MOUNT/boot/config-$KERNEL_VERSION"
    fi

    if [ -f "/boot/System.map-$KERNEL_VERSION" ]; then
        cp "/boot/System.map-$KERNEL_VERSION" "$TARGET_MOUNT/boot/System.map-$KERNEL_VERSION"
    fi
# ------------------------------------------
    # 7. BOOTLOADER INSTALLATION
    # Embed the 32-bit GRUB bootloader into the Master Boot Record 
    # and write the boot menu configuration.
    # ------------------------------------------
    info "Installing GRUB bootloader to $TARGET_DISK..."
    grub-install \
        --target=i386-pc \
        --boot-directory="$TARGET_MOUNT/boot" \
        "$TARGET_DISK"

    info "Writing GRUB configuration..."
    mkdir -p "$TARGET_MOUNT/boot/grub"

    cat > "$TARGET_MOUNT/boot/grub/grub.cfg" <<GRUB
set timeout=5
set default=0

menuentry "Omni OS" {
    linux /boot/vmlinuz-$KERNEL_VERSION root=UUID=$ROOT_UUID ro quiet splash loglevel=3 systemd.show_status=false
    initrd /boot/initrd.img-$KERNEL_VERSION
}

menuentry "Omni OS (debug boot)" {
    linux /boot/vmlinuz-$KERNEL_VERSION root=UUID=$ROOT_UUID ro loglevel=7 systemd.show_status=true
    initrd /boot/initrd.img-$KERNEL_VERSION
}
GRUB
# ------------------------------------------
    # 8. CLEANUP & SYNC
    #  force the OS to flush all pending 
    # writes from RAM to the physical metal before unmounting.
    # ----------------------------------------
    info "Syncing writes to disk..."

    sync

    info "Unmounting target..."
    umount "$TARGET_MOUNT"

    success "Omni installation complete."
    echo
    echo "You may now reboot and boot from:"
    echo "  $TARGET_DISK"
}

### execute main function
main "$@"
EOF

chmod 0755 /usr/sbin/omni-install-lite

echo "[*] Validating installer syntax..."

bash -n /usr/sbin/omni-install-lite

echo "[+] Omni Install Lite command installed."
