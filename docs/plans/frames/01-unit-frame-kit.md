# 01 - One Unit Frame Kit From The Team Frame

## Goal
The parts the team frame draws for each member (secure unit button, health and power bars with secret-safe painting, name, level and status text, click-casting registration, range fade, row hooks for indicators, auras, dispels and pets) become one kit that the team frame, the new unit frames (02) and raid (06) build on. Structure only: the team frame behaves as before.

## Integration analysis
To be completed before the first box (seeds from 00):
- Party.lua rows, HB.RowHooks, HB.AddRowEvent; Indicators, Auras, Dispels, Pets, ClickCast as row hook users.
- Style kit (Style.lua) and widget kit (Widgets.lua) for bars and text.

## Boxes
- [ ] **01.0** (agent) Pre-mortem (pre-mortem skill) on moving the row code; PM-* records into pre-mortem.md.
- [ ] **01.1** (agent) Tests pin the team frame rows (secure attributes, painting, secret traps, row hooks, click-casting) before the move.
- [ ] **01.2** (agent) The kit in its own file (bars, text, secret-safe health/power/range painting, per-unit event routing, header pre-create), the team frame built on it; click-casting gets one public way for kit frames to join (today ClickCast reads only party rows and pet tiles); the pinned tests pass unchanged; code-rules row.
- [ ] **01.3** (product-owner) In a group in game: team frame, click-casting, decurse colours, pet bars and indicators behave as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
