# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: what HaploBox already has for buffs, guides and quest filtering; the Forever APIs for auras and aura containers, trade skills and the calendar; the data sources and their licences (What's Training, QuestieDB, AtlasLoot, Questie, Zygor, EllesmereUI); and the owner's scope choices. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance); record each reference's licence and what may be read (research §1.3, §2.3, §3.3).
- [x] **00.2** (agent) Prior-art map: what HaploBox already does that overlaps (Auras, Party's required buffs, Dispels, Training, Guide and its window, TownServices, QuestDB, QuestTargets) (research §1.1, §2.1, §3.1).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`) in this worktree and confirm the §2 Verification-commands table: 2028/2028, lint 192 files 0 warnings (2026-12-18, commit 36ef8ae).
- [x] **00.4** (agent) Check on the forever UI source the APIs the subjects rely on (research §1.2, §2.2, §3.3). Open for an in-game probe: whether an aura container slot limited to spell IDs shows a team member's buff in combat (02), and whether the trade skill window gives the difficulty of unlearned recipes (03).
- [x] **00.5** (agent) Compare the references per subject and what the team adds (research).
- [ ] **00.6** (agent) Capability discovery: a named web search for each reference (Buffwatch, PallyPower, profession levelling addons, holiday quest addons); record adopt, defer or reject.
- [ ] **00.7** (agent) Test harness gaps: the stubs each subject needs (aura containers with spell filters, C_TradeSkillUI, C_Calendar).
- [ ] **00.8** (agent) Bake the owner's answers into the plan: decision rows, subject boxes, gates, Integration analysis, pre-mortem boxes; play each answer back in one line before building on it.
- [x] **00.9** (product-owner) Answer the scope questions (manual-actions.md 00.9).

## Hindsight checkpoint
- [ ] Sweep: subject 00 changes docs only.
- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-18, 1, 00.1, 00.2, 00.4, 00.5: research.md written from HaploBox's code, the forever UI source, the installed QuestieDB (quest counts from its baked rows) and the reference addons (read only). Owner questions in manual-actions.md 00.9. Docs only.
- 2026-12-18, 2, 00.3: baseline in D:/repos/HaploBox-plan12 at 36ef8ae: python tests/run.py exit 0, 2028/2028, lint 192 files 0 warnings.
- 2026-12-18, 3, 00.9: owner answers recorded as D002-D016 (played back in manual-actions.md); subject boxes and Integration analysis written for 01-03; 02 gets a pre-mortem (D017).
