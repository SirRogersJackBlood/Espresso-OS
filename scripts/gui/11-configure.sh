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

log "boot: tty1 autologin (root) -> cafe-greet (ASCII Quantum Unlock) -> session"
# We REVERSED the stock ReGreet greeter (greetd+cage+regreet) into our own
# console greeter cafe-greet. greetd/cage/regreet stay installed as the working
# reference/fallback, but are NOT enabled — the console path is simpler and
# rock-solid under VirtualBox software GL. tty1 autologins root, .bash_profile
# runs cafe-greet, which animates the Quantum Lock tumblers over the calibrated
# Argon2 hunt, then execs the Hyprland session on unlock.
# Reused GUI roots can still have tty1 masked from the display-manager setup.
systemctl --root="$R" unmask getty@tty1.service
install -d "$R/etc/systemd/system/getty@tty1.service.d"
cat > "$R/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin root --noclear %I $TERM
EOF
# Boot to multi-user.target (no display-manager; cafe-greet launches the GUI).
ln -sf /usr/lib/systemd/system/multi-user.target \
    "$R/etc/systemd/system/default.target"

# Wired networking on the live desktop. Older cached roots lack NetworkManager.
if [ ! -x "$R/usr/bin/NetworkManager" ]; then
    log "Missing NetworkManager in $R. Run scripts/gui/10-pacstrap.sh first." >&2
    exit 1
fi
systemctl --root="$R" enable NetworkManager.service
# Match Ethernet independently of the adapter name and MAC assigned at boot.
profiles="$R/etc/NetworkManager/system-connections"
install -d -m700 "$profiles"
cat > "$profiles/cafe-wired.nmconnection" <<'EOF'
[connection]
id=Cafe Wired
uuid=81f75cd9-edf3-4679-94cd-c6b9267c4787
type=ethernet
autoconnect=true

[ipv4]
method=auto
ignore-auto-dns=false

[ipv6]
method=auto
EOF
chmod 600 "$profiles/cafe-wired.nmconnection"
# Use the guest's current DNS servers, even if pacstrap copied WSL's resolver.
ln -sfn ../run/NetworkManager/resolv.conf "$R/etc/resolv.conf"

# Shared VM/software-GL environment, sourced by cafe-session (the unlocked
# Hyprland session). Keeps the DRM/GL workarounds that make Hyprland boot
# reliably in VirtualBox.
install -d "$R/etc/cafe"
cat > "$R/etc/cafe/session-env" <<'EOF'
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null; chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null
export XDG_CACHE_HOME="$HOME/.cache"; mkdir -p "$XDG_CACHE_HOME" 2>/dev/null
export XCURSOR_THEME=Adwaita
export XCURSOR_SIZE=24
# VirtualBox vmwgfx is flaky with atomic mode-setting; disable it for aquamarine.
export AQ_NO_ATOMIC=1
# Pin to software GL (llvmpipe) — vmwgfx hardware GL renders black in VBox.
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe
export WLR_RENDERER_ALLOW_SOFTWARE=1
export WLR_NO_HARDWARE_CURSORS=1
export AQ_FORCE_LINEAR_BLIT=1
EOF

# tty1 login shell runs the Quantum Unlock. On any other VT you get a plain
# root shell (so a wedged greeter never locks you out of the machine).
cat > "$R/root/.bash_profile" <<'EOF'
[ -f ~/.bashrc ] && . ~/.bashrc
if [ "$(tty)" = /dev/tty1 ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    exec cafe-greet
fi
EOF

log "Quantum Unlock entrance: greetd + cage + ReGreet, gated by Argon2id"
install -d "$R/etc/greetd" "$R/usr/share/wayland-sessions"

# greetd runs the greeter on VT1. We run it as root (this is an all-root live
# OS) so cafe-greeter can repoint the per-theme entrance symlinks before cage.
cat > "$R/etc/greetd/config.toml" <<'EOF'
[terminal]
vt = 1

[default_session]
command = "/usr/bin/cafe-greeter"
user = "root"
EOF

# ReGreet config: themed background (a symlink cafe-greeter repoints) + dark GTK.
# ReGreet auto-loads /etc/greetd/regreet.css if present — also a theme symlink.
cat > "$R/etc/greetd/regreet.toml" <<'EOF'
[background]
path = "/etc/greetd/entrance-wall.png"
fit = "Cover"

[GTK]
application_prefer_dark_theme = true
cursor_theme_name = "Adwaita"
icon_theme_name = "Adwaita"
font_name = "DejaVu Sans 11"

[appearance]
greeting_msg = "QUANTUM UNLOCK · Café OS — Argon2id"

[commands]
reboot = [ "systemctl", "reboot" ]
poweroff = [ "systemctl", "poweroff" ]
EOF

# The session ReGreet offers after a valid unlock.
cat > "$R/usr/share/wayland-sessions/cafe.desktop" <<'EOF'
[Desktop Entry]
Name=Café OS
Comment=Hyprland desktop
Exec=/usr/bin/cafe-session
Type=Application
EOF

# Greeter wrapper: software-GL env + pick the entrance theme from the kernel
# cmdline (same cafe.theme= as the session), then launch ReGreet inside cage.
cat > "$R/usr/bin/cafe-greeter" <<'EOF'
#!/bin/sh
. /etc/cafe/session-env
theme=espresso
for tok in $(cat /proc/cmdline 2>/dev/null); do
    case "$tok" in cafe.theme=*) theme=${tok#cafe.theme=} ;; esac
done
case "$theme" in espresso|hackerchic|cypher) ;; *) theme=espresso ;; esac
ln -sf "regreet-$theme.css"               /etc/greetd/regreet.css      2>/dev/null || true
ln -sf "/usr/share/backgrounds/$theme-wall.png" /etc/greetd/entrance-wall.png 2>/dev/null || true
exec cage -s -- regreet
EOF
chmod +x "$R/usr/bin/cafe-greeter"

# Session wrapper: same env, then Hyprland (root needs the override flag).
cat > "$R/usr/bin/cafe-session" <<'EOF'
#!/bin/sh
. /etc/cafe/session-env
export XDG_SESSION_TYPE=wayland
exec Hyprland --i-am-really-stupid
EOF
chmod +x "$R/usr/bin/cafe-session"

