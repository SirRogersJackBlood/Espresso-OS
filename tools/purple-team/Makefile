# SPDX-License-Identifier: GPL-2.0-only
CC      ?= cc
CFLAGS  ?= -O2 -Wall -Wextra -std=c99 -D_POSIX_C_SOURCE=200809L
LDFLAGS ?= -static -s

all: purple-team red-team

purple-team red-team: %: %.c red-report.c reports.h
	$(CC) $(CFLAGS) -o $@ $< red-report.c $(LDFLAGS)

test: purple-team red-team
	sh ./test.sh
	sh ./test-red.sh

clean:
	rm -f purple-team red-team

.PHONY: all test clean
