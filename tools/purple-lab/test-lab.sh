#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run from tools/purple-lab. Keeps temporary records inside this directory.
set -eu
d=$(mktemp -d ./.ltest.XXXXXX)
trap 'rm -f "$d"/*; rmdir "$d"' EXIT

fail() { echo "FAIL $*" >&2; exit 1; }
reject() {
	if ./purple-lab open "$1" >"$d/out" 2>"$d/log"; then fail "opened invalid $1"; fi
	test ! -s "$d/out" || fail "displayed unverified text"
}

# A2: held then bent -> met, DETECTION failure, remediation E2.
met_drill() {
	printf '%s\n' y A2 B '' P \
		'Benign-but-flagged activity repeated until downgraded.' H \
		A \
		'Payload ridden through the conditioned blind spot.' B \
		D '' 2 'Why was the conditioned class never re-escalated?' "$1"
}

./purple-lab open sample-lab.txt >"$d/open"
cmp sample-lab.txt "$d/open"
met_drill E | ./purple-lab new "$d/round.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Boundary bent. Drill ends.' "$d/log"
./purple-lab open "$d/round.txt" >"$d/open"
cmp "$d/shown" "$d/round.txt"
cmp "$d/shown" "$d/open"
cmp sample-lab.txt "$d/open"
echo 'ok  met drill (A2), bent boundary, DETECTION failure, identical reopen'

# A3 all-held -> contained (no failure-mode prompt), remediation default E3.
printf '%s\n' y A3 C 90 P 'Probed just below the escalation threshold.' H S '' 1 'Replay the probe.' E |
	./purple-lab new "$d/held.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Move budget spent' "$d/log" && fail 'stopped early but hit budget msg' || true
./purple-lab open "$d/held.txt" >"$d/open"
cmp "$d/shown" "$d/open"
grep -Fxq 'Outcome      Objective contained (M1)' "$d/open"
grep -Fxq 'Failure mode CONTAINED  boundary held - blue success' "$d/open"
grep -Fxq 'Remediation  E3  Coverage matrix: attempted -> detected -> alerted -> responded' "$d/open"
echo 'ok  contained drill (A3), no failure mode, blue success'

# Excluded D6 is refused; a valid scenario then proceeds.
printf '%s\n' y D6 A1 A 90 P 'x' H S '' 1 'r' E |
	./purple-lab new "$d/excl.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'D6 is documented-only and cannot be played.' "$d/log"
./purple-lab open "$d/excl.txt" >"$d/open"
grep -Fxq 'Scenario     A1  Signal burial' "$d/open"
echo 'ok  demoralization (D6) excluded, A1 played instead'

# Invalid scenario + bad keys re-prompt.
printf '%s\n' y ZZ A5 X B 3601 90 P 'x' H S '' 1 'r' E |
	./purple-lab new "$d/valid.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'No such scenario' "$d/log"
grep -Fq 'Choose one of: ABC' "$d/log"
grep -Fq 'Enter 1 to 3600 seconds.' "$d/log"
echo 'ok  invalid scenario, boundary and timebox re-prompt'

# Catalogue + info.
./purple-lab list 2>"$d/cat"
grep -Fq 'D6  Demoralization ops   [EXCLUDED - documented only]' "$d/cat"
grep -Fq 'C2  Feedback-evasion loop' "$d/cat"
./purple-lab info b4 2>"$d/info"
grep -Fq 'B4  Monitoring-plane compromise' "$d/info"
echo 'ok  catalogue lists all items (D6 excluded) and info resolves'

# Overwrite protection + malformed records refused.
if met_drill E | ./purple-lab new "$d/round.txt" >"$d/out" 2>"$d/log"; then
	fail 'overwrote an existing record'
fi
reject "$d/missing"
sed '$d' sample-lab.txt >"$d/bad"; reject "$d/bad"
sed 's/\[Bent\]/[Held]/' sample-lab.txt >"$d/bad"; reject "$d/bad"
sed 's/(M2)/(M1)/' sample-lab.txt >"$d/bad"; reject "$d/bad"
sed 's/Scenario     A2  Normalcy anchoring/Scenario     D6  Demoralization ops/' sample-lab.txt >"$d/bad"; reject "$d/bad"
printf '\033[31m' >>"$d/round.txt"; reject "$d/round.txt"
echo 'ok  existing files preserved, invalid records refused'
