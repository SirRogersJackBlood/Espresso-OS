# Espresso OS · Café OS

A from-scratch Arch-style OS family, built for old hardware and small footprints —
a tiny hand-built core, a sleek software-rendered Hyprland desktop, and a
busybox-tiny pentest edition. BIOS-first, low-RAM, VirtualBox-friendly.

![Café OS](scripts/gui/assets/cafeos-wall.png)

## Editions

| Edition | What it is | Footprint |
|---|---|---|
| **Café Core** | Hand-built, static, shell-only. Max backwards compatibility, oldest machines, BIOS-first. | target 50–100 MB |
| **Café GUI** | pacstrap Arch + Hyprland (software-GL), four themes, the Quantum Unlock greeter, the Purple Lab tabletop, and the on-demand pentest toolset. | ~1 GB ISO |
| **Espresso (pentest)** | busybox-tiny, static C tools baked into the initramfs (netmap + the curated kit). No GTK/Wayland. | 50–100 MB |

## Highlights

- **Four themes** — Espresso (amber), Hacker-Chic Blue, Hacker-Chic Red, Cypher (cyan/magenta). `Super+T` cycles them; each recolors Waybar, fuzzel, cava and the panel glow.
- **Quantum Unlock greeter** — an Argon2-backed console entrance whose "tumblers" animate while the KDF runs; difficulty (5–60 s) is chosen once at setup and tied to the root credential.
- **Purple Lab** — a fictional, consented, offline red-lead tabletop (`purple-lab`) with an A–E scenario catalogue and a failure-mode debrief (detection / ingestion / process / capability).
- **cafe-redpack** — an on-demand pentest toolset installer that keeps the ISO lean: tools are fetched from upstream only when asked. See [docs/redpack.md](docs/redpack.md).
- **Software-rendered** — boots Hyprland with llvmpipe in VirtualBox with no 3D accel.

## Screenshots

> Theme art and boot splashes below are original (AI-generated) project art.
> Live desktop captures are added from a VirtualBox boot.

| Espresso | Hacker-Chic | Cypher |
|---|---|---|
| ![Espresso](scripts/gui/assets/espresso-wall.png) | ![Hacker-Chic](scripts/gui/assets/hackerchic-wall.png) | ![Cypher](scripts/gui/assets/cypher-wall.png) |

Boot splash:

![Boot splash](scripts/gui/assets/boot-splash-hackerchic.png)

## Build

Built in **WSL Arch as root** (the GUI rootfs lives outside `/mnt/c` so pacstrap
can hold real ownership/device nodes). Output ISOs land in `out/`.

```sh
# GUI edition (pacstrap -> configure -> squash -> ISO)
cd scripts/gui
sh ./10-pacstrap.sh      # package set (networkmanager, hyprland, the greeter stack…)
sh ./11-configure.sh     # themes, greeter, tools, menus, redpack
sh ./12-squash.sh        # LiveOS/airootfs.sfs
sh ./13-iso.sh           # hybrid BIOS ISO -> out/gui.iso
```

Tip: build with `OUT=/root/cafeout` (native disk) and copy the finished ISO to
`/mnt/c`, so `xorriso` never stalls writing a 1 GB file across the drvfs mount.

The curated console tools build standalone too:

```sh
cd tools/purple-lab && make test     # the C++ tabletop + its test suite
cd tools/purple-team && make test    # the red/purple drill + debrief
```

See [HANDOFF.md](HANDOFF.md) and [docs/pentest-map.md](docs/pentest-map.md) for the
full tool map and roadmap.

## Releases & the local pacman repo

ISOs and packages are published on **GitHub Releases** (a pacman repo is just
static files, so no server is needed). To consume the package channel natively,
add it to `/etc/pacman.conf`:

```ini
[espresso]
SigLevel = Optional TrustAll
Server = https://github.com/SirRogersJackBlood/Espresso-OS/releases/latest/download
```

```sh
sudo pacman -Sy
sudo pacman -S netmap purple-lab        # project tools, straight from the repo
```

Official upstream tools (nmap, wireshark-cli, metasploit, tor, hashcat, sqlmap,
aircrack-ng) come from the standard Arch mirrors; everything else is fetched
on demand via `cafe-redpack install <tool>`.

## Scope & ethics

The pentest tooling is for **authorized security testing, CTF, research and
training only.** `cafe-redpack`'s first install asks you to acknowledge this, and
the Purple Lab tabletop is fictional, consented and offline by design — it models
adversary behavior for defense, it is not an operational attack kit. See
[docs/purple-team-threatmodel.md](docs/purple-team-threatmodel.md).

## License

Project tools are GPL-2.0-only unless noted. Third-party tools installed via
`cafe-redpack` retain their own licenses.
