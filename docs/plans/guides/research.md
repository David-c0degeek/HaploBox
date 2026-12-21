# Guides plan: research (subject 00)

Research for subject 00 (boxes 00.1, 00.2, 00.4-00.7, questions for 00.9). Written 2026-12-21.
Citations: `file:line` in this working tree (D:/repos/HaploBox-dev, branch all-in-one, HEAD 43a2240),
or a repository URL with its pinned commit. `[unverified]` marks what could not be checked.
Downloads were cloned into fresh folders under C:/Users/David/AppData/Local/Temp/claude/guides-research/
and read with `python -I` only. No excluded source was opened (Guides-Plan §6.20).

Note: the localmind recall tools were not available in this session; nothing was recalled from it.

---

## §1 Sources and licences (box 00.1)

### Summary

| Source | Repo and pinned commit | Licence file | Data carries the licence? | Forever data now | Verdict |
|---|---|---|---|---|---|
| ForeverQuestDB | github.com/Sempson/ForeverQuestDB @ de856ea939519d6f28d5233e89a190e5f8598d44 (2026-11-21) | `LICENSE` (CC0 1.0 Universal, full text) | Yes: whole repo; submitters tick "I agree this data can be published in ForeverQuestDB under the license in this repository" (`.github/ISSUE_TEMPLATE/submit-quest-data.yml`) | **None agreed.** `data/quests.json`, `npcs.json`, `objects.json`, `fishing.json` are each `{}` (4 bytes); `data/stats.json` says players 1, quests 0 | Allowed, but empty today |
| EG Link output | github.com/JIVESCORP/eg-link-output-wowf @ b0d2b4e293834cf6113b69d29aa71dfd959bb6da (2026-12-20) | `LICENSE` (CC BY 4.0, full text); `README.md` "License" | Yes: `data/index.json` has `license` and `attribution`; every data file's `meta` has `license: "CC BY 4.0"` and `attribution` (e.g. `data/wowf/1.60.1.71542/npcs.json` meta) | Rich: 26 live builds (`data/wowf/1.60.1.70205` .. `71542`) | Main source |
| pfQuest | github.com/shagu/pfQuest @ 104f35678ca39ab1fb78b655f815cc7016f5e0c8 (2025-08-25) | `LICENSE` (MIT, "Copyright (c) 2017-2021 Eric Mauser (Shagu)") | Only by the repo-level LICENSE: `db/*.lua` carry no header of their own. Provenance: `README.md:6` "The vanilla version is powered by the database of VMaNGOS"; `toolbox/README.md:12` extractor reads VMaNGOS (vanilla) and CMaNGOS (TBC) | **None.** Vanilla 1.12 and TBC only; no Forever file or TOC (grep "forever" hits only quest text in `db/*/quests*.lua`) | Allowed by D001; provenance risk, see below |
| pfQuest-turtle | github.com/shagu/pfQuest-turtle @ 0bc7bf4e55d8867a065354da6f386461255e4801 | `LICENSE` (MIT, 2021) | Repo-level only; `README.md` says the data comes from the Turtle-WoW team's database | None (Turtle WoW, not Forever) | Reject: no Forever facts |
| Forever client (runtime) | APIs: D:/repos/HaploBox-refs/clones/wow-ui-source-forever @ 733304ddcbc8d5253be566457fd2e95f59985d76 ("1.60.1 (71346)", 2026-12-09) | n/a (game) | n/a | What the client answers at runtime | Allowed (D001) |
| Forever client tables via wago.tools | Precedent: `tools/flight_data.py:1-17`, `FlightData.lua:1-7` ("game data, used as facts") | wago.tools terms [unverified] | n/a | TaxiNodes, TaxiPath, TaxiPathNode already used | Allowed by precedent; same rule for any new client table |

### Client table ChrRaces (for 01.1)
- Source: wago.tools, `https://wago.tools/db2/ChrRaces/csv?build=1.60.1.71542` (product wowf), the same source and route tools/flight_data.py uses for TaxiNodes, TaxiPath and TaxiPathNode. It serves the WoW Forever client's own DB2 tables; used as game facts, as FlightData.lua already is. No licence is asserted on the table; only the race ID to PlayableRaceBit pairs are used, read at build time and not shipped as a table.
- Checked 2026-12-21: the bits EG Link's race masks use (DATASETS.md quests.<locale>, raceMask: "Each bit is a race's ChrRaces.PlayableRaceBit") match this table: Human 0, Orc 1, Dwarf 2, Night Elf 3, Undead 4, Tauren 5, Gnome 6, Troll 7, Goblin 8, Blood Elf 9, Draenei 10, and High Order Skyborne 32, Windshaper Skyborne 33 (above 32 bits, so masks are decoded in the build, never as a Lua number).

### ForeverQuestDB details
- Format: player exports, one line per fact, `~`-separated, header `FQSDATA4~1.60.1~<build>~<locale>`
  (`pending/a377190ce9fc2c02-8.txt:1`). Kinds: `Q` quest (id, title, giver kind and id, ender kind and id,
  quests done before, level, lowest player level seen), `G` objective (quest, index, text, npc, spots
  `uiMap:x:y;...`), `N` NPC, `O` object, `F` fishing, `M` money (`scripts/merge.py`, `read()`).
- A fact enters `data/` only when two players report it (`scripts/merge.py` `MIN_PLAYERS = 2`; README
  "How data is accepted"). Positions are grouped in cells of 0.02 map units (`CELL = 0.02`).
- `pending/` holds 6 files from one contributor hash (a377190ce9fc2c02), builds 70790 and 71037:
  506 Q, 261 G, 928 N, 96 O, 8 F lines. By the repo's own rule these are not agreed facts.
- Positions are UiMapID with 0-1 coordinates, the same frame HaploBox uses.
- Attribution: none required by CC0. Credit anyway (plan §7 gate: README Credits name it).
- May ship: anything in `data/` (CC0). Recommendation: the build reads `data/` only, never `pending/`.

### EG Link output details
- Credit line, verbatim from `README.md` "License" and every file's `meta.attribution`:
  "Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0."
  README adds: "Say so if you changed the data." CC BY 4.0 §3(a)(1)(B) also asks to indicate changes.
  Proposed README Credits line: "Quest, NPC, object and flight facts: data from Efficient Games
  (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/);
  filtered, merged across client builds and converted to Lua by HaploBox."
- Scope of the licence (README "Game content"): it covers Efficient Games' selection, structure,
  compilation and player observations. Names and in-game text stay Blizzard's property. Quest text is
  out of this plan's scope anyway (Guides-Plan §1).
