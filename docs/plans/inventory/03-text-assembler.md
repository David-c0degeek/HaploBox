# 03 - One Bounded Text Assembler

## Goal
Text sent in pieces is put back together by one bounded assembler in Core (size limit, piece limit, timeout per sender), used by every sender (R001). Team sync (12) uses the same assembler.

## Integration analysis
Recorded before the first box:
- Two assemblers today: Core joinText and ProfileShare.lua, each with its own limits and timers.
- Chosen: one HB.NewAssembler in Core next to SplitText and SendText; ProfileShare's rules (any order, repeats ignored, idle and life drops, a cap) are the default, and `ordered` keeps joinText's rules for W and Y, which carry no id (Codex review). ProfileShare keeps its id rules (bound, newest per sender, seen list): they decide which batch to take, not how pieces join.
- Behaviour change (D003): W and Y texts now also expire and are capped; they had no limit.

## Boxes
- [x] **03.1** (agent) One assembler in Core with tests for limits, timeouts, out-of-order and repeated pieces; ProfileShare uses it; its own assembler removed.
- [ ] **03.2** (product-owner) In game: send a profile to a team member; the popup and undo work as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 03.1 · pinning tests first (5, passed on the old code: ProfileShare first piece last, repeated first piece, idle drop; W restart, W gap), then HB.NewAssembler, Whispers and ProfileShare on it, Core joinText and ProfileShare's loop removed; 5 assembler tests; python tests/run.py green, lint 0.
- 2026-12-04 · slice 2 · 03.1 · review round 1: a single piece for a key that waits on more is ignored (default mode); starting a held key over evicts nothing; both pinned; 759/759, lint 0.
