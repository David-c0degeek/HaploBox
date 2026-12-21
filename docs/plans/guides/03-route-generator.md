# 03 - Route Generator

## Goal
Guide steps ordered per zone and level band for each faction from the facts database: accept, do and turn-in runs grouped by place, chains in order, the multibox mode from the Questing plan, and the shared step model the profession paths (Extras 03) also use.

## Integration analysis
TBD in 00.2/00.8: Guide.lua already builds steps from quest targets nearest-first; this subject replaces the ordering with a computed route, keeping Guide's step model, picker, team queue and the window, tracker and arrow that read it.

## Boxes
- [ ] **03.1** (agent) Route rules written down (order of runs, travel cost from subject 04's graph when present, straight lines before it), with tests per faction.
- [ ] **03.2** (agent) Generator in Guide.lua's step model; zone and level-band picks keep working.
- [ ] **03.3** (agent) Multibox mode: shared pickups first, party-accept and escort steps flagged, the team waits at the same step.
- [ ] **03.4** (agent) A guide per zone band for both factions generated and checked against the facts (every step reachable, every chain in order).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
