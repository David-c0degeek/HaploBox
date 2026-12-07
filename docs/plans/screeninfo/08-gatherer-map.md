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
- [ ] **08.1** (agent) Gatherer map part (off by default): on a window that is not the main window, the minimap fills the screen see-through, mouse off, with Nodes' pins; a key binding toggles it; when the window becomes the main window (also in combat) it goes back to the normal minimap, queued until combat ends where the client blocks it; tests for the swap in and out of combat.
- [ ] **08.2** (agent) Settings: always on or key only, size and see-through level; tests.
- [ ] **08.3** (product-owner) On a gatherer's follower window: the see-through map shows the area at full size with the team's pins in the right places, the key toggles it; swapping the main window in and out of combat restores the normal minimap; the main window never shows it.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
