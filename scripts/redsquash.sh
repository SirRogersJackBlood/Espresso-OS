#!/bin/sh
# RedSquash: SquashFS (xz) wrapped in RedTail-X 4+2 erasure shares.
#   redsquash pack   <dir>      <out.rsq>   dir -> .sqfs -> shares in out.rsq/
#   redsquash unpack <out.rsq>  <mnt>       shares -> .sqfs -> mount at mnt
# Shipped form is the share set (manifest + shard.0..5); the .sqfs never
# travels whole. Reassembly tolerates any 2 missing/corrupt shards.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
RT="${REDTAIL:-$HERE/../tools/redtail/redtail}"

case "${1:-}" in
pack)
    dir="$2"; out="$3"
    command -v mksquashfs >/dev/null || { echo "install squashfs-tools" >&2; exit 1; }
    [ -x "$RT" ] || { echo "redtail not built: make -C tools/redtail" >&2; exit 1; }
    tmp="$(mktemp -d)"
    mksquashfs "$dir" "$tmp/image.sqfs" -comp xz -b 1M -noappend -no-progress >/dev/null
    rm -rf "$out"
    "$RT" encode "$tmp/image.sqfs" "$out" >/dev/null
    echo "redsquash: $(du -sh "$dir" | cut -f1) -> sqfs $(stat -c%s "$tmp/image.sqfs") B -> shares $(cat "$out"/shard.* | wc -c) B in $out"
    rm -rf "$tmp"
    ;;
unpack)
    out="$2"; mnt="$3"
    [ -x "$RT" ] || RT=redtail            # on target, redtail is in PATH
    tmp="${TMPDIR:-/run}/redsquash.$$.sqfs"
    "$RT" decode "$out" "$tmp"
    mkdir -p "$mnt"
    mount -t squashfs -o ro "$tmp" "$mnt"
    rm -f "$tmp"                           # mounted image stays open; node can go
    ;;
*)
    echo "usage: redsquash pack <dir> <out.rsq> | unpack <out.rsq> <mnt>" >&2
    exit 2 ;;
esac
