# 03 - Quest Tracker With Team Progress

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
HaploBox's own quest tracker with team progress; the game's tracker stays hidden while it is on.

## Integration analysis
Seeds from research (§2, §6): QuestTracker.lua hides the game's tracker; Questie's tracker (ideas, GPL).
Seeds (00.8): QuestTracker.lua already hides the game's tracker out of combat (its taint lesson stands); HB.Unlock.CornerElement and HB.Style.Text for the window; Questie's and EllesmereUI's trackers are ideas only.

## Boxes
- [x] **03.1** (agent) Tracker: a HaploBox window (HB.Unlock.CornerElement, moved in unlock mode) on the main window lists the watched quests with their objectives and, per follower, its progress or done (02.2); the game's tracker stays hidden while it is on (QuestTracker.lua); a click opens the quest in the log or super-tracks it; its own switch; hidden on followers. Tests: list, team columns, follower without the quest, part off gives the game's tracker back. Harness: quest watch stubs (GetNumQuestWatches, QUEST_WATCH_LIST_CHANGED).
- [x] **03.2** (product-owner) In game: the tracker follows the quest log and the team's progress, in and out of combat, no blocked action.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide), 2026-12-10: QuestTracker.lua: the header names setting trackerShowOn; the `C_SuperTrack` guard (a client fallback Guide.lua never had) removed. No dead code.
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** one tracker for quests, team progress and the guide; redraw once per frame.
**Fix before closing:** none left (owner check 03.2 passed, 2026-12-11; UX work carried to a later plan in the roadmap notes).
**Record:** nothing new.
**Risk:** in-combat behaviour unproven in game.
**Verdict:** CLOSE (2026-12-11).

## Progress log
- 2026-12-11, owner check 03.2 passed in game; UX and a Zygor-style guide carried to a later plan (roadmap notes).
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 03.1: QuestTracker.lua (module questtracker) grows HaploBox's tracker (setting teamTracker, on): watched quests (C_QuestLog quest watches), objectives, one team line per quest from HB.TeamQuests.Get (progress have/need, done, - without the quest in a whole report, ? unknown; no team line when the team quest part is off or nobody of the team is in the group); in a UI.ScrollArea, height bounded at 420; shown only on the main window (HB.Profiles.IsMainWindow, MainWindowChanged) and never on a follower (also after a leader switch: Core's refreshTeam calls HB.UpdateQuestTracker); left click super-tracks, right click opens the quest log out of combat; questTrackerPos is a layout key (Profiles validator, unlock element). Blizzard's tracker is hidden while teamTracker or hideQuestTracker is on; the part off never touches it. Tests: list and team line, unknown follower, follower/small window/nothing watched/alone, leader switch, 30 quests scroll, clicks in and out of combat, setting off, part off; 1410/1410, lint 0.
- 2026-12-09, 2, 03.1: review round 1: lines wrap (word wrap on, fixed text width) and each line's measured height places the next and sets the scroll child's height; one line per follower instead of one joined line; a right click in combat tells the player to click again after combat. Tests: a long objective wraps onto two lines, a team of four with three counts each all readable, the scroll child reaches the last row and exceeds the viewport; 1411/1411, lint 0.
- 2026-12-09, owner request: the tracker moves by a drag on its new Quests header outside unlock mode (HB.Unlock.DragBy, saved as an unlock move); the header's x and /hb tracker switch HaploBox's tracker off and on through one setter, saying how to bring it back and what the game's tracker does (hideQuestTracker). /hb tracker used to hide or show Blizzard's tracker; that stays a setting. README updated. Tests 3; 1491/1491, lint 0.
