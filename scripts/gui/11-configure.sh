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
    # Cursor theme for Wayland + Xwayland apps.
    export XCURSOR_THEME=Adwaita
    export XCURSOR_SIZE=24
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
-- Pin 1080p so it fills a standard host window and the fonts read at a
-- comfortable size. If your host is a different size, change it live with:
--   hyprctl keyword monitor ,1920x1080,auto,1   (or ,1280x720,auto,1)
hl.monitor({ output = "", mode = "1920x1080", position = "auto", scale = 1 })

local mainMod = "SUPER"

hl.config({
    general = {
        gaps_in     = 6,
        gaps_out    = 12,
        border_size = 3,
        col = {
            -- Fully opaque (ff) so the border is crisp, not feathered.
            active_border   = { colors = { "rgba(cc8844ff)" } },
            inactive_border = "rgba(3a2a1aff)",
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
    -- force_split = 2: every new tile opens to the RIGHT of the focused one,
    -- so the shell stays left and the neovim editor lands on the right.
    dwindle = { force_split = 2, preserve_split = true },
})

-- cava + btop are TILED (see cafe-layout) so they always fit and scale with the
-- resolution; only the fixed-size conky card still floats (toggled by SUPER+N).
hl.window_rule({            -- conky now-playing card (toggle: SUPER+N)
    name  = "cafe-conky",
    match = { class = "cafe-conky" },
    float = true, size = "520 180", move = "52% 36%",
    no_border = true, no_anim = true, pin = true, no_focus = true,
})

-- Keybinds (only exec_cmd + window.close are used — both guaranteed valid).
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + N",      hl.dsp.exec_cmd("cafe-card"))   -- toggle now-playing card
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd("foot -e nvim")) -- editor on demand
hl.bind(mainMod .. " + D",      hl.dsp.exec_cmd("fuzzel"))      -- tools / app menu
hl.bind(mainMod .. ", mouse:273", hl.dsp.exec_cmd("fuzzel"))   -- SUPER+right-click = menu
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("hyprctl dispatch exit"))

-- Autostart: theme + the demo-loop feeder, then build the tiled desktop
-- (btop + cava tiled on the left, a terminal on the right). The now-playing
-- card is SUPER+N; open an editor yourself with SUPER+E.
hl.on("hyprland.start", function()
    hl.exec_cmd("cafe-boot-theme")
    hl.exec_cmd("sh -c 'cafe-cava-feed &'")
    hl.exec_cmd("sh -c 'cafe-layout &'")
end)
EOF
rm -f "$R/root/.config/hypr/hyprland.conf"

log "wallpapers: original signature art (espresso NYC dusk + hacker-chic synthwave)"
install -d "$R/usr/share/backgrounds"
# User-provided art (espresso coffee-waves, hackerchic subway-car).
install -m644 "$ROOT_DIR/scripts/gui/assets/espresso-wall.png" \
    "$R/usr/share/backgrounds/espresso-wall.png"
install -m644 "$ROOT_DIR/scripts/gui/assets/hackerchic-wall.png" \
    "$R/usr/share/backgrounds/hackerchic-wall.png"
