# cafe-redpack — on-demand pentest toolset

The ISO stays lean: it ships only what is small and static (netmap, the tabletop
drill) plus one installer script, `cafe-redpack`. Everything heavier is fetched
from its upstream source the first time an operator asks for it — an "auto
stack build" instead of a bloated image. Because the installers are a few KiB of
metadata, the catalogue can grow large without touching ISO size.

The catalogue is now **72 tools across 12 kill-chain categories** (Recon, OSINT,
Exploitation & Web, Credential Access, C2, Evasion, Reverse Engineering & Mobile,
Collection, Wordlists & Payloads, Labs & Practice, Purple/Defense, Reference).
`cafe-redpack list` and the GUI menu render straight from the manifest, so this
doc's table below covers the original core set — run `cafe-redpack list` for the
authoritative, always-current catalogue.

**Excluded by policy:** offensive malware with no authorized-testing use is not
catalogued (e.g. SpyNote and other RATs/stalkerware). cafe-redpack installs
legitimate, upstream-sourced security tools only.

**Scope:** authorized security testing, CTF, research and training only. The
first `install` asks the operator to acknowledge this once per guest. Nothing in
this suite runs a scan, capture or attack — it only installs the named tool.

## Use

```sh
cafe-redpack list                 # kill-chain view of all catalogued tools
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
