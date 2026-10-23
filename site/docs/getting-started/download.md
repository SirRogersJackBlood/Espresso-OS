---
title: Download & write to USB
sidebar_position: 1
---

# Download & write to USB

Café OS ships as a single **hybrid ISO** that boots on both BIOS and UEFI.

## Write it to a USB stick

The ISO is a raw disk image — write it with a DD-mode tool. **This erases the USB stick.**

- **Rufus** (Windows): select `core.iso`, choose **"DD Image" mode** when asked, Start.
- **balenaEtcher** (any OS): pick the ISO, pick the USB, Flash.
- **Linux/macOS**:

```bash
sudo dd if=core.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

Replace `/dev/sdX` with your USB device. Double-check it — DD overwrites whatever you point it at.

Do **not** use the "copy files onto a formatted stick" method; the hybrid image must be written raw.
