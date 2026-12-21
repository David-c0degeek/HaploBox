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
- [ ] **02.1** (agent) Recorder part (off by default, on on the owner's PC): facts seen while playing, per character, with time and build.
- [ ] **02.2** (agent) Walked ground as grid cells per zone with the observed on-foot moves between cells (directed; never adjacency guessed from visited cells, since a wall, a ledge or a one-way drop can sit between neighbours); flights, swimming, falling, death, teleports and instance jumps are not moves (GuideArrow's current rules); capped in size. The crossings and walked ways in GuideArrow's tables are kept as evidence.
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
