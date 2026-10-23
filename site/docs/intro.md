---
id: intro
title: Introduction
slug: /intro
sidebar_position: 1
---

# Café OS

**Café OS** is a tiny, hand-built Linux distribution focused on three things:

1. **Backwards compatibility** — it boots the oldest x86-64 machines, BIOS first.
2. **The smallest possible shell-only mode** — the Core ISO is a few megabytes and runs entirely from RAM.
3. **A slim, beautiful GUI later** — a separate layer that never bloats the core.

It is built the Linux-From-Scratch way: a custom kernel, a static BusyBox userland, an initramfs, and a GRUB-free hybrid ISO that boots on both legacy BIOS and UEFI — then a bash shell with an amber coffee theme on top.

## Editions

| Edition | What it is |
|---|---|
| **Core** | Kernel + BusyBox + bash. A tiny shell-only system. |
| **Espresso OS** | Core plus a curated 15–20 tool pentest kit. |
| **GUI** | Core plus a slim Hyprland (Wayland) desktop. |

## What makes it different

- **RedSquash** — driver packs are compressed to SquashFS, then erasure-coded so any two of six shares can be lost and the pack still rebuilds.
- **Curated firmware** — only the firmware your hardware actually asks for, from historic Centrino to Wi-Fi 7.
- **One hybrid ISO** boots BIOS and UEFI; no separate images.

Start with [Download & write to USB](/docs/getting-started/download).
