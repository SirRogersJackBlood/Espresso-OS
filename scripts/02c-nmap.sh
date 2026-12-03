#!/bin/sh
# Espresso's netmap reads XML from Nmap. Embed the static CLI and its data
# before the kernel is built so both boot paths have the same scanner.
set -eu
. "$(dirname "$0")/config.sh"

[ "$EDITION" = pentest ] || exit 0
R="$OUT/rootfs"
[ -x "$R/bin/netmap" ] || { echo "Run 02b-pentest.sh first" >&2; exit 1; }

release=nmap-7.993
digest=270e55f04915bfcecb5db8feb959d4c5ba86a48c094520a4f1c07571e1c79c59
archive="$SRC/$release.tar.bz2"
partial="$archive.part.$$"
# Native WSL temporary storage keeps the autotools build off the Windows mount.
work=$(mktemp -d)
trap 'rm -rf "$work"; rm -f "$partial"' EXIT
trap 'exit 1' HUP INT TERM

verified() {
    printf '%s  %s\n' "$digest" "$1" | sha256sum --check --status
}
if [ ! -f "$archive" ] || ! verified "$archive"; then
    log "Downloading $release"
    curl -fL --retry 2 -o "$partial" "https://nmap.org/dist/$release.tar.bz2"
    verified "$partial" || { echo "$release: SHA-256 mismatch" >&2; exit 1; }
    mv -f "$partial" "$archive"
fi

log "Building $release (static x86-64)"
tar -xjf "$archive" -C "$work"
cd "$work/$release"
CFLAGS='-Os -march=x86-64 -mtune=generic' CXXFLAGS='-Os -march=x86-64 -mtune=generic' \
    LDFLAGS='-static -s' ./configure --prefix=/usr --bindir=/bin \
    --with-libpcap=included --with-libpcre=included --with-libz=included \
    --with-liblinear=included --disable-shared --disable-nls \
    --without-liblua --without-libssh2 --without-openssl \
    --without-ncat --without-nping --without-ndiff --without-zenmap
make -j"$JOBS" DESTDIR="$R" install-nmap

elf=$(LC_ALL=C readelf -lWd "$R/bin/nmap")
if printf '%s\n' "$elf" | grep -Eq 'INTERP|\(NEEDED\)'; then
    echo "$release: packaged executable depends on a runtime loader or shared library" >&2
    exit 1
fi
install -d "$R/usr/share/licenses/nmap"
install -m644 LICENSE docs/3rd-party-licenses.txt "$R/usr/share/licenses/nmap/"
install -m644 libpcap/LICENSE "$R/usr/share/licenses/nmap/libpcap.txt"
cp -R docs/licenses "$R/usr/share/licenses/nmap/"
"$R/bin/nmap" --version
