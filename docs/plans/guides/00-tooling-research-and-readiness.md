# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: each allowed source's licence at a pinned revision, its format, coverage of WoW Forever and both factions, and how its facts map to what QuestDB.lua answers today; what the Forever client gives at runtime (quest, map, taxi and position APIs); what HaploBox already has (Guide, QuestDB, QuestPins, GuideArrow crossings and walked ways, Flights, Desk's on-disk merge); and the owner's scope choices. Turn findings into rules, gates and boxes (research.md).

## Boxes
- [ ] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, Questing D014-D019); record each source's licence file at a pinned revision and exactly what may be shipped (research §1).
- [ ] **00.2** (agent) Prior-art map: what HaploBox already does that this plan replaces or extends (QuestDB.lua's calls and callers, Guide's step model, GuideArrow's guideCrossings and guidePaths, Flights, QuestPins, Desk merge), so nothing is built twice (research §2).
- [ ] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table; name the build script's own check (Python: ruff, run inside tests/run.py).
- [ ] **00.4** (agent) Check on the forever UI source the APIs the subjects rely on (C_QuestLog, C_Map positions, taxi nodes, map exploration, quest givers' GUIDs); what the source cannot settle becomes an in-game probe box in the subject that needs it (research §3).
- [ ] **00.5** (agent) Source comparison: per fact kind (quest basics, givers and turn-ins, objectives and their places, items and drops, chains, faction and race), which source covers it for Forever, at what quality, and the precedence rule between sources and recordings (research §4).
- [ ] **00.6** (agent) Capability discovery: named searches for each source and for existing MIT route or walk-graph code; record adopt, defer or reject (research §5).
- [ ] **00.7** (agent) Test harness gaps: stubs and fixtures each subject needs, including a small fixture of each source format (research §7).
- [ ] **00.8** (agent) Bake the owner's answers into the plan: decision rows, boxes, gates, Integration analysis, which subjects run a pre-mortem (at least 01, which replaces QuestDB's data source); play each answer back in one line.
- [ ] **00.9** (product-owner) Answer the scope questions in research §8 (manual-actions.md 00.9).

## Hindsight checkpoint
- [ ] Sweep: subject 00 changes docs only; confirm from git log --stat.
- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
