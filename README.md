# Tiny Arch-based OS (working name: Café OS / Espresso OS)

A from-scratch, LFS-style build: custom kernel + custom BusyBox + initramfs,
booted by GRUB on both legacy BIOS and UEFI. Built inside an Arch Linux VM.

## Missions (every decision must respect these)
1. **Backwards compatible** — x86_64 baseline (x86-64-v1), BIOS-first, low RAM.
2. **Smallest shell-only mode** — target ISO 50–100 MB, runs from RAM.
3. **Slim custom GUI later** — separate layer, never bloats the core.

## Editions
| Edition | Contents |
|---|---|
| Tiny (core) | kernel + BusyBox (ash = `sh`), optional bash |
| Pentest | core + 15–20 curated tools + own repo (RedTail-X, KRR) |
| GUI | core + Hyprland (Wayland), ASCII-Magic aesthetic |

## Phases
0. Build VM (VirtualBox) — `docs/00-build-vm.md`
1. Skeleton: kernel + BusyBox + initramfs + hybrid ISO (ISOLINUX + EFISTUB) ✅
2. Firmware: microcode (Intel/AMD), minimal linux-firmware, open GPU generics
3. Shells: BusyBox ash, optional bash, ASCII TTY polish
4. Kernel customization
5. Own packages: RedTail-X (DarkRock), KRR
6. Pentest layer
7. GUI
8. Branding + installer

## Layout
```
docs/            guides per phase
scripts/         POSIX sh build scripts (run inside the Arch VM)
config/kernel/   kernel .config fragments
config/busybox/  BusyBox .config
rootfs/          files copied into the initramfs
out/             build output (ignored)
```
