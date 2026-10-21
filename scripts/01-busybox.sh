#!/bin/sh
# Build a static BusyBox. Provides /bin/sh (ash) and all core utilities.
set -eu
. "$(dirname "$0")/config.sh"

cd "$SRC"
if [ ! -d "busybox-$BUSYBOX_VER" ]; then
    log "Downloading BusyBox $BUSYBOX_VER"
    curl -fLO "https://busybox.net/downloads/busybox-$BUSYBOX_VER.tar.bz2"
    tar xf "busybox-$BUSYBOX_VER.tar.bz2"
fi
cd "busybox-$BUSYBOX_VER"

if [ -f "$ROOT/config/busybox/core.config" ]; then
    log "Using config/busybox/core.config"
    cp "$ROOT/config/busybox/core.config" .config
    make oldconfig </dev/null
else
    log "No custom config yet - starting from defconfig"
    make defconfig
    # Static binary: no libc needed in the initramfs
    sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
    # 'tc' fails to build against recent kernel headers
    sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' .config
fi

log "Building BusyBox"
make -j"$JOBS"
rm -rf "$OUT/rootfs"
make CONFIG_PREFIX="$OUT/rootfs" install
log "BusyBox installed to out/rootfs ($(du -h busybox | cut -f1))"
