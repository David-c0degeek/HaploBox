# 06 - The Team Frame In Raids

## Goal
The team frame shows raid groups up to 40 with the same look, row hooks and click-casting, on a secure group header; layout (groups as columns or rows, size) per profile, placed in unlock mode.

## Integration analysis
To be completed before the first box (seeds from 00):
- Party.lua (team frame), the kit (01), Dispels (secure header pattern), ClickCast.

## Boxes
- [ ] **06.0** (agent) Pre-mortem on growing the team frame to raid; PM-* records.
- [ ] **06.1** (agent) Raid layout on a secure group header; party layout unchanged.
- [ ] **06.2** (agent) Row hooks, indicators and click-casting on raid rows; a test with 40 stubbed members checks the layout and size (rows per group, frame bounds on screen) and that one update touches only the rows it concerns (bounded work). FPS is checked only live (06.4).
- [ ] **06.3** (agent) Options and unlock placement; Blizzard's raid frames hidden while on (00.4 path).
- [ ] **06.4** (product-owner) In a raid in game: rows, click-casting and decurse colours work; no blocked-action message; no frame-rate drop the owner notices with the raid frame on.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