install -m644 "$ROOT_DIR/scripts/gui/assets/cypher-wall.png" \
    "$R/usr/share/backgrounds/cypher-wall.png"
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
    "height": 30,
    "margin-top": 7,
    "margin-left": 12,
    "margin-right": 12,
    "spacing": 0,
    "modules-left": ["custom/launcher", "hyprland/workspaces"],
    "modules-center": ["clock"],
    "modules-right": ["cpu", "memory", "network", "custom/vpn", "custom/host"],
    "custom/launcher": { "format": "", "tooltip": false, "on-click": "fuzzel" },
    "hyprland/workspaces": { "format": "{id}", "on-click": "activate" },
    "cpu":    { "format": " {usage}%", "interval": 2 },
    "memory": { "format": " {percentage}%", "interval": 5 },
    "network": {
        "format-wifi": " {signalStrength}%",
        "format-ethernet": " {ipaddr}",
        "format-disconnected": " down",
        "tooltip-format": "{ifname}  {ipaddr}",
        "interval": 5
    },
    "custom/vpn": {
        "exec": "cafe-vpn-status",
        "interval": 5,
        "tooltip": true
    },
    "custom/host": {
        "exec": "cafe-host",
        "interval": 30,
        "tooltip": false
    },
    "clock": {
        "format": " {:%I:%M %p  ·  %a, %b %d}",
        "format-alt": " {:%H:%M  ·  %a, %b %d}",
        "tooltip-format": "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>"
    }
}
EOF
# Sleek/stealth bars: small font, translucent background (wallpaper glows
# through), active workspace as a filled accent pill, centered café OS wordmark.
# Two themes only, named to concept:
#   Espresso Lyfe — amber grounds / crema on deep espresso (default)
#   Hacker Chic   — electric blue + turquoise over the lounge scene
# Floating "islands": the three module groups (.modules-left/center/right)
# each get a rounded translucent pill, like the Gemini mockup.
cat > "$R/root/.config/waybar/style-espresso.css" <<'EOF'
/* Espresso Lyfe — amber grounds, NYC-street coffee. */
* {
    font-family: "Symbols Nerd Font Mono", "DejaVu Sans Mono";
    font-size: 13px; min-height: 0;
}
window#waybar { background: transparent; }
.modules-left, .modules-center, .modules-right {
    background: rgba(20,13,8,0.82);
    border: 1px solid rgba(204,136,68,0.35);
    border-radius: 15px;
    padding: 0 6px;
}
#custom-launcher { color: #e8b878; font-size: 15px; padding: 0 10px 0 8px; }
#workspaces button { color: #7a6448; padding: 0 7px; margin: 3px 1px; background: transparent; border-radius: 10px; }
#workspaces button.active { color: #140f07; background: #cc8844; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: #2a1a0c; }
#clock { color: #f0c88c; padding: 0 14px; font-weight: bold; }
#cpu, #memory, #network, #custom-vpn, #custom-host { color: #cba06a; padding: 0 9px; }
#custom-vpn  { color: #d98a46; }
#custom-host { color: #e8b878; font-weight: bold; padding-right: 12px; }
EOF
cat > "$R/root/.config/waybar/style-hackerchic.css" <<'EOF'
/* Hacker Chic — electric blue, subway neon. */
* {
    font-family: "Symbols Nerd Font Mono", "DejaVu Sans Mono";
    font-size: 13px; min-height: 0;
}
window#waybar { background: transparent; }
.modules-left, .modules-center, .modules-right {
    background: rgba(8,12,18,0.82);
    border: 1px solid rgba(64,224,208,0.35);
    border-radius: 15px;
    padding: 0 6px;
}
#custom-launcher { color: #82f0ff; font-size: 15px; padding: 0 10px 0 8px; }
#workspaces button { color: #567f90; padding: 0 7px; margin: 3px 1px; background: transparent; border-radius: 10px; }
#workspaces button.active { color: #04131a; background: #40e0d0; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: #123540; }
#clock { color: #9fe8ff; padding: 0 14px; font-weight: bold; }
#cpu, #memory, #network, #custom-vpn, #custom-host { color: #7fd4e8; padding: 0 9px; }
#custom-vpn  { color: #38bdf8; }
#custom-host { color: #82f0ff; font-weight: bold; padding-right: 12px; }
EOF
cat > "$R/root/.config/waybar/style-cypher.css" <<'EOF'
/* Cypher — neon cyberpunk lounge (cyan + magenta + yellow). */
* {
    font-family: "Symbols Nerd Font Mono", "DejaVu Sans Mono";
    font-size: 13px; min-height: 0;
}
window#waybar { background: transparent; }
.modules-left   { background: rgba(6,9,13,0.86); border: 1px solid rgba(0,229,255,0.55); border-radius: 15px; padding: 0 6px; }
.modules-center { background: rgba(6,9,13,0.86); border: 1px solid rgba(255,47,185,0.55); border-radius: 15px; padding: 0 6px; }
.modules-right  { background: rgba(6,9,13,0.86); border: 1px solid rgba(255,212,0,0.50); border-radius: 15px; padding: 0 6px; }
#custom-launcher { color: #00e5ff; font-size: 15px; padding: 0 10px 0 8px; }
#workspaces button { color: #4a7f8c; padding: 0 7px; margin: 3px 1px; background: transparent; border-radius: 10px; }
#workspaces button.active { color: #06090d; background: #00e5ff; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: #10303a; }
#clock { color: #ff5fc8; padding: 0 14px; font-weight: bold; }
#cpu { color: #39ff14; padding: 0 9px; }
#memory { color: #ffd400; padding: 0 9px; }
#network { color: #00e5ff; padding: 0 9px; }
#custom-vpn  { color: #ff2fb9; padding: 0 9px; }
#custom-host { color: #ffd400; font-weight: bold; padding-right: 12px; }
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
res=""
for tok in $(cat /proc/cmdline 2>/dev/null); do
    case "$tok" in
      cafe.theme=*) theme=${tok#cafe.theme=} ;;
      cafe.res=*)   res=${tok#cafe.res=} ;;
    esac
done
case "$theme" in espresso|hackerchic|cypher) ;; *) theme=espresso ;; esac
# Accept only WIDTHxHEIGHT (e.g. 1920x1080); anything else means "keep default".
case "$res" in *[!0-9x]*|""|x*|*x) res="" ;; esac
cfg="$HOME/.config"
case "$theme" in
  espresso)   wall=/usr/share/backgrounds/espresso-wall.png;   border="rgba(cc8844ff)"; inactive="rgba(3a2a1aff)" ;;
  hackerchic) wall=/usr/share/backgrounds/hackerchic-wall.png; border="rgba(40e0d0ff)"; inactive="rgba(10302aff)" ;;
  cypher)     wall=/usr/share/backgrounds/cypher-wall.png;     border="rgba(00e5ffff)"; inactive="rgba(0a2630ff)" ;;
