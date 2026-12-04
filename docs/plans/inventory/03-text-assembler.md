# 03 - One Bounded Text Assembler

## Goal
Text sent in pieces is put back together by one bounded assembler in Core (size limit, piece limit, timeout per sender), used by every sender (R001). Team sync (12) uses the same assembler.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Two assemblers today: Core joinText and ProfileShare.lua, each with its own limits and timers.

## Boxes
- [ ] **03.1** (agent) One assembler in Core with tests for limits, timeouts, out-of-order and repeated pieces; ProfileShare uses it; its own assembler removed.
- [ ] **03.2** (product-owner) In game: send a profile to a team member; the popup and undo work as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
