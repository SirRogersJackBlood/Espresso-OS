# Café OS ASCII suite — backlog (Phase 7+ GUI / apps)

Vision for a themed TUI/GUI suite in the amber-coffee Café OS style (and a
darker Espresso OS variant for pentest). Source art: ascii-magic.com.

Legend
- **ART** = art-only; fetch the ASCII, drop into `assets/ascii/`, render in a
  pane. No new binary.
- **BIN** = needs code: a new C/C++ app, or a "mod" = a TUI wrapper/theme over
  an existing tool's output.
- Edition: **Core** (console), **GUI** (Hyprland), **Pentest** (Espresso OS).

## Wallpapers  (ART — reuse coffee-splash pipeline)
| # | Slug | Use |
|---|---|---|
| 1 | cyberpunk-alley | GUI/Espresso OS wallpaper |
| 2 | harbour-neon-skyline | GUI wallpaper |
| 3 | lunar-base | GUI wallpaper |
| 4 | neon-city-rain | GUI wallpaper |
| 5 | retro-synth-sunset | Café OS wallpaper (warm palette) |
| 6 | tokyo-crossing | GUI wallpaper |
| 7 | world-map-pings | Espresso OS / dashboard backdrop |

All ART: a wallpaper loader that picks `assets/ascii/*.txt`, tinted per theme.

## Applications
| # | App (intent) | Slug(s) | Type | Edition | Notes |
|---|---|---|---|---|---|
| 1 | **Onyx Desktop** — P2P Tor chat (own app) | chat-thread | BIN (new) | GUI | Big: Tor transport + chat UI. User's own app. |
| 2 | Calendar | calendar-month, date-range-picker | BIN (new or mod calcurse) | GUI | TUI calendar + range picker. |
| 3 | **Secret App Later** (own) | delivery-route-tracker, calendar-year-heatmap, split-flap-board | BIN (new) | ? | User's own; details TBD. Split-flap is a fun render widget. |
| 4 | Modem Dialer (retro) | dialup-handshake | BIN (new, small) | GUI | Novelty "connecting" animation; could front a real PPP/VPN dial. |
| 5 | Downloader front-end | download-queue | BIN (mod) | Core/GUI | TUI over pacman/wget/curl progress. |
| 6 | Tree app | file-tree | BIN (mod `tree`) | Core | Themed `tree`/file browser. |
| 7 | Mail CLI (Tuta/Proton) | inbox-list | BIN (mod) | GUI | Note: Proton needs Bridge; Tuta has no CLI — likely IMAP TUI (aerc/neomutt) themed. |
| 8 | XML Pastebin Chat | skeleton-loader | BIN (new) | GUI | skeleton-loader = loading-state art. |
| 9 | **nmap mod** (recon viz) | network-topology, mind-map | BIN (mod nmap) | Pentest | Visualize nmap XML as topology/mind-map. Fits the 15–20 tool set. |
| 10 | **Wireshark mod** (capture viz) | tcp-handshake | BIN (mod tshark) | Pentest | TUI over tshark; handshake animation. Fits the tool set. |

## Login / Greeter  (GUI entrance; theming + a greeter binary)
| # | Slug | Type | Notes |
|---|---|---|---|
| 1 | login-form | ART+BIN | The SDDM/greetd theme (user+pass). |
| 2 | otp-code-entry | ART+BIN | Optional 2FA entry. |
| 3 | onboarding-stepper | ART | First-run setup wizard frames. |
| 4a | decode-reveal | ART | "On accept" unlock animation. |
| 4b | neon-sign-flicker | ART | Alt unlock animation. |

Likely greeter: **greetd** + a custom TUI/Wayland greeter themed with these.

## Widgets  (GUI desktop widgets)
| # | Widget | Slug | Type |
|---|---|---|---|
| 1 | Clock / weather | weather-city-widget | BIN (mod) |
| 2 | Quote of the Day | quote-of-the-day | BIN (small) |
| 3 | Daily Poem | unfolding-poem | ART+BIN |

## Build order note
- **Now (Phase 3):** none of these — Core console identity is done.
- **Pentest edition:** the nmap-mod and wireshark-mod count toward the 15–20
  curated tools — pull them in there.
- **GUI (Phase 7):** wallpapers + greeter + widgets first (mostly ART), then
  the bigger own-apps (Onyx, Secret App) as separate projects.
- Each own-app (Onyx, Secret App) is its own repo/binary, likely its own
  session when we build it.
