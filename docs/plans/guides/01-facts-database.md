# 01 - Facts Database And Its Build

## Goal
HaploBox's own quest, NPC, object and item facts for both factions, built by a rerunnable script from the allowed sources with provenance per record, shipped as Lua tables, and read through QuestDB.lua's existing calls so the guide, pins, tracker and team quests keep working without QuestieDB.

## Integration analysis
TBD in 00.2/00.8: QuestDB.lua is the single reader today (QuestieDB at runtime); its calls and every caller stay, its source changes. The build script lives under tools/ with its own tests; output tables are generated, never hand-edited.

## Boxes
- [ ] **01.0** (agent) Pre-mortem: replacing QuestDB's source under every Questing feature (register in pre-mortem.md).
- [ ] **01.1** (agent) Build script: reads each pinned source, applies the precedence rule (00.5) field by field, writes the tables with provenance per field where a record mixes sources, and a build report (counts per source, conflicts, unknowns, facts dropped); a rerun gives the same bytes (hash test); conflict and unknown cases tested.
- [ ] **01.2** (agent) Data tables in the addon, loaded once, sizes measured; README Credits and Licenses/ notices.
- [ ] **01.3** (agent) QuestDB.lua reads HaploBox's tables behind its existing calls, with the same step APIs and IDs and the dungeon picker; the direct LibQuestieDB cache keys (QuestTargets, TownServices) use the database's identity and revision instead; tests run the mixed Questing features with no QuestieDB loaded. QuestieDB's optional dependency is retired only once every field 00.2 lists is covered or out of scope by a decision row.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
