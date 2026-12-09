# 02 - Team Quests And The Multibox Mode

> PROPOSED: boxes are written once the owner's scope answer is in (D001).

## Goal
Which toons have, lack or finished each quest; shared-credit marks; escort and party-accept steps flagged and never auto-accepted.

## Integration analysis
Seeds from research (§2, §6): Quests.lua share and abandon messages; QUEST_ACCEPT_CONFIRM at runtime; QuestieDB questFlags PARTY_ACCEPT (170 of 4,244 quests) when installed; no client escort tag on Forever (research §4).

## Boxes
- [ ] **02.1** (agent) Pre-accept guard (before subject 01): an offer is auto-accepted only when known not to be escort or party-accept (QuestieDB questFlags when installed); unknown offers are left to the player; Quests.lua's auto-accept of team-shared quests obeys it (IsPushableQuest is no proof); tests for known, flagged and unknown offers. Leader-confirmed follower prompts are a separate owner decision (00.9 question 6).
- [ ] **02.2** (agent) TBD after D001.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
