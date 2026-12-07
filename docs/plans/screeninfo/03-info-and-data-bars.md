# 03 - Info Bar And Data Bars

## Goal
An info bar under the minimap (bag slots, gold, durability, fps, latency, coordinates) and XP and reputation bars, each item and bar its own switch.

## Integration analysis
- Existing: `HB.BagSpace()` and the money text (Core.lua:657-680), team stats fields (Core.lua:645), Bags' MERCHANT and money events (Bags.lua:905); coordinates from `C_Map.GetPlayerMapPosition` as Nodes.lua:113-116 reads them.
- Preserve: the team stats messages and the bag window's money line.
- Reuse: BagSpace and the money text unchanged; one coordinate helper shared with 07 (no second copy).
- Integration point: the info bar is a part of the minimap module under the minimap; the XP and reputation bars are their own module (placed anywhere) with the game's status bar containers parked (Edit Mode systems, StatusTrackingBar.xml:41, :49).
- References: EllesmereUIDataBars blocks (ideas only); research §4-5.

## Boxes
- [ ] **03.1** (agent) Info bar: bag slots free, gold, durability, fps and latency, coordinates; tooltips and clicks (bags, character) like EllesmereUI's; reuses Bags/Items data where it exists; tests.
- [ ] **03.2** (agent) XP and reputation bars (rested, watched faction), placed in unlock mode, hidden at the level cap or with no watched faction; tests.
- [ ] **03.3** (product-owner) In game: the info bar values match the game's; the XP and reputation bars fill as the game's do.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
