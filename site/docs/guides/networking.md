---
title: Networking
sidebar_position: 1
---

# Networking

Core stays tiny by shipping drivers and firmware as an optional **RedSquash** pack on the boot medium. Bring it up on demand:

```bash
netpack on
```

This reassembles the pack from its erasure shares, mounts it, and loads the driver modules and firmware. Then:

```bash
iw dev            # list Wi-Fi adapters
ip link           # list all network interfaces
```

## Wi-Fi (WPA)

```bash
modprobe cfg80211 mac80211
wpa_supplicant -B -i wlan0 -c <(wpa_passphrase "SSID" "password")
udhcpc -i wlan0
```

## Ethernet

```bash
ip link set eth0 up
udhcpc -i eth0
```

Turn the pack back off with `netpack off`.
