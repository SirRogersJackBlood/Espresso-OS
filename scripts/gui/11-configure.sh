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
})

-- Keybinds (only exec_cmd + window.close are used — both guaranteed valid).
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("hyprctl dispatch exit"))

-- Open a terminal automatically so first boot is never an empty screen.
hl.on("hyprland.start", function()
    hl.exec_cmd("foot")
end)
EOF
rm -f "$R/root/.config/hypr/hyprland.conf"

log "GUI rootfs configured. next: scripts/gui/12-squash.sh"
