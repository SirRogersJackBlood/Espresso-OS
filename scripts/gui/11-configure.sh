#!/bin/sh
# Café OS GUI edition — step 2: configure the pacstrapped rootfs so tty1
# autologins root and launches Hyprland (software-GL fallback for VMs), with a
# minimal amber-themed config that opens a foot terminal.
set -eu
GUI_ROOT="${GUI_ROOT:-/root/cafeos-gui-root}"
log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
[ -d "$GUI_ROOT" ] || { echo "run 10-pacstrap.sh first"; exit 1; }
R="$GUI_ROOT"
# Repo root, derived from this script's location (scripts/gui/11-configure.sh),
# so asset paths resolve no matter the current working directory.
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT_DIR=$(cd -- "$SCRIPT_DIR/../.." && pwd)

log "hostname + console + os-release"
echo cafe > "$R/etc/hostname"
echo "KEYMAP=us" > "$R/etc/vconsole.conf"
cat > "$R/etc/os-release" <<'EOF'
NAME="Café OS"
PRETTY_NAME="Café OS (GUI)"
ID=cafeos
VERSION="GUI"
ANSI_COLOR="0;33"
HOME_URL="https://github.com/Mik3XC"
EOF

log "tty1 autologin (root) + multi-user default target"
install -d "$R/etc/systemd/system/getty@tty1.service.d"
cat > "$R/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin root --noclear %I $TERM
EOF
# We have no display manager — Hyprland launches from the tty1 login shell — so
# the system must boot to multi-user.target, not systemd's compiled-in default
# graphical.target (which pulls display-manager.service and can stall the boot).
ln -sf /usr/lib/systemd/system/multi-user.target \
    "$R/etc/systemd/system/default.target"

log "launch Hyprland on tty1 login"
cat > "$R/root/.bash_profile" <<'EOF'
# Start Hyprland automatically on the first virtual terminal.
if [ "$(tty)" = /dev/tty1 ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    export XDG_RUNTIME_DIR=/run/user/0
    mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
    export XDG_CACHE_HOME=/root/.cache
    mkdir -p "$XDG_CACHE_HOME"
    # Do NOT force LIBSEAT_BACKEND=builtin: agetty --autologin already creates a
    # logind session that owns seat0, so the builtin backend can't become DRM
    # master and CBackend::create() fails. Let libseat use the logind session.
    # AQ_NO_ATOMIC: VirtualBox's vmwgfx is flaky with atomic mode-setting, which
    # aquamarine uses by default — disabling it lets the DRM backend come up.
    export AQ_NO_ATOMIC=1
    # Pin to SOFTWARE GL (llvmpipe, scanned out via kms_swrast). VirtualBox's
    # vmwgfx *hardware* GL is unreliable — it renders a black screen on most
    # boots (and the stuck DRM master then blocks VT switching). Software GL is
    # slower but draws deterministically every boot, and matches the project's
    # no-GPU / oldest-machines fallback goal.
    export LIBGL_ALWAYS_SOFTWARE=1
    export GALLIUM_DRIVER=llvmpipe
    export WLR_RENDERER_ALLOW_SOFTWARE=1
    export WLR_NO_HARDWARE_CURSORS=1
    export AQ_FORCE_LINEAR_BLIT=1
    echo "== /dev/dri (GPU render nodes) =="; ls -l /dev/dri 2>&1
    # Hyprland refuses to run as root unless this flag is passed. The live ISO
    # autologins root, so without it the compositor exits immediately.
    echo "== launching Hyprland (log -> /hypr.log) =="
    Hyprland --i-am-really-stupid 2>&1 | tee /hypr.log
    echo
    echo "=================================================="
    echo " Hyprland exited. Last lines of its log:"
    echo "=================================================="
    tail -n 25 /hypr.log
    echo "--------------------------------------------------"
    echo " You are at a shell. Re-run: Hyprland   |   full log: cat /hypr.log"
fi
EOF

log "minimal amber Hyprland config (Lua — Hyprland 0.57 uses hyprland.lua)"
install -d "$R/root/.config/hypr"
# Hyprland 0.57 reads ~/.config/hypr/hyprland.lua (NOT hyprland.conf). Keep this
# minimal and use only dispatchers confirmed present in this build so a parse
# error can never stop the compositor from starting. foot is our terminal.
cat > "$R/root/.config/hypr/hyprland.lua" <<'EOF'
-- Café OS — first-boot Hyprland config (amber coffee accents).
-- Pin a small 16:9 default (VirtualBox's "preferred" mode is often oddly
-- large/shaped). Change with: hyprctl keyword monitor ,1280x720,auto,1
hl.monitor({ output = "", mode = "1280x720", position = "auto", scale = 1 })

local mainMod = "SUPER"

hl.config({
    general = {
        gaps_in     = 6,
        gaps_out    = 12,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(cc8844ee)" } },
            inactive_border = "rgba(3a2a1aaa)",
        },
    },
    -- Soft rounding + gentle depth (inactive windows recede). Blur stays off
    -- so it's smooth under software GL in VirtualBox.
    decoration = {
        rounding         = 9,
        active_opacity   = 1.0,
        inactive_opacity = 0.93,
    },
    -- Hide the error overlay (the benign "started without start-hyprland"
    -- advisory lives there; we launch Hyprland directly by design).
    debug = { suppress_errors = true },
})

