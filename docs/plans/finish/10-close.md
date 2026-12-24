# 10 - Close

## Goal
The plan ends clean: no leftover, every candidate with an outcome, the gate passed.

## Integration analysis
Uses what exists: the `cleanup-audit` and `captain-hindsight` skills, the touch-point check, the probe-name list of 01.5.

## Boxes
- [ ] **10.1** (agent) Every candidate of report §4 has its outcome and evidence in 02's log; the pattern list (02.17) holds the ones that were fixed. Every owner box is answered or deferred by the owner with a reason, and the menu rows without an answer are recorded as unselected (09.1 closes on that); the risks table is read again.
- [ ] **10.2** (agent) The touch-point check against the current client source; every new touch point has its contract and pin.
- [ ] **10.3** (agent) Whole-repo cleanup audit; every finding fixed, or closed with a reason.
- [ ] **10.4** (agent) docs/code-rules.md lists every shared helper added or removed; README matches what ships.
- [ ] **10.5** (product-owner) Play with every part on: open world, dungeon, in and out of combat; no regression, no blocked action.
- [ ] **10.6** (agent) Lasting decisions and lessons to docs/roadmap.md, with the three menu rows answered "not now" (own nameplates, swing timers, fade rules) as open questions for the owner; the plan row closed.
- [ ] **10.7** (product-owner) Sign off.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-24, status for 10.2, not its close: the UI source clone is at upstream's forever head (2b3f093, "1.60.1 (71619)"), the build the pins were taken from, and the blizzard stage of python tests/run.py passed today. To be run again at the close.
