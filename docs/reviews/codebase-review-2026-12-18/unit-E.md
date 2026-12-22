# Unit E: HaploBox Desk (C# WinForms app)

Reviewed revision: `9eac7ef`, read from the frozen copy. Paths are relative to the repository root; line numbers are from the copy.

Verdict: the unit is in good shape. The interop, threading, parser and settings code follow the project standard, and no Critical or High defect was found. Three Medium and six Low findings are recorded: one unhandled failure state of the atomic file replace, one missing crash-recovery path for window styles with a wrong remedy in the README, one policy-facing README statement that the code no longer matches, and smaller layout, team-reading and documentation items.

## 1. Scope and method

Read in full:

- desk/src/HaploBoxDesk: AppSettings.cs, ClientRestart.cs, ControlsForm.cs, DarkTheme.cs, HoverFocus.cs, InputThreads.cs, ItemMerge.cs, KeyboardHook.cs, LuaTable.cs, MouseHook.cs, Native.cs, Program.cs, RolePlan.cs, SavedVariablesReader.cs, SettingsForm.cs, SwapScheduler.cs, TeamSnapshot.cs, TeamSource.cs, TeamState.cs, TeamView.cs, TrayApp.cs, WindowManager.cs, WindowMenus.cs, WindowTracking.cs, app.manifest, HaploBoxDesk.csproj
- desk: Directory.Build.props, .editorconfig, .gitignore, .gitattributes, settings.default.json, build.ps1, test.ps1, smoke-test.ps1, install-shortcut.ps1, "Install shortcut.cmd", README.md, docs/implementation.md, tests/fixtures/README.md
- desk/tests/HaploBoxDesk.Tests: HaploBoxDesk.Tests.csproj, SwapTests.cs, TestClientForm.cs, TestNative.cs, TestProgram.cs
- docs/reviews/codebase-review-2026-12-18/00-profile-and-standard.md, docs/code-rules.md, the three skill references

Sampled:

- desk/tests/HaploBoxDesk.Tests/SelfTest.cs (1,577 lines): the group table, the harness (lines 1-125), the settings, fixtures, item-merge and team groups (lines 213-506) in full, and the name of every check (261 names) for the other groups.
- desk/tests/fixtures/settings.json: keys only.
- Addon seams: Core.lua (lines 24, 241-266, 1427-1436), Team.lua (lines 10-45), Items.lua (lines 1-100, 380-450), ItemSync.lua (lines 36-60 and the uses of `team`, `stamp`, `from`), docs/item-data.md, docs/compliance.md (lines 8-24), README.md (lines 334-345).
- docs/cleanup-audit-2026-12-02-desk.md (first 150 lines) and docs/code-review-2026-12-04.md (searched for Desk entries; none), to avoid repeating recorded items.

Commands run (all read-only, against the copy):

| Command | Result |
| --- | --- |
| `find desk -type f ... \| xargs wc -lc` | File inventory and sizes |
| `grep -n "HaploBoxTeam" *.lua` | Team writers: Core.lua:1430, Team.lua:15-40, 232, Lead.lua:73-74 |
| `grep` for `HaploBoxItems`, `.team`, `stamp`, `from` in Items.lua and ItemSync.lua | Item format and the addon's readers |
| `grep -rn "DllImport\|LibraryImport" desk/src` | Native.cs plus one import in DarkTheme.cs:19 |
| `grep -rn "SendInput\|keybd_event\|mouse_event\|ReadProcessMemory\|WriteProcessMemory\|PostMessage\|SendMessage" desk/src` | Only ClientRestart.cs:27 (WM_CLOSE) and Program.cs:131 (WM_COPYDATA) |
| Use count of every extern and constant in Native.cs over desk/src | Every extern and constant has a caller |
| `grep -rn "pragma\|SuppressMessage\|TODO\|FIXME\|HACK\|NotImplemented" desk/src desk/tests` | One pragma with a reason (Program.cs:40-42); nothing else |
| `grep -n -i "minimi\|iconic\|maximi\|zoomed"` and `"Paused"` in SelfTest.cs | Used to check test coverage of findings E-F6 and E-F7 |

Nothing was built or run, as instructed. No scratch test was written: the two addon seams were settled by reading both sides, and the C# findings state their reproduction steps instead.

## 2. Architecture notes

State ownership. `WindowManager` owns the account map, discovery, layout and the published immutable `InputState`. `SwapScheduler`, `HoverFocus` and `ClientRestart` each own their state and reach each other only through the manager. The UI thread owns every mutable collection and performs every style and placement write. A dedicated hook thread runs both low-level hooks. A focus worker runs hover decisions and every production window activation in a single latest-wins job slot.

Interfaces. Off-UI code reads the `InputState` snapshot and four volatile fields. Hook callbacks post to the UI thread through `Control.BeginInvoke` (TrayApp.cs:108-113) and wake the worker. The second-instance hand-off is `WM_COPYDATA` to a hidden window found by a fixed title (Program.cs:110-136, TrayApp.cs:13-28), with the command checked by `Enum.IsDefined` and the size bounded.

Data flow to the game's files. `TeamSource` reads `HaploBoxTeam` from every account's SavedVariables file through `SavedVariablesReader` (bounded read of 2 MB + 1 byte, depth 32, 200,000 values, no evaluation). `ItemMerge` rewrites only the byte span of the top-level `HaploBoxItems` value, re-parses its own output, stages, re-checks the live file byte for byte, replaces with a backup and reads back.

