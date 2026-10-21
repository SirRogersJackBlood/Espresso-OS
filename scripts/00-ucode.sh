#!/bin/sh
# CPU microcode, built into the kernel (CONFIG_EXTRA_FIRMWARE) so it loads
# early on both ISOLINUX and EFISTUB without a separate initrd.
#   UCODE=none  (Core default, 0 KB)
#   UCODE=amd   needs LINUX_FW_VER   (linux-firmware release, e.g. 20261010)
#   UCODE=intel needs INTEL_UCODE_VER (Intel release tag date, e.g. 20260812)
#   UCODE=all   needs both
set -eu
. "$(dirname "$0")/config.sh"

FW="$OUT/firmware"
rm -rf "$FW"
[ "$UCODE" = none ] && { log "Microcode: none"; exit 0; }
mkdir -p "$FW"

case "$UCODE" in amd|all)
    : "${LINUX_FW_VER:?set LINUX_FW_VER (see kernel.org/pub/linux/kernel/firmware/)}"
    T="linux-firmware-$LINUX_FW_VER"
    cd "$SRC"
    [ -f "$T.tar.xz" ] || curl -fLO "https://cdn.kernel.org/pub/linux/kernel/firmware/$T.tar.xz"
    log "Extracting AMD microcode"
    tar xf "$T.tar.xz" -C "$FW" --strip-components=1 "$T/amd-ucode"
    ;;
esac

case "$UCODE" in intel|all)
    : "${INTEL_UCODE_VER:?set INTEL_UCODE_VER (see github.com/intel/Intel-Linux-Processor-Microcode-Data-Files/releases)}"
    T="microcode-$INTEL_UCODE_VER"
    cd "$SRC"
    [ -f "$T.tar.gz" ] || curl -fL -o "$T.tar.gz" \
        "https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files/archive/refs/tags/$T.tar.gz"
    log "Extracting Intel microcode"
    tar xzf "$T.tar.gz" -C "$FW" --strip-components=1 \
        "Intel-Linux-Processor-Microcode-Data-Files-$T/intel-ucode"
    ;;
esac

case "$UCODE" in amd|intel|all) ;; *) echo "Unknown UCODE=$UCODE"; exit 1 ;; esac
log "Microcode ready: $(find "$FW" -type f | wc -l) files, $(du -sh "$FW" | cut -f1)"
