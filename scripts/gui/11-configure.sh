#!/bin/sh
# Café OS GUI edition — step 2: configure the pacstrapped rootfs so tty1
# autologins root and launches Hyprland (software-GL fallback for VMs), with a
# minimal amber-themed config that opens a foot terminal.
set -eu
GUI_ROOT="${GUI_ROOT:-/root/cafeos-gui-root}"
log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
[ -d "$GUI_ROOT" ] || { echo "run 10-pacstrap.sh first"; exit 1; }
R="$GUI_ROOT"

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

log "tty1 autologin (root)"
install -d "$R/etc/systemd/system/getty@tty1.service.d"
cat > "$R/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin root --noclear %I $TERM
EOF

log "launch Hyprland on tty1 login"
cat > "$R/root/.bash_profile" <<'EOF'
# Start Hyprland automatically on the first virtual terminal.
if [ "$(tty)" = /dev/tty1 ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    export XDG_RUNTIME_DIR=/run/user/0
    mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
    # Run compositor as root without a seat manager, and allow software GL
    # (llvmpipe) so it starts in a VM with no 3D acceleration.
    export LIBSEAT_BACKEND=builtin
    export WLR_RENDERER_ALLOW_SOFTWARE=1
    export WLR_NO_HARDWARE_CURSORS=1
    exec Hyprland
fi
EOF

log "minimal amber Hyprland config"
install -d "$R/root/.config/hypr"
cat > "$R/root/.config/hypr/hyprland.conf" <<'EOF'
# Café OS — first-boot Hyprland config (amber coffee accents).
monitor = , preferred, auto, 1

exec-once = foot

$mod = SUPER
bind = $mod, Return, exec, foot
bind = $mod, Q, killactive
bind = $mod, M, exit
bind = $mod, F, fullscreen

general {
    gaps_in = 4
    gaps_out = 8
    border_size = 2
    col.active_border = rgb(cc8844)
    col.inactive_border = rgb(3a2a1a)
}

decoration {
    rounding = 4
}

misc {
    disable_hyprland_logo = true
    disable_splash_rendering = true
    background_color = rgb(1a1410)
}
EOF

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
