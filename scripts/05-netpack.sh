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

# Build all =m modules, then install the full set (handles every drivers/net/*
# path and inter-module deps). The net drivers pull in cfg80211/mac80211 etc.
log "Building modules"
make -C "$KSRC" ARCH=x86_64 -j"$JOBS" modules
log "Installing modules into pack"
make -C "$KSRC" ARCH=x86_64 INSTALL_MOD_PATH="$PACK" \
     INSTALL_MOD_STRIP=1 modules_install >/dev/null
# Drop the build/source symlinks modules_install leaves behind.
rm -f "$PACK/lib/modules/$KREL/build" "$PACK/lib/modules/$KREL/source"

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

# RedSquash: compress to SquashFS-xz, then erasure-code into shares.
[ -x "$ROOT/tools/redtail/redtail" ] || make -C "$ROOT/tools/redtail" >/dev/null
sh "$ROOT/scripts/redsquash.sh" pack "$PACK" "$OUT/net.rsq"
log "net.rsq ready: $(du -sh "$OUT/net.rsq" | cut -f1)"