-- Keybinds (only exec_cmd + window.close are used — both guaranteed valid).
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("hyprctl dispatch exit"))

-- Autostart: cafe-boot-theme (wallpaper + bar + border per kernel cmdline),
-- then a terminal.
hl.on("hyprland.start", function()
    hl.exec_cmd("cafe-boot-theme")
    hl.exec_cmd("foot")
end)
EOF
rm -f "$R/root/.config/hypr/hyprland.conf"

log "wallpapers: original signature art (espresso NYC dusk + hacker-chic synthwave)"
install -d "$R/usr/share/backgrounds"
# Original, built-from-scratch art — fully shippable (no third-party images).
install -m644 "$ROOT_DIR/scripts/gui/assets/espresso-wall.png" \
    "$R/usr/share/backgrounds/espresso-wall.png"
install -m644 "$ROOT_DIR/scripts/gui/assets/hackerchic-wall.png" \
    "$R/usr/share/backgrounds/hackerchic-wall.png"
# Keep the old amber-matrix as an extra, if present.
[ -f "$ROOT_DIR/scripts/gui/assets/cafeos-wall.png" ] && \
    install -m644 "$ROOT_DIR/scripts/gui/assets/cafeos-wall.png" \
        "$R/usr/share/backgrounds/cafeos-wall.png"

log "waybar: clock + workspaces, amber + blue themes (bar matches wallpaper)"
install -d "$R/root/.config/waybar"
cat > "$R/root/.config/waybar/config.jsonc" <<'EOF'
{
    "layer": "top",
    "position": "top",
    "height": 26,
    "spacing": 4,
    "modules-left": ["hyprland/workspaces"],
    "modules-center": ["custom/brand"],
    "modules-right": ["cpu", "memory", "network", "custom/vpn", "clock"],
    "hyprland/workspaces": {
        "format": "{id}",
        "on-click": "activate"
    },
    "custom/brand": {
        "format": "café OS",
        "tooltip": false
    },
    "cpu":    { "format": "CPU {usage}%", "interval": 2 },
    "memory": { "format": "RAM {percentage}%", "interval": 5 },
    "network": {
        "format-wifi": "{essid} {signalStrength}%",
        "format-ethernet": "NET {ipaddr}",
        "format-disconnected": "NET down",
        "tooltip-format": "{ifname}  {ipaddr}",
        "interval": 5
    },
    "custom/vpn": {
        "exec": "cafe-vpn-status",
        "interval": 5,
        "tooltip": true
    },
    "clock": {
        "format": "{:%a %d %b  %H:%M}",
        "format-alt": "{:%a %d %b  %I:%M %p}",
        "tooltip-format": "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>"
    }
}
EOF
# Sleek/stealth bars: small font, translucent background (wallpaper glows
# through), active workspace as a filled accent pill, centered café OS wordmark.
# Two themes only, named to concept:
#   Espresso Lyfe — amber grounds / crema on deep espresso (default)
#   Hacker Chic   — electric blue + turquoise over the lounge scene
cat > "$R/root/.config/waybar/style-espresso.css" <<'EOF'
/* Espresso Lyfe — amber grounds, NYC-street coffee. */
* { font-family: "DejaVu Sans Mono"; font-size: 11px; min-height: 0; }
window#waybar { background: rgba(16,11,7,0.74); color: #cba06a; }
#workspaces button { color: #7a6448; padding: 0 6px; margin: 2px 1px; background: transparent; border-radius: 6px; }
#workspaces button.active { color: #140f07; background: #cc8844; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: #2a1a0c; }
#custom-brand { color: #e8b878; font-weight: bold; letter-spacing: 3px; }
#cpu, #memory, #network, #custom-vpn { color: #cba06a; padding: 0 8px; }
#custom-vpn { color: #d98a46; }
#clock { color: #f0c88c; padding: 0 10px 0 8px; font-weight: bold; }
EOF
cat > "$R/root/.config/waybar/style-hackerchic.css" <<'EOF'
/* Hacker Chic — electric blue sunrise at the lounge. */
* { font-family: "DejaVu Sans Mono"; font-size: 11px; min-height: 0; }
window#waybar { background: rgba(7,11,16,0.74); color: #7fd4e8; }
#workspaces button { color: #567f90; padding: 0 6px; margin: 2px 1px; background: transparent; border-radius: 6px; }
#workspaces button.active { color: #04131a; background: #40e0d0; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: #123540; }
#custom-brand { color: #82f0ff; font-weight: bold; letter-spacing: 3px; }
#cpu, #memory, #network, #custom-vpn { color: #7fd4e8; padding: 0 8px; }
#custom-vpn { color: #38bdf8; }
#clock { color: #9fe8ff; padding: 0 10px 0 8px; font-weight: bold; }
EOF
# Active style is a symlink; default = Espresso Lyfe. `cafe-theme` repoints it.
ln -sf style-espresso.css "$R/root/.config/waybar/style.css"

