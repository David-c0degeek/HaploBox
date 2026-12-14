# 08 - Guides With The Multibox Mode

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
HaploBox's own guide steps, generated at runtime from the installed QuestieDB (chains, levels, zones, coordinates), plus HaploBox's own hand-written fixes and routes where the generated order is poor; a multibox-friendly mode that keeps the team on the same step (escort steps as in 02). Zygor ideas only.

## Integration analysis
Seeds from research (§2, §6): Zygor (proprietary): ideas only (step types, the arrow, multibox sync); QuestieDB chains (preQuestSingle, preQuestGroup, nextQuestInChain) and coordinates at runtime; the tracker (03) and pins (04) to show the current step.

## Boxes
- [x] **08.1** (agent) Pre-mortem for guides: PM-* risks with Plan refs (a poor generated order, the team split across steps, QuestieDB gaps).
- [x] **08.2** (agent) Design note: the step model (accept, turn in, kill, collect, go to, fly; ideas from Zygor's step types), how the order is generated from QuestieDB (level band, zone, chains, distance), the file format of HaploBox's own fixes and routes (MIT, in the repo), and the multibox-friendly mode (a step advances when every toon has done it; escort steps use 02.3). Written to the plan, owner agrees in 08.3.
- [x] **08.3** (product-owner) Agree the step model and the multibox mode.
- [x] **08.4** (agent) Generator and current step: the leader's current step from its level, zone, quest log and turned-in quests; the game's super-track or waypoint as the arrow. Tests with a QuestieDB stub.
- [x] **08.5** (agent) Guide view in the tracker (03): current step, the next few, skip.
- [x] **08.6** (agent) Multibox mode: the step waits for the team (02.2) and shows who is behind.
- [ ] **08.7** (product-owner) After 09.5 (D010). Trial run: a zone with the team on the generated guide; note each poor step (where, what was wrong) in manual-actions.md or the chat.
- [ ] **08.8** (agent) First fixes and routes from the 08.7 notes, as data in the repo.
- [ ] **08.9** (product-owner) After 09.5 (D010). In game: the same zone with the fixes; then Zygor is uninstalled.

## Design note (08.2)

For the owner to agree in 08.3. Zygor is used for ideas only (its step kinds and its party sync); no Zygor text, data, art or arrow is used. QuestieDB is read at runtime only, through QuestDB.lua and QuestTargets.lua (PM-16).

### 1. Steps
A step is one thing to do, with an optional place on a map:

| Kind | Done when | Place |
|---|---|---|
| accept | the quest is in the log or already turned in | its giver (QuestTargets) |
| do | every objective of the quest is finished (kill, collect, use, interact or event, as QuestieDB lists them) | the objective spawns |
| turn in | the quest is turned in (C_QuestLog.IsQuestFlaggedCompleted) | its turn-in NPC or object |
| go to | the player is within a set distance of the place | from a hand-written route |
| fly | the player is within a set distance of the destination place (Flights.lua keeps no arrival record, so this works like go to) | the departure flight master |

A step without a place shows as text with no arrow (PM-16).

### 2. One shared check: can this toon take this quest?
`HB.QuestDB.Available(questID, who)` is a pure function in QuestDB.lua. It does not depend on the map or its release gate.

> As built (08.4): the giver pins (04.5) shipped this check first, as QuestTargets' race, class, level and gate checks behind `T.Givers`. The guide calls `T.Givers` with the band as a level range and keeps only quests whose required level the toon has; there is no separate `Available`. Repeatable quests are left out of the guide. Hand-written data (section 4: `Guides/<Zone>.lua`, go-to and fly steps) waits for 08.8, when the first data exists; skips come with the Skip button in 08.5. The arrow also takes the game's own pick of a quest from the guide's last step (the game super-tracks a quest it just accepted) as the guide's, so the arrow keeps following the steps.
- **Inputs** (`who`): level, race, class, faction, and the toon's quests in the log and turned in.
- **Fields read**:
  - requiredLevel, requiredMaxLevel, requiredRaces and requiredClasses;
  - prerequisites (Q.Prerequisites: all and any);
  - exclusiveTo: none of these taken or turned in;
  - breadcrumbForQuestId: a breadcrumb whose target is already taken is not offered;
  - availableUntilCompleted.
- **Answer**: true, false, or nil when not known.
  - Any requirement HaploBox cannot read, or does not check (skill, reputation, spell), gives nil.
  - nil is never offered (PM-14).

The guide ships this check first. The giver pins (04.5) reuse it when their gate (04.4) clears; they do not get a second copy.

### 3. The order, generated
1. **Quest index.** Built once per session when the guide first needs it.
   - QuestieDB's GetAllIds, grouped by zoneOrSort. A positive value is an AreaID; a negative one is a quest-sort with no place, used only through a hand-written route.
   - Each AreaID is turned into a UiMapID through QuestDB.lua's existing AreaID-to-UiMapID table. A quest whose zone maps to no map the client has is left out of the generated order (a route can still name it).
   - The player's map (the UiMapID from UnitKit's player position) is compared only with these mapped UiMapIDs.
   - Built a slice at a time across frames, so the game does not stutter (PM-9).
