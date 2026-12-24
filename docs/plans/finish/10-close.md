# 10 - Close

## Goal
The plan ends clean: no leftover, every candidate with an outcome, the gate passed.

## Integration analysis
Uses what exists: the `cleanup-audit` and `captain-hindsight` skills, the touch-point check, the probe-name list of 01.5.

## Boxes
- [ ] **10.1** (agent) Every candidate of report §4 has its outcome and evidence in 02's log; the pattern list (02.17) holds the ones that were fixed. Every owner box is answered or deferred by the owner with a reason, and the menu rows without an answer are recorded as unselected (09.1 closes on that); the risks table is read again.
- [ ] **10.2** (agent) The touch-point check against the current client source; every new touch point has its contract and pin.
- [x] **10.3** (agent) **Done 2026-12-24: the same audit as Roundoff 10.6, docs/reviews/cleanup-audit-2026-12-24.md (F1 to F17 fixed, K1 to K13 closed with reasons; K13 by group, not one by one).** Whole-repo cleanup audit; every finding fixed, or closed with a reason.
- [x] **10.4** (agent) **Done 2026-12-24, by script and stated with its limits. docs/code-rules.md: each of the 285 helper names it gave resolved to a definition in the shipped Lua (288 after the three below were added, each checked against its definition); of the exports added since the plans began (git diff from 3225eef, 32 names), three shared ones were not listed and are now (HB.Kit.PetHappiness, HB.Kit.PetFace, HB.ProfessionGuide.Valid); no removed export is still listed. README: every /hb word it names is a slash word in the code and every slash word in the code is in the README. Not checked by script: the README's prose about each setting, which each unit's own doc check covered when it changed behaviour.** docs/code-rules.md lists every shared helper added or removed; README matches what ships.
- [ ] **10.5** (product-owner) Play with every part on: open world, dungeon, in and out of combat; no regression, no blocked action.
- [ ] **10.6** (agent) Lasting decisions and lessons to docs/roadmap.md, with the three menu rows answered "not now" (own nameplates, swing timers, fade rules) as open questions for the owner; the plan row closed.
- [ ] **10.7** (product-owner) Sign off.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-24, status for 10.2, not its close: the UI source clone is at upstream's forever head (2b3f093, "1.60.1 (71619)"), the build the pins were taken from, and the blizzard stage of python tests/run.py passed today. To be run again at the close.
- 2026-12-24: 10.3 and 10.4 done (see the boxes). The audit also removed the README and code-rules words of what it removed (the question options, two record fields).
