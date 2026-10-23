---
title: First boot tour
sidebar_position: 3
---

# First boot tour

On boot you'll see:

1. An amber **coffee splash** and the **café OS** wordmark.
2. A compact cup banner and a bash prompt:

```
root@cafe /root »
```

You're now in a full **bash** shell. `/bin/sh` is BusyBox `ash` for fast scripting. The whole system runs from RAM — nothing is written to disk unless you install.

Try:

```bash
uname -a      # kernel version
free -m       # memory use (tiny!)
ls /bin | wc -l
```
