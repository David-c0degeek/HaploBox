# 01 - Main-Window Minimap

## Goal
A square minimap in the HaploBox look with the clock top left, the zone name top centre, system buttons down its right side, tracking, calendar and mail; placed in unlock mode; the game's minimap decorations put away while the part is on.

## Integration analysis
- Existing: no minimap code but Nodes.lua, which parents pins to `Minimap` (:643) and assumes a round map (circle checks :359, :679); `Kit.ParkBlizzard`/`HideBlizzard` (UnitKit.lua:572-660) for Edit Mode frames; Unlock.PlaceWindow; Style and Widgets for the look; HB.NewModule.
- Preserve: Nodes' pins and hover reports, the game's tracking, calendar, mail and clock behaviour, LibDBIcon buttons' positions (they read `GetMinimapShape`), encounter tools reading facing (compass texture hidden, never its parent).
- Reuse: the park helper's out-of-combat and Edit Mode wait for the cluster's alpha and mouse; Unlock for the holder; Style colours and fonts.
- Integration point: a new Minimap.lua module (one job: the main-window minimap); Nodes.lua learns the shape from one shared helper instead of its own circle tests.
- References: D006 (EllesmereUI's model, Leatrix's widget reuse); research §4-5.
- System buttons: plain HaploBox buttons that call the game's toggles, or the game's micro buttons re-anchored, settled by the pre-mortem (protected toggles in combat).
- Vehicles (Codex #524, for 01.2): ActionBars.lua:534-546 and :654-657 keep the game's micro menu on screen when a skinned vehicle's bar is parked (`keepMicroMenu`, a post-hook on `MicroMenu.OverrideMicroMenuPosition`); 01.2 keeps that path working with both parts on, in and out of combat, so neither the minimap layout nor the game's vehicle reparent hides the menu or leaves it in the wrong place.
- Pre-mortem: done 2026-12-07 (pre-mortem.md PM-1..PM-4); 01.1 carries PM-1..PM-3, 01.2 carries PM-4 (the game's own micro buttons, re-anchored).

## Boxes
- [x] **01.1** (agent) Minimap part (off by default): the real Minimap restyled square with a HaploBox border, clock, zone text, tracking, calendar and mail; the game's cluster decorations parked (P021) out of combat; unlock element; the mask and size re-applied after the game's re-layout (PM-1); one shape helper for Nodes and `GetMinimapShape` (PM-2); one out-of-combat queue that waits for Edit Mode (PM-3); tests including the part off.
- [ ] **01.2** (agent) System buttons: the game's own micro buttons re-anchored down the minimap's right side out of combat, each its own switch; no HaploBox code calls a toggle function (PM-4); tests.
- [ ] **01.3** (product-owner) In game: the minimap, clock, zone, tracking, calendar, mail and system buttons work in and out of combat; part off and /reload brings the game's minimap back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 01.1: Minimap.lua (off by default): the Minimap square in a HaploBox frame, clock and zone text with switches, the game's tracking/calendar/mail/compartment buttons on its corners, the cluster parked (D012), mask re-applied after `UpdateMinimapConfig`, `SetHeaderUnderneath` and the hybrid minimap; `GetMinimapShape` answers SQUARE; unlock move and square resize (layout keys minimapPos, minimapSize with bounds in Profiles); `Kit.WhenSafe` added (UnitKit.lua) for moves after combat and Edit Mode; Nodes.lua's circle checks became one `onMap` that honours `GetMinimapShape`. Verified: python tests/run.py 1172/1172, lint 0 (test_minimap.lua 7 tests, test_nodes 2 new); mutations caught: re-layout hook removed, hybrid mask removed, WhenSafe flush skipped, Nodes square check broken. Reuse: ParkBlizzard, Unlock.PlaceWindow/RectOf, Style.SetFont/Border, the game's GameTime_GetTime; no existing helper ran code after combat and Edit Mode, so WhenSafe extends the Kit's own wait. Orphans: none (nothing removed; Nodes' debug text and its test updated). Docs: README Minimap section, code-rules (WhenSafe, GetMinimapShape row), design-notes pins. In-game behaviour: owner check 01.3.
- 2026-12-07, 2, 01.1 (Codex #525): the shape and every mask write wait for the takeover (`owned`), so the game's map keeps its own mask and no square shape is claimed while combat or Edit Mode holds the takeover; resize follows the corner's bigger move in either direction (left or up shrinks). Tests for the re-layout and hybrid load before takeover, inward drags and the lower bound; mutations caught. 1172/1172, lint 0.
