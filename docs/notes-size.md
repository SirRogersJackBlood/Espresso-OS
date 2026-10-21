# Size notes (Core)

## Why the kernel is stored twice
- BIOS path: ISOLINUX can only read the ISO 9660 filesystem → needs `/boot/vmlinuz`.
- UEFI path: firmware can only read FAT → needs `EFI/BOOT/BOOTX64.EFI` inside `efiboot.img`.
- No standard tool makes one file visible to both filesystems. Exotic overlap
  hacks exist but are fragile on old firmware (violates Mission 1).

Cost: one extra kernel (~3 MB). Ways to shrink it instead:
1. Make the kernel smaller (fewer drivers, already xz-compressed) — shrinks both copies.
2. Smaller BusyBox (custom config, musl instead of glibc static).
3. Accept a UEFI-menu-capable single loader (Limine) — rejected for Core by choice.
