# 16 - Faster Loot

## Goal
Looting takes every item at once without the loot window delay (Faster Loot's feature). Switchable. Own code (FasterLoot is AGPL): on LOOT_READY, when auto loot applies (autoLootDefault versus the modifier), take every slot in reverse with a short throttle; bind-on-pickup prompts stay the game's.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- FasterLoot per its licence (00.1).

## Boxes
- [ ] **16.1** (agent) Feature with tests.
- [ ] **16.2** (product-owner) In game: loot is fast; full bags and bind-on-pickup prompts still work; switch Faster Loot and Leatrix Plus "faster auto loot" off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
