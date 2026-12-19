#!/bin/sh
# cafe-redpack-menu - graphical two-level picker for the Espresso pentest toolset.
#
# Category (kill-chain phase) -> tool -> launch `cafe-redpack install` in a
# terminal (so the scope prompt and progress are visible). No scrolling a CLI
# dump. Single source of truth: `cafe-redpack raw`
#   id|name|method|summary|pkg|phase|icon
set -eu

FUZZEL="fuzzel --dmenu --no-icons -l 24 -w 60"
TERM="foot --app-id=cafe-pentest -o colors-dark.alpha=0.97 -W 88x30 -T"

raw=$(cafe-redpack raw 2>/dev/null) || { notify-send "cafe-redpack not found" 2>/dev/null; exit 1; }

phases="recon osint exploit cred c2 evasion re collect wordlist lab defense ref"
title_of() {
	case $1 in
	recon)   printf '🔍 Reconnaissance' ;;
	osint)   printf '🕵️ OSINT' ;;
	exploit) printf '💥 Exploitation & Web' ;;
	cred)    printf '🔑 Credential Access' ;;
	c2)      printf '📡 Command & Control' ;;
	evasion) printf '🧅 Evasion & Anonymity' ;;
	re)      printf '🔬 Reverse Engineering & Mobile' ;;
	collect) printf '🛰 Collection & Analysis' ;;
	wordlist) printf '📜 Wordlists & Payloads' ;;
	lab)     printf '🧪 Labs & Practice' ;;
	defense) printf '🛡 Purple / Defense' ;;
	ref)     printf '📚 Reference' ;;
	esac
}

# --- level 1: categories (skip empty) ---
menu1=""
for p in $phases; do
	n=$(printf '%s\n' "$raw" | awk -F'|' -v ph="$p" '$6==ph{c++} END{print c+0}')
	[ "$n" -gt 0 ] || continue
	menu1="${menu1}$(title_of "$p")  ($n)
"
done
sel1=$(printf '%s' "$menu1" | $FUZZEL -p 'Pentest - category > ') || exit 0
[ -n "$sel1" ] || exit 0

phase=""
for p in $phases; do
	case "$sel1" in "$(title_of "$p")"*) phase=$p; break ;; esac
done
[ -n "$phase" ] || exit 0

# --- level 2: tools in that phase ---
menu2=$(printf '%s\n' "$raw" | awk -F'|' -v ph="$phase" \
	'$6==ph{printf "%s  %s  -  %s\n", $7, $2, $4}')
sel2=$(printf '%s\n' "$menu2" | $FUZZEL -p "$(title_of "$phase") - tool > ") || exit 0
[ -n "$sel2" ] || exit 0

# tool name = 2nd whitespace field (icon is 1st)
name=$(printf '%s' "$sel2" | awk '{print $2}')
[ -n "$name" ] || exit 0

# --- launch the install in a terminal (prompts + output visible) ---
exec $TERM "Install $name" -e sh -c \
	"cafe-redpack install '$name'; echo; printf '[press enter to close] '; read _x"
