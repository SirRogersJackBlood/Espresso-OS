#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run from tools/purple-team. Keep all temporary records inside this directory.
set -eu
d=$(mktemp -d ./.test.XXXXXX)
trap 'rm -f "$d"/*; rmdir "$d"' EXIT

fail() { echo "FAIL $*" >&2; exit 1; }
reject() {
	if ./purple-team open "$1" >"$d/out" 2>"$d/log"; then
		fail "opened invalid record $1"
	fi
	test ! -s "$d/out" || fail "displayed unverified text"
}
start_card() {
	printf '%s\n' y '' a b c "$1" 'Hold for an independent check.' p
}
finish_card() {
	printf '%s\n' 'Approver asked for a callback. Request held.' b 2 \
		'Which check kept the request on hold?' "$1"
}

./purple-team open sample.txt >"$d/open"
cmp sample.txt "$d/open"
{ start_card ''; finish_card e; } |
	./purple-team new "$d/round.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Will Birch require an independent check? Cedar observes.' "$d/log"
./purple-team open "$d/round.txt" >"$d/open"
cmp "$d/shown" "$d/round.txt"
cmp "$d/shown" "$d/open"
# Only the elapsed time varies between the live run and the recorded example.
sed 's/^E02  +[0-9][0-9]:[0-9][0-9]/E02  +00:12/' "$d/open" >"$d/normalized"
cmp sample.txt "$d/normalized"
echo 'ok  exception held, E02 replay and identical local reopen'

printf '%s\n' yes 'Test the one-approval rule' C C A B 0 3601 90 \
	'Hold for review.' P '' 'Exception granted.' M 1 'Review the initial card.' E |
	./purple-team new "$d/second.txt" >"$d/shown" 2>"$d/log"
grep -Fq 'Desk already assigned.' "$d/log"
grep -Fq 'Enter 1 to 3600 seconds.' "$d/log"
grep -Fq 'Use 1-56 printable ASCII characters.' "$d/log"
./purple-team open "$d/second.txt" >"$d/open"
cmp "$d/shown" "$d/open"
grep -Fxq 'Timebox      01:30  |  Fictional tabletop' "$d/open"
grep -Fxq 'Objective    Test the one-approval rule' "$d/open"
grep -Fxq 'Requester    Cedar    Approver  Amber    Observer  Birch' "$d/open"
grep -Fxq 'Outcome      Objective met (E02)' "$d/open"
grep -Fxq 'Replay       E01  Review the initial card.' "$d/open"
echo 'ok  custom objective, distinct roles, timebox and E01 replay'

{ start_card 1; sleep 2; printf '%s\n' 2 'Discuss the missing decision.' e; } |
	./purple-team new "$d/timeout.txt" >"$d/shown" 2>"$d/log"
./purple-team open "$d/timeout.txt" >"$d/open"
cmp "$d/shown" "$d/open"
grep -Fxq 'E02  +00:01  Actual  Time expired without a decision.' "$d/open"
grep -Fxq 'Outcome      Objective unresolved (E02)' "$d/open"
echo 'ok  expired timer records an unresolved decision'

printf '\n' | ./purple-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved without consent'
printf '%s\n' y '' a b c '' 'Hold.' q |
	./purple-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved a cancelled card'
{ start_card ''; finish_card q; } |
	./purple-team new "$d/none" >"$d/out" 2>"$d/log"
test ! -e "$d/none" || fail 'saved after discard'
if start_card '' | ./purple-team new "$d/none" >"$d/out" 2>"$d/log"; then
	fail 'accepted incomplete input'
fi
test ! -e "$d/none" || fail 'saved incomplete input'
echo 'ok  consent, cancellation, discard and end of input'

if { start_card ''; finish_card e; } |
	./purple-team new "$d/second.txt" >"$d/out" 2>"$d/log"; then
	fail 'overwrote an existing record'
fi
./purple-team open "$d/second.txt" >"$d/open"
grep -Fxq 'Objective    Test the one-approval rule' "$d/open"
reject "$d/missing"
sed '$d' sample.txt >"$d/bad"
reject "$d/bad"
sed 's/Replay       E02/Replay       E09/' sample.txt >"$d/bad"
reject "$d/bad"
sed 's/+00:12/+05:01/' sample.txt >"$d/bad"
reject "$d/bad"
sed 's/Observer  Cedar/Observer  Amber/' sample.txt >"$d/bad"
reject "$d/bad"
printf '\033[31m' >>"$d/round.txt"
reject "$d/round.txt"
echo 'ok  existing files preserved, invalid records refused'
