# Phase 0 — Arch build VM (VirtualBox)

## 1. Get the tools (on Windows)
- VirtualBox: https://www.virtualbox.org/
- Arch ISO: https://archlinux.org/download/ (verify the checksum/signature)

## 2. Create the build VM
| Setting | Value |
|---|---|
| Type | Linux / Arch Linux (64-bit) |
| RAM | 4–8 GB |
| CPUs | 4+ (kernel builds love cores) |
| Disk | 40 GB, dynamic |
| Firmware | System → Enable EFI (optional for the build VM) |
| Network | NAT |

Boot the Arch ISO and install a minimal system (`archinstall` is fine here —
this VM is just the workshop, not the product). Install:

```sh
pacman -S --needed base-devel git bc cpio xz zstd flex bison elfutils \
  openssl perl ncurses syslinux limine xorriso mtools dosfstools libisoburn
```

Take a **snapshot** once it's set up ("clean-build-host").

## 3. Get this project into the VM
Easiest: push this folder to a private git repo and clone it in the VM, or use
a VirtualBox Shared Folder (Devices → Shared Folders).

## 4. Test VMs (for booting the ISO we produce)
Create two tiny VMs, **no disk needed**, ISO attached as optical drive:

| VM | Firmware | RAM | Purpose |
|---|---|---|---|
| test-bios | EFI **off** (legacy BIOS) | 256 MB | Mission 1 baseline |
| test-uefi | EFI **on** | 256 MB | UEFI path |

Lower RAM (128 MB) later to prove the "tiny" target.
