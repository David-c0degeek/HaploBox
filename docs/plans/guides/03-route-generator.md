# 03 - Route Generator

## Goal
Guide steps ordered per zone and level band for each faction from the facts database: accept, do and turn-in runs grouped by place, chains in order, the multibox mode from the Questing plan, and the shared step model the profession paths (Extras 03) also use.

## Integration analysis
- **Existing code:** Guide.lua builds steps at runtime from the quest targets: accept, do and turn-in steps, grouped runs, nearest first on the toon's map, a zone pick and a level band, the team queue (research §2). GuideWindow, the tracker, the quest log's Guide page and GuideArrow read HB.Guide.
- **Behaviour to preserve:** the step model and its readers, the picker, the team queue and Skip.
- **Reuse / extend:** the ordering inside Guide.lua is replaced by the route rules; the step model is extended only where a rule needs a field (Extras 03.4 shares it).
- **Not duplicated:** no second step model or window.
- **Integration point:** Guide.lua's ordering function.
- **Fit:** D007 (runtime, per toon); §6.29.
- **Risks:** a route that looks worse than nearest-first; travel costs before subject 04 are straight lines.

## Boxes
- [ ] **03.1** (agent) Route rules written down (order of runs; travel cost straight-line until subject 04's graph exists), with tests per faction.
- [ ] **03.2** (agent) Generator in Guide.lua's step model; zone and level-band picks keep working.
- [ ] **03.3** (agent) Multibox mode: shared pickups first, party-accept and escort steps flagged, the team waits at the same step.
- [ ] **03.4** (agent) A guide per zone band for both factions generated and checked against the facts: every chain in order, every step at a known place or marked unknown, never a step the facts cannot support.
- [ ] **03.5** (agent) After subject 04: the generator uses the walk graph's travel costs; the guides are generated again and an integration test compares order and total travel before and after.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
