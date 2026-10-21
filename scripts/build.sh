#!/bin/sh
# Full build. Usage: KERNEL_VER=6.12.xx ./scripts/build.sh
set -eu
D="$(dirname "$0")"
sh "$D/01-busybox.sh"
sh "$D/02-rootfs.sh"
sh "$D/03-kernel.sh"
sh "$D/04-iso.sh"