2. **Candidates.** The quests the leader can take (section 2) whose questLevel is in the level band. Proposed band: level - 2 to level + 3, owner to agree.
   - The leader's own log is added too.
3. **Order.**
   - The current zone first.
   - Within it, chains in order: a prerequisite's turn-in before the next quest's accept, and nextQuestInChain kept next to its quest.
   - Then nearest place first from the last step, measured only between places on the same UiMapID (0-1 map units): accept, then do, then turn in, for each quest. Places on other maps follow, map by map, in level order.
   - Quests whose givers are near each other become one accept run. Turn-ins at one NPC become one turn-in run.
4. **Hand-written data wins** (section 4). It can skip quests, set an order, add go-to or fly steps, and give a place QuestieDB lacks.
5. **Recomputed only when an input changes**: a level up, a quest accepted, turned in or removed, or a new zone. Never on a timer or in OnUpdate.

### 4. HaploBox's own fixes and routes
Lua data files in the repo, MIT like the rest of HaploBox: `Guides/<Zone>.lua`, listed in the TOC. Each registers itself:
```lua
HB.GuideData(1519, {                       -- AreaID (Stormwind)
	skip = { 1234 },                       -- never a step
	order = { 60, 47, 106 },               -- these quests in this order, ahead of the generated rest
	after = { [106] = { { kind = "fly", text = "Fly to Lakeshire",   -- extra steps after a quest's turn-in
		from = { map = 1453, x = 0.71, y = 0.73 }, to = { map = 1433, x = 0.30, y = 0.59 } } } },
	place = { [47] = { giver = { map = 1429, x = 0.41, y = 0.65 } } }, -- a place QuestieDB lacks
})
```
A fly step always carries both places: from (the arrow) and to (done). A go-to step carries one place, at. A test checks every file against this shape: known quest IDs, maps that exist, points in 0-1. The 08.7 trial notes become entries here (08.8).

### 5. The current step and the arrow
- **Each step has a stable ID**: its kind and quest ID ("turnin:106"), the kind and sorted quest IDs for a run ("accept:47,60"), or the route's zone and position for a hand-written step ("route:1519:3"). A new order keeps the same IDs for the same steps.
- **Solo (multibox mode off)**: the current step is the first step of the order that is not done for this toon.
- **Team (multibox mode on)**: see section 6. The current step is pinned by its ID.
- **The arrow**, set only when the step changes, and only when the player has not picked another target since (PM-17):
  - the quest's super-track (C_SuperTrack.SetSuperTrackedQuestID) when the quest is in the log;
  - otherwise a user waypoint on the step's place (C_Map.SetUserWaypoint, then C_SuperTrack.SetSuperTrackedUserWaypoint).
- **While Zygor is loaded**, the guide's arrow is off and says so once, as pickup does (01).
- **Go-to and fly steps** are checked only while one is current: on ZONE_CHANGED_NEW_AREA and PLAYER_CONTROL_GAINED (a landing), and by a position check throttled like the minimap pins. The check is the player's map and position against the step's place.

### 6. The multibox mode
1. **The team queue.** In the multibox mode the leader keeps a queue of step IDs, and its head is the current step.
   - A new order (a level up, a quest turned in) never drops or reorders a step already in the queue. It stays even when the leader has done it and it left the leader's new order. New steps from the new order join at the end, in their order.
   - A step leaves the queue only when its barrier clears (below) or the player skips it.
   - For example, the leader turns in two queued quests before a follower turns in the first. Both stay; the team clears the first, then the second. 08.6 tests this case.
2. **Asking the team.** The leader asks each team toon in the group about the pinned step.
   - The request is a short addon request with an ID and a reply window, as for escort readiness (02.3).
   - It is asked again on a new head of the queue, on a roster change, and when a toon's quest report changes (TeamQuestsChanged, sent on its quest events and on TeamQuests' periodic refresh).
   - A toon that left the group no longer counts; a toon that joined is asked.
   - A reply that is missing, late, refused or for another request leaves that toon unknown (PM-15).
