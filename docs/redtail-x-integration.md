# RedTail-X integration (exploration)

RedTail-X = 4+2 Reed-Solomon with variable-length final shares (no zero-pad
on the tail stripe). Source: github.com/michaelcohee/DarkRock (`src/storage.rs`).

## Division of labor
- **SquashFS** = compression + mountable filesystem (what's inside a pack)
- **RedTail-X** = durability (how a pack is stored: 6 shares, any 4 rebuild it)

## Why it fits this OS
- Mission 1 (old machines): old CDs/USB sticks suffer bit rot; shares survive it.
- Packs are split into many small per-driver-family files → RedTail-X's
  tail-padding savings matter most exactly there.
- Shares can live on different media (ISO, USB, persistence partition, mirror).

## Stages
1. **CLI**: `redtail encode <file> <outdir>` / `decode <outdir> <file>` /
   `verify` / `repair`; manifest on disk (repo currently keeps it in memory).
   Static musl build → runs on Core.
2. **Build-time**: pack builder emits `net/*.sqfs` → RedTail-X shares on ISO.
3. **Boot-time (simple)**: decode wanted pack into tmpfs → mount (costs RAM).
4. **Boot-time (universal)**: RedTail-X as a block device via **ublk**
   (Linux userspace block driver) → mount any filesystem directly from shares,
   decoding only the blocks read. Works for packs, persistence, anything.
5. **Persistence**: encrypted (LUKS) persistence on top of a RedTail-X device.

## Prerequisites in DarkRock
- [ ] License (needed to ship in an ISO)
- [ ] CLI binary + on-disk manifest format (versioned, checksummed)
- [ ] Per-share checksums (detect *which* shares are bad before decoding)
