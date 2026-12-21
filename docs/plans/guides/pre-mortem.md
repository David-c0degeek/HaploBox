# Pre-Mortem Record

> Plan-scoped bridge between the pre-mortem of subject 01 (facts database, 2026-12-21), its implementation and the Captain Hindsight review.
> **History rule.** Prediction fields describe what was believed before implementation; hindsight appends calibration alongside them.

## Pre-mortem (2026-12-21)

**Failed future.** A month after the HaploBox facts source shipped, the owner turns it off: with it picked, the team accepted an escort a follower could not finish, a quest pin sat across the zone from its giver, a starting-zone quest vanished from the Alliance guide, and switching back to QuestieDB mid-session left the town services and quest targets showing the other source's answers until a reload.

### PM-1 — High — a different "not known"

**Failure** — Callers decide what nil allows (QuestDB.lua:127-133: "Callers decide what nil allows"). The new backend answers false where the source has no field (an empty flags value, a missing `sourceItemId`-like field read as "none"), and automation that only acts on a firm answer acts: Quests.lua:289-302 accepts when StartsForGroup is not true and ProvidesItem is true, Quests.lua:291 treats StartsForGroup == false as safe.
**Cause** — EG Link has no quest flags and no class limit (research §1, §4); a builder that fills absent fields with defaults turns "not recorded" into "no".
**Basis** — [evidence: QuestDB.lua:127-145 nil/false contract; Quests.lua:289-302, 465, 629; research §4 Class and Faction rows] [inference: a generated table with default values loses the difference].
**Detection** — Silent in production (an auto-accept looks like normal play); before merge only if the automation tests run on the new backend.
**Mitigation** — The generated tables hold only fields a source states; the backend returns nil for every absent field, false only from a stated value. The automation and Questing behaviour tests run with each backend; a parity test counts nil, false and true per call for both sources on a fixture.

### PM-2 — High — observations turned into rules

**Failure** — A quest disappears for a side or a class, or is held behind an unrelated quest: EG's `before` set holds every quest the few seen characters shared (DATASETS.md quest_prerequisites), and `noDataFactions` counts scans that got nothing.
**Cause** — Reading observed co-occurrence as a requirement.
**Basis** — [evidence: EG DATASETS.md quest_prerequisites and quest_scan; QuestDB.lua Q.Prerequisites feeds the guide's gates (research §2)].
**Detection** — Silent: a hidden quest leaves no trace.
**Mitigation** — research §4: `before` orders steps and never hides; negative scans never exclude; positive observations prove only what was seen. Fixtures: an incidental common quest present in two builds; a quest with a positive and a negative scan for one side; the builder must keep both quests visible.

### PM-3 — Medium — positions of another kind

**Failure** — Pins land beside the road where players stood, or at the world origin: EG positions are where the character stood ({instance, uiMap, mapX, mapY 0-1, worldX, worldY}), combat-log positions are world yards with uiMap 0 in instances, while QuestDB.Spawns returns {map, x 0-1, y 0-1} built from QuestieDB's 0-100 zone coordinates (QuestDB.lua:270-293).
**Cause** — Several position formats under one field name.
**Basis** — [evidence: EG DATASETS.md positions paragraph; QuestDB.lua places()].
**Detection** — Before merge if the builder's tests check formats; else in production as wrong pins.
**Mitigation** — The builder takes only {uiMap, mapX, mapY} with uiMap > 0 and 0 <= x, y <= 1, drops combat-log world positions, clusters repeated visits to one point per place, and its tests feed each format.

### PM-4 — Medium — caches from the other source

**Failure** — After switching `questFacts`, QuestTargets, TownServices and QuestDB keep answers from the previous source until /reload.
**Cause** — Their caches reset only when the LibQuestieDB table changes (QuestDB.lua:66-82, QuestTargets.lua:152-156, TownServices.lua:137-141).
**Basis** — [evidence: those lines (research §2)].
**Detection** — Before merge with a switch test; else in production as stale answers.
**Mitigation** — One source identity (source name plus revision) that every cache keys on; a behaviour test switches the setting at runtime and checks fresh answers.

## Assumptions that could betray us
- EG Link's NPC and object IDs are the client's creature and gameobject IDs, the same that QuestieDB uses → otherwise every giver lookup misses → check on the fixture: an NPC both sources know has the same ID and a nearby position.
- The generated table loads within the game's file and memory limits → otherwise a load error or a stall → measured in 01.2.

## Plan guardrails
- [PM-1] 01.1, 01.3: absent stays absent (nil); automation and Questing tests per backend; parity counts per call (01.4).
- [PM-2] 01.0 fixtures, 01.1 rules (research §4).
- [PM-3] 01.1 position rules and format tests.
- [PM-4] 01.3 source identity in every cache key; runtime switch test.

## Verdict
PROCEED WITH GUARDRAILS.

## Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Absent fields read as "no"; automation acts | Defaults fill absent fields | QuestDB.lua:127-145; Quests.lua:289-302 | Silent | nil for absent; tests per backend; parity counts | 01.1, 01.3, 01.4 | Pending |
| PM-2 | High | Observations hide quests | Co-occurrence read as requirement | DATASETS.md quest_prerequisites, quest_scan | Silent | Ordering only; negatives never exclude; fixtures | 01.0, 01.1 | Pending |
| PM-3 | Medium | Pins at wrong places | Mixed position formats | DATASETS.md positions; QuestDB.lua places() | Before merge (tests) | Map positions only, clustered, format tests | 01.1 | Pending |
| PM-4 | Medium | Stale caches after a switch | Caches key on LibQuestieDB | QuestDB.lua:66-82; QuestTargets.lua:152-156; TownServices.lua:137-141 | Before merge (switch test) | Source identity key; switch test | 01.3 | Pending |

## Captain Hindsight calibration
TBD
