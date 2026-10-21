#!/bin/sh
# Round-trip + erasure tests. Any 2 lost or corrupted shares must be survivable.
set -eu
B=./redtail
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

for size in 1 5 1000 1048575 1048576 1048577 3500000; do
    head -c "$size" /dev/urandom > "$T/in"
    rm -rf "$T/enc"
    $B encode "$T/in" "$T/enc" >/dev/null
    $B decode "$T/enc" "$T/out" >/dev/null && cmp -s "$T/in" "$T/out" || fail "size $size clean"
    for a in 0 1 2 3 4 5; do
        for b in 0 1 2 3 4 5; do
            [ "$a" -lt "$b" ] || continue
            rm -rf "$T/e2"; cp -r "$T/enc" "$T/e2"
            rm "$T/e2/shard.$a"                                    # lost
            printf 'X' | dd of="$T/e2/shard.$b" conv=notrunc 2>/dev/null  # corrupted
            $B decode "$T/e2" "$T/out" >/dev/null && cmp -s "$T/in" "$T/out" \
                || fail "size $size lose $a corrupt $b"
        done
    done
    rm -rf "$T/e3"; cp -r "$T/enc" "$T/e3"; rm "$T/e3/shard.0" "$T/e3/shard.1" "$T/e3/shard.2"
    if $B decode "$T/e3" "$T/out" 2>/dev/null; then fail "size $size: 3 lost should fail"; fi
    echo "ok size=$size  input=$size  stored=$(cat "$T/enc"/shard.* | wc -c)"
done
: > "$T/empty"; rm -rf "$T/enc"
$B encode "$T/empty" "$T/enc" >/dev/null && $B decode "$T/enc" "$T/out" >/dev/null && [ ! -s "$T/out" ] || fail empty
echo "ok empty file"
echo "ALL TESTS PASSED"
