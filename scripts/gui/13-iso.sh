#!/bin/sh
# Café OS GUI edition — step 4: build the live-boot ISO.
# A mkinitcpio 'cafelive' hook finds the medium, mounts LiveOS/airootfs.sfs, lays
# a tmpfs overlay over it (writable live system), and switch_roots in.
# BIOS/ISOLINUX for now; UEFI is a follow-up.
set -eu
GUI_ROOT="${GUI_ROOT:-/root/cafeos-gui-root}"
OUT="${OUT:-/mnt/c/Users/Support/Documents/Arch/out}"
SYSLINUX="${SYSLINUX:-/usr/lib/syslinux/bios}"
log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
R="$GUI_ROOT"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ASSETS="${ASSETS:-$SCRIPT_DIR/assets}"
[ -f "$OUT/gui/LiveOS/airootfs.sfs" ] || { echo "run 12-squash.sh first"; exit 1; }

KVER=$(ls "$R/usr/lib/modules" | head -1)
log "kernel: $KVER"

log "installing cafelive mkinitcpio hook"
cat > "$R/usr/lib/initcpio/install/cafelive" <<'EOF'
#!/bin/bash
build() {
    local m
    for m in loop squashfs overlay isofs cdrom sr_mod sd_mod ahci ata_piix \
             ata_generic pata_acpi usb_storage uas vfat nls_cp437 nls_iso8859-1; do
        add_module "$m" 2>/dev/null || true
    done
    add_runscript
}
help() { echo "Café OS live: mount squashfs under a tmpfs overlay"; }
EOF
cat > "$R/usr/lib/initcpio/hooks/cafelive" <<'EOF'
run_hook() {
    mount_handler="cafe_mount_handler"
}
cafe_mount_handler() {
    local newroot="$1" dev
    command -v udevadm >/dev/null 2>&1 && udevadm settle --timeout=20 2>/dev/null
    mkdir -p /run/live/medium /run/live/sfs /run/live/cow
    for dev in /dev/sr0 /dev/sr1 /dev/sda /dev/sda1 /dev/sdb /dev/sdb1; do
        [ -b "$dev" ] || continue
        mount -o ro "$dev" /run/live/medium 2>/dev/null || continue
        [ -f /run/live/medium/LiveOS/airootfs.sfs ] && break
        umount /run/live/medium 2>/dev/null || true
    done
    if [ ! -f /run/live/medium/LiveOS/airootfs.sfs ]; then
        echo "cafelive: LiveOS/airootfs.sfs not found on any medium"
        launch_interactive_shell
    fi
    mount -o ro /run/live/medium/LiveOS/airootfs.sfs /run/live/sfs
    mount -t tmpfs -o "size=75%" tmpfs /run/live/cow
    mkdir -p /run/live/cow/upper /run/live/cow/work
    mount -t overlay overlay \
        -o lowerdir=/run/live/sfs,upperdir=/run/live/cow/upper,workdir=/run/live/cow/work \
        "$newroot"
}
EOF

log "generating live initramfs"
cat > "$R/cafelive.conf" <<'EOF'
MODULES=()
BINARIES=()
FILES=()
HOOKS=(base udev modconf block cafelive)
COMPRESSION="zstd"
EOF
# arch-chroot sets up /proc /sys /dev /run that mkinitcpio needs.
arch-chroot "$R" mkinitcpio -c /cafelive.conf -g "/boot/initramfs-cafelive.img" -k "$KVER"
rm -f "$R/cafelive.conf"

log "assembling ISO tree"
ISO="$OUT/gui/iso"
rm -rf "$ISO"
mkdir -p "$ISO/boot" "$ISO/isolinux" "$ISO/LiveOS"
cp "$R/boot/vmlinuz-linux"            "$ISO/boot/vmlinuz"
cp "$R/boot/initramfs-cafelive.img"   "$ISO/boot/initramfs.img"
cp "$OUT/gui/LiveOS/airootfs.sfs"     "$ISO/LiveOS/airootfs.sfs"

# Graphical BIOS menu (vesamenu) over the café OS espresso splash.
cp "$SYSLINUX/isolinux.bin" "$SYSLINUX/ldlinux.c32" \
   "$SYSLINUX/vesamenu.c32" "$SYSLINUX/libcom32.c32" "$SYSLINUX/libutil.c32" \
   "$ISO/isolinux/"
cp "$ASSETS/boot-splash.png" "$ISO/isolinux/splash.png"
cat > "$ISO/isolinux/isolinux.cfg" <<'EOF'
UI vesamenu.c32
DEFAULT gui
TIMEOUT 50
MENU BACKGROUND splash.png
MENU RESOLUTION 640 480

# Amber-on-espresso styling (colors are AARRGGBB).
MENU COLOR sel         7;37;40   #ff120d08 #ffcc8844 all
MENU COLOR unsel       37;40     #ffe8d6bc #00000000 std
MENU COLOR hotkey      1;37;40   #fff0c88c #00000000 std
MENU COLOR hotsel      1;7;37;40 #ff120d08 #ffe8b878 all
MENU COLOR border      30;44     #00000000 #00000000 std
MENU COLOR scrollbar   30;44     #00000000 #00000000 std
MENU COLOR timeout     37;40     #c0e8d6bc #00000000 std
MENU COLOR timeout_msg 37;40     #c0e8d6bc #00000000 std

# Push the single entry into the open lower third of the splash.
MENU VSHIFT 25
MENU ROWS 1
MENU MARGIN 8
MENU TIMEOUTROW 28

LABEL gui
  MENU LABEL Start ^cafe OS  (GUI live)
  KERNEL /boot/vmlinuz
  APPEND initrd=/boot/initramfs.img loglevel=4
EOF

log "writing hybrid ISO (BIOS)"
NAME="$OUT/gui.iso"
xorriso -as mkisofs -o "$NAME" -V CAFEOSGUI \
    -isohybrid-mbr "$SYSLINUX/isohdpfx.bin" \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
    "$ISO"

log "Done: $NAME ($(( $(stat -c%s "$NAME") / 1048576 )) MiB)"