# Per-theme ReGreet CSS (GTK4). regreet.css is a symlink cafe-greeter repoints.
regreet_css() {  # $1 file  $2 accent  $3 fg
  cat > "$R/etc/greetd/$1" <<EOT
window, .background { background-color: rgba(4, 7, 11, 0.35); }
box, grid { color: $3; }
label { color: $3; font-weight: bold; }
entry {
    background-color: rgba(8, 11, 16, 0.85);
    color: $3;
    border: 2px solid $2;
    border-radius: 12px;
    padding: 8px 12px;
    min-width: 260px;
}
entry:focus { border-color: $2; box-shadow: 0 0 10px $2; }
button {
    background-color: rgba(8, 11, 16, 0.85);
    color: $3;
    border: 1px solid $2;
    border-radius: 10px;
    padding: 6px 14px;
}
button:hover { background-color: $2; color: #06090d; }
EOT
}
regreet_css regreet-espresso.css   "#e0a868" "#f0e0c8"
regreet_css regreet-hackerchic.css "#40e0d0" "#d6f0f6"
regreet_css regreet-cypher.css     "#00e5ff" "#cfeffb"
ln -sf regreet-espresso.css "$R/etc/greetd/regreet.css"

log "cafe-qtl: the Quantum Unlock (Argon2id verifier, tied to the root password)"
cat > "$R/usr/bin/cafe-qtl" <<'QTLEOF'
#!/bin/sh
# cafe-qtl — the "Quantum Unlock" (Quantum Time-Lock). Argon2id (RFC 9106)
# derives a memory-hard verifier from the password, and the derivation is
# CALIBRATED to take a chosen wall-time — the "hunt" (5..60 s, picked once at
# setup). Every unlock then costs that long; the greeter animates the Quantum
# Lock tumblers for the stored duration while the hash runs.
set -eu
CONF=/etc/cafe/qtl.conf

pick_mem() {  # argon2 -m EXPONENT: memory = 2^N KiB, capped to the machine's RAM
    kb=$(awk '/MemTotal/{print $2}' /proc/meminfo 2>/dev/null || echo 1048576)
    if   [ "$kb" -ge 4194304 ]; then echo 18   # 256 MiB
    elif [ "$kb" -ge 2097152 ]; then echo 16   #  64 MiB
    elif [ "$kb" -ge 1048576 ]; then echo 15   #  32 MiB
    else echo 12; fi                           #   4 MiB (very old box)
}
rand_salt() { head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

# Echo "MEXP TIME": pass-count calibrated so one argon2id run takes ~$1 seconds
# on THIS machine (time scales ~linearly with passes at fixed memory).
calibrate() {
    secs=$1; mexp=$(pick_mem); s=$(rand_salt)
    a=$(date +%s.%N)
    printf 'calib' | argon2 "$s" -id -m "$mexp" -t 1 -p 1 -l 32 >/dev/null 2>&1 || true
    b=$(date +%s.%N)
    awk -v a="$a" -v b="$b" -v S="$secs" -v M="$mexp" \
        'BEGIN{d=b-a; if(d<=0)d=0.03; v=int(S/d+0.5); if(v<1)v=1; if(v>2000000)v=2000000; print M, v}'
}

case "${1:-}" in
  set)
    # cafe-qtl set [password] [seconds]   (seconds = the chosen hunt difficulty)
    pw="${2:-}"; secs="${3:-5}"
    [ -n "$pw" ] || { printf 'New Quantum Unlock password: '; stty -echo 2>/dev/null || true; read -r pw; stty echo 2>/dev/null || true; echo; }
    case "$secs" in ''|*[!0-9]*) secs=5 ;; esac
    [ "$secs" -lt 5 ]  && secs=5
    [ "$secs" -gt 60 ] && secs=60
    # Calibrate passes to the chosen hunt time, then derive the real verifier.
    set -- $(calibrate "$secs"); mexp=$1; t=$2; p=1
    salt=$(rand_salt)
    ver=$(printf '%s' "$pw" | argon2 "$salt" -id -m "$mexp" -t "$t" -p "$p" -l 32 -e)
    install -d -m700 /etc/cafe
    umask 077
    cat > "$CONF" <<EOT
QTL_SALT=$salt
QTL_MEXP=$mexp
QTL_TIME=$t
QTL_PAR=$p
QTL_SECS=$secs
QTL_VERIFIER='$ver'
EOT
    # Tie-to-root: keep the root account password in lock-step with the unlock.
    printf 'root:%s\n' "$pw" | chpasswd 2>/dev/null || true
    echo "Quantum Unlock set: ~${secs}s hunt (argon2id m=2^$mexp KiB, t=$t, p=$p)."
    ;;
  pamverify)
    # The slow hash. Reads the password from stdin (tolerant of a missing
    # trailing newline — both the greeter's printf and pam_exec send it raw).
    # Exit 0 = tumblers fall = unlocked.
    [ -f "$CONF" ] || exit 1
    . "$CONF"
    pw=$(cat); [ -n "$pw" ] || exit 1
    got=$(printf '%s' "$pw" | argon2 "$QTL_SALT" -id -m "$QTL_MEXP" -t "$QTL_TIME" -p "$QTL_PAR" -l 32 -e 2>/dev/null || true)
    [ -n "$got" ] && [ "$got" = "$QTL_VERIFIER" ] && exit 0
    exit 1
    ;;
  secs)  # the stored hunt duration, so the greeter knows how long to animate
    [ -f "$CONF" ] && { . "$CONF"; echo "${QTL_SECS:-5}"; } || echo 5 ;;
  show)
    [ -f "$CONF" ] && { . "$CONF"; echo "argon2id m=2^$QTL_MEXP KiB t=$QTL_TIME p=$QTL_PAR  ~${QTL_SECS:-?}s hunt"; } || echo "unset" ;;
  *) echo "usage: cafe-qtl {set [password] [seconds] | pamverify | secs | show}"; exit 2 ;;
esac
QTLEOF
chmod +x "$R/usr/bin/cafe-qtl"

# PAM for greetd: AUTH is the Argon2id Quantum Unlock (nothing else). Account +
# session use pam_unix/systemd so the root session sets up normally.
cat > "$R/etc/pam.d/greetd" <<'EOF'
# pam_unix (optional) PROMPTS for the password and sets PAM_AUTHTOK — its own
# pass/fail is ignored. pam_exec then reads that token (expose_authtok) and the
# Argon2id verifier is the REAL gate (requisite: wrong unlock = denied here).
auth       optional   pam_unix.so      nullok
auth       requisite  pam_exec.so      expose_authtok quiet /usr/bin/cafe-qtl pamverify
auth       required   pam_permit.so
account    required   pam_unix.so
password   required   pam_deny.so
session    required   pam_unix.so
session    optional   pam_systemd.so
EOF

log "cafe-greet: ASCII Quantum Lock entrance (animated tumblers over the hunt)"
cat > "$R/usr/bin/cafe-greet" <<'GREETEOF'
#!/bin/sh
# cafe-greet — the Café OS Quantum Unlock entrance. Our own console greeter
# (reversed from the ReGreet reference). Prompts for the key, runs the CALIBRATED
# Argon2id hunt (cafe-qtl), animates the Quantum Lock tumblers for the stored
# hunt time, then execs the Hyprland session on unlock.
CONF=/etc/cafe/qtl.conf
RC=/run/cafe-qtl.rc

# First run on the live ISO: seed the default unlock ("cafe", 5s hunt) so there
# is something to unlock without an installer. A real installer runs cafe-qtl set.
[ -f "$CONF" ] || cafe-qtl set cafe 5 >/dev/null 2>&1 || true

