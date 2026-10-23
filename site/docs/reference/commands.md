---
title: Command cheat sheet
sidebar_position: 1
---

# Command cheat sheet

| Task | Command |
|---|---|
| Kernel / system info | `uname -a` |
| Memory use | `free -m` |
| Enable Wi-Fi/Ethernet pack | `netpack on` |
| Disable pack | `netpack off` |
| List Wi-Fi adapters | `iw dev` |
| List all interfaces | `ip link` |
| Get an IP (DHCP) | `udhcpc -i <iface>` |
| Load a driver | `modprobe <driver>` |
| Mounted filesystems | `mount` |
| Block devices | `lsblk` or `ls /dev/sd* /dev/nvme*` |

`/bin/sh` is BusyBox ash; the login shell is bash. Run `busybox --list` to see every built-in applet.
