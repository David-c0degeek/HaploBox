# 02 - Team Quests And Escorts

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
The pre-accept guard first; then which toons have, lack or finished each quest; then escorts: the leader sees whether every follower is on the same step before starting an escort (an escort usually follows a turn-in), and confirms the followers' escort popup with one click when all are ready, if the game allows it. No shared-credit marks (D001).

## Integration analysis
Seeds from research (§2, §6): Quests.lua share and abandon messages; QUEST_ACCEPT_CONFIRM at runtime; QuestieDB questFlags PARTY_ACCEPT (170 of 4,244 quests) when installed; no client escort tag on Forever (research §4).
Seeds (00.8): research §3.2 (QUEST_ACCEPT_CONFIRM, ConfirmAcceptQuest), §4.2 (QuestieDB flags; no Escort tag on Forever); HB comms and the team-only send rules (docs/design-notes.md S-rules: no addon messages in encounters); Inventory's team sync as the model for a throttled per-toon report.

## Boxes
- [ ] **02.0** (agent) Pre-mortem for 02 and 01 (before 02.1): PM-* risks in docs/plans/questing/pre-mortem.md with Plan refs; at least: an escort accepted early, a share loop between toons, message volume.
- [ ] **02.1** (agent) QuestieDB reader and pre-accept guard (before subject 01). The reader: QuestieDB as an optional dependency, read at runtime through its documented API after LibQuestieDB.RequireContract and a shape check; it gives the quest flags and chain fields (02.3) and is the one reader 04 and 08 extend; missing, another contract or no record for the quest: no answer, never a guess. Harness: a QuestieDB stub (LibQuestieDB, the query calls used). The guard: an offer is auto-accepted only when known not to be escort or party-accept (QuestieDB questFlags when installed); unknown offers are left to the player; Quests.lua's auto-accept of team-shared quests obeys it (IsPushableQuest is no proof); tests for known, flagged and unknown offers. An unset PARTY_ACCEPT bit in incomplete data does not by itself make an offer safe: the guard needs a positive record for the quest. The leader's confirm of the followers' escort popup is 02.6.
- [ ] **02.2** (agent) Team quest state: each toon reports its quests, objective progress and the quests it turned in to the leader over HaploBox messages (team only, throttled, a digest per change burst; grows out of Quests.lua's A| report); the leader keeps it per toon for the tracker (03), the pins (04) and the guides (08). Tests: throttle, a member leaving, /reload, a part that is off. Harness: C_QuestLog.GetInfo/GetQuestObjectives/IsQuestFlaggedCompleted stubs.
- [ ] **02.3** (agent) Escort readiness: for an escort or party-accept quest, the leader sees per follower whether it is on the same step: the prerequisite turned in (QuestieDB chain fields when installed), the escort not yet taken, in range. Unknown shows as unknown, never as ready. Tests for each state.
- [ ] **02.4** (agent) Probe unit (temporary debug output): passive logging of QUEST_ACCEPT_CONFIRM on followers (sender, title, quest ID), no behaviour change; plus two owner-started probes for the exact quest whose prompt is open: (a) a control: a debug word typed on the follower itself calls ConfirmAcceptQuest(); (b) the real context: a debug word typed on the leader sends a message naming that quest ID, and the follower, with no input of its own, calls ConfirmAcceptQuest() on receipt. Each logs the outcome the game gives: accepted (the quest is in the log), refused, or blocked (an ADDON_ACTION_BLOCKED or forbidden message). Both accept that real quest, so each runs only when the owner types it.
- [ ] **02.5** (product-owner) In game with an escort: let the followers log the prompt; run probe (a) on one follower and probe (b) from the leader for another follower whose prompt is open, without touching that follower; report what each logged (accepted, refused or blocked) and whether each follower joined.
- [ ] **02.6** (agent) Leader confirm, only if probe (b) in 02.5 shows the quest accepted on a follower with no input of its own (the typed control alone is not enough): a leader button confirms the followers' escort popup, enabled only when every follower is ready (02.3). A follower confirms only a prompt that is open now, whose quest ID matches the escort the leader names and whose message comes from the stored leader; a stale or mismatched prompt is refused and left to the follower's own click. Tests: matching, stale, other quest, other sender, not ready. docs/compliance.md lists the new leader-triggered action. If probe (b) is refused, blocked or not run, a decision row defers or abandons this box and each follower clicks Yes itself; the probe output is removed either way.
- [ ] **02.7** (product-owner) In game: an escort with the team: readiness shows right, the escort starts with every toon on it.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
