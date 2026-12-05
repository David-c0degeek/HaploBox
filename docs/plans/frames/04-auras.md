# 04 - Auras On The Unit Frames

## Goal
Player buffs and debuffs, and target and focus auras, from the game's aura data, secret-safe, with timers, stacks and dispel colours; Blizzard's buff frame hidden while the part is on (if 00 confirms a safe path).

## Integration analysis
To be completed before the first box (seeds from 00):
- Auras.lua and Dispels.lua aura reading and secret handling; the kit (01).

## Boxes
- [ ] **04.1** (agent) One aura icon row builder (size, count, sort, filter: mine, dispellable) on the game-painted aura containers (CustomAuraContainerTemplate, as Dispels uses) so it works in combat; HB.ReadAuras only where Lua needs the data out of combat.
- [ ] **04.2** (agent) Player, target and focus aura rows; player buffs cancel on right-click out of combat only (D005: index written only out of combat, a secure `[combat]` state driver disables the buttons; no insecure write at combat entry); Blizzard's BuffFrame and DebuffFrame hidden while on (D004); options and unlock placement.
- [ ] **04.3** (product-owner) In game: auras, timers and stacks match the game's; right-click cancels a buff out of combat; enter combat with buffs changing (one fades, one is gained) and right-click: nothing is cancelled; nothing breaks in combat.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
