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
# SPLASH controls the initial selection and background. Every theme is selectable.
SPLASH="${SPLASH:-espresso}"
MENU_LAYOUT="MENU VSHIFT 18"
case "$SPLASH" in
  hackerchic|blue)
    SPLASH=hackerchic
    SPLASH_SRC="$ASSETS/boot-hackerchic-blue.png"
    C_SEL="#ff06090f #ff40e0d0"; C_UNSEL="#ffd6f2f7 #00000000"
    C_HOT="#ff82f0ff #00000000"; C_HOTSEL="#ff06090f #ff82f0ff"
    C_TMO="#c0d6f2f7 #00000000" ;;
  hackerchic-red|red)
    SPLASH=hackerchic-red
    SPLASH_SRC="$ASSETS/boot-hackerchic-red.png"
    C_SEL="#ff17090d #ffff4759"; C_UNSEL="#ffffe9e6 #00000000"
    C_HOT="#ffff9589 #00000000"; C_HOTSEL="#ff17090d #ffff9589"
    C_TMO="#ffffe9e6 #00000000" ;;
  cypher)
    SPLASH_SRC="$ASSETS/boot-splash-cypher.png"
    C_SEL="#ff06090d #ff00e5ff"; C_UNSEL="#ffcfeffb #00000000"
    C_HOT="#ffff5fc8 #00000000"; C_HOTSEL="#ff06090d #ffff5fc8"
    C_TMO="#c0cfeffb #00000000" ;;
  *)
    SPLASH="espresso"; SPLASH_SRC="$ASSETS/boot-splash.png"
    C_SEL="#ff120d08 #ffcc8844"; C_UNSEL="#ffe8d6bc #00000000"
    C_HOT="#fff0c88c #00000000"; C_HOTSEL="#ff120d08 #ffe8b878"
    C_TMO="#c0e8d6bc #00000000" ;;
esac
case "$SPLASH" in
  hackerchic|hackerchic-red)
    # Standard VGA. The lower 120 px are reserved for the five choices.
    MENU_LAYOUT="MENU VSHIFT 20
MENU WIDTH 70
MENU HSHIFT 5
MENU COLOR title       1;37;40   $C_HOT std
MENU COLOR border      30;40     #00000000 #00000000 none
MENU COLOR scrollbar   30;40     #00000000 #00000000 none
MENU COLOR cmdmark     1;37;40   $C_HOT std
MENU COLOR cmdline     37;40     $C_UNSEL std
MENU COLOR tabmsg      37;40     $C_TMO std" ;;
esac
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

# Graphical BIOS menu (vesamenu).
cp "$SYSLINUX/isolinux.bin" "$SYSLINUX/ldlinux.c32" \
   "$SYSLINUX/vesamenu.c32" "$SYSLINUX/libcom32.c32" "$SYSLINUX/libutil.c32" \
   "$ISO/isolinux/"
cp "$SPLASH_SRC" "$ISO/isolinux/splash.png"
cat > "$ISO/isolinux/isolinux.cfg" <<EOF
UI vesamenu.c32
DEFAULT $SPLASH
TIMEOUT 50
MENU BACKGROUND splash.png
MENU RESOLUTION 640 480

# Theme-matched menu styling (colors are AARRGGBB).
MENU COLOR sel         7;37;40   $C_SEL all
MENU COLOR unsel       37;40     $C_UNSEL std
MENU COLOR hotkey      1;37;40   $C_HOT std
MENU COLOR hotsel      1;7;37;40 $C_HOTSEL all
MENU COLOR border      30;44     #00000000 #00000000 std
MENU COLOR scrollbar   30;44     #00000000 #00000000 std
MENU COLOR timeout     37;40     $C_TMO std
MENU COLOR timeout_msg 37;40     $C_TMO std

# Themes up top (boot at the 1080p default); a submenu picks another resolution.
$MENU_LAYOUT
MENU ROWS 5
MENU MARGIN 8
MENU TIMEOUTROW 30

LABEL espresso
  MENU LABEL Start cafe OS  -  ^Espresso Lyfe
  KERNEL /boot/vmlinuz
  APPEND initrd=/boot/initramfs.img loglevel=4 cafe.theme=espresso

LABEL hackerchic
  MENU LABEL Start cafe OS  -  Hacker Chic ^Blue
  KERNEL /boot/vmlinuz
  APPEND initrd=/boot/initramfs.img loglevel=4 cafe.theme=hackerchic

LABEL hackerchic-red
  MENU LABEL Start cafe OS  -  Hacker Chic Electric ^Red
  KERNEL /boot/vmlinuz
  APPEND initrd=/boot/initramfs.img loglevel=4 cafe.theme=hackerchic cafe.accent=red

LABEL cypher
  MENU LABEL Start cafe OS  -  ^Cypher Neon-Lounge
  KERNEL /boot/vmlinuz
  APPEND initrd=/boot/initramfs.img loglevel=4 cafe.theme=cypher
EOF

# Resolution submenu: theme x resolution (passes cafe.res=WxH to the boot theme
# script, which applies it live via hyprctl once Hyprland's IPC is up).
{
  echo ""
  echo "MENU BEGIN resmenu"
  echo "MENU LABEL Pick a re^solution"
  echo "MENU TITLE Pick a resolution"
  for r in 1920x1080 1600x900 1366x768 1280x720 2560x1440; do
    for t in espresso:Espresso hackerchic:"Hacker Chic Blue" hackerchic-red:"Hacker Chic Electric Red" cypher:Cypher; do
      id=${t%%:*}; name=${t#*:}
      args="cafe.theme=$id"
      [ "$id" != hackerchic-red ] || args="cafe.theme=hackerchic cafe.accent=red"
      echo "LABEL ${id}_${r}"
      echo "  MENU LABEL ${name}  @  ${r}"
      echo "  KERNEL /boot/vmlinuz"
      echo "  APPEND initrd=/boot/initramfs.img loglevel=4 $args cafe.res=${r}"
    done
    echo "MENU SEPARATOR"
  done
  echo "LABEL backtomain"
  echo "  MENU LABEL <  Back"
  echo "  MENU EXIT"
  echo "MENU END"
} >> "$ISO/isolinux/isolinux.cfg"

log "writing hybrid ISO (BIOS)"
NAME="$OUT/gui.iso"
xorriso -as mkisofs -o "$NAME" -V CAFEOSGUI \
    -isohybrid-mbr "$SYSLINUX/isohdpfx.bin" \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
    "$ISO"

log "Done: $NAME ($(( $(stat -c%s "$NAME") / 1048576 )) MiB)"