- Layout (`DATASETS.md` "Layout"): `data/<product>/<clientBuild>/<dataset>.json`. `wowf` is the live
  game; `wow_classic_beta` is the beta (13 builds). **A build folder holds only what was recorded on
  that build** (`DATASETS.md` "Layout"), so the facts build must merge builds, newest first.
- Combining rules (`DATASETS.md` "How contributions are combined"): counts add, facts take the newest
  value, sets are unions, positions kept one per 5 yards, every record has `sources`.
- Repo size 482 MB; the newest build folder is 24 MB; one build's `quests.enUS.json` is ~6 MB.
- May ship: the facts (IDs, levels, masks, positions, giver and turn-in links, prerequisites, flight
  nodes and times), with the credit line. Not: quest text, gossip or broadcast text (out of scope).

### pfQuest details and the provenance risk
- Format: Lua tables `pfDB["quests"]["data"][id] = { lvl, min, race, class, pre, start = {U,O,I},
  end = {U,O}, obj = {U,O,I,A}, close, skill, event }` (`db/quests.lua`; key counts: start 4,258,
  end 4,259, obj 2,634, pre 2,399, class 825, race 626, close 283, skill 144, event 342).
  Units and objects: `coords = { {x%, y%, zoneID, respawn} }` with `zoneID` an AreaTable zone
  (`db/units.lua`, `db/objects.lua`). Items: `U`/`O` drop %, `V` vendors, `R` (`db/items.lua`).
  Services: `db/meta.lua` lists auctioneer, banker, battlemaster, flight, innkeeper, mailbox,
  meetingstone, repair, spirithealer, stablemaster, vendor, chests, herbs, mines, rares, fish.
- Sizes: `db/quests.lua` 957 KB, `db/units.lua` 3.6 MB, `db/objects.lua` 2.6 MB, `db/items.lua`
  5.7 MB, `db/enUS/quests.lua` 2.2 MB (text, not wanted).
- Risk: the data was extracted from VMaNGOS (vanilla) and CMaNGOS (TBC) databases. Their GitHub
  licences: vmangos/core GPL-2.0, cmangos/classic-db GPL-3.0 (GitHub API, 2026-12-21). pfQuest's MIT
  file covers the repo, and the data files carry no separate notice. Plain facts (IDs, levels,
  coordinates) are usually not protected, but this is a legal judgement, not a fact we can verify
  [unverified]. D001 accepted pfQuest as MIT; owner question Q6 asks whether that stands.
- Attribution: MIT notice. Ship `Licenses/pfQuest-LICENSE.txt` and a README Credits line, as for
  InFlight (`README.md:546`).

### Rules carried in from the authoritative docs
- No GPL or unlicensed source, no Zygor-derived data, no author contact (Guides-Plan §4 D001, D004).
- No compatibility code before the first stable release (docs/roadmap.md:129, P017). WoW Forever only
  (docs/roadmap.md:132, P020). Refactor backlog first (docs/roadmap.md:130, P018).
- Secret values: never compute with or save them (docs/design-notes.md:447 S-1, :450 S-4). No combat
  log (docs/design-notes.md:451 S-5). Check Blizzard behaviour in the Forever UI source (:453 S-7).
- Every game touch point is tagged and checked (docs/code-rules.md:159 "Blizzard touch points").

---

## §2 Prior-art map (box 00.2)

### QuestDB.lua: every public call, its callers, the QuestieDB fields it reads, and what nil means

QuestDB.lua reads LibQuestieDB at runtime only, never copies it (`QuestDB.lua:1-8`). Every answer is nil
("not known") when QuestieDB is missing, of another contract, or has no record (`QuestDB.lua:17-25`).
Static answers are kept per ID while the same LibQuestieDB table stays loaded (`QuestDB.lua:63-82`).
Callers found with `rg` over `*.lua`, tests excluded.

| Call (QuestDB.lua line) | Reads | Callers | nil / unknown means to the caller |
|---|---|---|---|
| HasBit (36) | nothing (helper) | QuestTargets.lua:234,235,308; TownServices.lua:103,105,109,226 | n/a |
| IsID (39) | nothing (helper) | Guide.lua:169; QuestLog.lua:148; Quests.lua:339; QuestTargets.lua:293,329 | n/a |
| StartsForGroup (119) | Quest `questFlags` bits 1 and 2 (105-111) | Escorts.lua:128; Guide.lua:271; QuestLog.lua:151; Quests.lua:289,291,298,465,629 | nil: not known. Quests.lua then leaves the pickup to the player (Quests.lua:285-312); Guide marks no escort (`== true`) |
| IsRaid (127) | `questFlags` bit 64 | Guide.lua:239 | nil counts as not raid (`~= true`) |
| ProvidesItem (135) | `sourceItemId` | Quests.lua:289 | nil: not known; pickup not automatic |
| Prerequisites (147) | `preQuestGroup`, `preQuestSingle` | Escorts.lua:36 | nil: not known |
| Status (193) | library, readers, Support ZoneDB area-to-map tables | QuestTargets.lua:131 | not "ok": no quest is read (QuestTargets.lua:131) |
| Dungeons (237) | Support ZoneDB `private.dungeons` (name, other areas, entrances), `areaIdToUiMapId` | Guide.lua:180; QuestLog.lua:200 | nil: "Dungeons: QuestieDB's dungeon list not found" (QuestLog.lua:307) |
| Name (297) | `name` of Npc/Object/Item/Quest; dungeon names | GuideArrow.lua:508,515; GuideWindow.lua:32,36; QuestPins.lua:336; QuestTargets.lua:114,145,307,406; TownServices.lua:322 | nil: caller falls back (T.Title, zone name) |
| Spawns (312) | Npc/Object `spawns` (area -> points), converted to UiMap 0-1 (266-293) | QuestTargets.lua:33; TownServices.lua:323 | nil: retried on the next change (QuestTargets.lua:27-37) |
| ForMyFaction (362) | Npc `friendlyToFaction`; Object `factionID` + Support QuestieDB `factionTemplate` (322-357) | QuestTargets.lua:299; TownServices.lua:282,306,313,318 | unknown: kept |
| Givers (391, memo) | Quest `startedBy` {npcs, objects, items} | QuestTargets.lua:297 | nil: quest not offered as a take step |
| TurnIns (392) | Quest `finishedBy` {npcs, objects} | QuestTargets.lua:122 | nil: no turn-in place; retried |
| NpcFlagBits (397) | `Enum.npcFlags` (contract 4) | TownServices.lua:180,221 | nil: no NPC walk; services from flags missing |
| NpcIDs (405) | `Npc.GetAllIds` | TownServices.lua:180 | nil: no NPC walk |
| Services (414) | Npc `npcFlags`, `subName` | TownServices.lua:100,225 | nil: NPC skipped |
| ItemIDs (425) | `Item.GetAllIds` | TownServices.lua:189 | nil: no item walk |
| ItemSale (434) | Item `vendors`, `class`, `subClass`, `requiredLevel` (434-447) | TownServices.lua:123 | nil: item skipped |
| PetFoodItems (452) | Support `PetFood` (contract 5) | TownServices.lua:191,261 | nil: no pet-food kind |
| ObjectsNamed (479) | `Object.IdsByName` (English names) | TownServices.lua:306 | nil: no mailbox or meeting stone pins |
| QuestIDs (489) | `Quest.GetAllIds` | QuestTargets.lua:288 | nil: no quests to take |
| Basics (524, memo) | `requiredLevel`, `questLevel`, `requiredMaxLevel`, `requiredRaces`, `requiredClasses` | QuestTargets.lua:294,404,447 | nil: quest not listed |
| Level (529) | via Basics | Guide.lua:64; QuestPins.lua:356 | nil: caller's fallback level |
| Gates (546, memo) | `availableStartingWith`, `availableUntilCompleted`, `disabledByQuest`, `nextQuestInChain`, `parentQuest`, `breadcrumbForQuestId`, `specialFlags`, `zoneOrSort`, `exclusiveTo`, pre lists; "unchecked" when `requiredSkill`, `requiredRanks`, rep, `requiredSourceItems`, `requiredSpell`, `requiredSpecialization` set (536-563) | Guide.lua:233; QuestTargets.lua:295,422,448 | nil: quest not offered; chain ends |
| Details (569) | `objectivesText`, `reputationReward`, `breadcrumbs`, `zoneOrSort` | GuideWindow.lua:67; QuestPins.lua:678 | nil: no Shift details |
| Items (596) | `sourceItemId`, `requiredSourceItems`, objectives' items | GuideWindow.lua:153 | nil: no item list |
| RaceMask (624) | `Enum.raceMaskById` (contract 3) | QuestTargets.lua:203 | nil: me() is nil, no quest counts as takeable |
| ItemSources (633, memo) | Item `npcDrops`, `objectDrops` | QuestTargets.lua:105,301 | nil: retried; drop places missing |
| Objectives (661) | Quest `objectives` groups 1-3, 5 (kill credit), 6 (spell), `triggerEnd`, `extraObjectives` | QuestTargets.lua:132 | nil: quest has no records (no pins, no do-step place) |

