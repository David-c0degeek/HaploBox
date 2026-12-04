# 09 - WindowManager Split

## Goal
WindowManager.cs is split along its seams (RestartReservation, SwapScheduler) with the swaps and restart self-test groups as guards (R4). Behaviour unchanged.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Audit R4: UI-thread-only seams; implementation.md lock table and thread rules must stay true.

## Boxes
- [ ] **09.1** (agent) Pre-mortem run; extraction done; implementation.md updated; desk/test.ps1 green.
- [ ] **09.2** (product-owner) Live swaps and a client restart behave as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
