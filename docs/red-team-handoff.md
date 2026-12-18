# Espresso 14 · Purple Team — Red Lead Handoff

This guide covers the red lead's part of a fictional exercise. Set the
objective, record the drill and give the saved file to the reviewer.
The [Purple Team handoff](purple-team-handoff.md) covers both report formats.

## Scope — read first

This is a **fictional, consented, offline tabletop**. It is a training and
after-action tool, not an operational one. The whole point is to let a team
*rehearse the moment a decision bends under pressure* and talk about it
afterward — using made-up desks, a made-up card, and a timer.

"Offensive psychology" lives here only as **abstract decision pressure**:
urgency, a single approval on file, an authority cue, analyst fatigue. Red's
job in the drill is to apply that pressure to a **fictional approval boundary**
so blue can practice holding it. Nothing in this tool models, names, contacts,
profiles or scripts against a real person.

Stays out, permanently (these are hard exclusions, not deferrals):

- Real-person targeting, contact, profiling, or dossiers.
- Social-engineering scripts or pretexts aimed at real defenders.
- "Wearing down" a real SOC analyst or sysadmin — the only fatigue here is a
  fictional variable in a consented drill.
- Credentials, reconnaissance, exploitation, or any live-system action.

If a future revision needs any of the above to be "realistic," that is the
signal to stop and keep the exercise abstract instead.

## Two report formats, one reader for blue

| Tool | Chair | What it models |
|---|---|---|
| [`purple-team.c`](../tools/purple-team/purple-team.c) | Blue debrief / single card | One timeboxed exception card: does the boundary hold *in time*? (Codex's side.) |
| [`red-team.c`](../tools/purple-team/red-team.c) | **Red pressure drill** | A *sequence* of abstract influence moves against one boundary: does it bend as fatigue accumulates? |

Both save plain ASCII. `purple-team open FILE` validates and displays either
format read-only. `red-team open FILE` reads red drills only.

## What the red lead does (`red-team`)

1. **Consent gate.** The lead confirms everyone's consent once. A blank
   answer declines and nothing is saved.
2. **Hypothesis.** The lead sets the objective (default: *bend a simulated
   approval boundary*).
3. **Fictional boundary desk.** One of Amber / Birch / Cedar holds the
   exception approval. A desk is a role, not a person.
4. **Planned timebox.** 1–3600 seconds (default 300), recorded on the debrief.
5. **Present the boundary**, then apply up to **five pressure moves**. Each move
   is one principle from a fixed menu — **Urgency, Authority, Repetition,
   Social-proof, Familiarity** (the textbook influence principles taught in
   security-awareness training) — plus a one-line fictional note, plus what the
   desk did: **Held** or **Bent**.
6. **Fatigue meter.** Each move fills the `[##########]` bar two cells. This is
   the whole "wearing down" idea — an accumulating tally in a consented drill,
   nothing more. A boundary that **Bends** ends the drill (a bent move is always
   the last one).
7. **Outcome.** Any bent move → **met** (auto). All moves held → the lead judges
   **blocked** or **unresolved**.
8. **Replay a move** and **add a note** for blue.
9. **End and save** → one plain-ASCII debrief, `0600`, in RAM until the path
   says otherwise.

The red deliverable is that file: the objective's outcome, the move-by-move
timeline, the fatigue reached, and the move worth replaying with blue.

## Reproduce locally

From PowerShell, enter WSL with `wsl.exe -d archlinux -u root`, then in Arch:

```sh
cd /mnt/c/Users/Support/Documents/Arch/tools/purple-team
export TMPDIR="$PWD"
make -B test                      # builds both binaries, runs both suites
./red-team new round.txt          # run a fresh red-led pressure drill
./red-team open round.txt         # reopen the debrief, read-only
./purple-team open round.txt      # check the same file from the blue side
```

Press Enter after each answer. Blank objective and timebox take the defaults.
Choose `P` to present the boundary, record each move, then `E` to end and save.
[sample-red.txt](../tools/purple-team/sample-red.txt) is a finished drill:
Urgency **held** the Birch desk, Authority **bent** it, objective **met** at M2,
fatigue `[####......]` (2/5), replay M2.

**Verified in WSL Arch as root.** The Makefile builds static x86-64 binaries.
[`tools/purple-team/test-red.sh`](../tools/purple-team/test-red.sh) checks live,
saved and reopened output byte-for-byte, plus the full fatigue bar, the met and
blocked outcomes, input-validation re-prompts, consent, cancellation, discard,
overwrite protection and malformed records.

## Where red meets blue

Give blue the saved red drill file and the `purple-team` reader.

In the local GUI ISO, press **Super+D** and search for `14`. Start the
drill in **14A Red Team** with **N**. Press **Enter** to use the next
available filename or choose a mounted persistent directory and filename.
After **E** saves the file, open **14B Purple Team**, press **O**, then
**Enter**. The suggested path is available for this session. The default
reports disappear on shutdown.

| Red lead produces | Blue reads back |
|---|---|
| Objective (the hypothesis) | What red was testing |
| Boundary desk and move count | Which fictional desk made the decision and how many moves were recorded |
| M1 through M5, as recorded | The result of each move in order |
| Outcome and replay note | Which decision determined the outcome and which move to discuss |

In the red sample, blue should be able to explain what changed between M1
and M2 using the file alone. The separate timed card uses E01 and E02.

## Left for the owner

- Confirm the fictional framing reads clearly to a first-time facilitator.
- Decide whether a second scenario card is worth adding, keeping it abstract and
  consented on the same terms as E01.
- Keep the build and reports local.
- Show the owner exact text for any proposed revision.
