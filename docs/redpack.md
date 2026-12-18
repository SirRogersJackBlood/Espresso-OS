# cafe-redpack — on-demand pentest toolset

The Espresso tool budget (15–20 tools) does **not** mean bundling 20 tools into
the ISO. The image ships only what is small and static (netmap, the tabletop
drill) plus one installer script, `cafe-redpack`. Everything heavier is fetched
from its upstream source the first time an operator asks for it — an "auto
stack build" instead of a bloated image.

**Scope:** authorized security testing, CTF, research and training only. The
first `install` asks the operator to acknowledge this once per guest. Nothing in
this suite runs a scan, capture or attack — it only installs the named tool.

## Use

```sh
cafe-redpack list                 # show the 15 catalogued tools and methods
cafe-redpack info metasploit      # source, method and summary for one tool
cafe-redpack install hashcat      # fetch + install one (or several) tools
```

In the desktop, **Super+D → "Pentest · Toolbox"** opens the same list in a
shell, ready to type `install` commands.

## Catalogue and install methods

| # | Tool | Method | Notes |
|---|---|---|---|
| 01 | netmap | builtin | Shipped static in the image |
| 02 | tshark | pacman | `wireshark-cli` (preinstalled on GUI) |
| 03 | tornet | pip | ByteBreach Tor IP-rotation helper |
| 04 | metasploit | pacman | `msfconsole` |
| 05 | aircrack | pacman | `aircrack-ng` 802.11 suite |
| 06 | tor | pacman | Shipped/preinstalled on GUI |
| 07 | hashcat | pacman | GPU/CPU password recovery |
| 08 | burpsuite | manual | Vendor Community build (licensing) |
| 09 | sqlmap | pacman | SQL-injection auditor |
| 10 | userscan | pip | `user-scanner` exposure search |
| 11 | shadowbroker | git | Clone to `/opt/redpack`, build per README |
| 12 | openwebrx | git | Receive-only SDR UI (OpenWebRX+) |
| 13 | vault | requested | Quantum Vault — owner source pending |
| 14 | purpleteam | builtin | Red/Purple tabletop, shipped static |
| 15 | artex | reference | Research reference — upstream withdrawn |
| 16 | sliver | release | Bishop Fox C2 — official server+client release binaries |
| 17 | sliver-gui | manual | Sliver Electron operator GUI (versioned AppImage) |
| 18 | brc4 | manual | Brute Ratel C4 — commercial, licensed; vendor only (no auto-fetch) |
| 19 | empire | git | PowerShell Empire C2 (BC-SECURITY), clone + install.sh |
| 20 | empire-gui | git | Starkiller — Empire's GUI client (BC-SECURITY) |
| 21 | redstackpro | git | redStackPro — owner's DevSecOps stack (Mik3XC, Rust/cargo) |

Methods:

- **builtin** — already in the image; nothing to fetch.
- **pacman** — official Arch repo, `pacman -S --needed`.
- **pip** — `pip install --user`; pulls `python-pip` first if missing.
- **git** — shallow clone into `/opt/redpack/<name>`; the operator builds/runs
  per the project's README.
- **release** — downloads the project's official, host-pinned GitHub release
  binaries into `/opt/redpack/<name>` over HTTPS (used by Sliver). No remote
  script is piped to a shell.
- **manual / requested / reference** — prints the upstream link and status; no
  automatic install (licensing, pending source, or no installable source).

## Why this split

The busybox-tiny **Espresso** edition cannot host Ruby (Metasploit) or Java
(Burp), so these never belong in its 50–100 MB initramfs. `cafe-redpack` targets
the **GUI** (pacstrap Arch) edition, which has a real package manager and
runtime. The lean editions stay lean; the toolset is one command away when the
operator wants it.
