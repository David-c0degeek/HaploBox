# 01 - Quest Pickup And Team Share

> SCOPED (D001, owner 2026-12-09): boxes are written in 00.8.

## Goal
HaploBox picks up (accepts) a quest offer that passes the pre-accept guard; the leader shares each quest it picks up with the team; followers accept the quests the leader shares. No automatic turn-in, no reward choice; a modifier key skips; passive while Zygor is loaded (its settings are not read, §6.28).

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
