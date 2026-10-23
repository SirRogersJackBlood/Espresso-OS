---
title: RedSquash & redtail
sidebar_position: 2
---

# RedSquash & redtail

**RedSquash** is Café OS's pack format: data is compressed to **SquashFS (xz)**, then erasure-coded with **RedTail-X 4+2** into six shares. Any **two** shares can be lost or corrupted and the pack still rebuilds byte-for-byte.

```
dir ──mksquashfs xz──▶ image.sqfs ──redtail encode──▶ 6 shares + manifest
                                   ◀──redtail decode──  (needs any 4 of 6)
```

## redtail

A small, dependency-free C tool (GPL-2.0):

```bash
redtail encode image.sqfs out.rsq/   # → manifest + shard.0..5
redtail verify out.rsq/              # check shares
redtail decode out.rsq/ image.sqfs   # rebuild from any 4 good shares
```

- **Stripes:** 1 MiB (4×256 KiB data + 2 parity)
- **Tail:** the final partial stripe stores six shares of `ceil(t/4)` bytes — no zero padding
- **Manifest:** slim binary; per-stripe length is derived, hashes left-truncated, full file hash kept for end-to-end integrity