esac
ln -sf "style-$theme.css"    "$cfg/waybar/style.css"         2>/dev/null || true
ln -sf "colors-$theme.ini"   "$cfg/foot/colors.ini"          2>/dev/null || true
ln -sf "config-$theme.jsonc" "$cfg/fastfetch/config.jsonc"   2>/dev/null || true
ln -sf "gtk-$theme.css"      "$cfg/gtk-3.0/gtk.css"          2>/dev/null || true
ln -sf "gtk-$theme.css"      "$cfg/gtk-4.0/gtk.css"          2>/dev/null || true
ln -sf "config-$theme"       "$cfg/cava/config"              2>/dev/null || true
ln -sf "conky-$theme.conf"   "$cfg/conky/conky.conf"         2>/dev/null || true
ln -sf "cafe-$theme.theme"    "$cfg/btop/themes/cafe-active.theme" 2>/dev/null || true
ln -sf "fuzzel-$theme.ini"    "$cfg/fuzzel/fuzzel.ini"             2>/dev/null || true
swaybg -m fill -i "$wall" >/dev/null 2>&1 &
waybar >/dev/null 2>&1 &
# The border + cursor need Hyprland's IPC up. Wait for it (software-GL boots
# are slow), THEN set both borders — otherwise the theme border never applies.
( t=0
  while [ "$t" -lt 40 ]; do
    if hyprctl version >/dev/null 2>&1; then
      hyprctl keyword general:col.active_border   "$border"   >/dev/null 2>&1
      hyprctl keyword general:col.inactive_border "$inactive" >/dev/null 2>&1
      hyprctl setcursor Adwaita 24 >/dev/null 2>&1 || true
      # Resolution chosen at the boot menu (cafe.res=WxH) overrides the default.
      [ -n "$res" ] && hyprctl keyword monitor ",$res,auto,1" >/dev/null 2>&1
      break
    fi
    t=$((t + 1)); sleep 0.25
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
case "$theme" in amber) theme=espresso ;; blue) theme=hackerchic ;; neon) theme=cypher ;; esac
cfg="$HOME/.config"
case "$theme" in
  espresso)   wall=/usr/share/backgrounds/espresso-wall.png;   border="rgba(cc8844ff)"; inactive="rgba(3a2a1aff)" ;;
  hackerchic) wall=/usr/share/backgrounds/hackerchic-wall.png; border="rgba(40e0d0ff)"; inactive="rgba(10302aff)" ;;
  cypher)     wall=/usr/share/backgrounds/cypher-wall.png;     border="rgba(00e5ffff)"; inactive="rgba(0a2630ff)" ;;
  *) echo "usage: cafe-theme [espresso|hackerchic|cypher]"; exit 1 ;;
