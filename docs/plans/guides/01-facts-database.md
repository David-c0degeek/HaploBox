# 01 - Facts Database And Its Build

## Goal
HaploBox's own quest, NPC, object and item facts for both factions, built by a rerunnable script from the allowed sources with provenance per record, shipped as Lua tables, and read through QuestDB.lua's existing calls so the guide, pins, tracker and team quests keep working without QuestieDB.

## Integration analysis
TBD in 00.2/00.8: QuestDB.lua is the single reader today (QuestieDB at runtime); its calls and every caller stay, its source changes. The build script lives under tools/ with its own tests; output tables are generated, never hand-edited.

## Boxes
- [ ] **01.0** (agent) Pre-mortem: replacing QuestDB's source under every Questing feature (register in pre-mortem.md).
- [ ] **01.1** (agent) Build script: reads each pinned source, applies the precedence rule (00.5), writes the tables and a build report (counts per source, conflicts, facts dropped).
- [ ] **01.2** (agent) Data tables in the addon, loaded once, sizes measured; README Credits and Licenses/ notices.
- [ ] **01.3** (agent) QuestDB.lua reads HaploBox's tables behind its existing calls; QuestieDB becomes unused and its optional dependency is retired (or kept by a decision row with the reason).
- [ ] **01.4** (agent) Recorded facts (subject 02) outrank imported ones at runtime: a fix table merged over the shipped tables.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
