# 06 - Desk Safe Cleanup And Legacy Removal

## Goal
The Desk audit's safe items are done (H1-H7, M1-M10 as triaged) and the WoWWindowKit migration layer and the WOB title pattern are gone (R3, R5; D003, D004). "WoW n" titles still work.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- docs/cleanup-audit-2026-12-02-desk.md H/M/R3/R5/R6 with locations.
- Removal order from audit R3: chooser and carry-over, marker reconciliation and tray items, legacy control window, lease last.

## Boxes
- [ ] **06.5** (agent) Before 06.2: capture a sanitized fixture of the owner's current Desk settings.json (research.md, Fixtures) with source path and date recorded; a self-test loads it as it is today.
- [ ] **06.0** (agent) Desk lint: `dotnet format --verify-no-changes` and the .NET analyzers run in desk/test.ps1 and fail it on any finding; the 13 current whitespace findings fixed; §2 Lint row filled.
- [ ] **06.1** (agent) H1-H7 and the M items the triage kept; desk/test.ps1 green.
- [ ] **06.2** (agent) Migration layer removed in the audit's order (LegacyApp, LegacyChooser, settings fields, lease, legacy self-test group, smoke-test mutex copy, install-shortcut rename logic); LegacyApp.MarkerName moved to Desk's own tracking code first; the first start still copies settings.default.json, with a new test for it; WOB alternative dropped; the settings.json fixture from 06.5 still loads with no loss; docs updated.
- [ ] **06.4** (agent) Pre-mortem, run before 06.2 starts (persistent settings, first start).
- [ ] **06.3** (product-owner) Desk starts, swaps and restarts a client as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
