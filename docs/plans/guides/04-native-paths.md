# 04 - Walk Graph, Flights And Crossings

## Goal
The arrow follows walkable ground: a walk graph per zone from all recorded cells, zone crossings, and flight paths from the game, with the shortest way computed; recorded trails never set the line directly (D003).

## Integration analysis
TBD in 00.2/00.8: GuideArrow.lua's crossings and walked-way follower are replaced by the graph; Flights.lua and the game's taxi data give flight edges.

## Boxes
- [ ] **04.1** (agent) Walk graph from the merged cells (connected cells, simplified), per zone and continent.
- [ ] **04.2** (agent) Shortest way with walking, crossings and known flights; travel costs feed the route generator (03.1).
- [ ] **04.3** (agent) GuideArrow follows the computed way; with no graph for a place it points straight and says so.
- [ ] **04.4** (agent) Retire guidePaths' one-walk follower and anything else the graph replaces (orphan check).
- [ ] **04.5** (product-owner) In game: the arrow in a zone you farmed in, across a zone border and with a flight; it takes sensible ways, not your farming loops.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
