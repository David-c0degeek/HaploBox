# 12 - Guide Arrow and Route

> SCOPED (D014, owner 2026-12-15).

## Goal
A guide arrow of HaploBox's own, in the HaploBox look, like the big guide addons' arrows: a small movable arrow that turns toward the current step's place as the player moves and faces, with the distance and the place's name, and a route for a far place: the waypoints on the way (the zone to cross into, a flight master and the flight to take when flying is quicker) so the player always knows the next move. It follows the guide's current step (HB.Guide) on every toon and is correct with the team: with the team mode, each toon points at its own way to the leader's current step.

## Integration analysis
- **What exists.** HB.Guide's current step and its place { map, x, y }; the guide already puts the game's user waypoint and super-tracks it (Guide.lua point()); HB.Kit.PlayerMapPosition; HB.MinimapMath.MapSize (yards per map); Flights.lua reads the taxi nodes and leg times at a flight master (taxiNodes, legSeconds, plan); HB.Unlock.Window and DragBy for a movable frame; the guide window's distance line (10.1).
- **Reuse.** One distance helper (MapSize, as the guide window); the route's flights from Flights.lua's own data, not a second taxi reader; the arrow reads the guide's step, never a list of its own.
- **The team's step.** Today only the leader keeps the team queue (Guide.lua teamMode: the leader with team toons in the group); a follower answers the leader's asks but G.Steps() gives the follower its own locally worked-out head, which may differ (another start zone, its own pick). The arrow on a follower therefore needs the leader's current step, sent and invalidated by the leader; the existing queue is not that synchronisation.
- **Research first.** Whether the client gives the player's facing (GetPlayerFacing) and world positions across maps (C_Map.GetWorldPosFromMapPos) in and out of combat and in instances; whether known flight nodes and their places can be read away from a flight master; the game's own waypoint arrow stays or goes (owner choice in 12.0).
- **Learn from the best.** Guide arrows (ideas only, §6.20): the arrow's turn and colour by direction, the distance and time to get there, a green check when there, the next waypoint on a long way.
- **Vision.** An addition like the guide window; replaces no game window (P031).

## Boxes
- [ ] **12.0** (agent) Research and pre-mortem: the client APIs above (facing, world positions, taxi nodes away from a flight master), in the UI source and in game where the source cannot tell (probe if needed, owner check); PM-* risks at least: an arrow pointing the wrong way (facing or map axes), secret values in combat or instances, a route through a zone the player cannot cross, a flight the toon does not know, cost while moving. Then the owner's choice: the game's waypoint arrow kept beside ours or put away while ours shows. A decision row on the team's step: how a follower gets the leader's current step (the leader sends the head step's id, kind, quests and place when it changes; the follower keeps it while it is in the leader's group under the same lead, and drops it on a lead change, leaving the group, the leader's team mode off or a newer step), and what a follower's guide window and tracker show then.
- [ ] **12.1** (agent) The arrow: own part (off by default), a movable frame (layout position, unlock mode), turns to the current step's place from the player's position and facing, the distance in yards and the place's name, green and a check when within reach, hidden with no step or no place (inside a dungeon, 11.2); updated on a light timer only while shown. Tests: the angle in each quadrant, unequal map sides, no step, no place, another map on the same continent, the timer only while shown.
- [ ] **12.2** (agent) The team's step on a follower, as decided in 12.0: the leader sends its current step, the follower's arrow (and guide window, if decided) uses it while valid and its own steps otherwise. Tests: two toons with different local heads point at the leader's step; a lead change, leaving the group and the team mode off drop it; a newer step replaces it.
- [ ] **12.3** (agent) The route: for a place on another map, the waypoints on the way (the map to cross into, through the zone border the maps give), and when flying is quicker (Flights.lua's leg times, nodes the toon knows) "Fly to <node>" from the nearest known flight master; the arrow points at the next waypoint and moves on as each is reached; the guide window shows the route's next move under the place line. Tests: same map, a neighbour map, a flight that is quicker, a flight that is not known, no flight data.
- [ ] **12.4** (product-owner) In game: the arrow turns right as you walk and turn, the distance counts down, it goes green on arrival; a step in another zone gives the waypoints and a flight when quicker; with the team each toon's arrow is right: two toons starting in different zones (or with different picks) both point at the leader's current step, each by its own way; in and out of combat and in an instance.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; Captain Hindsight close-out.

## Progress log
- 2026-12-15: subject added (D014). Doc only.
