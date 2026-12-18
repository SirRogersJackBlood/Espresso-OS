# Café OS (GUI edition) — Codex Handoff

Handoff for picking up the custom Linux distro build. Written 2026-12-17.

---

## 1. What this project is

A custom, minimal, from-scratch Linux distribution family built in `C:\Users\Support\Documents\Arch`.
Built inside **WSL Arch as root**, tested in **VirtualBox** (VM name "ARch"). Three editions share one codebase:

- **Café OS** — tiny shell + sleek GUI (the mainstream/retail target).
- **Espresso OS** — pentest edition.
- **GUI edition** — Hyprland Wayland desktop. **This is the active focus.**

### Standing missions (always apply, Core-focused)
1. Max backwards compatibility — oldest machines, BIOS-first, low RAM.
2. Smallest possible shell-only mode.
3. Sleek slim GUI only after core; small packages.

### Hard constraints
- **Dev/test in VirtualBox only** — the user dislikes QEMU.
- **Minimize reboots.** Batch all changes into one rebuild, lint/validate before asking for a VM boot.
- **Do NOT push to GitHub without explicit confirmation.** User said "push later". No git remote; `gh` CLI not installed. 18+ GUI commits sit unpushed on local `master`.
- The wallpapers (`*-wall.png`) are the user's own Gemini AI art — cleared for use.
- User email is PRIVATE (identify-only; never send externally).

---

## 2. Current state — where we just left off

Working on an **iterative boot-test loop** driven by user screenshots. The GUI edition boots in VirtualBox and looks great (cypher cyberpunk-café theme matches the mockup). Two open problems from the last screenshot:

