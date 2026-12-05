# 05 - Class Resource Bars

## Goal
The class resources WoW Forever's classes have beyond the main power bar (00.4 lists them: combo points, druid mana while shapeshifted, others) as bars or pips on the player frame or on their own, placed in unlock mode.

## Integration analysis
To be completed before the first box (seeds from 00):
- The kit (01) bar builder; the player frame (02).

## Boxes
- [ ] **05.1** (agent) Combo points (rogue; druid in cat form; read from the target, `COMBO_TARGET_CHANGED`) and druid mana while shapeshifted (`UnitPower("player", Enum.PowerType.Mana)`), secret-safe; any other class need the owner's team shows is a new box.
- [ ] **05.2** (agent) Options and unlock placement; switchable.
- [ ] **05.3** (product-owner) In game on a rogue or druid (and each class 00 names): the resource matches the game's.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