# Theme accent from the kernel cmdline (same cafe.theme= as the desktop).
theme=espresso
for tok in $(cat /proc/cmdline 2>/dev/null); do
    case "$tok" in cafe.theme=*) theme=${tok#cafe.theme=} ;; esac
done
case "$theme" in
  hackerchic) ACC='\033[1;36m'; TAG='HACKER CHIC' ;;
  cypher)     ACC='\033[1;96m'; TAG='CYPHER // NET' ;;
  *)          ACC='\033[1;33m'; TAG='ESPRESSO LYFE' ;;
esac
DIM='\033[2;37m'; RED='\033[1;31m'; GRN='\033[1;32m'; RST='\033[0m'; BOLD='\033[1m'
NT=14  # number of tumblers

cleanup() { stty echo 2>/dev/null; printf '\033[?25h\033[0m\n'; }
trap cleanup EXIT INT TERM

bar() {  # $1 frac(0..1) $2 width -> filled block string
    awk -v f="$1" -v w="$2" 'BEGIN{n=int(f*w+0.5); s=""; for(i=0;i<w;i++) s=s (i<n?"#":"."); print s}'
}

draw() {  # $1 frac  $2 status-label  $3 color
    frac=$1; label=$2; col=$3
    locked=$(awk -v f="$frac" -v n="$NT" 'BEGIN{print int(f*n+0.5)}')
    t=""
    i=0; while [ "$i" -lt "$NT" ]; do
        if [ "$i" -lt "$locked" ]; then t="$t${col}█${RST}"; else t="$t${DIM}┆${RST}"; fi
        i=$((i+1))
    done
    pct=$(awk -v f="$frac" 'BEGIN{printf "%d", f*100}')
    b=$(bar "$frac" 34)
    printf '\033[H\033[2J'
    printf '\n\n'
    printf '      %b╔══════════════════════════════════════════════╗%b\n' "$ACC" "$RST"
    printf '      %b║        C A F É   O S   ·   QUANTUM UNLOCK       ║%b\n' "$ACC" "$RST"
    printf '      %b╚══════════════════════════════════════════════╝%b\n' "$ACC" "$RST"
    printf '                      %b%s%b\n\n\n' "$DIM" "$TAG" "$RST"
    printf '        %bQUANTUM LOCK TUMBLERS%b\n' "$BOLD" "$RST"
    printf '        ┌%s┐\n' "──────────────────────────────"
    printf '        │  %b  │\n' "$t"
    printf '        └%s┘\n\n' "──────────────────────────────"
    printf '        %b%s%b  [%b%s%b] %3d%%\n' "$col" "$label" "$RST" "$col" "$b" "$RST" "$pct"
}

while :; do
    secs=$(cafe-qtl secs 2>/dev/null || echo 5)
    draw 0 "AWAITING KEY ....." "$ACC"
    printf '\n        %bEnter Quantum Key%b (hidden): ' "$BOLD" "$RST"
    stty -echo 2>/dev/null
    IFS= read -r pw
    stty echo 2>/dev/null

    # Launch the calibrated hunt in the background; animate the tumblers until it
    # returns. The hash time ~= secs, so the tumblers fall across the hunt.
    rm -f "$RC"
    ( printf '%s' "$pw" | cafe-qtl pamverify; printf '%s' "$?" > "$RC" ) &
    hp=$!
    start=$(date +%s.%N)
    while kill -0 "$hp" 2>/dev/null; do
        now=$(date +%s.%N)
        frac=$(awk -v s="$start" -v n="$now" -v S="$secs" 'BEGIN{f=(n-s)/S; if(f>0.99)f=0.99; if(f<0)f=0; print f}')
        draw "$frac" "HUNTING THE KEY..." "$ACC"
        sleep 0.08
    done
    wait "$hp" 2>/dev/null
    rc=$(cat "$RC" 2>/dev/null || echo 1); rm -f "$RC"

    if [ "$rc" = 0 ]; then
        draw 1 "TUMBLERS ALIGNED " "$GRN"
        printf '\n        %b⛓  UNLOCKED — entering Café OS%b\n' "$GRN" "$RST"
        sleep 0.8
        exec cafe-session
    else
        draw 0 "ACCESS  DENIED   " "$RED"
        printf '\n        %b✖  Wrong key — the lock re-seals.%b\n' "$RED" "$RST"
        sleep 1.4
    fi
done
GREETEOF
chmod +x "$R/usr/bin/cafe-greet"

log "minimal amber Hyprland config (Lua — Hyprland 0.57 uses hyprland.lua)"
install -d "$R/root/.config/hypr"
# Hyprland 0.57 reads ~/.config/hypr/hyprland.lua (NOT hyprland.conf). Keep this
# minimal and use only dispatchers confirmed present in this build so a parse
# error can never stop the compositor from starting. foot is our terminal.
cat > "$R/root/.config/hypr/hyprland.lua" <<'EOF'
-- Café OS — first-boot Hyprland config (amber coffee accents).
-- Default to 1080p. cafe-boot-theme applies the mode selected at boot.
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
    -- force_split = 2: every new tile opens to the RIGHT of the focused one.
    dwindle = { force_split = 2, preserve_split = true },
})

-- Position each panel when it opens. Expressions use the actual monitor, even
-- when VirtualBox falls back to a different mode. No focus polling or warping.
-- Three 14px gaps across, 44px for the bar and 72px reserved for the dock.
local paneWidth = "(monitor_w - 42) / 2"
local paneHeight = "(monitor_h - 158) * 0.62"
hl.window_rule({ name = "f-btop", match = { class = "cafe-btop" },
    float = true, no_initial_focus = true,
    size = { paneWidth, paneHeight }, move = { 14, 58 } })
hl.window_rule({ name = "f-term", match = { class = "cafe-term" },
    float = true, size = { paneWidth, paneHeight },
    move = { "monitor_w / 2 + 7", 58 } })
-- Keep the Tools menu's results above the floating desktop panels.
hl.window_rule({ name = "cafe-pentest", match = { class = "cafe-pentest" },
    float = true })
-- Keep the visualizer a strip so the wallpaper below remains clickable.
hl.window_rule({ name = "f-cava", match = { class = "cafe-cava" },
    float = true, border_size = 0, no_initial_focus = true,
    size = { "monitor_w - 28", "monitor_h * 0.12" },
    move = { 14, "72 + " .. paneHeight } })
hl.window_rule({            -- conky now-playing card (toggle: SUPER+N)
    name  = "cafe-conky",
    match = { class = "cafe-conky" },
    float = true, size = "520 180", move = "52% 36%",
    border_size = 0, no_anim = true, pin = true, no_focus = true,
})

