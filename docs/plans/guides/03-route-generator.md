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

## Route rules (03.1)
1. The step model stays: accept runs (givers within RUN of the run's first giver), do steps, turn-in runs (one NPC); ids, skips, the team queue and the picker are unchanged.
2. Visits: steps within RUN = 60 yards of a visit's anchor on one map are one visit; anchors are taken in map, level and step order. Inside a visit: turn-ins, then accepts, then do steps (a turn-in can open the chain's next quest at the same NPC).
3. Travel cost: straight-line yards between two places on one continent (MinimapMath.WorldPos, read once per place per working out); unknown on another continent or a map with no world position. Subject 04's walk graph replaces this one function (03.5).
4. Order: the toon's map (or the picked zone) first, nearest visit (by its anchor) next from where the toon stands, then from the last step of the visit before (a picked zone elsewhere: from its lowest-level visit); then each other map, entered at its visit nearest the last stop, the map with the nearest such visit next; maps with no known cost by lowest level, then map ID; last the steps without a place, by level. Dungeon picks keep their order (accepts, inside, hand-ins).
5. Team (03.3): with the team mode on, in an accept run the quests the leader's automatic share takes come first, then the ones each toon takes at the giver itself (HB.Quests.NotShared: a known group start, or an item start with unknown flags), and the run points at its first quest's giver; a group start marks its step "(escort)"; with the team mode on the leader's queue waits until every team toon has done the step or can never do it (unchanged).
6. Chains: an accept step waits while a predecessor (a quest whose nextQuestInChain, as the source states it, names it) is among the guide's own quests, offered or taken; a predecessor the toon cannot take holds nothing; links that loop hold nothing. Eligibility, uncertainty marks and automation are untouched.

## Route checks (03.4)
tests/test_guide_routes.lua follows the guide on the shipped facts through one band per zone (Human: Elwynn Forest 1-12, Westfall 9-20; Orc: Durotar 1-12, The Barrens 10-25): each first step on the zone is done as the game would see it (accept into the log, do completes it, turn-in hands it in; with a full log of 20 the first other step), until the first step lies off the zone; a step cap of 600 fails the test. Asserted: every step's place is a point the facts give its quest (givers, turn-in NPCs or objects, objective places, the objective's NPC, object or item sources); a chain's next quest is taken only after the one before is handed in; no quest the facts deny the race; each zone takes and hands in quests; at least one chain link is followed. The numbers of each run are printed.

## Boxes
- [x] **03.1** (agent) Route rules written down (order of runs; travel cost straight-line until subject 04's graph exists), with tests per faction.
- [x] **03.2** (agent) Generator in Guide.lua's step model; zone and level-band picks keep working.
- [x] **03.3** (agent) Multibox mode: shared pickups first, party-accept and escort steps flagged, the team waits at the same step.
- [x] **03.4** (agent) A guide per zone band for both factions generated and checked against the facts: every chain in order, every step at a known place or marked unknown, never a step the facts cannot support.
- [ ] **03.5** (agent) After subject 04: the generator uses the walk graph's travel costs; the guides are generated again and an integration test compares order and total travel before and after.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-21, 1, 03.1 + 03.2: route rules above in Guide.lua (costs, visits, tour, order, chainHeld); RUN in yards (60, the old 0.03 map units on a 3000 x 2000 yard zone). Tests (guide 78): turn-in before accept at one place for an Alliance and a Horde toon; other maps entered from the near side, a map without world positions last; chain holds for a taken and an offered predecessor, none for a loop or an out-of-reach predecessor, released after the turn-in. Each rule's test fails with its line removed. The test stub now maps race 2 (Orc).
- 2026-12-21, 2, 03.1 + 03.2 review fixes: the tour measures from the last step of each visit; own-facts route tests (Alliance and Horde, an Orc-only quest, every listed quest uncertain, hand-in before the offer at G3) and an own-facts chain test (taken and offered predecessors, release after the turn-in); a last-stop test. Guide tests 82.
- 2026-12-21, 3, 03.3: sharedFirst orders each accept run (shared quests first, then group starts and item starts in their order; the step points at the first). The escort mark and the team queue were already there and keep their tests. Test: a run of a group start, an item start and a plain quest in team mode gives 3,1,2, marked. Guide tests 83.
- 2026-12-21, 4, 03.3 review fixes: the share rule is Quests.lua's own (HB.Quests.NotShared, extracted beside itemQuest); runs keep each quest's giver place (places) and the reordered run points at its first quest's giver; the order applies only with the team mode on. Tests: team run 3,4,1,2 at quest 3's giver (a known non-group item start shared), solo run unchanged. Guide tests 84.
- 2026-12-21, 5, 03.3 review fixes: the shared-first order runs inside the working out (team flag) before the route, so the route goes to the run's real first giver; a queued run split by unqueued keeps each quest's place and points at its first. Tests: a level-up split points at the new quest's giver; a run whose shared giver is farther than another place comes after it. Guide tests 86.
- 2026-12-21, 6, 03.4: shipped-facts route runs (tests/test_guide_routes.lua). They found that QuestTargets left out a logged quest whose objectives the source does not state (talk-to quests; the facts and QuestieDB both give nil): no turn-in step, and its chain's next quest was offered while it was in the log (138-139, 6541-6543, 1517-1518, 91745-91752). read() now lists a quest the source knows with no records then; a quest it does not know stays out. Runs: Elwynn 151 steps (69 accepts, 52 done, 50 turn-ins, 18 without a known place), Westfall 39 (25, 16, 16, 0), Durotar 125 (64, 44, 44, 10), Barrens 83 (52, 32, 32, 0); no full-log skips; 28 s. Guide tests 87.
- 2026-12-21, 7, 03.4 review fix: a quest listed without stated objectives is not cached, so a read that failed is tried again at the next log update (test: objectives unreadable at first, then read: the do step gets its place). Guide tests 88.
- 2026-12-21, 8, 03.4 review fix: the simulation is strict: an accept must not be in the log or handed in, a do step must be an open quest of the log, a hand-in a complete one; with a full log only an on-zone (or placeless) other step is taken, and quests a full log held back and never took are counted. Runs: Elwynn 151 steps (69 accepts, 52 done, 50 turn-ins, 18 without a known place), Westfall 39 (25, 16, 16, 0), Durotar 130 (65, 46, 46, 12), Barrens 186 (83, 72, 64, 22); none held back.
