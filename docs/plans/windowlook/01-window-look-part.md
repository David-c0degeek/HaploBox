# 01 - One Window-Look Part

## Goal
One "Window look" module with one switch per window group (character, spellbook and talents, social, group finder, merchant/mail/trade, professions and trainer, collections, system windows), a shared panel spec and one load-on-demand table, built on HB.WindowSkin. The quest windows fold in as one more group (D002): QuestWindows.lua's part is replaced by this one, its switch becoming the quest windows group. Every group is off by default in the addon (D002); on the owner's PC they are switched on.

## Integration analysis
Seeds (research §0, §2): HB.WindowSkin.Apply already fits ButtonFrameTemplate and PortraitFrameTemplate windows with QuestWindows's PANEL spec (Inset parts as extra). QuestWindows.lua has the only load-on-demand code (LegacySystemFrame on ADDON_LOADED); it becomes the shared table instead of a second copy. One module, one settings table per group, StyleChanged repaints, off by default until the owner checks a group. To decide in this subject: module name and settings keys (no migration of the old quest windows switch before the first stable release).

## Boxes
- [x] **01.1** (agent) Pre-mortem for skinning every game window (starts from the Questing plan's PM-11..PM-13): docs/plans/windowlook/pre-mortem.md with Plan refs.
- [ ] **01.2** (agent) The window-look module: group switches, the shared panel spec and the load-on-demand table (skinned when the window's addon loads, deferred to the end of combat when it loads in combat); QuestWindows's own code moves onto it and QuestWindows.lua goes (orphan check: its tests, README row, code-rules row, contracts). Contracts for every path; README part row; code-rules row. Tests: a group off makes nothing; a window whose addon loads later is skinned then; one loading in combat is skinned after combat.
- [ ] **01.3** (agent) Detect another skin addon for the same windows (EllesmereUIBlizzardSkin loaded) and stay passive for that group, saying so once.
- [ ] **01.4** (product-owner) In game: the quest windows look as before; switching a group on and off works after /reload.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-11, 1, 01.1: pre-mortem in docs/plans/windowlook/pre-mortem.md: PM-1 (protected windows in combat), PM-2 (a load-on-demand window loading in combat), PM-3 (control skins tainting shared mixins), PM-4 (a window another part or addon owns), PM-5 (decorations piling up), each with a guardrail and Plan refs; Questing PM-11..PM-13 carried as the base. Entry gate passed by the owner (D003). Doc only.