-- Keybinds (only exec_cmd + window.close are used — both guaranteed valid).
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + N",      hl.dsp.exec_cmd("cafe-card"))   -- toggle now-playing card
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd("foot -e nvim")) -- editor on demand
hl.bind(mainMod .. " + D",      hl.dsp.exec_cmd("fuzzel"))      -- tools / app menu
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("hyprctl dispatch exit"))
-- Apply the boot theme, input settings and requested mode before opening panels.
hl.on("hyprland.start", function()
    hl.exec_cmd("cafe-boot-theme")
    hl.exec_cmd("sh -c 'cafe-cava-feed &'")
end)
EOF
rm -f "$R/root/.config/hypr/hyprland.conf"

log "wallpapers: Espresso, Hacker Chic Blue and Red, Cypher"
install -d "$R/usr/share/backgrounds"
# Keep the original PNG path for the separate ReGreet fallback.
install -m644 "$ROOT_DIR/scripts/gui/assets/espresso-wall.png" \
    "$R/usr/share/backgrounds/espresso-wall.png"
install -m644 "$ROOT_DIR/scripts/gui/assets/hackerchic-wall.png" \
    "$R/usr/share/backgrounds/hackerchic-wall.png"
for scene in hackerchic-wide hackerchic-close hackerchic-red-wide hackerchic-red-close; do
    install -m644 "$ROOT_DIR/scripts/gui/assets/$scene.jpg" "$R/usr/share/backgrounds/$scene.jpg"
done
install -m644 "$ROOT_DIR/scripts/gui/assets/cypher-wall.png" \
    "$R/usr/share/backgrounds/cypher-wall.png"
# Keep the old amber-matrix as an extra, if present.
[ -f "$ROOT_DIR/scripts/gui/assets/cafeos-wall.png" ] && \
    install -m644 "$ROOT_DIR/scripts/gui/assets/cafeos-wall.png" \
        "$R/usr/share/backgrounds/cafeos-wall.png"

log "waybar: clock and workspaces matched to the wallpaper"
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
    "custom/launcher": { "format": "\uf0f4", "tooltip": false, "on-click": "fuzzel" },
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
# The two Hacker Chic palettes use the same bar layout.
#   Espresso Lyfe — amber grounds / crema on deep espresso (default)
#   Hacker Chic   — subway blue or electric red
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
# Keep both Hacker Chic colors on the same selectors.
chic_bar() {
  cat > "$R/root/.config/waybar/style-$1.css" <<EOT
/* Hacker Chic */
* {
    font-family: "Symbols Nerd Font Mono", "DejaVu Sans Mono";
    font-size: 13px; min-height: 0;
}
window#waybar { background: transparent; }
.modules-left, .modules-center, .modules-right {
    background: $2;
    border: 1px solid $3;
    border-radius: 15px;
    padding: 0 6px;
}
#custom-launcher { color: $4; font-size: 15px; padding: 0 10px 0 8px; }
#workspaces button { color: $5; padding: 0 7px; margin: 3px 1px; background: transparent; border-radius: 10px; }
#workspaces button.active { color: $6; background: $7; font-weight: bold; }
#workspaces button:hover { color: #ffffff; background: $8; }
#clock { color: $9; padding: 0 14px; font-weight: bold; }
#cpu, #memory, #network, #custom-vpn, #custom-host { color: ${10}; padding: 0 9px; }
#custom-vpn  { color: ${11}; }
#custom-host { color: $4; font-weight: bold; padding-right: 12px; }
EOT
}
# name, panel, edge, launcher, quiet, on-accent, accent, hover, clock, status, VPN
chic_bar hackerchic 'rgba(8,12,18,0.82)' 'rgba(64,224,208,0.35)' \
    '#82f0ff' '#567f90' '#04131a' '#40e0d0' '#123540' '#9fe8ff' '#7fd4e8' '#38bdf8'
chic_bar hackerchic-red 'rgba(23,9,13,0.88)' 'rgba(255,71,89,0.48)' \
    '#ff9589' '#d78d92' '#17090d' '#ff4759' '#541820' '#ffe9e6' '#ffb8af' '#ff6676'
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

log "dock: clickable bottom app bar (Files · Terminal · Editor · Monitor · Menu)"
# A SECOND waybar instance pinned to the bottom-center — big clickable icons so
# the desktop is mouse-usable, not keyboard-only. Launched by cafe-boot-theme.
cat > "$R/root/.config/waybar/dock.jsonc" <<'EOF'
{
    "layer": "top",
    "position": "bottom",
    "height": 52,
    "margin-bottom": 8,
    "spacing": 0,
    "modules-left": [],
    "modules-center": ["custom/files", "custom/term", "custom/edit", "custom/mon", "custom/card", "custom/menu"],
    "modules-right": [],
    "custom/files": { "format": "\uf07b", "tooltip-format": "Files", "on-click": "pcmanfm" },
    "custom/term":  { "format": "\uf120", "tooltip-format": "Terminal", "on-click": "foot" },
    "custom/edit":  { "format": "\uf044", "tooltip-format": "Editor", "on-click": "foot -e nvim" },
    "custom/mon":   { "format": "\uf080", "tooltip-format": "Monitor", "on-click": "foot -c /root/.config/foot/btop.ini -e btop" },
    "custom/card":  { "format": "\uf001", "tooltip-format": "Now playing", "on-click": "cafe-card" },
    "custom/menu":  { "format": "\uf00a", "tooltip-format": "Menu", "on-click": "fuzzel" }
}
EOF
# Per-theme dock style (dock.css is a symlink cafe-boot-theme/cafe-theme repoint,
# just like the top bar). $1 file  $2 border  $3 idle-icon  $4 accent  $5 panel
dock_css() {
  cat > "$R/root/.config/waybar/$1" <<EOT
* {
    font-family: "Symbols Nerd Font Mono", "DejaVu Sans Mono";
    font-size: 22px; min-height: 0;
}
window#waybar { background: transparent; }
.modules-center {
    background: ${5:-rgba(8,10,14,0.80)};
    border: 1px solid $2;
    border-radius: 18px;
    padding: 0 10px;
}
#custom-files, #custom-term, #custom-edit, #custom-mon, #custom-card, #custom-menu {
    color: $3; padding: 0 16px; margin: 4px 2px; border-radius: 12px;
}
#custom-files:hover, #custom-term:hover, #custom-edit:hover,
#custom-mon:hover, #custom-card:hover, #custom-menu:hover {
    color: #ffffff; background: $4;
}
#custom-menu { color: $4; }
EOT
}
dock_css dock-espresso.css   "rgba(204,136,68,0.45)"  "#d8c2a2" "rgba(224,168,104,0.85)"
dock_css dock-hackerchic.css "rgba(64,224,208,0.45)"  "#bcd6de" "rgba(64,224,208,0.85)"
dock_css dock-hackerchic-red.css "rgba(255,71,89,0.52)" "#ffe9e6" "rgba(255,52,74,0.94)" "rgba(23,9,13,0.90)"
dock_css dock-cypher.css     "rgba(0,229,255,0.55)"   "#cfeffb" "rgba(255,47,185,0.85)"
ln -sf dock-espresso.css "$R/root/.config/waybar/dock.css"

