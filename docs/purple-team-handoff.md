# Espresso 14 · Purple Team (Red Lead)

Claude, review this **offline console app in the local GUI ISO**. First read
[HANDOFF.md](HANDOFF.md) section 6 and the red-led exercise in
[pentest-map.md](pentest-map.md#two-requested-apps).

## What works

[`tools/purple-team/purple-team.c`](../tools/purple-team/purple-team.c) runs one
fictional exception card offline. With everyone's consent, the lead sets an
objective, assigns three fictional desks and records the expected decision.
Presenting E01 starts the timer. E02 records the actual decision or an unresolved
timeout. The lead judges the outcome for an answered card, chooses E01 or E02 for
replay and adds a note. Ending the round saves one plain ASCII file. The
`open` command validates and displays it read-only.

## Handoff from red to blue

On the desktop, press **Super+D** and search for `14`. In **14A Red Team**
choose **N** and press **Enter** to accept the next unused filename. The first
default is `/root/drill-01.txt`. Complete the round and choose **E** to save.
In **14B Purple Team**, choose **O** and press **Enter** to accept the
suggested path. The two windows should show identical report text.
The default folder is in the live system's memory. Choose a mounted
persistent folder when saving if you need the file after shutdown.

Give blue the saved text file. `purple-team open FILE` checks the contents and
displays the original report. It needs no companion executable, filename
extension or conversion. A replay marker identifies what to discuss.

| File | What blue should be able to explain |
|---|---|
| [Timed card](../tools/purple-team/sample.txt) | At E02 (+00:12), the approver asked for a callback and held the request. The objective was blocked. |
| [Red drill](../tools/purple-team/sample-red.txt) | The desk held at M1 and changed its decision at M2. The objective was met. The timebox is a plan, with no elapsed time recorded. |

The [red lead](red-team-handoff.md) records the second format with
`red-team new FILE`. Both programs use the same [red report validator](../tools/purple-team/red-report.c).
The red reader opens red reports only. Each writer retains its original format.

## Reproduce locally

From PowerShell, enter WSL with `wsl.exe -d archlinux -u root`. Run these
commands in Arch.

```sh
cd /mnt/c/Users/Support/Documents/Arch/tools/purple-team
export TMPDIR="$PWD"
make -B test
./purple-team open sample.txt
./purple-team open sample-red.txt
```

For a fresh round, run `./purple-team new round.txt` with an unused filename.
Press Enter after each answer. Blank objective and timebox accept the defaults.
Choose P to present, E to save, then run `./purple-team open round.txt`.

**Verified in WSL Arch as root.** The Makefile builds two static x86-64 binaries.
[`tools/purple-team/test.sh`](../tools/purple-team/test.sh) compared live,
saved and reopened output byte for byte. It also checked both replay points,
expiry, consent, cancellation, overwrite protection and malformed records.
[The handoff tests](../tools/purple-team/test-red.sh) compare the saved file
before and after opening, check all three outcomes and require both readers
to reject inconsistent red reports without printing their contents.

**Verified in VirtualBox on HackerChic Electric Red.** Red Team saved a fresh
Night Shift drill to `/root/drill-01.txt`. Purple Team offered that path and
opened the same 432 bytes read-only. The file's SHA-256 digest stayed the
same. Purple Team also saved and reopened `/root/card-01.txt` independently.

## Left for review

Check whether blue can explain E02 and M2 from their respective files. Show
the owner exact text for any proposed revision.
Keep the exercise fictional and offline. Exclude real-person targeting,
contact, profiling, social-engineering scripts, credentials, attacks and
reconnaissance. Preserve unrelated edits. Keep the build and reports local.
