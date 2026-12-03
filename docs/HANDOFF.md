# Café OS / Espresso OS — Project Handoff

**For the next assistant taking over.** This is a hand-built, minimal Linux distro
(LFS-inspired, Arch-tooling-adjacent, but kernel+BusyBox+initramfs built by hand —
*not* archiso). Two editions share one codebase. Everything below is current as of
the last commit on branch `master`.

Repo: `C:\Users\Support\Documents\Arch` (Windows host; **all builds run in WSL Arch**).
Owner GitHub: **Mik3XC**. License on original tools: **GPL-2.0**.

---

## 1. The two editions

- **Café OS** — the Core (tiny shell-only) + a future GUI desktop. Amber/coffee ASCII theme.
- **Espresso OS** — the pentest edition = Core + a pentest tool layer. Darker "roast" theme
  (amber base, red accents). Hostname `espresso`.

Build model: **one kernel/initramfs/boot chain, selected by `EDITION`.** `core` is the
6 MB shell; `pentest` reuses the whole Core chain and adds networking-on-by-default,
an identity overlay, and static pentest tools compiled into the initramfs.

## 2. Three standing missions (apply to EVERY decision — Core-focused)

1. **Backwards compatible** — oldest machines, x86_64 baseline (x86-64-v1), BIOS-first, low RAM.
2. **Smallest possible shell-only (no-UI) mode** — runs from RAM. (This is a *Core* constraint;
   Espresso is allowed to be bigger and ship its kit ready.)
3. **Sleek slim custom GUI only AFTER core is built**, small packages.

## 3. Key locked-in decisions

- x86_64 only. One **hybrid ISO** per edition (BIOS + UEFI from the same image).
- Core bootloader = **ISOLINUX (BIOS) + EFISTUB (UEFI)**, initramfs embedded in the kernel.
- Pentest bootloader = **Limine** — *decided but DEFERRED*; Espresso currently reuses
  ISOLINUX+EFISTUB. (Swapping to Limine is an open follow-up.)
- GUI = **Hyprland (Wayland)** with a software-render fallback (sway/labwc on pixman), done last.
- Core shell = static **BusyBox ash** as `/bin/sh` + a static **bash** login shell.
- Pentest = user's OWN curated toolset, **15–20 tools max** (not Kali/BlackArch). `netmap` is #1.
- Dev/test in **VirtualBox VM only** (user hates QEMU, avoids USB). **Minimize reboots** — batch
  changes per rebuild; validate static binaries compile in WSL before booting the VM.
- Aesthetic reference: ASCII-Magic (ascii-magic.com).
- Planned: guided AUI-style installer (Phase 8), Core encryption + Windows dual-boot options.

Context the user may mention: **RedTail-X** = user's own Reed-Solomon erasure-code paper
(Rust, github.com/Mik3XC/DarkRock) — a C port lives in `tools/redtail`. **KRR** = kernel ridge
regression (ML math, unrelated to the Linux kernel). "Secret App" and "Onyx Desktop" (P2P Tor
chat) are user's future apps, vision TBD.

---

## 4. How to build (WSL Arch, as root, in the repo)

```sh
# Core (plain 6 MB shell):
EDITION=core    KERNEL_VER=6.18.57 ./scripts/build.sh      # -> out/core.iso
# Core + network pack:
CORE_NET=1 EDITION=core KERNEL_VER=6.18.57 ./scripts/build.sh
# Espresso (pentest; networking + tools on by default):
EDITION=pentest KERNEL_VER=6.18.57 ./scripts/build.sh      # -> out/pentest.iso
```

From the Windows side the user runs these via `wsl bash -lc "cd /mnt/c/Users/Support/Documents/Arch && EDITION=... KERNEL_VER=6.18.57 ./scripts/build.sh"`.
Builds are long (kernel compile); run them backgrounded. `src/` and `out/` are gitignored.

### Build defaults (in `scripts/config.sh`)
- `KERNEL_VER` is **required** (no default). Currently using **6.18.57**.
- `EDITION`: `core` | `pentest` | `gui`. Per-edition: pentest/gui default `CORE_NET=1` and get
  ISO labels `ESPRESSO`/`CAFEOS`; core defaults `CORE_NET=0`, label `CORE`.
