# Guided installer plan (Phase 8) — inspired by AUI (helmuthdu/aui)

Written in POSIX sh so it runs on BusyBox ash (Core) and bash (Pentest/GUI).
Numbered menus like AUI's `fifo`; every step can be re-run; nothing touches
a disk until a final "Write changes? [y/N]" confirmation.

## Flow
1. Keymap, language, timezone
2. Detect firmware: BIOS or UEFI (`/sys/firmware/efi` exists?)
3. Pick disk → scheme:
   - Auto: UEFI = GPT + 512 MB FAT32 ESP + ext4 root; BIOS = MBR + ext4 root
   - Auto + LUKS encryption
   - Manual (fdisk/cfdisk)
4. Swap: none / swapfile / partition
5. Edition-specific install:
   - **Core**: copy kernel to disk, install boot entry (frugal install —
     still runs from RAM, disk holds /home + persistence)
   - **Pentest / GUI**: full Arch-style install (pacstrap from our repo)
6. Bootloader: per edition (Core = EXTLINUX (BIOS, the disk version of ISOLINUX) + EFISTUB (UEFI), Pentest = Limine,
   GUI = TBD)
7. Hostname, user, password (typed by the user at install time only)
8. Summary screen → confirm → install → reboot

## Open decisions
- [x] Encryption offered on Core: yes (needs dm-crypt in kernel + static cryptsetup, ~1-2 MB, only on the installed system)
- [x] Dual-boot with Windows: yes (reuse existing ESP, never format it; warn about BitLocker, Fast Startup, Secure Boot; shrink Windows from Windows Disk Management first)
- [x] Plain text menus (no dialog dependency)
