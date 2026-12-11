# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: every game window on Forever that the quest windows part does not style, its template and load-on-demand status, the HaploBox parts that already touch it, the risks of skinning it, and what reference addons do; then the owner's design choices. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance); record each reference's licence and what may be read (research §4).
- [x] **00.2** (agent) Prior-art map: HB.WindowSkin and QuestWindows, and every HaploBox part that hooks, parks or anchors to a game window (research §0, §1, §3).
- [x] **00.3** (agent) Baseline `python tests/run.py`: 1663/1663, lint 0 at 2836903; §2 Verification-commands table confirmed.
- [x] **00.4** (agent) Window inventory on the Forever UI source, with file:line, template, load-on-demand status and fit for the panel spec, resolved through check.py's own loaded-file list (research §1).
- [x] **00.5** (agent) Risks from the source: the panel manager's secure layout, protected children, secret aspects, Edit Mode, other HaploBox parts, other skin addons, client updates (research §3).
- [x] **00.6** (agent) Reference comparison: EllesmereUIBlizzardSkin ideas only; no permissive reference skins game windows (research §4).
- [x] **00.7** (agent) Capability discovery: a named web search for maintained window-skin libraries and addons with a permissive licence; record adopt/defer/reject (research §5: nothing to adopt).
- [x] **00.8** (agent) Bake the owner's answers into the plan: decisions, subject boxes, gates, which subjects run a pre-mortem; strike subjects the owner drops.
- [x] **00.9** (product-owner) Answer the design questions in manual-actions.md 00.9.
- [x] **00.10** (product-owner) In game, before subject 02: the open checks in manual-actions.md 00.10 (`/dump <window>:IsProtected()` on each target window, the group finder style, the item text background, transmog and item upgrade on Forever).

## Hindsight checkpoint
- [x] Sweep: subject 00 changed docs only (research, plan, subject files, roadmap); no code to sweep.
- [x] Captain Hindsight review recorded (2026-12-11):
  - Keep: research with Forever file:line evidence; licences read from primary pages; the owner's answers in one decision row (D002) and baked into every subject.
  - Fix before closing: none left (review rounds added CommunitiesFrame, the guild log, the combat baseline for the taint gate and the owner gate rows).
  - Record: lesson L1 below.
  - Risk: CollectionsJournal is protected (out-of-combat skinning only); PlayerSpellsFrame was not probed (03 checks it before skinning).
  - Verdict: CLOSE.
- [x] Verdict is `CLOSE`

## Progress log
- 2026-12-11, 1, 00.1-00.6: docs/plans/windowlook/research.md recorded (read-only research of the Forever UI source and HaploBox); baseline 1663/1663, lint 0 at 2836903; owner questions mirrored to manual-actions.md 00.9.
- 2026-12-11, 2, 00.7: capability discovery recorded in research §5: Aurora, ElvUI, NDui, AddOnSkins, Scoot, BetterBlizzSkins and Forevermore Classic UI all rights reserved; the MIT hits do another job; nothing adopted.
- 2026-12-11, 3, 00.9, 00.10: owner answered the design questions and ran the in-game checks (D002).
- 2026-12-11, 4, 00.8: D002 baked into subjects 01-06 (quest windows folded into 01, groups off by default, the bank and the auction house rules in 02 and 03, CollectionsJournal out of combat, controls and portrait in 05, every custom-art window in 06); pre-mortem stays box 01.1.
