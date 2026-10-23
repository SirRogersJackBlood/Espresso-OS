#!/bin/sh
# Seal the fully-assembled net pack (modules + firmware + iw/wpa tools) into
# RedSquash shares. Runs LAST, after 05-netpack and 06-nettools.
set -eu
. "$(dirname "$0")/config.sh"

[ "$CORE_NET" = 1 ] || { log "CORE_NET=0, skipping pack"; exit 0; }
PACK="$OUT/netpack"
[ -d "$PACK" ] || { echo "Run 05-netpack.sh first"; exit 1; }

[ -x "$ROOT/tools/redtail/redtail" ] || make -C "$ROOT/tools/redtail" >/dev/null
sh "$ROOT/scripts/redsquash.sh" pack "$PACK" "$OUT/net.rsq"
log "net.rsq ready: $(du -sh "$OUT/net.rsq" | cut -f1) (tools: $(ls "$PACK/usr/bin" 2>/dev/null | tr '\n' ' '))"
