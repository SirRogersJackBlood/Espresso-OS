# SPDX-License-Identifier: GPL-2.0-only
CXX      ?= g++
CXXFLAGS ?= -O2 -Wall -Wextra -std=c++17
LDFLAGS  ?= -static -s

purple-lab: purple-lab.cpp
	$(CXX) $(CXXFLAGS) -o $@ $< $(LDFLAGS)

test: purple-lab
	sh ./test-lab.sh

clean:
	rm -f purple-lab

.PHONY: test clean
