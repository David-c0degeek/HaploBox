# 07 - World Map: Coordinates, No Fade, Move And Scale

## Goal
Player and cursor coordinates on the world map, no fade while moving, and a movable and scalable map; Leatrix Maps stays installed for its map data, so the two must not fight.

## Integration analysis
- Existing: Nodes.lua reads map positions (:113-116); no world map code.
- Preserve: Leatrix Maps' features while it stays installed (D010); the map's own maximise and minimise.
- Reuse: the coordinate helper shared with 03.
- Integration point: a new WorldMap.lua module.
- References: Leatrix Maps' design (ideas only); D010.

## Boxes
- [x] **07.1** (agent) Coordinates, no fade, move and scale, each its own switch; 00.8 settles who owns each overlapping feature while Leatrix Maps stays installed (HaploBox's copy on with Leatrix's option off, or the reverse), so two handlers never act on the same map; tests.
- [x] **07.2** (product-owner) In game with Leatrix Maps installed and its overlapping options off: HaploBox's coordinates, no fade, move and scale work; switching HaploBox's off and Leatrix's back on restores Leatrix's behaviour without both acting; nothing in combat breaks.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

**Keep:** every option off by default (D010), so Leatrix Maps stays in charge until one is chosen; the option help names the Leatrix Maps option to turn off first; moves and size refused while the map is protected in combat, done after it; the place kept in the layout (wmPos corner, so it keeps its anchor distance too).
**Fix before closing:** none. Verification: python tests/run.py 1340/1340, lint 0 at a3ddbbc; owner check 07.2 passed 2026-12-08 with Leatrix Maps installed.
**Record:** no pre-mortem for this subject; nothing new to record.
**Risk:** a Leatrix Maps update that re-anchors the map with its options off would fight HaploBox's place; the owner would see the map jump at open.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 07.1: WorldMap.lua (module "worldmap", off by default, every option off by default per D010; Settings > Minimap & screen): coordinates (player via HB.Kit.PlayerMapPosition(mapID) on the shown map, now taking a map; cursor via WorldMapFrame:GetNormalizedCursorPosition only over the ScrollContainer, secret or out-of-range values left out; 0.1 s updates only while on); no fade (mapFade held at 0 by the new HB.HoldCVar, also used by Interface.lua's camera); drag by an own title handle (cursor deltas, SetPoint on UIParent, kept as wmPos in the layout) and size (SetScale, back to 1 when set back) on the small map only, re-applied on OnShow, SynchronizeDisplayState and UpdateUIPanelPositions post-hooks and on ProfileChanged, refused in combat while the map is protected (after combat instead); switched off, the game's place comes back at the next open. Option help says which Leatrix Maps option to switch off first. Tests: tests/test_worldmap.lua (7); mutations caught (secret cursor, combat wait, full-screen guard, scale reset, drag switch). code-rules rows (HB.HoldCVar, Kit.PlayerMapPosition(mapID)). README section and parts row. compliance.md n/a.
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
- 2026-12-08, owner check, 07.2: owner in game: world map works with Leatrix Maps installed. Docs only.
- 2026-12-08, close-out, Hindsight: Captain Hindsight review recorded, verdict CLOSE. Docs only.
