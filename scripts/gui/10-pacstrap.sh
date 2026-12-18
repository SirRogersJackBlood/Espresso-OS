#!/bin/sh
# Café OS GUI edition — step 1: pacstrap a minimal Hyprland desktop into a
# native-filesystem rootfs. The GUI stack (wayland/mesa/wlroots/Hyprland) is far
# too deep to hand-build static, so the GUI edition is pacstrap-based. Core stays
# hand-built and tiny; this is a SEPARATE build track.
#
# Must run in WSL Arch as root. Output rootfs lives OUTSIDE /mnt/c — drvfs can't
# hold device nodes / real ownership, which pacstrap needs.
#
#   GUI_ROOT   where the rootfs is built   (default /root/cafeos-gui-root)
set -eu

GUI_ROOT="${GUI_ROOT:-/root/cafeos-gui-root}"

log() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }

[ "$(id -u)" = 0 ] || { echo "run as root (pacstrap needs it)"; exit 1; }
case "$GUI_ROOT" in /mnt/*) echo "GUI_ROOT must be outside /mnt (drvfs); got $GUI_ROOT"; exit 1 ;; esac

command -v pacstrap >/dev/null || { log "installing arch-install-scripts"; pacman -Sy --noconfirm arch-install-scripts; }

# Minimal package set for a first Hyprland boot. Deliberately small — add a bar,
# portals, fonts, theming later once it draws pixels.
#   base/linux/linux-firmware : a stock kernel with every GPU/VM driver, so the
#       first boot "just works" in VirtualBox (vmwgfx/virtio-gpu). We swap to a
#       trimmed custom kernel AFTER the desktop is proven.
#   mesa        : OpenGL, incl. llvmpipe software GL (Hyprland runs with no 3D accel)
#   hyprland    : the compositor (pulls wlroots/aquamarine/libinput/pixman/seatd…)
#   foot        : tiny Wayland terminal, so there's something to open
#   seatd polkit: seat management; we run as root w/ LIBSEAT_BACKEND=builtin at boot
# ttf-dejavu: without ANY font, Wayland clients (foot) and Hyprland's own error
# overlay render every glyph as a tofu box — unreadable. A base font is mandatory.
# swaybg: wallpaper daemon (simple + reliable under software GL; hyprpaper was
# flaky to switch). waybar: top bar.
# Desktop:
BASE="base linux linux-firmware mesa hyprland seatd polkit ttf-dejavu swaybg waybar"
# LEAN retail edition: ONE terminal (foot), XWayland (for conky/X apps), fetch.
# (Dropped alacritty/kitty/xterm/terminator/tmux/screen — redundant for retail.)
TERMS="foot xorg-xwayland fastfetch"
# Editors: neovim (full editor) + nano (quick). (Dropped geany + vim.)
EDITORS="neovim nano"
# GUI theming: Adwaita-dark GTK theme (gnome-themes-extra) so dialogs + the file
# manager go dark, Adwaita icon set + cursor theme, Nerd Font symbols.
THEMES="gnome-themes-extra adwaita-icon-theme ttf-nerd-fonts-symbols-mono"
# Visualizer: cava spectrum bars (fed a demo loop over a FIFO, always animated).
# alsa-utils (aplay) powers the optional `cafe-audio on` audible mode — no
# pipewire, just ALSA straight to the VM's emulated sound card.
AUDIO="cava alsa-utils"
# Desktop widgets: conky draws the now-playing + calendar card (via XWayland);
# btop is the per-core system-monitor panel. eww is AUR-only, so conky is the
# official-repo substitute for the card.
WIDGETS="conky btop"
# Super+D opens fuzzel. The Espresso capture viewer uses TShark on saved files.
APPS="fuzzel pcmanfm firefox wireshark-cli tor privoxy openvpn i2pd"
# Quantum Unlock entrance: greetd (login daemon) + cage (kiosk wlroots compositor
# that hosts the greeter) + greetd-regreet (GTK4 themed greeter, official repo) +
# argon2 (the memory-hard KDF the "Quantum Unlock" derives its verifier with).
# ALL official repos — no AUR. greetd replaces the old root autologin.
LOGIN="greetd cage greetd-regreet argon2"
# Networking: NetworkManager drives both wired (VirtualBox NAT DHCP works on
# first boot) and WiFi (for the old-laptop/backwards-compat target), writes DNS
# so cafe-redpack and Tor can reach the internet, and gives nmtui/nmcli in the
# terminal. Enabled in 11-configure.sh.
NET="networkmanager"
# NOTE: the C/C++/ASM toolchain (gcc/nasm/gdb/make/binutils) lives in the Core
# and Espresso/pentest editions, not this lean retail desktop.
PKGS="$BASE $TERMS $EDITORS $THEMES $AUDIO $WIDGETS $APPS $NET $LOGIN"

log "pacstrap -> $GUI_ROOT"
mkdir -p "$GUI_ROOT"
# shellcheck disable=SC2086
pacstrap -c "$GUI_ROOT" $PKGS

log "GUI rootfs ready: $GUI_ROOT ($(du -sh "$GUI_ROOT" 2>/dev/null | cut -f1))"
log "next: scripts/gui/11-configure.sh"
