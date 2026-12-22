# 06 - Desk Safe Cleanup And Legacy Removal

## Goal
The Desk audit's safe items are done (H1-H7, M1-M10 as triaged) and the WoWWindowKit migration layer and the WOB title pattern are gone (R3, R5; D003, D004). "WoW n" titles still work.

## Integration analysis
Recorded before the first box:
- docs/reviews/cleanup-audit-2026-12-02-desk.md H/M/R3/R5/R6 with locations.
- Removal order from audit R3: chooser and carry-over, marker reconciliation and tray items, legacy control window, lease last.
- 06.4: pre-mortem in docs/plans/archive/inventory/pre-mortem.md (PM-1 settings keys, PM-2 own tracking record, PM-3 first start); verdict PROCEED WITH GUARDRAILS.
- Split into three review units: 06.5 + 06.0; 06.1; 06.4 then 06.2.
- Still open from the audit triage for 06.1: H1, H3, M1-M3, M6-M8 and the implementation.md items. R1, R2 and R4 are subjects 08, 07 and 09.
- 06.5: the owner's settings.json is desk/tests/fixtures/settings.json (sanitized, provenance in the README next to it), copied to the build output only; self-test group "fixtures" reads it back value for value and round-trips a copy in the test's temporary folder. A published exe has no fixture, so the group skips itself there (Codex), and desk/test.ps1 fails when the build output lacks it.
- 06.0 lint: the analyzers' CA1806 fixes keep each call's old failure handling (discard where the result never mattered, the GetWindowThreadProcessId check matches the other callers); CA1838: char buffers instead of StringBuilder for the two P/Invokes.
- 06.1 done: H1 (TestNative.cs), H3, M1 (DesiredStyle only; PlaceOne not extracted: placement order is DX12-sensitive and swaps cannot be checked on this desktop), M2, M6 (both title lookups and the helper name), M8, the implementation.md and logo-prompt wording, launchers from settings.default.json (every name checked before publishing, for file and batch use and so no word can read as a switch (Codex); packaged 5-man and 10-man launchers byte-identical to the installed ones). Not here: M3 (subject 07 removes the Settings window picker), M7 (06.2, with the legacy mutex). The README's relative links in the install folder: accepted.
- Desktop self-test groups (swaps) fail in this session on the unchanged code too (checked at HEAD in a separate worktree): a live desktop, not this change. The window-free groups pass (111 checks). A full desk/test.ps1 run needs a quiet desktop; the owner's live check (06.3) stays the gate for swaps.

## Boxes
- [x] **06.5** (agent) Before 06.2: capture a sanitized fixture of the owner's current Desk settings.json (research.md, Fixtures) with source path and date recorded; a self-test loads it as it is today.
- [x] **06.0** (agent) Desk lint: `dotnet format --verify-no-changes` and the .NET analyzers run in desk/test.ps1 and fail it on any finding; the 13 current whitespace findings fixed; §2 Lint row filled.
- [x] **06.1** (agent) H1-H7 and the M items the triage kept; desk/test.ps1 green.
- [x] **06.2** (agent) Migration layer removed in the audit's order (LegacyApp, LegacyChooser, settings fields, lease, legacy self-test group, smoke-test mutex copy, install-shortcut rename logic); LegacyApp.MarkerName moved to Desk's own tracking code first; the first start still copies settings.default.json, with a new test for it; WOB alternative dropped; the settings.json fixture from 06.5 still loads with no loss; docs updated.
- [x] **06.4** (agent) Pre-mortem, run before 06.2 starts (persistent settings, first start).
- [x] **06.6** (product-owner) Remove WoWWindowKit if still installed (manual-actions.md).
- [x] **06.3** (product-owner) Desk starts, swaps and restarts a client as before.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: git grep in desk finds no LegacyApp, LegacyChooser, MigratedFrom, LegacyMarker, old mutex or WOB left outside the fixture and its test; ControlWindow.Accepts/Refused, the reason-only WindowTracking constructor went with their only users; ApplySystem and TryParse became private. "formerly WoWWindowKit" stays in README, compliance and design notes as naming history.

Captain Hindsight, 2026-12-04:
- Keep: the pre-mortem found the one real trap (Desk's own tracking record named and branched inside the legacy code); moving that out first kept tracking-marker unchanged.
- Fix before closing: none in code.
- Record: PM-1..3 resolved in pre-mortem.md (PM-2 Prevented Prediction, PM-1 and PM-3 Mitigated); lessons on line ends and the live desktop are in lessons.md.
- Risk: swaps, hover and live-tracking were never green on this desktop, before or after; 06.3 (owner live check) and a quiet-desktop run are the only proof for them.
- Verdict: CLOSE (navigator AGREE; 06.3 passed and 06.6 done 2026-12-04). The swaps, hover and live-tracking risk is covered by the owner's live check.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 06.5, 06.0 (reviewed, Codex AGREE; full suite unverified on this live desktop) · Desk settings fixture + "fixtures" self-test group; dotnet format and analyzers (latest-recommended, warnings as errors) in desk/test.ps1 and the csproj, 13 whitespace + 8 analyzer findings fixed. Verified: dotnet format --verify-no-changes clean, Release build 0 warnings, window-free groups 111/111, the fixture not in publish output; swaps fails on HEAD and on the change alike (live desktop).
- 2026-12-04 · slice 2 · 06.1 (reviewed, Codex AGREE) · audit items above. Verified: format clean, Release build 0 warnings; window-free groups + controls-ui 136/136; assignment 45, restart 31, hotkeys 18, activation 9, hooks 9 pass; swaps and hover fail with the same first check at HEAD too; live-tracking failed once and passed once on the change (foreground held by another app, "foreground=Rust"), passed at HEAD once: flaky on this live desktop.
- 2026-12-04 · slice 3 · 06.4, 06.2 · pre-mortem (3 risks), then the move from WoWWindowKit removed: LegacyApp, LegacyChooser, the three settings fields, the lease and old-name control window (ControlWindow.Accepts/Refused with it), the tray apply/discard items, the reason-only WindowTracking constructor, the legacy self-test group, the old mutex in smoke-test and test.ps1, the shortcut rename, the WOB pattern; WindowTracking.MarkerName and AppSettings.CreateFromDefaults added; docs. Verified: format and analyzers clean; window-free + controls-ui + assignment, restart, hotkeys, activation, hooks 205/205; packaged smoke-test passed (16 checks).
- 2026-12-04 · owner check · 06.3 · the owner reported every in-game and Desk check fine ("Everything works perfectly").
- 2026-12-04 · 06.6 · at the owner's request the agent deleted D:/repos/WoWWindowKit (clean and pushed to its remote; only build output, logs and old exes were local) and the "WoWWindowKit (old)" Start-menu shortcut; no taskbar pin, desktop shortcut or Run entry existed, and the app was not running.
