# 08 - Gatherer Map

## Goal
On a gatherer's follower window, the real minimap becomes a see-through full-screen map with the team's gathering pins, always on or toggled by a key; never on the main window (roadmap note, D005).

## Integration analysis
- Existing: 01's minimap holder and shape helper; Nodes.lua pins; `HB.Profiles.IsMainWindow()` and the MainWindowChanged callback (Meters.lua:470, :747; ActionBars.lua:652); team roles (Core.lua:191).
- Preserve: the main window's minimap (never the gatherer map there); Nodes' pins and hover reports.
- Reuse: 01's holder, mask and shape helper (the same real Minimap, re-sized and see-through on a follower window); IsMainWindow and MainWindowChanged; HaploBox key bindings.
- Integration point: a part of the minimap module, since both own the one real Minimap.
- References: none installed; NodeSight index (minimap pins) for ideas.
- Unverified client behaviour until 08.3: whether the real Minimap draws correctly at full-screen size, the see-through mask, and pin alignment at that size.
- Hover: the gatherer map is mouse-off, so it sends no hover reports; Nodes' hover path stays the existing one on the real, normal-size minimap.
- Pre-mortem: yes, before 08.1.

## Boxes
- [x] **08.1** (agent) Gatherer map part (off by default): on a window that is not the main window, the minimap fills the screen see-through, mouse off, with Nodes' pins; a key binding toggles it; when the window becomes the main window (also in combat) it goes back to the normal minimap, queued until combat ends where the client blocks it; tests for the swap in and out of combat.
- [x] **08.2** (agent) Settings: always on or key only, size and see-through level; tests.
- [ ] **08.3** (product-owner) On a gatherer's follower window: the see-through map shows the area at full size with the team's pins in the right places, the key toggles it; swapping the main window in and out of combat restores the normal minimap; the main window never shows it.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 08.1 and 08.2: pre-mortem PM-17..20. Minimap.lua gatherer map (mmGather off/key/always, off by default; mmGatherSize 60/80/100% of the screen height; mmGatherAlpha 0.3/0.5/0.7): take() asks gatherWanted() first (never when HB.Profiles.IsMainWindow()); big: the real Minimap reparented to UIParent, centred, square mask kept, alpha, mouse and wheel off, BACKGROUND strata, the holder hidden; leaving puts back the mouse, wheel and strata read before going big, alpha 1, holder shown, then the normal placement; all through Kit.WhenSafe (after combat in a fight); a window swap re-runs it through the existing ProfileChanged (the main window has its own layout; a separate MainWindowChanged hook was dead under mutation and removed); Nodes refreshed after each swap; the Minimap's mouse-taking children (the game's zoom buttons and area, pins) set click-through and given back on leaving, and Nodes pins ask HB.MinimapClickThrough each draw; key binding HAPLOBOX_GATHER_MAP -> HB.ToggleGatherMap (nothing while the part is off or on the main window; asks for "with its key" otherwise). Tests: 6 in tests/test_minimap.lua (default off, always, main window both ways, combat both ways, key incl. a press on the main window, size/alpha, part off, children) and 1 in tests/test_nodes.lua (pins click-through and back). Codex #576. Mutations caught: main-window check, mouse restore, wheel off, part-off key. README (minimap section, key bindings).
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
