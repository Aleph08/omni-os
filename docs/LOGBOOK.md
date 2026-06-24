# Omni OS — Logbook

## 2026-01-28  (Session 1 — Return after break)
### Goal
Reconfirm project state, verify rootfs and chroot.

### Checks performed
- ls ~/omni-os
- ls ~/omni-os/rootfs
- chroot test: dpkg arch + uname

### Results
- rootfs/bookworm-i386 exists
- dpkg arch: i386
- kernel: x86_64 (WSL)
- CHROOT OK

### Next
Create a safe chroot entry script (mount /proc /sys /dev /run) and start base configuration.
Created 02-chroot-enter.sh and 02-chroot-exit.sh
Verified /proc /sys /dev available inside chroot

## 2026-01-29 — Checkpoint: rootfs + kernel + user + chroot scripts

### Goal
Resume Omni OS build after break and create a stable checkpoint before ISO work.

### Repo state (high level)
- scripts:
  - scripts/01-debootstrap-rootfs.sh (existing)
  - scripts/02-chroot-enter.sh (created)
  - scripts/02-chroot-exit.sh (created)
- rootfs:
  - rootfs/bookworm-i386 (Debian 12 i386 userland)

### What was done
1) Verified rootfs exists and is functional.
2) Implemented “proper chroot” entry/exit (mount /proc /sys /dev /run).
3) Configured apt sources inside rootfs.
4) Installed base boot packages inside rootfs:
   - linux-image-686-pae
   - initramfs-tools
   - systemd-sysv
   - sudo
   - locales
   - ca-certificates
5) Created live/demo user:
   - username: prime
   - added to sudo group

### Verification
Inside chroot:
- /etc/os-release: Debian GNU/Linux 12 (bookworm)
- dpkg --print-architecture: i386
- /proc and /dev are populated (mounts OK)
- /boot contains:
  - vmlinuz-6.1.0-42-686-pae
  - initrd.img-6.1.0-42-686-pae

### Notes / Issues
- WSL PTY error occurred once: `sudo: unable to allocate pty: No such device`
  - fixed by restarting WSL (`wsl --shutdown`).
- Locale warnings appeared before locales were created; not blocking.

### Next step
Phase A: build a minimal ISO that boots kernel+initrd via GRUB in QEMU (kernel test ISO).
## 2026-01-30 — Phase A SUCCESS: Bootable ISO reaches initramfs shell

### Goal of Phase A
Prove the boot chain works:
BIOS/El Torito → GRUB → Linux kernel → initramfs.
This phase does NOT mount a real root filesystem yet.

### What existed before Phase A
- A Debian 12 (bookworm) i386 rootfs was created in `rootfs/bookworm-i386/`.
- Kernel + initramfs installed inside the rootfs.
- Chroot enter/exit scripts exist and work.

### What was built in Phase A
A minimal ISO was created containing:
- GRUB boot image for BIOS (El Torito)
- GRUB config file
- Linux kernel (vmlinuz)
- initramfs (initrd.img)

Artifacts:
- GRUB config: `iso/boot/grub/grub.cfg`
- Kernel in ISO: `iso/boot/vmlinuz`
- Initramfs in ISO: `iso/boot/initrd.img`
- GRUB boot images:
  - `iso/boot/grub/i386-pc/core.img`
  - `iso/boot/grub/i386-pc/eltorito.img`
- Output ISO: `build/omni-test.iso`

### Commands executed (canonical)
(Executed from `~/omni-os` on WSL Debian.)

1) Prepare ISO tree + copy kernel/initrd into ISO:
```bash
mkdir -p iso/boot/grub/i386-pc
mkdir -p build
cp -v rootfs/bookworm-i386/boot/vmlinuz-* iso/boot/vmlinuz
cp -v rootfs/bookworm-i386/boot/initrd.img-* iso/boot/initrd.img
## 2026-01-30 — Phase A SUCCESS: Bootable ISO reaches initramfs shell

### Goal of Phase A
Prove the boot chain works:
BIOS/El Torito → GRUB → Linux kernel → initramfs.
This phase does NOT mount a real root filesystem yet.

### What existed before Phase A
- A Debian 12 (bookworm) i386 rootfs was created in `rootfs/bookworm-i386/`.
- Kernel + initramfs installed inside the rootfs.
- Chroot enter/exit scripts exist and work.

### What was built in Phase A
A minimal ISO was created containing:
- GRUB boot image for BIOS (El Torito)
- GRUB config file
- Linux kernel (vmlinuz)
- initramfs (initrd.img)

Artifacts:
- GRUB config: `iso/boot/grub/grub.cfg`
- Kernel in ISO: `iso/boot/vmlinuz`
- Initramfs in ISO: `iso/boot/initrd.img`
- GRUB boot images:
  - `iso/boot/grub/i386-pc/core.img`
  - `iso/boot/grub/i386-pc/eltorito.img`
- Output ISO: `build/omni-test.iso`

### Commands executed (canonical)
(Executed from `~/omni-os` on WSL Debian.)

-------1) Prepare ISO tree + copy kernel/initrd into ISO:
```bash
mkdir -p iso/boot/grub/i386-pc
mkdir -p build
cp -v rootfs/bookworm-i386/boot/vmlinuz-* iso/boot/vmlinuz
cp -v rootfs/bookworm-i386/boot/initrd.img-* iso/boot/initrd.img
Create GRUB config (kernel + initrd paths are inside ISO):
File: iso/boot/grub/grub.cfg

set default=0
set timeout=7

menuentry "Omni OS (Kernel/Initramfs test)" {
    linux /boot/vmlinuz quiet
    initrd /boot/initrd.img
}
Create GRUB config (kernel + initrd paths are inside ISO):
File: iso/boot/grub/grub.cfg

set default=0
set timeout=7

menuentry "Omni OS (Kernel/Initramfs test)" {
    linux /boot/vmlinuz quiet
    initrd /boot/initrd.img
}
#-------2) Create GRUB config (kernel + initrd paths are inside ISO):
File: iso/boot/grub/grub.cfg

set default=0
set timeout=7

menuentry "Omni OS (Kernel/Initramfs test)" {
    linux /boot/vmlinuz quiet
    initrd /boot/initrd.img
}
#-------3) Build GRUB core image (BIOS platform) + El Torito boot image:

grub-mkimage -O i386-pc -p /boot/grub -o iso/boot/grub/i386-pc/core.img biosdisk iso9660 normal configfile linux
cat /usr/lib/grub/i386-pc/cdboot.img iso/boot/grub/i386-pc/core.img > iso/boot/grub/i386-pc/eltorito.img
ls -lh iso/boot/grub/i386-pc/

Expected sizes observed:

core.img ~131K

eltorito.img ~133K
#-------4) Build ISO image from the iso/ directory:

xorriso -as mkisofs \
  -o build/omni-test.iso \
  -b boot/grub/i386-pc/eltorito.img \
  -no-emul-boot -boot-load-size 4 -boot-info-table \
  iso
#-------5) Boot test in QEMU (i386, 512MB RAM):

qemu-system-i386 -m 512 -cdrom build/omni-test.iso -boot d -no-reboot

--------Result observed (expected)

GRUB menu appears: GNU GRUB 2.06

Selecting entry boots kernel+initramfs

System drops into BusyBox initramfs shell:
(initramfs)

Message shown:
“No root device specified. Boot arguments must include a root= parameter.”

Interpretation:
This is not a failure. It confirms Phase A success:
the bootloader and kernel/initramfs loading works.
The missing piece is the real root filesystem (Phase B).

Notes / Non-issues

mce: Unable to init MCE device occurred in QEMU — expected in some VM configs; not fatal.

If you see “No root device specified”, it means Phase A succeeded and Phase B is next.

Next step

Phase B:

Put a real root filesystem on the ISO (likely squashfs).

Add initramfs/boot logic to mount it as /.

Boot into a real userspace (eventually systemd).

## 2026-01-29 — Checkpoint: rootfs + kernel/initramfs + prime user + chroot workflow
----Goal

Resume Omni OS build and create a stable checkpoint (before ISO work).

----Repo layout (current)

~/omni-os/ contains:

rootfs/ → Debian root filesystem(s)

iso/ → ISO staging directory

build/ → created ISO outputs

scripts/ → build scripts (debootstrap, chroot enter/exit, etc.)

docs/ → documentation + plan

----Rootfs status

Directory:

rootfs/bookworm-i386/

Verified:

/etc/os-release shows Debian 12 (bookworm)

dpkg --print-architecture returns i386

----Chroot workflow

Chroot is used to configure the rootfs “as if it had been booted”.
This is how packages are installed into the rootfs, users are created, and configuration files are set.
Proper chroot requires pseudo-filesystems to be mounted inside the rootfs:

/proc, /sys, /dev, /run
Scripts used:

scripts/02-chroot-enter.sh

scripts/02-chroot-exit.sh

----Packages installed into rootfs (base boot foundation)

Inside chroot, the following packages were installed:

linux-image-686-pae

initramfs-tools

systemd-sysv

sudo

locales

ca-certificates

Verification confirmed that /boot contains:

vmlinuz-6.1.0-42-686-pae

initrd.img-6.1.0-42-686-pae

----User created inside rootfs

User: prime

created with home directory and bash shell

password set

added to sudo group

----Issue encountered

sudo: unable to allocate pty: No such device occurred once.
Fix:

restart WSL from Windows side:
wsl --shutdown
Then retry chroot.

----------------------Next step after this checkpoint

Start Phase A (minimal ISO boot test).
## Checkpoint — Phase B (Live boot): live-boot + initramfs + squashfs rootfs

## Architecture Decision — Choosing systemd instead of SysV init

### Context

During the early base-system design phase, an important decision was made about the init system. Since Omni targets old and limited hardware, it could have followed the style of some lightweight Linux distributions by choosing a very small traditional init system such as SysV init.

However, Omni’s goal is not only to be lightweight. The project goal is to be **modern, understandable, measurable, and maintainable** while still running well on old machines. For that reason, the init system choice had to be judged not only by theoretical memory size, but also by the quality of service management, boot analysis, dependency handling, and system visibility.

### Decision

Omni uses **systemd** as its init system, through Debian’s `systemd-sysv` package, instead of SysV init.

This keeps Omni aligned with modern Debian while still allowing careful optimization through service disabling, boot-order analysis, and measured performance tuning.

### Reasoning

SysV init is often described as lightweight because it is simple and script-based. However, that simplicity also creates limitations:

* Services are managed through shell scripts, which can become inconsistent across packages.
* Dependency handling is weaker and less explicit than systemd units.
* Tracking service state is less structured.
* Forked child processes can become harder to associate cleanly with their original service.
* There is no equivalent built-in tooling to analyze boot time, service ordering, and critical startup paths in the same integrated way.

For Omni, these limitations conflict with the project’s transparency goal. Omni is supposed to help users and administrators understand what the system is doing, not hide behavior inside scattered init scripts.

systemd was chosen because it provides:

* unit-based service management;
* clearer service states;
* dependency ordering;
* cgroup-based process tracking;
* integrated logging through the journal;
* boot and service measurement tools such as:

```bash
systemd-analyze time
systemd-analyze blame
systemd-analyze critical-chain
systemctl --failed
systemctl status
```

