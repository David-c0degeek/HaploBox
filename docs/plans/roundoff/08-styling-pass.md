# 08 - The Big Styling Pass

## Goal
One pass over the look of every HaploBox frame, at the end, as the owner asked on 2026-12-05.

## Integration analysis
- **Existing:** all colours, fonts and borders come from Style.lua, Widgets.lua and Skins.lua, so the pass changes the shared source first and single frames only where needed.
- **Already done 2026-12-17 and 2026-12-18:** a first round on settings, follower tiles, guide rows, meters, scroll arrows, unit frame edges and the map button (roadmap change log). 08.1 starts from what that left.

## Boxes
- [x] **08.1** (agent) A list of every HaploBox frame with what is uneven today, for the owner to mark.
- [x] **08.2** (product-owner) Mark in styling-list.md what to change; add screenshots of what you like. Answered 2026-12-23 and moved: Finish 07.1.
- [x] **08.3** (agent) Build it, shared style first. Moved 2026-12-23: Finish 06.2, 06.4, 07.2 to 07.6, 08.1, 08.4.
- [x] **08.4** (product-owner) Check on the main window and on a small follower window. Moved 2026-12-23: Finish 11.1 and 11.3.

## Hindsight checkpoint
- [x] Sweep of the touched files: dead code, duplicates, stale comments
- [x] Captain Hindsight review recorded, verdict `CLOSE`

### Captain Hindsight, 2026-12-23
- **Target:** 08.1, the list (styling-list.md). 08.2 to 08.4 are not reviewed here: they moved to the Finish plan and close there (its subjects 06 to 08 and 11).
- **Sweep:** this subject made one file, styling-list.md, and changed no code. The list is still in use: the Finish plan's subject 07 wrote its mapping (section D) and every row's outcome into it.
- **Keep:** one list of every frame, in two parts (differences that run through many frames, then frame by frame), let the owner answer part A in one sitting, and nine rules then covered most rows of part B. Every row of part B now has its outcome in the Mark column.
- **Fix before closing:** none open. One row was wrong and was corrected when it was worked (Finish 07.5): B3 gave the pet tiles' fixed text size as the raid tiles'.
- **Record:** a lesson, added to this plan's lessons.md: a list read from the code and not from the screen can name the wrong frame for a line of code; each row is checked against the code again when it is worked, before anything is built from it.
- **Risk:** the list was never checked on the screen as a whole; the owner's look in the Finish plan (11.1) is that check.
- **Verification:** records only. The rows built from the list were verified in the Finish plan's subject 07 (tests and full runs in its log).
- **Verdict:** CLOSE.

## Progress log
- 2026-12-23, slice 1: 08.1. The list is in styling-list.md, read from the code, not from the screen; nothing is restyled.
- 2026-12-23, slice 2: the owner moved the styling pass to the Finish plan (Roundoff D006, Finish D007). 08.2 to 08.4 are worked there; this subject is closed as moved.
- 2026-12-23, slice 3: hindsight checkpoint: sweep and review recorded, CLOSE.
