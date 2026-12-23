# 08 - The Big Styling Pass

## Goal
One pass over the look of every HaploBox frame, at the end, as the owner asked on 2026-12-05.

## Integration analysis
- **Existing:** all colours, fonts and borders come from Style.lua, Widgets.lua and Skins.lua, so the pass changes the shared source first and single frames only where needed.
- **Already done 2026-12-17 and 2026-12-18:** a first round on settings, follower tiles, guide rows, meters, scroll arrows, unit frame edges and the map button (roadmap change log). 08.1 starts from what that left.

## Boxes
- [x] **08.1** (agent) A list of every HaploBox frame with what is uneven today, for the owner to mark.
- [ ] **08.2** (product-owner) Mark in styling-list.md what to change; add screenshots of what you like.
- [ ] **08.3** (agent) Build it, shared style first.
- [ ] **08.4** (product-owner) Check on the main window and on a small follower window.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 08.1. The list is in styling-list.md, read from the code, not from the screen; nothing is restyled.
