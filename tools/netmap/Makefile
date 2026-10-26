# SPDX-License-Identifier: GPL-2.0-only
CC      ?= cc
CFLAGS  ?= -O2 -Wall -Wextra -std=c99 -D_POSIX_C_SOURCE=200809L
LDFLAGS ?= -static -s
netmap: netmap.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)
clean:
	rm -f netmap
.PHONY: clean
