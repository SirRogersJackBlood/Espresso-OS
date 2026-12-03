# Shared build settings. Sourced by every step script. POSIX sh.

# Pick the current longterm kernel from https://kernel.org (e.g. KERNEL_VER=6.12.xx)
KERNEL_VER="${KERNEL_VER:?set KERNEL_VER to a longterm version from kernel.org}"
BUSYBOX_VER="${BUSYBOX_VER:-1.37.0}"
BASH_VER="${BASH_VER:-5.3}"
WITH_BASH="${WITH_BASH:-1}"            # 1 = bash login shell in Core (default), 0 = ash only

EDITION="${EDITION:-core}"          # core | pentest | gui
UCODE="${UCODE:-none}"              # none | amd | intel | all (Phase 2)

# Edition defaults. Pentest (Espresso OS) and GUI ship networking by default;
# plain Core stays a 6MB shell unless CORE_NET=1 is asked for explicitly.
case "$EDITION" in
pentest) ISO_LABEL="${ISO_LABEL:-ESPRESSO}"; CORE_NET="${CORE_NET:-1}" ;;
gui)     ISO_LABEL="${ISO_LABEL:-CAFEOS}";   CORE_NET="${CORE_NET:-1}" ;;
*)       ISO_LABEL="${ISO_LABEL:-CORE}";     CORE_NET="${CORE_NET:-0}" ;;
esac

# Driver/firmware set for the net pack when CORE_NET=1.
#   test = user's own hardware (small, VM-friendly); all = whole gamut.
NET_SET="${NET_SET:-test}"
# linux-firmware release for the net pack (bump as new releases land).
LINUX_FW_VER="${LINUX_FW_VER:-20261019}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/src"                     # downloaded sources (gitignored)
OUT="$ROOT/out"                     # build output (gitignored)
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$SRC" "$OUT"

log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
