# 01 - Facts Database And Its Build

## Goal
HaploBox's own quest, NPC, object and item facts for both factions, built by a rerunnable script from the allowed sources with provenance per field, shipped as Lua tables, and offered as a second source behind QuestDB.lua's existing calls. QuestieDB stays the default source until the new one reaches measured parity and the owner accepts what is left (D005, 05.Q); switching back is one setting.

## Integration analysis
- **Existing code:** QuestDB.lua is the only reader of quest facts: 29 public entries with their callers, fields and unknown meanings in research §2. QuestTargets.lua:152-156, TownServices.lua:137-141 and QuestDB.lua:66-82 reset their caches when the LibQuestieDB table changes. tools/flight_data.py is the pattern for a build script that downloads pinned sources and writes a generated Lua file (FlightData.lua).
- **Behaviour to preserve:** every Questing feature (guide, pins, tracker, team quests, town services, dungeon picker, quest automation) with QuestieDB as the source; their tests stay green.
- **Reuse / extend:** QuestDB.lua gets a second backend behind the same calls (no new public API); the cache resets key on the active source's identity and revision instead of LibQuestieDB. The build script follows flight_data.py (download, pin, write one generated file).
- **Not duplicated:** no second quest-facts reader; no copy of QuestieDB's data (§6.20).
- **Integration point:** QuestDB.lua's backend selection, a setting (`questFacts`: QuestieDB or HaploBox, QuestieDB by default) in the Quests settings.
- **Fit:** D001, D005, D009; §6.20, §6.28.
- **Risks:** coverage gaps (EG has givers for 2,583 of 5,790 quests; no class data; no dungeon entrances) give wrong or missing pins or auto-accepts if unknown is read as "any" (pre-mortem 01.0).

## Boxes
- [x] **01.0** (agent) Pre-mortem: a second facts source under every Questing feature (register in pre-mortem.md). It covers at least: observational evidence read as a rule (an incidental quest shared by every seen character turning into a gate; a negative scan hiding a quest from a side), with fixtures for incidental common quests across builds and for contradicting observations.
- [x] **01.1** (agent) Build script `tools/guide_facts.py`: sources pinned in the script (EG Link, ForeverQuestDB `data/`, the client tables from wago.tools as flight_data.py reads them; any client table not used before has its source and terms checked and recorded before it ships), the precedence of research §4 field by field, provenance per field where a record mixes sources, and a build report (counts per source, conflicts, unknowns, dropped). It also reads any recorder exports given to it (02.3). Tests for conflicts, unknowns, the race-mask decoding and a repeat build giving the same bytes run inside `python tests/run.py`.
- [ ] **01.2** (agent) The generated tables in the addon, with their size and load time measured; whether they load with the addon (an index built on first use) or as a load-on-demand addon the game supports is picked from those numbers, the simplest that fits; README Credits for EG Link (CC BY 4.0 credit line) and ForeverQuestDB.
- [ ] **01.3** (agent) QuestDB.lua's HaploBox backend behind the same calls and IDs (dungeon picker included); cache keys on the active source's identity and revision; behaviour tests run the mixed Questing features with each source and with no QuestieDB loaded. Unknown class or eligibility is never read as eligible: no auto-accept and a marked step for it.
- [ ] **01.4** (agent) Parity report (`/hb questfacts` and a test-time script): per QuestDB call and per feature, how many answers each source gives, how many are unknown and how many differ; the numbers recorded in the Progress log.
- [ ] **01.5** (product-owner) In game: probe 5 (research §3), `C_EncounterJournal.GetDungeonEntrancesForMap` on Westfall and The Barrens; then play a while with the HaploBox source picked and report anything wrong (manual-actions.md).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-21, 1, 01.0: pre-mortem written (docs/plans/guides/pre-mortem.md): PM-1 absent read as "no", PM-2 observations as rules, PM-3 position formats, PM-4 caches after a switch; verdict PROCEED WITH GUARDRAILS; guardrails mapped to 01.1, 01.3, 01.4. Docs only.
- 2026-12-21, 2, 01.1: tools/guide_facts.py (inputs read with git show at the pinned commits; ChrRaces race bits from wago.tools, recorded in research §1) and tests/tools/test_guide_facts.py (8 self-tests, run by tests/run.py). Real build at EG b0d2b4e / FQDB de856ea: 5,805 quests (level, minLevel, flags, races 5,790; zone 5,713; objectives 4,292; givers 2,592; turn-ins 2,539; before 1,611 as observations; seen/unseen 5,402; startItem 1,349 raw), 2,252 NPCs (name, points, services; side 1,632), 8,782 objects (names; points 1,637), 6,150 items (vendors 1,749, NPC drops 4,001, object drops 719). Gaps: no class limits, no quest flags meaning or startItem meaning verified yet (raw), no dungeon entrances, no NPC flag bits, no pet food, ForeverQuestDB empty, recorder exports not yet (02.3). GuideFacts.lua 4,356,889 bytes, about 25 MB in Lua 5.1, loads in 0.13 s outside the game; two builds give identical bytes. The generated files stay uncommitted until 01.2 wires them. tests/run.py: lint 0, ruff 0, guide facts 8/8, 2168/2168.
