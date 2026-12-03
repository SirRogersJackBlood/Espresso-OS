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

log "Configuring: tinyconfig + core.config (+ $EDITION overlay if any)"
make ARCH=x86_64 tinyconfig
# core.config is the baseline kernel for every edition; storage is always on.
FRAGS="$ROOT/config/kernel/core.config $ROOT/config/kernel/storage.config"
# Optional per-edition kernel overlay (e.g. config/kernel/pentest.config).
[ "$EDITION" != core ] && [ -f "$ROOT/config/kernel/$EDITION.config" ] \
    && FRAGS="$FRAGS $ROOT/config/kernel/$EDITION.config"
[ "$UCODE" = none ] || FRAGS="$FRAGS $ROOT/config/kernel/ucode.config"
[ "$CORE_NET" = 1 ] && FRAGS="$FRAGS $ROOT/config/kernel/net.config $ROOT/config/kernel/net-$NET_SET.config"
# shellcheck disable=SC2086
./scripts/kconfig/merge_config.sh -m .config $FRAGS

# Embed the initramfs; map our build user to root inside it.
./scripts/config \
    --set-str INITRAMFS_SOURCE "$OUT/rootfs $OUT/initramfs.list" \
    --set-val INITRAMFS_ROOT_UID "$(id -u)" \
    --set-val INITRAMFS_ROOT_GID "$(id -g)"

# Microcode built in, so it loads early with no separate initrd (both loaders)
if [ "$UCODE" != none ]; then
    FW_LIST=$(cd "$OUT/firmware" && find . -type f ! -name '*.asc' ! -name 'README*' ! -name 'LICENSE*' | sed 's|^\./||' | sort | tr '\n' ' ')
    ./scripts/config \
        --set-str EXTRA_FIRMWARE "$FW_LIST" \
        --set-str EXTRA_FIRMWARE_DIR "$OUT/firmware"
fi
make ARCH=x86_64 olddefconfig

# Warn loudly about any =y/=m symbol a fragment requested that olddefconfig
# dropped (almost always an unmet dependency, like CONFIG_BLOCK off).
# shellcheck disable=SC2086
DROPPED=$(cat $FRAGS | sed -n 's/^\(CONFIG_[A-Z0-9_]*\)=[ym]$/\1/p' | sort -u | while read -r sym; do
    grep -q "^$sym=" .config || echo "$sym"
done)
if [ -n "$DROPPED" ]; then
    log "WARNING: these requested symbols were dropped (unmet deps):"
    echo "$DROPPED" | sed 's/^/    /'
fi

log "Building kernel"
make ARCH=x86_64 -j"$JOBS" bzImage
cp arch/x86/boot/bzImage "$OUT/vmlinuz"
cp .config "$OUT/kernel.config"
log "Kernel ready: out/vmlinuz ($(du -h "$OUT/vmlinuz" | cut -f1))"
