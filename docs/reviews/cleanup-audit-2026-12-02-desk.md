# HaploBox Desk cleanup audit (teardown review)

Scope: D:/repos/HaploBox-dev/desk (branch all-in-one). Report-only; no repository file was modified.
Date: 2026-12-02.

## 1. Executive summary

**Examined:** every C# file in desk/src/HaploBoxDesk (Program, AppSettings, TrayApp, ControlsForm, SettingsForm, WindowManager, WindowMenus, WindowTracking, InputThreads, KeyboardHook, MouseHook, Native, DarkTheme, LegacyApp, LegacyChooser, RolePlan, TeamSource, TeamSnapshot, TeamView, TeamState, LuaTable, SavedVariablesReader, SelfTest, SwapTests), HaploBoxDesk.csproj, app.manifest, settings.default.json, build.ps1, test.ps1, smoke-test.ps1, install-shortcut.ps1, Install shortcut.cmd, .gitignore/.gitattributes, README.md, docs/implementation.md, docs/assets/README.md. I also checked references from the rest of the HaploBox-dev repository (root README, docs/compliance.md, docs/design-notes.md, docs/plans/archive/Desk-Plan.md, HaploBox.toc).

**Not examined / not done:** desk/dist, desk/artifacts, bin, obj (excluded). I did not run test.ps1, build.ps1 or smoke-test.ps1, because the audit had to stay read-only: the tests write bin/self-test-results.txt, move the cursor and windows, and a live Desk session may be running. Binary assets (logo.png/.ico) were not inspected.

**Working tree in flux:** at audit time, desk/src/HaploBoxDesk had uncommitted changes from another session (mtime about 20:36 to 20:37). LuaTable.cs, TeamSnapshot.cs, TeamState.cs and TeamView.cs are new and untracked, and TeamSource.cs and SavedVariablesReader.cs are modified. This is the "one class per file" split from docs/plans/archive/Desk-Plan.md rule 2. For a moment TeamView.cs and TeamState.cs both declared `enum TeamState` (that would be a CS0101 build break); a later read showed it resolved. Recheck the build once that work is committed. Findings below are against the working tree as last read.

