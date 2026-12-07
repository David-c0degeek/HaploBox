# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: the Forever APIs and Blizzard UI source for the minimap and its cluster, minimap buttons (LibDBIcon and others), chat frames and their taint rules, tooltips, Edit Mode layouts, the world map, merchant, trainer, summon, loot confirms and taxi; what EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars (ideas only), MBB (Unlicense/MIT) and Leatrix Plus and Leatrix Maps (ideas only) do for each feature in scope. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, family index files); record each reference addon's licence and what may be read.
- [x] **00.2** (agent) Prior-art map: where each subject belongs; what HaploBox already does that overlaps (Core's invites, quests and resurrection; Loot; Bags' gold and slots; Items; tooltip owner lines; Unlock and layout corners; Style and Widgets), so no feature is built twice.
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [x] **00.4** (agent) Verify on the forever UI source each API and frame the subjects rely on: Minimap, MinimapCluster and its children, GetMinimapShape, tracking and calendar buttons, mail; chat frames, ChatFrameUtil filters, edit box, history; GameTooltip anchoring; C_EditMode layouts; WorldMapFrame and coordinates (C_Map); merchant (sell, repair, guild repair), trainer (train all), CONFIRM_SUMMON, loot confirms, taxi and flight times; camera zoom CVars; mark each verified (source file:line) or unverified with the in-game check that settles it.
- [x] **00.5** (agent) Compare EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars, MBB, Leatrix Plus and Leatrix Maps for each feature in scope; record the approach per subject.
- [x] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject; set up only approved tooling.
- [x] **00.7** (agent) Test harness gaps: stubs the subjects need (minimap, chat frames, merchant, trainer, Edit Mode, world map) and how secret traps extend to them.
- [x] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes, Integration analysis seeds); doc surfaces to touch; confirm which subjects run a pre-mortem (at least 01, 02, 04, 06); ask the owner about the gatherers' see-through minimap; readiness summary.

## Findings
Full notes with file:line evidence in `research.md`.

## Readiness summary
Ready. The APIs in research §4 are verified on the Forever source (d9c22e3); unverified until their owner checks: the camera maximum, flight time accuracy, the full-screen minimap's drawing, mask and pin alignment (08), and the sell and mail prompts' scope (05.0, owner). Approaches per subject are D006-D010; owner answers D004 (loot prompts: the two loot prompts; sell and mail wait for 05.0) and D005 (gatherer map: build, subject 08). Pre-mortems run before 01, 02, 04, 06 and 08. Doc surfaces: README (features), docs/code-rules.md (a shared minimap-shape and coordinate helper), docs/compliance.md (05 automation rows), the options pages. Each subject adds its stubs to tests/stubs.lua (research §7). Integration analysis seeded in every subject file.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic: n/a, docs only (no code changed)
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-07)
- Keep: evidence with file:line for every API and reference; the decision per subject (D006-D010) before code; Integration analysis seeded from the real prior art (Nodes' round map, the Flights taxi hook, IsMainWindow).
- Fix before closing: none left. Codex #521 caught the sell and mail prompts described wrongly to the owner; fixed by D004 and the owner's 05.0 answer ("Loot and rolls only").
- Record: lesson in lessons.md (describe a game prompt from the client source before asking the owner).
- Risk: the in-game checks named in the readiness summary (camera maximum, flight times, full-screen minimap drawing) stay unverified until their owner boxes.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 00.1-00.8: research.md (licences, prior art, baseline 1160/1160 and 0 lint warnings at d08cf1d, Forever APIs with file:line, references compared, capability discovery rejected, harness gaps); owner answers D004 and D005; decisions D006-D011; subject 08 added; Integration analysis seeded in 01-08. Docs only.
- 2026-12-07, 2, Hindsight: CLOSE (Codex #521-#523 on the research; owner answer 05.0 recorded).