These tools became directly useful during Omni development. They allowed boot performance to be measured, slow services to be identified, and service-ordering decisions to be made based on evidence rather than guessing.

### Lightweight philosophy clarification

This decision clarified an important Omni design principle:

```text
Omni is not trying to be lightweight by being old-fashioned.
Omni is trying to be lightweight by being measured, controlled, and understandable.
```

A smaller init system is not automatically better if it makes the system harder to inspect, optimize, explain, or maintain.

For Omni, systemd gives a stronger foundation for a modern lightweight OS because unnecessary services can still be disabled, while the system keeps modern service supervision and diagnostic tools.

### Practical result

The choice of systemd later allowed Omni to measure and optimize the system using:

```bash
systemd-analyze time
systemd-analyze blame
systemd-analyze critical-chain
systemctl --failed
```

It also made it easier to reason about:

* graphical startup;
* LightDM startup;
* NetworkManager behavior;
* boot target timing;
* failed services;
* service dependencies;
* installed-system performance on the Toshiba test machine.

### Conclusion

The decision to use systemd was not a default choice made blindly. It was an architecture decision aligned with Omni’s identity:

* modern but not bloated;
* lightweight but not primitive;
* optimized through measurement;
* transparent to the user;
* practical for Debian-based old-hardware deployment.

SysV init may be small, but systemd gives Omni the visibility and control needed to build a serious lightweight operating system.

### Context / starting point
Phase A succeeded:
- GRUB boots from ISO
- Kernel (`/boot/vmlinuz`) + initramfs (`/boot/initrd.img`) load correctly
- Boot stops at BusyBox `(initramfs)` with message like:
  "No root device specified. Boot arguments must include a root= parameter."
Meaning: kernel/initramfs started, but there was **no real root filesystem (`/`)** to mount and `switch_root` into.

### Phase B objective (why Phase B exists)
Provide the kernel/initramfs with a real root filesystem **on the ISO**.

Standard live-system approach:
- Put the OS root filesystem into a compressed mountable image file:
  `/live/filesystem.squashfs`
- Ensure initramfs has the “live boot logic” that:
  1) scans boot media (CD/ISO/USB),
  2) finds `/live/filesystem.squashfs`,
  3) mounts it as the new `/`,
  4) continues boot.

Debian provides this live boot logic via package:
- `live-boot` (and related initramfs tools)

### Actions performed in Phase B (chronological)

---

## B1) Install live boot logic inside the root filesystem (via chroot)

**Why chroot:**
The OS is built as a filesystem stored in a folder (`rootfs/...`). To install packages *into the future Omni system*, that filesystem must be entered as if it were the real `/`.

Entered chroot using the helper script:
- `./scripts/02-chroot-enter.sh`
  (this mounts pseudo-filesystems like `/proc`, `/sys`, `/dev` into the rootfs, then chroots)

Verification confirmed the environment was Debian Bookworm i386:
```bash
cat /etc/os-release
dpkg --print-architecture
Observed:

Debian GNU/Linux 12 (bookworm)

Architecture: i386

Installed live boot packages:

apt install -y live-boot


What got installed (important meaning):

live-boot + live-boot-initramfs-tools:
adds scripts/hooks that get embedded into initramfs to mount the live rootfs from ISO.

live-tools, rsync, uuid-runtime, etc.:
supporting utilities live systems typically rely on.

Notes observed during install:

systemd / service enable messages like symlinks being created are normal

lines like “Running in chroot, ignoring request.” are normal:
system detects it’s in chroot and refuses to start real services, which is expected.

B2) Ensure initramfs includes the new live-boot logic

Why this step exists:

initramfs is a packed image.

Installing live-boot is not enough unless the initramfs is rebuilt to include the new scripts.

Observed during package installation:

update-initramfs was triggered automatically (trigger activated)

It created a new initrd for the installed kernel:
e.g. update-initramfs: Generating /boot/initrd.img-6.1.0-42-686-pae

Important implication:

The initrd now should contain live-boot scripts so it can mount /live/filesystem.squashfs.

Cache cleanup (ISO size hygiene):

apt clean
rm -rf /var/cache/apt/


Note:

Removing /var/cache/apt/ only deletes APT caches (downloaded .deb files / lists).

It does not delete the OS, kernel, configs, or installed packages.

If apt later complains about missing cache folders, fix is simply:
mkdir -p /var/cache/apt/archives/partial

Exit and unmount discipline:

exit chroot (exit)

unmount pseudo-filesystems (./scripts/02-chroot-exit.sh)
This avoids leaking /proc, /sys, /dev mounts into the packaged rootfs.

B3) Package the root filesystem into SquashFS for the ISO

Why SquashFS:

kernel/initramfs cannot boot from a normal folder on the host filesystem

live systems boot from a read-only, compressed filesystem image

SquashFS is mountable like a disk, but compact like a zip

Created ISO live directory:

mkdir -p iso/live


Built SquashFS from the rootfs directory:

sudo mksquashfs rootfs/bookworm-i3866/ iso/live/filesystem.squashfs -e boot


Why -e boot:

kernel/initrd are kept as plain files in iso/boot/

excluding /boot prevents duplicating them inside filesystem.squashfs (saves space / avoids confusion)

SquashFS build results (observed):

gzip compressed, SquashFS 4.0

filesystem size: ~168.98 MB

uncompressed equivalent reported: ~486.73 MB

created successfully: iso/live/filesystem.squashfs

Verified file exists + size:

ls -lh iso/live/filesystem.squashfs


Observed:

iso/live/filesystem.squashfs ≈ 169 MB

Artifacts created/updated in Phase B:

rootfs now includes live-boot packages

initramfs recreated in rootfs under /boot/initrd.img-*

ISO staging now contains:

iso/live/filesystem.squashfs

Current status (end of Phase B3)

At this point, the required root filesystem is stored on the ISO as:

/live/filesystem.squashfs

The remaining missing piece:

GRUB kernel command line must enable live boot and tell initramfs where to find the squashfs.

Next step (Phase B4)

Edit GRUB entry to include:

boot=live to activate live-boot

live-media-path=/live so initramfs searches /live/filesystem.squashfs

Then:

rebuild ISO

boot in QEMU
Expected improvement:

instead of dropping to (initramfs) complaining about missing root=,
initramfs mounts squashfs and continues boot into the real system.
## 2026-03-06 — Milestone: Omni Live ISO boots into XFCE (i386)

### Why this entry matters
This is the point where Omni stops being “a bootable shell” and becomes a real desktop OS artifact:
- BIOS/GRUB boot works
- live-boot mounts the SquashFS root filesystem
- systemd reaches graphical mode
- XFCE desktop launches successfully on 32-bit userland

This milestone is critical because all future optimization and Omni branding should be done *on top of a known-working boot chain*.

---

### Starting context (before this milestone)
Previously achieved:
- Debian 12 (bookworm) i386 rootfs exists: `rootfs/bookworm-i386/`
- Kernel installed inside rootfs: linux-image-686-pae (6.1.x)
- initramfs present and working
- live-boot installed and included in initramfs
- ISO boots to BusyBox initramfs in Phase A, then boots to a real TTY login in Phase B
- Hostname was fixed to `omni` (no longer LAPTOP-* leakage)
- Root filesystem is packaged on ISO as `/live/filesystem.squashfs`
- GRUB cmdline includes: `boot=live live-media-path=/live`

Goal now:
Boot into a working lightweight desktop environment (XFCE) from the live ISO.

---

### Actions performed (high-level)
1) Installed the minimal GUI stack inside the rootfs (not in WSL host):
   - Xorg + input/video drivers (safe defaults for QEMU + old hardware)
   - XFCE desktop components
   - LightDM display manager + greeter
2) Ensured system boots to graphical target (not only tty).
3) Repacked the rootfs into SquashFS (clean rebuild, no append).
4) Rebuilt the ISO and boot-tested in QEMU.

---

### Key implementation details (why each component exists)

#### A) Xorg + drivers
- Needed to provide a real graphical server for XFCE.
- Used safe/compatible drivers to maximize boot success in QEMU and on older GPUs.

#### B) XFCE
- Selected for lightweight, stable, simple desktop.
- This is “Omni Desktop v0.1” foundation (cosmetics later).

#### C) Display manager (LightDM)
- Starts a graphical login/session automatically at boot.
- This is the normal way a desktop Linux distro enters GUI mode.
- Note: a full desktop is not run directly in WSL; QEMU is the “real OS boot” test environment.

#### D) Live filesystem design
- Root filesystem on ISO: `/live/filesystem.squashfs` (read-only compressed OS)
- Writable runtime via overlayfs (tmpfs in RAM)
- This is confirmed by mounts showing squashfs + overlay.

---

### Evidence / result (the proof that it worked)
In QEMU, the system reached a full XFCE session (not just tty):
- XFCE “About” screen visible
- Hostname shown as: `omni`
- OS: Debian GNU/Linux 12 (bookworm)
- OS type: 32-bit (i386 userland)
- XFCE version: 4.18
- Kernel: 6.1.0-42-686-pae
- User session: `prime`

This confirms:
- Boot chain: BIOS → GRUB → kernel → initramfs → live-boot → squashfs mount → overlay → systemd → graphical session
- Desktop stack is functional on i386 and launches successfully.

---

### Important lessons / gotchas discovered
1) `mksquashfs` can append if output file exists:
   - Symptom: “Source directory entry ... already used! - trying ..._1”
   - Fix: delete old squashfs or use `-noappend` for clean rebuilds.
2) Do NOT pack live runtime mounts:
   - If `/proc` etc are accidentally mounted inside rootfs during squashfs creation, `mksquashfs` tries to read kernel virtual files and warns/fails.
   - Discipline: always unmount pseudo-filesystems after chroot before squashing.
3) QEMU CPU identifiers differ by build:
   - “pentium4” was not available on this QEMU build.
   - Use `qemu-system-i386 -cpu help` and choose supported CPU identifiers (e.g., `qemu32`, `pentium3`).
4) Hostname leakage:
   - The system originally showed LAPTOP-* because hostname came from the build environment.
   - Fixed by setting `/etc/hostname` and `/etc/hosts` inside the rootfs, and optionally via GRUB cmdline `hostname=...`.

---

### Current state at end of this milestone
The result is a working live ISO that boots into a desktop session:
- Bootable BIOS ISO
- Live boot is functioning correctly (squashfs + overlay)
- XFCE desktop launches successfully
- User `prime` works
- Hostname `omni` is in effect

---

### Next steps (do NOT skip order)
1) Capture baseline metrics (before optimization):
   - `free -m` (idle RAM)
   - `systemd-analyze time` (boot time)
   - `df -h /` (disk usage)
   - `systemctl --failed` (health check)
2) Stabilization pass:
   - Ensure no failed services
   - Make sure network stack plan is sane (NetworkManager vs minimal)
   - Confirm live overlay behavior is correct
3) Optimization (“trim fat”) with measurements:
   - Remove unnecessary packages
   - Disable non-essential services
   - Re-measure baseline metrics after each batch
4) Omni branding/cosmetics only after stability + performance goals are met:
   - wallpaper/theme/icons/panel layout
   - Omni Control Center (PyQt) and Omni CLI integration begins after the platform is stable.



## Optimization checkpoint — Network stack and boot ordering

### Context
After migrating Omni from classic ifupdown networking to NetworkManager, networking became more suitable for a desktop/laptop OS, especially for Wi-Fi support and future Control Center integration. However, boot measurements showed that NetworkManager and related services entered the graphical boot path.

### Changes made
1. Migrated from ifupdown-style networking to NetworkManager.
2. Disabled legacy `networking.service`.
3. Removed/masked ModemManager because mobile broadband support is not required for Omni v0.1.
4. Disabled `e2scrub_reap.service` from boot while keeping `e2scrub_all.timer` available for periodic filesystem maintenance.
5. Replaced `systemd-user-sessions.service` with an Omni override that removes `network.target` from the `After=` ordering list.

### Reasoning
Omni targets local desktop/laptop use. A local graphical login should not wait for the network stack to finish starting. NetworkManager still starts normally in the background, but LightDM and local user sessions are allowed to proceed independently.

### Result
Current measured boot result in QEMU:
- Total startup: 52.648s
- Graphical target reached after: 23.884s
- NetworkManager status: active/running
- Network device `ens3`: connected
- LightDM starts successfully

### Conclusion
The optimization improved boot-to-desktop time while preserving networking functionality. This is considered a final-relevant optimization because the installed Omni system should also allow local graphical login without waiting for network readiness.## Optimization checkpoint — Network stack and boot ordering

### Context
After migrating Omni from classic ifupdown networking to NetworkManager, networking became more suitable for a desktop/laptop OS, especially for Wi-Fi support and future Control Center integration. However, boot measurements showed that NetworkManager and related services entered the graphical boot path.

### Changes made
1. Migrated from ifupdown-style networking to NetworkManager.
2. Disabled legacy `networking.service`.
3. Removed/masked ModemManager because mobile broadband support is not required for Omni v0.1.
4. Disabled `e2scrub_reap.service` from boot while keeping `e2scrub_all.timer` available for periodic filesystem maintenance.
5. Replaced `systemd-user-sessions.service` with an Omni override that removes `network.target` from the `After=` ordering list.

### Reasoning
Omni targets local desktop/laptop use. A local graphical login should not wait for the network stack to finish starting. NetworkManager still starts normally in the background, but LightDM and local user sessions are allowed to proceed independently.

### Result
Current measured boot result in QEMU:
- Total startup: 52.648s
- Graphical target reached after: 23.884s
- NetworkManager status: active/running
- Network device `ens3`: connected
- LightDM starts successfully

### Conclusion
The optimization improved boot-to-desktop time while preserving networking functionality. This is considered a final-relevant optimization because the installed Omni system should also allow local graphical login without waiting for network readiness.

### Manual wall-clock boot measurement
A manual stopwatch test was performed from GRUB selection to visible XFCE graphical interface, excluding GRUB timeout.

Result:
- GRUB selection → GUI visible: approximately 1 minute 18 seconds

Observation:
This is longer than the `systemd-analyze` values, likely because systemd does not fully represent the live-boot/initramfs/squashfs/overlay preparation time and because `graphical.target` does not necessarily equal “fully visible desktop ready.”

Conclusion:
For Omni, both internal systemd metrics and human-perceived boot time must be tracked. The live ISO remains useful as a development and installation medium, but final optimization must be validated on an installed system, especially the 2GB Toshiba target.
Internal boot metric:
systemd-analyze time / graphical.target

##Human boot metric:
manual stopwatch from GRUB selection to visible usable GUIInternal boot metric:
systemd-analyze time / graphical.target

##Human boot metric:
manual stopwatch from GRUB selection to visible usable GUI

##stats
systemd total: ~52.648s
graphical.target: ~23.884s userspace
manual stopwatch GRUB → GUI: ~1m18s
systemd starts around: ~27s kernel timestamp
network link ready around: ~56s kernel timestamp

## Logbook Entry — Omni CLI v0.1 and `omni-inspect` Integration

### Summary

This phase focused on turning Omni from a bootable XFCE-based live system into a system with its first real native utility layer. The main milestone was the creation and integration of **Omni CLI v0.1**, backed by a lightweight C utility called **`omni-inspect`**.

The purpose of this work was to begin implementing Omni’s system-transparency philosophy: instead of forcing users to interpret vague process names, raw system paths, or Task Manager-style ambiguity, Omni should provide plain, structured explanations about what is running, who started it, where it came from, and whether it looks normal.

This phase also included rootfs integration, 32-bit binary handling, package cleanup, size tracking, and recovery from an accidental XFCE dependency removal.

---

### `omni-inspect`: C-Based Process Inspection Utility

A new C utility was created under:

```text
omni-utils/omni-inspect/
```

The utility is compiled as:

```text
omni-inspect
```

Its job is to inspect a running Linux process using the `/proc` filesystem.

The first version of `omni-inspect` accepts a PID as an argument:

```bash
omni-inspect <pid>
```

The utility performs input validation using `strtol()` so that invalid values such as `abc`, `12abc`, `0`, or negative numbers are rejected cleanly.

The tool then reads:

```text
/proc/<pid>/status
/proc/<pid>/comm
/proc/<pid>/exe
/proc/<pid>/cmdline
```

From those sources, it currently reports:

```text
Process status:
- Name
- State
- PID
- Parent PID
- UID
- Resident memory usage

