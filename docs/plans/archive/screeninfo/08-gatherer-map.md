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
- [ ] **08.3** (product-owner, DEFERRED by the owner 2026-12-09 to a check after all plans; D024) On a gatherer's follower window: the see-through map shows the area at full size with the team's pins in the right places, the key toggles it; swapping the main window in and out of combat restores the normal minimap; the main window never shows it.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

**Keep:** the gatherer map as a part of the minimap module (one owner of the real Minimap); the main-window check asked in every placement, so no window state is cached; every move through Kit.WhenSafe; mouse, wheel and strata read before going big and put back; the map's mouse-taking children made click-through and given back; off by default with its own key.
**Fix before closing:** none. Verification: python tests/run.py 1344/1344, lint 0 at 0d2c703.
**Record:** D024 (owner check deferred to after all plans; mirrored in manual-actions.md and the roadmap's notes); PM-17..PM-20 Inconclusive until that check, in pre-mortem.md.
**Risk:** nothing of the big map is seen in game yet: drawing the real Minimap at full-screen size, the see-through level and pin alignment are unverified until the deferred check.
**Verdict:** CLOSE (owner check deferred by the owner, not passed)

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 08.1 and 08.2: pre-mortem PM-17..20. Minimap.lua gatherer map (mmGather off/key/always, off by default; mmGatherSize 60/80/100% of the screen height; mmGatherAlpha 0.3/0.5/0.7): take() asks gatherWanted() first (never when HB.Profiles.IsMainWindow()); big: the real Minimap reparented to UIParent, centred, square mask kept, alpha, mouse and wheel off, BACKGROUND strata, the holder hidden; leaving puts back the mouse, wheel and strata read before going big, alpha 1, holder shown, then the normal placement; all through Kit.WhenSafe (after combat in a fight); a window swap re-runs it through the existing ProfileChanged (the main window has its own layout; a separate MainWindowChanged hook was dead under mutation and removed); Nodes refreshed after each swap; the Minimap's mouse-taking children (the game's zoom buttons and area, pins) set click-through and given back on leaving, and Nodes pins ask HB.MinimapClickThrough each draw; key binding HAPLOBOX_GATHER_MAP -> HB.ToggleGatherMap (nothing while the part is off or on the main window; asks for "with its key" otherwise). Tests: 6 in tests/test_minimap.lua (default off, always, main window both ways, combat both ways, key incl. a press on the main window, size/alpha, part off, children) and 1 in tests/test_nodes.lua (pins click-through and back). Codex #576. Mutations caught: main-window check, mouse restore, wheel off, part-off key. README (minimap section, key bindings).
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
- 2026-12-09, close-out, Hindsight: owner deferred 08.3 to a check after all plans (D024); Captain Hindsight review recorded, verdict CLOSE. Docs only.
