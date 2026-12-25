# 02 - Guides

## Goal
HaploBox's own guides, facts and arrow proven in play for both factions, and the outside guide data retired if the owner agrees.

## Integration analysis
- **Existing:** QuestDB.lua (two sources behind one reader), GuideRecorder.lua, the walk graph, Guide.lua, GuideWindow.lua, GuideArrow.lua, tools/guide_facts.py. Research and probes: docs/plans/archive/guides/research.md.
- **Kept rules:** recordings are evidence and never set the route; unknown eligibility is never read as eligible; the arrow's learned zone crossings stay as its fallback until the walk graph covers the borders the team uses.
- **Limit:** no arrow inside instances; that is subject 09.

## Boxes
- [ ] **02.1** (product-owner) **In part 2026-12-24: the position inside a dungeon: "nil nil nil 189" (no position; the fourth value is the instance). Still asked: the parity run.** **In part 2026-12-24: entrances: "1436 0", "1413 0" (the client lists none for either map); position outside a dungeon: "-9429.10 -2231.40 0 0"; flight points: "1453 36 0" on both characters (none undiscovered). Still asked: the position inside a dungeon and the parity run.** Quick probes: dungeon entrances, position in and out of an instance, flight paths on two characters of one account, and the parity report.
- [ ] **02.2** (agent) The dungeon picker on HaploBox's own facts, if the entrances probe works. Until then the picker says it has none on own facts.
- [ ] **02.3** (product-owner) Recorder probe: quest windows in the open world and a dungeon, boat, zeppelin, lift, tram, hearthstone, portal.
- [ ] **02.4** (agent) Correct the recorder from 02.3, then remove `/hb recorder probe`.
- [ ] **02.5** (product-owner) A normal session with the recorder on and own facts picked halfway. It also checks the guide window, the arrow and the rebuild's stutter; manual-actions.md lists what must be seen.
- [ ] **02.6** (agent) Build the facts from the recordings, read the parity counts, fix what 02.5 found, and ship the team's zone crossings merged with each account's own.
- [x] **02.7** (product-owner) **Answered 2026-12-24: yes, once 02.6 has read them.** After 02.6 has read the arrow's old saved walks (`guidePaths`): approve removing them from the saved file, game closed, backup first. The learned zone crossings stay.
- [ ] **02.8** (product-owner) **In part 2026-12-24: Scarlet Monastery: the hallway outside "1420 0 0 nil false"; Graveyard, Library, Armory and Cathedral each "nil 189 5 nil false". The guide trial with the team is still asked.** Wing probe in Scarlet Monastery, Dire Maul, Stratholme and Blackrock Spire, and one dungeon guide with the team from giver to hand-in: the team waits right, and the Guide page, tracker and window agree.
- [ ] **02.9** (agent) The recorder learns a dungeon quest's wing from play; a learned wing outranks the hand table.
- [ ] **02.10** (agent) Fix what the dungeon guide check found.
- [ ] **02.11** (product-owner) Trial with Quest facts on HaploBox: one zone band per faction with the team on the generated guide; note each poor step.
- [ ] **02.12** (agent) Fix the trial notes as route rules or fix-table rows, with tests.
- [ ] **02.13** (product-owner) Replay the same zones, still on HaploBox's facts. Then decide: does this trial replace the Questing plan's own guide and arrow trials (Questing 08.7 to 08.9, 12.5, 12.6); retire QuestieDB; uninstall Zygor. If it does not replace them, they are added here as boxes.
- [ ] **02.14** (agent) Retire the QuestieDB reader and its setting if 02.13 says so; keep HaploBox's source only.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-24, the owner's lines (F5 in Your-Checks.md). UnitPosition("player") inside a dungeon: "nil nil nil 189": in this instance (189, Scarlet Monastery) the client gives no position, only the instance. The wing line (C_Map.GetBestMapForUnit, then GetInstanceInfo from its eighth value): the entrance hallway outside "1420 0 0 nil false"; inside, all four wings of Scarlet Monastery print the same, "nil 189 5 nil false": no map and one instance number for all four, so in this instance neither call tells the wings apart. Only Scarlet Monastery (189) was read; Dire Maul, Stratholme and Blackrock Spire stay asked for later, since another instance may report a map. Steps 3 and 4 (quests in the wrong wing; one guide run with the team) were not answered.
- 2026-12-24: from the cleanup audit (10.6), for this subject to decide: the generated GuideFacts.lua carries fields no Lua reads: quests' before, seen, unseen, doneBy, xp, completedAt, drops, startItem, frequency; objectives' id, storageIndex, typeId; npcs' side; objects' services. By a regex estimate about 2.7 MB of the 5.6 MB file, built only when HaploBox's own facts are first asked. Cutting them needs the generator's inputs (tools/guide_facts.py) and a list of what the guide builder will read. Also: the header names seenBy and seenGoals, which a build without --records does not hold; QuestFacts.lua reads q.repeatable, which no record has.
- 2026-12-25: owner, in chat: "Okay, in another session, i created ForeverLeveling / HaploLeveling, you can find it here: D:\repos\ForeverLeveling Check it out. Instead of all our guesswork for the guides on HaploBox," (the sentence ends there). Read the same day, nothing run and nothing copied: it is its own addon (addon/HaploLeveling, `/hl`) with routes 1 to 60 per race in a solo and a team form, computed by a planner in tools/ from data/facts.json. Its docs/DATA-SOURCES.md names the sources of those facts and their licences in its own words: Polestar's database (GPL-3.0; its own layer CC BY 4.0), Questfarer (GPL-3.0), QuestieDB's drop tables and area ids (GPL-3.0 where contributors agreed; the rest not clearly licensed), Factoruide (code MIT, data GPL-3.0) and the client tables. Of the guide addons in its Guides/ folder it says it keeps one number per quest (how many guides use it), and that the folder holds other people's work, some of it paid, and must not be published. The project states GPL-3.0 as its own licence because it is derived from GPL-3.0 data. Facts from these sources do not fit principle 6 of this plan as it stands (HaploBox stays MIT; no GPL facts; Polestar data not opened), so nothing of it is taken into HaploBox until the owner says how the two should relate. The question is G3 in Your-Checks.md. No box changes yet.
