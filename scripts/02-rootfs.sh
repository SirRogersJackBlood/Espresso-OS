#!/bin/sh
# Assemble the initramfs tree: BusyBox + our files from rootfs/.
set -eu
. "$(dirname "$0")/config.sh"

R="$OUT/rootfs"
[ -x "$R/bin/busybox" ] || { echo "Run 01-busybox.sh first"; exit 1; }

log "Creating directory skeleton"
mkdir -p "$R/dev" "$R/proc" "$R/sys" "$R/tmp" "$R/run" "$R/root" "$R/etc"

log "Copying rootfs/ overlay"
cp -a "$ROOT/rootfs/." "$R/"

# Per-edition overlay on top of the shared base (branding, hostname, theme).
if [ "$EDITION" != core ] && [ -d "$ROOT/rootfs-$EDITION" ]; then
    log "Applying rootfs-$EDITION/ overlay"
    cp -a "$ROOT/rootfs-$EDITION/." "$R/"
fi
chmod 0755 "$R/init"

# Café OS boot-splash frames (amber ASCII coffee). ~21 KB.
install -d "$R/usr/share/cafeos"
cp "$ROOT"/assets/ascii/*.txt "$R/usr/share/cafeos/" 2>/dev/null || true
[ -d "$R/bin" ] && chmod 0755 "$R"/bin/* 2>/dev/null || true
[ -f "$R/usr/share/udhcpc/default.script" ] && chmod 0755 "$R/usr/share/udhcpc/default.script"

# RedSquash: the net pack ships as erasure-coded shares, reassembled at boot.
# redtail must live in the initramfs (embedded into the kernel at step 03).
if [ "$CORE_NET" = 1 ]; then
    log "Building redtail into initramfs (RedSquash reassembly)"
    "${CC:-cc}" -O2 -std=c99 -D_POSIX_C_SOURCE=200809L -static -s \
        -o "$R/bin/redtail" "$ROOT/tools/redtail/redtail.c"
fi

# Device nodes need root to create; let the kernel add them via a cpio list.
cat > "$OUT/initramfs.list" <<'EOF'
dir /dev 0755 0 0
nod /dev/console 0600 0 0 c 5 1
nod /dev/null 0666 0 0 c 1 3
EOF

log "rootfs ready ($(du -sh "$R" | cut -f1))"