### PROBLEM A — Mouse does not work in the VM (BLOCKER)
Hyprland gets **no pointer motion** from VirtualBox's default *USB Tablet* device (no Guest Additions installed).
- **Fix is VM-side** (tell the user, powered off): `VBoxManage modifyvm "ARch" --mouse ps2` (or Settings → Input → Pointing Device → PS/2 Mouse). Then toggle **Input → Mouse Integration** off if needed; click to capture, Right-Ctrl to release.
- **ISO-side mitigations already added** this round (in `cafe-boot-theme`, applied at runtime via `hyprctl keyword` so they can't break boot): `cursor:no_hardware_cursors true`, `input:follow_mouse 1`, `input:sensitivity 0`. Plus existing env vars in `/root/.bash_profile`: `WLR_NO_HARDWARE_CURSORS=1`, `XCURSOR_THEME=Adwaita`, `XCURSOR_SIZE=24`.
- **If PS/2 switch does NOT fix it:** go deeper — libinput may not be binding the pointer device. Check kernel modules in the live initramfs (`scripts/gui/13-iso.sh` cafelive hook) — ensure `psmouse` / `evdev` / `vmmouse` are available; inspect `libinput list-devices` in the running VM.

### PROBLEM B — Floating panel placement (FIXED this round, needs verification)
Earlier the three panels (btop/terminal/cava) piled up overlapping in the screen center because placement used `movewindowpixel ... class:<name>` which silently failed. **Rewrote** to `spawn_place()` in `/usr/bin/cafe-layout`: launch each window, poll `hyprctl activewindow -j` until its `class` matches, then `resizeactive exact` + `moveactive exact`. Unverified in a boot yet.

### Just-added features (this round, built into current `out/gui.iso`)
- **Hybrid "dashboard + desktop" layout**: btop left-half + terminal right-half occupying top ~62%, full-width cava strip below, bottom ~40% left as open clickable wallpaper. Geometry computed from live resolution in `cafe-layout` (responsive).
- **Clickable bottom dock**: a SECOND waybar instance (`dock.jsonc` + themed `dock.css`), buttons: Files (pcmanfm) · Term (foot) · Edit (nvim) · Monitor (btop) · Card (cafe-card) · Menu (fuzzel). Launched by `cafe-boot-theme`.
- **Window drag**: Super+Left-drag = move, Super+Right-drag = resize (registered live via `hyprctl keyword bindm`). Note: this replaced the old Super+right-click=fuzzel bind (removed to avoid button conflict). Menu is now on Super+D, dock Menu button, and waybar launcher.
- **Per-theme dock styling**: cypher = cyan border/magenta accent; espresso = amber; hackerchic = turquoise.

**The current `out/gui.iso` (1023 MiB) contains all of the above and is ready for the next boot test.** Last question left hanging to the user: whether they want the VBox mouse steps saved as a checklist (minor — the one-liner above suffices).

---

## 3. Build workflow (critical — get this right)

All building happens in WSL Arch as root. The rootfs already exists at `/root/cafeos-gui-root`.

**Full rebuild pipeline** (run from repo root inside WSL, `export GUI_ROOT=/root/cafeos-gui-root`):
```sh
bash scripts/gui/11-configure.sh   # regenerates ALL config into the rootfs (fast)
bash scripts/gui/12-squash.sh      # mksquashfs -> ~977M (minutes)
bash scripts/gui/13-iso.sh         # BIOS/ISOLINUX ISO -> out/gui.iso (1023 MiB)
```

**Invoking WSL from the Windows side** — MUST use a heredoc (inline `-lc '...'` mangles `$R`, `$f`, loop vars):
```sh
wsl.exe -u root bash -s <<'EOF'
set -e
cd /mnt/c/Users/Support/Documents/Arch
export GUI_ROOT=/root/cafeos-gui-root
bash scripts/gui/11-configure.sh 2>&1 | tail -2
bash scripts/gui/12-squash.sh 2>&1 | tail -2
bash scripts/gui/13-iso.sh 2>&1 | tail -3
ls -la out/gui.iso
EOF
```
Run squash+iso **in the background** (several minutes). Always `sh -n scripts/gui/11-configure.sh` to lint before rebuilding.

**WSL package ops** (host pacman into the rootfs):
- Install: `pacman -Sy --noconfirm --needed --disable-sandbox --root $R --dbpath $R/var/lib/pacman --cachedir /var/cache/pacman/pkg <pkg>`
- Remove: `pacman -R --root $R --dbpath $R/var/lib/pacman -ns --noconfirm <pkg>`
- Query: `pacman -Q --root $R --dbpath $R/var/lib/pacman <pkg>`

---

## 4. Key files

- `scripts/gui/10-pacstrap.sh` — package list. Current lean retail set: `base linux linux-firmware mesa hyprland seatd polkit ttf-dejavu swaybg waybar foot xorg-xwayland fastfetch neovim nano gnome-themes-extra adwaita-icon-theme ttf-nerd-fonts-symbols-mono cava alsa-utils conky btop fuzzel pcmanfm`. (Dropped 12 redundant pkgs; dev tools live in Core/Espresso editions.)
- `scripts/gui/11-configure.sh` — **THE main generator.** All Hyprland/waybar/foot/fastfetch/cava/conky/btop/fuzzel/dock config + `/usr/bin` helper scripts are heredoc'd here. ~950 lines. **Most edits happen here.**
- `scripts/gui/12-squash.sh` — mksquashfs.
- `scripts/gui/13-iso.sh` — cafelive initramfs hook + BIOS ISO with graphical vesamenu boot menu (3 themes × 5 resolutions submenu via `cafe.theme=` / `cafe.res=` kernel params).
- `scripts/gui/assets/` — wallpapers (`espresso-wall.png`, `hackerchic-wall.png`, `cypher-wall.png`), `album-*.png`, `boot-splash*.png`, `cava-demo.raw`.
- `C:\Users\Support\.claude\projects\C--Users-Support-Documents-Arch\memory\arch-iso-project.md` — the durable project memory (goals/decisions). Keep it updated.

### Helper scripts generated into `/usr/bin` (all defined inside 11-configure.sh)
`cafe-boot-theme` (applies theme from kernel cmdline at session start + sets borders/cursor/drag-binds/res), `cafe-theme` (live theme switcher; aliases amber/blue/neon), `cafe-layout` (builds the floating dashboard+desktop), `cafe-card` (toggle conky now-playing card, Super+N), `cafe-cava-feed` (streams demo loop into cava FIFO), `cafe-audio [on|off]`, `cafe-nowplaying`, `cafe-host`, `cafe-vpn-status`.

---

## 5. Theme architecture

Everything keys off `$theme` ∈ {espresso, hackerchic, cypher}. Per-theme config files are **symlink-swapped**:
- `cafe-boot-theme` reads `cafe.theme=` from `/proc/cmdline`, repoints symlinks for waybar style.css + **dock.css**, foot colors.ini, fastfetch config.jsonc, gtk.css, cava config, conky.conf, btop cafe-active.theme, fuzzel.ini — then launches swaybg + waybar + dock, and after Hyprland IPC is up sets borders/cursor/drag-binds/resolution.
- `cafe-theme <name>` does the same live + restarts bars and (via `cafe-layout`) the floating panels.
- Boot menu param `cafe.res=WxH` overrides resolution (validated).

---

## 6. Hard-won lessons (do not relearn these)

- **Hyprland 0.57 uses `hyprland.lua`** (NOT hyprland.conf). API: `hl.monitor()`, `hl.config({...})`, `hl.bind()`, `hl.dsp.exec_cmd()`, `hl.on("hyprland.start", fn)`, `hl.window_rule({...})`. Keep the Lua file minimal — a parse error stops the compositor. **Do risky/uncertain keywords at runtime via `hyprctl keyword` in cafe-boot-theme, never in the Lua file** (that's why drag-binds and cursor fixes live there).
- **window_rule percent `move` does NOT apply reliably** (percent `size` DOES). Position floating windows with `moveactive exact` / `resizeactive exact` after they focus — not by class-regex dispatch, which silently no-ops here.
- **foot `line-height`/`font` sizes are in POINTS, not pixels.** A stray `line-height` made btop rows ~18px and triggered "Terminal size too small needed 80x24". btop's foot profile (`btop.ini`) uses `font=monospace:size=8`, `pad=6x6`, **no line-height**.
- **fastfetch `type:file` logo art is LITERAL** — use single backslashes, not `\\`.
- **conky**: `own_window_argb_visual` removed, `own_window_argb_value` deprecated → use `own_window_color='#AARRGGBB'`. `own_window_hints` must NOT include `below` (card hides behind tiles).
- **VirtualBox**: software GL forced (`LIBGL_ALWAYS_SOFTWARE=1`, `GALLIUM_DRIVER=llvmpipe`) because vmwgfx hardware GL renders black. `AQ_NO_ATOMIC=1` needed for the DRM backend. No Guest Additions → limited modes AND the mouse issue above.
- **eww and archey4 are AUR-only** → substituted conky and fastfetch respectively.

---

## 7. Immediate next steps for whoever picks this up

1. Wait for the user's next boot-test screenshot of the current `out/gui.iso`.
2. Confirm **mouse works** after the PS/2 switch; if not, dig into libinput/initramfs modules.
3. Confirm the **floating layout lands correctly** (no center pile-up) and the **dock appears + clicks**.
4. Confirm **Super+drag** move/resize works.
5. Tune proportions / dock polish per feedback.
6. Deferred by user: **roadmap item 5 "add more tools"** (do NOT start until user says ready). Also still pending: GitHub push ("push later"), optional clean-pacstrap trim (lingering pipewire).

Iterate by editing `11-configure.sh`, lint, batch-rebuild, hand back one ISO per boot test. Keep reboots minimal.
