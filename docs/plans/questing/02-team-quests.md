# 02 - Team Quests And Escorts

> SCOPED (D001, owner 2026-12-09): boxes are written in 00.8.

## Goal
The pre-accept guard first; then which toons have, lack or finished each quest; then escorts: the leader sees whether every follower is on the same step before starting an escort (an escort usually follows a turn-in), and confirms the followers' escort popup with one click when all are ready, if the game allows it. No shared-credit marks (D001).

## Integration analysis
Seeds from research (§2, §6): Quests.lua share and abandon messages; QUEST_ACCEPT_CONFIRM at runtime; QuestieDB questFlags PARTY_ACCEPT (170 of 4,244 quests) when installed; no client escort tag on Forever (research §4).

## Boxes
- [ ] **02.1** (agent) Pre-accept guard (before subject 01): an offer is auto-accepted only when known not to be escort or party-accept (QuestieDB questFlags when installed); unknown offers are left to the player; Quests.lua's auto-accept of team-shared quests obeys it (IsPushableQuest is no proof); tests for known, flagged and unknown offers. The leader's confirm of the followers' escort popup is a later box of this subject (D001 answer 6).
- [ ] **02.2** (agent) TBD after D001.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