esac
ln -sf "style-$theme.css" "$cfg/waybar/style.css"
# Terminal palette + fetch logo + GTK accent follow the theme (new windows
# pick it up).
ln -sf "colors-$theme.ini"    "$cfg/foot/colors.ini"        2>/dev/null || true
ln -sf "config-$theme.jsonc"  "$cfg/fastfetch/config.jsonc" 2>/dev/null || true
ln -sf "gtk-$theme.css"       "$cfg/gtk-3.0/gtk.css"        2>/dev/null || true
ln -sf "gtk-$theme.css"       "$cfg/gtk-4.0/gtk.css"        2>/dev/null || true
ln -sf "config-$theme"        "$cfg/cava/config"            2>/dev/null || true
ln -sf "conky-$theme.conf"    "$cfg/conky/conky.conf"       2>/dev/null || true
ln -sf "cafe-$theme.theme"     "$cfg/btop/themes/cafe-active.theme" 2>/dev/null || true
ln -sf "fuzzel-$theme.ini"     "$cfg/fuzzel/fuzzel.ini"             2>/dev/null || true
# Swap the wallpaper: kill swaybg and relaunch it on the new image. swaybg has
# no IPC — this restart is the reliable way and works under software GL.
pkill swaybg >/dev/null 2>&1 || true
sleep 0.2
swaybg -m fill -i "$wall" >/dev/null 2>&1 &
# Window border follows the theme (live).
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl keyword general:col.active_border   "$border"   >/dev/null 2>&1 || true
    hyprctl keyword general:col.inactive_border "$inactive" >/dev/null 2>&1 || true
