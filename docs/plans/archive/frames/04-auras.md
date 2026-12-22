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
- [x] **04.3** (product-owner) In game: auras, timers and stacks match the game's; right-click cancels the buff clicked, out of combat and in combat, also while buffs change (one fades, one is gained: the one under the mouse goes, no other); tooltips show; a new target or focus shows its own auras at once; nothing breaks in combat. Owner 2026-12-06: all yes; the owner then asked for the game's buff-frame look (time under the icon), done in 04632f4.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

## Captain Hindsight (2026-12-06)
**Keep:** one aura button and layout for the unit frames and the buff windows; right-click cancel through the game's own path; timers and stacks as the game's.
**Fix before closing:** none left. The owner asked for the game's buff-frame look (time under the icon, no heavy edge) after the check; done in 04632f4.
**Record:** lesson: compare a new widget with the game's own template side by side before the owner check (the look was right in function but not in form). No pre-mortem ran for this subject.
**Risk:** none beyond the gate's play check.
**Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 04.1-04.2 · Kit.AuraRow/SetAuraRow/RefreshAuraRow (one game aura group per row: icon, cooldown, stacks, debuff dispel border; right-click cancel by the game, any time, D007); five rows in unitframes (your buffs, your debuffs as windows replacing BuffFrame/DebuffFrame; target debuffs+buffs, focus debuffs under their frames); settings ufBuffs, ufTargetAuras, ufTargetMine, ufFocusAuras, ufAuraSize; unlock elements; LAYOUT corners · tests/test_unit_frames.lua +12 cases (rows, cancel only on your buffs, refused buff row / debuff row / no containers keep the game's frames, switched off, Edit Mode deferral with switch-off, mine filter, size, target refresh, combat deferral of settings, target rows off, unlock) · python tests/run.py lint 0, 993/993; mutations (hide without a row, cancel on every row, still() ignored) each fail their test; review rounds: holder sized to the full row and placed by its right edge (#417), the row keeps the size the game kept when it refuses a change (#418); the in-combat click cover was built, then removed on the owner's answer (D007) · checkpoint ae526ec pushed
- 2026-12-05 · slice 2 · 04.1-04.2 · owner: "fix" the one-line cap. The container's public SetFlowLayoutMaximumLineSize (AuraContainerFlowLayoutInboundMixin, Blizzard_AuraContainerFlowLayout.lua:59) wraps the rows; Kit.AuraRow takes groups (each starts a new line, forceNewLine) and perLine; the target's debuffs and buffs share one block (no gap); caps now the game's 32 buffs / 16 debuffs; refused wrapping keeps each group on one long line, nothing capped; icon size is fixed until /reload (Codex #421: a live resize is several game calls, a refused one left the block half resized) · tests rewritten for blocks (+wrap, +no-wrap fallback) · python tests/run.py lint 0, 1004/1004 · checkpoint pending review
- 2026-12-05 · slice 3 · 04.1-04.2 · owner in game: "my buffs / debuffs don't show". Cause: the game lays aura buttons out but never sizes them, so ours were 0x0; initializeFrame now sizes each, and a refused icon fails the block (the game's frames stay). Time left as text (SetDurationText), no swipe. Blocks under each unit frame as wide as the frame; owner: the top-right windows stay ("do not move, these are additional"): your buffs/debuffs windows still replace the game's, plus a player block under the player frame (ufPlayerAuras). Class resources default above the player frame · tests: button size, icon refusal, player block switch, widths at 24 and 32, resources clear of the auras, saved place wins; mutation (no button size) fails · checkpoint pending review
- 2026-12-05 · slice 4 · 04.1-04.2 · owner: buff windows should fill from the right on the right side and from the left on the left side; icons need a gap and a slightly larger edge. Container anchored to both top corners of the holder; Kit.SetAuraRowGrowth sets the game's flow anchor and growth (public setters), half-taken changes are put back; windows choose by their place (default right, saved left half -> left); gap 4, 2 px dark edge; Kit.AuraPerLine shared · tests: growth both ways, half-taken growth put back, widths with the new gap · checkpoint pending review
- 2026-12-06, 04.3: owner checked in game: all yes; the owner then asked for the game's buff-frame look (time under the icon), done in 04632f4.
- 2026-12-06, close-out: touched-files sweep (no dead export, lint 0 warnings), Captain Hindsight CLOSE; python tests/run.py 1120/1120 at 558944d (no code changed since).
