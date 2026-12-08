# 04 - Chat Look And Tools

## Goal
The chat in the HaploBox look (EllesmereUI chat style, ideas only) with the game's chat frames kept as the data plane; copyable and searchable history; no fade, no sticky channels, hidden chat buttons, editbox placement; every feature its own switch.

## Integration analysis
- Existing: none; Core.lua:350 prints HaploBox lines to UIErrorsFrame (not chat); HaploBox's own chat prints use print_.
- Preserve: every channel, whisper, link click, the game's chat settings window, temporary whisper windows, and other addons' filters.
- Reuse: Style and Widgets for the look and the copy window; the scroll area widget for history.
- Integration point: a new Chat.lua module; skin and tools are separate switches inside it.
- References: D008 (EllesmereUI's taint rules, Leatrix's direct settings); ChatFrame1 is an Edit Mode system, so its place stays the game's (Edit Mode) and HaploBox moves only the edit box.
- Pre-mortem: done 2026-12-08 (PM-9..PM-12).

## Boxes
- [x] **04.1** (agent) Pre-mortem on owning the chat look (taint, whispers, links, secret values in chat); PM-* records.
- [x] **04.2** (agent) Chat look: background, tabs, edit box, scroll, hidden buttons; no FCF_* hooks and no window selection from Lua; tests.
- [x] **04.3** (agent) Tools: copy window with search, history kept across /reload, no fade, no sticky channels, arrow keys, editbox on top or below; tests.
- [x] **04.4** (product-owner) In game: chat reads and sends in every channel and whispers, links and copy work, in and out of combat; `/target` and `/cast` typed in the chat box work in combat; a whisper window closed and opened again keeps the look; part off and /reload gives the game's chat look back.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

**Keep:** the taint rule (only widget methods and HookScript on the game's chat frames, tabs and edit boxes; tests trap any field write or SetScript); the look drawn on HaploBox's own frames, the game's textures hidden or at alpha 0; the background anchored to the game's own Background area; the scroll bar restyled through alpha 0 plus own fills and an arrow overlay outside the game's desaturation; every option its own switch, the part off by default.
**Fix before closing:** none. Verification: python tests/run.py 1340/1340, lint 0 at a3ddbbc (docs only since); owner check 04.4 passed 2026-12-08, after the owner's look rounds (alignment, background opacity, scroll bar, copy button: 1fd9019, def582f).
**Record:** PM-9..PM-12 calibrated and CH-MISS-2 (the look gaps the owner found) in pre-mortem.md; lesson on listing a restyled frame's visible children in lessons.md.
**Risk:** the secret-line and /reload-history paths (PM-10, PM-12) were not exercised on purpose in game; instance chat is their first real test.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 04.1: pre-mortem from the client source (PM-9..PM-12), guardrails mapped to 04.2-04.4.
- 2026-12-08, 2, 04.2-04.3: Chat.lua (module "chat", off by default; Settings > Chat): look (game textures hidden with Hide, tab and edit box textures alpha 0, HaploBox backgrounds on own frames, chat buttons reparented away and back), tools (SetFading, SetAltArrowKeyMode, edit box above or the game's place, WHISPER/BN_WHISPER/CHANNEL sticky 0 and restored, copy window with search, ChatFrame1's last 256 lines kept per character across /reload only, secret and |K lines dropped); new windows on UPDATE_CHAT_WINDOWS, reused ones via an OnShow post-hook; no FCF_* hooks, no field or script writes on the game's frames, tabs or edit boxes (tests trap both). Tests: tests/test_chat.lua (9). Mutations caught: a field write, no OnShow re-apply, no secret check. 1235/1235, lint 0.
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
- 2026-12-08, owner check, 04.4: owner in game: chat works. Docs only.
- 2026-12-08, close-out, Hindsight: Captain Hindsight review recorded, verdict CLOSE. Docs only.
