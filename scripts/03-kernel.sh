#!/bin/sh
# Build a minimal kernel with the initramfs embedded.
# One self-contained bzImage = boots via ISOLINUX (BIOS) and directly as
# BOOTX64.EFI (EFISTUB), with no separate initrd to pass.
set -eu
. "$(dirname "$0")/config.sh"

[ -f "$OUT/initramfs.list" ] || { echo "Run 02-rootfs.sh first"; exit 1; }

MAJOR="${KERNEL_VER%%.*}"
cd "$SRC"
if [ ! -d "linux-$KERNEL_VER" ]; then
    log "Downloading Linux $KERNEL_VER"
    curl -fLO "https://cdn.kernel.org/pub/linux/kernel/v$MAJOR.x/linux-$KERNEL_VER.tar.xz"
    tar xf "linux-$KERNEL_VER.tar.xz"
fi
cd "linux-$KERNEL_VER"

log "Configuring: tinyconfig + config/kernel/$EDITION.config"
make ARCH=x86_64 tinyconfig
./scripts/kconfig/merge_config.sh -m .config "$ROOT/config/kernel/$EDITION.config"

# Embed the initramfs; map our build user to root inside it.
./scripts/config \
    --set-str INITRAMFS_SOURCE "$OUT/rootfs $OUT/initramfs.list" \
    --set-val INITRAMFS_ROOT_UID "$(id -u)" \
    --set-val INITRAMFS_ROOT_GID "$(id -g)"
make ARCH=x86_64 olddefconfig

log "Building kernel"
make ARCH=x86_64 -j"$JOBS" bzImage
cp arch/x86/boot/bzImage "$OUT/vmlinuz"
cp .config "$OUT/kernel.config"
log "Kernel ready: out/vmlinuz ($(du -h "$OUT/vmlinuz" | cut -f1))"
