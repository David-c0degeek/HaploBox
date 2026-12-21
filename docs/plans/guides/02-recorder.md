# 02 - Recorder And Team Merge

## Goal
Each toon records what it sees while it plays: quest givers and turn-ins with their positions, objective places (kills, loot, objects used), NPC and object positions, flight masters, and where it walked as coarse grid cells. Recordings merge across the account's toons and between the team's accounts, and feed box 02.6 and subject 04 (D003: evidence, not routes).

## Integration analysis
- **Existing code:** GuideArrow.lua records zone crossings and walked ways per account (HaploBoxDB.guideCrossings, guidePaths; 800 points per zone, GuideArrow.lua:63), with an on-foot test (GuideArrow.lua:80-83) that does not exclude boats, zeppelins, lifts or the tram. ProfessionRecords.lua keeps per-character records with a /hb dump. Core's settings registry and Profiles.AccountKey mark account data.
- **Behaviour to preserve:** the arrow's current crossings and walked ways until subject 04 replaces them.
- **Reuse / extend:** the recorder extends GuideArrow's movement rules (one on-foot test, with a transport rule added, shared by both); the record and dump pattern of ProfessionRecords.
- **Not duplicated:** one on-foot test; one place for account data.
- **Integration point:** a new part "Guide recorder" (off by default; on on the owner's PC), account-wide saved data, `/hb recorder export`.
- **Fit:** D003, D008; §6.18, §6.30.
- **Risks:** saved-data size (caps in 02.4); UnitGUID can be secret (S-1); transports and teleports must not become moves.

## Boxes
- [x] **02.0** (agent) Pre-mortem of the recorder (PM-5 to PM-8 in pre-mortem.md).
- [x] **02.1** (agent) Recorder part (off by default, on on the owner's PC): facts seen while playing, per character, with time and build.
- [x] **02.2** (agent) Walked ground as grid cells per zone with the observed on-foot moves between cells (directed; never adjacency guessed from visited cells, since a wall, a ledge or a one-way drop can sit between neighbours); flights, swimming, falling, death, teleports and instance jumps are not moves (GuideArrow's current rules); capped in size. The crossings and walked ways in GuideArrow's tables are kept as evidence.
- [ ] **02.3** (agent) Each account keeps its own records (D008); `/hb recorder export` writes them for the build script, which merges every account's export it is given (bounded, idempotent: merging twice changes nothing, duplicates collapse, newest record wins per field). No account reads another's saved data.
- [ ] **02.4** (agent) Size and load-time measured on a long session's worth of fixture data; caps set (starting points in research §4: under 1 MB per account) and enforced.
- [ ] **02.6** (agent) Recorded facts outrank the shipped ones at runtime: an overlay over the facts database (01), caches cleared when it changes, tested.
- [ ] **02.7** (product-owner) In game: probes 1, 2 and 6 (research §3): UnitGUID at a quest window in the open world and a dungeon; on a boat, a zeppelin, a lift and the tram; after a hearthstone and a mage portal. Report the `/hb recorder probe` lines.
- [ ] **02.5** (product-owner) Play a session with the recorder on (farming as usual); report the export's size and anything odd.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-21, 1, 02.0: pre-mortem PM-5..PM-8 written; design agreed with the reviewer: cells per continent (decision D010), no in-game export file (D011).
- 2026-12-21, 2, 02.1: GuideRecorder.lua (part "guiderecorder", off by default) keeps HaploBoxDB.guideRecords (v 1): quest givers from QUEST_DETAIL and turn-ins from QUEST_COMPLETE confirmed by QUEST_TURNED_IN for the same quest, NPC or object only from a readable Creature or GameObject GUID of the window's own token; shares kept as such; per observation the race ID, class ID, faction and level; objective places only on a rise against a baseline of the same index, type and amount; NPC and object places and window services; places merged within 0.01 of the map, 8 kept. MinimapMath.PlayerMapPosition now returns nil for a hidden or out-of-range value. Verified by tests/test_guiderecorder.lua (6) and the full run.
- 2026-12-21, 3, 02.1 review fixes: objective places kept per identity (goals["index:type:amount"]), a changed objective starts its own list; the pending turn-in is cleared by an offer, an accept or a removal of that quest, and QUEST_TURNED_IN without a window keeps only who took it; QUEST_ACCEPTED is a baseline and an observation; every fact and place carries a stamp { time, build index } into records.builds; saved records of another version are left untouched and nothing is recorded; damaged places are dropped before use; map IDs must be finite and positive, a hidden instance state gives no position.
- 2026-12-21, 4, 02.1 review fixes: a place merges only with one of the same build, so each place's position comes from one build; saved places are checked (map ID, 0-1 coordinates, whole count, time and a known build) before use; NPC and object IDs must be whole and positive; the pending turn-in survives the quest's removal (a hand-in may remove it first; probe 1 in 02.7 logs the order).
- 2026-12-21, 5, 02.2: walked ground in records.cells[continent]["cx:cy"] (20-yard cells of world yards, floor), value = direction bits (E 1, NE 2, N 4, NW 8, W 16, SW 32, S 64, SE 128; world x north, world y west) + 256 x the day; a bit only for a step from one on-foot sample to the next into a neighbour cell, with the player's own speed above 0 and the move within 1.25 x the larger speed x the time + 3 yards (MinimapMath.Walked, shared with the guide arrow, whose crossings and walks now also break on such a move and on LOADING_SCREEN_DISABLED); MinimapMath.OnFoot moved from GuideArrow. `/hb recorder probe` prints the quest events in order with the unit's kind, moves with own speed 0 or beyond it, and loading-screen jumps (for 02.7). Caps follow in 02.4. Verified by tests/test_guiderecorder.lua (10) and test_guidearrow.lua (47).
- 2026-12-21, 6, 02.2 review fixes: MinimapMath.Walked also fails over 3 s between samples, and a negative or hidden speed is not known; OnFoot also excludes a vehicle. The guide arrow now adds a walk point or a crossing only on a walked move (unknown speed included: no step), a crossing only while moving, and a walk starts at the move's first sample; it resets on PLAYER_ENTERING_WORLD too. A cell walked into is kept (directions 0) so a one-way end stays usable; each cell's value carries its build index and day (mask + 256 x build + 65536 x day). Probe lines show fixed labels for hidden or missing quest IDs and GUIDs and allow-listed GUID kinds only. Tests: recorder 10, arrow 47; full run 2209/2209.
- 2026-12-21, 7, 02.2 review fixes: with both speeds 0 a move of more than 0.5 yards is a ride (no slack); the arrow starts a walk only on a move, a stop inside a walk keeps it; PLAYER_DEAD resets both. A cell's build and day are its last visit; its directions are the union of all visits (bounds and reindexing of the build byte: 02.4).