fi
# Restart the bar so it picks up the repointed style.css.
pkill waybar >/dev/null 2>&1 || true
( sleep 0.3; waybar >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
# Restart the cava panel so the bars recolor to the new theme.
pkill cava >/dev/null 2>&1 || true
( sleep 0.4; foot --app-id=cafe-cava -e cava >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
# Restart the conky card only if it's currently showing (SUPER+N toggles it).
if pgrep -x conky >/dev/null 2>&1; then
    pkill -x conky >/dev/null 2>&1 || true
    ( sleep 0.4; conky -c "$cfg/conky/conky.conf" >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
fi
# Restart the btop panel so it recolors to the new theme.
pkill -x btop >/dev/null 2>&1 || true
( sleep 0.4; foot -c "$cfg/foot/btop.ini" --app-id=cafe-btop -e btop >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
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
font=monospace:size=12
line-height=17
pad=14x14 center
box-drawings-uses-font-glyphs=no
include=/root/.config/foot/colors.ini

[cursor]
style=beam
blink=yes
EOF

# --- Espresso Amber: muted roasted-coffee tones on deep espresso. foot 1.28
# uses [colors-dark] (the default theme) with cursor= inside it; alpha=0.40 so
# the wallpaper shows through (foot's alpha tints only the cell background —
# glyphs stay fully opaque, so text is still crisp).
cat > "$R/root/.config/foot/colors-espresso.ini" <<'EOF'
[colors-dark]
alpha=0.40
background=15100b
foreground=dcc9ad
cursor=15100b e0a868
regular0=2a2017
regular1=b35a44
regular2=8f8a56
regular3=c98f4e
regular4=9a7a5c
regular5=b07a56
regular6=b79a78
regular7=cdb89c
bright0=4a3a2a
bright1=cf7259
bright2=b3a86a
bright3=e0a868
bright4=bb9a78
bright5=cf9a72
bright6=d8c0a0
bright7=f2e6d2
EOF

# --- Electric Blue Chic: muted cool slate with turquoise + electric-blue
# accents, same transparent background (alpha 0.40).
cat > "$R/root/.config/foot/colors-hackerchic.ini" <<'EOF'
[colors-dark]
alpha=0.40
background=080c12
foreground=cfe6ee
cursor=080c12 6fe0d4
regular0=14202b
regular1=c56b6b
regular2=57b39f
regular3=c7b36a
regular4=6f8fd0
regular5=9385c0
regular6=49c3bb
regular7=bcd6de
bright0=2a3a47
bright1=e08a8a
bright2=74d0bc
bright3=e0cc86
bright4=8aa8ec
bright5=b0a2e0
bright6=6fe0d4
bright7=eafaff
EOF

# --- Cypher: neon cyberpunk — cyan foreground, magenta/green/yellow accents.
cat > "$R/root/.config/foot/colors-cypher.ini" <<'EOF'
[colors-dark]
alpha=0.40
background=06090d
foreground=cfeffb
cursor=06090d 00e5ff
regular0=12202a
regular1=ff4f8b
regular2=39ff14
regular3=ffd400
regular4=00a8ff
regular5=ff2fb9
regular6=00e5ff
regular7=cfeffb
bright0=29465a
bright1=ff6fa3
bright2=7bff5a
bright3=ffe04d
bright4=5fc8ff
bright5=ff5fc8
bright6=6ff2ff
bright7=ffffff
EOF

# Active palette (default Espresso); cafe-theme repoints this symlink.
ln -sf colors-espresso.ini "$R/root/.config/foot/colors.ini"

log "GTK (Adwaita-dark) + Adwaita cursor so geany & dialogs match the roast"
for v in 3.0 4.0; do
  install -d "$R/root/.config/gtk-$v"
  cat > "$R/root/.config/gtk-$v/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Adwaita
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-application-prefer-dark-theme=true
gtk-font-name=Sans 10
EOF
done
# Per-theme accent overlay (gtk.css is a symlink cafe-theme repoints). We tint
# Adwaita-dark's accent to amber (espresso) or turquoise (hackerchic).
for v in 3.0 4.0; do
  cat > "$R/root/.config/gtk-$v/gtk-espresso.css" <<'EOF'
@define-color accent_color      #e0a868;
@define-color accent_bg_color   #c98f4e;
@define-color accent_fg_color   #15100b;
@define-color theme_selected_bg_color #c98f4e;
EOF
  cat > "$R/root/.config/gtk-$v/gtk-hackerchic.css" <<'EOF'
@define-color accent_color      #6fe0d4;
@define-color accent_bg_color   #40e0d0;
@define-color accent_fg_color   #080c12;
@define-color theme_selected_bg_color #40e0d0;
EOF
  cat > "$R/root/.config/gtk-$v/gtk-cypher.css" <<'EOF'
@define-color accent_color      #00e5ff;
@define-color accent_bg_color   #ff2fb9;
@define-color accent_fg_color   #06090d;
@define-color theme_selected_bg_color #ff2fb9;
EOF
  ln -sf gtk-espresso.css "$R/root/.config/gtk-$v/gtk.css"
done
# Default cursor for the whole session (Xwayland apps read these env vars too).
install -d "$R/usr/share/icons/default"
cat > "$R/usr/share/icons/default/index.theme" <<'EOF'
[Icon Theme]
Inherits=Adwaita
EOF

log "fuzzel launcher: the tools menu (SUPER+D / SUPER+right-click), themed"
install -d "$R/root/.config/fuzzel"
# $1 file  $2 bg  $3 text  $4 accent  $5 sel-bg  $6 border  (all RRGGBBAA)
fuzzel_cfg() {
  cat > "$R/root/.config/fuzzel/$1" <<EOT
[main]
font=monospace:size=12
prompt=">  "
icon-theme=Adwaita
icons-enabled=yes
terminal=foot -e
width=34
lines=14
horizontal-pad=22
vertical-pad=16
inner-pad=10
[colors]
background=$2
text=$3
prompt=$4
input=$3
match=$4
selection=$5
selection-text=$3
selection-match=$4
border=$6
[border]
width=2
radius=14
EOT
}
fuzzel_cfg fuzzel-espresso.ini   140d08f2 e8d6bcff e0a868ff 2a2017ff cc8844ff
fuzzel_cfg fuzzel-hackerchic.ini 080c12f2 cfe6eeff 40e0d0ff 14202bff 40e0d0ff
fuzzel_cfg fuzzel-cypher.ini     06090df2 cfeffbff 00e5ffff 12202aff ff2fb9ff
ln -sf fuzzel-espresso.ini "$R/root/.config/fuzzel/fuzzel.ini"

log "cava: themed spectrum visualizer (bars recolor per theme)"
install -d "$R/root/.config/cava"
cava_cfg() {  # $1=file  $2..$7 gradient colors (low->high)
  cat > "$R/root/.config/cava/$1" <<EOT
[general]
framerate = 60
autosens = 1
bar_width = 2
bar_spacing = 1

[input]
method = fifo
source = /tmp/cafe-cava.fifo
sample_rate = 44100
sample_bits = 16

[output]
method = ncurses
channels = stereo

[color]
gradient = 1
gradient_count = 6
gradient_color_1 = '$2'
gradient_color_2 = '$3'
gradient_color_3 = '$4'
gradient_color_4 = '$5'
gradient_color_5 = '$6'
gradient_color_6 = '$7'

[smoothing]
noise_reduction = 0.35
EOT
}
cava_cfg config-espresso   '#4a2f12' '#8a5a24' '#c98f4e' '#e0a868' '#f0c88c' '#fff3e2'
cava_cfg config-hackerchic '#0a2a44' '#1766a0' '#2e9fd0' '#40e0d0' '#82f0ff' '#eafaff'
cava_cfg config-cypher     '#00e5ff' '#19c3f5' '#6f8bff' '#b84fe0' '#ff2fb9' '#ff8a3d'
ln -sf config-espresso "$R/root/.config/cava/config"

# Original demo loop (generated) + feeder: cava always animates, silently, with
# no audio hardware. cafe-cava-feed streams the loop into cava's FIFO forever.
install -D -m644 "$ROOT_DIR/scripts/gui/assets/cava-demo.raw" \
    "$R/usr/share/cafe/cava-demo.raw"
cat > "$R/usr/bin/cafe-cava-feed" <<'EOF'
#!/bin/sh
# Continuously feed the demo loop (s16le 44100 stereo) into cava's FIFO.
F=/tmp/cafe-cava.fifo
[ -p "$F" ] || { rm -f "$F"; mkfifo "$F"; }
# Re-open on each pass so a cava restart (SIGPIPE) just loops again.
while :; do cat /usr/share/cafe/cava-demo.raw > "$F" 2>/dev/null || sleep 0.2; done
EOF
chmod +x "$R/usr/bin/cafe-cava-feed"

# Optional AUDIBLE mode: play the same demo loop out loud via ALSA (needs the
# VM's audio enabled). Default is silent — run `cafe-audio on` to hear it. The
# visualizer reads the same loop, so the bars roughly track what you hear.
cat > "$R/usr/bin/cafe-audio" <<'EOF'
#!/bin/sh
# cafe-audio [on|off] — toggle audible playback of the café demo loop (ALSA).
RAW=/usr/share/cafe/cava-demo.raw
case "${1:-}" in
  on)
    pkill -f 'aplay.*cava-demo' 2>/dev/null
    if ! command -v aplay >/dev/null 2>&1; then echo "cafe-audio: aplay not found"; exit 1; fi
    ( while :; do aplay -q -f S16_LE -r 44100 -c 2 "$RAW" >/dev/null 2>&1 || sleep 0.5; done ) &
    echo "cafe-audio: on (if silent, enable Audio in the VM settings)" ;;
  off)
    pkill -f 'aplay.*cava-demo' 2>/dev/null
    echo "cafe-audio: off" ;;
  *) echo "usage: cafe-audio [on|off]" ;;
esac
EOF
chmod +x "$R/usr/bin/cafe-audio"

# Toggle the conky now-playing card on/off (bound to SUPER+N). It's a fixed-size
# XWayland card, so it floats as an overlay rather than joining the tiling.
cat > "$R/usr/bin/cafe-card" <<'EOF'
#!/bin/sh
if pgrep -x conky >/dev/null 2>&1; then
    pkill -x conky
else
    conky -c "$HOME/.config/conky/conky.conf" >/dev/null 2>&1 &
fi
EOF
chmod +x "$R/usr/bin/cafe-card"

# Deterministic TILED desktop (reliable + responsive — no fragile float moves):
#   left column : btop monitor (top) + cava visualizer (bottom)
#   right pane  : terminal with the café fetch greeting
cat > "$R/usr/bin/cafe-layout" <<'EOF'
#!/bin/sh
cfg="$HOME/.config"
# Wait for Hyprland IPC.
t=0; while [ "$t" -lt 40 ]; do hyprctl version >/dev/null 2>&1 && break; t=$((t+1)); sleep 0.25; done
# 1) btop fills the screen, 2) terminal splits it off to the right (force_split=2
# keeps btop on the LEFT), 3) cava tiles under btop in the left column.
foot -c "$cfg/foot/btop.ini" --app-id=cafe-btop -e btop >/dev/null 2>&1 &
sleep 1.4
foot --app-id=cafe-term >/dev/null 2>&1 &
sleep 1.4
hyprctl dispatch movefocus l >/dev/null 2>&1
sleep 0.4
foot --app-id=cafe-cava -e cava >/dev/null 2>&1 &
sleep 1.2
hyprctl dispatch movefocus r >/dev/null 2>&1
EOF
chmod +x "$R/usr/bin/cafe-layout"

log "conky card: now-playing + calendar (eww is AUR-only; conky via XWayland)"
install -d "$R/root/.config/conky"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-espresso.png"   "$R/usr/share/cafe/album-espresso.png"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-hackerchic.png" "$R/usr/share/cafe/album-hackerchic.png"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-cypher.png"     "$R/usr/share/cafe/album-cypher.png"
# Fake now-playing progress (loops a 3:04 track) — gives the card life.
cat > "$R/usr/bin/cafe-nowplaying" <<'EOF'
#!/bin/sh
total=184
e=$(( $(date +%s) % total ))
case "$1" in
  bar)  echo $(( e * 100 / total )) ;;
  time) printf '%d:%02d / 3:04\n' $((e/60)) $((e%60)) ;;
