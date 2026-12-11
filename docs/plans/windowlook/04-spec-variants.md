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
- 2026-12-11, 1, 04.1 (part), 04.2 (part): the system group gains LootFrame (art NineSlice and the Bg frame, faded whole; ClosePanelButton; its minimal scroll bar; no inset or streaks; never re-anchored, so Edit Mode moves it as before; the item cards stay) and HelpFrame (DefaultPanelTemplate art, no inset; the browser stays). Tests: test_window_look +1 (both skinned, close and scroll bar, one decoration; switch off restores; no ClearAllPoints/SetPoint, the anchor as it was). Contracts: the panel templates both stand on (DefaultPanelBaseTemplate, DefaultPanelFlatTemplate, DefaultPanelTemplate, FlatPanelBackgroundTemplate, ScrollingFlatPanelTemplate, EditModeLootFrameSystemTemplate, MinimalScrollBar). README and the system switch's help name both. No SavedVariables change (the system group is on at the owner's PC). Left: settings, the world map with its quest log, the character window.
- 2026-12-11, 2, 04.1 (part), 04.2 (part): the system group gains SettingsPanel: its title sits on the NineSlice frame, so the art is the eight NineSlice pieces (ButtonFrameTemplateNoPortrait) and the Bg frame, all required; title NineSlice.Text, ClosePanelButton, Close/Apply/Defaults buttons, search box, both list scroll bars. WindowSkin gains the minitab kind (spec.minitabs: MinimalTabTemplate's Left/Middle/Right, lit as IsSelected says, an unreadable answer keeps the last state) for its Game and AddOns tabs. Tests: test_window_look +2 (pieces faded with the edge frame and title kept shown, tabs, switch off; a missing piece keeps the whole window), test_window_skin +2 (minitab selection follows IsSelected, unreadable keeps the last, put back; a missing piece keeps the tab whole). Contracts and code-rules (spec.minitabs) updated. The keybinding change in combat, compared with the same unskinned, stays in 04.3.
