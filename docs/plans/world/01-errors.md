# 01 - Error catcher

## Goal
A HaploBox part in place of BugSack and BugGrabber (D005): every Lua error, blocked or forbidden action and Lua warning of the session kept with a count, shown in a window in the HaploBox look instead of the game's popup, with a counter the player sees; a follower's errors reach the leader, named by toon.

## Integration analysis
- Existing code: Alerts.lua relays followers' cast errors to the leader by group addon message, which outsiders in the group can read (docs/compliance.md), so error reports go by addon whisper to the leader, as Nodes does (reuse that path, not a second one); Quests.lua listens to ADDON_ACTION_BLOCKED for its own quest check and keeps it (the catcher registers its own listener, never takes the event away); HB.Unlock.Window and the HaploBox look for the window; DataBars.lua or the minimap buttons (MapButtons) for the counter.
- Behaviour to keep: with the part off, the game's own error handling (scriptErrors CVar, ScriptErrorsFrame) is back after /reload; Quests' blocked-action check unchanged.
- Integration point: one new module, as small as BugGrabber's job plus a window; the error handler is set once at load and passes to the one it replaced (the game's), so no error is lost.
- Limit: HaploBox loads after addons whose folder sorts first, so errors raised before it loads are not caught; the window says how many were caught, never claims all.
- Licence: BugSack and BugGrabber are all rights reserved; ideas only (§6.20).
- Every code box: the part is off by default and switched on on the owner's PC; switched off it registers nothing (tests/test_cold_load.lua); harness tests for the behaviour; README and docs/code-rules.md (shared helpers) updated in the same checkpoint.

## Boxes
- [x] **01.0** (agent) Pre-mortem (D007): docs/plans/world/pre-mortem.md with the PM risks of replacing the client's error handler (lost errors, error loops, taint, saved data growth, the game's popup) and of error data: which fields are safe to save and to relay (stacks and locals can hold whispers, names or secret values: S-1, S-4), and a transport that stays team-only with an outsider in the group (addon whispers to the leader, not the group channel outsiders can read: docs/compliance.md privacy); each risk with Plan refs.
- [x] **01.1** (agent) Catcher: the part sets the error handler and listens to ADDON_ACTION_BLOCKED, ADDON_ACTION_FORBIDDEN and LUA_WARNING; each error kept once with a count, its stack and locals, the time and session number; a cap on what is saved, so saved data stays small; while BugGrabber is loaded, the part stays passive and says so (§6.27).
- [ ] **01.2** (agent) Window: the session's errors (and earlier sessions') in the HaploBox look, one at a time with next and previous, a copy box, and clear; opens by slash word and from the counter.
- [ ] **01.3** (agent) Counter and notice: a counter of the session's errors on the data bar or minimap button, a short chat line when a new error is caught (once per error, click opens the window); the game's error popup stays off while the part is on.
- [ ] **01.4** (agent) Team: a follower's new distinct errors reach the leader as bounded metadata only (addon, file:line, kind, count; no message text, stack or locals: PM-4), by addon whisper between team toons only, checked at send and receive, throttled (PM-8); the leader's window lists them under the follower's name, the full text stays in the follower's own window.
- [ ] **01.5** (product-owner) In game, two steps: (1) with BugSack and !BugGrabber loaded, HaploBox's catcher says it is passive and adds no notice; (2) both disabled in the AddOns list and the game reloaded: a test error, a blocked action and a follower's error show in the leader's window with the right counts. Then uninstall BugSack and !BugGrabber (manual-actions.md).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-15, 1, 01.0: pre-mortem written (docs/plans/world/pre-mortem.md PM-1..PM-8, each with Plan refs in 01.1-01.5) from the forever UI source (Blizzard_ScriptErrors.lua: the game's handler, canaccessvalue, AddLuaErrorHandler secure only). Docs only.
- 2026-12-15, 2, 01.1: Errors.lua (part "errors", off by default): the error handler chained to the one it replaced (PM-1), a re-entry guard that counts nested errors (PM-2), secret fields kept as "(secret)" (PM-3), one entry per session, kind and message with a count, texts cut, 10 sessions and 200 entries kept (PM-5), passive with BugGrabber loaded (PM-7), history account-wide (Profiles.AccountKey); ADDON_ACTION_BLOCKED, ADDON_ACTION_FORBIDDEN, LUA_WARNING; /hb errors sums up the session until the window (01.2). Reuse search: no error capture in HaploBox (Quests keeps its own blocked-action listener; Core routes after-combat errors to geterrorhandler). Orphans: none. Review fixes: evicted entries leave the index; the key holds kind, up to 2000 characters of the message and the first stack line; the replaced handler is not re-entered; an unreadable stack or locals still keeps the error; malformed saved entries are dropped. Checks: tests/run.py 1853 of 1853 behaviour, lint 0; Blizzard check EXIT 0 after pinning GetCallstackHeight, GetErrorCallstackHeight and LUA_WARNING. README part row. In game: not yet (01.5).
