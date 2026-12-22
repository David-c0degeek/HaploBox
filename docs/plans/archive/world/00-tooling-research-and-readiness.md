# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: what RareScanner, NodeSight, Spy with Spy Guild KOS Sync, and BugSack with BugGrabber do on Forever and under which licence; the Forever APIs for vignettes, nameplates, minimap tracking, soft interact and error handling; what HaploBox already does (Nodes, Alerts, Hazards, pins, Quests' blocked-action check); and the owner's scope choices. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance); record each reference's licence and what may be read (research §1).
- [x] **00.2** (agent) Prior-art map: what HaploBox already does that overlaps (Nodes, Alerts, Hazards, map pins, team messages, the blocked-action check in Quests), so no feature is built twice (research §2).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`: 1836/1836, lint 0) and confirm the §2 Verification-commands table.
- [x] **00.4** (agent) Check on the forever UI source the APIs the proposed subjects rely on (vignettes, nameplates, tracking, soft interact, error events) (research §3). What the source cannot settle goes to an in-game probe box in the subject that needs it: the rare vignette probe is 03.1 and 03.2, and subject 03's other boxes wait for its result.
- [x] **00.5** (agent) Compare the references per proposed subject and what the team adds (research §4, §6).
- [x] **00.6** (agent) Capability discovery: a named web search for each reference; record adopt, defer or reject (research §5).
- [x] **00.7** (agent) Test harness gaps: the stubs each proposed subject needs (research §7).
- [x] **00.8** (agent) Bake the owner's answers into the plan: decision rows, subject boxes, gates, Integration analysis, which subjects run a pre-mortem; play each answer back in one line before building on it.
- [x] **00.9** (product-owner) Answer the scope questions (research §8, manual-actions.md 00.9) and the backlog question on R006.

## Hindsight checkpoint
- [x] Sweep: subject 00 changes docs only; confirmed (git log 1658eb4..e88c908 --stat lists docs/ only).
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-15)
- **Keep:** research from the installed addons, the forever UI source and HaploBox's code, with file:line; licences recorded per addon with checked or unverified status; the vignette question turned into a probe box (03.1, 03.2) instead of a guess; the owner's answers played back in research §8 and recorded as D001-D007, with P032 promoted.
- **Fix before closing:** none.
- **Record:** lesson added to lessons.md: an owner's conditional yes ("if ... and it is legal") is a condition the box checks, not a blanket approval. Pre-mortem register created for 01 (pre-mortem.md).
- **Risk:** D004 is the plan's reading of "All" for the two sync questions (guild, Spy Guild KOS Sync users); the owner may correct it before 04.5. Whether rares show as vignettes on Forever is open until 03.2. No code ran in this subject, so nothing in game was verified.
- **Verdict:** CLOSE

## Progress log
- 2026-12-15, 1, 00.1-00.7: docs/plans/archive/world/research.md written from the installed addons (read only), the forever UI source and HaploBox's code; baseline 1836/1836, lint 0 (the last full run of the Questing plan's dungeon guides, same tree). Owner questions mirrored to manual-actions.md 00.9.
- 2026-12-15, 2, 00.8-00.9: owner answers (Q0 yes; Q1 all; Q2 all, and on one client whatever an addon may legally do; Q3 all; Q4 yes; Q5 keep R006 deferred) baked in: plan D001-D007, roadmap P032 and R006, boxes and Integration analysis in subjects 01-04, pre-mortem boxes 01.0 and 04.0, gate rows (R006, compliance rows); manual-actions.md updated. Playback in research §8. Docs only; no code changed.