Started by:
- Parent PID
- Parent process name

User:
- UID
- Username

Executable:
- Executable path
- Basic trust/path classification

Command line:
- Command used to launch the process
```

Example behavior:

```bash
omni inspect $$
```

reports the current shell process without needing administrator permission.

```bash
omni inspect 1
```

requires administrator permission because PID 1 belongs to root and its executable path may not be readable by a normal user.

This confirmed an important design principle: Omni should expose the user-facing action, not the underlying privilege command.

---

### Trust / Origin Classification

A first basic trust hint was added to `omni-inspect`.

The utility classifies executable paths into rough categories such as:

```text
system path
user home path
temporary path; inspect carefully
unknown path type
```

Examples:

```text
/usr/bin/bash
→ system path

/usr/lib/systemd/systemd
→ system path

/init
→ unknown path type
```

This is not a complete security verdict. It is only an early transparency feature. The current trust hint is path-based and should later be expanded with package ownership, package verification, and possibly local hash baselines.

The current intended future trust ladder is:

```text
Path classification
→ package ownership
→ package verification
→ local hash baseline
→ optional online reputation lookup
```

External services such as VirusTotal are considered future optional extensions, not core functionality, because Omni should remain useful offline and avoid unnecessary privacy leakage.

---

### Omni CLI v0.1

A first Omni CLI wrapper was created under:

```text
omni-cli/omni
```

The CLI currently supports:

```bash
omni help
omni version
omni inspect <pid>
omni update
omni upgrade
omni install <package>
omni remove <package>
```

The design deliberately avoids creating an `omni sudo` command.

The reasoning is that Omni should hide raw administrative plumbing behind intent-based commands. Users should not need to think in terms of `sudo apt install`; they should think in terms of:

```bash
omni install <package>
```

Internally, the CLI uses an administrative helper function when needed. The user-facing command remains clean.

Current examples:

```bash
omni help
omni version
omni inspect $$
omni inspect 1
omni install file
```

The command:

```bash
omni install file
```

successfully installed the `file` package during development, proving that the CLI can wrap package installation while handling administrator permission internally.

---

### Privilege-Aware `omni inspect`

A design gap was found during QEMU testing:

```bash
omni inspect 1
```

could read `/proc/1/status`, but could not read `/proc/1/exe` as the normal `prime` user.

The result was:

```text
Path   : unavailable
Reason : Permission denied
Trust  : cannot assess without executable path
```

This was not a bug in `omni-inspect`; it was a privilege issue.

The CLI wrapper was improved so that `omni inspect <pid>` checks the ownership of the target process. If the inspected process belongs to another user, especially root, Omni internally asks for administrator permission and runs `omni-inspect` elevated.

Verified behavior in the development environment:

```text
omni inspect $$
→ successfully inspects the current user shell

omni inspect 1
→ asks for administrator permission
→ successfully reads /usr/lib/systemd/systemd

omni inspect abc
→ clean PID validation error

omni inspect 99999999
→ clean missing process error
```

This matches Omni’s intended interface philosophy:

```text
The user asks for the action.
Omni handles the permission layer internally.
```

---

### 32-Bit Rootfs Integration

A key architecture issue was discovered before copying the development binary into the Omni rootfs.

The development `omni-inspect` binary was checked with:

```bash
file omni-utils/omni-inspect/omni-inspect
```

It was identified as:

```text
ELF 64-bit LSB executable, x86-64
```

Since the Omni rootfs is currently i386 / 32-bit, directly copying the WSL-built binary would have caused an `Exec format error`.

To solve this, the source code and Makefile were copied into the i386 rootfs and compiled inside the chroot environment. The resulting binary was installed to:

```text
/usr/bin/omni-inspect
```

The Omni CLI wrapper was installed to:

```text
/usr/bin/omni
```

Inside the chroot, both commands were verified:

```bash
which omni
which omni-inspect
omni help
omni version
omni inspect 1
```

Confirmed paths:

```text
/usr/bin/omni
/usr/bin/omni-inspect
```

This means Omni CLI is no longer only a host-side development tool. It is now integrated into the Omni rootfs.

---

### Rootfs / Build Tool Cleanup

During the i386 chroot compilation step, compiler and build packages were temporarily installed inside the rootfs. This caused the compressed SquashFS image to grow significantly.

Observed size timeline:

```text
First live rootfs:
168.98 MiB

XFCE milestone:
around 362 MiB

After build tools were installed:
460.90 MiB

After purging build tools:
361.82 MiB

After apt update/package lists returned:
411.30 MiB

