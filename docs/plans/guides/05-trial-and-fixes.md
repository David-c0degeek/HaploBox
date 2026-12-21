# 05 - Owner Trials And Fixes

## Goal
The generated guides played by the owner's team on both factions, and what was wrong fixed in the rules or the fix table.

## Integration analysis
- **Existing code:** the Questing plan's trial boxes 08.7-08.9 (guide) and 12.5 (arrow); the fix table from 02.6.
- **Behaviour to preserve:** those checks stay open until the owner decides at 05.Q (D006).
- **Reuse / extend:** fixes go into the route rules (03) or the fix table (02.6), never into the generated tables (§6.28).
- **Integration point:** the owner's trials on the HaploBox source (01's setting).
- **Fit:** D002, D005, D006. Extras 03.4/03.5 stay their own subject.

## Boxes
- [ ] **05.1** (product-owner) Trial: a zone band on each faction with the team; note each poor step (where, what was wrong).
- [ ] **05.2** (agent) Fixes from the 05.1 notes, as route rules or fix-table rows, with tests.
- [ ] **05.3** (product-owner) The same zones with the fixes; then decide whether Zygor stays.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
