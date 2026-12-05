# 03 - Cast Bars

## Goal
Cast and channel bars for the player, target and focus in the HaploBox look, placed in unlock mode; Blizzard's player cast bar hidden while on.

## Integration analysis
To be completed before the first box (seeds from 00):
- Indicators.lua's slim row cast bar (reuse its cast reading); the kit (01).

## Boxes
- [ ] **03.1** (agent) One cast bar builder (cast, channel, interrupt, not-interruptible shield, spell name and time), shared with the row cast bar.
- [ ] **03.2** (agent) Player, target and focus cast bars; Blizzard's player cast bar hidden while on; options and unlock placement.
- [ ] **03.3** (product-owner) In game: casts, channels and interrupts show on all three bars; Blizzard's cast bar is gone while on.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
