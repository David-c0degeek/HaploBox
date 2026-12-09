# 04 - Map Pins And Tooltips

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
Full Questie-style pins: quest givers, objectives and turn-ins on the world map and minimap, and objective lines on tooltips, from the installed QuestieDB read at runtime, plus the team layer.

## Integration analysis
Seeds from research (§2, §6): Nodes.lua pins on the minimap and world map; WorldMap.lua; QuestieDB's API docs invite runtime use but ask for a hard dependency (docs/api.md:5-14); an optional dependency is a proposed deviation: verify load order, LibQuestieDB.RequireContract and the fallback when it is missing before adopting it.
Seeds (00.8): Nodes.lua has minimap pins only (its maths and pin pool are the minimap reuse candidate); the world map pins are new (a data provider, after the 04.3 probe); WorldMap.lua; research §3.3 (data providers, MapCanvasSecureUtil); QuestieDB docs/api.md (hard dependency asked for: the optional use is the recorded deviation in §1).

## Boxes
- [x] **04.1** (agent) Pre-mortem for map pins and tooltips: PM-* risks with Plan refs (map canvas taint, QuestieDB contract change, load order).
- [x] **04.2** (agent) The QuestieDB reader (02.1) extended with givers, objective places and turn-ins; missing or another contract: the part says so and stays off for that data. Tests with the stub from 02.1, missing, wrong contract.
- [x] **04.3** (agent) Probe unit: one HaploBox world map data provider pin on Forever (template inheriting the canvas pin), printing nothing secure; checked for taint by the owner (04.4).
- [ ] **04.4** (product-owner) In game: type `/hb mapprobe` on the leader (open the world map once first if it says the map is not loaded), then open the map with the probe pin at your position, in and out of combat; in combat also click on the map (zoom, another zone) and open a quest from the map; report every `map probe:` line, any blocked or error message, and whether the map kept working. Type `/hb mapprobe` again to remove it.
- [ ] **04.5** (agent) World map pins (QuestieDB's objective order is not the quest log's order: an objective entry is matched to the game's objective by kind and text, with QuestieDB's ObjectiveFirst hints, and an entry that cannot be matched never marks a toon done; a spell objective's item, when it has one, is placed through its drop sources): quest givers of available quests (by level), objectives of the quests in the log, turn-ins; game atlases for icons (Questie's art is GPL); filters in the settings. Tests: pins per kind, filters, a quest done removes its pins.
- [ ] **04.6** (agent) Minimap pins with Nodes.lua's maths (the same corner rules on the square map). Tests reuse the Nodes cases.
- [ ] **04.7** (agent) Tooltips: objective lines on unit, item and object tooltips, through the tooltip rules in docs/design-notes.md. Tests: a mob for a quest in the log, an item, none.
- [ ] **04.8** (agent) Team layer: a pin shows which toons still need that objective (02.2).
- [ ] **04.9** (product-owner) In game with Questie disabled and QuestieDB kept, after a cold login (log out to the character screen, then in): pins at once, tooltips and the team layer; givers and objectives in Mulgore, Eastern Plaguelands, Redridge or Stormwind sit where the game shows them; after a pass, uninstall Questie (keep QuestieDB).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 04.1: pre-mortem for 04 recorded in pre-mortem.md as PM-6 (map canvas taint), PM-7 (pin coordinates on Forever), PM-8 (QuestieDB contract, value semantics and eligibility), PM-9 (cost), PM-10 (secret tooltip values), each with Plan refs and a guardrail; evidence from QuestieDB docs/api.md, docs/forever.md and the design notes. Doc only, no code.
- 2026-12-09, 2, 04.1: review round 1: PM-7 adds the client-map check, -1,-1 and 0,0, and the separate 0-100 to 0-1 step; PM-8 adds the cold-login load-order case (OptionalDeps, LibQuestieDB published while QuestieDB loads, looked up at read time); PM-9 adds stale eligibility and team labels, linked to 04.8; 04.9 gains the cold login and the moved zones.
- 2026-12-09, 3, 04.2: QuestDB.lua reads QuestieDB at call time (library, entity per kind, Status: ok, missing, contract, maps); Givers, TurnIns, ItemSources as ID lists; Objectives one entry per objective in QuestieDB's order (creature, object, item, kill credit with all its NPCs, spell with its item, area from triggerEnd, hidden objectives with their index and references), a bad row makes the whole answer not known; Spawns resolve AreaID to UiMapID through QuestieDB's base and override zone tables (Lua source run with no globals, numbers only), keep only maps the client has, leave out -1,-1, keep 0,0, divide by 100 once. Tests: lists, malformed list, mixed objectives fixture, spawns and maps, missing / refused / unreadable tables, QuestieDB appearing late; 1416/1416, lint 0.
- 2026-12-09, 4, 04.2: review round 1: Status also checks the quest, NPC, object and item readers and answers "shape" when one is missing or malformed; tested.
- 2026-12-09, 5, 04.3: probe unit: MapPinProbe.lua (module mapprobe, /hb mapprobe toggles) and MapPinProbe.xml (HaploBox's first XML: virtual pin template on MapCanvasPinMixin); a provider from MapCanvasDataProviderMixin added to WorldMapFrame, drawn once by the word (adding does not draw), RemoveAllData releases only its template, off removes the provider; logs the map and combat state on each draw, a missing position, blocked or forbidden HaploBox actions, and a map not loaded yet as inconclusive. Stubs: CreateFromMixins, MapCanvasDataProviderMixin; the test canvas mirrors Forever's add/remove callbacks. Tests 3; 1422/1422, lint 0. To remove with the 04.4 decision: MapPinProbe.lua, MapPinProbe.xml, their toc lines, the mapprobe tests, and the stubs CreateFromMixins and MapCanvasDataProviderMixin unless 04.5 uses them.
