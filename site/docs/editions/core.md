---
title: Core (tiny shell)
sidebar_position: 1
---

# Core

The base edition: a custom Linux kernel, a static **BusyBox** userland, and **bash** as the login shell — nothing else. It boots BIOS and UEFI, runs entirely from RAM, and is only a few megabytes.

- **Login shell:** bash (history, tab-completion)
- **`/bin/sh`:** BusyBox ash (fast scripts)
- **Theme:** amber coffee splash + prompt

Add the optional **network pack** (`netpack on`) to bring up Wi-Fi and Ethernet — see [Networking](/docs/guides/networking).
