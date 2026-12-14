#!/bin/sh
# Café OS GUI edition — step 3: squash the configured rootfs into the live image
# LiveOS/airootfs.sfs. /boot is excluded (kernel + initramfs are placed on the
# ISO directly by 13-iso.sh); /usr/lib/modules stays (GPU drivers at runtime).
set -eu
GUI_ROOT="${GUI_ROOT:-/root/cafeos-gui-root}"
OUT="${OUT:-/mnt/c/Users/Support/Documents/Arch/out}"
log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
[ -d "$GUI_ROOT" ] || { echo "run 10-pacstrap.sh first"; exit 1; }
command -v mksquashfs >/dev/null || { echo "install squashfs-tools"; exit 1; }

mkdir -p "$OUT/gui/LiveOS"

# A prior arch-chroot may have left the kernel virtual filesystems mounted
# inside the rootfs. mksquashfs then tries to serialize /proc/kcore etc. and
# dies with "Input/output error" (exit 4). Unmount any stragglers first, then
# exclude the virtual trees outright so the squash never touches them.
for vfs in proc sys dev/pts dev run tmp; do
    mountpoint -q "$GUI_ROOT/$vfs" && umount -l "$GUI_ROOT/$vfs" 2>/dev/null || true
done

log "mksquashfs (xz) -> out/gui/LiveOS/airootfs.sfs  (this takes a while)"
rm -f "$OUT/gui/LiveOS/airootfs.sfs"
mksquashfs "$GUI_ROOT" "$OUT/gui/LiveOS/airootfs.sfs" \
    -comp xz -b 1M -noappend \
    -e boot -e proc -e sys -e dev -e run -e tmp \
    -e "var/cache/pacman/pkg" -e "var/lib/pacman/sync" \
    -e "usr/share/man" -e "usr/share/doc" -e "usr/share/info"

log "squashfs ready: $(du -h "$OUT/gui/LiveOS/airootfs.sfs" | cut -f1). next: scripts/gui/13-iso.sh"
