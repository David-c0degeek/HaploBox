# 12 - Team Item Sync

## Goal
Item data reaches the team: digests, requests and chunks go only to accepted team peers who are grouped now, as addon whispers, checked at send and at receive. Each account is authoritative for its own characters; the own account's alts come from the local data. Follows S-3 (no sends in blackout).

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Group helpers (02), assembler (03), Core comms.

## Boxes
- [ ] **12.1** (agent) Sync with tests, including an outsider in a mixed party who receives nothing.
- [ ] **12.2** (product-owner) Five toons grouped: each sees the others' items after a change.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
