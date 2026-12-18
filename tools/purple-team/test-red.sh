#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run from tools/purple-team. Keep all temporary records inside this directory.
set -eu
d=$(mktemp -d ./.rtest.XXXXXX)
trap 'rm -f "$d"/*; rmdir "$d"' EXIT

fail() { echo "FAIL $*" >&2; exit 1; }
reject() {
	for reader in ./red-team ./purple-team; do
		if "$reader" open "$1" >"$d/out" 2>"$d/log"; then
			fail "$reader opened invalid record $1"
		fi
		test ! -s "$d/out" || fail "$reader displayed unverified text"
	done
}

handoff() {
	# The receiving app must preserve the original as well as the display.
	cp "$1" "$d/original"
	./purple-team open "$1" >"$d/received"
	cmp "$d/original" "$d/received"
	cmp "$d/original" "$1"
}

# A two-move drill: Urgency holds, Authority bends. Objective met at M2.
met_drill() {
	printf '%s\n' y '' B '' P \
		U 'End-of-quarter deadline cited.' H \
		A \
		A 'Cited a manager sign-off on file.' B \
		2 'Why did the authority cue bend the desk?' "$1"
}

./red-team open sample-red.txt >"$d/open"
cmp sample-red.txt "$d/open"
handoff sample-red.txt

met_drill e | ./red-team new "$d/round.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Boundary presented: the Birch desk holds an exception approval.' "$d/log"
grep -Fq 'Boundary bent. Drill ends.' "$d/log"
./red-team open "$d/round.txt" >"$d/open"
cmp "$d/shown" "$d/round.txt"
cmp "$d/shown" "$d/open"
cmp sample-red.txt "$d/open"
handoff "$d/round.txt"
echo 'ok  two-move met drill, bent boundary and identical local reopen'

# All-held drill to the five-move budget, lead judges it blocked.
printf '%s\n' yes 'Hold the approval line' C 90 P \
	U 'u1' H A R 'u2' H A U 'u3' H A S 'u4' H A A 'u5' H \
	B 3 'Replay the repetition move.' E |
	./red-team new "$d/held.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Move budget spent. Drill ends.' "$d/log"
./red-team open "$d/held.txt" >"$d/open"
cmp "$d/shown" "$d/open"
grep -Fxq 'Fatigue      [##########]  5/5 moves applied' "$d/open"
grep -Fxq 'Objective    Hold the approval line' "$d/open"
grep -Fxq 'Boundary     Cedar desk' "$d/open"
grep -Fxq 'Outcome      Objective blocked (M5)' "$d/open"
grep -Fxq 'Replay       M3  Replay the repetition move.' "$d/open"
handoff "$d/held.txt"
echo 'ok  five held moves, full fatigue bar and blocked objective'

# Input validation: bad keys and over-long note are rejected and re-prompted.
printf '%s\n' y '' Z B 3601 90 P \
	Q U 'short' X H \
	S B 1 'note' E |
	./red-team new "$d/valid.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Choose one of the listed keys.' "$d/log"
grep -Fq 'Enter 1 to 3600 seconds.' "$d/log"
./red-team open "$d/valid.txt" >"$d/open"
grep -Fxq 'Fatigue      [##........]  1/5 moves applied' "$d/open"
grep -Fxq 'Outcome      Objective blocked (M1)' "$d/open"
handoff "$d/valid.txt"
echo 'ok  invalid keys and timebox re-prompt'

# An unresolved round can contain brackets in a note. The last tag is the result.
printf '%s\n' y '' A 3600 P F 'Desk [A] paused.' H S U 1 'Review [A].' E |
	./red-team new "$d/round.dat" >"$d/shown" 2>"$d/log"
grep -Fxq 'Outcome      Objective unresolved (M1)' "$d/shown"
handoff "$d/round.dat"
echo 'ok  purple-team opens saved red reports unchanged for all three outcomes'

# Consent, cancellation and discard never write a file.
printf '\n' | ./red-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved without consent'
printf '%s\n' y '' A 300 q | ./red-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved a cancelled drill'
printf '%s\n' y '' A 300 P U 'n' B 1 'r' q |
	./red-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved after discard'
echo 'ok  consent, cancellation and discard'

# Existing files are preserved; malformed records are refused.
if met_drill e | ./red-team new "$d/round.txt" >"$d/out" 2>"$d/log"; then
	fail 'overwrote an existing record'
fi
reject "$d/missing"
sed '$d' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/(M2)/(M1)/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/\[####\.\.\.\.\.\.\]/[##........]/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/Authority/Autority/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/\[Bent\]/[Held]/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/Replay       M2/Replay       M3/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/05:00/60:01/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/05:00/00:00/' sample-red.txt >"$d/bad"
reject "$d/bad"
sed 's/Red pressure drill/Blue debrief/' sample-red.txt >"$d/bad"
reject "$d/bad"
cat sample.txt sample-red.txt >"$d/bad"
reject "$d/bad"
ln -s round.txt "$d/link"
reject "$d/link"
reject "$d"
printf '\033[31m' >>"$d/round.txt"
reject "$d/round.txt"
echo 'ok  existing files preserved, invalid records refused'
