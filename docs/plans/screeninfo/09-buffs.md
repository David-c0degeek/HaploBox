# 09 - Player Buffs Beside the Minimap

## Goal
The player's buffs and debuffs sit beside the minimap frame and follow it when the map moves or resizes (D015). HaploBox already draws them: the Unit frames part's "Your buffs" and "Your debuffs" windows (UnitFrames.lua:89-94, setting `ufBuffs`, places `ufBuffsPos` and `ufDebuffsPos`, the game's BuffFrame and DebuffFrame hidden through their `blizzard` entries, right-click cancel). This subject only gives those windows a default place beside the minimap while both parts are on; one presentation, no second buff display.

## Integration analysis
TBD before 09.1. Owner of the buffs: UnitFrames.lua ROWS "buffs" and "debuffs" (ufBuffs). Preserve: a saved place (ufBuffsPos/ufDebuffsPos) always wins; the game's frames are hidden once, by that path only; native cancel behaviour as it is. Integration point: the windows' default point, resolved against HaploBoxMinimap when the Minimap part runs (re-applied when the minimap moves or resizes). Pre-mortem before 09.1 (the minimap part off or loaded later, unlock reset, combat).

## Boxes
- [ ] **09.1** (agent) With the Minimap and Unit frames parts on and no saved place, the "Your buffs" window sits left of the minimap frame (its left-hand buttons included), growing left, and "Your debuffs" below it; both follow the minimap's moves and resizes; a saved place wins; tests.
- [ ] **09.2** (agent) Docs and settings text: where the buffs go by default, and that the Unit frames part draws them; tests.
- [ ] **09.3** (product-owner) In game: buffs beside the minimap in the main window and full screen, cancel out of combat, the game's buffs back with the part off.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
