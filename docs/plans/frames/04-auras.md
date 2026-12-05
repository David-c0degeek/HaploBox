# 04 - Auras On The Unit Frames

## Goal
Player buffs and debuffs, and target and focus auras, from the game's aura data, secret-safe, with timers, stacks and dispel colours; Blizzard's buff frame hidden while the part is on (if 00 confirms a safe path).

## Integration analysis
- Existing code: Dispels.lua newCue (one CustomAuraContainerTemplate with AddAuraSlot per dispel type), HB.ReadAuras (Auras.lua, team aura windows, out-of-combat data), the kit and UnitFrames.lua (02), Kit.HideBlizzard (02).
- Behaviour to keep: the game's BuffFrame/DebuffFrame whenever a replacement row is off or failed; Dispels' cues untouched.
- Reused: the aura container engine Dispels uses; Kit.HideBlizzard with its still() check; Unlock.PlaceWindow and element shape from 02 (element() now takes a getter, shared by frames and row windows). Dispels' cueStyle not merged: it fills a whole row with one slot (EnableMouse off, decurse curve), a different job from an icon group; the dispel border options are the only overlap (one call).
- New shared helpers: Kit.AuraRow, Kit.SetAuraRow, Kit.RefreshAuraRow.
- Integration point: inside the unitframes module (target/focus rows need their frames; Codex agreed).
- Vision fit: own frames (D001), every row switchable; cancel like the game's buff frame (D007).
## Boxes
- [x] **04.1** (agent) One aura icon row builder (size, count, sort, filter: mine, dispellable) on the game-painted aura containers (CustomAuraContainerTemplate, as Dispels uses) so it works in combat; HB.ReadAuras only where Lua needs the data out of combat.
- [x] **04.2** (agent) Player, target and focus aura rows; player buffs cancel on right-click, in combat too, like the game (D007); Blizzard's BuffFrame and DebuffFrame hidden while on (D004); options and unlock placement.
- [ ] **04.3** (product-owner) In game: auras, timers and stacks match the game's; right-click cancels the buff clicked, out of combat and in combat, also while buffs change (one fades, one is gained: the one under the mouse goes, no other); tooltips show; a new target or focus shows its own auras at once; nothing breaks in combat.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 04.1-04.2 · Kit.AuraRow/SetAuraRow/RefreshAuraRow (one game aura group per row: icon, cooldown, stacks, debuff dispel border; right-click cancel by the game, any time, D007); five rows in unitframes (your buffs, your debuffs as windows replacing BuffFrame/DebuffFrame; target debuffs+buffs, focus debuffs under their frames); settings ufBuffs, ufTargetAuras, ufTargetMine, ufFocusAuras, ufAuraSize; unlock elements; LAYOUT corners · tests/test_unit_frames.lua +12 cases (rows, cancel only on your buffs, refused buff row / debuff row / no containers keep the game's frames, switched off, Edit Mode deferral with switch-off, mine filter, size, target refresh, combat deferral of settings, target rows off, unlock) · python tests/run.py lint 0, 993/993; mutations (hide without a row, cancel on every row, still() ignored) each fail their test; review rounds: holder sized to the full row and placed by its right edge (#417), the row keeps the size the game kept when it refuses a change (#418); the in-combat click cover was built, then removed on the owner's answer (D007) · checkpoint ae526ec pushed
- 2026-12-05 · slice 2 · 04.1-04.2 · owner: "fix" the one-line cap. The container's public SetFlowLayoutMaximumLineSize (AuraContainerFlowLayoutInboundMixin, Blizzard_AuraContainerFlowLayout.lua:59) wraps the rows; Kit.AuraRow takes groups (each starts a new line, forceNewLine) and perLine; the target's debuffs and buffs share one block (no gap); caps now the game's 32 buffs / 16 debuffs; refused wrapping keeps each group on one long line, nothing capped; icon size is fixed until /reload (Codex #421: a live resize is several game calls, a refused one left the block half resized) · tests rewritten for blocks (+wrap, +no-wrap fallback) · python tests/run.py lint 0, 1004/1004 · checkpoint pending review
- 2026-12-05 · slice 3 · 04.1-04.2 · owner in game: "my buffs / debuffs don't show". Cause: the game lays aura buttons out but never sizes them, so ours were 0x0; initializeFrame now sizes each, and a refused icon fails the block (the game's frames stay). Time left as text (SetDurationText), no swipe. Blocks under each unit frame as wide as the frame; owner: the top-right windows stay ("do not move, these are additional"): your buffs/debuffs windows still replace the game's, plus a player block under the player frame (ufPlayerAuras). Class resources default above the player frame · tests: button size, icon refusal, player block switch, widths at 24 and 32, resources clear of the auras, saved place wins; mutation (no button size) fails · checkpoint pending review
