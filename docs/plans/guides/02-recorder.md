# 02 - Recorder And Team Merge

## Goal
Each toon records what it sees while it plays: quest givers and turn-ins with their positions, objective places (kills, loot, objects used), NPC and object positions, flight masters, and where it walked as coarse grid cells. Recordings merge across the account's toons and between the team's accounts, and feed subjects 01.4 and 04 (D003: evidence, not routes).

## Integration analysis
TBD in 00.2/00.8: GuideArrow already learns zone crossings and walked ways (HaploBoxDB.guideCrossings, guidePaths); ProfessionRecords.lua is the pattern for per-character records; Desk's on-disk merge or team messages carry them between accounts.

## Boxes
- [ ] **02.1** (agent) Recorder part (off by default, on on the owner's PC): facts seen while playing, per character, with time and build.
- [ ] **02.2** (agent) Walked ground as grid cells per zone (not raw trails), capped in size; crossings and walked ways folded in from GuideArrow's tables.
- [ ] **02.3** (agent) Merge between toons and accounts; duplicates collapse; a /hb command exports the merged set for the build script.
- [ ] **02.4** (agent) Size and load-time check after a long session's worth of fixture data.
- [ ] **02.5** (product-owner) Play a session with the recorder on (farming as usual); report the export's size and anything odd.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
