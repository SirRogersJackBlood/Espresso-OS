#!/bin/sh
# Build the Café OS fetch (static) and install into Core as `brew`.
set -eu
. "$(dirname "$0")/config.sh"
R="$OUT/rootfs"
[ -x "$R/bin/busybox" ] || { echo "Run 01-busybox.sh first"; exit 1; }
log "Building brew (fetch)"
"${CC:-cc}" -O2 -std=c99 -D_POSIX_C_SOURCE=200809L -static -s \
    -o "$R/bin/brew" "$ROOT/tools/brew/brew.c"
log "brew installed: $(du -h "$R/bin/brew" | cut -f1)"
