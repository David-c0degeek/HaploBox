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
- [ ] **04.1** (agent) Walk graph from the merged cells and their observed moves (directed, simplified), per zone and continent; unseen or disconnected ground is marked, never assumed walkable.
- [ ] **04.2** (agent) Shortest way with walking, crossings and known flights; travel costs feed the route generator (03.5).
- [ ] **04.3** (agent) GuideArrow follows the computed way; with no graph for a place it points straight and says so. Search within caps measured here (starting point: under 5 ms per replan, research §4).
- [ ] **04.4** (agent) Retire guidePaths' one-walk follower and anything else the graph replaces (orphan check), after their saved evidence is merged into the graph. The shipped crossings of Questing 12.6 become graph data.
- [ ] **04.6** (product-owner) In game: probes 3 and 4 (research §3): UnitPosition outside and inside an instance; the taxi map's undiscovered nodes on two toons of one account.
- [ ] **04.5** (product-owner) In game (covers Questing 12.5 if 00.9 says so, keeping its per-toon and team, in-combat and instance checks; else that check stays as it is): the arrow in a zone you farmed in, across a zone border and with a flight; it takes sensible ways, not your farming loops.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
