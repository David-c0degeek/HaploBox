# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: each allowed source's licence at a pinned revision, its format, coverage of WoW Forever and both factions, and how its facts map to what QuestDB.lua answers today; what the Forever client gives at runtime (quest, map, taxi and position APIs); what HaploBox already has (Guide, QuestDB, QuestPins, GuideArrow crossings and walked ways, Flights, Desk's on-disk merge); and the owner's scope choices. Turn findings into rules, gates and boxes (research.md).

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, Questing D014-D019); record each source's licence at a pinned revision, for its data export itself and not only its code, and exactly what may be shipped and with which attribution (research §1).
- [x] **00.2** (agent) Prior-art map: what HaploBox already does that this plan replaces or extends (QuestDB.lua's calls and callers, Guide's step model, GuideArrow's guideCrossings and guidePaths, Flights, QuestPins, Desk merge), so nothing is built twice. Enumerate every public QuestDB call and every direct QuestieDB consumer (QuestTargets.lua and TownServices.lua read LibQuestieDB for their cache keys), with the fields each uses and what "unknown" means there: NPC flags and services, vendors and pet food, faction templates, dungeon area IDs and entrances, the object name index, prerequisites, objectives, holidays, profession sources (research §2).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table; define the facts build's invocation, tests and repeat-build hash check (Python: ruff, run inside tests/run.py).
- [x] **00.4** (agent) Check on the forever UI source the APIs the subjects rely on (C_QuestLog, C_Map positions and map transforms, phases and elevation, taxi nodes known per faction and per toon and flight times, map exploration, quest givers' GUIDs; how to tell walking from flying, swimming, falling, death, teleports and instances); what the source cannot settle becomes an in-game probe box in the subject that needs it (research §3).
- [x] **00.5** (agent) Source comparison: per fact kind (quest basics, givers and turn-ins, objectives and their places, items and drops, chains, faction and race), which source covers it for Forever, at what quality, and the precedence rule between sources and recordings, field by field (research §4). Also: how recordings travel between accounts (Desk's on-disk merge or the existing trusted team messages), who owns which records, and the memory and CPU limits for the merged graph and its search.
- [x] **00.6** (agent) Capability discovery: named searches for each source and for existing MIT route or walk-graph code; record adopt, defer or reject (research §5).
- [x] **00.7** (agent) Test harness gaps: stubs and fixtures each subject needs, including a small fixture of each source format (research §7).
- [x] **00.8** (agent) Bake the owner's answers into the plan: decision rows, boxes, gates, Integration analysis, which subjects run a pre-mortem (at least 01, which replaces QuestDB's data source); play each answer back in one line.
- [x] **00.9** (product-owner) Answer the scope questions in research §8 (manual-actions.md 00.9), including whether this plan's trials replace the Questing plan's guide checks (08.7-08.9) and arrow checks (12.5-12.6), whether QuestieDB is retired, and what happens to Zygor.

## Hindsight checkpoint
- [x] Sweep: subject 00 changes docs only (research.md, the plan, manual-actions.md).
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-21)
- **Keep:** licences checked on the data exports at pinned commits; every QuestDB call and direct QuestieDB consumer mapped with its unknown semantics; the transport gap in the on-foot test found before the recorder is built.
- **Fix before closing:** none.
- **Record:** D005-D009 as agent defaults under the owner's autopilot instruction; lesson: a source's licence and its data's origin are separate checks (pfQuest MIT, data from GPL databases).
- **Risk:** EG Link's coverage leans Horde and most records come from few players; class limits for Forever quests have no imported source; ForeverQuestDB adds nothing yet. The probes in research §3 are unverified until their subjects run them.
- **Verdict:** CLOSE

## Progress log
- 2026-12-21, 3, review round 2: every EG before-set is ordering-only (a hard gate needs a verified requirement); positive faction and class observations prove only what was seen, negative scans never exclude; §5 pfQuest row cross-check only; 01.0 names the observational-evidence risk with fixtures; 01.2 picks the load mechanism from measurements; new client tables get a terms check.
- 2026-12-21, 2, follow-through on review: research §4 precedence rewritten after D009 (pfQuest ships and decides nothing; EG tie rule; faction from positive and negative scans; race mask decoded to IDs; class and exclusive groups unknown; prerequisites as hard gates only when stable, else ordering only; names vs quest prose; walkable ground only from recordings); staged QuestieDB cutover behind a setting with a parity report (01); offline merge of every account's export (02.3); facts build command in §2; Integration analysis for 01-05; probes 1-6 as owner boxes 01.5, 02.7, 04.6; caps scheduled in 02.4 and 04.3.
- 2026-12-21, 1, 00.1-00.9: research.md written (sources and licences at pinned commits, prior-art map, Forever APIs, source comparison, capability discovery, harness gaps, owner questions). Owner on 2026-12-21: autopilot, stop only when really needed; Q1-Q6 settled as agent defaults D005-D009 (playback in research §8), the rest asked at 05. Docs only.