log "cafe-boot-theme (applies theme at session start from kernel cmdline)"
cat > "$R/usr/bin/cafe-boot-theme" <<'EOF'
#!/bin/sh
# Run by Hyprland autostart. Picks the theme from the kernel cmdline
# (cafe.theme=espresso|hackerchic, default espresso), points the config
# symlinks, then launches the wallpaper + bar and sets the window border.
theme=espresso
for tok in $(cat /proc/cmdline 2>/dev/null); do
    case "$tok" in cafe.theme=*) theme=${tok#cafe.theme=} ;; esac
done
case "$theme" in espresso|hackerchic) ;; *) theme=espresso ;; esac
cfg="$HOME/.config"
case "$theme" in
  espresso)   wall=/usr/share/backgrounds/espresso-wall.png;   border="rgba(cc8844ee)" ;;
  hackerchic) wall=/usr/share/backgrounds/hackerchic-wall.png; border="rgba(40e0d0ee)" ;;
esac
ln -sf "style-$theme.css"    "$cfg/waybar/style.css"        2>/dev/null || true
ln -sf "colors-$theme.ini"   "$cfg/foot/colors.ini"         2>/dev/null || true
ln -sf "config-$theme.jsonc" "$cfg/fastfetch/config.jsonc"  2>/dev/null || true
swaybg -m fill -i "$wall" >/dev/null 2>&1 &
waybar >/dev/null 2>&1 &
# The border needs Hyprland's IPC up; retry briefly.
( for i in 1 2 3 4 5; do
    hyprctl keyword general:col.active_border "$border" >/dev/null 2>&1 && break
    sleep 0.5
  done ) &
EOF
chmod +x "$R/usr/bin/cafe-boot-theme"

log "cafe-theme switcher (wallpaper + bar + border, matched)"
cat > "$R/usr/bin/cafe-theme" <<'EOF'
#!/bin/sh
# cafe-theme [espresso|hackerchic] — switch the whole Café OS look at once:
# wallpaper + waybar + window border + foot terminal palette + fastfetch logo.
#   espresso   -> NYC-dusk wallpaper  + amber grounds everything (default)
#   hackerchic -> synthwave wallpaper + electric blue/turquoise everything
# Aliases: amber=espresso, blue=hackerchic.
set -eu
theme="${1:-espresso}"
case "$theme" in amber) theme=espresso ;; blue) theme=hackerchic ;; esac
cfg="$HOME/.config"
case "$theme" in
  espresso)   wall=/usr/share/backgrounds/espresso-wall.png;   border="rgba(cc8844ee)" ;;
  hackerchic) wall=/usr/share/backgrounds/hackerchic-wall.png; border="rgba(40e0d0ee)" ;;
  *) echo "usage: cafe-theme [espresso|hackerchic]"; exit 1 ;;
