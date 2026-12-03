#!/bin/sh
# Full build. Usage: KERNEL_VER=6.18.57 [UCODE=none|amd|intel|all] sh scripts/build.sh
set -eu
D="$(dirname "$0")"
sh "$D/00-ucode.sh"
sh "$D/01-busybox.sh"
sh "$D/01b-bash.sh"
sh "$D/01c-cafetree.sh"
sh "$D/01d-brew.sh"
sh "$D/02-rootfs.sh"
sh "$D/02b-pentest.sh"
sh "$D/02c-nmap.sh"
sh "$D/03-kernel.sh"
sh "$D/05-netpack.sh"
sh "$D/06-nettools.sh"
sh "$D/07-pack.sh"
sh "$D/04-iso.sh"
