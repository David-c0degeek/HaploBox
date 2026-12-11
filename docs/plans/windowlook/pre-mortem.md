# Pre-Mortem Record (Window look plan)

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain Hindsight. Kept with the disposable plan until sign-off; durable lessons graduate to the roadmap.
>
> **History rule.** Prediction fields describe what was believed before implementation. Once implementation begins they are not rewritten; Hindsight appends calibration instead.

## Prediction register

Pre-mortem 2026-12-11 for the whole plan, box 01.1. It starts from the Questing plan's PM-11 to PM-13 (docs/plans/questing/pre-mortem.md), whose guardrails HB.WindowSkin already carries (anchor checked free of secret aspects, all or nothing, the game's art only faded, no point, size, script, parent or field change on a game frame, never loading a load-on-demand addon). Those three stay in force for every window here and are not repeated. Failed future: with every group switched on, the owner gets "Interface action blocked" opening the collections or spells window in combat; a window whose addon loads in combat stays half done; a shared control skin taints the action bars; the bank, the auction house or the world map shows two looks at once; and opening busy windows again and again slows the client.

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Opening a protected window in combat (CollectionsJournal, and the spells and talents window if it is protected) gets "Interface action blocked", or a click in it fails, after HaploBox skinned it | Creating our decoration as a child of a protected frame, or changing its regions, during combat is refused or taints its secure code; the quest windows never met this because none of them is protected | `[evidence: owner's in-game check 00.10, D002: CollectionsJournal:IsProtected() true]`; `[inference]` for PlayerSpellsFrame (03.1 asks the owner) | In production (owner checks 02.3, 03.3) | A window is asked IsProtected (unreadable counts as protected); a protected window is skinned only out of combat: an open or load in combat waits for the end of combat (HB.AfterCombat) and nothing of ours is created on it, nor its art faded, while combat lasts; tests: a protected window opened in combat gets nothing until combat ends, then is skinned once | Pending | 01.2, 02.1, 03.1, 02.3, 03.3 |
| PM-2 | High | A load-on-demand window first opened in combat (professions, spells, collections, auction house) keeps the game's look for the session, or is skinned half way | ADDON_LOADED for its addon fires in combat; a handler that skips it never comes back, and one that skins at once meets PM-1; Questing's Legacy window code only knew the at-enable and on-load cases | `[evidence: QuestWindows.lua LEGACY_ADDON handling; Questing PM-13]`; `[inference]` for the in-combat load | Before merge (tests) | One load-on-demand table for every group: a window is skinned when its addon is already loaded at enable, or on its ADDON_LOADED, and a load in combat is queued for the end of combat; never loaded by us; tests: loaded before, loaded later, loaded in combat (skinned after), never loaded (nothing) | Pending | 01.2, 03.1 |
| PM-3 | High | After the control skins (subject 05), action bars or unit frames get "Interface action blocked" in combat, though no window was opened | A control skin that hooks a shared template, mixin or global function (the button, tab or scroll bar mixins every frame uses), or writes a field on a shared table, taints every frame that uses it, the secure ones included | `[evidence: docs/design-notes.md S-2; Questing PM-11 guardrail]`; `[inference]` for which shared mixin a control skin would reach for | Silent in tests; in production | Controls are skinned per instance, found under a window we skin, through the same all-or-nothing helper; never hooksecurefunc on a shared mixin or global for a control skin, never a field written on a shared table; a check in tests that the control code calls no hook on a mixin; owner check 05.4 includes using the action bars in combat after opening skinned windows | Pending | 05.1, 05.2, 05.4 |
| PM-4 | Medium | The bank, the auction house, the trade window or the world map shows two looks at once, or a window HaploBox already handles breaks | Another HaploBox part owns the window (Bags replaces the bank, TSM's own mode replaces the auction house, Supplies anchors to trade, WorldMap moves the map) or another skin addon (EllesmereUIBlizzardSkin) skins it too | `[evidence: research §3; D002 (6), (7)]` | Before merge for the HaploBox parts (tests); in production for other addons | Each group names the parts it must yield to and checks them at skin time (bank only while Bags is off, auction house only in TSM's Blizzard mode); another skin addon loaded makes the group passive, said once (01.3); tests per case | Pending | 01.3, 02.1, 03.1 |
| PM-5 | Medium | Opening a busy window (collections, professions) again and again grows memory and slows the client | A skin that adds a decoration or a hook on every show, or walks every control on every show, piles up frames and work | `[evidence: WindowSkin.lua keeps one record per frame (skins table)]`; `[inference]` for the control walk | Before merge (tests) | One decoration and one hook per frame for the session (the skins table), controls found once per frame and only new ones looked at later; tests: ten opens leave one decoration and one hook | Pending | 01.2, 05.3 |

## Plan Guardrails

- [PM-1] Protected windows only out of combat; in combat nothing of ours on them, skinned at the end of combat.
- [PM-2] One load-on-demand table: at enable, on load, a load in combat queued to the end of combat; never loaded by us.
- [PM-3] Controls per instance under skinned windows; no hook on a shared mixin or global, no field on a shared table.
- [PM-4] Each group yields to the part that owns a window, and goes passive when another skin addon is loaded.
- [PM-5] One decoration and one hook per frame; controls found once.

## Verdict

PROCEED WITH GUARDRAILS.

## Captain Hindsight calibration

| ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Notes |
|---|---|---|---|---|---|---|

## Calibration questions

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?