The fact kinds 00.2 names map onto these calls: NPC flags and services (NpcFlagBits, Services),
vendors and pet food (ItemSale, PetFoodItems), faction templates (ForMyFaction), dungeon areas and
entrances (Dungeons), the object name index (ObjectsNamed), prerequisites (Prerequisites, Gates),
objectives (Objectives, Items), holidays (QuestTargets.lua:245-250: `HB.Holidays.HolidayOf(questID, g.zoneOrSort)`, so they depend on Gates' `zoneOrSort`), profession sources (Gates' "unchecked" `requiredSkill`).

### Direct LibQuestieDB uses (cache keys)
- QuestTargets.lua:152-156: `cache`, `spawns` and `giversStale` are dropped when `rawget(_G,
  "LibQuestieDB")` is another table (`cacheLib`). Per-quest cache key: quest ID (QuestTargets.lua:17);
  places cache key `"<kind>:<id>"` (QuestTargets.lua:27-37).
- TownServices.lua:137-141: `fresh()` drops `found`, `walks`, `places`, `pendingItems` when the
  LibQuestieDB table changes (`lib`, TownServices.lua:46). Walks are keyed by name `npc` / `item`
  (TownServices.lua:177-195), 2,000 IDs a frame (TownServices.lua:44).
- QuestDB.lua:66-82: memo store reset when LibQuestieDB changes (`keptOf`).
- All three use the LibQuestieDB table identity as the cache key. A shipped facts table never changes
  at runtime, so these resets become dead code when QuestieDB goes (orphan check for subject 01).

### Guide.lua step model
- A step: `{ kind = "accept" | "do" | "turnin", quests, titles, questID, title, level, place }`
  (Guide.lua:152-154); `place = { map, x, y, kind, id }`. Step ID `"<kind>:<sorted quest ids>"`
  (Guide.lua:66-72). Extra fields: `escort` (Guide.lua:271), `dungeon` (Guide.lua:289).
- Steps come from QuestTargets: `T.Givers(band)` for accepts (Guide.lua:268-274), `T.Quests()` for do
  and turn-in steps (Guide.lua:275-292).
- Ordering: on-map steps nearest-neighbour from the player, then the map by level, then other maps by
  their lowest level, then steps without a place (Guide.lua:103-150). Accepts within RUN = 0.03 map
  units join one run of at most 8 (Guide.lua:36-38, 74-96, 293). Band: 2 below to 3 above
  (Guide.lua:36, 249-252).
- Per-character state: `guidePick`, `guideSkips`, `guidePoint`, `guideQuest` (Guide.lua:158-162,
  197, 319-322). Team queue over comm kind `O` (Guide.lua:625, 852).
- Zygor guard: no game arrow while ZygorGuidesViewerForever is loaded (Guide.lua:39, 381-386).
- This is the runtime ordering subject 03 replaces or feeds; the step shape is what the window,
  tracker and arrow read.

### GuideArrow.lua: guideCrossings and guidePaths
- Movement rule (GuideArrow.lua:77-83): a sample counts as on foot only when IsFlying, IsSwimming,
  IsFalling, IsInInstance, UnitOnTaxi and UnitIsDeadOrGhost all answer false; a state the client does
  not give counts as not walking. Excluded: flying, swimming, falling, instances, taxis, dead/ghost.
  **Not excluded: boats, zeppelins, lifts and the tram** (the player stands on a moving transport; none
  of these calls says so) [unverified in game]. Teleports and loading screens break the chain only by
  the gap rules below.
- Sampling: every SAMPLE = 1 s (GuideArrow.lua:35, 609). World coordinates from
  `HB.MinimapMath.WorldPos` (C_Map.GetWorldPosFromMapPos, MinimapMath.lua:13-14).
- `HaploBoxDB.guideCrossings` (account-wide, GuideArrow.lua:104-108): `[continent]["a:b"] = { {ax, ay,
  bx, by, n} }`, zones a < b, a point inside each zone. Learned when two on-foot samples in different
  zones are at most CROSS_GAP = 3 s and CROSS_REACH = 60 yd apart; points within MERGE = 40 yd merge
  (running mean, `n` counts walks); at most PER_PAIR = 4 per pair, the least walked dropped
  (GuideArrow.lua:32-35, 115-140, 216-218).
