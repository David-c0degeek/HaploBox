# 04 - Walk Graph, Flights And Crossings

## Goal
The arrow follows walkable ground: a walk graph per zone from all recorded cells, zone crossings, and flight paths from the game, with the shortest way computed; recorded trails never set the line directly (D003).

## Integration analysis
- **Existing code:** GuideArrow.lua (crossings, one recorded walk, straight fallback); Flights.lua and FlightData.lua (leg lengths and measured times from the client tables and InFlight); MinimapMath for positions.
- **Behaviour to preserve:** the arrow's look, distance, arrival check and its team behaviour; its straight fallback when nothing is known.
- **Reuse / extend:** the graph replaces the one-walk follower inside GuideArrow; flight edges come from FlightData.lua and the toon's known nodes.
- **Not duplicated:** one position helper, one flight table.
- **Integration point:** GuideArrow's way finder.
- **Fit:** D003; §6.30.
- **Risks:** search cost (cap in 04.3); disconnected ground; elevation (bridges, caves).

## Boxes
- [x] **04.1** (agent) Walk graph from the merged cells and their observed moves (directed, simplified), per zone and continent; unseen or disconnected ground is marked, never assumed walkable.
- [x] **04.2** (agent) Shortest way with walking, crossings and known flights; travel costs feed the route generator (03.5).
- [ ] **04.3** (agent) GuideArrow follows the computed way; with no graph for a place it points straight and says so. Search within caps measured here (starting point: under 5 ms per replan, research §4).
- [ ] **04.4** (agent) Retire guidePaths' one-walk follower and anything else the graph replaces (orphan check), after their saved evidence is merged into the graph. The shipped crossings of Questing 12.6 become graph data.
- [ ] **04.6** (product-owner) In game: probes 3 and 4 (research §3): UnitPosition outside and inside an instance; the taxi map's undiscovered nodes on two toons of one account.
- [ ] **04.5** (product-owner) In game (covers Questing 12.5 if 00.9 says so, keeping its per-toon and team, in-combat and instance checks; else that check stays as it is): the arrow in a zone you farmed in, across a zone border and with a flight; it takes sensible ways, not your farming loops.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-21, 1, 04.1: WalkGraph.lua (HB.WalkGraph.Way): the account's recorded cells (HaploBoxDB.guideRecords) joined with the team's merged cells, now shipped in GuideFacts.lua as walks (tools/guide_walks.json retired); directed steps only, a step into a pruned cell ignored; A* with the octile guess, ties first in first out; a way keeps its turning cells; entry and exit legs (to the nearest walked cell's centre, 40 yards at most) reported apart and not in yards; nil with "unknown", "apart" or "limit" (20,000 cells). The recorder takes CELL and DIRS from the graph and raises HB.GuideRecords.Walked() on a new cell, a new direction or a prune, which drops the graph. Tests: tests/test_walkgraph.lua (9). Worst case measured: a solid 141 x 141 grid, corner to corner, 106 ms in the test runner; 04.3 has to bring a replan under its budget.
- 2026-12-21, 2, 04.1: review fixes. A saved cell is ground only when whole, its cell numbers under 2^19 (no packed cell stands for another, no neighbour wraps) and, for the account's own cells, stamped with one of its builds; shipped directions 0-255; the facts build reads cells by the same rules (cell numbers of at most six digits, the recorder's stamp check). Positions out of range or not numbers are on no ground. Tests (12): damaged cells, cell-number aliasing, the recorder's real cap pruning of a searched way's cell on another continent.
- 2026-12-21, 3, 04.2: HB.WalkGraph.Travel(c, x, y, tx, ty, nodes): seconds and legs, on foot or by one flight between two of the toon's known masters (D014). Ways are costed in order of their straight-line least time and the search stops when none left can beat the best, so one Way per master and side at most. Zone crossings on a continent are graph ways (cells are continent yards); ships and teleports stay in GuideArrow. RUN moved to WalkGraph (GuideArrow reads it; WalkGraph.lua loads before GuideArrow.lua). GuideArrow's own flight choice (flightPlan, legsFrom, FLY_REACH) stays until 04.3 switches the arrow to Travel and retires it. 03.5 reads Travel's seconds. Tests: 5 travel tests (walk beats flight, stops through a middle master, the game's route timed not a faster measured one, unusable times and factor, a detour beaten by a flight). Mutations: stopping at the first costed way fails the detour test; costing every way fails the search count (one Way when the flight cannot win). Review fixes: a walk from a point to itself is 0 s with neither way nor why; an oracle test compares Travel with every master pair costed in full (a 6,000-yard two-way road, four masters off it, five goals, with and without measured routes).
