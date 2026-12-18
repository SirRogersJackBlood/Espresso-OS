# Gemini handoff — universal pentest audio loop (all themes)

Goal: one **seamless background loop** that becomes the Café/Espresso desktop's
audio bed. It feeds two things at once:

1. **cava** — the always-on spectrum visualizer reads this exact clip from a FIFO
   and animates its bars to it, even with no sound hardware.
2. **`cafe-audio on`** — plays the same clip audibly through ALSA.

So the track must look good as *bars* (clear rhythmic/frequency movement) **and**
sound good as *ambience* (loopable, non-fatiguing). One file, four themes.

## The creative prompt (paste into Gemini)

> Create a seamless, loopable instrumental background track for a hacker/pentest
> operating system desktop. Mood: dark, focused, calm-but-alert — "working late
> in the terminal," not aggressive. Dark ambient / downtempo synthwave: a low
> warm analog bass pulse, slow evolving pads, a subtle 4/4 pulse around 80–90 BPM,
> occasional soft bleeps/UI blips and light tape hiss for texture. No vocals, no
> lyrics, no jump scares, no hard drops. It must sit under terminal work without
> demanding attention. Keep the frequency range wide and lively — distinct low
> bass, present mids, and gentle high shimmer — so a spectrum visualizer has
> movement across all bars. Design it to **loop perfectly**: the end must flow
> back into the start with no click, gap, or obvious seam.

**Why "universal" works across all four themes:** the four themes differ only in
*accent color* (espresso amber, hacker-chic blue, hacker-chic red, cypher
cyan/magenta), not mood — all are dark terminal desktops. A neutral dark-ambient
bed suits every one. Keep it emotionally neutral (focused, not "red-alert" and
not "chill lo-fi") so no single theme owns it.

*Optional stretch (only if asked):* four 2–3 s accent stingers (one per theme)
played once on unlock — warmer for espresso, cooler for blue, sharper for red,
glitchy for cypher. Not required for the universal bed.

## Hard technical spec (the pipeline is picky)

The desktop consumes **headerless raw PCM**, not WAV/MP3/FLAC. After Gemini gives
you a normal audio file, convert it:

- **Format:** signed 16-bit little-endian (`s16le`)
- **Sample rate:** 44100 Hz
- **Channels:** 2 (stereo)
- **Container:** none — raw/headerless
- **Length:** ~30 s recommended (12 s today). Each second ≈ 172 KiB raw, so
  30 s ≈ 5 MiB, 60 s ≈ 10 MiB added to the ISO. Keep it short; the image is
  already ~1 GB and "stay lean" is a standing rule.
- **Loudness:** normalize so it's clearly audible but not clipping. Target around
  −14 LUFS / peak ≤ −1 dBFS.
- **Seamless:** trim to a whole number of bars and crossfade the tail into the
  head so the loop has no click.

### Convert with ffmpeg

```sh
# From whatever Gemini exports (e.g. loop.wav / loop.mp3):
ffmpeg -i loop.wav -af loudnorm=I=-14:TP=-1 -ac 2 -ar 44100 -f s16le \
    scripts/gui/assets/cava-demo.raw
```

(If the export isn't already a clean loop, cut it to length and crossfade first,
e.g. `-af "aloop=... , afade=..."`, then run the line above.)

## Drop location & how it ships

- Replace: **`scripts/gui/assets/cava-demo.raw`**
- `scripts/gui/11-configure.sh` already installs it to
  `/usr/share/cafe/cava-demo.raw` and wires both consumers:
  - `cafe-cava-feed` streams it into `/tmp/cafe-cava.fifo` forever (cava bars).
  - `cafe-audio on` loops it through `aplay` (audible).
- No code change needed — just swap the file and rebuild the GUI ISO.

## Acceptance check (after swapping the file)

1. `od`/`soxi`-confirm it's s16le 44100 stereo and the length you intended.
2. Boot the GUI ISO. cava bars should move with clear low/mid/high activity on
   **every** theme (Super+T cycles them).
3. `cafe-audio on` → audible loop with no click at the seam; `cafe-audio off`
   stops it. (Enable VM audio first — see the audio note.)