Checked and found sound:

- S-21. Struct layouts match the Win32 definitions (KBDLLHOOKSTRUCT, MSLLHOOKSTRUCT, MSG, COPYDATASTRUCT, WINDOWPLACEMENT; Native.cs:33-45). Both hook delegates are held in fields (KeyboardHook.cs:11, MouseHook.cs:10) of objects that the hook thread's `hooks` list keeps alive until its `finally` (InputThreads.cs:22-30). Hooks are removed on that thread. `SetLastError = true` is declared on every import whose error is read (SetWindowPos, SetWindowsHookEx, SystemParametersInfo). Process handles are closed on every path (WindowManager.cs:213, ClientRestart.cs:61, 70, 130, 156, 117; Native.cs:139). Callbacks do no file I/O: the only log calls reachable from them are routed through `Post` (TrayApp.cs:74).
- S-22. Forms, the tray icon, timers, the menu and the IPC window are disposed in `ExitThreadCore` (TrayApp.cs:318-341). The worker touches no control; `FocusWarningChanged` is posted (TrayApp.cs:85).
- S-23, reader. Recursion is bounded by `MaxDepth`, size by the bounded read and by the check in both parse entry points, strings by line ends, escapes by the Lua 5.1 set with `\ddd` capped at 255, numbers by `double.IsFinite`. Truncated input fails with `InvalidDataException`, which both callers catch. Invalid UTF-8 inside `HaploBoxItems` keeps a file out of the merge as donor and destination.
- S-24. See the P/Invoke table in section 3.
- S-25. `Validate` runs on load and on save; the save is temp file plus `File.Replace` with a backup (AppSettings.cs:83-90). The tracking record is written on the UI thread before any hook exists (TrayApp.cs:66, WindowTracking.cs:34-50) and `ProcessExit` and `UnhandledException` restore the system values (TrayApp.cs:67-68).
- Swap state machine. The timed-out state has three exits: geometry settles, a target window disappears (`Cancel`), or any explicit layout, settings, profile or assignment action (`Cancel` through `Layout`, WindowManager.cs:303). A failed placement clears the scheduler (SwapScheduler.cs:104-108). Stale queued activations are dropped by generation (HoverFocus.cs:145-150, 158).
- Client restart. Only the confirmed client can be closed or ended: `Begin` verifies the process creation time against the managed identity and holds the handle so the PID cannot be reused (ClientRestart.cs:57-66); `ForceEnd` re-checks the creation time before `TerminateProcess` (ClientRestart.cs:106-119).

Risks that are design decisions, not findings:

- Explicit layouts and the restore on exit use synchronous `SetWindowLongPtr` and `SetWindowPos` on the UI thread (WindowManager.cs:323, 333, 481-484). A client that does not pump messages stalls the controls and the tray, not input delivery, because the hooks run on their own thread.
- Windows removes a low-level hook silently when a callback exceeds its time limit. Nothing detects that. The callbacks are short and lock sections hold one system call, so this is a residual risk only.
- Client eligibility is the executable name alone (WindowManager.cs:209), as the README states.
- Item sharing is on by default and copies between every account folder under WTF\Account, whether or not the accounts are in one HaploBox team (ItemMerge.cs:76-97, AppSettings.cs:43). The README states this.
- Staged files are verified by reading them back through the file cache; nothing forces them to disk before the replace.

## 3. Capability traceability

Classification is `documented-current` for every row (desk/README.md); status and evidence follow.

