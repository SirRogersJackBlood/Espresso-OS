---
title: GUI (Hyprland)
sidebar_position: 3
---

# GUI

A slim **Hyprland** (Wayland) desktop with the ASCII-Magic coffee aesthetic — CRT glow, monospace everywhere, ASCII wallpapers.

A three-level fallback keeps it usable on any machine:

1. **Hyprland** — full effects, when a GPU driver is present.
2. **Software-rendered Wayland** (sway/labwc) — same look, no GPU needed.
3. **TTY** — the Core shell.

The GUI is a separate layer; it never adds weight to Core or Espresso OS.
