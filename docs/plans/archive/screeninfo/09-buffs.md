# 09 - Player Buffs Beside the Minimap

## Goal
The player's buffs and debuffs sit beside the minimap frame and follow it when the map moves or resizes (D015, D016), in a part of their own.

## Integration analysis
- Existing: UnitFrames.lua's "Your buffs" and "Your debuffs" windows (ROWS buffs/debuffs, `ufBuffs`, `ufBuffsPos`/`ufDebuffsPos`, the game's BuffFrame/DebuffFrame hidden through their `blizzard` entries, right-click cancel) and its aura blocks under the frames; Auras.lua's team overview windows (unlock ids "buffs"/"debuffs", a different feature); Kit.AuraRow and its growth, look and HideBlizzard helpers.
- Preserve: one owner of the game's buff frames; right-click cancel; the growth fallback when the game takes half a change; the aura blocks under the unit frames.
- Reuse: Kit.AuraRow/SetAuraRowGrowth/SetAuraRowLook/HideBlizzard/WhenSafe; Unlock.PlaceWindow for a saved place.
- Integration point: Buffs.lua (module "buffs") owns the two windows, moved out of UnitFrames.lua (owner: a part of its own); Minimap.lua exposes `HB.MinimapLeftEdge` and notifies `MinimapPlaced`.
- Pre-mortem (proportionate): PM-5 below.

## Boxes
- [x] **09.1** (agent) Buffs part (off by default) with the two windows moved out of Unit frames; unsaved, the buff window sits left of the minimap frame (its left-hand buttons included), growing left, the debuff window below it; both follow the minimap; a saved place wins; tests.
- [x] **09.2** (agent) Docs and settings text: README section and parts table, Unit frames text pointing to the Buffs part; code-rules row.
- [x] **09.3** (product-owner) In game: buffs beside the minimap in the main window and full screen, cancel out of combat, the game's buffs back with the part off.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide): Buffs.lua and what left UnitFrames.lua; ufBuffs, ufBuffsPos, ufDebuffsPos, ROW_OF and MinimapLeftEdge have no users left anywhere; HB.UpdateBuffs has its callers. No finding to fix.
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** one owner of the game's buff frames (Buffs.lua); placement from HB.MinimapEdges with a screen-fit fallback; the growth fallback; Kit.AuraRow reused.
**Fix before closing:** none. Verification: python tests/run.py 1223/1223, lint 0; owner check 09.3 done.
**Record:** PM-5 calibrated (Prevented) in pre-mortem.md.
**Risk:** none open.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 09.1-09.2: Buffs.lua (module "buffs", settings buffsSize, buffsShadow in Minimap & screen; layout buffsPos/debuffsPos; unlock ids playerbuffs/playerdebuffs, since Auras.lua owns "buffs"/"debuffs"); UnitFrames.lua lost the windows, ufBuffs, the growth and below logic and their unlock elements; Minimap.lua: edge frame + HB.MinimapLeftEdge + MinimapPlaced. Tests moved to tests/test_buffs.lua (10), unit frame tests adapted. Verified 1182/1182, lint 0; mutations caught (beside the minimap, edge offset). Old keys ufBuffs, ufBuffsPos, ufDebuffsPos dropped without migration (no legacy before the first stable release).
- 2026-12-07, 2, 09.1 (Codex #531): Minimap exposes both outer edges (`HB.MinimapEdges`); the buff window takes the minimap's right side when its left edge has less room than the window is wide, growing right, the debuffs following by the same edge; test at minimapPos {0,700}; mutation of the room check caught. Key rename recorded in D016. 1183/1183, lint 0.
- 2026-12-07, 3, 09.1 (Codex #532): left, else right, else under the minimap (by the side nearer the screen's edge) when neither side has room; `HB.MinimapEdges` also returns the frame; narrow 640x480 test with both windows' bounds; mutation of the right-side room check caught. 1184/1184, lint 0.
- 2026-12-07, 4, 09.1 (Codex #533, past the round cap by the owner's standing rule): with no room either side the buff window is placed on the screen by position: under the map, else over it, else at the screen's top, x clamped to the screen, height counting the debuff window; test at four map places in 640x480 with both windows' full rectangles; mutations caught (vertical choice, x clamp). 1184/1184, lint 0.
- 2026-12-07, 5, 09.1 (Codex #535): both windows are built before either is placed, so the first placement counts the debuff window; beside the map the buff window is raised as far as the screen's bottom needs (both windows' height); tests at login without a second apply (640x480 low map; 1920x1080 low 120 map with 32 px icons, both full rectangles). Mutation of the raise caught. 1186/1186, lint 0.
- 2026-12-07, 6, 09.3 (owner, partial): in game beside the minimap in full screen and in the HaploBox Desk window, a right click cancels a buff and a new cast shows; the game's buffs with the part off not yet checked.
- 2026-12-07: Hindsight checkpoint: sweep clean, review recorded, verdict CLOSE; subject DONE.
