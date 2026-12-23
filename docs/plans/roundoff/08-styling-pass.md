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
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 08.1. The list is in styling-list.md, read from the code, not from the screen; nothing is restyled.
- 2026-12-23, slice 2: the owner moved the styling pass to the Finish plan (Roundoff D006, Finish D007). 08.2 to 08.4 are worked there; this subject is closed as moved.
