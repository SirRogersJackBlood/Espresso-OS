#!/bin/sh
# Build static iw + wpa_supplicant for the net pack (Core has no libc, so the
# Wi-Fi userspace must be static). Installed into the pack, not plain Core.
# Runs after 05-netpack.sh (pack dir already populated). CORE_NET=1 only.
set -eu
. "$(dirname "$0")/config.sh"

[ "$CORE_NET" = 1 ] || { log "CORE_NET=0, skipping net tools"; exit 0; }
PACK="$OUT/netpack"
[ -d "$PACK" ] || { echo "Run 05-netpack.sh first"; exit 1; }

LIBNL_VER="${LIBNL_VER:-3.11.0}"
LIBNL_TAG="${LIBNL_TAG:-libnl3_11_0}"
IW_VER="${IW_VER:-6.9}"
WPA_VER="${WPA_VER:-2.11}"
STAGE="$OUT/nettools-stage"
rm -rf "$STAGE"; mkdir -p "$STAGE"

# ---- libnl (static) : shared dep of iw and wpa_supplicant ----
cd "$SRC"
if [ ! -d "libnl-$LIBNL_VER" ]; then
    log "Downloading libnl $LIBNL_VER"
    curl -fLO "https://github.com/thom311/libnl/releases/download/$LIBNL_TAG/libnl-$LIBNL_VER.tar.gz"
    tar xf "libnl-$LIBNL_VER.tar.gz"
fi
cd "libnl-$LIBNL_VER"
if [ ! -f "$STAGE/lib/libnl-3.a" ]; then
    log "Building libnl (static)"
    ./configure --prefix="$STAGE" --enable-static --disable-shared \
        --disable-cli >/dev/null
    make -j"$JOBS" >/dev/null
    make install >/dev/null
fi
export PKG_CONFIG_PATH="$STAGE/lib/pkgconfig"

# ---- iw (static) ----
cd "$SRC"
if [ ! -d "iw-$IW_VER" ]; then
    log "Downloading iw $IW_VER"
    curl -fLO "https://mirrors.edge.kernel.org/pub/software/network/iw/iw-$IW_VER.tar.xz"
    tar xf "iw-$IW_VER.tar.xz"
fi
cd "iw-$IW_VER"
log "Building iw (static)"
make clean >/dev/null 2>&1 || true
make -j"$JOBS" V=1 \
    NLLIBNAME="libnl-3.0" \
    LDFLAGS="-static -L$STAGE/lib" \
    CFLAGS="-O2 -I$STAGE/include/libnl3" \
    LIBS="-lnl-genl-3 -lnl-3 -lm -lpthread" >/dev/null
install -D -m0755 iw "$PACK/usr/bin/iw"

# ---- wpa_supplicant (static, internal TLS so no openssl) ----
cd "$SRC"
if [ ! -d "wpa_supplicant-$WPA_VER" ]; then
    log "Downloading wpa_supplicant $WPA_VER"
    curl -fLO "https://w1.fi/releases/wpa_supplicant-$WPA_VER.tar.gz"
    tar xf "wpa_supplicant-$WPA_VER.tar.gz"
fi
cd "wpa_supplicant-$WPA_VER/wpa_supplicant"
# WPA2-PSK, static, internal crypto. No SAE/WPS/EAP-TLS (those need EC/OpenSSL,
# which won't static-link cleanly). Covers the common home/office case.
cat > .config <<EOF
CONFIG_DRIVER_NL80211=y
CONFIG_LIBNL32=y
CONFIG_CTRL_IFACE=y
CONFIG_BACKEND=file
CONFIG_TLS=internal
CONFIG_INTERNAL_LIBTOMMATH=y
CONFIG_NO_WPS=y
CONFIG_NO_RANDOM_POOL=y
EOF
log "Building wpa_supplicant (static)"
make clean >/dev/null 2>&1 || true
# Use EXTRA_CFLAGS (not CFLAGS) so wpa's own -Isrc/-Iutils survive; pkg-config
# (PKG_CONFIG_PATH -> staged libnl) supplies the libnl include/lib flags.
make -j"$JOBS" \
    EXTRA_CFLAGS="-O2" \
    LDFLAGS="-static -L$STAGE/lib" \
    wpa_supplicant wpa_passphrase >/dev/null
install -D -m0755 wpa_supplicant "$PACK/usr/bin/wpa_supplicant"
install -D -m0755 wpa_passphrase "$PACK/usr/bin/wpa_passphrase"

log "Net tools: $(file "$PACK/usr/bin/iw" | grep -o 'statically linked' || echo dynamic?) ; iw $(du -h "$PACK/usr/bin/iw"|cut -f1), wpa $(du -h "$PACK/usr/bin/wpa_supplicant"|cut -f1)"