log "cafe-boot-theme (applies theme at session start from kernel cmdline)"
# Only source this after validating the theme and framing.
install -d "$R/etc/cafe"
cat > "$R/etc/cafe/desktop-palette" <<'EOF'
cfg="$HOME/.config"
case "$theme" in
  espresso)   wall=/usr/share/backgrounds/espresso-wall.png;   border="rgba(cc8844ff)"; inactive="rgba(3a2a1aff)"; glow="rgba(cc884455)" ;;
  hackerchic) wall=/usr/share/backgrounds/hackerchic-$shot.jpg; border="rgba(40e0d0ff)"; inactive="rgba(10302aff)"; glow="rgba(40e0d055)" ;;
  hackerchic-red) wall=/usr/share/backgrounds/hackerchic-red-$shot.jpg; border="rgba(ff344bff)"; inactive="rgba(87343fff)"; glow="rgba(42060fa0)" ;;
  cypher)     wall=/usr/share/backgrounds/cypher-wall.png;     border="rgba(00e5ffff)"; inactive="rgba(0a2630ff)"; glow="rgba(00e5ff66)" ;;
esac
EOF

cat > "$R/usr/bin/cafe-boot-theme" <<'EOF'
#!/bin/sh
# Apply the boot palette and wallpaper before launching the desktop panels.
theme=espresso
accent=
shot=wide
res=""
for tok in $(cat /proc/cmdline 2>/dev/null); do
    case "$tok" in
      cafe.theme=*) theme=${tok#cafe.theme=} ;;
      cafe.accent=*) accent=${tok#cafe.accent=} ;;
      cafe.wall=close) shot=close ;;
      cafe.res=*)   res=${tok#cafe.res=} ;;
    esac
done
# Quantum already recognizes "hackerchic". Only the desktop applies red.
case "$theme:$accent" in hackerchic:red) theme=hackerchic-red ;; esac
case "$theme" in espresso|hackerchic|hackerchic-red|cypher) ;; *) theme=espresso ;; esac
# Accept only WIDTHxHEIGHT (e.g. 1920x1080); anything else means "keep default".
case "$res" in *[!0-9x]*|x*|*x|*x*x*) res="" ;; *x*) ;; *) res="" ;; esac
. /etc/cafe/desktop-palette
ln -sf "style-$theme.css"    "$cfg/waybar/style.css"         2>/dev/null || true
ln -sf "dock-$theme.css"     "$cfg/waybar/dock.css"          2>/dev/null || true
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
waybar -c "$cfg/waybar/dock.jsonc" -s "$cfg/waybar/dock.css" >/dev/null 2>&1 &

# The Lua backend rejects legacy "hyprctl keyword" commands. Keep runtime
# settings separate so a failed theme or mode change cannot disable the mouse.
t=0
while [ "$t" -lt 40 ]; do
    if hyprctl version >/dev/null 2>&1; then
        hyprctl eval '
            hl.config({
                cursor = { no_hardware_cursors = 1 },
                input = { follow_mouse = 1, sensitivity = 0 },
            })
            hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
            hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })
        '
        hyprctl setcursor Adwaita 24
        hyprctl eval "hl.config({ general = { col = {
            active_border = { colors = { '$border' } }, inactive_border = '$inactive'
        } } })"
        # Per-theme colored glow under the floating panels (the mockup's neon
        # HUD pop). Separate eval so a schema mismatch can't undo borders/mouse.
        hyprctl eval "hl.config({ decoration = { shadow = {
            enabled = true, range = 22, render_power = 3, color = '$glow'
        } } })"
        if [ -n "$res" ]; then
            hyprctl eval "hl.monitor({ output = '', mode = '$res', position = 'auto', scale = 1 })"
        fi
        break
    fi
    t=$((t + 1))
    sleep 0.25
done
exec cafe-layout
EOF
chmod +x "$R/usr/bin/cafe-boot-theme"

log "cafe-theme switcher (wallpaper + bar + border, matched)"
cat > "$R/usr/bin/cafe-theme" <<'EOF'
#!/bin/sh
# cafe-theme blue|red [wide|close] or cafe-theme espresso|cypher.
set -eu
usage() {
    printf '%s\n' 'usage: cafe-theme blue|red [wide|close]' \
                   '       cafe-theme espresso|cypher' >&2
    exit 1
}
[ "$#" -le 2 ] || usage
theme="${1:-espresso}"
shot="${2:-wide}"
case "$theme" in
    amber) theme=espresso ;;
    blue)  theme=hackerchic ;;
    red)   theme=hackerchic-red ;;
    neon)  theme=cypher ;;
esac
case "$theme" in
    hackerchic|hackerchic-red) case "$shot" in wide|close) ;; *) usage ;; esac ;;
    espresso|cypher) [ "$#" -le 1 ] || usage ;;
    *) usage ;;
esac
. /etc/cafe/desktop-palette
[ -f "$wall" ] || { echo "Missing wallpaper: $wall" >&2; exit 1; }
ln -sf "style-$theme.css" "$cfg/waybar/style.css"
ln -sf "dock-$theme.css"  "$cfg/waybar/dock.css"
# New windows inherit these files. Update the invoking foot terminal below.
ln -sf "colors-$theme.ini"    "$cfg/foot/colors.ini"        2>/dev/null || true
ln -sf "config-$theme.jsonc"  "$cfg/fastfetch/config.jsonc" 2>/dev/null || true
ln -sf "gtk-$theme.css"       "$cfg/gtk-3.0/gtk.css"        2>/dev/null || true
ln -sf "gtk-$theme.css"       "$cfg/gtk-4.0/gtk.css"        2>/dev/null || true
ln -sf "config-$theme"        "$cfg/cava/config"            2>/dev/null || true
ln -sf "conky-$theme.conf"    "$cfg/conky/conky.conf"       2>/dev/null || true
ln -sf "cafe-$theme.theme"     "$cfg/btop/themes/cafe-active.theme" 2>/dev/null || true
ln -sf "fuzzel-$theme.ini"     "$cfg/fuzzel/fuzzel.ini"             2>/dev/null || true
# OSC colors let an interactive theme change keep the current shell alive.
if [ -t 1 ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ "${TERM:-}" = foot ]; then
    awk -F= '
        /^regular[0-7]=/ { printf "\033]4;%d;#%s\007", substr($1,8), $2 }
        /^bright[0-7]=/  { printf "\033]4;%d;#%s\007", substr($1,7)+8, $2 }
        /^foreground=/   { printf "\033]10;#%s\007", $2 }
        /^background=/   { printf "\033]11;#%s\007", $2 }
        /^cursor=/       { split($2,c," "); printf "\033]12;#%s\007", c[2] }
    ' "$cfg/foot/colors.ini"