3. **What a toon answers**, worked out on the toon itself:
   - quest steps: in the log, objectives finished, turned in. A toon that is ahead counts as done.
   - go to and fly: these are the leader's own steps. The leader's position decides them, and the followers follow the leader. (Owner question 5.)
   - cannot take it: only for reasons playing cannot change: race, class, faction, too high a level (requiredMaxLevel), or the other quest of an exclusive pair already taken. A missing prerequisite or too low a level is not a reason: that toon is behind. (Owner question 6.)
4. **The barrier.** The head of the queue clears when every toon in the group answered done or cannot take it.
   - An unknown toon shows as behind, never done.
   - The view names the toons that are behind.
3. Escort steps wait for 02.3's readiness before the accept step, then follow 02's confirm.
4. **The guide never accepts, completes or turns in anything itself.** Pickup and team share (01) do what the player has switched on.

### 7. The view and the switch
- **View**: a Guide section in the quest tracker (03) shows the current step, the next three, a Skip button and, in the multibox mode, who is behind.
- **Skips**: kept per character (HaploBoxCharDB).
- **Switches**: a new part "Guides", off by default, and a setting for the multibox mode.

### 8. For the owner (08.3)

Answered 2026-12-09:
1. The level band is level - 2 to level + 3: yes.
2. Team mode waits for every toon: yes.
3. Train steps: no. The train kind is dropped from the step table and from the team replies.
4. Skips: "yes", taken as the proposal: per character.
5. Go-to and fly steps are decided by the leader's position: yes.
6. A toon that can never take a quest counts as done: yes.

The questions as asked:
1. The level band: level - 2 to level + 3?
2. The multibox mode: wait for every toon (proposed), or only show who is behind?
3. Should train steps (a visit to the class trainer when spells are waiting) be in the guide?
4. Should skips be kept per character (proposed), or for the whole team?
5. In the multibox mode, should go-to and fly steps be decided by the leader's position alone (proposed), with the followers following?
6. Should a toon that cannot take a quest for good (race, class, faction, too high a level, the other quest of a pair taken) count as done for the team barrier (proposed)? A missing prerequisite or too low a level never counts as done.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide), 2026-12-10: Guide.lua, TeamAsk.lua: one `stepId` for runs, rest-of-run steps and do steps; `G.Current` removed (tests read `Steps()[1]`); TeamAsk's GroupChanged and OnMessage made local; the header lists every rebuild and the team queue; misplaced comments moved; TeamAsk's ask fields named.
- [x] Captain Hindsight review recorded (below)
- [ ] Verdict is `CLOSE`

