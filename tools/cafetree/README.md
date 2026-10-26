# cafetree

A coffee-themed directory tree for Café OS. Static, dependency-free C.
Shipped as `tree` (BusyBox has none). GPL-2.0.

```sh
tree [-a] [-d] [-n] [--ascii] [-L N] [path]
  -a       include dotfiles
  -d       directories only
  -n       no color
  --ascii  ASCII branches (dumb terminals)
  -L N     max depth
```

Amber frame + `▸` dirs + `•` files; `--ascii` for terminals without the
box/arrow glyphs.