fi
# Swap the wallpaper: kill swaybg and relaunch it on the new image. swaybg has
# no IPC — this restart is the reliable way and works under software GL.
pkill swaybg >/dev/null 2>&1 || true
sleep 0.2
swaybg -m fill -i "$wall" >/dev/null 2>&1 &
# Window border follows the theme (live).
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl eval "hl.config({ general = { col = {
        active_border = { colors = { '$border' } }, inactive_border = '$inactive'
    } } })" || true
    hyprctl eval "hl.config({ decoration = { shadow = {
        enabled = true, range = 22, render_power = 3, color = '$glow'
    } } })" || true
fi
# Restart the bars (top + dock) so the top bar picks up the repointed style.css.
pkill waybar >/dev/null 2>&1 || true
( sleep 0.3
  waybar >/dev/null 2>&1 &
  waybar -c "$cfg/waybar/dock.jsonc" -s "$cfg/waybar/dock.css" >/dev/null 2>&1 &
) >/dev/null 2>&1 || true
# Restart the two displays without closing the shell that ran cafe-theme.
for cls in cafe-btop cafe-cava; do
    hyprctl dispatch "hl.dsp.window.close({ window = 'class:$cls' })" >/dev/null 2>&1 || true
done
( sleep 0.5; cafe-layout >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
# Restart the conky card only if it's currently showing (SUPER+N toggles it).
if pgrep -x conky >/dev/null 2>&1; then
    pkill -x conky >/dev/null 2>&1 || true
    ( sleep 0.4; conky -c "$cfg/conky/conky.conf" >/dev/null 2>&1 & ) >/dev/null 2>&1 || true
fi
case "$theme" in
    hackerchic*) echo "cafe-theme: $theme ($shot)" ;;
    *) echo "cafe-theme: $theme" ;;
esac
EOF
chmod +x "$R/usr/bin/cafe-theme"

log "foot terminal: theme-aware colors"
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

# Hacker Chic Red uses the same geometry and opacity as Blue.
cat > "$R/root/.config/foot/colors-hackerchic-red.ini" <<'EOF'
[colors-dark]
alpha=0.40
background=17090d
foreground=ffe9e6
cursor=17090d ff4759
regular0=301319
regular1=ed354c
regular2=e9a483
regular3=f1a660
regular4=de5669
regular5=ed7191
regular6=ff6676
regular7=e5bbb8
bright0=77434b
bright1=ff5469
bright2=ffd1a3
bright3=ffbe74
bright4=ff8490
bright5=ff9aab
bright6=ff9589
bright7=fff4ef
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
# Adwaita-dark's accent to the current palette.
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
  cat > "$R/root/.config/gtk-$v/gtk-hackerchic-red.css" <<'EOF'
@define-color accent_color #ff6676;
@define-color accent_bg_color #ff4759;
@define-color accent_fg_color #17090d;
@define-color theme_selected_bg_color #ff4759;
@define-color theme_selected_fg_color #17090d;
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

log "fuzzel launcher: the tools menu (SUPER+D / dock), themed"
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
width=36
lines=$menu_rows
line-height=25px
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

log "Espresso: installed tools for the shared launcher"
install -d "$R/usr/share/applications" "$R/usr/share/netmap" "$R/usr/share/cafe"
install -m755 "$SCRIPT_DIR/cafe-pentest.sh" "$R/usr/bin/cafe-pentest"
"${CC:-cc}" -O2 -Wall -Wextra -std=c99 -D_POSIX_C_SOURCE=200809L -static -s \
    -o "$R/usr/bin/netmap" "$ROOT_DIR/tools/netmap/netmap.c"
install -m644 "$ROOT_DIR/rootfs-pentest/usr/share/netmap/sample.xml" "$R/usr/share/netmap/sample.xml"

# Item 14 uses the same drill validator in both standalone tabletop apps.
tabletop="$ROOT_DIR/tools/purple-team"
for app in red-team purple-team; do
    "${CC:-cc}" -O2 -Wall -Wextra -std=c99 -D_POSIX_C_SOURCE=200809L -static -s \
        -o "$R/usr/bin/$app" "$tabletop/$app.c" "$tabletop/red-report.c"
done
install -m644 "$tabletop/sample-red.txt" "$R/usr/share/cafe/sample-red.txt"
install -m644 "$tabletop/sample.txt" "$R/usr/share/cafe/sample-purple.txt"

# On-demand pentest toolset installer. Ships only the script (a few KiB) so the
# ISO stays lean; the heavier tools (items 2-13, 15) are fetched from their
# upstream sources the first time the operator runs `cafe-redpack install`.
install -m755 "$ROOT_DIR/tools/redpack/cafe-redpack" "$R/usr/bin/cafe-redpack"
install -m755 "$SCRIPT_DIR/cafe-redpack-menu.sh" "$R/usr/bin/cafe-redpack-menu"
# Primary launcher: the graphical two-level picker (category -> tool -> install),
# so there's no scrolling a CLI list.
cat > "$R/usr/share/applications/cafe-redpack.desktop" <<'EOT'
[Desktop Entry]
Type=Application
Name=Pentest · Toolbox
Comment=Browse the pentest toolset by category and install with one click.
Icon=foot
Exec=cafe-redpack-menu
Terminal=false
Categories=Utility;
EOT
# Secondary: the full CLI list, for operators who prefer the terminal.
cat > "$R/usr/share/applications/cafe-redpack-list.desktop" <<'EOT'
[Desktop Entry]
Type=Application
Name=Pentest · Toolbox (CLI)
Comment=Full cafe-redpack catalogue in a terminal.
Icon=foot
Exec=foot --app-id=cafe-pentest -o colors-dark.alpha=0.97 -W 92x34 -T "Toolbox" -e bash -lc 'cafe-redpack list; exec bash'
Terminal=false
Categories=Utility;
EOT

# Purple Lab (item 14, complete C++ tabletop): the A-E scenario catalogue + the
# failure-mode debrief (detection/ingestion/process/capability). Static C++.
lab="$ROOT_DIR/tools/purple-lab"
"${CXX:-g++}" -O2 -Wall -Wextra -std=c++17 -static -s \
    -o "$R/usr/bin/purple-lab" "$lab/purple-lab.cpp"
install -m644 "$lab/sample-lab.txt" "$R/usr/share/cafe/sample-lab.txt"
cat > "$R/usr/share/applications/cafe-purple-lab.desktop" <<'EOT'
[Desktop Entry]
Type=Application
Name=Purple Lab · Scenarios
Comment=Red-lead tabletop: A-E scenario catalogue and failure-mode debrief.
Icon=foot
Exec=foot --app-id=cafe-pentest -o colors-dark.alpha=0.97 -W 84x32 -T "Purple Lab" -e bash -lc 'purple-lab list; echo "new <file> to run, open <file> to review"; exec bash'
Terminal=false
Categories=Utility;
EOT

