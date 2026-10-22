# Shared build settings. Sourced by every step script. POSIX sh.

# Pick the current longterm kernel from https://kernel.org (e.g. KERNEL_VER=6.12.xx)
KERNEL_VER="${KERNEL_VER:?set KERNEL_VER to a longterm version from kernel.org}"
BUSYBOX_VER="${BUSYBOX_VER:-1.37.0}"
BASH_VER="${BASH_VER:-5.3}"
WITH_BASH="${WITH_BASH:-1}"            # 1 = bash login shell in Core (default), 0 = ash only

EDITION="${EDITION:-core}"          # core | pentest | gui
ISO_LABEL="${ISO_LABEL:-CORE}"
UCODE="${UCODE:-none}"              # none | amd | intel | all (Phase 2)
CORE_NET="${CORE_NET:-0}"            # 0 = plain 6MB Core, 1 = Core + net.sqfs pack

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/src"                     # downloaded sources (gitignored)
OUT="$ROOT/out"                     # build output (gitignored)
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$SRC" "$OUT"

log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
