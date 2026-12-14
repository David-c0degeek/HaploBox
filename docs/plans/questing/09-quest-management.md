# 09 - Quest-Management Place

> SCOPED (D010, owner 2026-12-14).

## Goal
One place to manage the team's quests, built into the game's quest log beside the world map (skinned by the Skins part): each toon's state on every quest, team actions (share, abandon on the team, escort readiness) and the guide's steps with a guide picker. No HaploBox window of its own (P031); a HaploBox panel docked to the log only for an addition the log cannot take, with a decision row. The owner checks 02.5-02.7 and 08.7-08.9 wait for this place.

## Integration analysis
- **Where it goes.** Forever loads the camelot game type: WorldMapFrame.QuestLog is the mainline QuestMapFrame (forever UI source, Blizzard_UIPanels_Game/Mainline/QuestMapFrame.xml:426), and Camelot/QuestMapFrameOverrides.lua hides its three side tabs. Quest rows are pooled QuestLogTitleTemplate buttons (Text, TagText, Checkbox) laid out by QuestLogQuests_Update (QuestMapFrame.lua:2101); the row menu carries the tag MENU_QUEST_MAP_LOG_TITLE (:2367), open to Menu.ModifyMenu; a row's hover fires EventRegistry "QuestMapLogTitleButton.OnEnter" (:2305); the details pane has the game's Abandon, Share and Track buttons. The side-tab template (QuestLogTabButtonTemplate) and the ContentsAnchor frame are where a page of the log goes.
- **What exists.** Team state: HB.TeamQuests.State (leader only; 02.2). Share: Quests.lua shareQuest. Abandon on the team: Quests.lua's abandon() and the Q/B messages (docs/compliance.md). Escort readiness: Escorts.lua (02.3; prints one line today). Guide: HB.Guide.Steps, Waiting and Skip (08.4-08.6), shown only in the quest tracker (03). The log's look: Skins/Quest.lua.
- **Reuse.** Every row mark, menu action and guide line reads or calls the code above; no new comm kind, no second report reader (R026), no second abandon path.
- **Learn from the best.** Questie and Zygor (ideas only, §6.20) put team and guide data in their own frames; this place follows the owner's choice instead (the game's log, P031).
- **Vision.** Fits P031 (restyle the game's windows, no own windows) and §6.18 (own switch).

## Boxes
- [x] **09.0** (agent) Pre-mortem: PM-* risks with Plan refs, at least: taint of the world map or the quest log from our hooks or a side tab, in and out of combat; pooled rows keeping a stale mark; long titles under the marks; leader-only data shown on a follower; the log changing its layout on a client update.
- [ ] **09.1** (agent) Team columns: on the leader, a short class-coloured mark per follower at the right of each quest row: done, objectives done of total, not on it, or unknown (from HB.TeamQuests.State). Hovering a row lists each toon's objectives. Redrawn after the game lays out the log and on TeamQuestsChanged while the log is shown. Own switch; off: no hook, no frame. Tests: each state, a reused row, a follower sees no marks, part off.
- [ ] **09.2** (agent) Team actions in the row menu: **Share with the team** (Quests.lua's share; only when a toon lacks the quest); **Abandon on the team**: one HaploBox confirmation naming the quest, the quest items the leader will lose (the game's list for its abandon prompt) and the scope (here and on every follower); Yes abandons here through Quests.lua's abandon(), and the abandon message goes to the group only once the quest is verified gone from the log (no second popup); No changes nothing; the details pane's Abandon keeps today's flow (docs/compliance.md); **Check escort readiness** for a quest that starts for the whole group (Escorts.lua's check; its result also shows in the row's marks and tooltip). Tests: share only when a toon lacks it; abandon sends nothing on No, nothing when the quest is still in the log after the call, once on a verified removal; escort result on the row; part off.
- [ ] **09.3** (agent) Guide steps in the log: a Guide page of the quest log (a side tab of the game's template, its content on ContentsAnchor): the current step, the next few, who the step waits for (multibox mode) and skip, from HB.Guide. If the page cannot go in without taint (09.0, owner check), a HaploBox panel docked to the log's edge instead, with a decision row. Tests: steps shown, waiting names, skip, the game's quest page back on its tab, part off.
- [ ] **09.4** (agent) Guide picker on the Guide page: choose a zone and a level range; by default the current map and the toon's level band, as the guide works today; the pick is saved per character and the guide's order is worked out from it. Tests: default, a picked zone, a picked range, back to the default.
- [ ] **09.5** (product-owner) In game: the marks, the menu actions, the Guide page and the picker, in and out of combat, with no blocked action. Then 02.5-02.7 and 08.7-08.9 resume.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide)
- [ ] Captain Hindsight review recorded (below)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-14, 1, subject added (D010): boxes 09.0-09.5 written from the owner's decision and the forever UI source; 02.5-02.7 and 08.7-08.9 wait for 09.5. Doc only.
- 2026-12-14, 2, 09.0: pre-mortem PM-18 (taint of the map or the log), PM-19 (pooled rows), PM-20 (long titles), PM-21 (stale or follower data), PM-22 (abandon without a verified removal), PM-23 (a changed layout) with guardrails and Plan refs 09.1-09.5, from the forever UI source. Doc only.