# Remove only the previous generated rows when reusing a cached build root.
# Keep the candidate list in docs/pentest-map.md, outside the live image.
for id in 01 02 03 04 05 06 06A 06B 06C 07 08 09 10 11 12 13 14 14A 14B 15; do
    rm -f "$R/usr/share/applications/cafe-pentest-$id.desktop"
done
pentest_entry() {  # number, label, description, rows, optional columns
    cat > "$R/usr/share/applications/cafe-pentest-$1.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=Pentest $1  $2
Comment=$3
Icon=foot
Exec=foot --app-id=cafe-pentest -o colors-dark.alpha=0.97 -W ${5:-76}x$4 -T "Pentest $1" -e cafe-pentest $1
Terminal=false
Categories=Utility;
EOT
}

pentest_entry 01 'Netmap · Nmap XML' \
    'View hosts and open ports from a saved Nmap XML file.' 23
if [ -x "$R/usr/bin/tshark" ] && [ -x "$R/usr/bin/text2pcap" ]; then
    # A synthetic exchange between documentation addresses. No interface needed.
    chroot "$R" text2pcap -q -D -4 192.0.2.10,192.0.2.20 -u 42001,42002 \
        -F pcap - /usr/share/cafe/sample.pcap <<'HEX'
O 0000  63 61 66 65
I 0000  65 73 70 72 65 73 73 6f
O 0000  6f 6b
HEX
    pentest_entry 02 'Wireshark · TShark' \
        'Read a saved PCAP or PCAPNG file with Wireshark’s command-line viewer.' 18
else
    log "Skipping entry 02. This cached GUI root lacks wireshark-cli."
fi
pentest_entry 14A 'Red Team · Drill' \
    'Run a fictional tabletop drill and save the report for Purple Team.' 25 90
pentest_entry 14B 'Purple Team · Debrief' \
    'Review either report read-only or run a timed tabletop card.' 25 90
if [ -x "$R/usr/bin/tor" ] && [ -f "$R/usr/lib/systemd/system/tor.service" ]; then
    # Package hooks may have run without /proc in the staging chroot.
    systemd-tmpfiles --root="$R" --create tor.conf
    pentest_entry 06 'Tor · Client' \
        'Starting the client leaves desktop routing unchanged.' 19
else
    log "Skipping entry 06. This cached GUI root lacks tor."
fi
if [ -x "$R/usr/bin/privoxy" ] && [ -f "$R/usr/lib/systemd/system/privoxy.service" ]; then
    # The stock config can include an option unavailable in this Arch build.
    if chroot --userspec=privoxy:privoxy "$R" privoxy --config-test /etc/privoxy/config 2>&1 |
        grep -Fq "Ignoring unrecognized directive 'elliptic-curve-keys 1'"; then
        sed -i 's/^elliptic-curve-keys 1$/# &/' "$R/etc/privoxy/config"
    fi
    chroot --userspec=privoxy:privoxy "$R" privoxy --config-test /etc/privoxy/config
    # Privoxy exits with the signal number when the user requests SIGTERM.
    install -d "$R/etc/systemd/system/privoxy.service.d"
    printf '[Service]\nSuccessExitStatus=15\n' > "$R/etc/systemd/system/privoxy.service.d/cafe.conf"
    pentest_entry 06A 'Privoxy · Web proxy' \
        'Local HTTP proxy on 127.0.0.1:8118. Apps opt in individually.' 19
fi
if [ -x "$R/usr/bin/openvpn" ] && [ -f "$R/usr/lib/systemd/system/openvpn-client@.service" ]; then
    systemd-tmpfiles --root="$R" --create openvpn.conf
    pentest_entry 06B 'OpenVPN · Client' \
        'Use a trusted client profile. Starting it can change network routes.' 19
fi
if [ -x "$R/usr/bin/i2pd" ] && [ -f "$R/usr/lib/systemd/system/i2pd.service" ]; then
    systemd-tmpfiles --root="$R" --create i2pd.conf
    # On a first start offline, the bootstrap loop can take three minutes
    # before it handles the pending stop. Keep the menu nonblocking.
    install -d "$R/etc/systemd/system/i2pd.service.d"
    printf '[Service]\nTimeoutStopSec=4min\n' > "$R/etc/systemd/system/i2pd.service.d/cafe.conf"
    pentest_entry 06C 'I2P · Router' \
        'Manage the local i2pd process. Network readiness is separate.' 19
fi

log "Fuzzel: custom icons for the desktop and installed tools"
apps="$R/usr/share/applications"
icons=/usr/share/cafe/menu-icons
install -d "$R$icons"
for svg in "$SCRIPT_DIR"/assets/menu-icons/*.svg; do
    name=${svg##*/}
    desktop="$apps/${name%.svg}.desktop"
    [ -f "$desktop" ] || continue
    install -m644 "$svg" "$R$icons/$name"
    # Leave any secondary actions, translations and Exec lines intact.
    sed -i "0,/^Icon=/{s|^Icon=.*|Icon=$icons/$name|;}" "$desktop"
done
# Firefox pulls in v4l-utils through FFmpeg. Keep its camera test programs
# out of the curated launcher without removing the package or its utilities.
for utility in qv4l2 qvidcap; do
    desktop="$apps/$utility.desktop"
    [ -f "$desktop" ] || continue
    grep -q '^NoDisplay=' "$desktop" || sed -i '/^\[Desktop Entry\]$/a NoDisplay=true' "$desktop"
done