| Capability (README line) | Status | Wired-usage evidence |
| --- | --- | --- |
| Layout profiles, borderless, restore of extra clients (48-54, 129-132) | Implemented | WindowManager.cs:300-359, 315, 451 |
| Account hotkeys, consumed only while a managed window is active (182, 295-296) | Implemented | KeyboardHook.cs:34-48; TrayApp.cs:81 |
| One swap at a time, latest selection wins, 50 ms quiet, 2 s timeout fence (116-127) | Implemented | SwapScheduler.cs:54-72, 113-159; SwapTests.cs |
| Waiting hotkey dropped when the game is left (120-121) | Implemented | SwapScheduler.cs:73-77, 81 |
| Hover focus through Windows tracking, on only over a managed window (136-151) | Implemented | HoverFocus.cs:62-87; WindowTracking.cs:66-90 |
| Tracking record and repair at next start (146-150) | Implemented | WindowTracking.cs:34-50, 95-111; TrayApp.cs:66-76 |
| 150 ms fallback activation (150-151) | Implemented | HoverFocus.cs:54, 126, 136-137 |
| Hover wait after a swap, capped at 1 s; stationary pointer keeps the chosen account (153-158) | Implemented | SwapScheduler.cs:93-101, 198-206; HoverFocus.cs:89-104, 118 |
| Cursor put back during a swap (159-161) | Implemented; contradicts line 56 | SwapScheduler.cs:165-178. See E-F3 |
| "Does not move the mouse" (56) | Doc Drift | Native.cs:55; SwapScheduler.cs:49. See E-F3 |
| Drift is logged, never corrected (164-167) | Implemented | WindowManager.cs:366-406 |
| Controls and tray actions (175-191) | Implemented | ControlsForm.cs:60-99; TrayApp.cs:133-162 |
| Command line and single instance (193-207) | Implemented | Program.cs:11-20, 52-54, 110-136; TrayApp.cs:115-125 |
| Team read every 5 s, changed files only, 2 MB, nothing executed (211-215) | Implemented | TrayApp.cs:94, 186-194; TeamSource.cs:69-70; SavedVariablesReader.cs:13-24 |
| Agreed, Disputed, Not confirmed (220-226) | Implemented; one case not described | TeamSource.cs:95-127. See E-F4 |
| Place windows by role and its refusals (228-245) | Implemented | RolePlan.cs:13-55; WindowManager.cs:60-104; TrayApp.cs:213-224 |
| Item data: when it runs (254-261) | Implemented | ItemMerge.cs:29-44; TrayApp.cs:200-208 |
| Item data: what is written (263-268) | Implemented | ItemMerge.cs:137-160, 164-172; Items.lua:52-63 reads `team[key].data` |
| Item data: staged, checked, replaced, read back, put back (270-278) | Partial: one failure state unhandled | ItemMerge.cs:164-246. See E-F1 |
| Hotkey rules (287-293) | Implemented | AppSettings.cs:136-146; SettingsForm.cs:84-121 |
| Catch, forget, exchange (301-314) | Implemented | WindowManager.cs:418-447 |
| Settings validated, atomic, backup (318-321) and the key table (323-339) | Implemented; every property is in the table | AppSettings.cs:56-90 |
| Restart client, force end, 10 min, blocked actions (354-367) | Implemented; resume from pause is not blocked | ClientRestart.cs:47-163; WindowManager.cs:360, 410, 421, 441. See E-F6 |
| "Windows remain borderless after a crash: relaunch the app and exit normally" (381) | Incorrect | WindowManager.cs:188, 451, 478-492. See E-F2 |
| Self-test group list, "the first five need no windows" (409-412) | Doc Drift | SelfTest.cs:9, 32-49. See E-F8 |

P/Invoke inventory for S-24 (Native.cs unless noted). No import can deliver a key or a click to a game window.

| Import | Use |
| --- | --- |
| EnumWindows, IsWindow, IsWindowVisible, IsIconic, IsZoomed, GetWindow, GetWindowText, GetWindowRect, GetWindowThreadProcessId, GetWindowPlacement, GetWindowLongPtr, IsHungAppWindow | Discovery and observation (WindowManager.cs, HoverFocus.cs) |
| SetWindowLongPtr, SetWindowPos, SetWindowPlacement, ShowWindow | Style and placement of managed windows, restore; own forms |
| WindowFromPoint, GetAncestor, GetCursorPos | Hover target and pointer reads |
| SetCursorPos | Puts the pointer back at its position from the start of a swap (SwapScheduler.cs:49, 165-178). Positions the pointer; sends no button or key. See E-F3 |
| GetForegroundWindow, SetForegroundWindow, BringWindowToTop, SetActiveWindow, AttachThreadInput | Foreground activation (Native.cs:99-126); attachments are released in `finally` |
| GetAsyncKeyState | Reads modifier and mouse-button state (Native.cs:93; KeyboardHook.cs:28-29; WindowManager.cs:121) |
| SetWindowsHookEx, UnhookWindowsHookEx, CallNextHookEx, GetModuleHandle | Keyboard hook returns 1 only for a bound key while a managed window is active and re-sends nothing; mouse hook always calls the next hook |
| GetMessage, PeekMessage, PostThreadMessage, GetCurrentThreadId | Hook thread message loop and its WM_QUIT |
| PostMessage | One caller: WM_CLOSE to the client being restarted (ClientRestart.cs:27), the documented exception |
| FindWindow, SendMessageTimeout | WM_COPYDATA to Desk's own control window (Program.cs:116, 131) |
| OpenProcess, CloseHandle, GetProcessTimes, QueryFullProcessImageName, WaitForSingleObject, TerminateProcess | Process identity, exit detection, the confirmed force end. Access rights: query-limited, synchronize, terminate. No memory access right is requested |
| SystemParametersInfo | Active window tracking values, memory only (WindowTracking.cs:133-155) |
| DwmSetWindowAttribute (DarkTheme.cs:19) | Title bar colours of Desk's own forms |

## 4. Findings register

Counts: Critical 0, High 0, Medium 3, Low 6.

### E-F1. A partly failed file replace can leave the SavedVariables file missing

