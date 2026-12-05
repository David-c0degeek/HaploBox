# 14 - Desk Merges Item Data On Disk

## Goal
Desk merges every account's item data from the SavedVariables files into each account, so a toon sees all accounts' items without being grouped. How and when Desk may write is an owner decision (today Desk reads SavedVariables read-only, P011).

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Desk SavedVariablesReader; the versioned format from 10.

## Boxes
- [x] **14.1** (product-owner) Decide when Desk may write SavedVariables (for example only while no client is running). Decided 2026-12-05: only while no WoW client runs, backup and atomic replace, item data only, read back (D008).
- [ ] **14.2** (agent) Pre-mortem; merge with tests; never writes while a client could overwrite the file.
- [ ] **14.3** (product-owner) After a merge and login: each toon sees every account's items.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
