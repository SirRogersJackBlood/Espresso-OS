---
title: Build from source
sidebar_position: 3
---

# Build from source

Café OS is built on Arch Linux (or Arch in WSL). Install the tools:

```bash
pacman -S --needed base-devel git bc cpio xz zstd flex bison elfutils \
  openssl perl ncurses syslinux xorriso mtools dosfstools libisoburn squashfs-tools
```

## Build the Core ISO

```bash
KERNEL_VER=6.18.57 sh scripts/build.sh
```

## Build with the network pack

```bash
KERNEL_VER=6.18.57 CORE_NET=1 NET_SET=test LINUX_FW_VER=20261019 sh scripts/build.sh
```

Build variables:

| Variable | Values | Meaning |
|---|---|---|
| `KERNEL_VER` | e.g. `6.18.57` | Kernel version from kernel.org |
| `WITH_BASH` | `1` / `0` | bash login shell (default on) |
| `UCODE` | `none`/`amd`/`intel`/`all` | CPU microcode |
| `CORE_NET` | `0` / `1` | include the network pack |
| `NET_SET` | `test` / `all` | your hardware vs. whole gamut |

Output: `out/core.iso`.
