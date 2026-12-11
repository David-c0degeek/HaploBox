# 01 - One Window-Look Part

## Goal
One "Window look" module with one switch per window group (character, spellbook and talents, social, group finder, merchant/mail/trade, professions and trainer, collections, system windows), a shared panel spec and one load-on-demand table, built on HB.WindowSkin. The quest windows fold in as one more group (D002): QuestWindows.lua's part is replaced by this one, its switch becoming the quest windows group. Every group is off by default in the addon (D002); on the owner's PC they are switched on.

## Integration analysis
Seeds (research §0, §2): HB.WindowSkin.Apply already fits ButtonFrameTemplate and PortraitFrameTemplate windows with QuestWindows's PANEL spec (Inset parts as extra). QuestWindows.lua has the only load-on-demand code (LegacySystemFrame on ADDON_LOADED); it becomes the shared table instead of a second copy. One module, one settings table per group, StyleChanged repaints, off by default until the owner checks a group. To decide in this subject: module name and settings keys (no migration of the old quest windows switch before the first stable release).

## Boxes
- [x] **01.1** (agent) Pre-mortem for skinning every game window (starts from the Questing plan's PM-11..PM-13): docs/plans/windowlook/pre-mortem.md with Plan refs.
- [x] **01.2** (agent) The window-look module: group switches, the shared panel spec and the load-on-demand table (skinned when the window's addon loads, deferred to the end of combat when it loads in combat); QuestWindows's own code moves onto it and QuestWindows.lua goes (orphan check: its tests, README row, code-rules row, contracts). Contracts for every path; README part row; code-rules row. Tests: a group off makes nothing; a window whose addon loads later is skinned then; one loading in combat is skinned after combat.
- [x] **01.3** (agent) ~~Detect another skin addon for the same windows (EllesmereUIBlizzardSkin loaded) and stay passive for that group, saying so once.~~ WON'T DO (D004): built, then removed on the owner's word: the owner does not run EllesmereUI; it is a reference only.
- [ ] **01.4** (product-owner) In game, with the Window look part on: the quest windows look as before; switching the quest group off puts the game's look back at once, and on brings ours back at once (no /reload).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-11, 1, 01.1: pre-mortem in docs/plans/windowlook/pre-mortem.md: PM-1 (protected windows in combat), PM-2 (a load-on-demand window loading in combat), PM-3 (control skins tainting shared mixins), PM-4 (a window another part or addon owns), PM-5 (decorations piling up), each with a guardrail and Plan refs; Questing PM-11..PM-13 carried as the base. Entry gate passed by the owner (D003). Doc only.
- 2026-12-11, 2, 01.2 01.3: WindowLook.lua (module windowlook, "Window look", off) replaces QuestWindows.lua: GROUPS (switch, windows with spec and load-on-demand addon, other skin addons), the quest group only for now (windowLookQuest, off; switches read at load, a change waits for /reload); a load-on-demand window skinned at enable when its addon is loaded or on ADDON_LOADED, a load in combat queued to the end of combat with the group asked again then. WindowSkin: a protected window (or one that will not say) is left alone in combat, Apply and the show repaint queued with HB.AfterCombat; spec.allowed asked before every paint. Passive beside EllesmereUIBlizzardSkin, named once in chat. test_quest_windows.lua became test_window_look.lua (+5 tests), test_window_skin +3; contract quest-window-skin renamed window-look; README and code-rules rows. 1686/1686, lint 0; mutation-checked (combat rule, load-in-combat queue).
- 2026-12-11, 3, 01.4 feedback: group switches apply at once (SettingChanged: on skins the group's loaded windows, off puts them back through the restored HB.WindowSkin.Remove; a protected window in combat after combat; every Apply or Remove that runs now cancels that window's queued one, so the latest wins); the EllesmereUI check removed (01.3 won't do, D004); controls (subject 05) move ahead of 02. Tests: live on/off/on, a show while off, switched off while a load waits for combat, Remove with off/on in one fight and an immediate Apply beating a queued Remove.