- `HaploBoxDB.guidePaths` (account-wide, GuideArrow.lua:142-146): `[zone] = { chain, pts = { x1, y1,
  chain1, ... } }`, world yards rounded to 0.1. A point every SPACING = 10 yd; a chain continues while
  samples are at most CHAIN_GAP = 3 s and CHAIN_REACH = 40 yd apart; CAP = 800 points per zone, oldest
  out (GuideArrow.lua:59-63, 149-168). Only with the setting guideArrowPaths on (GuideArrow.lua:150).
- Use: within a zone, one chain only, entered and left within REACH = 30 yd (GuideArrow.lua:170-209);
  zone to zone, Dijkstra over crossings (GuideArrow.lua:223-274); ships and teleports from a hand-set
  table (GuideArrow.lua:41-58); flights through known nodes (GuideArrow.lua:344-421).
- `/hb guidearrow forget` clears both tables (GuideArrow.lua:612-618).
- Gap for subject 04: chains are never joined into a graph (by design, GuideArrow.lua:6-7), so a
  farmed zone gives many disjoint loops; this is what the walk graph replaces.

### Flights.lua and FlightData.lua
- Follow the leader's flight by node name over comm kind `P` (Flights.lua:21-25, 363); node list from
  the flight map (NumTaxiNodes/TaxiNodeName/TaxiNodeGetType, else C_TaxiMap.GetAllTaxiNodes)
  (Flights.lua:29-55).
- Measured flight times per route kept account-wide in `HaploBoxDB.flightBase` (Flights.lua:127-130).
- `FlightData.lua`: leg lengths from the client's TaxiNodes, TaxiPath, TaxiPathNode tables (build
  1.60.1.71309 via wago.tools) and InFlight's measured times (MIT) (FlightData.lua:1-7), built by
  `tools/flight_data.py`. This is the existing "facts build script" pattern subject 01 should follow.
- Known nodes per toon: C_TaxiMap.GetTaxiNodesForMap with `isUndiscovered == false`
  (GuideArrow.lua:347-372).

### ProfessionRecords.lua: a per-character recorder
- Off by default (ProfessionRecords.lua:9-14). Saves to `HaploBoxCharDB.profRecords`
  (ProfessionRecords.lua:21-24). Each read adds, never removes; each record keeps the skill and time
  last seen (ProfessionRecords.lua:1-5, 40-51). Reads only when the window is still the one asked
  for and out of combat (ProfessionRecords.lua:56-60). Touch points tagged `blizzard:
  tradeskill-records` (ProfessionRecords.lua:27, 42, 55).
- Pattern for subject 02: additive records, last-seen stamps, guards before each read.

### Cross-account channels
- Desk on-disk merge (desk/src/HaploBoxDesk/ItemMerge.cs:7-16; desk/README.md:254-282): writes only
  `HaploBoxItems` in each account's `SavedVariables/HaploBox.lua`, only while no WoW client runs, a
  team entry replaced only by a newer one, backup kept as `HaploBox.lua.desk-backup`. Extending it to
  recordings means C# work; the plan struck Desk work (Guides-Plan §6.2-6.4).
- Team messages: `Module:RegisterComm` (Core.lua:1834), `HB.SendLane` (Core.lua:468); one message
  holds at most 255 bytes, long text at most 10 pieces (Core.lua:1277-1280). Precedent for sharing
  observations with the leader: Nodes.lua whispers finds to the leader only (Nodes.lua:15-17,
  1127-1128).
- HaploBoxDB is per account. The guide arrow's recordings already live there (GuideArrow.lua:104, 142),
  so every toon of one account shares them without any merge.

---

## §3 Forever APIs (box 00.4)

Checked in wow-ui-source-forever @ 733304dd (1.60.1 build 71346), folder
`Interface/AddOns/Blizzard_APIDocumentationGenerated` (short: `Gen/`).