- Severity, gap type, category: Medium, Partial, reliability (data loss).
- Location: desk/src/HaploBoxDesk/ItemMerge.cs:181-196 (also AppSettings.cs:88).
- Expected: after any failure of the replace step the account's HaploBox.lua is the file Desk read, or merging stops and says where the old file is (README lines 270-275).
- Actual: every `IOException` from `File.Replace(temp, account.Path, backup)` is handled the same way: the staged file is deleted, the log says "not written (IOException)" and the outcome is `Skipped`, so merging continues with the next account and on later runs. The Win32 ReplaceFile call behind `File.Replace` has a documented failure (ERROR_UNABLE_TO_MOVE_REPLACEMENT_2, 1177) in which the replaced file has already been renamed to the backup name and the replacement keeps its own name. In that state HaploBox.lua no longer exists, its content is in HaploBox.lua.desk-backup, and the catch block deletes the only other copy of the new content.
- Standard entry: S-23.
- Root cause: the catch block does not look at the state of the three files. AppSettings.Save has the same pattern; there the running app repairs it on its next save (AppSettings.cs:88-89 moves the temp file when settings.json is missing), but a start before that takes the first-start path (Program.cs:59-64) and the next save replaces settings.json.bak.
- Evidence: ItemMerge.cs:189-196; the account is then skipped while the file is missing (ItemMerge.cs:81), and once the game has written a new file the next successful merge overwrites the backup (ItemMerge.cs:189).
- Safeguards checked: the staged-file check, the byte-for-byte recheck and the read-back all run before or after this state, not in it. No test covers it (the item-merge group injects changes at "staged", "before-replace" and "replaced" only).
- Reproduction: not reproduced. Procedure: hold the staged file open without delete sharing, or deny rename on it, during the replace, so that the first rename succeeds and the second fails; then observe HaploBox.lua missing and the log line.
- Confidence: Strong inference (documented API behaviour and a read of the handler; not executed).
- Impact: the addon's settings, team and item data for one WoW account load as empty or from the game's own older .bak at the next login.
- Recommended correction: in the catch block, when the live file is missing and the backup exists, move the backup back to the live name and return `Stop`. Apply the same check in AppSettings.Save.
- Effort: S. Regression risk: low; add a test that injects the state through a seam next to `TestStep`.

### E-F2. No recovery path for window styles after a crash, and the README remedy does not work

- Severity, gap type, category: Medium, Incorrect (documentation) and Missing (recovery), reliability.
- Location: desk/README.md:381; desk/src/HaploBoxDesk/WindowManager.cs:188, 451, 478-493; TrayApp.cs:67-68.
- Expected: README line 381 says that after a crash the windows get their borders back when the app is started again and exited normally. S-25 asks that a crash never leaves windows changed without a recovery path.
- Actual: the original style and placement live only in memory (`ManagedWindow.OriginalStyle`, `OriginalPlacement`). After a crash or a forced end of Desk, the next start records the borderless style and the slot rectangle as "original" (WindowManager.cs:177-189), so exit "restores" the borderless state (WindowManager.cs:481-484). Switching Borderless off does not help either, because the desired style is then that same recorded style (WindowManager.cs:451). Only the crash handlers for Windows tracking exist (TrayApp.cs:67-68).
- Standard entry: S-25; code-rules "The README and docs say what the code now does".
- Root cause: there is no persisted restore record for styles, unlike the tracking record.
- Evidence: trace of Discover, DesiredStyle, Restore and Dispose at the lines above; a search of desk/src for a second restore file found only window-tracking.restore.
- Safeguards checked: `UnhandledException` and `ProcessExit` restore tracking only; `Application.ThreadException` keeps the app running for UI-thread exceptions, which narrows the cases to a kill, a crash on another thread or a power loss.
- Reproduction: start Desk with one borderless client, end the Desk process in Task Manager, start Desk, choose Exit: the client stays borderless in its slot.
- Confidence: Confirmed by reading; not executed.
- Impact: clients stay without a frame until the game is restarted. The second remedy in the README (restart the clients) works.
- Recommended correction: smallest: correct README line 381 to the remedy that works. To meet S-25: write each managed window's handle, process start time, original style and placement to a record beside the executable when it is first styled, and apply and delete it at the next start when the same window still exists.
- Effort: S for the README, M for the record. Regression risk: a record must be matched by handle, PID and start time so that it is never applied to another window.

### E-F3. The README says Desk does not move the mouse, but a swap puts the cursor back

- Severity, gap type, category: Medium, Doc Drift, documentation and policy boundary.
- Location: desk/README.md:56-57 against desk/README.md:159-161; desk/src/HaploBoxDesk/SwapScheduler.cs:49, 165-178; Native.cs:55.
- Expected: the policy paragraph is true of the code: "It does not move the mouse, inject clicks, broadcast input, or automate gameplay."
- Actual: while a swap's windows move, for at most one second and only when the hook has seen no mouse input since the swap started, `RestoreCursor` calls `SetCursorPos` to put the pointer back where it stood. The same README describes this at lines 159-161, and docs/implementation.md ("Cursor put back after a swap") records it as a fix of 2026-12-16.
- Standard entry: S-24 (no synthesised game input) and S-16. docs/compliance.md:14-22 asks for an owner decision when a mechanism's status under the policy is unclear; it has no entry for this one.
- Root cause: the cursor restore was added after the policy paragraph was written.
- Evidence: the lines above. The call cannot press a button or a key, and it only undoes a movement the client itself made.
- Safeguards checked: the restore stops at the first real mouse event, at the 1 s cap and on timeout (SwapScheduler.cs:168-172); tests cover all three (SelfTest.cs checks at lines 985-998).
- Reproduction: read the two README passages side by side.
- Confidence: Confirmed for the contradiction. Whether repositioning the pointer is acceptable under the input policy is an Open question for the owner.
- Impact: a statement in the section that describes policy compliance is false.
- Recommended correction: reword README lines 56-57 to say what Desk does with the pointer, and record the owner's decision on it in docs/compliance.md.
- Effort: S. Regression risk: none.