esac
EOF
chmod +x "$R/usr/bin/cafe-nowplaying"

# Two themed conky cards (now-playing + month calendar), bottom-right.
conky_card() {  # $1=file $2=album $3=title $4=sub $5=accent $6=fg $7=dim $8=argb
  cat > "$R/root/.config/conky/$1" <<EOT
conky.config = {
    alignment = 'bottom_right',
    gap_x = 20, gap_y = 20,
    minimum_width = 540, minimum_height = 170,
    maximum_width = 540,
    own_window = true,
    own_window_type = 'normal',
    own_window_class = 'cafe-conky',
    own_window_title = 'cafe-conky',
    own_window_color = '$8',
    own_window_hints = 'undecorated,sticky,skip_taskbar,skip_pager',
    double_buffer = true,
    draw_borders = false,
    border_inner_margin = 18,
    default_color = '$6',
    font = 'DejaVu Sans Mono:size=10',
    update_interval = 1.0,
}
conky.text = [==[
\${image /usr/share/cafe/$2 -p 6,6 -s 150x150}
\${goto 172}\${voffset 12}\${color $5}\${font DejaVu Sans:bold:size=13}$3\${font}
\${goto 172}\${color $7}$4
\${goto 172}\${voffset 16}\${color $5}\${execbar 1 cafe-nowplaying bar}
\${goto 172}\${voffset 4}\${color $7}\${font DejaVu Sans Mono:size=9}\${exec cafe-nowplaying time}\${font}
\${goto 330}\${voffset -70}\${color $7}\${font DejaVu Sans Mono:size=9}\${exec cal | sed 's/^/   /'}\${font}
]==]
EOT
}
conky_card conky-espresso.conf   album-espresso.png   "Espresso Morning" "Lo-Fi Roast"       f0c88c e8d6bc cba06a '#d2140d08'
conky_card conky-hackerchic.conf album-hackerchic.png "Night Transit"    "Subterranean Blue" 9fe8ff cfe6ee 7fd4e8 '#d2080c12'
conky_card conky-cypher.conf     album-cypher.png     "Netrunner Beats"  "Cyber Lounge Radio" 00e5ff cfeffb ff5fc8 '#d606090d'
ln -sf conky-espresso.conf "$R/root/.config/conky/conky.conf"