| Need | API | Where | Notes |
|---|---|---|---|
| Player map position | C_Map.GetPlayerMapPosition(uiMapID, unit) | Gen/MapDocumentation.lua:437-451 | "Only works for the player and party members"; vector2, nilable. HB uses it (MinimapMath.lua:39-42) |
| Map to world | C_Map.GetWorldPosFromMapPos(uiMapID, vec2) -> continentID, vec2 | Gen/MapDocumentation.lua:506-521 | Used (MinimapMath.lua:13-14; QuestPins.lua:548) |
| World to map | C_Map.GetMapPosFromWorldPos(continentID, vec2, override?) | Gen/MapDocumentation.lua:381-397 | For drawing graph nodes back on maps |
| Map rects, sizes | C_Map.GetMapRectOnMap, C_Map.GetMapWorldSize | Gen/MapDocumentation.lua:400-417, 420 | Zone-to-continent transforms |
| Map at a point | C_Map.GetMapInfoAtPosition | Gen/MapDocumentation.lua:328 | Assign a world point to a zone |
| Elevation | UnitPosition(unit) -> x, y, z, mapID | Gen/UnitDocumentation.lua:2714-2729 | Only source of Z. Restrictions (instances, secrets) not documented: **probe** |
| Phases | UnitPhaseReason(unit) | Gen/UnitDocumentation.lua:2651-2664 | For other units only; no player phase call found: **probe** whether phasing matters on Forever |
| Exploration | C_MapExplorationInfo.GetExploredAreaIDsAtPosition, GetExploredMapTextures | Gen/MapExplorationDocumentation.lua:11, 27 | Optional: explored areas as "walkable" evidence |
| Movement states | IsFlying, IsFalling, IsSubmerged, IsSwimming | Gen/UnitDocumentation.lua:420, 405, 450, 465 | Present |
| Speed | GetUnitSpeed | Gen/UnitDocumentation.lua:335 | Can tell a transport: position moves while own speed is 0: **probe** |
| Taxi | UnitOnTaxi | Gen/UnitDocumentation.lua:2570 | Present |
| Mounted, indoors | IsMounted, IsIndoors, IsFlyableArea | Gen/PlayerScriptDocumentation.lua:1399, 1342, 1306 | Present |
| Instance | IsInInstance -> bool, type | Gen/InstanceDocumentation.lua:170-177 | Present |
| Death | UnitIsDeadOrGhost; PLAYER_DEAD, PLAYER_ALIVE, PLAYER_UNGHOST | Gen/UnitDocumentation.lua:1931; Gen/DeathInfoDocumentation.lua:131, 125, 147 | Ghost runs excluded already |
| Teleport, loading | LOADING_SCREEN_DISABLED, PLAYER_ENTERING_WORLD | Gen/LoadingScreenDocumentation.lua:17; Gen/SystemDocumentation.lua:136 | Break a chain on these; also on a position jump |
| Zone change | ZONE_CHANGED, ZONE_CHANGED_NEW_AREA | Gen/MapDocumentation.lua:653, 665 | |
| Taxi nodes known per toon | C_TaxiMap.GetTaxiNodesForMap(uiMapID): nodeID, position, name, faction, isUndiscovered | Gen/TaxiMapDocumentation.lua:27-41, 113-126 | Used (GuideArrow.lua:347-372). "isUndiscovered" per toon: **probe** that it is per character |
| Taxi at a master | C_TaxiMap.GetAllTaxiNodes(uiMapID): state, slotIndex | Gen/TaxiMapDocumentation.lua:11-24, 127-142 | TAXIMAP_OPENED/CLOSED, TAXI_NODE_STATUS_CHANGED (:59-82) |
| Taxi, old calls | NumTaxiNodes, TaxiNodeName, TaxiNodeGetType, GetNumRoutes, TaxiGetNodeSlot, GetTaxiMapID | not documented; used by Blizzard's own frames: Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:54, 66, 138; Blizzard_FlightMap/FM_FlightPathDataProvider.lua:74-76; Blizzard_FlightMap.lua:87 | Exist on Forever; flight times: measure (Flights.lua does) |
| Faction of nodes | Enum.FlightPathFaction Neutral 0, Horde 1, Alliance 2 | Gen/TaxiMapDocumentation.lua:88-98 | |
| Quest log | C_QuestLog.GetInfo, GetLogIndexForQuestID, GetQuestIDForLogIndex, IsOnQuest | Gen/QuestLogDocumentation.lua:191, 206, 395, 825 | Used |
| Quest objectives | C_QuestLog.GetQuestObjectives(questID): text, type, finished, numFulfilled, numRequired, objectiveType | Gen/QuestLogDocumentation.lua:477-490, 1581-1591 | Record a position when numFulfilled rises |
| Done quests | C_QuestLog.IsQuestFlaggedCompleted, GetAllCompletedQuestIDs | Gen/QuestLogDocumentation.lua:916, 116 | Prerequisite learning as EG does |
| Quest titles | C_QuestLog.GetTitleForQuestID, RequestLoadQuestByID, QUEST_DATA_LOAD_RESULT | Gen/QuestLogDocumentation.lua:668, 1219, 1338 | Titles at runtime: nothing to ship |
| Quest difficulty | GetQuestDifficultyLevel, IsQuestTrivial | Gen/QuestLogDocumentation.lua:380, 1021 | |
| Accept, turn-in | QUEST_ACCEPTED, QUEST_TURNED_IN (questID, xpReward, moneyReward), QUEST_REMOVED | Gen/QuestLogDocumentation.lua:1312, 1393-1403, 1385 | XP per turn-in for the facts |
| Giver at the window | QUEST_DETAIL, QUEST_COMPLETE, QUEST_GREETING, GOSSIP_SHOW; UnitGUID("npc"); GetQuestID() | Gen/QuestLogDocumentation.lua:1349, 1332; Gen/QuestOfferDocumentation.lua:85; Gen/GossipInfoDocumentation.lua:277; Gen/UnitDocumentation.lua:1241-1254; GetQuestID used at Blizzard_BoostTutorial/Blizzard_TutorialLogic.lua:1962 (undocumented) | UnitGUID is `SecretWhenUnitIdentityRestricted` (:1243): S-1 applies. EG reports NPC identity hidden inside instances (eglink DATASETS.md "npcs", `hidden`). **Probe** open world and instances |
| Dungeon entrances | C_EncounterJournal.GetDungeonEntrancesForMap | Gen/EncounterJournalDocumentation.lua:26 | Could replace QuestieDB's entrance table: **probe** that Forever returns them |
| Area POIs | C_AreaPoiInfo.GetAreaPOIForMap | Gen/AreaPoiInfoDocumentation.lua:11 | Optional |

In-game probes to add (each goes to the subject that needs it):
1. 02: UnitGUID("npc") at QUEST_DETAIL and QUEST_COMPLETE, open world and dungeon: plain or secret?
   GetQuestID() present? An object giver's GUID type?
2. 02/04: on a boat, zeppelin, lift and the Deeprun Tram: what IsFlying, IsSwimming, UnitOnTaxi and
   GetUnitSpeed say while the position moves. Expected: all false and speed 0, so trails need a
   transport rule (position speed above run speed with own speed 0).
3. 04: UnitPosition outside and inside an instance: values, secret or nil; is Z useful for bridges
   and caves?
4. 04: C_TaxiMap.GetTaxiNodesForMap `isUndiscovered` on two toons of one account with different
   known nodes (per character, not per account).
5. 01: C_EncounterJournal.GetDungeonEntrancesForMap on a zone with a dungeon (Westfall, The Barrens).
6. 02: GetPlayerMapPosition after a hearthstone and a mage portal: does a chain break cleanly
   (LOADING_SCREEN_DISABLED fired, position jump)?

---

## §4 Source comparison (box 00.5)

Counts are the union over all 26 `data/wowf` builds of EG Link @ b0d2b4e2, computed with
`python -I` scripts on the clone; pfQuest counts are top-level keys of its vanilla `db/*.lua`.

### Size and coverage

| Measure | EG Link (wowf, all builds) | ForeverQuestDB data/ | pfQuest vanilla |
|---|---|---|---|
| Quests described by the server (`quests.enUS`) | 5,790 (all with level and raceMask; 4,292 with objectives; 5,713 with zone or category) | 0 | 4,433 |
| Quests the server answers per side (`quest_scan`) | 5,402 described; 5,378 for Alliance scans, 5,387 for Horde | 0 | n/a |
| Quests seen offered / taken at an NPC or object | 2,583 / 2,534 (2,318 both) | 0 | start 4,258 / end 4,259 |
| Giver NPCs / giver objects with positions | 1,092 / 113 | 0 | units 10,385 and objects 8,985 with coords |
| Quests given or ended inside instances (`hidden`) | 101 | 0 | in start/end |
| Quests with prerequisites learned | 1,611 | 0 | `pre` on 2,399 |
| Quests with objective positions (`objectives`) | 1,402 | 0 | via obj -> unit coords |
| NPC / object details (names, titles, types) | 10,094 / 8,799 | 0 | names in `db/enUS` |
| Objects walked up to (herbs, mailboxes) | 1,625 | 0 | meta lists |
| Flight masters / routes | 62 / 895 | 0 | meta `flight` |