# Count after installing the menu entries. Cached roots can have a different
# set of applications, and Fuzzel needs one line per visible desktop file.
menu_rows=0
for desktop in "$apps"/*.desktop; do
    grep -Eq '^(NoDisplay|Hidden)=true$' "$desktop" && continue
    menu_rows=$((menu_rows + 1))
done
fuzzel_cfg fuzzel-espresso.ini   140d08f2 e8d6bcff e0a868ff 2a2017ff cc8844ff
fuzzel_cfg fuzzel-hackerchic.ini 080c12f2 cfe6eeff 40e0d0ff 14202bff 40e0d0ff
fuzzel_cfg fuzzel-hackerchic-red.ini 17090dfc ffe9e6ff ff6676ff 551820ff ff344bff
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
cava_cfg config-hackerchic-red '#54111f' '#a71529' '#eb1637' '#ff344b' '#ff8279' '#ffe9e6'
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
# cafe-audio [on|off|test] — audible playback of the café demo loop (ALSA).
# A freshly booted HDA/AC97 card is muted at 0%, so we unmute before playing and
# surface real aplay errors (instead of hiding them) to /tmp/cafe-audio.err.
RAW=/usr/share/cafe/cava-demo.raw
unmute() {
    command -v alsactl >/dev/null 2>&1 && alsactl init >/dev/null 2>&1 || true
    for c in Master PCM Speaker Headphone Front 'Line Out'; do
        amixer -q sset "$c" unmute 100% 2>/dev/null || true
    done
}
has_card() { aplay -l 2>/dev/null | grep -q '^card'; }
case "${1:-}" in
  on)
    pkill -f 'aplay.*cava-demo' 2>/dev/null
    command -v aplay >/dev/null 2>&1 || { echo "cafe-audio: aplay not found (install alsa-utils)"; exit 1; }
    unmute
    if ! has_card; then
        echo "cafe-audio: no ALSA card found (/proc/asound/cards empty)."
        echo "  In VirtualBox: Settings > Audio > Enable Audio Output, then reboot."
        echo "  In the guest : run 'cafe-audio test' and check the module loaded."
        exit 1
    fi
    ( while :; do aplay -f S16_LE -r 44100 -c 2 "$RAW" 2>/tmp/cafe-audio.err || sleep 0.5; done ) &
    echo "cafe-audio: on (card present). If still silent, see /tmp/cafe-audio.err" ;;
  off)
    pkill -f 'aplay.*cava-demo' 2>/dev/null
    echo "cafe-audio: off" ;;
  test)
    echo "== cards =="; cat /proc/asound/cards 2>&1
    echo "== aplay -l =="; aplay -l 2>&1
    echo "== sound modules =="; lsmod 2>/dev/null | grep -E '^snd' || echo "(no snd_* modules loaded)"
    echo "== mixer =="; amixer 2>&1 | sed -n '1,24p'
    echo "== 1s sine (listen now) =="; unmute; speaker-test -c2 -tsine -l1 2>&1 | tail -4 ;;
  *) echo "usage: cafe-audio [on|off|test]" ;;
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

# The three app IDs select their own floating rules in hyprland.lua.
# Only the shell takes initial focus. Clicking any panel can focus it later.
cat > "$R/usr/bin/cafe-layout" <<'EOF'
#!/bin/sh
foot -c "$HOME/.config/foot/btop.ini" --app-id=cafe-btop -e btop >/dev/null 2>&1 &
foot --app-id=cafe-cava -e cava >/dev/null 2>&1 &
if ! hyprctl -j clients | grep -Eq '"class":[[:space:]]*"cafe-term"'; then
    foot --app-id=cafe-term >/dev/null 2>&1 &
fi
# Now-playing + calendar card on by default (part of the mockup's identity).
# SUPER+N still toggles it. Delayed so it floats above the settled panels.
if ! pgrep -x conky >/dev/null 2>&1; then
    ( sleep 2; conky -c "$HOME/.config/conky/conky.conf" >/dev/null 2>&1 & ) &
fi
EOF
chmod +x "$R/usr/bin/cafe-layout"

log "conky card: now-playing + calendar (eww is AUR-only; conky via XWayland)"
install -d "$R/root/.config/conky"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-espresso.png"   "$R/usr/share/cafe/album-espresso.png"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-hackerchic.png" "$R/usr/share/cafe/album-hackerchic.png"
ln -sf ../backgrounds/hackerchic-red-close.jpg "$R/usr/share/cafe/album-hackerchic-red.jpg"
install -D -m644 "$ROOT_DIR/scripts/gui/assets/album-cypher.png"     "$R/usr/share/cafe/album-cypher.png"
# Fake now-playing progress (loops a 3:04 track) — gives the card life.
cat > "$R/usr/bin/cafe-nowplaying" <<'EOF'
#!/bin/sh
total=184
e=$(( $(date +%s) % total ))
case "$1" in
  bar)  echo $(( e * 100 / total )) ;;
  time) printf '%d:%02d / 3:04\n' $((e/60)) $((e%60)) ;;
  # Conky resets the horizontal position after every newline.
  calendar) LC_ALL=C cal --color=never -1 | sed 's/^/${goto 390}/' ;;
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
    -- Allow eight calendar lines with a positioning tag on each one.
    text_buffer_size = 512,
    default_color = '$6',
    font = 'DejaVu Sans Mono:size=10',
    update_interval = 1.0,
}
conky.text = [==[
\${image /usr/share/cafe/$2 -p 6,6 -s 150x150}
\${goto 192}\${voffset 12}\${color $5}\${font DejaVu Sans:bold:size=13}$3\${font}
\${goto 192}\${color $7}$4
\${goto 192}\${voffset 16}\${color $5}\${execbar 4,154 cafe-nowplaying bar}
\${goto 192}\${voffset 4}\${color $7}\${font DejaVu Sans Mono:size=9}\${exec cafe-nowplaying time}\${font}
\${voffset -100}\${color $7}\${font DejaVu Sans Mono:size=9}\${execpi 60 cafe-nowplaying calendar}\${font}
]==]
EOT
}
conky_card conky-espresso.conf   album-espresso.png   "Espresso Morning" "Lo-Fi Roast"       f0c88c e8d6bc cba06a '#d2140d08'
conky_card conky-hackerchic.conf album-hackerchic.png "Night Transit"    "Subterranean Blue" 9fe8ff cfe6ee 7fd4e8 '#d2080c12'
conky_card conky-hackerchic-red.conf album-hackerchic-red.jpg "Night Transit" "Electric Red" ff4759 ffe9e6 ff9589 '#d217090d'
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
# $1 file  $2 fg  $3 accent  $4..$6 gradient  $7 inactive  $8 meter
btop_theme() {
  cat > "$R/root/.config/btop/themes/$1.theme" <<EOT
theme[main_bg]=""
theme[main_fg]="$2"
theme[title]="$3"
theme[hi_fg]="$3"
theme[selected_bg]="$4"
theme[selected_fg]="$2"
theme[inactive_fg]="${7:-#50606a}"
theme[graph_text]="$2"
theme[meter_bg]="${8:-#1a2630}"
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
btop_theme cafe-hackerchic-red "#ffe9e6" "#ff5568" "#ad394b" "#ed5261" "#ffb2a3" "#af787b" "#40171f"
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
    echo "Tor process"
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
  *hackerchic-red*) echo " hacker-chic red" ;;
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
    { "type": "custom", "format": "\u001b[1m☕ Café OS\u001b[0m · brewed from scratch" },
    "break",
    "title", "separator", "os", "kernel", "uptime", "packages",
    "wm", "shell", "terminal", "cpu", "memory", "break", "colors"
  ]
}
EOT
}
mk_ff config-espresso.jsonc   "38;2;203;160;106" "38;2;232;184;120"
mk_ff config-hackerchic.jsonc "38;2;64;224;208"  "38;2;130;240;255"
mk_ff config-hackerchic-red.jsonc "38;2;255;71;89" "38;2;255;149;137"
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
if command -v fastfetch >/dev/null 2>&1; then
    fastfetch
    # Use the full terminal width below the logo. Keep each shortcut intact.
    printf '\n\033[1mcafe-theme\033[0m espresso|blue|red|cypher'
    if (( COLUMNS >= 72 )); then printf '  ·  '; else printf '\n'; fi
    printf '\033[1mSUPER+D\033[0m menu  ·  \033[1mSUPER+drag\033[0m move\n'
fi
EOF

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