### E-F4. An account whose saved team is empty counts as unreadable and blocks a verified team

- Severity, gap type, category: Low, Ambiguous, functional correctness.
- Location: desk/src/HaploBoxDesk/TeamSnapshot.cs:12-23; TeamSource.cs:72, 82-86, 125; addon side Core.lua:1430.
- Expected: the README names three reasons for "Not confirmed" (lines 225-226): a file that cannot be read, a missing file, or a chosen account without a readable team.
- Actual: the addon creates `HaploBoxTeam = {}` at load for every account (Core.lua:1430), so an account that has HaploBox but never joined a team saves an empty table. `TeamSnapshot.From` throws "the team has no leader or members" for it, `TeamSource.Read` records that as "unreadable", and `Decide` then returns `Unconfirmed` for all accounts. Placing by role waits until the owner chooses an account in the Team list.
- Standard entry: README "The HaploBox team"; S-9.
- Root cause: "a team without a leader or members is an error" was chosen so that an incomplete team never counts as a team; the addon's default empty table falls under the same rule.
- Evidence: the lines above. The behaviour is tested as intended for `HaploBoxTeam = { ["order"] = {} }` (SelfTest.cs:576-580), so this is a question of intent, not an oversight in the code path.
- Safeguards checked: choosing a team account gives `Chosen` and works; a file without the variable is "no team" and does not block (TeamSnapshot.cs:14).
- Reproduction: add an account folder whose HaploBox.lua holds `HaploBoxTeam = {\n}` next to accounts that agree; the team line reads "not confirmed".
- Confidence: Strong inference (both sides read; not executed).
- Impact: none while every account in the WoW folder is in the team; otherwise placing by role needs a manual choice and the message calls a valid file unreadable.
- Recommended correction: owner decision. Either treat a team table with no leader and no order as "no team" (as a file without the variable), or add the case to the README.
- Effort: S. Regression risk: the test at SelfTest.cs:576-580 states the current rule and would change with it.

### E-F5. Clients outside the active profile are restored again on every explicit layout

- Severity, gap type, category: Low, Incorrect, functional correctness.
- Location: desk/src/HaploBoxDesk/WindowManager.cs:315.
- Expected: switching to a smaller profile restores the extra clients once and then leaves them alone (README lines 131-132).
- Actual: every explicit layout pass calls `Restore` for each account above the slot count. `Restore` writes the style, a frame change and the placement recorded at discovery (WindowManager.cs:481-484). A layout pass runs whenever a client starts or exits (WindowManager.cs:272), on resume, on Reapply and on every assignment, so an excluded client that the user has moved jumps back, and it receives a frame-change write each time.
- Standard entry: README "Layouts and swapping"; the unit's own rule that explicit layouts write only what changed (WindowManager.cs:305, 326).
- Root cause: the branch has no "already restored" condition.
- Evidence: WindowManager.cs:310-317, 478-492. The test "5-man excludes extra clients from mouse focus and hotkeys" checks focus and keys only.
- Reproduction: ten clients, switch to 5-man, move client 7 by hand, close client 3: client 7 returns to its discovery position.
- Confidence: Strong inference (read; not executed).
- Impact: unexpected moves of unmanaged clients; extra frame writes to clients, which this project treats as a risk after its DX12 incidents.
- Recommended correction: restore an excluded client only when its style still differs from the original.
- Effort: S. Regression risk: low.

### E-F6. Resuming from pause runs a full layout pass while a restart is pending

- Severity, gap type, category: Low, Partial, reliability.
- Location: desk/src/HaploBoxDesk/TrayApp.cs:256-261.
- Expected: while a restart is pending, layout changes wait and no other client is moved or restyled (README lines 357-359; comment at WindowManager.cs:266-268; docs/implementation.md "A pending restart blocks ...").
- Actual: `TogglePause` calls `manager.ApplyLayout()` directly when pause ends. That path has no `Restart.RequireNone` check, unlike `ResetLayout`, `SwitchProfile`, `Assign` and `Forget`. While paused, the timer also skips `Rescan`, so a restart is not completed until resume.
- Standard entry: README "Restart client".
- Evidence: TrayApp.cs:92, 256-261; WindowManager.cs:289, 360.
- Safeguards checked: an explicit layout writes only to clients whose style or rectangle differs (WindowManager.cs:321, 326), so clients that are in place are not touched. No test pauses during a restart.
- Reproduction: Restart client, Pause, Resume before the new client appears.
- Confidence: Confirmed by reading.
- Impact: small: a drifted client is written to during a restart, which the restart design set out to avoid.
- Recommended correction: on resume, skip the layout pass while `Restart.Account` is set.
- Effort: S. Regression risk: low.

### E-F7. Window state bits are part of the recorded style and of the style comparison

