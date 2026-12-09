# 08 - Guides With The Multibox Mode

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
HaploBox's own guide steps, generated at runtime from the installed QuestieDB (chains, levels, zones, coordinates), plus HaploBox's own hand-written fixes and routes where the generated order is poor; a multibox-friendly mode that keeps the team on the same step (escort steps as in 02). Zygor ideas only.

## Integration analysis
Seeds from research (§2, §6): Zygor (proprietary): ideas only (step types, the arrow, multibox sync); QuestieDB chains (preQuestSingle, preQuestGroup, nextQuestInChain) and coordinates at runtime; the tracker (03) and pins (04) to show the current step.

## Boxes
- [x] **08.1** (agent) Pre-mortem for guides: PM-* risks with Plan refs (a poor generated order, the team split across steps, QuestieDB gaps).
- [ ] **08.2** (agent) Design note: the step model (accept, turn in, kill, collect, go to, fly; ideas from Zygor's step types), how the order is generated from QuestieDB (level band, zone, chains, distance), the file format of HaploBox's own fixes and routes (MIT, in the repo), and the multibox-friendly mode (a step advances when every toon has done it; escort steps use 02.3). Written to the plan, owner agrees in 08.3.
- [ ] **08.3** (product-owner) Agree the step model and the multibox mode.
- [ ] **08.4** (agent) Generator and current step: the leader's current step from its level, zone, quest log and turned-in quests; the game's super-track or waypoint as the arrow. Tests with a QuestieDB stub.
- [ ] **08.5** (agent) Guide view in the tracker (03): current step, the next few, skip.
- [ ] **08.6** (agent) Multibox mode: the step waits for the team (02.2) and shows who is behind.
- [ ] **08.7** (product-owner) Trial run: a zone with the team on the generated guide; note each poor step (where, what was wrong) in manual-actions.md or the chat.
- [ ] **08.8** (agent) First fixes and routes from the 08.7 notes, as data in the repo.
- [ ] **08.9** (product-owner) In game: the same zone with the fixes; then Zygor is uninstalled.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 08.1: pre-mortem PM-14 (poor generated order, ineligible quests), PM-15 (the team split across steps), PM-16 (QuestieDB gaps), PM-17 (the arrow fighting the player or another addon), with guardrails and Plan refs 08.2-08.8. Doc only.
