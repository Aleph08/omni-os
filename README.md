# Omni OS

Author: Marwa

Omni OS is a lightweight Debian i386-based operating system project designed for old or low-resource computers.

The project focuses on building a complete, usable, and installable system around a stable Debian base, a lightweight XFCE desktop, and a small set of custom Omni tools.

## Project goals

- Provide a lightweight operating system for older computers.
- Keep compatibility with 32-bit i386/i686 hardware.
- Build a bootable live ISO.
- Provide a usable XFCE-based desktop environment.
- Add Omni-specific tools for system inspection and basic management.
- Provide a simple installer for BIOS/Legacy machines.
- Validate the system on real low-resource hardware.

## Main components

- `scripts/`  
  Build, chroot, customization, ISO creation, and installer integration scripts.

- `configs/`  
  Configuration files used for boot, theme, and system integration.

- `assets/`  
  Omni Paper visual assets, logo files, wallpapers, and icons.

- `omni-cli/`  
  Command-line wrapper for Omni system actions.

- `omni-utils/`  
  Native utilities, including `omni-inspect`.

- `omni-control-center/`  
  PyQt5 graphical control center for system information and basic actions.

- `docs/LOGBOOK.md`  
  Technical development logbook.

- `ISO/omni-live-usb.iso`  
  Bootable Omni OS USB image.

## Technical summary

Omni OS is built from a Debian Bookworm i386 root filesystem. The system uses GRUB, a Linux 686 PAE kernel, initramfs, live-boot, SquashFS, systemd, LightDM, and XFCE.

The build workflow follows this general chain:

```text
Debian i386 rootfs
→ chroot configuration
→ kernel and initramfs integration
→ SquashFS live filesystem
→ GRUB ISO image
→ QEMU testing
→ USB deployment

## License

The original Omni OS project files in this repository are released under the GNU General Public License version 3.0.

Third-party components included or referenced by the project, such as Debian, Linux, GRUB, XFCE, systemd, PyQt5, and other packages, remain under their respective licenses.