- `NET_SET` default `test` (user's own hardware drivers, VM-friendly) | `all` (whole gamut).
- `LINUX_FW_VER` default `20261019` (already downloaded in `src/`).
- `BUSYBOX_VER=1.37.0`, `BASH_VER=5.3`, `WITH_BASH=1`, `UCODE=none`.

### Build step order (`scripts/build.sh`)
`00-ucode → 01-busybox → 01b-bash → 01c-cafetree → 01d-brew → 02-rootfs → 02b-pentest → 02c-nmap →
03-kernel → 05-netpack → 06-nettools → 07-pack → 04-iso`

- `02-rootfs.sh` copies `rootfs/` then overlays `rootfs-<edition>/` if present.
- `02b-pentest.sh` (no-op unless `EDITION=pentest`) compiles `PENTEST_TOOLS` static into the
  initramfs **before** the kernel embeds it. Grow the toolset by adding names to that list.
- `02c-nmap.sh` builds static Nmap for Espresso and installs its runtime data. The build
  uses the pinned upstream release and bundled libraries, with Lua/NSE, OpenSSL and
  libssh2 disabled. Espresso enables `CONFIG_EPOLL` for Nmap's default event engine.
- `03-kernel.sh`: base kernel = `config/kernel/core.config` + `storage.config` (always), plus an
  optional `config/kernel/<edition>.config` overlay, plus net/ucode fragments when enabled.
  Embeds the initramfs via `INITRAMFS_SOURCE`. Has a dropped-symbol warning check (tinyconfig
  silently drops symbols whose deps aren't met — see gotchas).
- `04-iso.sh` writes the hybrid ISO to `out/<edition>.iso`.
- `05/06/07` build the **RedSquash** network pack (only when `CORE_NET=1`).

---

## 5. Status — what WORKS (all verified in VM)

- **Core**: BIOS+UEFI boot, bash login, amber coffee splash, `brew` fetch greeting,
  `tree`/`cafetree`, networking (`netpack on` → `net-up eth0` → DHCP lease 10.0.2.15, ping OK),
  **persistence** (CAFEDATA partition auto-bound over `/root`, survives clean reboot),
  clean `reboot`/`poweroff` wrappers.
- **Espresso’s 50 MiB image** boots in VirtualBox with hostname `espresso`, a red roast
  prompt and the amber espresso-cup splash. `brew` says "Espresso OS (Pentest)" with the
  `e s p r e s s o` cup label. Networking works and `netmap` renders the bundled sample.
  In the live check, `netpack on` listed `eth0` and reported 55 available modules.
  Nmap scanned TCP port 80 on `127.0.0.1` and `netmap` rendered `1 host · 0 open ports`.

### Core ships
bash, `tree`(cafetree), `brew`(fetch), `netpack`, `net-up`, `redtail`, `persist`,
`reboot`/`poweroff` wrappers, `splash`. Storage drivers (SATA/NVMe/USB, ext2/4/vfat/iso9660).

### Espresso adds
`netmap` (nmap-XML → themed host/port map), static Nmap 7.993 and its data files,
espresso identity overlay, bundled
`/usr/share/netmap/sample.xml`.

---

## 6. HARD-WON LESSONS / gotchas (do not relearn these)

- **tinyconfig silently drops** kernel symbols whose deps are unmet (CONFIG_BLOCK, SHMEM,
  MISC_FILESYSTEMS, SCSI/ATA, ISO9660...). Fragments must re-enable prerequisites. 03-kernel
  warns about dropped requested symbols — heed it.
- **BusyBox `mount` needs `-o bind`, NOT `--bind`** (the long flag silently fails).
- **ext2 has no journal** → an unclean reboot corrupts `/root`. Fix in place: `/bin/reboot` and
  `/bin/poweroff` wrappers `sync` + `persist off` before the reboot syscall, and the data
  partition mounts `-o sync`. BusyBox has no `mkfs.ext4`/`e2fsck`, so **clean shutdown is the
  only safeguard** — a hard VM power-off can still corrupt it. Tell the user to use the
  `reboot`/`poweroff` commands, not VirtualBox hard-off.
- `rootfs/` overlay (`cp -a`) runs AFTER BusyBox install, so files in `rootfs/bin/*` (and
  `rootfs-<edition>/bin/*`) **override BusyBox applet symlinks**. That's how `reboot`/`splash` win.
- **Console has no 256-color.** Use VGA ANSI: color 3 = amber/brown (Café), color 1 = red
  (Espresso accent). Keep red to small accents — a full-red dense ASCII blob is unreadable
  (the user rejected it). `PS1` does NOT expand `\xNN`; use literal UTF-8 chars.
- **Dense shaded ASCII art (`░▒▓█`) reads as a blob**, especially in red. Espresso's splash was
  switched to clean **line-art**. Core's splash still uses the blob art (`assets/ascii/
  coffee-steam.txt`) — an open item to clean up for consistency.
- `brew` prints `printf` by byte width, so non-ASCII (é) in aligned art misaligns — keep cup art
  plain ASCII. `brew` reads OS name from `/etc/os-release` PRETTY_NAME.
- **Firmware**: linux-firmware nests files in vendor subdirs; modules request flat names — the
  netpack resolves via a basename index. Trim via `modinfo -F firmware` (357 MB → 28 MB).
- BusyBox `udhcpc` needs `/usr/share/udhcpc/default.script` to actually apply a lease.
- **Build flakiness seen once**: a parallel BusyBox link failed with `Error 1` then succeeded on
  retry — treat a lone link failure as transient and re-run before investigating.
- WSL `du` misreports on the Windows drvfs mount — use `stat -c%s` for real sizes.
- PowerShell chokes on `(` in strings (e.g. "(Pentest)"); prefer the Bash tool via `wsl.exe` for
  shell one-liners with parens.

---

## 7. File map (the important bits)

```
scripts/config.sh       shared build vars (edition-aware defaults)
scripts/build.sh        orchestrator (step order above)
scripts/02-rootfs.sh    assembles initramfs; applies rootfs-<edition>/ overlay
scripts/02b-pentest.sh  compiles PENTEST_TOOLS static into initramfs (pentest only)
scripts/02c-nmap.sh     builds the static Nmap CLI and installs its data (pentest only)
scripts/03-kernel.sh    kernel config + build + initramfs embed
scripts/04-iso.sh       hybrid ISO (ISOLINUX + EFISTUB)
scripts/05-netpack.sh   net drivers+firmware -> net.sqfs
scripts/06-nettools.sh  static iw + wpa_supplicant (WPA2-PSK)
scripts/07-pack.sh      seal net.rsq (RedSquash) after tools added
scripts/redsquash.sh    pack/unpack = SquashFS-xz + RedTail-X erasure shares
config/kernel/*.config  core, storage, net, net-test/all, ucode fragments
rootfs/                 shared base: init, etc/{profile,os-release,passwd,hostname},
                        bin/{persist,netpack,net-up,splash,reboot,poweroff}
rootfs-pentest/         Espresso overlay: etc/{hostname,os-release,profile.theme},
                        bin/splash, usr/share/netmap/sample.xml
tools/redtail/          RedTail-X erasure codec (C, GPL-2.0)
tools/cafetree/         themed `tree`
tools/brew/             system fetch (reads /etc/os-release)
tools/netmap/           Espresso nmap-XML map (pentest tool #1)
site/                   Docusaurus docs micro-site (Café OS amber theme)
docs/                   plans: installer, network, redtail-x integration, ascii-tools
```

`rootfs/init` is PID 1: mounts proc/sys/dev/tmp, sets hostname from `/etc/hostname`, auto-activates
persistence if a CAFEDATA partition exists, hints netpack, runs `/bin/splash`, execs bash --login.

The **profile theme hook**: `rootfs/etc/profile` sources `/etc/profile.theme` if present;
`rootfs-pentest/etc/profile.theme` sets the red Espresso prompt. Add new editions the same way.

---

## 8. Open follow-ups / NEXT STEPS (pick with the user)

1. **Core splash cleanup** — give Core's splash the same clean line-art treatment Espresso got
   (Core still uses the dense `coffee-steam.txt` blob). User hasn't decided yet.
2. **Static Nmap 7.993 is complete.** Both boot paths contain the same kernel. The packaged
   binary and service database passed the WSL checks, and the loopback XML pipeline passed
   in VirtualBox. [Loopback check](../tools/netmap/README.md)
3. **Pentest tool #2** of the 15–20 (see `docs/ascii-tools.md` for the planned suite:
   wireshark-mod/tcp-handshake, etc.).
4. **Limine bootloader** for Espresso (the deferred decision).
5. **GUI base** — Hyprland + software-render fallback track (the big Phase after Core).
6. **Guided installer** (Phase 8) — AUI-style, with encryption + Windows dual-boot.
7. `NET_SET=all` whole-gamut firmware build for shipping; WPA3-SAE/EAP-TLS (needs OpenSSL).

---

## 9. Working style the user expects

Batch changes, build in WSL, user only reboots the VM to test. Validate binaries compile before
asking for a boot. Keep menus/UX plain-text. Commit with `Co-Authored-By: Claude Opus 4.8`.
The user iterates visually ("let me see it") and gives blunt aesthetic feedback — show the exact
ASCII/output you're about to ship. Recent milestones in commit history; project memory notes
major phase completions.
```
```
```
Last VM-verified build was f7dbfbf ("Espresso: ship static Nmap for netmap").
```
