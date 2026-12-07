# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: the Forever APIs and Blizzard UI source for the minimap and its cluster, minimap buttons (LibDBIcon and others), chat frames and their taint rules, tooltips, Edit Mode layouts, the world map, merchant, trainer, summon, loot confirms and taxi; what EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars (ideas only), MBB (Unlicense/MIT) and Leatrix Plus and Leatrix Maps (ideas only) do for each feature in scope. Turn findings into rules, gates and boxes.

## Boxes
- [ ] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, family index files); record each reference addon's licence and what may be read.
- [ ] **00.2** (agent) Prior-art map: where each subject belongs; what HaploBox already does that overlaps (Core's invites, quests and resurrection; Loot; Bags' gold and slots; Items; tooltip owner lines; Unlock and layout corners; Style and Widgets), so no feature is built twice.
- [ ] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [ ] **00.4** (agent) Verify on the forever UI source each API and frame the subjects rely on: Minimap, MinimapCluster and its children, GetMinimapShape, tracking and calendar buttons, mail; chat frames, ChatFrameUtil filters, edit box, history; GameTooltip anchoring; C_EditMode layouts; WorldMapFrame and coordinates (C_Map); merchant (sell, repair, guild repair), trainer (train all), CONFIRM_SUMMON, loot confirms, taxi and flight times; camera zoom CVars; mark each verified (source file:line) or unverified with the in-game check that settles it.
- [ ] **00.5** (agent) Compare EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars, MBB, Leatrix Plus and Leatrix Maps for each feature in scope; record the approach per subject.
- [ ] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject; set up only approved tooling.
- [ ] **00.7** (agent) Test harness gaps: stubs the subjects need (minimap, chat frames, merchant, trainer, Edit Mode, world map) and how secret traps extend to them.
- [ ] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes, Integration analysis seeds); doc surfaces to touch; confirm which subjects run a pre-mortem (at least 01, 02, 04, 06); ask the owner about the gatherers' see-through minimap; readiness summary.

## Findings
Full notes with file:line evidence in `research.md`.

## Readiness summary
TBD

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
