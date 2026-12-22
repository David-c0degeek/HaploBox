# Questing research (subject 00)

Evidence for the Questing plan (roadmap plan 7). Research only: no code was changed.

Paths: **R** = D:/repos/HaploBox-dev; **IX** = D:/repos/HaploBox-refs/index; **CL** = D:/repos/HaploBox-refs/clones; **F** = CL/wow-ui-source-forever/Interface/AddOns (client source at commit d9c22e3, "1.60.1 (71139)", 2026-11-25); **AD** = F/Blizzard_APIDocumentationGenerated; **GAME** = C:/Program Files (x86)/World of Warcraft/_forever_ (read-only).

Marks: **[E]** evidence read in a named file; **[I]** inference, to be checked; **[IX]** taken from the addon index (written 2026-12-01 against the installed files, not re-read here).

Not opened, as the program rules require: LegacyTracker and Syndicator source, and Zygor and Forever Dungeon Journal source. Their index entries were used instead.

## 0. Before the plan starts

- Installed on 2026-12-09 (GAME/Interface/AddOns listing) [E]: Questie, QuestieDB, QuestieTrace, ZygorGuidesViewerForever, WhatsTraining, ForeverDungeonJournal, AtlasLootClassic (core, six modules and Options), AtlasBIStooltips, Leatrix_Maps. **Leatrix_Plus, LegacyTracker and DeleteCheapestItem are no longer installed.**
- Refactor backlog (P018 says every open item is finished before a new plan's features) [E, R/docs/roadmap.md]: R017 (21 HB.* exports to make local; "OPEN: owner question" on whether `_G.HaploBox` is a macro API) and R019 (chat copy window vs spell macro window, "OPEN: owner question") are open. R006 (DX12 device recovery) is "IN TEST". Each needs a pull-in, deferral or drop at the plan start.
- Roadmap note for this plan (R/docs/roadmap.md, "Questing, multibox mode") [E]: "show shared-credit quests and flag escort steps. Turn off auto-accept on escort steps that one toon could start before the others reach them. Low travel is not required."
- Follower note (R/docs/roadmap.md, "Multibox visuals") [E]: "Followers hide the quest tracker and keep the Lead button."

## 1. References

### 1.1 Questie, QuestieDB, QuestieTrace

- **What a player uses** [IX questie.md]: quest-giver, objective and turn-in icons on the world map and minimap; Questie's own tracker; objective lines on unit, item and object tooltips; the "My Journey" history; townsfolk pins (trainers, vendors, flight masters); party objective sharing over the `questie` comm prefix; auto-accept and auto-complete (both off by default).
- **What the team really uses** [IX usage.md:119]: map icons and quest data. `trackerEnabled=false`, so the Questie tracker is off. The townsfolk config is customised. No Questie auto keys are saved on any account (GAME/WTF grep, 2026-12-09), so auto-accept and auto-complete are at their default: off [E].
- **Licence** [E CL/Questie/LICENSE.md:1-5, CL/QuestieDB/LICENSE.md]: mixed. The team allows copying under GPLv3. Contributions made after 21.10.2026 count as GPLv3 consent. Historic contributions are "when in doubt ... all rights reserved". The Questie name and logo are excluded. QuestieDB content imported from Questie inherits Questie's licensing (QuestieDB/LICENSE.md "Content imported from Questie").
- **Size and data source** [IX; E]:
  - Questie is 501 files, 8.6 MB. QuestieDB is 20 MB, 18 MB of which is the baked `QuestieDB_Forever.toc`. That TOC holds CBOR rows in `## X-Quest-<id>-<field>` metadata, read on demand through `C_AddOns.GetAddOnMetadata` [IX].
  - Forever baked counts: 6,098 quests, 15,571 NPCs, 23,978 items and 7,492 objects [IX].
  - The clone's source data is CL/QuestieDB/data/Forever (6.1 MB): foreverQuestDB.lua (4,244 quest rows), foreverNpcDB.lua, foreverItemDB.lua and foreverObjectDB.lua [E].
  - The quest schema has 36 fields (CL/QuestieDB/src/meta/questMeta.lua), among them `startedBy` 2, `finishedBy` 3, `objectives` 10, `exclusiveTo` 16, `questFlags` 23, `specialFlags` 24, `breadcrumbs` 28 and `extraObjectives` 29 [E].
- **Public runtime API** [E CL/QuestieDB/docs/api.md:1-34]: the globals `LibQuestieDB`, `QuestDB`, `NpcDB`, `ItemDB` and `ObjectDB`, with `QuestDB.Get(id, key)`, `QuestDB.<field>(id)`, `GetAllIds`, `IdsByName` and `NpcDB.spawns(id)`. The API asks consumers to declare `## Dependencies: QuestieDB`. It also says: "We advise against deriving data from a snapshot or bundling a copy inside your own addon zip." Use `LibQuestieDB.RequireContract(n)` for the version (CL/QuestieDB/src/api.lua:101); the current contract is 5 [IX].
- **Map pins** use HereBeDragons-Pins. Questie's copy is a modified internal module, and its header says other addons should embed upstream (CL/Questie/Libs/HereBeDragons/HereBeDragons-2.0.lua:3-5; licence `## X-License: BSD` in its .toc:7) [E].
- **Adopt vs recreate**:
  - Questie code is GPLv3 with residual rights risk, so recreate it.
  - QuestieDB data: use it at runtime as an optional data source (§7). Do not copy it.
  - Ideas worth recreating: zone-grouped tracker, party objectives, tooltip objective lines, townsfolk filter, and the TaintWatch caution on map canvas and tracker [IX].
- QuestieTrace is opt-in data collection for the Questie team. Nothing to replace [IX].

### 1.2 Zygor Guides Viewer Forever

- **What a player uses** [IX zygor.md]:
  - Step-by-step leveling and dungeon-quest guides with a waypoint arrow and flight routing.
  - Auto-accept and turn-in: option `autoacceptturnin`, default **on** (Options.lua:697 per the index).
  - Party guide sync ("magnetic" master/slave: steps advance when everyone is done).
  - Gear score and talent advisor.
- **Team use** [IX usage.md:127]: leveling ("Human Starter (1-13)") and "Dungeon Quests\Excavation Site Quests", driven from the leader. No `autoacceptturnin` key is saved on any account (GAME/WTF grep, 2026-12-09) [E]. AceDB saves only values that differ from the default (IX usage.md:5). So Zygor's auto-accept and turn-in is probably still on wherever Zygor loads [I].
- **Licence**: proprietary. The TOC says GPL, but the About page says "All Rights Reserved", and guides are gated by a licence table that expires 2027-01-03 [IX]. **Ideas only.** No guide text, data, art or arrows may be used.
- **Size**: 88 MB, of which guides are 47 MB (42 MB images), and Data-Forever about 104,000 lines [IX].
- **Adopt vs recreate**: nothing may be adopted. Recreating guides means writing guide content, which is XL and an ongoing content job [I]. The multibox idea worth recreating is the "everyone done before the next step" sync [IX].
- HaploBox leftover: the owner's saved files still hold `keepZygorShare = true` (R/tests/fixtures/savedvariables/leader.lua:501, follower.lua:533), and no code reads it [E]. It is old saved data, not code.

### 1.3 What's Training

- **What a player uses** [IX whatstraining.md]: class spells by level with status (available, next level, missing talent, known...) and cost after faction discount; Train All at general trainers (off by default); a profession recipe tab; weapon skills; waypoints to trainers.
- **Licence**: MIT ("Copyright (c) 2019", CL/WhatsTraining/LICENSE:1-3) [E]. Code and data may be reused with the notice kept. Precedent: R/Licenses/InFlight-LICENSE.txt, R/Licenses/Water-Dispenser-LICENSE.txt [E].
- **Size and data**: CL/WhatsTraining/Classes/Camelot is 129 KB (nine class files, QuestSpells, TrainerFactions, WarlockTomes, WeaponSkills, HunterPets). Crafting/Recipes/Camelot is 369 KB [E]. About 1,400 class-spell entries and 2,195 recipes, curated for Forever [IX].
- **Adopt vs recreate**:
  - Adopt the Classes/Camelot tables with the MIT notice.
  - Recreate the status bucketing in HaploBox's own code; adopting it is also allowed.
  - HaploBox **already has Train all** (R/Vendor.lua:150-172, `trainAll`, on with the Vendor part). What's Training's own Forever/Trainer.lua uses the same API calls (CL/WhatsTraining/Forever/Trainer.lua:9, 16, 155) [E].
- **Team use**: UI preferences only, plus learned pet abilities for warlock and hunter [IX usage.md:125].

### 1.4 Forever Dungeon Journal (installed only)

- **What a player uses** [IX foreverdungeonjournal.md]:
  - A journal of the 35 Forever dungeons (no raids): bosses, loot per boss, dungeon quests with chains and a "shareability audit" (`Data/QuestShareability.lua`).
  - Map markers and an arrow.
  - A walking route to the entrance.
  - A run log: 150 runs per character, roll choices, wipes.
  - Group Finder shortcut, Onyxia attunement and an RPG mode.
- **Team use**: heavy. 113-128 KB saved per account and about 150 KB per team character, mostly run logs [IX usage.md:69, 101].
- **Licence**: unknown (no LICENSE, no headers), so treat it as all rights reserved. Its data credits Wowhead, Icy Veins, QuestieDB, Polestar and others [IX]. **Ideas only.**
- **Size**: 135 MB, of which media is 126 MB. Data is about 3.6 MB Lua [IX].
- **Adopt vs recreate**: recreate the journal shell. Data must come from licensed sources (QuestieDB at runtime, AtlasLoot under GPLv2) or from the client (Encounter Journal, §3.5).

### 1.5 AtlasLoot Forever (+ AtlasBIStooltips)

- **What a player uses** [IX atlasloot.md]: a loot browser (instance > boss > items, drop rates), Forever dungeons and raids, crafting, PvP, factions, collections, item source tooltips, favourites lists and BiS tooltips.
- **Team use**: defaults only, plus the Forever Tweaks settings [IX usage.md:91].
- **Licence**: GPL version 2 (CL/AtlasLootClassic/LICENSE:1-2) [E] for code and loot tables. AtlasBIStooltips has no licence (treat as all rights reserved) [IX]. The clone is the 2024 upstream, not the installed Forever fork, which has the Forever tables [IX].
- **Size**: about 34,000 Lua lines of data across LoD modules (DungeonsAndRaids 8,615 + droprate 2,750) [IX].
- **Adopt vs recreate**: the loot data may only ship inside a GPLv2-compatible part. HaploBox is MIT (R/LICENSE:1-3) [E], so that would mean a separate GPLv2 LoD data addon, or reading the installed AtlasLoot at runtime. The UI must be recreated [I].

### 1.6 LegacyTracker (index only; source never opened)

- **What a player used** [IX legacytracker.md]: account Legacy points and cap, points per Legacy tree, the reward track, every Legacy challenge with progress and a track toggle, and a per-character class-challenge table. Everything is read live from Blizzard APIs; it ships no data.
- **Licence**: all rights reserved, with an explicit ban on AI-derived work. HaploBox must work only from the client's own Legacy source and API documentation: F/Blizzard_LegacySystem (camelot only, `## AllowLoadGameType: camelot`, Blizzard_LegacySystem.toc:3) and F/Blizzard_LegacyChallengeTracker, plus AD/LegacyConstantsDocumentation.lua [E].
- **State**: no longer installed (2026-12-09 listing) [E]. Its saved data held one character per account [IX usage.md:114].

### 1.7 Capability overlap

From IX capabilities.md [E]:

| Capability | Addons |
|---|---|
| quests.autoaccept | Questie, Zygor (plus Leatrix Plus, now gone) |
| quests.share | Questie, Zygor |
| navigation.waypoint | FDJ, NodeSight, RareScanner, WhatsTraining, Zygor |
| journal.loot | AtlasLoot, FDJ |
| tooltip.itemsource | AtlasLoot, FDJ |
| professions.recipes | AtlasLoot, WhatsTraining |
| dungeon.run-log | FDJ, Nova (Nova is kept) |

## 2. HaploBox code to extend

- **Quests.lua (314 lines)**, module `quests` [E]:
  - Accepts quests a team member shares: `QUEST_DETAIL` with `questnpc` a player on the team, then `AcceptQuest()` and the frame hidden (:181-191).
  - Shares quests this toon accepts (`autoShareQuests` leader/all/off, :194-201) through `QuestLogPushQuest` by log index after `C_QuestLog.IsPushableQuest` (:212-230), with a "not shareable ... escort quests" message (:227-228).
  - Asks the leader before abandoning on followers (hooks `C_QuestLog.SetAbandonQuest`/`AbandonQuest`, :312-313; comms `Q`, `B`).
  - A follower reports quests it took (`A|<title>`; the leader prints "taken by", :236-268).
  - Share failure sound from `ERR_QUEST_PUSH_*` (:163-173, :270-283) and `/hb share` (:285-296).
  - It already reads the quest log through `C_QuestLog.GetInfo` (:45-55).
- **QuestTracker.lua (65 lines)** [E]: only hides `ObjectiveTrackerFrame` (`hideQuestTracker`, default true) through an OnShow hook. It waits for combat when the tracker is protected. It never calls the tracker's Update, because that taints (:17-46). There is no tracker of HaploBox's own.
- **Gossip.lua (69 lines)** [E]: picks the only vendor or flight option (`autoVendorGossip`, `autoTaxiGossip`) when the NPC has no available or active quests (:49-65); Shift skips. **There is no quest gossip, greeting, accept-from-NPC or turn-in automation.**
- **Nodes.lua (748 lines)**, gathering markers on the leader's minimap [E]:
  - Its own position maths from `C_Map.GetWorldPosFromMapPos` (:98-109) and `HB.Kit.PlayerMapPosition` (UnitKit.lua:673-676).
  - Minimap radius from `C_Minimap.GetViewRadius` (:121-140).
  - Pins as `CreateFrame("Frame", nil, Minimap)` (:646), placed by offset (:688), click-through on the gatherer map (:689), square or round (:340-343).
  - There is no HereBeDragons and no world-map pin. **This minimap pin code can be reused for quest pins.**
- **Minimap.lua / MapButtons.lua / WorldMap.lua** [E]:
  - Minimap.lua is the square HaploBox minimap. Its system buttons include `QuestLogMicroButton` and `EJMicroButton` "Adventure guide" (Minimap.lua:18-21).
  - MapButtons' ignore list already excludes Questie and other pins (MapButtons.lua:31).
  - WorldMap.lua adds coordinates, no-fade, move and scale only (:1-24). It adds no data provider.
- **Items.lua / Bags.lua / ItemOwners.lua** [E]:
  - Per-character item data: bags, bank, mail, auctions, equipped, money and currencies (Items.lua:1-10, :471-493).
  - `HB.ItemOwners(id)` and tooltip owner lines through `TooltipDataProcessor.AddTooltipPostCall` (ItemOwners.lua:5, :73-74).
  - Useful for "do my toons already have this quest item or loot drop" [I].
- **Vendor.lua** [E]: Train all at trainers (:150-172). Reuse it for the training subject.
- **Shared helpers**: comms `HB.SendGroup`/`HB.Whisper` (Quests.lua:106, 153), team checks `HB.IsTeamName`, `HB.FromTeamHere`, `HB.TeamMembersInGroup`, `HB.Leader`, and `HB.UnitIdent`. The code-rules helper table also lists `HB.ItemInfo`, `HB.Str`, `HB.secret`, `HB.Unlock.Window` and `HB.Style.Text` (R/docs/code-rules.md, "Shared helpers to use") [E].

## 3. Forever client APIs

How the client source loads on Forever: WoW Forever is game type `camelot`. A `[Family]` file is the mainline one unless a line says `ExcludeLoadGameType camelot`. For example, the quest frame TOC loads `[Family]\QuestFrame.lua` (F/Blizzard_UIPanels_Game/Blizzard_UIPanels_Game.toc:88) next to the Camelot overrides `[Game]\QuestFrameTemplates.lua` (:84) [E]. Retail-style APIs therefore apply, with Camelot overrides.

### 3.1 Quest log (AD/QuestLogDocumentation.lua) [E]

| Need | API | Line |
|---|---|---|
| Log entries | `GetNumQuestLogEntries`, `GetInfo(index)` -> QuestInfo (title, questID, level, suggestedGroup, frequency, isHeader, isOnMap, hasLocalPOI, isAutoComplete, questClassification) | :303, :191, :1547-1577 |
| Objectives | `GetQuestObjectives(questID)` -> {text, type, finished, numFulfilled, numRequired, objectiveType} | :477, :1581-1590 |
| Done, ready, failed | `IsComplete`, `ReadyForTurnIn`, `IsFailed`, `IsQuestFlaggedCompleted`, `GetAllCompletedQuestIDs` | :734, :1174, :764, :916, :116 |
| Watch | `AddQuestWatch`, `RemoveQuestWatch`, `GetNumQuestWatches`, `GetQuestWatchType`, event `QUEST_WATCH_LIST_CHANGED` | :15, :1189, :328, :564, :1406 |
| Share | `IsPushableQuest(questID)` (there is no `IsShareable` on Forever) | :840 |
| Tags | `GetQuestTagInfo(questID)` -> {tagName, tagID, isElite...}; enum `QuestTag`: Group 1, PvP 41, Raid 62, Dungeon 81, ... (**no Escort value**) | :525, :1500-1520 |
| Party | `IsUnitOnQuest(unit, questID)`, `UnitIsRelatedToActiveQuest(unit)`, `GetSuggestedGroupSize` | :1066, :1287, :620 |
| Map | `GetQuestsOnMap(uiMapID)` -> QuestPOIMapInfo, `GetNextWaypoint(questID)`, `IsOnMap` | :579, :251, :809 |
| Events | `QUEST_ACCEPTED(questId)` (ID only, as R015 noted), `QUEST_TURNED_IN(questID, xp, money)`, `QUEST_REMOVED`, `QUEST_LOG_UPDATE`, `QUEST_DETAIL(questStartItemID)`, `QUEST_AUTOCOMPLETE`, `QUEST_LOG_CRITERIA_UPDATE` | :1310-1450 |

The Camelot tag text shows only Elite, Dungeon, PvP and Raid (F/Blizzard_FrameXMLUtil/Camelot/QuestUtilsOverrides.lua:20-35) [E]. Questie treats tag 84 as ESCORT (CL/Questie/Database/QuestieDB.lua:81). Whether Forever's server returns tag 84 for escorts is **unverified** [I].

### 3.2 Quest dialogs and automation

- QuestFrame on Forever (F/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua) [E]:
  - It registers `QUEST_GREETING`, `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE` and `QUEST_FINISHED` (:10-14).
  - Item-started quests and area-trigger auto-accept become tracker pop-ups (:47-60).
  - Turn-in: `CompleteQuest()` (:174), then `GetQuestReward(QuestInfoFrame.itemChoice)` (:168). `GetNumQuestChoices` decides whether a reward must be chosen (:155-158). `IsQuestCompletable()` (:218).
  - Greeting panel: `GetNumActiveQuests`, `GetNumAvailableQuests`, `GetActiveTitle`, `IsActiveQuestTrivial`, `GetAvailableQuestInfo` (gives questID, frequency, isRepeatable), then `SelectActiveQuest`/`SelectAvailableQuest` (:336-476).
- Gossip (AD/GossipInfoDocumentation.lua) [E]: `C_GossipInfo.GetAvailableQuests`/`GetActiveQuests` -> GossipQuestUIInfo {title, questLevel, isTrivial, frequency, repeatable, isComplete, questID...}, then `SelectAvailableQuest(id)`/`SelectActiveQuest(id)` (:24-193, :403-418).
- Costs [E]: `C_QuestLog.GetRequiredMoney` (QuestLogDocumentation.lua:595); `C_QuestOffer.GetQuestRequiredCurrencyInfo` (QuestOfferDocumentation.lua:30). The expensive-turn-in popup calls `GetQuestReward` (F/Blizzard_StaticPopup_Game/GameDialogDefs.lua:522-540).
- **Escort start** [E]: `QUEST_ACCEPT_CONFIRM(name, questTitle, questID)` (QuestOfferDocumentation.lua:65-73) shows the `QUEST_ACCEPT` popup "<name> has started <quest>..." (F/Blizzard_Game/Mainline/EventImplementation.lua:331-337 and Classic/EventImplementation.lua:151-157). Its Yes calls `ConfirmAcceptQuest()` (GameDialogDefs.lua:1617-1627). This is the event a party member's client gets when one toon starts a party-accept (escort or event) quest.

### 3.3 Map pins

- World map [E]:
  - `WorldMapFrame:AddDataProvider(provider)` / `RemoveDataProvider` (F/Blizzard_MapCanvas/Blizzard_MapCanvas.lua:191-200).
  - `AcquirePin(pinTemplate, ...)` (:280), with `MapCanvasDataProviderMixin` and `MapCanvasPinMixin` (MapCanvas_DataProviderBase.lua:2, :193).
  - Forever's world map adds the game's providers, including `QuestDataProviderMixin`, `QuestBlobDataProviderMixin`, `QuestOfferDataProviderMixin`, `GroupMembersDataProviderMixin` and `FlightPointDataProviderMixin` (F/Blizzard_WorldMap/Blizzard_WorldMap.lua:192-257).
  - A HaploBox pin needs a virtual XML template that inherits the canvas pin [I]. Questie's TaintWatch exists to catch map-canvas taint [IX], and the client wraps provider iteration in `MapCanvasSecureUtil` (F/Blizzard_MapCanvasSecureUtil) [E], so pin code must stay out of secure paths. A probe should come first [I].
- Minimap: there is no pin API. Addons parent frames to `Minimap`, as Nodes.lua does. HereBeDragons is not needed for that (Nodes.lua:57-140) [E]. HBD is BSD-licensed if ever wanted [E].
- Coordinates [E]: `C_Map.GetBestMapForUnit` and `C_Map.GetPlayerMapPosition` (UnitKit.lua:673-676), and `C_Map.GetWorldPosFromMapPos` (Nodes.lua:100-102).
- Super tracking [E]: `C_SuperTrack.SetSuperTrackedQuestID` and the user waypoint (AD/SuperTrackManagerDocumentation.lua:159-175), with the `Blizzard_QuestNavigation` SuperTrackedFrame present. This could serve as an arrow without drawing one of HaploBox's own [I].

### 3.4 Trainer [E]

- `C_Trainer.GetTrainerType()` returns General, Tradeskills or Pet (AD/TrainerConstantsDocumentation.lua:6-16). Camelot uses it to pick categories (F/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI_Camelot.lua:9-10).
- Globals: `GetNumTrainerServices`, `GetTrainerServiceInfo(i)` (name, serviceType, texture, reqLevel, subText, category), `GetTrainerServiceCost`, `BuyTrainerService`, `IsTradeskillTrainer` (F/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua:460-876). Vendor.lua already uses them.
- **The trainer list only exists while a trainer window is open.** A "what can I train" list away from the trainer needs a spell table (What's Training's data) [I].

### 3.5 Encounter Journal and loot on Forever

- `Blizzard_EncounterJournal` is LoadOnDemand with `## AllowLoadGameType: standard, classic`, and its journal files are tagged `mainline` (F/Blizzard_EncounterJournal/Blizzard_EncounterJournal.toc:2-20) [E]. Camelot loads mainline family files unless they are excluded, so the retail journal code loads [I, strong].
- Whether it is usable is decided at runtime by game rules: `GameRulesUtil.EJIsDisabled`, `EJShouldShowDungeons`, `EJShouldShowRaids` and `EJShouldShowItemSets` read `C_GameRules.IsGameRuleActive(Enum.GameRule.Ej*Disabled)` (F/Blizzard_SharedXML/GameRulesUtil.lua:78-128) [E].
- The journal's map pins are **excluded on camelot** (`EncounterJournalDataProvider.xml [ExcludeLoadGameType camelot]`, F/Blizzard_SharedMapDataProviders/Blizzard_SharedMapDataProviders_Mainline.toc:29). The world map adds them only if the mixin exists (Blizzard_WorldMap.lua:227-230) [E].
- Loot API if enabled [E]: `C_EncounterJournal.GetLootInfoByIndex`, `GetInstanceForGameMap`, `GetDungeonEntrancesForMap`, `IsEncounterComplete` (AD/EncounterJournalDocumentation.lua:26-208).
- **Unknown until checked in game:** whether the Adventure Guide opens on Forever, and whether it lists the Forever dungeons (Hall of Thanes and the others) with loot [I].

### 3.6 Legacy (for the LegacyTracker replacement) [E]

F/Blizzard_LegacySystem (LoD, camelot only, depends on Blizzard_SharedTalentUI, Blizzard_AchievementUI, Blizzard_ProfessionsTemplates and Blizzard_LegacyChallengeTracker; .toc:1-6), F/Blizzard_LegacyChallengeTracker (camelot, saved `LegacyChallengesUnviewed`), and AD/LegacyConstantsDocumentation.lua. The game has its own Legacy UI and micro button (`LegacyMicroButton`, R/Minimap.lua:18).

### 3.7 Classic vs retail differences seen

These are evidence from the files named above [E]:

- `QUEST_ACCEPTED` carries the quest ID only.
- There is no `IsShareable`; use `IsPushableQuest`.
- The `QuestTag` enum has no Escort.
- The Camelot tag text shows Elite, Dungeon, PvP and Raid only.
- The Camelot quest map hides the quest, events and legend tabs (F/Blizzard_UIPanels_Game/Camelot/QuestMapFrameOverrides.lua:4-6).
- The Camelot objective tracker has no timer bar (F/Blizzard_ObjectiveTracker/Camelot/Blizzard_QuestObjectiveTrackerOverride.lua).
- The journal's map pins are excluded on camelot.
- The trainer's category choice follows `C_Trainer.GetTrainerType`.

## 4. Multibox questing: shared credit and escorts

> Answered 2026-12-09: where this section differs from the owner's answers, Questing-Plan.md D001 wins (pickup and team share only; no shared-credit marks; full pins; own tracker; guides generated plus own fixes; class spells plus professions and recipes; no journal or loot browser; quest windows styled).

### 4.1 What the roadmap asks

- Show shared-credit quests.
- Flag escort steps.
- Turn auto-accept off for escort steps "that one toon could start before the others reach them".
- Low travel is not required.

### 4.2 Escort and party-accept detection

1. **Static flag (QuestieDB)** [E]:
   - `questFlags` bit 2 = `PARTY_ACCEPT` and bit 1 = `STAY_ALIVE`, bit 8 = `SHARABLE` (CL/QuestieDB/src/corrections/enum/quests.lua:6-21).
   - In the clone's Forever source data, 170 of 4,244 quests carry PARTY_ACCEPT and 2,565 carry SHARABLE. 3,046 rows have flags at all (counted from CL/QuestieDB/data/Forever/foreverQuestDB.lua field 23).
   - The escorts I spot-checked have flags 2, for example 309 "Protecting the Shipment" (:349), 836 "Rescue OOX-09/HL!" (:846) and 2767 "Rescue OOX-22/FE!" (:1693). The list also holds non-escort event quests ("Trial of the Lake", "The Defias Brotherhood").
   - So the flag means "party-accept", a superset of escorts [I]. The baked artifact has 6,098 quests; the clone's source rows may lack Forever-only quests [I].
2. **Runtime event (no database)** [E]: `QUEST_ACCEPT_CONFIRM(name, questTitle, questID)` fires on the other party members when one toon starts a party-accept quest (§3.2). The confirm is `ConfirmAcceptQuest()`. This is exactly the escort moment, available with no data source.
3. **Tag**: `C_QuestLog.GetQuestTagInfo(id).tagID == 84` would mark escorts if Forever's server sends it. The Forever enum lacks it, so check in game [I].
4. **Not shareable**: `C_QuestLog.IsPushableQuest` false. Quests.lua already uses this and prints the escort hint (Quests.lua:216-228) [E].

**Proposed rule** [I]:

- On a follower, never auto-accept a quest that is PARTY_ACCEPT (data) or whose start arrives through `QUEST_ACCEPT_CONFIRM` (runtime).
- Instead show the leader a line "escort: <title> started by <toon>, followers in range: ...".
- A follower's own Yes stays the player's click, because the one-click rule and P013 apply.
- Whether the leader may confirm for followers is an owner question (Q6). It is the same category as the accepted leader-triggered actions (R/docs/compliance.md:42-50).

### 4.3 Shared credit [I]

- Neither the client nor QuestieDB has a "shared credit" flag.
- What can be classed: objective types from `C_QuestLog.GetQuestObjectives(...).type`, or QuestieDB `objectives` groups. The groups are creature, object, item, reputation, kill-credit and spell (questMeta.lua comment for key 10), plus `triggerEnd` for exploration.
- Usual vanilla-style rules, to verify on Forever:
  - Kills (creature or kill-credit) credit every party member on the quest nearby: shared.
  - Item, object and spell objectives must be done or looted per toon: not shared.
  - Exploration (`triggerEnd`) is per toon unless the quest is party-accept.
- A first version can mark a quest "shared" when all its open objectives are kills, and "each toon" otherwise. A probe on two toons should confirm kills and quest-item drops.
- Team view: `C_QuestLog.IsUnitOnQuest("partyN", questID)` tells whether a follower has a quest without any addon message (QuestLogDocumentation.lua:1066) [E]. Objective progress per toon still needs HaploBox comms. Quests.lua's `A|` report is the seed of that.

## 5. Quest automation: what the team used and what is missing

- **Used until the Screen info plan**:
  - Leatrix Plus `AutomateQuests` with `AutoQuestRegular`, `AutoQuestDaily`, `AutoQuestWeekly` and `AutoQuestCompleted` on. It selects, accepts and turns in, skipping quests that cost gold, currency, reagents or account-bound items. `AutoQuestShift` holds the override key [IX leatrix-plus.md:19-25].
  - `AutomateGossip` (Alt picks the only gossip option) [IX leatrix-plus.md:26].
  - Both were on, identical on all 5 accounts [IX usage.md:112].
  - DeleteCheapestItem also had `Auto_QuestAccept` and `Auto_QuestComplete` on #5 [IX usage.md:98].
- **Screen info took over only** sell junk, repair, summon, loot prompts, train all, Edit Mode layout, error text, tooltip anchor, flight bar and camera (R/docs/plans/archive/ScreenInfo-Plan.md D001). Quest and gossip automation were not part of it [E]. Leatrix Plus and DeleteCheapestItem are now uninstalled [E].
- **HaploBox covers today** [E]:
  - Accepting quests shared by team members (Quests.lua:181-191).
  - Sharing on accept.
  - The vendor and flight-master gossip pick (Gossip.lua).
- **The gap**:
  - Accepting quests from NPCs, from both gossip and greeting.
  - Turning in completed quests: `CompleteQuest` and `GetQuestReward` with a reward rule (only when there is no choice, or a rule such as "highest vendor price").
  - Skipping quests that cost money, currency or items.
  - A modifier key.
  - Picking a lone gossip option.
- **Who may still be filling the gap**: Zygor's `autoacceptturnin` is at its default (on) on every account [E: no saved key; I: default on per IX zygor.md], so quests may still be accepted and turned in by Zygor today. A HaploBox version must not run beside it: double turn-in calls, or reward picks that fight [I].

## 6. Proposed subjects

> Answered 2026-12-09: where this section differs from the owner's answers, Questing-Plan.md D001 wins (pickup and team share only; no shared-credit marks; full pins; own tracker; guides generated plus own fixes; class spells plus professions and recipes; no journal or loot browser; quest windows styled).

Ordered: the cheap gap first, then the owner's multibox note, then the data-heavy parts. Each item gives the goal, the references, and the biggest risk.

0. **00 Tooling research and readiness** (this file plus baseline `python tests/run.py`, the backlog decisions for R017 and R019, and the reuse map).
1. **01 Quest automation (single client)**
   - Goal: accept from NPCs (gossip and greeting), turn in completed quests with a reward rule, skip quests with a cost, a modifier key, and a lone gossip pick. Each is its own switch in Quests.lua or Gossip.lua.
   - References: Leatrix Plus behaviour (ideas, index only), Questie `Modules/Auto` and Zygor (ideas).
   - Risk: running beside Zygor's default-on auto quest gives double or competing turn-ins. Also accepting an escort on one toon early; 02's rule must already gate this.
2. **02 Team quest state and the multibox mode**
   - Goal:
     - Each toon sends its quest IDs and objective progress to the leader over HaploBox comms (team only, as inventory sync).
     - The leader sees who has, needs or finished each quest; shared vs per-toon credit; escort and party-accept flags.
     - Auto-accept is off on escort steps.
     - It grows out of Quests.lua's `A|` report.
   - References: Questie party objectives and Zygor magnetic sync (ideas); client APIs §3.1, §4.
   - Risk: message volume on objective updates (throttle, digests); mis-classifying shared credit before an in-game probe.
3. **03 Quest tracker**
   - Goal: HaploBox's own compact tracker on the main window, team columns for followers' progress, hidden on followers (roadmap note).
   - References: Questie tracker, EllesmereUI tracker skin (ideas); the Blizzard objective tracker.
   - Risk: taint when touching `ObjectiveTrackerFrame` and watches (QuestTracker.lua:17-20 already learned this); scope creep.
4. **04 Quest map pins and tooltips**
   - Goal:
     - Givers, objectives and turn-ins on the world map (a data provider) and the minimap (Nodes' maths).
     - Objective lines on unit, item and object tooltips.
     - Data from the installed QuestieDB at runtime when loaded, else only the client's own `GetQuestsOnMap`/POI.
   - References: Questie (ideas), QuestieDB API, HBD ideas.
   - Risk: world-map canvas taint; coupling to QuestieDB's contract; drawing on top of Questie while both run.
5. **05 Training**
   - Goal: per-toon "can train now / next level / cost" from What's Training's MIT Forever tables; a team summary on the leader; Train all reused (Vendor.lua).
   - References: What's Training (adopt the data).
   - Risk: data upkeep when Forever changes spells; deciding whether professions are in scope.
6. **06 Dungeon journal and loot**
   - Goal: a journal shell (dungeons, bosses, loot, dungeon quests, team quest readiness per dungeon).
   - Data: the Encounter Journal if Forever enables it, QuestieDB for quests, AtlasLoot's GPLv2 tables via a separate GPL data part or at runtime.
   - References: FDJ and AtlasLoot (ideas), the client EJ.
   - Risk: data licence and size, and FDJ's curated data having no licensed equivalent.
7. **07 Legacy**
   - Goal: Legacy points, trees, reward track and challenges for this toon and the team, from the client's Legacy APIs only.
   - References: the client source F/Blizzard_LegacySystem and LegacyConstants (LegacyTracker is never opened).
   - Risk: clean-room discipline, and camelot-only APIs with no public docs (verify each in game).
8. **08 Guides (only if the owner keeps them in scope)**
   - Goal: a team step sync and arrow over the leader's tracked quest (super track), no guide content.
   - References: Zygor (ideas only).
   - Risk: XL content work if real guides are wanted.
9. **Gate**: cleanup audit, Captain Hindsight, and the owner's game checks. Uninstall each replaced addon only after its check.

## 7. Data size and licence: the quest database

- **Shipping QuestieDB inside HaploBox**:
  - GPLv3 with a residual "all rights reserved" for historic content (§1.1).
  - It would force that part of HaploBox to be GPLv3 and carry the residual risk.
  - Size: 18 MB baked, or 6 MB of source data for Forever.
  - QuestieDB's own docs advise against bundling a copy (CL/QuestieDB/docs/api.md:20).
  - **Not recommended.**
- **Using the installed QuestieDB at runtime as an optional source**:
  - HaploBox would list `## OptionalDeps: QuestieDB` and read `QuestDB`/`NpcDB`/`ObjectDB` only when loaded.
  - It checks `LibQuestieDB.RequireContract(5)` (api.lua:101) and does nothing quest-database-related when the DB is absent or the contract differs.
  - Licence view [I, not legal advice]: HaploBox would ship no QuestieDB code or data, so it distributes nothing under QuestieDB's licence. QuestieDB invites exactly this third-party runtime use (api.md:5-34). MIT is GPL-compatible in any case. Calling another addon's published globals is the use its authors designed; it is not copying.
  - Coupling risk [I]:
    - A QuestieDB update can change field shapes. The contract number guards that.
    - The owner must keep QuestieDB installed (it is a separate folder from Questie, so Questie itself can go).
    - The pins cannot work without it unless a client-only fallback exists.
    - Baked reads go through TOC metadata, so first reads cost CPU (decode) but little memory [IX].
  - Recommended as the default design.
- **AtlasLoot loot tables**: GPLv2 [E]. The same two choices apply: read the installed AtlasLoot modules at runtime (internal tables, no published API, so coupling is higher [I]), or convert them into a separate HaploBox GPLv2 LoD data addon with attribution (more upkeep). The Encounter Journal, if Forever enables it, needs no data [I].
- **What's Training data**: MIT, 129 KB of class data. Adopting it is simple and licence-clean (Licenses/ folder plus README credit, as with InFlight) [E].
- **FDJ and Zygor data**: unknown licence and proprietary. Nothing may be shipped or read as a data source [IX]. Reading their globals at runtime would couple HaploBox to proprietary content, so it is not proposed.

## 8. Owner questions (to answer before building)

> Answered 2026-12-09: where this section differs from the owner's answers, Questing-Plan.md D001 wins (pickup and team share only; no shared-credit marks; full pins; own tracker; guides generated plus own fixes; class spells plus professions and recipes; no journal or loot browser; quest windows styled).

1. **Quest automation (01).** How far should HaploBox automate quests now that Leatrix Plus is gone?
   - (a) As Leatrix did: accept, turn in, skip quests with a cost, Shift skips.
   - (b) Turn-in only.
   - (c) None.
   - Also: should turn-in pick a reward by itself when there is a choice (highest vendor price), or stop and let you choose?
   - Also: should HaploBox's automation replace Zygor's (you switch Zygor's auto accept and turn-in off), or should HaploBox stay off while Zygor is loaded?
2. **Map pins and quest data (04).**
   - (a) Full Questie-like pins (givers, objectives, turn-ins, townsfolk) from the installed QuestieDB at runtime, with Questie uninstalled and QuestieDB kept.
   - (b) Lighter: only the game's own quest POIs and the team's objectives, with no quest database.
   - (c) Keep Questie for map pins and build only the team layer.
3. **Quest tracker (03).**
   - (a) HaploBox's own compact tracker with team progress.
   - (b) Restyle the game's tracker.
   - (c) Keep it hidden and rely on the leader's team view.
4. **Zygor guides (08).**
   - (a) Out of scope: keep Zygor installed for guides; HaploBox does team sync and automation only.
   - (b) A team-sync arrow over the leader's tracked quest, with no guide content.
   - (c) Recreate guides (XL; HaploBox would have to write its own guide content).
5. **Shared credit (02).** Is "all open objectives are kills" the right first meaning of "shared credit"? Should the leader see it as a mark per quest in the team view, or as a separate list?
6. **Escort steps (02).** On an escort or party-accept quest, followers never auto-accept. Should the leader be able to confirm the escort popup on every follower with one click (a remote action, like Release team), or must each follower click Yes itself?
7. **Training (05).**
   - (a) Class spells only.
   - (b) Class spells plus professions and recipes (adopting What's Training's recipe data too).
   - Also: a team summary on the leader ("Darkheart: 3 spells, 1g 20s")?
8. **Dungeon journal (06).**
   - (a) A full journal replacing Forever Dungeon Journal: bosses, loot, quests, run log.
   - (b) Team dungeon-quest readiness and run log only, keeping FDJ.
   - (c) Out of scope.
   - First a check: does the game's Adventure Guide open on Forever and list the Forever dungeons? (One /reload probe; §3.5.)
9. **Loot tables (06).**
   - (a) Read the installed AtlasLoot at runtime, keeping AtlasLoot installed.
   - (b) A separate GPLv2 HaploBox data addon converted from AtlasLoot.
   - (c) The Encounter Journal only, if it has Forever loot.
   - (d) No loot browser.
10. **Legacy (07).** LegacyTracker is already uninstalled. Do you want HaploBox's Legacy view?
    - (a) This toon plus the team.
    - (b) This toon only.
    - (c) The game's own Legacy window is enough.
11. **Backlog (P018).** R017 and R019 are open owner questions. Should they be answered and done before 01, or deferred with a reason?

## 9. Capability discovery (00.6, 2026-12-09)

Named web searches (no project data sent). Results that name a project are linked so that projects with similar names stay apart; licences not stated below were not checked, so those projects are ideas only until a subject checks the licence before reading any code.

| Reference | Search | Finding | Disposition |
|---|---|---|---|
| QuestieDB | "LibQuestieDB QuestieDB library addon API other addons"; "Questie addon GitHub QuestieDB integration docs" | Both queries returned only the unrelated QuestDB database. An exact-name check (review) found the official API docs https://github.com/Questie/QuestieDB/blob/master/docs/api.md and a published integration https://github.com/Questie/Questie/blob/master/docs/questiedb-integration.md | Runtime read as proposed in §7; subject 04 reads both pages before adopting |
| Quest automation (no single reference) | "WoW addon quest automation auto accept turn in escort quest QUEST_ACCEPT_CONFIRM"; "ForeverAutoQuest addon curseforge escort" | Forever-specific automation addons, not installed here: ForeverAutoQuest https://www.curseforge.com/wow/addons/foreverautoquest (accepts, completes and turns in quests; an escort option; a separate similarly named listing exists, so this link is the one meant); Forever Questing https://www.curseforge.com/wow/addons/forever-questing (confirms escorts a group member starts; skips grey, daily and repeatable quests by default); Quest-o-matic https://github.com/jofner/Questomatic (escort accept off by default). Most pause on Shift. https://warcraft.wiki.gg/wiki/API_ConfirmAcceptQuest: called after QUEST_ACCEPT_CONFIRM to accept a quest a group member started | Ideas for subject 01's Integration analysis; answering QUEST_ACCEPT_CONFIRM by automation stays forbidden unless the owner decides otherwise (00.9 question 6) |
| Zygor | "Zygor Guides Viewer WoW Forever" | https://zygorguides.com: a guide viewer with a waypoint arrow and step tracking; Forever guides need a paid Elite subscription | Proprietary: ideas only (§6.28) |
| Forever Dungeon Journal | "ForeverDungeonJournal addon WoW Forever" | The search returned many similarly named Forever dungeon addons. The refs index (index/families/foreverdungeonjournal.md) maps the installed folder to Exehn's DungeonJournal: https://www.curseforge.com/wow/addons/dungeonjournal (ExehnTV, project 1707971, Forever, All Rights Reserved) | Ideas only (§6.28); subject 06 starts with the in-game Adventure Guide probe |
| AtlasLoot | "AtlasLootClassic GitHub license" | The search found a MoP fork's listing, not the installed one. The refs index (index/families/atlasloot.md) identifies the installed Forever fork as Sliccer's project 1422985: https://www.curseforge.com/wow/addons/atlasloot-forever (GPLv2 in its metadata). The local clone is its upstream ancestor (AtlasLootClassic, GPLv2, §1), so the clone's code may differ from the installed fork | Runtime read or none (§6.28) |
| LegacyTracker | "LegacyTracker addon WoW Forever legacy" | https://www.curseforge.com/wow/addons/legacy-tracker: tracks Forever Legacy challenges, points, the reward track and alts; several similarly named Legacy addons exist | Source never opened (§6.20); the listing's feature list is the only input |
| What's Training | "WhatsTraining addon github license classic" | Nothing beyond the local clone (MIT, §1) | Adopt the Forever spell tables with the notice if subject 05 is kept |

Decision: adopt nothing new now.
