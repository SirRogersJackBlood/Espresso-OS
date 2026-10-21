# redtail — RedTail-X 4+2 erasure coding (C port for Core)

C port of RedTail-X from [Mik3XC/DarkRock](https://github.com/Mik3XC/DarkRock)
(`src/storage.rs`). GPL-2.0-only. No dependencies, static binary.

```sh
make            # build static ./redtail
make test       # round-trip + every 2-share loss/corruption combination
redtail encode pack.sqfs pack.rtx/     # -> manifest + shard.0..5
redtail verify pack.rtx/               # check, report bad/missing shares
redtail decode pack.rtx/ pack.sqfs     # rebuild from any 4 good shares
```

Format: 1 MiB stripes (4 x 256 KiB data + 2 parity); final stripe of t bytes
uses six shares of ceil(t/4) bytes (no zero padding stored). GF(2^8) poly
0x11D, systematic Vandermonde matrix. SHA-256 per stripe, per shard, and for
the whole file; bad shares are discarded before reconstruction.

## Slim binary manifest
Binary, little-endian. Per-stripe length is derived (all stripes are
STRIPE_SIZE but the last), not stored. Each stripe/shard hash is left-
truncated to 8 bytes (enough to pin the bad shard); the full 32-byte file
hash still guarantees end-to-end integrity. ~8x smaller than hex text:
a 183 MB pack's manifest is ~9.8 KB, not ~81 KB.
