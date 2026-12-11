# 04 - Windows With Their Own Spec

## Goal
Windows the shared spec does not fit as is: LootFrame and SettingsPanel and HelpFrame (no streaks or inset; Bg is a frame), the world map's border (BorderFrame paths) together with its quest log (QuestMapFrame, one window with the map: skinned alone it left a floating box, owner 2026-12-11), CharacterFrame (NineSlice only, art in unnamed textures).

## Integration analysis
Seeds (research §1, §2, §3): LootFrame is an Edit Mode system (art only, nothing anchored to its mover; Loot.lua reads LootFrame.selectedSlot); SettingsPanel is taint-sensitive and Options.lua hides it; WorldMap.lua moves and scales the map; its quest log (QuestMapFrame) is skinned here together with the map border, as one window (QuestWindows stopped skinning it alone on 2026-12-11: the log lost its edge while the map's border stayed, leaving a floating box); CharacterFrame's art in unnamed textures needs subject 05's region primitive, so its shell lands here and the rest in 05.

## Boxes
- [ ] **04.1** (agent) A spec per window with contracts and tests (all or nothing, put back on refusal).
- [ ] **04.2** (agent) README and code-rules updated.
- [ ] **04.3** (product-owner) In game: loot, settings (keybindings included), help, the world map and the character window look right and work, in and out of combat; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
