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
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

local mainMod = "SUPER"

hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(cc8844ee)" } },
            inactive_border = "rgba(3a2a1aaa)",
        },
    },
    decoration = { rounding = 4 },
    -- Hide the error overlay (the benign "started without start-hyprland"
    -- advisory lives there; we launch Hyprland directly by design).
    debug = { suppress_errors = true },
})

-- Keybinds (only exec_cmd + window.close are used — both guaranteed valid).
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("hyprctl dispatch exit"))

-- Autostart: wallpaper daemon, top bar, and a terminal.
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("foot")
end)
EOF
rm -f "$R/root/.config/hypr/hyprland.conf"

log "wallpapers (amber matrix + hacker-chick) + hyprpaper default amber"
install -d "$R/usr/share/backgrounds"
install -m644 "$ROOT_DIR/scripts/gui/assets/cafeos-wall.png" \
    "$R/usr/share/backgrounds/cafeos-wall.png"
# hackerchick-wall.jpg is third-party anime art — kept local (gitignored), NOT
# committed, so the public repo never redistributes it. Install it only if the
# user has placed it; otherwise the blue theme falls back to no wallpaper.
if [ -f "$ROOT_DIR/scripts/gui/assets/hackerchick-wall.jpg" ]; then
    install -m644 "$ROOT_DIR/scripts/gui/assets/hackerchick-wall.jpg" \
        "$R/usr/share/backgrounds/hackerchick-wall.jpg"
else
    log "note: assets/hackerchick-wall.jpg absent (third-party art) — blue wallpaper skipped"
fi
cat > "$R/root/.config/hypr/hyprpaper.conf" <<'EOF'
preload = /usr/share/backgrounds/cafeos-wall.png
wallpaper = , /usr/share/backgrounds/cafeos-wall.png
splash = false
ipc = on
EOF

log "waybar: clock + workspaces, amber + blue themes (bar matches wallpaper)"
install -d "$R/root/.config/waybar"
cat > "$R/root/.config/waybar/config.jsonc" <<'EOF'
{
    "layer": "top",
    "position": "top",
    "height": 30,
    "spacing": 6,
    "modules-left": ["hyprland/workspaces"],
    "modules-center": [],
    "modules-right": ["clock"],
    "hyprland/workspaces": {
        "format": "{id}",
        "on-click": "activate"
    },
    "clock": {
        "format": "{:%a %d %b   %H:%M}",
        "tooltip-format": "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>"
    }
}
EOF
# Amber bar — matches the Café OS matrix wallpaper (default).
cat > "$R/root/.config/waybar/style-amber.css" <<'EOF'
* { font-family: "DejaVu Sans Mono"; font-size: 13px; min-height: 0; }
window#waybar {
    background: #1a1008;                 /* dark coffee */
    color: #e8c89a;
    border-bottom: 2px solid #cc8844;    /* amber accent */
}
#workspaces button { color: #b98a52; padding: 0 10px; background: transparent; }
#workspaces button.active {
    color: #fff0dc; background: #3a2410; border-bottom: 2px solid #e0a050;
}
#workspaces button:hover { background: #2a1a0c; color: #ffffff; }
#clock { color: #f0c88c; padding: 0 14px; font-weight: bold; }
EOF
# Blue bar — matches the hacker-chick wallpaper.
cat > "$R/root/.config/waybar/style-blue.css" <<'EOF'
* { font-family: "DejaVu Sans Mono"; font-size: 13px; min-height: 0; }
window#waybar {
    background: #0a1830;                 /* deep blue */
    color: #bcdcff;
    border-bottom: 2px solid #1e90ff;    /* bright blue accent */
}
#workspaces button { color: #6aa8ff; padding: 0 10px; background: transparent; }
#workspaces button.active {
    color: #e6f2ff; background: #11294d; border-bottom: 2px solid #38bdf8;
}
#workspaces button:hover { background: #16325c; color: #ffffff; }
#clock { color: #9fd0ff; padding: 0 14px; font-weight: bold; }
EOF
# Active style is a symlink; default = amber. `cafe-theme` repoints it.
ln -sf style-amber.css "$R/root/.config/waybar/style.css"

log "cafe-theme switcher (wallpaper + bar + border, matched)"
cat > "$R/usr/bin/cafe-theme" <<'EOF'
#!/bin/sh
# cafe-theme [amber|blue] — switch the Café OS desktop theme. The top bar and
# window border always match the wallpaper:
#   amber -> Café OS matrix wallpaper + amber bar/border
#   blue  -> hacker-chick wallpaper   + blue  bar/border
set -eu
theme="${1:-amber}"
cfg="$HOME/.config"
case "$theme" in
  amber) wall=/usr/share/backgrounds/cafeos-wall.png;      border="rgba(cc8844ee)" ;;
  blue)  wall=/usr/share/backgrounds/hackerchick-wall.jpg; border="rgba(38bdf8ee)" ;;
  *) echo "usage: cafe-theme [amber|blue]"; exit 1 ;;
esac
ln -sf "style-$theme.css" "$cfg/waybar/style.css"
cat > "$cfg/hypr/hyprpaper.conf" <<EOT
preload = $wall
wallpaper = , $wall
splash = false
ipc = on
EOT
if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl hyprpaper unload all          >/dev/null 2>&1 || true
    hyprctl hyprpaper preload "$wall"      >/dev/null 2>&1 || true
    hyprctl hyprpaper wallpaper ", $wall"  >/dev/null 2>&1 || true
    hyprctl keyword general:col.active_border "$border" >/dev/null 2>&1 || true
fi
pkill waybar >/dev/null 2>&1 || true
( sleep 0.3; waybar >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
echo "cafe-theme: $theme"
EOF
chmod +x "$R/usr/bin/cafe-theme"

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
