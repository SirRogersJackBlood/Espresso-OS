#!/bin/sh
# Build the coffee-themed tree (static) and install it into Core as `tree`.
set -eu
. "$(dirname "$0")/config.sh"

R="$OUT/rootfs"
[ -x "$R/bin/busybox" ] || { echo "Run 01-busybox.sh first"; exit 1; }

log "Building cafetree"
"${CC:-cc}" -O2 -std=c99 -D_POSIX_C_SOURCE=200809L -D_DEFAULT_SOURCE -static -s \
    -o "$R/bin/tree" "$ROOT/tools/cafetree/cafetree.c"
ln -sf tree "$R/bin/cafetree"
log "tree installed: $(du -h "$R/bin/tree" | cut -f1)"