log "btop system monitor: per-core CPU panel (themed, floating), mockup's cluster"
install -d "$R/root/.config/btop/themes"
# btop needs an 80x24 character grid; the default foot profile (size 12,
# line-height 17) is too coarse for a compact panel. Give btop its own foot
# profile: smaller font + tight line-height + small pad, themed colors reused.
cat > "$R/root/.config/foot/btop.ini" <<'EOF'
font=monospace:size=8
pad=6x6
box-drawings-uses-font-glyphs=no
include=/root/.config/foot/colors.ini
EOF
cat > "$R/root/.config/btop/btop.conf" <<'EOF'
color_theme = "cafe-active"
theme_background = False
truecolor = True
vim_keys = False
rounded_corners = True
graph_symbol = "braille"
update_ms = 1500
proc_tree = False
proc_mem_bytes = True
show_battery = False
show_uptime = True
show_coretemp = False
clock_format = ""
EOF
# $1 file  $2 fg  $3 accent  $4 grad-lo  $5 grad-mid  $6 grad-hi
btop_theme() {
  cat > "$R/root/.config/btop/themes/$1.theme" <<EOT
theme[main_bg]=""
theme[main_fg]="$2"
theme[title]="$3"
theme[hi_fg]="$3"
theme[selected_bg]="$4"
theme[selected_fg]="$2"
theme[inactive_fg]="#50606a"
theme[graph_text]="$2"
theme[meter_bg]="#1a2630"
theme[proc_misc]="$3"
theme[cpu_box]="$3"
theme[mem_box]="$5"
theme[net_box]="$4"
theme[proc_box]="$4"
theme[div_line]="$3"
theme[temp_start]="$4"
theme[temp_mid]="$5"
theme[temp_end]="$6"
theme[cpu_start]="$4"
theme[cpu_mid]="$5"
theme[cpu_end]="$6"
theme[free_start]="$4"
theme[free_mid]="$5"
theme[free_end]="$6"
theme[cached_start]="$4"
theme[cached_mid]="$5"
theme[cached_end]="$6"
theme[available_start]="$4"
theme[available_mid]="$5"
theme[available_end]="$6"
theme[used_start]="$4"
theme[used_mid]="$5"
theme[used_end]="$6"
theme[download_start]="$4"
theme[download_mid]="$5"
theme[download_end]="$6"
theme[upload_start]="$4"
theme[upload_mid]="$5"
theme[upload_end]="$6"
EOT
}
btop_theme cafe-espresso   "#dcc9ad" "#e0a868" "#8a5a24" "#c98f4e" "#f0c88c"
btop_theme cafe-hackerchic "#cfe6ee" "#40e0d0" "#1766a0" "#2e9fd0" "#82f0ff"
btop_theme cafe-cypher     "#cfeffb" "#00e5ff" "#00a8ff" "#b84fe0" "#ff2fb9"
ln -sf cafe-espresso.theme "$R/root/.config/btop/themes/cafe-active.theme"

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

