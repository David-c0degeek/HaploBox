# 03 - Quest Tracker With Team Progress

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
HaploBox's own quest tracker with team progress; the game's tracker stays hidden while it is on.

## Integration analysis
Seeds from research (§2, §6): QuestTracker.lua hides the game's tracker; Questie's tracker (ideas, GPL).
Seeds (00.8): QuestTracker.lua already hides the game's tracker out of combat (its taint lesson stands); HB.Unlock.CornerElement and HB.Style.Text for the window; Questie's and EllesmereUI's trackers are ideas only.

## Boxes
- [ ] **03.1** (agent) Tracker: a HaploBox window (HB.Unlock.CornerElement, moved in unlock mode) on the main window lists the watched quests with their objectives and, per follower, its progress or done (02.2); the game's tracker stays hidden while it is on (QuestTracker.lua); a click opens the quest in the log or super-tracks it; its own switch; hidden on followers. Tests: list, team columns, follower without the quest, part off gives the game's tracker back. Harness: quest watch stubs (GetNumQuestWatches, QUEST_WATCH_LIST_CHANGED).
- [ ] **03.2** (product-owner) In game: the tracker follows the quest log and the team's progress, in and out of combat, no blocked action.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