**Overall:** the codebase is small (about 3.6k lines of production C#, about 1.7k lines of tests) and mostly lean. It has no dead classes. Every AppSettings property is used and serialized. All IPC commands and command-line options are live. Most cleanup value is in: (a) test-only native declarations living in production Native.cs, (b) small duplications (marker file name, desired-style computation, dialog scaffolding, window-picker records), (c) one unused seam (RestartClock), (d) doc drift in README and the SelfTest header, and (e) structural items (tests shipped inside the product exe, the 925-line WindowManager, three parallel assignment UIs, a time-boxed legacy migration). Items in (e) need an owner decision.

Hidden-usage channels checked for every finding: reflection (none in the project beyond the WScript.Shell COM call in LegacyApp), WinForms designer (none: all UI is built in code, and control `Name`s double as UIA AutomationIds), System.Text.Json serialization of public AppSettings/Slot/LayoutProfile properties, command-line options (Program/LaunchOptions, build.ps1 launchers, install-shortcut.ps1, smoke-test.ps1), IPC (ControlCommand via WM_COPYDATA, legacy control window), PowerShell scripts (test.ps1 parses Program.cs/LegacyApp.cs by regex), and the self-test (SelfTest.cs/SwapTests.cs).

## 2. High-confidence safe cleanup

### H1. Test-only P/Invokes and constants in production Native.cs
- Category: dead code in production / relocate to tests
- Location: Native.cs: `SetCursorPos`, `SendMessage`, `HwndTopMost`, `HwndNoTopMost`, `WmWindowPosChanged`, `WmStyleChanged`
- Evidence: each has exactly one production occurrence (its declaration). Uses are only in SelfTest.cs (SetCursorPos ×5, SendMessage ×15 plus SwapTests ×3, HwndTopMost ×3, HwndNoTopMost ×1, WmWindowPosChanged/WmStyleChanged ×1 in TestClientForm). TrayApp.cs:10 mentions "SendMessage" only in a comment. SelfTest already declares its own test-only P/Invoke (`SendInput`, SelfTest.cs:23), which is a precedent.
- Confidence: high. Risk: very low (compile-time only; the tests are compiled into the same assembly).
- Channels checked: reflection none; scripts none; tests are the only users.
- Action: move these declarations into SelfTest.cs (or a small `TestNative` class beside it). Do not delete them.

### H2. Duplicate marker file name "window-tracking.restore"
- Category: duplicate literal
- Location: TrayApp.cs:51 `ownMarker = Path.Combine(AppContext.BaseDirectory, "window-tracking.restore")` vs LegacyApp.cs:15 `MarkerName = "window-tracking.restore"`
- Evidence: the same file name is used deliberately for Desk's own record and the old app's record (README "Mouse focus", implementation.md "Moving from WoWWindowKit"). Two literals can drift apart, and LegacyApp's carry-over logic assumes they are equal.
- Confidence: high. Risk: none (same string).
- Channels: README and implementation.md name the file; smoke and test scripts do not.
- Action: use one constant, for example `WindowTracking.MarkerFileName`, and point LegacyApp.MarkerName at it.

### H3. Unused seam `WindowManager.RestartClock`
- Category: over-engineering / dead seam
- Location: WindowManager.cs:206 `internal Func<long> RestartClock = static () => Environment.TickCount64;`
- Evidence: 6 production uses and 0 test uses. The restart tests drive time through `RestartForceAfterMs`/`RestartTimeoutMs` instead. It is a second, parallel clock beside `SwapClock` (which the tests do replace, SwapTests.cs).
- Confidence: high that it is unused. Risk: low.
- Channels: tests (none), reflection (none).
- Action: inline it to `Environment.TickCount64`, or reuse `SwapClock` as one clock seam. Keep it only if fake-time restart tests are planned.

### H4. Empty branch in `RescanCore`
- Category: simplification
- Location: WindowManager.cs, RescanCore: `if (Paused) { } else if (reserved != null) ... else ApplyLayout();`
- Evidence: an empty if-branch used as a guard.
- Confidence: high. Risk: none.
- Action: rewrite as `if (!Paused) { if (reserved != null) ... else ApplyLayout(); }`.

### H5. README Build-and-test group list and "first three need no windows" are stale
- Category: doc drift
- Location: README.md:397-401. SelfTest.cs header (lines 6-12).
- Evidence: SelfTest.Groups (SelfTest.cs:31-46) has 14 groups: settings, tracking-marker, legacy, team, roles, swaps, hotkeys, hover, activation, assignment, controls-ui, hooks, live-tracking, restart. The README lists 11; it omits team, roles and restart. Five groups never call `context.Windows()` (settings, tracking-marker, legacy, team, roles), but the README says "the first three" and the SelfTest XML doc says only settings and tracking-marker need no windows.
- Confidence: high. Risk: none (docs only).
- Action: update both texts. Consider making `-Groups settings,tracking-marker,legacy,team,roles` the documented quick, window-free run.

### H6. README Quick start step 2 points at `dist`
- Category: doc drift
- Location: README.md:90 "Run Start 5-man.cmd or Start 10-man.cmd in dist."
- Evidence: the Quick start (README.md:65-76) now builds into %LOCALAPPDATA%HaploBox Desk and says "Start it from the shortcut or the launchers in the install folder". build.ps1 writes the launchers into whichever -OutputDirectory is used.
- Confidence: high. Risk: none.
- Action: say "in the install folder".

### H7. implementation.md cites a "rename script" that does not exist
- Category: stale doc
- Location: docs/implementation.md, v1.0.2 "Scope" paragraph: "The editable display name defaults to Notepad++ to match the existing rename script."
- Evidence: no rename script exists in desk/ or elsewhere in the repository (git grep). It probably referred to a WowOpenBox-era script outside this repository.
- Confidence: high that the reference is dangling. Risk: none.
- Action: rephrase it as history ("to match the owner's earlier setup"), or drop the clause.

## 3. Medium-confidence cleanup

### M1. Desired-style computation duplicated three times
- Category: duplicate logic
- Location: WindowManager.ApplyLayout, `PlaceAccount` (both `Settings.Borderless ? (nint)((long)window.OriginalStyle & ~Native.BorderMask) : window.OriginalStyle`) and ObserveLayout (`frame = (Settings.Borderless ? 0 : OriginalStyle) & BorderMask`).
- Evidence: the same rule appears in three places. PlaceAccount is also a one-window copy of ApplyLayout's non-swap body (style, de-iconify, Position).
- Confidence: medium (the extraction is mechanical, but these are placement paths with DX12 history). Risk: low to medium.
- Action: extract `DesiredStyle(ManagedWindow)`, and optionally `PlaceOne(window, bounds, recordRollback)`. Run the swaps, restart and assignment groups.

### M2. DarkTheme.Message and DarkTheme.Confirm share the same scaffolding
- Category: duplicate logic
- Location: DarkTheme.cs:62-87
- Evidence: both build the same Form, TableLayoutPanel, read-only multiline TextBox and Shown handler, and differ only in the button row and size.
- Confidence: medium. Risk: low (visual only; the smoke test screenshots controls and Settings, not these dialogs).
- Action: one private `Dialog(owner, message, title, buttons)` builder.

### M3. Two private `WindowChoice` records with different labels; Settings does not use the shared label
- Category: parallel logic
- Location: ControlsForm.cs:195 (`WindowChoice(Window, Label)`, label from `WindowManager.Describe`) vs SettingsForm.cs:173 (`WindowChoice(Window)`, label `PID x · title`).
- Evidence: implementation.md v1.0.10 lists "shared picker labels" as a goal, and WindowMenus and ControlsForm both use `Describe`. The Settings assignment combo shows no Newest, Slot or Forgotten state.
- Confidence: medium. Risk: low, but this is a visible label change, so it is not behaviour-neutral.
- Action: survivor is ControlsForm's record plus `Describe`. Move it to one shared type. Confirm with the owner first (see Q2).

### M4. TeamSource problem log goes to `Trace.WriteLine` (effectively nowhere)
- Category: dead output channel / inconsistency
- Location: TrayApp.cs:45 `new TeamSource { Log = line => System.Diagnostics.Trace.WriteLine(...) }`
- Evidence: no TraceListener is configured, so in Release this is OutputDebugString only. Everything else logs through `Program.LogLine` to app.log. TeamSource's doc comment ("one short line per new problem ... never contents or paths") reads as if it were designed for app.log.
- Confidence: medium. Risk: low, but routing to app.log changes behaviour: smoke-test.ps1:156-159 fails on any unexpected app.log line, and its seeded settings have no WoW folder, so the "no WoW client seen yet" problem is not logged (Refresh returns before SetProblem). That needs checking.
- Action: decide whether to route it to Program.LogLine or drop the Log hook. Do not leave it half-wired.

### M5. SavedVariablesReader checks size twice; `Parse(string)` is test-only
- Category: redundant work / test convenience in production
- Location: SavedVariablesReader.ReadFile (MaxBytes+1 bounded read) and Parse(byte[]) (MaxBytes check again). `Parse(string)` overload.
- Evidence: production calls only `Parse(ReadFile(path))` (TeamSource). `Parse(string)` is used only by SelfTest (TeamGroup) and can feed oversize input, which is why the second check exists.
- Confidence: medium. Risk: very low.
- Action: keep it (defence in depth is cheap). At most, note in a comment that Parse(byte[]) is also the public guard for test input. No deletion.

### M6. Hard-coded "Notepad++" title copied in smoke-test.ps1
- Category: duplicated constant
- Location: smoke-test.ps1:53 (`text.ToString() == "Notepad++"`) and :151, vs AppSettings.DefaultDisplayName and settings.default.json.
- Evidence: the smoke test already reads the seed settings JSON (`$seed`), so it could use `$seed.DisplayName`.
- Confidence: medium. Risk: low (test only).
- Action: pass the display name into `Bounds()` from the seed.

### M7. Mutex names copied in smoke-test.ps1 plus a sync check in test.ps1
- Category: parallel logic (intentional, guarded)
- Location: smoke-test.ps1:3 hard-codes both mutex names. test.ps1:6-17 regex-parses Program.cs and LegacyApp.cs and fails if smoke-test.ps1 disagrees.
- Evidence: test.ps1 already derives the names from source, so smoke-test could do the same and the cross-check would go away. However, smoke-test is meant to test the packaged exe and may run where the source is absent (it reads dist beside the scripts, so the source is in practice present).
- Confidence: medium. Risk: low.
- Action: optional. Share a tiny `Get-DeskMutexNames` helper (dot-sourced) between test.ps1 and smoke-test.ps1, or leave as is. The current guard works.

### M8. `UpdateTray` refreshes the hidden controls form every second
- Category: redundant repeated work
- Location: TrayApp.UpdateTray → `controls.RefreshState()` on every 1 s tick (and on every manager.Changed).
- Evidence: RefreshState rewrites every grid cell, the team line and the combo boxes even when the form is hidden. ShowControls calls RefreshState itself before showing.
- Confidence: medium (cheap today with ≤10 rows). Risk: low, but the controls-ui self-test may rely on RefreshState running while the form is hidden.
- Action: optional `if (controls.Visible)` guard. Measure first; this is a nicety, not a defect.

### M9. Test-only observers on production types
- Category: test seams (keep, but document)
- Location: WindowTracking.`Original`, `Enabled`, `RestorePending`. WindowManager.`Message`, `MouseDecision`. TeamSource.Refresh return value. KeyboardHook ctor `install` flag. LegacyApp.TakeLease `name` parameter. ControlsForm `confirm` parameter. WindowManager `testProcess`.
- Evidence: each is used in production only at its declaration, or only internally, and is consumed by SelfTest. Like FailLayoutForTest and SettlingForTest, these are deliberate seams.
- Confidence: high that they are test-only; medium on whether any action is useful. Risk: removing any one breaks the self-test.
- Action: no deletion. Optionally mark them with a "test seam" comment for consistency with FailLayoutForTest and SettlingForTest.

### M10. Unused control `Name`s
- Category: possibly dead config
- Location: ControlsForm: `controlMain`, `controlTeam`, `controlTeamFrom`, `controlToon`, column `Number`. SettingsForm: `byRole`, `healerSlot`.
- Evidence: not referenced by SelfTest or the smoke test (the smoke test matches window text).
- Confidence: low as a cleanup. WinForms exposes `Name` as the UI Automation AutomationId, so external automation or accessibility tools may use them.
- Action: keep. Listed only so a later sweep does not delete them blindly.

## 4. Risky candidates (flagged aggressively; do not delete without a decision)

### R1. The self-test suite ships inside the product executable
- Category: relocation / over-engineering
- Location: SelfTest.cs (1511 lines), SwapTests.cs (160), the `TestClientForm` class, and Program.Main's `--self-test` and `--test-client` switches.
- Evidence: about 30% of the source and the test-client UI ship in every published exe. Anyone can run `HaploBoxDesk.exe --self-test`, which moves windows and the cursor.
- Hidden channels: test.ps1 runs `bin\Release\...\HaploBoxDesk.exe --self-test`. The self-test spawns `Environment.ProcessPath --test-client N` (SelfTest.StartClient). The tests rely on internal members.
- Confidence: high that it is present; medium on whether moving it is worth it. Risk: medium to high (test harness rewrite, InternalsVisibleTo, a second exe or a WinExe test project for the mock clients).
- Action: keep for now. If wanted, either exclude the test files from Release publish with `<Compile Remove>` under a `Condition` (test.ps1 builds Release, so it would need its own configuration), or move them to a HaploBoxDesk.Tests WinExe with InternalsVisibleTo.

### R2. Three parallel ways to assign windows
- Category: duplicate/parallel UI
- Location: tray menu (WindowMenus.AddTo: Catch / Forget), ControlsForm (Catch / assign, Forget), SettingsForm ("Account assignment" staged combos, committed on Save & apply).
- Evidence: the README documents only Catch / assign (controls and tray). The Settings assignment panel is undocumented and uses a different label (M3).
- Confidence: medium. Risk: high (user-facing behaviour; SettingsForm's assignment commits after save and has its own error path).
- Action: survivor is ControlsForm plus the tray menu. Migration: remove SettingsForm's assignment rows (BindLayout's loop, `SaveAndApply` selections, the `WindowChoice` record, and the "Account assignment" label and row in the layout grid). Owner decision only (Q2).

### R3. WoWWindowKit migration layer is time-boxed but has no sunset
- Category: legacy (intentional now)
- Location: LegacyApp.cs (Begin, CarryOver, HandleMarker, Waiting, Resolve, Stamp…), LegacyChooser.cs, AppSettings `MigratedFrom`, `LegacyMarker`, `LegacyMarkerStamp`, TrayApp `legacyCommands` and the apply/discard menu items, Program's lease check, install-shortcut.ps1 rename logic, SelfTest `legacy` group, test.ps1/smoke-test.ps1 legacy mutex.
- Evidence: per the brief, this is intentional and not dead code. Desk-Plan.md says the old repo "stays usable until the owner archives it". About 270 lines of production code plus tests exist for a one-off move.
- Hidden channels: the three settings.json properties are serialized. Removing them is safe for loading (System.Text.Json ignores unknown members by default) but drops them on the next save. The legacy mutex lease protects against running both apps.
- Confidence: n/a (not removable today). Risk: high if removed early.
- Action: write down a sunset condition, for example "the owner has archived WoWWindowKit and no settings.json has LegacyMarker pending". Then remove in this order: chooser and carry-over, then the marker reconciliation and tray items, then the legacy control window, then the lease (last).

### R4. WindowManager is a 925-line multi-responsibility class
- Category: over-engineering / structure
- Location: WindowManager.cs: discovery and process cache, layout and rollback, swap scheduler (SwapRequest/SwapTransition), hover focus, the Windows tracking gate (trackingLock), restart reservation (PendingRestart), drift observation, by-role homes.
- Evidence: implementation.md's lock table and thread rules all centre on this one class. Docs/plans rule 2 allows splitting only when a subject asks for it.
- Confidence: medium. Risk: high (threading invariants, DX12 placement history).
- Action: do not refactor as a cleanup. If a future subject touches it, the natural seams are RestartReservation and SwapScheduler (both UI-thread only, with their own state), and they could be extracted with the swaps and restart groups as guards.

### R5. Numbered-title adoption `^(?:WoW|WOB)\s*(\d+)$`
- Category: legacy (WowOpenBox-era)
- Location: WindowManager.RescanCore
- Evidence: the comment says "Numbered titles from the previous tool". README Quick start step 3 still documents "Existing WoW 1 … WoW 10 titles retain their numbers", and the restart self-test uses a "WoW 2" window. The `WOB` alternative is pure WowOpenBox legacy.
- Confidence: low that it is dead (users may still title clients this way). Risk: medium.
- Action: keep. Optionally drop only the `WOB` alternative after asking the owner (Q4).

### R6. `ControlCommand.Tray` has no handler body
- Category: looks dead, isn't
- Location: Program.cs:6, TrayApp.HandleCommand
- Evidence: HandleCommand has no `Tray` branch, but Tray is the "switch profile, show nothing" command (README table, smoke-test.ps1:134-138, SelfTest IPC checks, LegacyApp.Allowed).
- Confidence: it is live. Action: keep. At most add a comment in HandleCommand.

## 5. Duplicate / parallel systems

| System | Copies | Survivor | Migration |
| --- | --- | --- | --- |
| Window assignment UI | tray menu, ControlsForm, SettingsForm staged combos | ControlsForm + tray | R2; owner decision |
| Window picker label | `WindowManager.Describe` (tray, controls) vs SettingsForm `PID · title` | `Describe` | M3 |
| Clock seams | `SwapClock`, `RestartClock`, raw `Environment.TickCount64` in LayoutSettling/MouseTick/StartSwap | one `Clock` seam (or inline RestartClock) | H3; keep raw ticks in hover paths (worker thread; tests do not fake them) |
| Marker file name | TrayApp literal, LegacyApp.MarkerName | one const | H2 |
| Borderless style rule | ApplyLayout, PlaceAccount, ObserveLayout | `DesiredStyle()` | M1 |
| Modal dark dialog | Message, Confirm | shared builder | M2 |
| Mutex names | C# consts, smoke-test literals, test.ps1 regex | C# source (scripts derive) | M7 |
| Swap-settling guard | ApplyHomes and ApplySettings (different messages) | keep both | intentional: ApplySettings must check before replacing Settings |

## 6. Over-engineered areas

- Tests compiled into the product (R1).
- WindowManager has 13 assignable seams (ReadPointer, MouseInputHeld, ActivateWindow, ReadBounds, SwapClock, ReadForeground, PositionSwapWindow, TraceSwap, RestartClock, CloseClient, RequestActivation, SystemTracking, FailLayoutForTest). All are used by tests except RestartClock (H3). Fine as test seams; the count reflects the class's breadth (R4).
- The legacy marker reconciliation (Stamp/Waiting/Resolve with content plus write-time stamps, .migrated/.superseded/.discarded renames) is heavy for a one-off move. It is justified by the crash-recovery stakes but should be sunset (R3).
- `TrayApp.SetProfile` JSON round-trips the whole settings (`Settings.Copy()`) only to evaluate RolePlan for the target profile. That is cheap, so no action is needed. A simpler shape would be `RolePlan.Plan(settings, view, profileName)`.
- SavedVariablesReader's double size check (M5): defensible, so no action.

## 7. Stale docs / tests / config

| Item | Location | Status | Action |
| --- | --- | --- | --- |
| Self-test group list and window-free count | README.md:397-401, SelfTest.cs header | stale (H5) | update |
| Launchers "in dist" | README.md:90 | stale (H6) | "install folder" |
| "rename script" | implementation.md v1.0.2 Scope | dangling (H7) | rephrase |
| "Catching a client returns the layout to numbered positions, with account 1 as main" | README.md:300 | incomplete since by-role: Assign → ResetLayout → ApplyLayout(HomeMain), so the leader is main when placing by role | add "(the leader's account when placing by role)" |
| "Selecting account 1 restores the numbered layout" | README.md:135-136 | account-mode only | qualify, or point to *The HaploBox team* |
| "Update it with each release entry" | implementation.md:6 | v1.0.12 (csproj Version) has no release entry; the migration is described only under Current architecture; *The HaploBox team* and *Windows by role* have no version tag | add a short v1.0.12 entry or drop the instruction |
| PM-2 "Replacement must not modify global Windows tracking" and v1.0.1 "attaches both foreground and target queues" | implementation.md PM-2, Responsiveness follow-up | superseded (v1.0.6 heading says "PM-2 reversed"; Native.Activate now attaches the foreground queue first) | acceptable as a log; optionally add "(superseded, see v1.0.6 / v1.0.10)" markers, or move pre-1.0.6 entries to an archive section |
| "the kit closes the client", "the kit cannot verify" | implementation.md:141,176; WindowManager.cs:188 comment; SelfTest.cs:1174 comment | WoWWindowKit-era wording | replace "the kit" with "Desk" (comments and docs only) |
| Logo prompt "logo for WoWWindowKit" | docs/assets/README.md:20 | historical provenance | leave, or add "(made when the app was WoWWindowKit)" |
| `KitSmokeWindows` | smoke-test.ps1:16 | legacy name in a test helper type | optional rename (cosmetic) |
| build.ps1 copies README.md into the install folder | build.ps1:13 | README's relative links (docs/assets/logo.png, docs/implementation.md, settings.default.json) break there | low; accept or note |
| build.ps1 hard-codes 5-man/10-man launchers | build.ps1:15 | parallel to settings.default.json profile names | low; generate from settings.default.json Profiles[].Name |
| app.manifest assemblyIdentity 1.0.0.0 | app.manifest:3 | not synced with Version 1.0.12 | harmless; leave |
| Root docs/design-notes.md:86,145-151 | outside desk | calls the window tool "WoWWindowKit" | out of scope; note for the addon-side doc sweep |

## 8. Phased plan

1. **Phase 0, once the in-flight Team* split is committed:** build and run `powershell -File desk/test.ps1` to get a green baseline (and confirm no duplicate TeamState).
2. **Phase 1, docs only (zero risk):** H5, H6, H7, and the README.md:300 and :135 qualifiers. Optional "superseded" markers and "the kit" wording in implementation.md and comments.
3. **Phase 2, mechanical code moves (behaviour-neutral):** H1 (move test natives into SelfTest), H2 (single marker const), H3 (inline RestartClock), H4 (empty branch). One commit each; run the full self-test after each.
4. **Phase 3, small consolidations:** M1 (DesiredStyle), M2 (dialog builder), M6 (smoke uses the seed display name), M7 optional. Full self-test plus smoke-test with the live app closed.
5. **Phase 4, owner decisions:** M3/R2 (Settings assignment panel), M4 (team log channel), R3 sunset criteria, R5 WOB title, R1 test packaging.
6. **Phase 5, structural (only with a subject):** R4 WindowManager split.

## 9. Validation checklist

- [ ] `powershell -File desk/test.ps1` builds Release and passes the full self-test (record the PASS count before and after; it must not drop).
- [ ] Window-free quick run: `powershell -File desk/test.ps1 -Groups settings,tracking-marker,legacy,team,roles`
- [ ] For placement changes (M1): `powershell -File desk/test.ps1 -Groups swaps,assignment,restart` with the live Desk and any WoWWindowKit closed (otherwise these groups SKIP).
- [ ] `powershell -File desk/build.ps1`, then `powershell -File desk/smoke-test.ps1` (live app closed) for changes touching Program, TrayApp, ControlsForm, SettingsForm, dialogs or scripts.
- [ ] Release build reports 0 warnings (implementation.md baseline).
- [ ] test.ps1 mutex cross-check still passes (Program.InstanceId and LegacyApp.MutexName regexes match).
- [ ] `git grep -n "window-tracking.restore" desk` shows a single code definition after H2.
- [ ] After H1: `git grep -n "SetCursorPos\|HwndTopMost\|WmStyleChanged" desk/src` matches only test files.

## 10. Open questions

1. Is the in-flight TeamSource → TeamSnapshot/TeamView/TeamState/LuaTable split finished and building? (A duplicate `enum TeamState` was briefly present in both TeamView.cs and TeamState.cs.)
2. Should the Settings dialog keep its own "Account assignment" panel (R2), or should assignment live only in the controls and tray? If it stays, should its picker use the shared `Describe` label (M3)?
3. Should TeamSource problems go to app.log (M4)? If so, the smoke test's "no unexpected log lines" rule must allow them.
4. Are `WOB n` window titles still in use anywhere, or can the `WOB` alternative go (R5)?
5. What is the sunset condition for the WoWWindowKit migration layer (R3)? For example: old repo archived and no pending LegacyMarker.
6. Is shipping `--self-test`/`--test-client` in the product exe acceptable long-term (R1)?


## Triage (2026-12-02, Desk plan gate)

Run together with the Foundation sweep of the same day (docs/reviews/cleanup-audit-2026-12-02.md), which covers the addon; no addon code changed since (only README text and one test).

| Finding | Decision |
|---|---|
| H1 test-only Native declarations | New plan: backlog R007 (Desk cleanup) |
| H2 marker file name twice | Fixed now: TrayApp uses LegacyApp.MarkerName |
| H3 unused RestartClock seam | New plan: R007 |
| H4 empty Paused branch | Fixed now |
| H5 self-test group list and window-free groups | Fixed now (README and SelfTest header) |
| H6 Quick start points at dist | Fixed now |
| H7 rename script | Fixed now |
| M1-M3 duplicated borderless rule, dialogs, window pickers | New plan: R007 |
| M4 team problems only in Trace | Fixed now: logged to app.log (account folder and reason only) |
| M5 reader size checks, Parse(string) | Won't fix: defence in depth; Parse(string) is the tests' entry |
| M6-M8 smoke title, mutex copies, hidden controls refresh | New plan: R007 (M7 stays checked by test.ps1) |
| M9, M10 test observers, unused control names | Won't fix: test hooks and UI automation names |
| R1 self-test inside the product exe | New plan: R007 (owner decision on a separate test project) |
| R2 three ways to assign windows | New plan: R007 (owner decision) |
| R3 removal condition for the WoWWindowKit migration | New plan: R007 (remove once no old install is expected) |
| R4 WindowManager size | New plan: R007 |
| R5 WOB title pattern | New plan: R007 (owner: still used?) |
| R6 ControlCommand.Tray | Won't fix: live |
| README role-main lines (135, 300) | Fixed now |
| implementation.md v1.0.12 entry, superseded PM-2 marks, "kit" wording, logo prompt, build.ps1 launchers | New plan: R007 |
| design-notes WoWWindowKit name | Fixed now (historic findings keep the old name) |