log "cafe-host (waybar badge: espresso-os / hacker-chic per active theme)"
cat > "$R/usr/bin/cafe-host" <<'EOF'
#!/bin/sh
# Prints the host badge for the waybar custom/host module, matching the
# active theme (read from the waybar style.css symlink).
case "$(readlink "$HOME/.config/waybar/style.css" 2>/dev/null)" in
  *hackerchic*) echo " hacker-chic" ;;
  *cypher*)     echo " cypher-os" ;;
  *)            echo " espresso-os" ;;
esac
EOF
chmod +x "$R/usr/bin/cafe-host"

log "fastfetch: custom espresso-cup ASCII (recolors per theme) + slim modules"
install -d "$R/root/.config/fastfetch"
# Art lives in a RAW file (type:file) so there is no JSON escaping to break.
# $1 = cup body, $2 = steam/title accent; configs supply the colors.
cat > "$R/root/.config/fastfetch/cup.txt" <<'EOT'
$2            )   )   )
$2           (   (   (
$2            )   )   )
$1       ._______________.
$1       |  ___________  |
$1       | | ~~~~~~~~~ | |___
$1       | | espresso  | |   )
$1       | |___________| |__/
$1       |_______________|
$1        \_____________/
$1         `-----------'
$2            café OS
EOT
# Cypher uses a netrunner skull-in-cup instead ($1 = line art, $2 = accents).
# NOTE: single backslashes — fastfetch file logos treat the text literally.
cat > "$R/root/.config/fastfetch/skull.txt" <<'EOT'
$2       )   )   )
$1     .-=========-.
$1    /  $2.-.$1 _ $2.-.$1  \
$1   |  $2( o )$1 $2( o )$1 |
$1   |      $2'='$1     |
$1    \   $2-vvv-$1   /
$1     '-._____.-'
$1      |_|_|_|_|
$2      cypher//net
EOT
mk_ff() {  # $1=file  $2=color1(SGR)  $3=color2(SGR)  $4=logo file (default cup.txt)
  src="${4:-cup.txt}"
  cat > "$R/root/.config/fastfetch/$1" <<EOT
{
  "logo": {
    "type": "file",
    "source": "/root/.config/fastfetch/$src",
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
mk_ff config-cypher.jsonc     "38;2;0;229;255"   "38;2;255;47;185"  skull.txt
# Active fetch theme (default Espresso); cafe-theme repoints this symlink.
ln -sf config-espresso.jsonc "$R/root/.config/fastfetch/config.jsonc"

log "neovim: themed editor (inherits foot's palette -> matches every theme)"
install -d "$R/root/.config/nvim"
cat > "$R/root/.config/nvim/init.vim" <<'EOF'
" Café OS neovim. notermguicolors => nvim renders with foot's 16 ANSI colors,
" so the editor automatically matches whatever theme cafe-theme is running.
set notermguicolors
syntax on
set background=dark
colorscheme default
set number
set cursorline
set tabstop=4 shiftwidth=4 expandtab
set mouse=a
set laststatus=2
set showtabline=0
set signcolumn=no
set fillchars=eob:\
set statusline=\ %f\ %m%r%=\ %y\ \ %l:%c\
EOF

log "interactive shell greeting: fastfetch"
cat > "$R/root/.bashrc" <<'EOF'
# Only for interactive shells (skip the tty1 Hyprland-launch login shell).
case $- in *i*) ;; *) return ;; esac
alias ll='ls -lah --color=auto'
alias vi=vim
command -v fastfetch >/dev/null 2>&1 && fastfetch
EOF

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
