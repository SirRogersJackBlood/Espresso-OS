#!/bin/sh
# Core ISO: ISOLINUX for BIOS + EFISTUB (kernel as BOOTX64.EFI) for UEFI.
# Hybrid: boots from CD or USB stick on either firmware.
set -eu
. "$(dirname "$0")/config.sh"

SYSLINUX=/usr/lib/syslinux/bios
ISO="$OUT/iso"
[ -f "$OUT/vmlinuz" ] || { echo "Run 03-kernel.sh first"; exit 1; }

rm -rf "$ISO"
mkdir -p "$ISO/boot" "$ISO/isolinux"
cp "$OUT/vmlinuz" "$ISO/boot/vmlinuz"

# Optional RedSquash network pack: Core finds /net.rsq on the medium,
# reassembles the SquashFS from its shares, and mounts it.
if [ "$CORE_NET" = 1 ] && [ -d "$OUT/net.rsq" ]; then
    cp -r "$OUT/net.rsq" "$ISO/net.rsq"
    log "Including net.rsq ($(du -sh "$OUT/net.rsq" | cut -f1))"
fi

log "BIOS: ISOLINUX"
cp "$SYSLINUX/isolinux.bin" "$SYSLINUX/ldlinux.c32" "$ISO/isolinux/"
cat > "$ISO/isolinux/isolinux.cfg" <<'EOF'
DEFAULT core
PROMPT 0
TIMEOUT 0
LABEL core
  KERNEL /boot/vmlinuz
EOF

log "UEFI: EFISTUB in a FAT image"
# Kernel is stored twice (ISO tree for ISOLINUX + FAT for UEFI). Unavoidable:
# BIOS loaders read ISO9660, UEFI firmware reads only FAT. See docs/notes-size.md
KB=$(( $(du -k "$OUT/vmlinuz" | cut -f1) + 512 ))
rm -f "$ISO/efiboot.img"
mkfs.fat -C -n EFIBOOT "$ISO/efiboot.img" "$KB" >/dev/null
mmd   -i "$ISO/efiboot.img" ::/EFI ::/EFI/BOOT
mcopy -i "$ISO/efiboot.img" "$OUT/vmlinuz" ::/EFI/BOOT/BOOTX64.EFI

# Also place BOOTX64.EFI in the ISO9660 tree so a USB stick written by the
# "copy the ISO filesystem" method (and picky UEFI firmware) finds the ESP path.
mkdir -p "$ISO/EFI/BOOT"
cp "$OUT/vmlinuz" "$ISO/EFI/BOOT/BOOTX64.EFI"

log "Writing hybrid ISO"
NAME="$OUT/$EDITION.iso"
xorriso -as mkisofs -o "$NAME" -V "$ISO_LABEL" \
    -isohybrid-mbr "$SYSLINUX/isohdpfx.bin" \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot \
    -e efiboot.img -no-emul-boot -isohybrid-gpt-basdat \
    "$ISO"

# stat, not du: du misreports on the Windows drvfs mount under WSL.
log "Done: $NAME ($(( $(stat -c%s "$NAME") / 1048576 )) MiB)"
