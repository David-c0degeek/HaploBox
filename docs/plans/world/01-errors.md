# 01 - Error catcher

> Proposed by subject 00; boxes are written in 00.8 after the owner's answers (00.9).

## Goal
A HaploBox part in place of BugSack and BugGrabber: every Lua error, blocked or forbidden action and Lua warning of the session kept with a count, shown in a window in the HaploBox look instead of the game's popup, with a counter the player sees; a follower's errors reach the leader, named by toon.

## Integration analysis
Seed from research §2 and §4; completed in 00.8 before any box. Existing: Alerts.lua relays followers' cast errors to the leader (reuse its relay); Quests.lua listens to ADDON_ACTION_BLOCKED for its own check (the catcher must not take it over); HB.Unlock.Window for the window; DataBars or MapButtons for the counter. Risk: one error handler for the whole client; switched off, the game's handler must be back.

## Boxes
- TBD after 00.9.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