esac
ln -sf "style-$theme.css" "$cfg/waybar/style.css"
# Terminal palette + fetch logo follow the theme (new foot windows pick it up).
ln -sf "colors-$theme.ini"    "$cfg/foot/colors.ini"      2>/dev/null || true
ln -sf "config-$theme.jsonc"  "$cfg/fastfetch/config.jsonc" 2>/dev/null || true
# Swap the wallpaper: kill swaybg and relaunch it on the new image. swaybg has
# no IPC — this restart is the reliable way and works under software GL.
pkill swaybg >/dev/null 2>&1 || true
sleep 0.2
swaybg -m fill -i "$wall" >/dev/null 2>&1 &
# Window border follows the theme (live).
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl keyword general:col.active_border "$border" >/dev/null 2>&1 || true
fi
# Restart the bar so it picks up the repointed style.css.
pkill waybar >/dev/null 2>&1 || true
( sleep 0.3; waybar >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
echo "cafe-theme: $theme"
EOF
chmod +x "$R/usr/bin/cafe-theme"

log "foot terminal: theme-aware colors (espresso amber / electric blue chic)"
install -d "$R/root/.config/foot"
# foot.ini pulls colors from colors.ini (a symlink cafe-theme repoints). foot
# resolves a relative include against the config's own directory.
cat > "$R/root/.config/foot/foot.ini" <<'EOF'
# Café OS foot — the palette lives in colors.ini (swapped by cafe-theme).
# foot requires an absolute include path.
font=monospace:size=11
pad=12x12
include=/root/.config/foot/colors.ini
EOF

# --- Espresso Amber: warm crema on deep roast, more solid (alpha 0.88) ---
cat > "$R/root/.config/foot/colors-espresso.ini" <<'EOF'
[colors]
alpha=0.88
background=120d08
foreground=ecdcc2
regular0=2a1d12
regular1=c85a3c
regular2=a08a2e
regular3=cc8844
regular4=8f6a44
regular5=b5714a
regular6=caa070
regular7=e8d6bc
bright0=4a3522
bright1=e0754f
bright2=c7ab46
bright3=e8b878
bright4=b98a5a
bright5=d79866
bright6=e8c89a
bright7=fff3e2
selection-foreground=120d08
selection-background=cc8844
[cursor]
color=120d08 e8b878
EOF

# --- Electric Blue Chic: icy fg, turquoise + electric-blue accents (0.88) ---
cat > "$R/root/.config/foot/colors-hackerchic.ini" <<'EOF'
[colors]
alpha=0.88
background=06090f
foreground=d6f2f7
regular0=0e1620
regular1=d35f5f
regular2=49c7b0
regular3=d9c06a
regular4=6a85ff
regular5=9f85d8
regular6=40e0d0
regular7=cfeef6
bright0=24323f
bright1=ef7f7f
bright2=66e0cc
bright3=f0dc90
bright4=8aa0ff
bright5=b7a0f0
bright6=82f0ff
bright7=ffffff
selection-foreground=06090f
selection-background=40e0d0
[cursor]
color=06090f 82f0ff
EOF

# Active palette (default Espresso); cafe-theme repoints this symlink.
ln -sf colors-espresso.ini "$R/root/.config/foot/colors.ini"

log "cafe-vpn-status (waybar module foundation — Tor/I2P/Proton/OpenVPN later)"
cat > "$R/usr/bin/cafe-vpn-status" <<'EOF'
#!/bin/sh
# Minimal tunnel/VPN indicator for the waybar custom/vpn module.
# Foundation only: reports a live tunnel interface, or Tor, else "direct".
# Future: distinguish OpenVPN/WireGuard/Proton, I2P, and terminal-local vs
# system-wide tunnels (the "Local vs System Wide" flags).
dev=$(ip -o link show 2>/dev/null | grep -oE '(tun|wg|proton)[0-9]+' | head -1)
if [ -n "$dev" ]; then
    echo "VPN $dev"
elif pgrep -x tor >/dev/null 2>&1; then
    echo "TOR"
elif pgrep -x i2pd >/dev/null 2>&1; then
    echo "I2P"
else
    echo "direct"
fi
EOF
chmod +x "$R/usr/bin/cafe-vpn-status"

log "fastfetch: custom espresso-cup ASCII (recolors per theme) + slim modules"
install -d "$R/root/.config/fastfetch"
# Art lives in a RAW file (type:file) so there is no JSON escaping to break.
# $1 = cup body, $2 = steam/title accent; configs supply the colors.
cat > "$R/root/.config/fastfetch/cup.txt" <<'EOT'
$2        ) ) )
$2       ( ( (
$1     .-----------.
$1     |  ~~~~~~~  |___
$1     | espresso  |   )
$1     |           |__/
$1     '-----------'
$1      \_________/
$2         café OS
EOT
mk_ff() {  # $1=file  $2=color1(SGR)  $3=color2(SGR)
  cat > "$R/root/.config/fastfetch/$1" <<EOT
{
  "logo": {
    "type": "file",
    "source": "/root/.config/fastfetch/cup.txt",
    "color": { "1": "$2", "2": "$3" },
    "padding": { "top": 1, "right": 4 }
  },
  "display": { "separator": "  " },
  "modules": [
    "title", "separator", "os", "kernel", "uptime", "packages",
    "wm", "shell", "terminal", "cpu", "memory", "break", "colors"
  ]
}
EOT
}
mk_ff config-espresso.jsonc   "38;2;203;160;106" "38;2;232;184;120"
mk_ff config-hackerchic.jsonc "38;2;64;224;208"  "38;2;130;240;255"
# Active fetch theme (default Espresso); cafe-theme repoints this symlink.
ln -sf config-espresso.jsonc "$R/root/.config/fastfetch/config.jsonc"

log "interactive shell greeting: fastfetch"
cat > "$R/root/.bashrc" <<'EOF'
# Only for interactive shells (skip the tty1 Hyprland-launch login shell).
case $- in *i*) ;; *) return ;; esac
alias ll='ls -lah --color=auto'
alias vi=vim
command -v fastfetch >/dev/null 2>&1 && fastfetch
EOF

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