**Keep:** steps worked out from QuestieDB with no copied guide data; the team queue asks the toons, never guesses.
**Fix before closing:** 08.7 trial, 08.8 fixes, 08.9.
**Record:** nothing new.
**Risk:** step order in a real zone untested (08.7).
**Verdict:** DO NOT CLOSE (08.7-08.9 open).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 08.1: pre-mortem PM-14 (poor generated order, ineligible quests), PM-15 (the team split across steps), PM-16 (QuestieDB gaps), PM-17 (the arrow fighting the player or another addon), with guardrails and Plan refs 08.2-08.8. Doc only.
- 2026-12-09, 2, 08.2: design note written (steps, the shared Available check delivered by the guide first and reused by the giver pins, generation from QuestieDB's index by level band, zone, chains and distance, the Guides/<Zone>.lua data format, the arrow, the multibox mode with fresh replies, the view and switches, four questions for the owner). Doc only; waits for 08.3.
- 2026-12-09, 3, 08.2: review round 1: stable step IDs and a pinned team step that a new order does not move (cleared only by a complete fresh reply set or Skip); go-to and fly decided by the leader's position, train by each toon's own count; cannot-take only for reasons playing cannot change; AreaID turned into UiMapID before any zone or distance comparison; owner questions 5 and 6.
- 2026-12-09, 4, 08.2: review round 2: a team queue (steps leave only when their barrier clears or are skipped; a new order only appends), with the two-quests-ahead case for 08.6; fly steps carry from and to places; go-to and fly checked on zone change, landing and a throttled position check; the re-ask triggers for quest and train evidence named.
- 2026-12-09, 5, 08.3: owner answers recorded in the design note: band level-2..+3, wait for every toon, no train steps, skips per character, go-to and fly by the leader's position, cannot-take counts as done.
- 2026-12-10, 6, 08.4: Guide.lua (part "guides", off by default): steps from QuestTargets (T.Givers with a range style level-2..+3, required level at most the toon's, repeatables left out; T.Quests for do and turn-in), the toon's map first nearest-first, other maps by level, places-less steps last; accept runs for givers within 0.03 map units, turn-in runs per NPC; stable IDs; worked out on the quest targets' change and ZONE_CHANGED_NEW_AREA. Arrow on a new head step: SetSuperTrackedQuestID for a quest in the log, else a user waypoint; left alone when the player tracks another quest or moved the waypoint (GetUserWaypoint compared with the last set point); the game's auto pick of a quest from the last step counts as the guide's; off with Zygor loaded, said once. T.Givers keeps one list per style (the pins and the guide ask for different windows) and gives the required level. Contract guide-arrow. README Guides bullet. Test helper giverDB moved to tests/helpers.lua. Tests: off by default, band, order and runs, do/turn-in and turn-in run, recompute triggers, arrow (waypoint, quest, auto pick, player's quest, player's waypoint, same step), Zygor.
- 2026-12-10, 7, 08.4: review round 1: a step without a place sets no arrow and takes away the guide's own arrow and pin (clear: the quest only when it is the guide's, the pin only when it is the guide's); the stored user waypoint is checked before every pin write whatever holds the arrow, so a pin of the player's stays while a quest holds the arrow; the guide's last pin is kept per character (HaploBoxCharDB.guidePoint), so after a reload it is still the guide's and moves on (found while testing: it was taken for the player's and blocked every later pin). C_Map.ClearUserWaypoint joins guide-arrow. Tests: no-place step, the guide's pin and the game's pick cleared, the player's pin while a quest holds the arrow, reload.
- 2026-12-10, 8, 08.4: review round 2: the ownership check runs on the first write too (no bypass on a fresh load), and the quest the guide pointed at is kept per character like its pin (HaploBoxCharDB.guideQuest), so after a reload the guide's own target is still its own and a quest the player picked stays; no steps left clears the guide's own arrow and pin like a step with no place, and resets the head so the same step can come back. Tests: reload with the guide's quest and with the player's, no steps left and back.
- 2026-12-10, 9, 08.5: the tracker's Guide section (with the guides part on, where the tracker shows): a header, the current step ("Take: A, B", "Do: A", "Hand in: A", every quest's title in a run) with a Skip button, the next three in grey; the tracker shows with guide steps and nothing watched; a step line of a quest in the log clicks as a quest line. Skips per character and per quest and kind (HaploBoxCharDB.guideSkips), dropped before runs form; Skip rebuilds at once (the arrow follows); /hb guide unskip clears them. Guide notifies GuideChanged after each build. Tests: section and next three, Skip with reload and unskip, a skipped quest out of its run, a guide line reused as a watched line (width, click, no Skip), no section with the part off.
- 2026-12-10, 10, 08.5: review round 1: the current step's row button is narrowed with its text, so its click area ends where Skip starts; a reused row gets its full width back. Tests assert both.
- 2026-12-10, 11, 08.6: team mode (setting guideTeam, default on, the leader in a group with team toons): a queue of step IDs (a new order appends, refreshes queued steps still in it, drops skipped ones; a step the leader finished stays); the head asked with kind V through the new shared HB.TeamAsk (TeamAsk.lua, extracted from Escorts.lua, whose J wire format is unchanged and whose tests pass as before); each toon answers done / cannot (QuestTargets.CannotTake: race, class, faction, requiredMaxLevel, an exclusive quest taken or done) / behind / unknown, a run combined; the head pops when the leader and every team toon in the group are done or cannot; an ask whose evidence changed while open (the leader's own state, a toon's quest report for the head's quests) is stale and asked again; roster and lead changes ask again. Runs capped at 8 quests so an ask fits one message. Tracker: "Asking the team" / "Waiting for: names". Escort steps: the accept step of a group-start quest is marked "(escort)"; the escort check already runs at the NPC (02.3), so no extra wait. Tests: a toon's answers, barrier and names, two steps ahead in order, stale ask, run split, a toon leaving, Skip, mode off, escort mark; escort tests unchanged.
- 2026-12-10, 12, 08.6: review round 1 (the seat moved to agy; each finding checked against the code before the fix): a run taken or handed in a quest at a time no longer queues its rest again (enqueue drops quests already queued for their kind and re-IDs what is left); questState uses QuestTargets.TurnedIn (a quest turned in this session counts before the game flags it), an unreadable log index is unknown, and an index must be above 0 (also for the arrow's inLog); the waiting names are tied to the group they were asked in and drop with the team mode; an answer refuses quest 0 and more than a run holds; code-rules lists TurnedIn and CannotTake. Tests: a run handed in and taken one quest at a time, a turn-in before the game flags it, the bounds, the names after a roster change.
