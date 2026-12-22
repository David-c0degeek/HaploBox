# 07 - One Way To Assign Windows

## Goal
Windows are assigned in the Controls window and the tray menu only; the Settings window's "Account assignment" rows are gone (R2, D004).

## Integration analysis
Recorded before the first box:
- SettingsForm BindLayout loop, SaveAndApply selections, the WindowChoice record, the label and grid row (audit R2, M3).
- Kept: ControlsForm's picker (labels from WindowManager.Describe) and the tray's WindowMenus, the only assignment paths now; layout and profile saving in Settings unchanged.
- Removed with the panel: SettingsForm's own WindowChoice (M3), its manager field (only the constructor reads the settings now), the staged-assignment checks and the "assignment failed" wrapper. The README never documented the panel; TrayApp's comment reworded.
- Tests (Codex): controls-ui checks that Settings has no window picker and that Save & apply leaves every assignment as it was; the assignment group keeps covering Controls and tray.

## Boxes
- [x] **07.1** (agent) Settings assignment rows and their save path removed; README matches.
- [x] **07.2** (product-owner) Assign and forget a window from Controls and tray.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: no WindowChoice, staged assignment or "assignment failed" text left in SettingsForm; WindowManager.Assign keeps its callers (ControlsForm, WindowMenus); Native.IsWindow keeps three callers.

Captain Hindsight, 2026-12-04:
- Keep: the test that Save & apply leaves assignments alone (Codex's ask) guards the removed path.
- Fix before closing: none.
- Record: M3 closed with R2.
- Risk: none open; the owner's Controls and tray check (07.2) passed 2026-12-04.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 07.1 · Settings assignment panel removed (rows, staging, save path, its WindowChoice); window reaches 10 grid rows at the new size. Verified: dotnet format and Release build 0 warnings; groups settings, fixtures, tracking-marker, team, roles, controls-ui, assignment, restart, hotkeys, activation, hooks pass (205 checks, two synthetic-pointer checks skipped because Desk is running); settings-preview.png checked by eye.
- 2026-12-04 · owner check · 07.2 · the owner assigned and forgot windows from Controls and tray: fine.
