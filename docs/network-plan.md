# Network plan (Phase 2b): Wi-Fi, Ethernet, USB dongles

Goal: "the whole gamut" — historic Centrino through current Wi-Fi 6/7, USB
dongles, Killer/Realtek/Intel/Broadcom Ethernet — without breaking Mission 2.

## Architecture: Core stays tiny, network is an add-on pack
```
core.iso
 ├─ kernel + BusyBox (6 MB)        ← always, boots anywhere
 └─ net.sqfs  (drivers+firmware)   ← optional pack, mounted after boot
```
- Kernel gets module support + squashfs + CD/USB/SATA storage drivers so it
  can find and mount `net.sqfs` from the boot medium.
- `net.sqfs` holds Wi-Fi/Ethernet kernel modules + only the firmware they need.
- `CORE_NET=0` → plain 6 MB Core. `CORE_NET=1` → Core + pack.
- Pentest/GUI (full Arch, systemd) install drivers/firmware as normal packages.

## Tools per edition
| Tool | Core | Pentest | GUI | Notes |
|---|---|---|---|---|
| `ip`, `ifconfig`, `route` | BusyBox | iproute2 + net-tools | same | |
| DHCP | BusyBox `udhcpc` | dhcpcd | dhcpcd / NM | |
| `iw` | static | ✅ | ✅ | |
| `wpa_supplicant` | static | ✅ | ✅ | WPA on Core |
| `iwd` / `iwctl` | ❌ | ✅ | ✅ | needs D-Bus |
| `netctl` | ❌ | ✅ | optional | needs systemd + bash |
| GUI network app | — | — | nm-applet or iwgtk | "software ++" |

## Driver coverage
| Hardware | Driver | Firmware |
|---|---|---|
| Intel Centrino 2100/2200/2915 (Toshiba era) | ipw2100, ipw2200 | ipw2x00 |
| Intel 3945 / 4965 | iwlegacy (iwl3945, iwl4965) | iwlwifi-3945/4965 |
| Intel 5000 → AX/BE (Killer Wi-Fi is Intel-based) | iwlwifi (+ iwlmvm/iwlmld) | iwlwifi-* (latest per model) |
| Qualcomm Atheros incl. Killer 1435/1525/1535 | ath5k, ath9k, ath9k_htc, ath10k, ath11k, ath12k | ath*, htc_* |
| Realtek PCIe + USB (ZenBooks often) | rtw88, rtw89, rtl8xxxu, rtl8192cu… | rtw88, rtw89, rtlwifi |
| MediaTek / Ralink incl. RT3070 dongles | rt2800usb/pci, mt76 (mt7601u, mt7921, mt7925) | rt*.bin, mediatek |
| Broadcom | b43, brcmsmac, brcmfmac | b43 (fwcutter), brcm |
| Prism / Intersil (prism54, ISL38xx) | p54pci, p54usb | not in linux-firmware → separate |
| Ethernet: Intel | e1000, e1000e, igb, igc | — |
| Ethernet: Realtek incl. Killer E3000 | r8169 | rtl_nic |
| Ethernet: Killer E2x00 (Atheros) | alx | — |
| Ethernet: Broadcom | tg3, bnx2 | tigon, bnx2 |
| USB Ethernet dongles | cdc_ether, r8152, ax88179, asix | rtl_nic |

## Open questions
- "gskill" network cards — which hardware is meant?
- "Windows native and unix" — which drivers is this?
