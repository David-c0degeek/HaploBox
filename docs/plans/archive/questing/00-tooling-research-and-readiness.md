# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: what Questie and QuestieDB, Zygor (ideas only), What's Training (MIT), Forever Dungeon Journal (ideas only), AtlasLoot (GPLv2) and LegacyTracker (index entry only, source never opened) do; the Forever APIs for the quest log, quest frames and gossip, trainers, map pins and the Encounter Journal; what HaploBox already does (Quests, QuestTracker, Gossip, Train all, Nodes pins); and the owner's scope choices. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, refs index); record each reference's licence and what may be read (research §1).
- [x] **00.2** (agent) Prior-art map: what HaploBox already does that overlaps (Quests share and abandon, QuestTracker hide, Gossip, Train all, Nodes pins, Items), so no feature is built twice (research §2).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`: 1350/1350, lint 0 at d2b8602) and confirm the §2 Verification-commands table.
- [x] **00.4** (agent) Verify on the forever UI source the APIs the proposed subjects rely on (quest log, QUEST_DETAIL/PROGRESS/COMPLETE, QUEST_ACCEPT_CONFIRM, C_QuestLog.IsPushableQuest, quest tags, map pin templates, trainer services, Encounter Journal), each with file:line or the in-game check that settles it (research §3, §4).
- [x] **00.5** (agent) Compare the references per proposed subject and record the approach (research §1, §6).
- [x] **00.6** (agent) Capability discovery (named web search for each reference and for runtime QuestieDB use); record adopt/defer/reject.
- [x] **00.7** (agent) Test harness gaps: stubs the chosen subjects need (quest frames and events, gossip, QuestieDB shape, trainer, map pins).
- [x] **00.8** (agent) Bake the owner's answers into the plan: D001, subject boxes, gates, Integration analysis seeds, which subjects run a pre-mortem; bring research §4.2, §6-8 and §6.20 in line with the chosen scope or label them superseded alternatives. An unset PARTY_ACCEPT bit in incomplete data does not by itself make an unknown offer safe (review note). Also (review note): Zygor overlap is settled by Zygor being loaded, not by reading its settings; write the exact escort readiness checks and the leader-confirm verification into 02.
- [x] **00.9** (product-owner) Answer the scope questions (manual-actions.md 00.9, research §8) and the backlog questions R017 and R019; carry the R006 deferral forward or pull it in.

## Hindsight checkpoint
- [x] Sweep: subject 00 changed docs only (research, plan, subject files, roadmap); no code to sweep. The backlog code done meanwhile (R017, R019) was reviewed on its own.
- [x] Captain Hindsight review recorded (2026-12-09):
  - Keep: research with file:line evidence; the capability discovery by name; the owner's answers baked into D001, D002 and D004 with the review notes carried into 02 and 01.
  - Fix before closing: none left (Codex rounds fixed the shared-credit note, the escort wording and the data-source rules).
  - Record: lesson L1 in lessons.md (play the owner's answers back before building on them).
  - Risk: the leader's escort confirm may not be allowed by the client (02.4-02.6 decide it); QuestieDB as an optional dependency is a deviation from its docs (the reader, 02.1); guide quality depends on our own fixes (08.8).
  - Verdict: CLOSE.
- [x] Verdict is `CLOSE`

## Progress log
- 2026-12-09, 1, 00.1-00.5: docs/plans/archive/questing/research.md written (research subagent, report only); baseline 1350/1350, lint 0 at d2b8602. Owner questions mirrored to manual-actions.md 00.9.
- 2026-12-09, 2, 00.6: capability discovery recorded in research §9: a named web search per reference (QuestieDB, Zygor, Forever Dungeon Journal, AtlasLoot, LegacyTracker, What's Training) plus quest automation, with links and a disposition each; nothing adopted.
- 2026-12-09, 3, 00.9 (00.8 in part): owner answered (D001, D002, D004); plan §1, §3, §4, §5, risks and gates, subject goals, manual actions, research labels and the roadmap updated; subject 06 abandoned; 07 renamed to quest windows. Open in 00.8: subject boxes and pre-mortem subjects.
- 2026-12-09, 4, 00.7, 00.8: subject boxes for 01-05, 07 and 08 written from D001 (escort readiness and the leader confirm behind an owner probe in 02; Zygor detected by being loaded in 01); pre-mortem boxes 02.0/01.1, 04.1, 07.1, 08.1; the harness stubs each subject needs are named in its first code box ("Harness:") and land with that box; owner boxes mirrored to manual-actions.md. Backlog R017 and R019 done before (D002).