- Overlap: 3,796 quest IDs are in both EG Link and pfQuest. 1,994 EG Link quests are not in pfQuest;
  1,946 of them have IDs above 10,000 (range up to 100,363), levels spread 1-60, in new zones such as
  areas 16591, 16593, 16611 (e.g. 92415 "Remember That I Love You", level 22). **These are Forever's own
  quests; pfQuest cannot cover them.** 637 pfQuest quests are not seen by EG Link yet.
- EG Link's NPCs: 1,767 of 2,252 are in pfQuest's units; objects 146 of 243.
- EG Link is uneven by faction. Top maps by giver quests: 2548 (145), 1413 The Barrens (140), 2521
  (124), 1434 Stranglethorn (119), 1420 Tirisfal (106), 1458 Undercity (105), 2482 (102), 1429
  Elwynn (95), 1454 Orgrimmar (84), 1453 Stormwind (83), 1411 Durotar (79). Horde NPCs outnumber
  Alliance ones on most shared maps. Maps 2548, 2521, 2482: names not checked [unverified].
- Sources per record are low: most newest-build datasets have 6-9 contributing players
  (`data/index.json`), many records 1.

### Per fact kind

| Fact kind | EG Link | ForeverQuestDB | pfQuest | Client at runtime | Gap |
|---|---|---|---|---|---|
| Quest basics: level, min level | `quests.<locale>` level, minLevel | Q level, lowest level seen | lvl, min | GetQuestDifficultyLevel for logged quests | none for 5,790 |
| Faction, race | raceMask (16 hex digits), quest_scan per side, npcs `side` | N faction | race | UnitFactionGroup, UnitRace | none |
| Class limit | **no class field** in `quests.<locale>` (DATASETS.md "quests.<locale>") | none | class (825 quests) | only once offered | Forever-new quests: class limit unknown |
| Givers, turn-ins | npcs/objects `offers` and `takes`; `startItemId` | Q giver and ender | start/end U, O, I | UnitGUID("npc") at the window (probe) | ~3,200 quests have no seen giver yet |
| Objectives | `objectives` (type, objectId, amount), `itemDrops` | G (text, npc, spots) | obj U, O, I, A | C_QuestLog.GetQuestObjectives | none for 4,292 |
| Objective places | `objectives` positions where a count went up; `creatures` where they die; `loot` positions; `item_uses` | G spots | unit and object coords (AreaTable zone, percent) | position at a count rise | coords need AreaTable-to-UiMap conversion for pfQuest |
| Items, drops, vendors | `loot` (chance per source, quest drops), `vendors`, `creature_details` questItems | N sells | items U, O drop %, V vendors | C_Item info for class, subclass, level | ItemSale's `requiredLevel` from the client at runtime [unverified] |
| Chains, prerequisites | `quest_prerequisites` (intersection of what every accepting character had done: real prerequisites plus noise that shrinks), `nextQuestId` | Q "after" (same method, per player intersection) | pre, close (exclusive group), event, skill | IsQuestFlaggedCompleted | exclusive groups, breadcrumbs, availableUntilCompleted: pfQuest `close` only, vanilla only |
| NPC services | npcs `interactions` (Merchant, Trainer, TaxiNode, Binder, Banker ...), `trainers`, `vendors`, `flights.masters`; creature title | N title, offers (vendor ...) | meta lists | npc flags not readable without the unit | none |
| Objects | npcs `objects`, `approached`, `object_details` | O | objects coords, meta mailbox, meetingstone, herbs, mines | none | none |
| Dungeons | `hidden` (by instance map ID), `encounters` | none | units coords in instance zones | GetDungeonEntrancesForMap (probe) | entrances: client or recordings |
| Flights | `flights` masters, routes, hops, seconds, costs | none | meta flight | GetTaxiNodesForMap | FlightData.lua already covers legs and times |
| Pet food, profession caps | `hunter_pets` diet, `game_rules` professionCaps | none | none | none | pet food types: [unverified] |
| XP | `turn_ins` xp per level; quest `rewards` xpDifficulty, multiplier | M money | none | QUEST_TURNED_IN xpReward | none |

### Sample records

ForeverQuestDB (pending, one line each):
```
Q~9~The Killing Fields~npc~233~npc~233~46,59,176,...~15~14
G~9~1~Harvest Watcher slain~114~1436:0.386:0.51;1436:0.535:0.345
N~6928~Innkeeper Grosk~~30~30~Innkeeper~Horde~~
```
EG Link (`data/wowf/1.60.1.71542/npcs.json`, `npcs["66"]`):
```
{"interactions":["Merchant"],"lastSeen":"2026-12-19","levels":[10],"name":"Tharynn Bouden",
 "positions":[{"instance":0,"mapX":0.4191,"mapY":0.6709,"uiMap":1429,"worldX":-9492.5,"worldY":80.9}],
 "side":"Alliance","sources":1,"windows":2}
```
pfQuest (`db/quests.lua`, quest 5; `db/units.lua` unit 2):
```
[5] = { ["end"] = { ["U"] = { 272 } }, ["lvl"] = 20, ["min"] = 17, ["pre"] = { 163 }, ["start"] = { ["U"] = { 288 } } },
[2] = { ["coords"] = { [1] = { 46.2, 9.3, 14, 25 } }, ["fac"] = "AH", ["lvl"] = "63" },
```

### Precedence (field by field, after D009)

Sources that ship: **own recordings > EG Link > ForeverQuestDB (`data/` only)**. pfQuest ships nothing and decides nothing: no value, gate, route or tie-break comes from it (D009). The build report may compare aggregate counts with it (how many quests or prerequisites each side has), without reading any of its facts into the output.

Within EG Link, per field: take the value from the newest build whose record has that field; a field that is missing in a record is not a value, but a field present and empty (an empty list) is a value. Two builds with the field at the same build date: the one with more `sources` wins; still tied, the lower build folder name in sort order, so a rerun picks the same record.

