# 01 - Quest Pickup And Team Share

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
HaploBox picks up (accepts) a quest offer that passes the pre-accept guard; the leader shares each quest it picks up with the team; followers accept the quests the leader shares. No automatic turn-in, no reward choice; a modifier key skips; passive while Zygor is loaded (its settings are not read, §6.28).

## Prerequisite
The pre-accept guard (02.1) ships first: an NPC offer is auto-accepted only when it is known not to be an escort or party-accept quest; an unknown offer is left to the player.

## Integration analysis
Seeds from research (§2, §6): Quests.lua accepts quests shared by team members; Gossip.lua picks vendor and flight-master options; Leatrix Plus's AutomateQuests (ideas only) was the team's; Zygor's auto accept is probably still on (research §5).
Seeds (00.8): Quests.lua already accepts a quest a team member shares (QUEST_ACCEPT_CONFIRM is not that path: it is the escort prompt, 02); Gossip.lua's panel handling; the guard (02.1) is the one classifier both 01.2 and 01.4 call. Leatrix Plus behaviour is ideas only.

## Boxes
- [x] **01.1** (agent) Pre-mortem for quest pickup and team share, run with 02's (02.0) before 02.1: PM-* risks recorded in docs/plans/questing/pre-mortem.md with Plan refs.
- [ ] **01.2** (agent) Pickup: a quest offer (quest detail, gossip and greeting panels) that the pre-accept guard (02.1) passes is accepted; Shift held skips; its own switch; never turns a quest in and never picks a reward. While Zygor is loaded the part does nothing and says so once (Zygor is detected by its addon being loaded, never by reading its settings). Tests: a guarded offer, a flagged and an unknown offer left alone, Shift, Zygor loaded, part off. Harness: quest detail, greeting and gossip quest stubs, C_AddOns.IsAddOnLoaded.
- [ ] **01.3** (agent) The leader shares: a quest the leader accepts is shared with the party when the game allows it (C_QuestLog.IsPushableQuest) and the guard passes it; others the leader shares by hand. Tests: shared once, not shared when not pushable or flagged, not shared by followers.
- [ ] **01.4** (agent) Followers accept the leader's shares: Quests.lua's existing accept of a shared quest takes it only from the leader and only when the guard passes it. Tests: from the leader, from another member (left alone), flagged and unknown (left alone).
- [ ] **01.5** (product-owner) In game: pickup at an NPC, Shift skips, the leader's pickup reaches the followers and they accept it; an escort offer is left alone; with Zygor loaded the part stays passive.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 01.1: pre-mortem run with 02.0 (PM-1, PM-2, PM-5 own 01 boxes), docs only.
