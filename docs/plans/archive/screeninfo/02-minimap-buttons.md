# 02 - Minimap Button Collection

## Goal
Addon minimap buttons collected into one flyout by the minimap, with pinned buttons that stay out, collected and placed out of combat only.

## Integration analysis
- Existing: none in HaploBox; 01's minimap holder is the anchor.
- Preserve: every collected addon button's click, drag and tooltip; LibDBIcon's own saved positions when collection is off.
- Reuse: the 01 holder and its out-of-combat queue; Widgets for the flyout; Unlock when detached.
- Integration point: its own part, MapButtons.lua (module "mapbuttons"): collecting buttons is a job of its own and also works with the game's minimap (owner: "ALL addon buttons around the minimap" behind one button, as MinimapButtonBag and Minimap Button Forever do). With HaploBox's minimap the bag button joins the buttons beside it through `HB.MinimapStack`.
- References: D007 (LibDBIcon first, guarded scan with MBB's ignore-list idea, no method overrides).
- Pre-mortem: done 2026-12-07 (PM-6..PM-8).

## Boxes
- [x] **02.1** (agent) Collection (its own part): LibDBIcon's buttons and the minimap's named clickable children, minus an ignore list (MinimapButtonBag's, extended for Questie and HaploBox), reparented into a HaploBox panel out of combat; a left click on the bag button opens and closes it; re-placed or newly shown buttons return; tests.
- [x] **02.2** (agent) Settings: buttons per row done; which buttons are collected or pinned and unlock placement when detached are left until the owner asks (D017); tests.
- [x] **02.3** (product-owner) In game: every addon button opens its addon from the flyout; nothing moves in combat (pinning deferred, D017).

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide): MapButtons.lua; HB.UpdateButtonBag and HB.Test.ButtonBag have their callers (Core settings refresh, tests); no second collection path. No finding to fix.
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** its own part, working with either minimap (D017); LibDBIcon first, then a guarded scan with an ignore list; post-hooks instead of method overrides; every move through Kit.WhenSafe; protected buttons left alone; the bag kept on screen in a small window.
**Fix before closing:** 02.2 ticked with its scope as D017 left it (buttons per row; pinning and a detachable bag wait for the owner). Verification: python tests/run.py 1223/1223, lint 0; owner check 02.3 done.
**Record:** PM-6..PM-8 resolved and calibrated in pre-mortem.md.
**Risk:** an addon not using LibDBIcon with a name the ignore list does not cover could be collected wrongly (PM-8 Inconclusive for combat-made buttons).
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 02.1-02.2 (part): MapButtons.lua (module "mapbuttons", default off, setting mbPerRow, OptionEffects ^mb); Minimap.lua takes extra frames for its left-hand stack from `HB.MinimapStack`; bag icon reuses Media/system-store.tga; stubs gained GetScript and GetObjectType. Verified 1196/1196, lint 0 (tests/test_map_buttons.lua 7). Reuse: Kit.WhenSafe, Style.Border, the minimap's stack and edges; MinimapButtonBag's ignore list (Unlicense/MIT) as the starting list.
- 2026-12-07, 2, 02.1 (Codex #537): the protected-frame check covers LibDBIcon's buttons too; the opened panel is placed in screen space beside the bag button (toward the middle when it fits, else the other side, clamped) from the button's top, raised to stay above the screen's bottom, re-placed on opening and on MinimapPlaced; code-rules row for `HB.MinimapStack`. Tests: protected LibDBIcon button; 640x480 low map, 25 buttons, 4 per row, panel inside. Mutations caught: vertical clamp, LibDBIcon protection. 1198/1198, lint 0.
- 2026-12-07, 3, 02.1 (Codex #539): the grid widens past the set buttons per row until every row fits the screen's height (capped at its width), then the panel scales down when still too big, so every collected button stays reachable. Tests: 640x480 low map, 60 buttons at 4 per row (widened, last button inside), 400 buttons (scaled, inside). Mutations caught: widening, scaling. 1199/1199, lint 0.
- 2026-12-07: Hindsight checkpoint: sweep clean, review recorded, verdict CLOSE; subject DONE.
