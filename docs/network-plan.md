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

## Newest Windows-brand laptops (Linux on new hardware)
| Chip | Driver | Needs |
|---|---|---|
| Intel BE200/BE201/BE202 (Wi-Fi 7), AX211/AX411 | iwlwifi + iwlmld/iwlmvm | recent kernel + newest iwlwifi firmware |
| Realtek RTL8852x / RTL8922AE (Wi-Fi 6/6E/7) | rtw89 | recent kernel + rtw89 firmware |
| MediaTek MT7922 / MT7925 (AMD laptops) | mt7921e / mt7925e | mediatek firmware |
| Qualcomm WCN785x / FastConnect 7800 | ath12k | ath12k firmware + board files |
| Ethernet 2.5/5 GbE: Intel I225/I226, Realtek RTL8125/8126 | igc, r8169 | rtl_nic firmware |

Rule: new laptops need the **newest kernel + newest linux-firmware** we can
ship. Always pin the latest linux-firmware release in the build.

## GbE coverage (wired)
- 1 GbE: e1000/e1000e (Intel), r8169 (Realtek), alx (Killer E2x00), tg3/bnx2 (Broadcom), sky2/skge (Marvell)
- 2.5/5 GbE: igc (Intel I225/I226), r8169 (RTL8125/8126), atlantic (Aquantia/Marvell AQtion)
- USB: r8152, ax88179_178a, asix, cdc_ether, cdc_ncm