- Severity, gap type, category: Low, Incorrect, functional correctness.
- Location: desk/src/HaploBoxDesk/WindowManager.cs:188, 319-324, 451, 457-461.
- Expected: a layout pass writes the style only when the frame bits differ, and brings a minimized client back with `ShowWindow` (line 324).
- Actual: `OriginalStyle` is the whole style word at discovery, including WS_MINIMIZE and WS_MAXIMIZE. `DesiredStyle` clears only the frame bits, and line 321 compares the whole word. Two consequences in explicit layouts: (a) a client that was minimized when Desk first saw it has WS_MINIMIZE in its desired style, so every later explicit layout sets that bit on the restored window and then restores it again; (b) a client minimized after discovery differs in that bit, so line 323 clears it through `SetWindowLongPtr` and the `ShowWindow` restore at line 324 is skipped. `PlaceAccount` has the same order.
- Standard entry: S-21 (correct use of window styles); the unit's rule of writing styles only where needed.
- Evidence: the lines above. `ObserveLayout` already compares frame bits only (WindowManager.cs:381-383). Swaps are not affected (they write no style).
- Safeguards checked: none found; SelfTest has no minimized-client case (search for "minimi" and "iconic" found none).
- Reproduction: minimize one client, start Desk, then start another client so that a second layout pass runs; watch the first client's style and state.
- Confidence: Strong inference for the code path; the visible effect was not observed.
- Impact: an extra style write and restore cycle per layout pass for that client; possible flicker.
- Recommended correction: mask WS_MINIMIZE and WS_MAXIMIZE out of both sides of the comparison at lines 321 and 459, and out of the value written.
- Effort: S. Regression risk: low; `Restore` must keep using the unmasked original.

### E-F8. The README's self-test group list is out of date

- Severity, gap type, category: Low, Doc Drift, documentation.
- Location: desk/README.md:409-412 against desk/tests/HaploBoxDesk.Tests/SelfTest.cs:9, 32-49.
- Expected and actual: the README lists 14 groups and says the first five need no windows. The suite has 15: `item-merge` runs sixth and needs no windows, as the SelfTest header says.
- Standard entry: S-16. The cleanup audit of 2026-12-02 recorded the same kind of drift (its H5); it has recurred with the new group.
- Confidence: Confirmed.
- Recommended correction: add `item-merge` and say "the first six". Effort: S. Regression risk: none.

### E-F9. The default app name is the name of an unrelated product

