#!/bin/sh
# Build a static bash as Core's login shell. /bin/sh stays BusyBox ash.
set -eu
. "$(dirname "$0")/config.sh"

[ "$WITH_BASH" = 1 ] || { log "WITH_BASH=0, skipping bash"; exit 0; }
R="$OUT/rootfs"
[ -x "$R/bin/busybox" ] || { echo "Run 01-busybox.sh first"; exit 1; }

cd "$SRC"
if [ ! -d "bash-$BASH_VER" ]; then
    log "Downloading bash $BASH_VER"
    curl -fLO "https://ftp.gnu.org/gnu/bash/bash-$BASH_VER.tar.gz"
    tar xf "bash-$BASH_VER.tar.gz"
fi
cd "bash-$BASH_VER"

if [ ! -x bash ]; then
    log "Configuring bash (static, no nls)"
    # Enable-static-link + bundled readline; disable nls to stay small.
    ./configure --enable-static-link --without-bash-malloc --disable-nls \
        --enable-readline >/dev/null
    log "Building bash"
    make -j"$JOBS" >/dev/null
fi

install -D -m0755 bash "$R/bin/bash"
# A minimal terminfo so line editing works on the console + common terminals.
for t in linux xterm xterm-256color vt100; do
    f=$(find /usr/share/terminfo -name "$t" 2>/dev/null | head -1) || true
    [ -n "$f" ] && install -D "$f" "$R/usr/share/terminfo/${t%${t#?}}/$t"
done
log "bash installed: $(du -h "$R/bin/bash" | cut -f1)"
