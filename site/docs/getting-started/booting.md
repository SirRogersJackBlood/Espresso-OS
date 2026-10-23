---
title: Booting (BIOS / UEFI)
sidebar_position: 2
---

# Booting

1. Insert the USB stick and open the firmware boot menu (commonly **F12**, **F2**, **Esc**, or **Del** at power-on).
2. Pick the USB entry. If both appear, try the **UEFI** entry first; fall back to the **legacy/BIOS** entry if needed.

Café OS boots the same from either:

- **BIOS** → ISOLINUX loads the kernel.
- **UEFI** → the firmware starts the kernel directly via EFISTUB (`EFI/BOOT/BOOTX64.EFI`).

## Secure Boot

Café OS kernels are not signed yet. On a UEFI laptop with **Secure Boot enabled**, the kernel will be refused. Disable Secure Boot in firmware settings to boot (image signing is planned).

## Fast boot

Add `nosplash` to the kernel command line to skip the coffee animation.