- Severity, gap type, category: Low, Ambiguous, policy and user experience.
- Location: desk/src/HaploBoxDesk/AppSettings.cs:23-24; desk/settings.default.json:2; desk/README.md:96-97, 341-344; desk/smoke-test.ps1:143-149.
- Observation: a fresh install titles its windows, tray icon and dialogs "Notepad++", and the README and the smoke test support renaming the executable (the smoke test uses notepad++.exe). docs/implementation.md gives the reason as "to match the owner's earlier setup".
- Why it is recorded: a multiboxing tool that presents itself under another product's name can be read as concealment, which sits badly with the README's own policy section and with docs/compliance.md ("no bypass of client restrictions"). It also makes the app hard to find for a new user, which the README has to explain at lines 96-97.
- Confidence: Open question (needs the owner's intent).
- Recommended correction: owner decision; if there is no reason to keep it, default to "HaploBox Desk" and keep the name editable.
- Effort: S. Regression risk: the tests and the fixture README refer to the default name.

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Negative evidence and limits |
| --- | --- | --- | --- | --- |
| Stack idioms and best practice | Good | All 24 source files read | Nullable enabled, analyzers at latest-recommended with warnings as errors (Directory.Build.props); one pragma, with its reason (Program.cs:39-42); `using`/`finally` on every handle; immutable snapshot record for cross-thread reads (WindowManager.cs:17) | Build not run here; conformance rests on the build result reported for this revision |
| Dead and stale code | Good | Use count of every extern and constant in Native.cs; read of all files | Every import and constant has a caller; no unused type or setting found; channels checked: JSON serialization of AppSettings, command line, WM_COPYDATA, scripts, tests | Private members were not counted one by one |
| Stale assumptions | Acceptable | Limits, timeouts and guards read with their comments | Timeouts carry their reason (SwapScheduler.cs:28-29, 42; ClientRestart.cs:23-25). Candidate, Weak inference: `AccountToons` accepts accounts 1-40 (AppSettings.cs:67) while profiles hold at most 10 slots (AppSettings.cs:71) | No premise was shown false across the supported range |
| Duplication (DRY) | Acceptable | WindowManager, ItemMerge, AppSettings | `PlaceAccount` repeats the per-window body of `Layout` (E-M2); `SetCursorPos` is declared in Native.cs:55 and TestNative.cs:10 | The earlier audit's duplicate items (marker name, desired style, dialog scaffolding) are resolved |
| Parallel paths | Good | Placement, logging, settings saves | One log sink, one save path, one placement path per kind (explicit, swap) with the reason documented (WindowManager.cs:290-293) | None |
| Over-engineering | Good | Seams and abstractions | No interface, container or framework; seams are plain delegates that the tests replace (SwapScheduler.cs:44-49, HoverFocus.cs:39-54) | `ItemMerge.TestStep` and `TestReadBack` are static mutable test hooks in product code (ItemMerge.cs:47-48); accepted as seams in the earlier audit |
| Under-structure | Acceptable | WindowManager.cs (494 lines), TrayApp.cs | WindowManager still owns discovery, layout, drift observation, own slots and assignment; the three extracted parts have clear ownership | No concrete change was found that the size makes harder |
| Unsafe or incomplete code | Acceptable | Every catch block and ignored return value read | Broad catches are limited to logging and the Safe wrapper and state why (Program.cs:160, WindowTracking.cs:85, 109). One handler ignores the state it leaves (E-F1). `SetWindowLongPtr` results are not checked, but the following `Position` call fails for the same cause and rolls back | None |
| Deprecated and removed APIs | Good | APIs used against .NET 10 | `Application.SetColorMode` is an evaluation API, opted into with its diagnostic suppressed and explained (Program.cs:39-42) | Analyzer output not read here |
| Modularity and coupling | Good | Part boundaries and thread rules | Parts reach each other only through the manager; lock table in docs/implementation.md matches the code (HoverFocus.cs:16, 27; Native.cs:98; WindowTracking.cs:23; Program.cs:147) | None |
| Folder layout and domains | Good | desk tree | src, tests, fixtures, docs and scripts are separate; the test exe is its own project and the product assembly carries no test type (SelfTest.cs:242-244) | None |
| Naming | Good | All files | .NET naming throughout; names match behaviour | The swap deadline uses `Environment.TickCount64` while the rest of the scheduler uses the `Clock` seam (SwapScheduler.cs:93, 101, 202): an inconsistency, not a naming fault |
| Comments and docstrings | Acceptable | All files | Thread ownership and Win32 quirks are explained where they matter (HoverFocus.cs:5-15, 56-61; InputThreads.cs:3-10). A few comments carry history or name another product (E-M1) | None |
| Documentation quality | Needs work | README.md and docs/implementation.md checked claim by claim | The README is specific and almost entirely accurate, but three statements are wrong (E-F2, E-F3, E-F8). docs/implementation.md is a newest-first decision log with reversed entries under a short current-state section (E-M3) | None |
| Consistency | Good | Error handling, logging, formatting | One error path to the tray (`Safe`), one log format, `dotnet format` enforced by test.ps1 | Many statements exceed 200 characters on one line (for example ControlsForm.cs:13, WindowManager.cs:17); .editorconfig sets no limit, so this is an observation only |
| Generated-code smells | Good | All files | No forwarding wrappers, placeholder text or unused options found | Blank-line runs at WindowManager.cs:114-115, 123-126 are cosmetic |

Tooling gap (S-30): the five PowerShell files under desk have no PSScriptAnalyzer configuration and no check runs one. They were read; no defect was found in them.

The changes that would pay off most: E-M2 together with E-F7 (one per-window placement routine, so the style rule has one home), and E-M3 (so the current truth about Desk is in one place).

### Maintainability findings

**E-M1. Comments with history or source references.** Check: comments. Location: Native.cs:144-146 ("as WowOpenBox (0x6600)", an open question pointing at a document), WindowTracking.cs:8 ("the mechanism WowOpenBox relied on"), Program.cs:8 ("as before"), WindowManager.cs:173 ("as pid 0 before"), WindowManager.cs:242 ("the previous tool"). Rule: S-16. Cost: the reader needs the project's history to understand the comment, and the open question in Native.cs is tracked in two places. Labels: Low, Doc Drift, Confirmed. Suggested change: state the constraint itself (which flags and why) and drop the references. Effort: S. Benefit: comments that stand alone. Regression risk: none.

**E-M2. `PlaceAccount` repeats the per-window body of `Layout`.** Check: duplication. Location: WindowManager.cs:453-463 against 318-333. Observation: both read the style, compute the desired style, write it, de-iconify and position. Rule: engineering judgement; the earlier audit (its M1) extracted `DesiredStyle` only. Cost: the correction for E-F7 has to be made in both places, and the rollback bookkeeping exists in one of them only. Labels: Low, Parallel, Confirmed. Suggested change: one private routine that places one window and reports what it changed, called from both. Effort: S. Benefit: one home for the style rule. Regression risk: placement paths with a DX12 history; run the swaps, assignment and restart groups.

**E-M3. docs/implementation.md mixes the current state with reversed decisions.** Check: documentation quality. Location: desk/docs/implementation.md, for example line 450 (the record is written "once tracking has been enabled") against lines 50-52 (written at startup), line 510 (activation "serialized with UI-thread swaps by a lock") against lines 27-33, and the removed `--self-test` switch at line 223. Rule: S-16 ("docs say what the code does now"). Cost: a maintainer must know which entries were reversed; the file's own header says so. Labels: Low, Doc Drift, Confirmed. Suggested change: keep "Current architecture" as the reference and move the dated entries to a history file, or mark each superseded entry at its heading. Effort: M. Benefit: the current truth in one place. Regression risk: none.

**E-M4. Process snapshots on the UI thread every five seconds.** Check: stack idioms (resource use). Location: ItemMerge.cs:51-61, called from TrayApp.cs:204. Observation: with item sharing on, `Process.GetProcessesByName` runs once per configured name (three by default) every fifth timer tick on the UI thread. WindowManager.cs:197-199 explains that discovery avoids exactly this kind of system-wide snapshot. Rule: engineering judgement. Cost: recurring UI-thread work that the unit otherwise avoids; not measured. Labels: Low, n/a (convention), Weak inference. Suggested change: after the first merge, look for clients only when the last discovery scan saw none, since discovery already knows every process that passed the name check. Effort: S. Benefit: less periodic work. Regression risk: forgotten clients must still count as running.

## 6. Testing assessment

What the tests exercise. The suite is a separate exe with 15 groups and about 260 checks. Six groups need no windows: settings validation and atomic save with backup, first start, command-line parsing, the IPC window's acceptance rules, the owner's settings fixture, the tracking record with injected system-call and file failures, the SavedVariables reader on valid and hostile input (code, truncation, block comments, long strings, bad escapes, table keys, hex, overflow, depth, value count, size), team agreement and its failure modes, role plans, and the item merge with injected changes at three points of the write. The other groups drive real windows in separate mock-client processes: swaps with controlled time (SwapTests.cs), hotkey routing, hover gating, activation off the UI thread, assignment, the controls and Settings forms, hook installation and the restart flow with message counters on every other client. smoke-test.ps1 covers the packaged exe, launchers, renaming and exit, with process names that match no game.

What they cannot catch. Real WoW behaviour (asynchronous resize, focus refusal, device loss), which the documents state. A crash of Desk itself. Failure states of the file system during a replace. Client windows that are minimized or maximized. The README, apart from the mutex name that test.ps1 cross-checks.

The checks fail closed for missing inputs: test.ps1 stops when the fixture or the defaults are absent from the build output, and groups skipped because a live session runs are printed as SKIP lines.

Missing test per finding:

| Finding | Test that would have caught it |
| --- | --- |
| E-F1 | An item-merge check that makes the replace fail after the live file was renamed, then asserts that the live file exists and the result is `Stopped` |
| E-F2 | A restore check that builds a second WindowManager over already borderless mock clients and asserts the style after Dispose |
| E-F3, E-F8 | None by test; a review step that greps the README for the group table and the policy sentences when Native.cs gains a caller |
| E-F4 | A team check with `HaploBoxTeam = {}` beside agreeing accounts, asserting whichever state the owner decides |
| E-F5 | Message counters on an excluded client across a second explicit layout in the 5-man profile |
| E-F6 | Pause and resume inside the restart group, with the existing "no other client gets a position or style change" counters |
| E-F7 | A mock client minimized before discovery, with the style counter read across two explicit layouts |

## 7. Coverage ledger

| Component / path | Examined how | Evidence collected | Not examined, and why |
| --- | --- | --- | --- |
| desk/src/HaploBoxDesk/Native.cs | Read, traced to every caller | Struct layouts, SetLastError, import inventory | Not executed |
| KeyboardHook.cs, MouseHook.cs, InputThreads.cs | Read, traced | Delegate lifetime, unhook, callback work | Hook timing not measured |
| HoverFocus.cs, SwapScheduler.cs | Read, traced with SwapTests.cs | Lock rules, settling state, cancel paths, cursor restore | Not executed |
| WindowManager.cs, WindowMenus.cs | Read, traced | E-F2, E-F5, E-F7, rollback paths | Not executed |
| ClientRestart.cs | Read, traced | Identity checks before close and end | Not executed |
| TrayApp.cs, Program.cs | Read, traced | Single instance, hand-off, shutdown order, E-F6 | Not executed |
| WindowTracking.cs | Read, traced with the tracking-marker checks | Record lifecycle and failure paths | Not executed |
| AppSettings.cs | Read | Validation and save | Not executed |
| ItemMerge.cs, SavedVariablesReader.cs, LuaTable.cs | Read, traced against Items.lua, ItemSync.lua, docs/item-data.md and the item-merge group | E-F1; format match with the addon | Not executed; no hostile-input run |
| TeamSource.cs, TeamSnapshot.cs, TeamView.cs, TeamState.cs, RolePlan.cs | Read, traced against Core.lua and Team.lua | E-F4 | Not executed |
| ControlsForm.cs, SettingsForm.cs, DarkTheme.cs | Read | Disposal, event wiring | Visual behaviour not checked |
| app.manifest, both csproj files, Directory.Build.props, .editorconfig | Read | asInvoker, PerMonitorV2, analyzer settings | Build not run (instructed) |
| build.ps1, test.ps1, smoke-test.ps1, install-shortcut.ps1, Install shortcut.cmd | Read | Launcher name check, live-session guards | Not run; no PSScriptAnalyzer (S-30 gap) |
| settings.default.json, tests/fixtures | Read (fixture: keys only) | Defaults match AppSettings | Fixture values not compared one by one |
| desk/README.md | Read, each claim checked against code | Section 3 | Blizzard links not opened |
| desk/docs/implementation.md | Read | "Current architecture" checked against code; older entries read as history | Older entries not verified line by line |
| tests/HaploBoxDesk.Tests/SelfTest.cs | Sampled: harness, four groups in full, every check name | Section 6 | Bodies of the window-dependent groups were not read line by line |
| tests/HaploBoxDesk.Tests: SwapTests.cs, TestClientForm.cs, TestNative.cs, TestProgram.cs | Read | Swap state machine coverage | Not executed |
| Core.lua, Team.lua, Items.lua, ItemSync.lua (seams only) | Sampled at the lines listed in section 1 | Team and item formats | The rest of these files belongs to other units |
| desk/docs/assets, bin, obj | Not examined | None | Binary assets and build output |

Dimensions applied: functional correctness, intended against implemented, architecture, stack practices, security and trust boundaries, reliability, testing, documentation and code health on every source file. Performance was judged by reading only (no measurement). Compatibility was limited to the stated target (Windows x64, .NET 10).
