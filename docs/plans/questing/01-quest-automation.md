# 01 - Quest Automation

> PROPOSED: boxes are written once the owner's scope answer is in (D001).

## Goal
Accept and turn in quests from NPCs, skip quests that cost something, a modifier key skips; the owner decides reward choice and how it lives beside Zygor's auto accept.

## Prerequisite
The pre-accept guard (02.1) ships first: an NPC offer is auto-accepted only when it is known not to be an escort or party-accept quest; an unknown offer is left to the player.

## Integration analysis
Seeds from research (§2, §6): Quests.lua accepts quests shared by team members; Gossip.lua picks vendor and flight-master options; Leatrix Plus's AutomateQuests (ideas only) was the team's; Zygor's auto accept is probably still on (research §5).

## Boxes
- [ ] **01.1** (agent) TBD after D001.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
