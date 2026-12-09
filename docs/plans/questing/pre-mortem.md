# Pre-Mortem Record (Questing plan)

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain Hindsight. Kept with the disposable plan until sign-off; durable lessons graduate to the roadmap.
>
> **History rule.** Prediction fields describe what was believed before implementation. Once implementation begins they are not rewritten; Hindsight appends calibration instead.

## Prediction register

Pre-mortem 2026-12-09 for subjects 02 (team quests and escorts) and 01 (quest pickup and team share), boxes 02.0 and 01.1. Failed future: an escort starts on one toon (or is confirmed on a follower) while the others are a step behind, because an offer HaploBox could not classify was treated as safe, and the team chases a failed escort; or the team's quest messages and shares loop and flood the group.

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | A follower auto-accepts an escort or party-accept quest the leader shares or an NPC offers, before the team is on the same step; the escort starts without the others or fails | The existing team-share accept takes every quest a team member shares; QuestieDB's flags are partial (170 of 4,244 Forever quests carry PARTY_ACCEPT), the client has no escort tag, so an unset bit or a missing record looks like "safe" | `[evidence: Quests.lua:188 AcceptQuest() for any team share; research §4.2, §3.1 (no Escort QuestTag)]` | Silent until a failed escort in game | The guard needs a positive record that the quest is not escort or party-accept; missing data, another contract or no record leaves the offer to the player; both the team-share path and pickup call the one guard; tests for known, flagged, unknown and missing-reader offers | Pending | 02.1, 01.2, 01.4, gate "No quest is turned in..." |
| PM-2 | Medium | Shares loop: the leader auto-shares, a follower accepts and, with "Share quests I accept: always", shares it back; the group sees repeated share popups and push errors | The suppression of re-sharing lasts 5 seconds and keys on the quest detail from a player; the leader's own pickup (01.2) adds a new source of accepts | `[evidence: Quests.lua:185 suppressShareQuest for 5 s; :196 autoShareQuests modes]`; `[inference]` for the new pickup path | Before merge (a test with "always" on a follower) | A quest taken from the leader's share is never shared back, whatever the timing; only the leader's pickup shares (01.3); a test with every share mode | Pending | 01.3, 01.4 |
| PM-3 | Medium | The leader's view of team quests and escort readiness is stale or wrong: a follower shows "ready" while it has not turned in the prerequisite, because its message was dropped or throttled away | Addon messages can be refused (encounters, lockdown) and quest log updates come in bursts; a digest that drops a change, or a cached state with no age, looks current | `[evidence: docs/design-notes.md S-3]`; `[inference]` for bursts | In production (wrong readiness on the leader) | A team report expires by age and on a roster or session change; readiness for an escort comes only from a fresh reply to the leader's request for that exact quest (request ID, short reply window); a missing, late, refused or mismatched reply leaves that toon unknown, never ready; unknown never enables the leader's confirm and a confirm is never replayed; tests: a toon shown ready earlier that sends nothing new becomes unknown, a late reply, a reply for another request | Pending | 02.2, 02.3, 02.6 |
| PM-4 | High | The leader's confirm accepts a different or stale escort prompt on a follower (another quest, a prompt from someone else, a prompt already gone) | A follower that confirms "the open prompt" on a leader message without matching the quest ID and the sender, or that keeps an old message | `[inference]` (QUEST_ACCEPT_CONFIRM carries name, title and quest ID: research §3.2) | Silent (wrong quest accepted) | Confirm only a prompt open now whose quest ID matches the leader's named escort, whose initiator (the name QUEST_ACCEPT_CONFIRM gives) is the stored leader, and whose confirm request comes from the stored leader; each request carries an ID and is used once, only for a prompt that opened after the leader started the escort; a second or stale request against a newer prompt fails; anything that cannot be established is left to the follower's click; never replay a message (S-3); the box ships only after probe (b) shows the client allows it; tests: stale, duplicate, other quest, other sender, the same quest started by someone else | Pending | 02.4, 02.5, 02.6 |
| PM-5 | Medium | Quest pickup and Zygor (or a second addon) both act on one offer, or pickup takes a quest the player did not want, and there is no quick way back | Zygor's auto accept is on by default and HaploBox cannot read its settings; a new automation defaults on | `[evidence: plan §1 item 1, §6.28]`; `[inference]` for defaults | In production (owner check 01.5) | Pickup is passive while Zygor is loaded and says so once; Shift skips; its own switch; never turn-in or reward choice; the owner check covers it | Pending | 01.2, 01.5 |

## Plan guardrails

- [PM-1] 02.1 lands before any of 01; one guard function for every automatic accept.
- [PM-2] 01.3/01.4 tests run with every share mode on leader and followers.
- [PM-3] 02.2/02.3 carry an "unknown" state that nothing treats as ready.
- [PM-4] 02.6 is gated on probe (b) in 02.5 and the matching rules.
- [PM-5] 01.2 checks Zygor by load state only and ships its own switch.

## Captain Hindsight calibration

| PM ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Hindsight note / evidence |
|---|---|---|---|---|---|---|

## Misses

| ID | Failure | Observed impact | Actual detection | Why Pre-Mortem missed it | Future lesson | Evidence / refs |
|---|---|---|---|---|---|---|

## Calibration questions

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?