After XFCE repair:
382.99 MiB
```

The large increase to 460.90 MiB was traced to build-time packages such as:

```text
gcc-12
cpp-12
binutils
binutils-common
binutils-i686-linux-gnu
linux-libc-dev
libgcc-12-dev
```

The decision was made not to ship compiler tooling in the runtime image. The compiled `/usr/bin/omni-inspect` binary is kept, but build tools are removed.

This confirmed an important build principle:

```text
Build tools belong in the workshop, not in the finished runtime OS.
```

APT cache and package list metadata were also cleaned using:

```bash
apt clean
rm -rf /var/lib/apt/lists/*
mkdir -p /var/lib/apt/lists/partial
```

This keeps the image smaller. If package installation is needed later, `omni update` can recreate package metadata.

---

### XFCE Repair Incident

During cleanup, an attempted purge of compiler-related packages also removed desktop-related packages:

```text
xfce4
xfce4-session
x11-xserver-utils
```

This happened because Debian package dependencies connected some X/XFCE components to packages such as `cpp` and `cpp-12`.

The removal of `xfce4-session` was especially critical because it is required for launching and managing the XFCE desktop session.

The desktop stack was repaired by reinstalling:

```bash
apt install -y xfce4 xfce4-session x11-xserver-utils
```

Additional desktop-related packages were pulled back in during the repair, including packages related to Xorg, desktop-base, LightDM theming, fonts, and session utilities.

After repair, the following were verified:

```bash
which startxfce4
dpkg -l xfce4 xfce4-session lightdm xserver-xorg-core
```

Confirmed installed:

```text
lightdm
xfce4
xfce4-session
xserver-xorg-core
```

The desktop was then marked as intentionally installed to avoid future accidental autoremove damage:

```bash
apt-mark manual xfce4 xfce4-session x11-xserver-utils lightdm xserver-xorg-core xfce4-panel xfdesktop4 xfwm4 xfce4-settings xfce4-terminal
```

A dry-run autoremove afterwards showed:

```text
0 to remove
```

This incident established a new cleanup rule:

```text
Never purge desktop or system packages without a dry-run first.
If apt tries to remove xfce4-session, lightdm, xserver-xorg-core, xfce4-panel, xfdesktop4, xfwm4, xfce4-settings, NetworkManager, or other core runtime components, stop immediately.
```

---

### QEMU Verification

After rebuilding the SquashFS and ISO, Omni successfully booted into the graphical LightDM login screen.

The login screen appearance changed from the earlier minimal/darker look to a Debian-themed teal background. This likely happened because reinstalling XFCE and related desktop packages reconfigured `desktop-base` alternatives for wallpapers and login backgrounds.

This is cosmetic and not currently treated as a problem. The important result is that:

```text
LightDM starts
X server works
XFCE login is available
```

Inside the live QEMU system, the following were verified:

```bash
which omni
which omni-inspect
omni help
omni version
omni inspect 1
```

Confirmed:

```text
/usr/bin/omni
/usr/bin/omni-inspect
Omni CLI v0.1
```

`omni inspect 1` successfully produced a structured process report inside the live system.

A remaining issue was found: the earlier QEMU build did not yet include the privilege-aware wrapper logic, so `omni inspect 1` initially showed permission denial for `/proc/1/exe` when run as `prime`.

The privilege-aware wrapper was then verified in the development environment and copied into the rootfs. A final rebuild/retest is required to confirm the improved behavior inside the live QEMU ISO.

---

### Current Status

Completed:

```text
Omni CLI v0.1 exists
omni-inspect C utility exists
omni-inspect validates PID input
omni-inspect reads /proc process information
omni-inspect reports parent process
omni-inspect reports username
omni-inspect reports executable path
omni-inspect reports command line
omni-inspect gives a basic trust/path hint
Omni CLI wraps omni-inspect through `omni inspect <pid>`
Omni CLI supports update/upgrade/install/remove package commands
Omni CLI hides sudo as an internal implementation detail
32-bit omni-inspect was built inside the i386 rootfs
/usr/bin/omni and /usr/bin/omni-inspect are installed in rootfs
XFCE was repaired after accidental package removal
SquashFS size recovered significantly after build-tool cleanup
```

Pending:

```text
Rebuild ISO after copying the privilege-aware Omni CLI wrapper into rootfs
Retest `omni inspect 1` inside QEMU and confirm it requests admin permission internally
Add package ownership / dpkg trust information to omni-inspect
Decide whether to trim desktop extras such as light-locker, x11-apps, man-db, groff-base, desktop-base, or plymouth
Customize LightDM/XFCE visuals later
Continue optimization carefully using dry-run checks
```

---

### Notes / Lessons Learned

1. The development binary must not be blindly copied into the i386 rootfs. Host-built binaries may be 64-bit and incompatible with Omni’s 32-bit environment.

2. Build tools should be removed from the runtime image after compiling required utilities.

3. APT package lists can add significant compressed size after `apt update`; they should be cleaned before final repacking.

4. `apt autoremove` and package purging must be treated carefully because desktop packages can be removed indirectly.

5. Rootfs pseudo-filesystems must be unmounted cleanly before repacking. The correct workflow is:

```bash
exit
./scripts/02-chroot-exit.sh
mount | grep rootfs/bookworm-i386 || echo "OK: no rootfs mounts"
```

6. Do not repack SquashFS while `/proc`, `/sys`, `/dev`, `/dev/pts`, or `/run` are still mounted inside the rootfs.

7. Omni’s CLI direction is now clearer: users should interact with intent-based commands, while Linux internals such as sudo, apt, and system paths remain transparently handled underneath.

## Logbook Entry — QEMU Acceleration, Boot Timing Reassessment, and Omni CLI Verification

### Summary

After integrating Omni CLI v0.1 and `omni-inspect` into the live rootfs, the next focus was boot performance. Earlier stopwatch testing under QEMU showed extremely poor wall-clock boot behavior, with approximately:

```text
+ 1 min 37 sec from login to usable desktop
≈ 3 min 15 sec total perceived startup time
```

At first glance, this looked like a serious Omni boot performance issue. However, further investigation showed that the poor timing was primarily caused by QEMU running with software emulation through TCG rather than hardware acceleration through KVM.

The QEMU runner script had been using:

```bash
-accel tcg
```

This forced software CPU emulation even though `/dev/kvm` existed on the host system. After testing and updating the QEMU runner to support KVM when available, the boot behavior changed dramatically.

---

### TCG vs KVM Finding

The old QEMU runner used TCG:

```text
TCG = software CPU emulation mode
```

This means QEMU emulates the guest CPU in software. It is compatible and useful as a worst-case compatibility test, but it is not a fair performance baseline.

KVM, by contrast, uses hardware-assisted virtualization:

```text
KVM = Kernel-based Virtual Machine
```

This allows QEMU to run guest code much closer to native speed by using the host CPU virtualization features.

The important conclusion:

```text
TCG timing is useful as a worst-case compatibility test.
KVM timing is a better VM development benchmark.
The final Toshiba install will still be the real hardware baseline.
```

The previous 3-minute QEMU result was therefore not a reliable judgment of Omni’s real boot performance. It was largely a result of software emulation overhead.

---

### QEMU Runner Update

The QEMU runner was updated conceptually to support acceleration selection instead of hardcoding TCG.

The intended behavior is:

```text
If KVM is readable/writable:
    use ACCEL=kvm
    use CPU=host

Otherwise:
    use ACCEL=tcg
    use CPU=qemu32
```

The script remains override-friendly, allowing manual test modes such as:

```bash
ACCEL=tcg CPU=qemu32 ./scripts/04-run-qemu.sh
ACCEL=kvm CPU=host ./scripts/04-run-qemu.sh
```

This keeps both workflows available:

```text
KVM mode:
- realistic development VM timing
- much faster boot
- useful for normal testing

TCG mode:
- slower software-emulation stress test
- useful for compatibility fallback
```

This change clarified that future QEMU tests must always state whether they were run under KVM or TCG.

---

### KVM Boot Timing Result

After switching to KVM acceleration, the boot timing improved dramatically.

Measured inside Omni:

```text
Startup finished in 2.511s (kernel) + 2.232s (userspace) = 4.743s
graphical.target reached after 2.043s in userspace
```

Measured manually with a phone stopwatch:

```text
Approximately 15 seconds perceived boot time
```

This difference is expected because `systemd-analyze` does not include every part of the human-perceived boot process, such as:

```text
GRUB/menu time
QEMU window/display initialization
some live-boot/initramfs behavior
LightDM becoming visually usable
desktop session settling after login
```

The result is still a major improvement over the previous TCG timing.

---

### Current Boot Service Timing

The latest `systemd-analyze blame` output under KVM showed:

```text
1.136s systemd-random-seed.service
803ms  dev-sr0.device
476ms  dev-loop0.device
474ms  plymouth-start.service
377ms  NetworkManager.service
284ms  systemd-udev-trigger.service
280ms  lightdm.service
272ms  plymouth-quit-wait.service
222ms  systemd-logind.service
169ms  wpa_supplicant.service
162ms  systemd-journald.service
133ms  dbus.service
```

This is now considered healthy for a live ISO booting inside QEMU.

The remaining visible delays are mostly expected:

```text
dev-sr0.device:
    virtual CD-ROM / ISO device

dev-loop0.device:
    loop-mounted SquashFS live filesystem

Plymouth:
    retained for future Omni boot splash customization

NetworkManager:
    retained intentionally for flexible wired/Wi-Fi networking

LightDM:
    required for graphical login
```

No immediate aggressive service trimming is justified based on these numbers.

---

### Critical Chain Result

The latest critical chain showed:

```text
graphical.target @2.043s
└─multi-user.target @2.042s
  └─NetworkManager.service @1.664s +377ms
    └─dbus.service @1.509s +133ms
      └─basic.target @1.498s
```

For LightDM specifically:

```text
lightdm.service +280ms
```

This means LightDM itself is no longer a major boot blocker in KVM mode.

The earlier assumption that LightDM/XFCE startup was very slow was mostly a result of the TCG environment and not the actual service chain.

---

### System Health After Boot

The live QEMU system reported:

```text
0 failed units
```

Memory after login:

```text
Total RAM:      997 MiB
Used:           335 MiB
Free:           372 MiB
Buff/cache:     440 MiB
Available:      662 MiB
Swap:             0 MiB
```

This is acceptable for the current XFCE-based Omni build running with 1 GB RAM.

The memory footprint is not final, but it confirms that the system is usable and not failing under the current test configuration.

---

### Omni CLI Verification Inside Live QEMU

The updated Omni CLI behavior was verified inside the live QEMU environment.

Commands tested:

```bash
which omni
which omni-inspect
omni help
omni version
omni inspect $$
omni inspect 1
omni inspect ab
omni inspect 9999999
```

Confirmed paths:

```text
/usr/bin/omni
/usr/bin/omni-inspect
```

Confirmed CLI version:

```text
Omni CLI v0.1
```

`omni inspect $$` correctly inspected the current user shell without asking for administrator permission.

`omni inspect 1` correctly requested administrator permission internally and then inspected PID 1 successfully, including the executable path:

```text
Path  : /usr/lib/systemd/systemd
Trust : system path
```

Invalid PID input also behaved correctly:

```text
omni inspect ab
→ Error: PID must be a positive number.

omni inspect 9999999
→ Error: could not open /proc/9999999/status
→ Reason: No such file or directory
```

This confirms that the privilege-aware inspect behavior is now working inside the live OS, not only in the development environment.

---

### Plymouth Decision

Plymouth appeared in the boot timing:

```text
474ms plymouth-start.service
272ms plymouth-quit-wait.service
```

Although Plymouth adds some measurable overhead, it was not removed.

Reason:

```text
Plymouth is being kept for the future Omni customization arc.
```

The current plan is to eventually replace the default Debian-style boot experience with an Omni-branded boot splash. Because of that, removing Plymouth now would be premature.

Current status:

```text
Plymouth retained.
Optimization deferred until boot branding direction is decided.
```

If Plymouth remains long-term, it should eventually become part of Omni’s visual identity rather than staying as generic Debian boot splash machinery.

---

### Updated Boot Performance Conclusion

The earlier slow boot results were dominated by QEMU TCG software emulation, not by Omni itself.

Current interpretation:

```text
TCG boot result:
    Useful as a worst-case software emulation test.
    Not representative of normal Omni performance.

KVM boot result:
    Much better development benchmark.
    Current live ISO reaches systemd graphical target quickly.
    Manual stopwatch boot is around 15 seconds.

Future Toshiba install:
    Still required as the real low-end hardware baseline.
```

Therefore, the project should not be optimized based only on TCG results.

---

### Current Status

Completed:

```text
Omni CLI v0.1 works inside live QEMU
omni-inspect works inside live QEMU
Privilege-aware inspect works inside live QEMU
KVM acceleration dramatically improves QEMU boot timing
No failed systemd units after boot
Memory usage is acceptable under 1 GB RAM
Boot timing is now within a reasonable range for the current live ISO
```

Pending:

```text
Commit QEMU runner acceleration changes
Document KVM vs TCG benchmarking distinction in project docs
Optionally disable useless live-session timers
Apply LightDM greeter cleanup to avoid AccountsService warnings
Continue cautious optimization only through dry-run checks
Eventually test installed Omni on the 2 GB Toshiba for real baseline timing
Customize Plymouth/LightDM/XFCE visuals during the planned UI customization phase
```

---

### Lessons Learned

1. QEMU TCG is useful, but it is not a fair performance benchmark for Omni.

2. KVM acceleration should be used by default when available, with TCG kept as a fallback.

3. Boot timing must distinguish between:

   * systemd internal timing
   * QEMU wall-clock timing
   * real hardware timing

4. Live ISO boot overhead from `dev-sr0` and `dev-loop0` should not be confused with installed-system performance.

5. A boot service showing up in `systemd-analyze blame` does not automatically mean it should be removed.

6. Plymouth has measurable cost, but it is retained for future Omni visual customization.

7. Omni optimization should remain evidence-based: measure first, trim second.

# Logbook Entry — Omni OS Development Continuation

**Date / Period:** 11 June 2026
**Project:** Omni OS — Lightweight Debian-based operating system for old hardware
**Phase:** Desktop identity, usability baseline, and preparation for Control Center development

## General objective of this work session

The objective of this session was to continue transforming Omni from a technically bootable Debian/XFCE-based live system into a recognizable, usable, and demonstrable operating system. The previous work established the base build system, the live ISO structure, the chroot workflow, the boot process, Plymouth integration, and the first version of the Omni CLI. This session focused on the next visible and practical layer: desktop identity, user experience, core applications, panel layout, and system measurements.

The main concern was to avoid leaving Omni as a minimal technical build. A system that boots successfully but cannot open a text file, image, PDF, archive, or web page is not usable enough for demonstration. Therefore, the work shifted toward creating a minimal but functional desktop baseline while still preserving the lightweight philosophy of the project.

## Work completed

### 1. Omni desktop identity pass

A dedicated XFCE customization script was created and refined to apply the first full Omni desktop identity pass inside the root filesystem. This script is run from inside the Omni chroot and writes configuration files directly into the live system rootfs.

The script configures both:

* `/etc/skel`, so future users inherit the default Omni desktop configuration.
* `/home/prime`, so the live session user receives the configuration immediately.

The identity pass includes:

* Installing the Omni Paper wallpaper into `/usr/share/backgrounds/omni/`.
* Configuring the LightDM GTK greeter to use the Omni wallpaper.
* Applying the Omni wallpaper to the XFCE desktop.
* Hiding default XFCE desktop icons.
* Setting basic GTK/XFCE font preferences.
* Configuring XFWM4 compositor settings.
* Applying a dark, semi-transparent XFCE Terminal theme using the Omni Paper palette.

The terminal configuration was adjusted to use:

* `Monospace Regular 10` as the terminal font.
* A dark warm background.
* Paper-colored foreground text.
* Burgundy text selection.
* Orange/burgundy cursor accent.
* Transparent background mode with controlled opacity.

The result is a desktop that now visually matches the Omni Paper direction more closely and no longer feels like an untouched default XFCE session.

### 2. LightDM and login screen customization

The LightDM greeter was configured to use the Omni wallpaper and a cleaner login presentation. The previous generic login screen background was replaced by the Omni Paper wallpaper, including the lower-right Omni emblem. This made the system feel branded before the user even reaches the desktop.

The greeter configuration is written to:

```bash
/etc/lightdm/lightdm-gtk-greeter.conf
```

The configuration controls:

* Login screen background.
* Greeter font.
* Icon theme.
* Clock format.
* User image visibility.
* Login screen indicators.

This created a more coherent transition between boot, login, and desktop.

### 3. XFCE panel identity pass

After the desktop wallpaper and terminal identity were working, the next major visual issue was the default XFCE panel and bottom dock. These elements still made the system look like a lightly modified XFCE installation instead of a distinct operating system.

A new panel customization script was created:

```bash
scripts/09-rootfs-xfce-panel-omni.sh
```

This script replaced the default XFCE panel/dock layout with a cleaner single top panel. The bottom dock was removed. The panel now contains:

* Omni O emblem as the Applications/start button.
* Terminal launcher.
* File manager launcher.
* Browser launcher.
* Task list.
* System tray.
* Clock.
* Single session/power launcher.

The Omni O emblem was installed into the system icon path:

```bash
/usr/share/icons/hicolor/scalable/apps/omni-o-emblem.svg
```

and used as the Applications menu icon.

The four separate lock/logout/shutdown/restart buttons were replaced with a single session launcher that opens the existing XFCE session logout dialog. This made the panel cleaner and closer to a traditional desktop layout while still keeping the system functional.

Although the GTK panel color styling did not fully apply as expected, the major visual improvement was successful: the bottom dock was removed, the O emblem became the start button, and the panel became much less default-looking.

### 4. Core application baseline

A minimal usable desktop requires basic applications. To avoid leaving Omni minimal, a new core applications installation script was created:

```bash
scripts/10-rootfs-core-apps.sh
```

The goal was not to install a heavy full desktop suite, but to include enough software for ordinary use and demonstration.

The selected core applications include:

* **Thunar** — file manager.
* **Mousepad** — lightweight text editor.
* **Ristretto** — image viewer.
* **Atril** — PDF/document viewer.
* **Xarchiver** — archive manager.
* **NetSurf GTK** — small lightweight browser.
* **xfce4-screenshooter** — screenshot tool.
* **galculator** — calculator.
* **NetworkManager GNOME tools** — basic network GUI tools.
* **GVFS / udisks2 / thunar-volman** — support for volumes, removable media, and file manager integration.

This gives Omni the practical ability to open common file types, browse files, view images, view PDFs, handle archives, browse the web lightly, and manage basic network settings.

The script also writes MIME defaults so common file types open with the correct applications. This includes defaults for:

* Plain text files.
* Source/code-like text files.
* Images.
* PDFs.
* Archives.
* HTML and web links.
* Directories.

This step was important because installing applications alone is not enough. A usable desktop should also know which application to launch when the user double-clicks a file.

### 5. Cleanup after package installation

After installing packages, cleanup was added to reduce the final ISO size. Since Omni is being built as a live ISO, unnecessary apt cache files, temporary files, and logs would otherwise be baked into the SquashFS filesystem.

The cleanup includes:

```bash
apt-get autoremove --purge -y
apt-get clean
rm -rf /var/lib/apt/lists/*
rm -rf /tmp/*
rm -rf /var/tmp/*
find /var/log -type f -exec truncate -s 0 {} \; 2>/dev/null || true
```

This keeps the image cleaner and avoids shipping avoidable build leftovers.

The tradeoff is that after booting Omni, package installation requires running an update first, which is acceptable and consistent with the Omni CLI workflow.

### 6. ISO size and root filesystem measurements

After adding the desktop identity, panel customization, and core applications, the filesystem was repacked and measured.

Current size results:

```text
Uncompressed rootfs:      1.6 GB
SquashFS filesystem:      534 MB
Final ISO size:           575 MB
```

This increase is normal because Omni now includes a usable XFCE desktop environment, LightDM, NetworkManager, basic applications, document/image/archive support, browser support, and Omni customization assets.

The final ISO size remains acceptable for the scope of the project. The system is no longer a minimal shell-only build; it is now a usable desktop system.

### 7. Boot time measurements

Boot performance was measured using:

```bash
systemd-analyze time
```

Result:

```text
Startup finished in 2.631s (kernel) + 2.240s (userspace) = 4.871s
graphical.target reached after 2.191s in userspace
```

This is a strong result for a graphical live system. It shows that the desktop target is reached quickly and that the added usability layer did not make the system unreasonably slow in the test environment.

Additional service analysis was performed with:

```bash
systemd-analyze blame
systemd-analyze critical-chain
```

The slowest services included:

* `systemd-random-seed.service`
* `dev-sr0.device`
* `udisks2.service`
* `NetworkManager.service`
* `accounts-daemon.service`
* `lightdm.service`
* Plymouth-related shutdown/wait services

These services are expected in a live graphical environment. At this stage, no aggressive optimization was performed because the measured boot time is already acceptable and further optimization could risk breaking useful functionality.

### 8. Memory usage measurement

Memory usage was measured using:

```bash
free -h
```

Result:

```text
Total RAM:        997 MiB
Used RAM:         341 MiB
Free RAM:         304 MiB
Shared:           15 MiB
Buff/cache:       501 MiB
Available RAM:    656 MiB
Swap:             0 B
```

This is acceptable for the project target. On a 1 GB test environment, Omni remains usable with more than half of RAM still available. On the intended Toshiba test machine with 2 GB RAM, the system should have more comfortable headroom.

This result supports the project goal of creating a lightweight desktop environment suitable for old hardware.

## Technical issues encountered and fixes

Several small but important issues were encountered while writing the customization scripts.

### Duplicate XFCE path issue

At one point, the script created paths like:

```bash
/etc/skel/.config/xfce4/xfce4/xfconf/...
```

This happened because the variable:

```bash
SKEL_XFCE="/etc/skel/.config/xfce4"
```

already included `xfce4`, but some later paths added another `/xfce4`.

The fix was to consistently use:

```bash
$SKEL_XFCE/xfconf/xfce-perchannel-xml/...
$PRIME_XFCE/xfconf/xfce-perchannel-xml/...
```

instead of:

```bash
$SKEL_XFCE/xfce4/xfconf/...
```

### Undefined variable issue

The script also briefly used `SKEL_CONFIG` without defining it, causing Bash to stop because the script uses:

```bash
set -euo pipefail
```

The `-u` option correctly detected the undefined variable and prevented silent failure.

The fix was either to define `SKEL_CONFIG` and `PRIME_CONFIG`, or to consistently use `SKEL_XFCE` and `PRIME_XFCE` for XFCE-specific paths.

### Accidental pasted command inside config block

A debug command accidentally ended up inside the LightDM configuration heredoc. This was corrected so that the LightDM config properly begins with:

```ini
[greeter]
background=/usr/share/backgrounds/omni/omni-paper-wallpaper.png
```

### Panel styling limitation

A GTK CSS block was added to style the XFCE panel according to the Omni Paper palette, but the visible panel color did not fully change as expected. This is likely due to XFCE panel CSS specificity or theme behavior.

Because the main visual goal was already achieved through layout changes, the decision was made not to spend more time fighting panel CSS at this stage. The project has more important remaining milestones, especially the Control Center.

## Design decisions made

Several project decisions were clarified during this session.

### Usability over extreme minimalism

A smaller ISO is not useful if the system cannot open ordinary files. Therefore, the project now prioritizes a minimal usable desktop over an artificially tiny image.

The chosen app set is intentionally modest but functional. Omni should be able to handle common student/user tasks immediately after boot.

### Use existing Linux tools instead of reimplementing everything

For future Omni Control Center work, the correct approach is to use existing system tools and services as backends rather than recreating them.

Examples:

* Use `nmcli` / NetworkManager for network information.
* Use `/proc` and existing Omni CLI utilities for process/system inspection.
* Use apt through the Omni CLI for package management.
* Use existing XFCE tools where appropriate.

This keeps Omni realistic, lightweight, and transparent.

### Installer approach reconsidered

The live system has overhead because it runs from SquashFS and an overlay filesystem. For real performance testing on old hardware, an installed system would be better.

A simple “Omni Install Lite” script was discussed as a possible future step. The idea would be to use standard Linux tools such as:

* `lsblk`
* `parted`
* `mkfs.ext4`
* `mount`
* `rsync`
* `blkid`
* `chroot`
* `grub-install`
* `update-grub`

Because destructive disk operations require careful validation, the immediate priority remained the desktop baseline and the Control Center MVP. Installer work should be done carefully, preferably first in QEMU with a fake disk image or on an external drive before touching real internal hardware.

## Current project status

At this point, Omni has:

* A working Debian i386 live rootfs.
* A bootable live ISO.
* GRUB boot configuration.
* Plymouth splash integration.
* LightDM login screen with Omni branding.
* XFCE desktop with Omni wallpaper and hidden desktop icons.
* Omni Paper terminal theme.
* Simplified top panel with Omni O start button.
* Basic usable desktop applications.
* MIME defaults for common file types.
* Omni CLI available in the system.
* Initial performance and size measurements.

The system is no longer only a technical boot build. It is now a recognizable and usable lightweight desktop system.

## Current measurements summary

```text
Uncompressed rootfs:      1.6 GB
SquashFS filesystem:      534 MB
Final ISO size:           575 MB

Boot time:
Startup finished in 2.631s kernel + 2.240s userspace = 4.871s
graphical.target reached after 2.191s in userspace

Memory:
Total RAM:      997 MiB
Used RAM:       341 MiB
Available RAM:  656 MiB
Swap:           0 B
```

## Remaining work

The next priority is the **Omni Control Center MVP**.

The planned Control Center should include:

1. **Home page**

   * Hostname
   * Kernel
   * Architecture
   * Uptime
   * RAM usage
   * Disk usage

2. **Processes / Inspect page**

   * PID input
   * Button to run `omni inspect <pid>`
   * Output display

3. **Network page**

   * NetworkManager status using `nmcli`
   * Device list
   * Active connection information
   * Refresh button

4. **System page**

   * Basic update/upgrade buttons through Omni CLI
   * Possibly shutdown/restart buttons later with confirmation

After the Control Center MVP, the next tasks are:

* Test on the Toshiba machine through live USB.
* Collect real hardware measurements.
* Document QEMU vs real hardware behavior.
* Decide whether to build a safe installer or keep installation as a planned deployment phase.
* Continue preparing the report and screenshots.

## Reflection

This session moved Omni significantly forward. The work was not only visual; it made the system more coherent, more usable, and more demonstrable. The desktop now has an identity, the ISO remains within a reasonable size, boot time is strong, and RAM usage is acceptable for old hardware.

The project still needs the Control Center to fully match the original plan, but the base system is now strong enough to build on. The next work should avoid unnecessary visual polishing and focus on the functional GUI layer, system information display, and real hardware testing.

Logbook Entry — Control Center Integration, Installer, USB Validation, and Toshiba Hardware Success

Date / Period: 16–17 June 2026
Project: Omni OS — Lightweight Debian-based operating system for old hardware
Phase: Control Center MVP, ISO/USB deployment, installer validation, and real Toshiba installation
Status: Major milestone reached: Omni successfully installed and booted from the internal disk of the 2 GB Toshiba target machine.

General objective of this work period

The objective of this work period was to move Omni from a polished live ISO build into a more complete demonstrable operating system with:

a visible Omni Control Center;
an integrated desktop launcher and panel entry;
a minimal installer capable of copying Omni to disk;
a USB image that could boot on real hardware;
corruption checks before destructive installation;
real installation on the Toshiba target machine;
final measurements from the installed system.

Before this phase, Omni already had a working Debian i386 live rootfs, GRUB boot, live-boot/SquashFS structure, XFCE desktop, LightDM login, Plymouth splash, Omni CLI, omni-inspect, basic applications, and the first Omni Paper desktop identity. The remaining important gap was that Omni still needed to prove itself as more than a live/demo image. It had to run on the actual low-spec Toshiba target machine and, ideally, boot from that machine’s internal disk.

This work period therefore focused on turning the current build into something that could be shown as a serious demonstrable OS.

1. Starting point before this phase

At the beginning of this phase, the latest documented state was:

Omni booted successfully as a live ISO.
The system used Debian 12 Bookworm i386 as base.
XFCE launched correctly through LightDM.
The Omni Paper wallpaper and greeter identity were partially configured.
The top panel had been simplified and given an Omni O emblem start button.
A core app baseline had been installed so the system was not minimal.
Omni CLI v0.1 and omni-inspect were already integrated.
KVM testing showed good QEMU boot performance.
The next big task was the Omni Control Center MVP and then Toshiba hardware validation.

The project direction remained consistent with the original architecture:

Debian i386 base
→ GRUB boot
→ Linux kernel + initramfs
→ live-boot / SquashFS
→ XFCE-based Omni Desktop
→ Omni CLI
→ Omni Control Center
→ installer / real hardware validation

The practical priority was to stop adding decorative polish and instead complete the missing functional proof points.

2. Omni Control Center MVP
2.1 Goal

The Control Center was needed as a visible user-facing component of Omni. The project plan defined it as a central PyQt GUI that exposes system information, application actions, inspection tools, network information, and system controls.

The goal was not to build a full settings replacement, but to create a working MVP that proves the concept:

Omni Control Center = PyQt frontend calling existing lightweight tools.

The Control Center should not reimplement Linux internals. Instead, it should read from existing system interfaces or call existing tools:

/etc/os-release
/proc/meminfo
/proc/stat
shutil.disk_usage("/")
systemd-analyze
nmcli
omni inspect
omni install
omni update

This follows the Omni principle:

Use existing Linux mechanisms, but expose them through a calmer, clearer Omni layer.
2.2 Visual design direction

The Control Center design followed the established Omni Paper identity.

The intended visual direction was:

inspired by the Git website;
warm beige paper background;
burgundy Omni branding;
serif headings;
soft bordered panels;
left sidebar navigation;
rectangular tabbed panels;
minimal effects;
serious technical/manual-like appearance;
no neon, glossy, gaming, corporate, or SaaS-dashboard style.

The Control Center was designed to look like it belongs to the same world as the Omni wallpaper, LightDM greeter, terminal palette, and panel emblem.

2.3 UI generation and cleanup

An initial `.ui` layout was prepared using the Omni Paper / Git website visual direction, while the backend logic remained under direct project control.

The initial .ui layout captured part of the intended visual direction:

left sidebar;
Omni title/logo area;
Home, Applications, System, Inspector, Network, About sections;
paper-like background;
Git-style tabs;
burgundy active accents;
wide content area.

However, the initial UI was still a skeleton. It contained placeholder text and required backend wiring, cleanup, and integration.

The .ui file was cleaned and paired with a Python backend file.

Current Control Center files include:

omni_control_center.py
omni_control_center.ui
app_icon.svg
omni-o-emblem-burgundy.svg
2.4 Backend implementation

The Control Center backend was written in Python using PyQt5.

Important implementation choices:

The .ui file is loaded using uic.loadUi().
The application uses QMainWindow.
Navigation buttons are managed with QButtonGroup.
Pages are switched using QStackedWidget.
Section titles/subtitles update dynamically.
Long-running commands are run through QProcess, not blocking calls.
External commands are run asynchronously with timeouts.
An initial `.ui` layout was prepared according to the Omni Paper visual direction, then cleaned and connected to the Python backend.

This is important because a GUI on an old machine must not freeze while waiting for commands like:

systemd-analyze
apt
nmcli
omni inspect

The Control Center includes the following sections.

2.5 Home page

The Home page displays:

device hostname;
OS label;
Debian base label;
desktop environment/session;
current user;
status;
quick action buttons.

The Home page reads lightweight local information and avoids slow startup queries.

Important functions:

refresh_home()
read_os_release()
base_label()

At one point the Control Center still showed:

Debian GNU/Linux 12 (bookworm)

instead of fully advertising itself as Omni. Changing /etc/os-release was considered, but it was not treated as a priority because Omni is technically Debian-based. The safer design decision is:

Keep Debian base identity technically accurate.
Expose Omni identity through the Control Center branding, wallpaper, CLI, panel, installer, and desktop layer.

A future version may add a dedicated /etc/omni-release or Control Center label instead of modifying Debian’s base release files too aggressively.

2.6 Applications page

The Applications page includes:

installed app list;
available app groups;
update status.

The installed list checks whether known application commands exist in PATH. Current known rows include:

NetSurf GTK       Browser
Thunar            File manager
Mousepad          Text editor
Ristretto         Image viewer
Atril             PDF viewer
Xarchiver         Archive manager

The available package groups include:

Browser       → netsurf-gtk
Office tools  → abiword gnumeric
Media player  → parole
Code editor   → geany

The install buttons call:

omni install <package>

or fall back to:

sudo apt install <package>

if omni is not found.

During testing, some package installation attempts initially failed because apt wanted to pull a newer kernel through the linux-image-686-pae meta-package. This created dependency pressure around:

linux-image-6.1.0-49-686-pae
linux-image-686-pae

This was investigated and later handled by removing the kernel meta-package from the rootfs while keeping the concrete working kernel package.

Important distinction:

linux-image-6.1.0-42-686-pae = actual installed working kernel
linux-image-686-pae = moving Debian meta-package that can pull newer kernels

The actual kernel was kept. The meta-package was removed to reduce unwanted future kernel pulls during simple package installation tests.

2.7 System page

The System page includes:

Performance tab;
Boot tab;
Services tab.

The Performance tab reads RAM usage, CPU estimate, disk usage, and uptime.

The Boot tab queries:

systemd-analyze time

but only when the Boot tab is opened. This prevents unnecessary startup delay.

The Services tab checks known unit files such as:

NetworkManager.service
lightdm.service
plymouth.service
ModemManager.service

The Control Center does not try to replace systemctl; it provides a simplified status overview.

2.8 Inspector page

The Inspector page connects to Omni’s existing C-backed process inspection system.

The GUI validates PID input first. If the PID is missing, invalid, or non-positive, the GUI catches the error before calling the CLI.

For normal user-owned processes, it runs:

omni inspect <pid>

as an asynchronous command.

For root-owned processes such as PID 1, it opens a terminal and lets Omni request administrator permission clearly.

Tested behavior:

omni inspect 1

successfully requested administrator permission and produced an Omni Inspect process report for systemd.

This confirmed that the Control Center can call the existing Omni CLI/inspection layer instead of duplicating process-inspection code in Python.

2.9 Network page

The Network page uses NetworkManager as the backend concept.

The status refresh uses:

nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device status

The Control Center then parses Ethernet/Wi-Fi status and active connection information.

This matches the earlier network decision:

NetworkManager is retained for Omni v0.1 because it balances desktop usability, Wi-Fi support, and future Control Center integration.

ConnMan or systemd-networkd may still be revisited later, but not during this final development phase.

2.10 About page

The About section documents:

Omni OS project information;
target hardware;
desktop base;
backend philosophy;
development phase.

This is useful for presentation because it makes the project’s goals visible inside the system itself.

3. Control Center installation into Omni
3.1 Installer script for Control Center

A new script was created to install the Control Center into the Omni rootfs:

scripts/11-rootfs-control-center.sh

The goal of the script was to copy the Control Center files into a system location, create an executable launcher, install a .desktop file, add the app icon, and pin it to the XFCE panel.

A first run failed because the script expected:

/opt/omni-control-center-src/main.py

but the actual file layout used:

omni_control_center.py
omni_control_center.ui
app_icon.svg

This was fixed by aligning the script with the real file names and locations.

Lesson:

Integration scripts must match the real project layout, not an assumed placeholder layout.
3.2 App icon integration

An application icon was added and included in the installation logic.

The icon was installed into the system icon path and referenced by the desktop launcher.

The Control Center now appears as a real Omni application instead of a loose Python script.

3.3 Panel pinning

The Control Center was pinned to the top XFCE panel next to the Omni O start button and other launchers.

This made it part of the desktop identity and allowed the user to open it directly from the panel.

Panel state after integration:

Omni O start button
Terminal launcher
File manager launcher
Browser launcher
Omni Control Center launcher
Task list
System tray
Clock
Session/power launcher

This made the desktop feel more like a coherent Omni environment rather than a default XFCE session.

4. Desktop and wallpaper portability issue
4.1 Problem

The Omni wallpaper worked correctly in QEMU, but when booted on the Toshiba, the desktop wallpaper fell back to the default Debian/XFCE wallpaper.

The LightDM greeter wallpaper still worked. The issue affected the desktop after login.

This was traced to XFCE storing wallpaper configuration per monitor/output name.

The original wallpaper config used a QEMU-specific monitor name:

monitorVirtual-1

On the Toshiba laptop screen, the output name was different, likely:

LVDS-1
LVDS1

Therefore XFCE did not apply the configured wallpaper to the Toshiba screen and fell back to Debian defaults.

4.2 Fix

The original desktop identity script was patched instead of adding a one-off Toshiba-specific workaround.

The XFCE desktop wallpaper XML was updated to include several likely output names:

monitorVirtual-1
monitorVirtual1
monitorLVDS-1
monitorLVDS1
monitoreDP-1
monitoreDP1
monitorVGA-1
monitorVGA1
monitorHDMI-1
monitorHDMI1

This makes the config work across:

QEMU virtual display;
old laptop LVDS panels;
newer laptop eDP panels;
VGA outputs;
common HDMI output names.

The patch was added to:

scripts/08-rootfs-xfce-omni.sh

After rebuilding and testing, the Toshiba internal display correctly used the Omni wallpaper.

4.3 Remaining limitation

When HDMI was later tested, the external display still showed the default Debian wallpaper in some modes.

This is not a core failure. It is another XFCE per-output wallpaper issue. The likely cause is that the HDMI output name or screen arrangement differed from the static set.

A future robust solution is to add a small dynamic script that runs:

xrandr --query

then applies the Omni wallpaper to all currently connected outputs using:

xfconf-query

This was intentionally deferred because the core installation and validation tasks were more important.

Status:

Laptop internal display wallpaper fixed.
HDMI external wallpaper fallback noted as minor polish issue.
5. Installer design and implementation
5.1 Goal

The project plan included an installer milestone. Because a full graphical installer was outside the scope of the current project phase, a simpler installer was built:

omni-install-lite

This is a Bash-based installer intended for BIOS/legacy systems.

The goal was not to create a universal production installer. The goal was to prove that Omni can be copied from live media to a disk and boot independently.

5.2 Installer scope

The installer is intentionally simple and destructive.

It assumes:

single target disk
BIOS/legacy boot
MBR partition table
one ext4 root partition
GRUB installed to MBR

It does not currently support:

dual boot
UEFI-only systems
manual partitioning
encrypted disks
separate /home
graphical install wizard
automatic user creation wizard

This is acceptable for the current version because the target machine is an old BIOS/legacy Toshiba and the test disk was available for full-disk installation.

5.3 Installer tool dependencies

The required tools were checked:

lsblk
parted
mkfs.ext4
rsync
blkid
grub-install

A confusing issue appeared when command -v grub-install returned nothing as the normal user. This was because grub-install lives in /usr/sbin, which may not be in a normal user’s PATH.

Running the check as root showed:

/usr/sbin/grub-install

Lesson:

Some system administration tools live in /usr/sbin and may only appear in root’s PATH.
A missing command in normal user PATH does not always mean the package is missing.
5.4 Installer syntax issue

While installing the script into the rootfs, Bash reported:

warning: here-document delimited by end-of-file
syntax error: unexpected end of file

This came from the heredoc used to write the installed GRUB config. The heredoc delimiter was mismatched or malformed.

The GRUB configuration block was fixed so the heredoc opened and closed cleanly.

After fixing, the installer script passed syntax validation and installed into:

/usr/sbin/omni-install-lite

A usage-only check confirmed the script was available:

sudo /usr/sbin/omni-install-lite

It correctly printed usage instead of running destructive operations when no disk argument was supplied.

5.5 Installer behavior

The installer performs the following sequence:

Prints available disks.
Requires the user to specify a target disk.
Warns that the entire disk will be erased.
Requires exact confirmation:
INSTALL OMNI
Unmounts any mounted target partitions.
Creates a new MBR partition table.
Creates one ext4 root partition.
Formats it as ext4 with label:
OMNI_ROOT
Mounts the new target root filesystem.
Copies Omni system files from the live/root system to the target using rsync.
Creates required runtime directories.
Writes /etc/fstab using the target partition UUID.
Copies kernel and initrd to the installed /boot.
Installs GRUB to the target disk using:
grub-install --target=i386-pc
Writes GRUB configuration.
Syncs writes to disk.
Unmounts the target.
Reports installation complete.

The installer is intentionally explicit and cautious, especially around target disk confirmation.

6. Kernel/meta-package cleanup
6.1 Problem

During package installation experiments, apt tried to pull a newer kernel package through the generic meta-package:

linux-image-686-pae

This created dependency friction around:

linux-image-6.1.0-49-686-pae

However, Omni’s built and tested kernel was:

linux-image-6.1.0-42-686-pae

The rootfs itself still contained the tested kernel and initrd. The newer kernel seen in one live/demo environment came from an apt upgrade performed during that runtime session, not from the rootfs build unless committed back into it.

6.2 Decision

The concrete tested kernel package was kept:

linux-image-6.1.0-42-686-pae

The moving meta-package was removed:

linux-image-686-pae

After removal, only the concrete kernel package remained installed in the chroot/rootfs.

Reasoning:

The concrete kernel is what Omni boots and validates.
The meta-package is only a pointer to whatever Debian currently considers latest.
Removing the meta-package avoids unexpected kernel pulls during simple app installs.

This was especially important because the project needed stable reproducible behavior more than automatic kernel advancement.

6.3 Note about future updates

Removing the meta-package does not prevent all future updates. The system can still install packages. It simply avoids apt treating kernel replacement as a side effect of unrelated app installs.

Future kernel upgrades should be done deliberately, tested, and documented instead of being pulled in accidentally during unrelated package operations.

7. ISO rebuild and Rufus issue
7.1 Problem

After rebuilding the ISO, QEMU could boot it correctly as a virtual CD-ROM using:

-cdrom build/omni-live.iso

However, Rufus rejected the image with an error indicating that the image was unsupported or used a boot compression method not supported by Rufus.

The ISO size itself was normal. The problem was not that the ISO was compressed or too small.

7.2 Cause

The original ISO was bootable enough as a CD/El Torito image for QEMU, but it was not packaged in a USB-friendly hybrid way that Rufus accepted.

Important distinction:

QEMU -cdrom boot success
does not automatically mean
Rufus USB writing compatibility

QEMU was treating the image as a virtual optical disc. Rufus needed an image layout it could write to USB reliably.

7.3 Fix

The ISO was rebuilt with:

grub-mkrescue -o build/omni-live-usb.iso iso

This produced a Rufus-friendly GRUB rescue/hybrid ISO.

Rufus then accepted:

omni-live-usb.iso

with settings:

Partition scheme: MBR
Target system: BIOS or UEFI-CSM
Mode: DD mode

DD mode was chosen because it writes the ISO image sector-by-sector to the USB, preserving the exact boot structure instead of trying to reinterpret and rebuild it.

Lesson:

For custom live Linux ISOs, DD mode is safer than ISO extraction mode.
8. Toshiba live USB validation
8.1 First Toshiba boot

The Toshiba successfully reached the Omni GRUB menu from USB. The selected entry was:

Omni OS (Live desktop)

The system then showed:

Omni Plymouth splash;
LightDM greeter with Omni wallpaper;
Omni desktop session;
top panel with Omni O start button;
Control Center launcher;
terminal;
Omni CLI.

This confirmed that the live image could boot on the real Toshiba hardware.

8.2 Initial live medium corruption issue

During the first Toshiba live session, some commands failed with:

Input/output error

Examples included:

findmnt /
lsblk
head -5 /proc/mounts

Kernel logs showed repeated messages like:

SQUASHFS error: Unable to read page
SQUASHFS error: Unable to read fragment cache entry
I/O error, dev loop0

This was not interpreted as missing commands. It meant the binaries existed, but the live SquashFS layer could not reliably read some compressed blocks from the USB.

The likely causes were:

bad USB write
flaky USB stick
old USB controller issue
USB port issue
corrupted live medium read

Critical decision:

Do not run the installer from a live session with SquashFS read errors.

Installing from a corrupted live medium could copy a broken system to disk.

8.3 USB rewrite and second validation

The USB was rewritten using the corrected omni-live-usb.iso in Rufus DD mode.

On the next Toshiba live boot, corruption checks were performed before continuing.

Checks included:

sudo journalctl -k -b --no-pager | grep -iE 'squashfs|i/o error|buffer i/o|blk_update|failed to read|usb.*reset' | tail -80
lsblk -f
lsblk
findmnt /
head -5 /proc/mounts
sudo /usr/sbin/omni-install-lite
sudo sha256sum /run/live/medium/live/filesystem.squashfs

The new session was clean:

no repeated SquashFS read errors;
lsblk worked;
findmnt worked;
/proc/mounts was readable;
installer usage printed correctly;
sha256sum completed successfully for the live filesystem.squashfs.

The hash completed as:

5bf79753cedea7a6fb7a393500a25df7874394dfccfca36e454efff60af83550

This proved that the full live SquashFS image could be read from the USB.

Conclusion:

The second live USB session was trustworthy enough for installation testing.
9. Toshiba disk identification before installation

Before installing, disk layout was checked carefully.

The Toshiba internal disk appeared as:

/dev/sda

Size:

298.1G

Existing partitions:

sda1 100M
sda2 97.6G
sda3 200.4G

They were NTFS / Windows-related partitions.

The USB live medium appeared as:

/dev/sdb

Size:

29.3G

Mounted as the live medium.

There was also a zero-byte device:

/dev/sdc 0B

This was ignored, likely an empty card reader or device stub.

Final target decision:

/dev/sda = internal Toshiba disk = installation target
/dev/sdb = Omni USB live medium = must not be overwritten
10. Toshiba installation
10.1 Installer execution

After confirming the live medium was clean and the target disk was correct, the installer was run:

sudo /usr/sbin/omni-install-lite /dev/sda

The installer displayed the selected target:

Target disk selected:
/dev/sda

It warned that the entire disk would be erased.

Exact confirmation was entered:

INSTALL OMNI

The installer then proceeded.

10.2 Installer actions observed

The installer performed the expected operations:

unmounted target disk partitions;
created a new MBR partition table;
created one ext4 root partition;
formatted /dev/sda1 as ext4;
mounted the target system;
copied Omni system files to target disk;
created runtime directories;
wrote /etc/fstab;
copied kernel and initrd;
installed GRUB to /dev/sda;
wrote GRUB configuration;
synced writes to disk;
unmounted the target;
reported installation complete.

The GRUB install completed successfully:

Installing for i386-pc platform.
Installation finished. No error reported.

The installer finished with:

[+] Omni installation complete.
You may now reboot and boot from:
/dev/sda

This completed the first real installation of Omni to the Toshiba internal disk.

11. First installed boot

After installation, the system was rebooted.

A follow-up boot was performed after removing the USB to confirm that the system could start directly from the internal disk.

Result:

Omni booted successfully from the internal Toshiba disk.

This is the major milestone of the project so far.

It proves:

Omni is not only a live ISO.
Omni can be installed to disk.
Omni can boot independently from old target hardware.
12. Installed Toshiba verification

After booting from the internal disk, verification commands were run.

12.1 Root filesystem

Command:

findmnt /

Result:

/  /dev/sda1  ext4  rw,noatime

This confirms the system root is the internal disk partition, not the live USB overlay.

12.2 Disk layout

Command:

lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS

Result:

sda       298.1G disk
└─sda1    298.1G part ext4 OMNI_ROOT /

This confirms the installer produced one ext4 root partition labeled:

OMNI_ROOT

and mounted it as /.

12.3 Kernel

Command:

uname -r

Result:

6.1.0-42-686-pae

This confirms the installed system is using the expected tested Debian i386 PAE kernel.

12.4 Memory usage

Command:

free -h

Result:

Total RAM:      2.0 GiB
Used RAM:       454 MiB
Free RAM:       1.5 GiB
Buff/cache:     254 MiB
Available RAM:  1.5 GiB
Swap:           0 B

Interpretation:

Omni is usable on the 2 GB Toshiba target machine with substantial RAM headroom remaining. The installed system avoids live overlay overhead and runs comfortably within the project’s intended RAM range.

12.5 Boot time on installed Toshiba

Command:

systemd-analyze time

Result:

Startup finished in 12.136s (kernel) + 11.873s (userspace) = 24.009s
graphical.target reached after 11.743s in userspace.

Interpretation:

This is the first important real-hardware installed-system boot metric.

It should be treated as more meaningful than earlier QEMU live ISO measurements because:

QEMU KVM = useful development benchmark
QEMU TCG = software emulation stress test
Live USB = includes USB/SquashFS/overlay overhead
Installed Toshiba = real target hardware baseline

This installed Toshiba result directly supports the project’s goal.

12.6 Omni CLI

Command:

omni version

Result:

Omni CLI v0.1

This confirms Omni CLI is present and functional in the installed system.

12.7 Omni Inspect

Command:

omni inspect 1

Behavior:

Omni requested administrator permission.
After sudo authentication, it produced a process report for PID 1.

Observed details included:

PID: 1
Name: systemd
State: S (sleeping)
UID: 0
Username: root
Executable path: /usr/lib/systemd/systemd
Trust: system path
Command: /sbin/init splash

This confirms omni-inspect and the privilege-aware Omni CLI wrapper work on the installed Toshiba system, not only in QEMU/live mode.

12.8 Control Center on installed Toshiba

The Omni Control Center opened successfully on the installed Toshiba system.

The Control Center displayed the system sections and remained responsive. The Boot tab displayed the measured installed boot time.

The Inspector page was also used to run a process inspection flow.

This confirms:

PyQt5 Control Center works on the target machine.
The .ui file loads.
The app icon/launcher integration works.
The panel launcher opens the Control Center.
The backend can call Omni CLI tools.
13. HDMI / external display test

An HDMI external monitor was connected to the Toshiba.

Result:

External display worked.
XFCE display settings opened.
Mirroring/extension options were available.
The external monitor showed the default Debian/XFCE wallpaper instead of the Omni wallpaper.

This is the same class of issue as the earlier Toshiba internal wallpaper fallback: XFCE stores wallpaper settings per output name and display arrangement.

Status:

HDMI output works.
Wallpaper fallback on HDMI noted.
Deferred to a future improvement stage.

Future fix:

Add dynamic wallpaper refresh using xrandr + xfconf-query for all connected outputs.

This would be a polish improvement, not a core functionality requirement.

14. Current measurements summary
Live/QEMU measurements from previous phase
Uncompressed rootfs:      ~1.6–1.7 GB
SquashFS filesystem:      ~534–572 MB depending on rebuild
USB ISO:                  ~575–613 MB depending on build method
QEMU KVM systemd time:     around 4.8s in earlier test
QEMU manual boot:          around 15s in KVM test
Installed Toshiba measurements
Target machine:            Toshiba laptop
RAM:                       2.0 GiB
Installed disk:             /dev/sda
Root partition:             /dev/sda1
Root filesystem:            ext4
Root label:                 OMNI_ROOT
Kernel:                     6.1.0-42-686-pae
Root mount:                 /dev/sda1 on /
RAM used after boot:        ~454 MiB
Available RAM:              ~1.5 GiB
Boot time:                  24.009s total
Graphical target:           11.743s userspace
Omni CLI:                   v0.1 working
Omni Inspect:               working
Control Center:             working
15. What this phase proves

This phase proves several major project claims.

15.1 Omni can boot on old hardware

The Toshiba reached GRUB, Plymouth, LightDM, XFCE desktop, and Control Center.

This validates the hardware compatibility direction.

15.2 Omni is usable within 2 GB RAM

The installed system used around 454 MiB after boot, leaving around 1.5 GiB available.

This supports the old-hardware target.

15.3 Omni can be installed

The new omni-install-lite script successfully copied the live system to disk, installed GRUB, wrote fstab, and produced a bootable internal installation.

This satisfies the installer milestone.

15.4 Omni has a real user-facing layer

The system now includes:

Omni desktop identity;
Omni O panel launcher;
Omni Control Center;
Omni CLI;
Omni Inspect.

This makes Omni more than Debian XFCE with a wallpaper.

15.5 The architecture is coherent

The system now follows the intended layered design:

Debian base
→ Omni Desktop
→ Omni CLI
→ C inspection utility
→ PyQt Control Center
→ installer
→ real hardware validation
16. Problems encountered and lessons learned
16.1 QEMU success does not guarantee Rufus compatibility

The first ISO booted in QEMU but was rejected by Rufus.

Lesson:

CD-bootable ISO and USB-friendly ISO are not always the same thing.

Fix:

Use grub-mkrescue for the USB-targeted ISO.
Use Rufus DD mode for writing custom Linux images.
16.2 Live USB corruption must be treated seriously

The first Toshiba live USB session had SquashFS read errors.

Lesson:

If loop0 / SquashFS read errors appear, do not install from that live session.

Fix:

Rewrite USB.
Use DD mode.
Check journal logs.
Check lsblk/findmnt/head.
Run sha256sum on filesystem.squashfs before installing.
16.3 XFCE wallpaper config is monitor-specific

QEMU, laptop display, and HDMI can all use different output names.

Lesson:

Hardcoding monitorVirtual-1 only works in QEMU.

Fix applied:

Add multiple likely monitor names to xfce4-desktop.xml.

Future improvement:

Use dynamic xrandr + xfconf-query script.
16.4 Root PATH and user PATH are different

grub-install initially looked missing, but it existed in /usr/sbin.

Lesson:

Check administrative commands as root before assuming they are missing.
16.5 Heredocs are fragile in installer scripts

The installer failed once because the GRUB config heredoc was not closed correctly.

Lesson:

Always run bash -n on installer scripts before copying them into rootfs.
16.6 Kernel meta-packages can cause unwanted changes

The moving package linux-image-686-pae can pull newer kernels unexpectedly.

Lesson:

For a demo OS, pin behavior around a tested concrete kernel unless a kernel upgrade is intentional.

Decision:

Keep linux-image-6.1.0-42-686-pae.
Remove linux-image-686-pae meta-package.
16.7 Installed-system metrics matter more than live ISO metrics

The live ISO is useful for development and installation, but it includes overhead:

USB reads
SquashFS
loop device
overlay filesystem
tmpfs upper layer

Installed Toshiba metrics are more relevant for the final report.

17. Current project status after this phase

Completed:

Omni Control Center MVP created
Control Center backend implemented in PyQt5
Control Center uses .ui file and app icon
Control Center integrated into rootfs
Control Center launcher added to panel
Omni desktop wallpaper fixed for Toshiba internal display
Omni installer lite created
Installer dependency checks performed
Installer syntax bug fixed
Installer installed to /usr/sbin/omni-install-lite
USB-friendly ISO created with grub-mkrescue
Rufus accepted omni-live-usb.iso
USB written in DD mode
Toshiba live boot tested
First corrupted USB session detected and rejected safely
Second USB session validated with sha256sum
Toshiba internal disk identified safely
Omni installed to Toshiba /dev/sda
GRUB installed successfully
Toshiba booted Omni from internal disk
Installed root verified as /dev/sda1 ext4 OMNI_ROOT
Kernel verified as 6.1.0-42-686-pae
Installed RAM usage measured
Installed boot time measured
Omni CLI v0.1 verified on installed hardware
omni inspect 1 verified on installed hardware
Control Center verified on installed hardware
HDMI output tested

Pending / known limitations:

HDMI/external monitor wallpaper fallback still needs dynamic output handling
Control Center is MVP, not a full settings suite
Applications install buttons need more testing after package metadata refresh
No graphical installer yet
Installer is destructive and BIOS/legacy focused
No dual-boot support
No UEFI install path
No first-boot user creation wizard
OS release branding still exposes Debian base in some places
No full localization layer
No package ownership/trust verification yet in omni-inspect
No comparison benchmark against another distro yet
18. Final conclusion for this phase

This was the most important validation phase so far.

Omni is no longer only:

a rootfs
a QEMU live ISO
a customized XFCE session

It is now:

a bootable live USB
a working installed OS on old Toshiba hardware
a system with its own desktop identity
a system with a Control Center
a system with its own CLI
a system with a C-backed inspection utility
a system with a working installer

The Toshiba result is especially important for the report because the project’s core promise is old-hardware usability. The installed system reached the graphical desktop, used roughly 454 MiB of RAM on a 2 GiB machine, booted in about 24 seconds, and ran Omni CLI, Omni Inspect, and Omni Control Center successfully.

This is strong evidence that the Omni approach is technically viable within the project constraints.

The next work should shift from building new core features to:

committing the project state
organizing screenshots
updating documentation
writing the report
preparing the defense narrative

At this point, the OS should not be aggressively modified unless a change is necessary for the report or demo stability.