| Field | Rule |
|---|---|
| Quest exists on Forever | EG `quests.<locale>` or `quest_scan.described`, or a recording |
| Level, min level | EG; recordings confirm |
| Races | EG's race mask decoded by the build script into a list of race IDs (never a number in Lua, so no precision loss); missing: unknown |
| Faction | `quest_scan.described[q].factions` (a side's scans got it), recordings (a toon of that side took it) and EG's race mask give positive observations; a positive proves availability only for the side, race and level it was seen at. `noDataFactions` (a side's scans got nothing) is a negative observation, never proof of exclusion: the quest stays unknown for that side unless the race mask, a verified rule, excludes it. Unknown is shown as unknown and never picked up automatically |
| Class | No imported source. A recording (a toon of a class took it) proves that class only; it does not prove the quest is limited to it. Unknown never means "any class": a guide step for such a quest is marked, and nothing is accepted for it automatically |
| Giver, turn-in | recordings > EG offers/takes > FQDB |
| Positions (NPC, object, objective) | recordings > EG positions > FQDB |
| Prerequisites | EG's `before` is "done before by every character seen", which holds real prerequisites and quests those characters happened to share (DATASETS.md, quest_prerequisites); the same few characters can make a short set stable across builds. So it is ordering evidence only, whatever its size or stability: it orders steps and never hides a quest. A hard gate needs a verified requirement: the client saying so, or a recording of the quest refused before and offered after one quest was done |
| Exclusive, breadcrumb | Unknown: no source ships it; recordings (one quest vanished from the log when another was taken) may add it |
| NPC services | EG interactions; recordings |
| Names | Quest titles and objective text from the client at runtime (C_QuestLog), never shipped. NPC and object names are identifiers the current lookups need (QuestDB's Name and ObjectsNamed answers): shipped from EG (enUS) as names, never as quest prose |
| Walkable ground | Recordings only. Explored map area (C_MapExplorationInfo) is not proof of walkability |

The build report lists the source of every shipped field (Guides-Plan §1 Risks).

### Recordings between accounts; ownership; limits
- Each account's HaploBoxDB is shared by its characters already (GuideArrow.lua:104, 142).
- Followers follow the leader, so their trails mostly repeat the leader's. Recording on the leader
  (and any solo character) gives the walk graph without any merge.
- Facts only a follower sees (its own turn-ins, kills) can go to the leader over team messages, as
  Nodes.lua does (Nodes.lua:15-17). Desk's merge needs C# work (ItemMerge.cs:7-16), which the plan
  struck.
- Ownership: each account owns its own records; a merged copy is read-only and replaced by newer.
- Limits today: 800 points per zone (GuideArrow.lua:63), 3 numbers each, about 2,400 numbers per zone.
  Message size 255 bytes (Core.lua:1280). The behaviour harness can measure memory (`allocatedKB`,
  tests/helpers.lua:233). Starting caps, measured and set in 02.4 and 04.3 before those subjects close: graph search under
  5 ms per replan, saved recordings under 1 MB per account, the merged build input under 20 MB
  [unverified: needs 02.5 numbers].
- Team-wide data without cross-account sync (D008): each account's `/hb` export is a file the build
  script reads; the script merges all exports given to it (bounded, idempotent, newest record wins per
  field), so the graph and facts cover the team without one account reading another's saved data.

---

## §5 Capability discovery (box 00.6)

Searches run with `gh search repos` on 2026-12-21: "ForeverQuestDB", "forever quest db", "pfQuest",
"wow forever", "navmesh wow", "namigator", "wow pathfinding", "wow addon travelling salesman quest
route", "Guidelime", "wow classic quest route optimizer".

| Candidate | Licence (checked) | What it offers | Decision |
|---|---|---|---|
| ForeverQuestDB (Sempson) | CC0 | Facts by player vote | **Adopt** as a source; empty today, rerun the build when `data/` fills |
| EG Link output (JIVESCORP) | CC BY 4.0 | Facts for every fact kind | **Adopt** as main source |
| pfQuest (shagu) | MIT | Vanilla facts; `route.lua` (469 lines) sorts points by distance once a second and draws lines (route.lua:13-40, 175-200) | **Cross-check only** (D009): aggregate counts in the build report; no fact ships or decides anything. Route code: **reject** (nearest-point only; Guide.lua already does nearest-neighbour, Guide.lua:120-129) |
| pfQuest-turtle (shagu) | MIT | Turtle WoW data | **Reject**: not Forever |
| namigator (namreeb/namigator) | MIT (GitHub API) | Navmesh pathfinding built from client map files, Alpha to WotLK | **Reject** for now: needs client map files extracted offline; Forever's file format support [unverified]; the plan uses recorded walks (D003) |
| Recast/Detour (recastnavigation) | Zlib | Navmesh library | **Reject**: same input problem; C++ |
| NeverQuestAlone (tommygeoco) @ 5eb98d5c | MIT (code); NOTICE.txt excludes name and art | Forever quest companion; route order by an AI model; `Chains.lua` chains are "the emulator's quest data" (Chains.lua:12-15) | **Reject**: AI routing; chain data from an emulator (likely GPL) |
| Guidelime (max-ri) | none (GitHub API: no licence) | Guide viewer, guide generator | **Reject**: unlicensed |
| Shortest Path Forever (cjber) | GPL-3.0 (search result) | Walks, flights, boats for Forever | **Reject**: GPL; named only, not read |
| OpenXP, Ding, RushForever, forever-quests, BoostedXP | GPL or unlicensed (plan §6.20) | Guides | **Reject**: not read |
| tools/flight_data.py (own) | MIT | Rerunnable build from pinned inputs | **Adopt** as the pattern for the facts build |

Ideas to keep (no code taken): nearest-neighbour plus 2-opt per zone for step order (subject 03);
grid cells for positions as ForeverQuestDB does (`CELL = 0.02`) and EG Link (one per 5 yards);
prerequisites as the intersection of what accepting characters had done (EG Link, FQDB).

---

## §7 Test harness gaps (box 00.7)

What exists: `tests/run.py` runs luacheck and ruff (tests/run.py:96-147), syntax, Blizzard contracts,
wire pins and the behaviour tests in fresh Lua 5.1 states (tests/run.py:230-265). Python unit tests run
only for `tests/blizzard` (tests/run.py:294-298). Saved-file fixtures in
`tests/fixtures/savedvariables/` (tests/run.py:238-240). QuestieDB is stubbed by `questieDB(flags,
contractOk, fields, more)` (tests/stubs.lua:1672-1728) and `giverDB` (tests/helpers.lua:134).
Movement stubs: IsFlying, IsSwimming, IsFalling (tests/stubs.lua:1507-1511), UnitOnTaxi
(tests/stubs.lua:1031), C_TaxiMap.GetTaxiNodesForMap (tests/stubs.lua:1509), GetPlayerMapPosition and
GetWorldPosFromMapPos (tests/stubs.lua:1555-1563).

| Subject | Needs | Gap |
|---|---|---|
| 01 facts DB | Tests for the build script; a repeat-build hash check | run.py has no stage for Python tests of `tools/` (only `tests/blizzard`); `tools/flight_data.py` has no test. Add a `tests/tools/` stage (unittest, stdlib) |
| 01 | Small fixtures of each source format: an EG `quests.enUS.json`, `npcs.json`, `quest_prerequisites.json`, `objectives.json` (two builds, so the newest-build merge is tested); an FQDB `data/quests.json` and one `pending/` file (to prove it is ignored); a pfQuest `quests.lua` and `units.lua` excerpt | none exist; keep each under a few KB, hand-trimmed, with the source and commit in a README as the saved-file fixtures do |
| 01 | The build must not fetch in tests | fixtures read from disk; network only in the real run (as flight_data.py's `get()`) |
| 01 | QuestDB behind the same calls | a stub for the shipped facts table (replacing `questieDB()`), and the Questing tests kept green: among them test_questdb.lua, test_guide.lua, test_townservices.lua, test_questpins.lua, test_quests.lua (files that use the stub: tests/stubs.lua, helpers.lua, test_automation, test_guide, test_guidearrow, test_guidewindow, test_interactglow, test_questdb, test_questlog, test_quests, test_questpins, test_questtips, test_townservices) |
| 02 recorder | Events QUEST_DETAIL, QUEST_ACCEPTED, QUEST_TURNED_IN with `UnitGUID("npc")` and GetQuestID; C_QuestLog.GetQuestObjectives counts rising | the stubs have `questnpc` (tests/stubs.lua:33, 184), GetQuestID (tests/stubs.lua:1644) and C_QuestLog.GetQuestObjectives (tests/stubs.lua:151); no GetUnitSpeed and no LOADING_SCREEN_DISABLED use yet |
| 02 | Transports, teleports, loading screens | stub GetUnitSpeed and LOADING_SCREEN_DISABLED; a moving position with own speed 0 |
| 02 | Size: `allocatedKB` (tests/helpers.lua:233) | a long recorded session fixture (generated in the test) |
| 02 | Saved file round trip | add a fixture with recordings once the format exists (test_saved_fixtures.lua pattern) |
| 03 route generator | Deterministic order tests on a fixture zone | pure Lua or Python, no game API; fixed seed, no randomness |
| 04 native paths | Walk graph from recorded chains; crossings; flights | W.worldOf transforms exist (tests/stubs.lua:1557-1559); add a fixture with two farming loops and one through-walk, and assert the path does not follow a loop |
| all | Cold load with the part off | tests/test_cold_load.lua covers each new part (Guides-Plan §7 gate) |

Baseline: `python tests/run.py` 2168/2168, lint 0, ruff 0, run 2026-12-21 on the same addon tree (the research commits change docs only; box 00.3). The facts build's command and checks are in the plan's §2 (01.1).

---

## §8 Owner questions (for 00.9)

**Q1. Retire QuestieDB?**
- A: Yes. QuestDB.lua reads only the shipped facts table after subject 01; QuestieDB leaves the
  addon (the cache resets in QuestDB.lua:66-82, QuestTargets.lua:152-156 and TownServices.lua:137-141
  go too).
- B: Keep QuestieDB as a runtime fallback for what the facts table lacks.
- C: Keep it until the 05 trials pass, then A.
- Recommendation: **C**. One source at a time keeps the code simple; the trials prove coverage first.

**Q2. Do this plan's trials replace the Questing plan's guide checks (08.7-08.9) and arrow checks
(12.5-12.6)?**
- A: Yes. 05.1 and 05.3 replace 08.7-08.9; 04.5 replaces 12.5; 12.6 (ship the crossings table) moves
  into subject 04. The Questing plan marks them superseded.
- B: No. Run both sets.
- Recommendation: **A**. The old checks test QuestieDB-based steps that subject 01 replaces.

**Q3. Zygor's fate?**
- A: Uninstall after 05.3 passes; remove the Zygor guard (Guide.lua:39, 381-386) and the Zygor
  mention in Quests.lua's help text (Quests.lua:41) in the same change.
- B: Keep Zygor installed for zones our guides do not cover yet.
- Recommendation: **A**, zone by zone if needed: keep it only until both faction bands pass.

**Q4. First zone bands to generate?**
- EG Link's data is densest for The Barrens, Tirisfal, Durotar, Stranglethorn and Elwynn, and
  thinner for Alliance overall (§4).
- A: Horde 1-20 (Durotar, Mulgore or Tirisfal, then The Barrens or Silverpine) and Alliance 1-12
  (Elwynn, then Westfall).
- B: The team's current faction and level band only.
- Recommendation: **B first, then A for the other faction**. Which faction and level is the team
  now?

**Q5. Recordings between accounts: Desk merge or team messages?**
- A: Neither at first. Record on the leader's account (HaploBoxDB is account-wide); followers
  follow the leader, so their trails add little.
- B: Team messages: followers send their facts (turn-ins, objective places) to the leader.
- C: Desk merge of recordings on disk (C# work; the plan struck Desk work).
- Recommendation: **A, then B** if the trials show follower-only facts are missing.

**Q6. pfQuest's data provenance.**
pfQuest is MIT, but its data was extracted from VMaNGOS (GPL-2.0) and CMaNGOS (GPL-3.0) databases
(pfQuest README.md:6; toolbox/README.md:12).
- A: Keep D001: use pfQuest as MIT, only for the fields no Forever source has (class mask, exclusive
  groups) and only for quest IDs EG Link confirms on Forever; ship its MIT notice.
- B: Use pfQuest only as a cross-check in the build report; ship nothing from it.
- C: Drop pfQuest.
- Recommendation: **A**. The facts used are few and plain; record the decision in §4.

---

### Playback (00.8, 2026-12-21)
The owner asked for autopilot and to be stopped only when really needed. Agent defaults, each a plan decision the owner may override: Q1 C, keep QuestieDB until the trials (D005); Q2 and Q3 asked at 05, the Questing checks and Zygor unchanged until then (D006); Q4 no pre-generated bands, the generator runs per toon at runtime (D007); Q5 A then B, no Desk work (D008); Q6 B, pfQuest a cross-check only, the conservative reading of the no-GPL rule (D009).

---

## Blockers and risks found

1. ForeverQuestDB has no agreed data at the pinned commit (`data/*.json` are `{}`). It adds nothing
   until more players submit. Not a blocker: EG Link covers the fact kinds.
2. EG Link has no class mask for quests (DATASETS.md "quests.<locale>"); Forever-new quests (~1,950)
   have no other source for it. A class-only quest may show to the wrong class until recordings say
   otherwise.
3. Trails can include boat, zeppelin, lift and tram rides: the on-foot test (GuideArrow.lua:80-83) does
   not exclude transports. Subject 02 needs a transport rule and probe 2.
4. pfQuest provenance (Q6).
5. EG Link coverage leans Horde; most records have one to nine sources.
