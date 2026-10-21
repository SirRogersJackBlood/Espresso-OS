#!/bin/sh
# Build net.sqfs: Wi-Fi/Ethernet modules + their firmware, as a SquashFS (xz)
# pack. Lives on the ISO; Core mounts it on demand (CORE_NET=1).
#
# Needs the kernel built first (03-kernel.sh) so modules.dep can be generated,
# and LINUX_FW_VER set to a linux-firmware release for the firmware half.
set -eu
. "$(dirname "$0")/config.sh"

[ "$CORE_NET" = 1 ] || { log "CORE_NET=0, skipping net pack"; exit 0; }
: "${LINUX_FW_VER:?set LINUX_FW_VER (see kernel.org/pub/linux/kernel/firmware/)}"
command -v mksquashfs >/dev/null || { echo "install squashfs-tools"; exit 1; }

KREL="$KERNEL_VER"
KSRC="$SRC/linux-$KERNEL_VER"
[ -d "$KSRC" ] || { echo "Run 03-kernel.sh first"; exit 1; }
PACK="$OUT/netpack"
rm -rf "$PACK"
mkdir -p "$PACK/lib/modules/$KREL" "$PACK/lib/firmware"

# --- Module families to include (net/ subtree + deps) ---
MODS="wireless ethernet net/usb"

log "Building modules (this re-runs make modules for the net subtree)"
make -C "$KSRC" ARCH=x86_64 -j"$JOBS" modules >/dev/null 2>&1 || true
for d in $MODS; do
    find "$KSRC/drivers/$d" -name '*.ko' 2>/dev/null
done | while read -r ko; do
    install -D "$ko" "$PACK/lib/modules/$KREL/${ko#"$KSRC"/}"
done

cp "$KSRC/modules.order" "$KSRC/modules.builtin" "$PACK/lib/modules/$KREL/" 2>/dev/null || true
depmod -b "$PACK" "$KREL" 2>/dev/null || log "depmod warning (ok if run outside target)"

# --- Firmware: only files the included modules request ---
FWSRC="$SRC/linux-firmware-$LINUX_FW_VER"
if [ ! -d "$FWSRC" ]; then
    cd "$SRC"
    T="linux-firmware-$LINUX_FW_VER"
    [ -f "$T.tar.xz" ] || curl -fLO "https://cdn.kernel.org/pub/linux/kernel/firmware/$T.tar.xz"
    tar xf "$T.tar.xz"
fi
# Firmware dirs matching our driver families (keep broad; prune later)
for sub in iwlwifi-* ipw2100-* ipw2200-* iwlegacy ath9k_htc ath10k ath11k ath12k \
           rtw88 rtw89 rtlwifi rtl_nic mediatek mrvl brcm b43 htc_*.fw \
           rt2860.bin rt2870.bin rt2*.bin mt7*.bin; do
    cp -r "$FWSRC"/$sub "$PACK/lib/firmware/" 2>/dev/null || true
done

NKO=$(find "$PACK/lib/modules" -name '*.ko' | wc -l)
log "Modules: $NKO, firmware: $(find "$PACK/lib/firmware" -type f | wc -l) files, raw $(du -sh "$PACK" | cut -f1)"
if [ "$NKO" -eq 0 ]; then
    echo "ERROR: 0 modules built. The =m driver symbols were dropped at kernel" >&2
    echo "config time (unmet deps). Check: grep IWLWIFI '$OUT/kernel.config'" >&2
    exit 1
fi

mksquashfs "$PACK" "$OUT/net.sqfs" -comp xz -b 1M -noappend -no-progress >/dev/null
log "net.sqfs ready: $(du -h "$OUT/net.sqfs" | cut -f1)"
