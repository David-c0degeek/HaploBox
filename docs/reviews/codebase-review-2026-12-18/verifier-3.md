# Verifier 3: units E and F

Stage 6 verification of `unit-E.md` and `unit-F.md`, against the frozen copy of commit `9eac7ef`. Paths are relative to the repository root unless absolute; line numbers are from the copy. Nothing was built, no C# was run and the full suite was not run.

Method: every Medium finding and every Low finding with a concrete doubt was checked at the cited lines. Host claims were checked in the UI source (build 1.60.1.71346). The Win32 and .NET claims in E-F1 were checked on Microsoft Learn (`ReplaceFileW`, `File.Replace`, read 2026-12-18). Scratch work is in `<scratch>/V3/` (`pins.py`, `pins2.py`, `prot.py`); the unit F reproduction `scratchpad/F/repro_swallow.py` was run again and passes as reported.

## 1. Findings checked

Verdicts: Upheld, Upheld-with-correction, Downgraded, Rejected.

### Unit E

| ID | Reviewer | Verdict | Corrected | Deciding evidence | Correction needed |
| --- | --- | --- | --- | --- | --- |
| E-F1 | Medium, Strong inference | Upheld-with-correction | Medium; the file state is Confirmed (documentation), reaching it is Weak inference | desk/src/HaploBoxDesk/ItemMerge.cs:189-196; Microsoft Learn `ReplaceFileW`, return value 1177 | See note 1 |
| E-F2 | Medium, Confirmed by reading | Downgraded | Low, Confirmed (by reading) | WindowManager.cs:188, 451, 481-484; desk/README.md:381; standard S-25 is tier Recommended | See note 2 |
| E-F3 | Medium, Confirmed (contradiction); Open question (policy) | Upheld-with-correction | Medium, Confirmed | desk/README.md:56 against :159-161; SwapScheduler.cs:49, 165-178; docs/roadmap.md:235 | See note 3 |
| E-F4 | Low, Strong inference | Upheld | unchanged | TeamSnapshot.cs:14-22; Core.lua:1430 | None |
| E-F5 | Low, Strong inference | Upheld | unchanged | WindowManager.cs:315, 478-484 | None |
| E-F6 | Low, Confirmed by reading | Upheld | unchanged | TrayApp.cs:256-261; WindowManager.cs:269-272, 300-303 | None |
| E-F7 | Low, Strong inference | Upheld | unchanged | WindowManager.cs:188, 321-324, 451; Native.cs:12 (`BorderMask` 0x00CF0000 holds no state bit) | None |
| E-F8 | Low, Confirmed | Upheld | unchanged | desk/README.md:409-412; SelfTest.cs:32-49 (15 groups, `item-merge` sixth) | None |
| E-F9 | Low, Open question | Upheld-with-correction | Low, Open question | desk/docs/implementation.md:577; desk/README.md:96-97 | The default name is a recorded choice ("to match the owner's earlier setup"), so this is a question to the owner, not a defect. State that docs/compliance.md has no entry for it |
| E-M1 | Low, Confirmed | Upheld | unchanged | Native.cs:144-146; WindowTracking.cs:8 | None |
| E-M2 | Low, Confirmed | Upheld | unchanged | WindowManager.cs:318-333 against 453-463 | Fix together with E-F7 |
| E-M4 | Low, Weak inference | Rejected | n/a | ItemMerge.cs:51-61; TrayApp.cs:204; WindowManager.cs:170-172 | See note 4 |

Note 1 (E-F1). The code path is as described: every `IOException` from `File.Replace(temp, account.Path, backup)` deletes the staged file and returns `Skipped`. The Win32 documentation confirms the state for error 1177 (`ERROR_UNABLE_TO_MOVE_REPLACEMENT_2`): "The replacement file still exists under its original name ... The file to be replaced still exists with a different name. If lpBackupFileName is specified, it will be the name of the replaced file." The .NET page for `File.Replace` does not describe this state; it lists only a general `IOException`. The report should cite the Win32 page, not ".NET". Corrections:

- The reproduction procedure does not reach the state. `ReplaceFile` opens the replacement file with no sharing mode before any rename, so a handle held on the staged file gives a sharing violation, which belongs to the documented "any other error" class: both files keep their names and no backup exists. No trigger for 1177 on a local NTFS volume was shown. Reaching the state is Weak inference; Medium is the ceiling for it and is acceptable because the file also holds the addon's settings (`HaploBoxDB`).
- The old content is not lost at once: it is in `HaploBox.lua.desk-backup` until the game has written a new file and a later merge succeeds (ItemMerge.cs:81, 189).
- The same class exists at ItemMerge.cs:234. `RollBack` calls `File.Replace(temp, account.Path, null)`; for error 1176 without a backup name the documentation says "the replaced file no longer exists and the replacement file exists under its original name", and line 243 then deletes that replacement. The backup still exists and the message names it, so the effect is a missing live file with outcome `Stop`.
- The recommended correction (when the live file is missing and the backup exists, move the backup back and return `Stop`) is the smallest one. Apply it at ItemMerge.cs:191-196, in `RollBack`, and in AppSettings.cs:88.

Note 2 (E-F2). The trace is correct: `OriginalStyle` and `OriginalPlacement` are read at discovery and exist only in memory, so a start after a crash records the borderless style as the original. The first remedy in README line 381 does not work. Severity is too high: the effect is cosmetic, no data or system setting is left changed, the second remedy in the same line works, and S-25 is a Recommended rule. The recommended restore record (a new persisted file matched by handle, PID and start time) adds structure the project's KISS and YAGNI rules do not support for this impact. Correction: Low, Doc Drift; fix README line 381 only; list the record as an option for the owner, not as the correction.

Note 3 (E-F3). The contradiction is confirmed. The trigger is exact: an active swap with a recorded anchor, less than 1 s after its start, not timed out, the hook's input count unchanged, and the pointer away from the anchor (SwapScheduler.cs:167-174). Corrections:

- An owner decision on the mechanism is recorded: docs/roadmap.md:235 (2026-12-16, "owner chose this fix"). The report says no decision exists. The open point is narrower: README line 56 is false, and docs/compliance.md has no line for Desk's pointer handling.
- The statement in section 3 that the call "sends no button or key" is true but incomplete. `SetCursorPos` makes Windows deliver a pointer-move message to the window under the restored position, which can be a game client. S-24 says Desk never "synthesises game input". The report should say this and leave the judgement to the owner.
- desk/docs/implementation.md:393 and :416 still say the app never moves the cursor; add them to E-M3.

Note 4 (E-M4). No cost was measured (the report says so), and the recommended change makes the client check for the item merge depend on window discovery. Discovery sees only processes with a visible, unowned window (WindowManager.cs:172); the process check is the guard against writing while a client runs (S-23). The change would weaken a safety check to save an unmeasured cost.

### Unit F

| ID | Reviewer | Verdict | Corrected | Deciding evidence | Correction needed |
| --- | --- | --- | --- | --- | --- |
| F-F1 | Medium, Confirmed | Upheld | unchanged | Core.lua:158, 746-751, 1934-1948; tests/stubs.lua:22-23, 1516-1528; reproduction re-run: passes | Merge with A-F1 (section 2) |
| F-F2 | Medium, Confirmed (stub) | Upheld-with-correction | Medium, Confirmed (stub); the game-frame example is Unable to verify | tests/stubs.lua:1197-1198, 1712-1720; UI source `Simple*APIDocumentation.lua` (64 protected method names, recount matches) | See note 5 |
| F-F3 | Medium, Confirmed | Upheld-with-correction | Medium, Confirmed | tests/blizzard/check.py:671-680, 766-768; docs/code-rules.md:168-172, 187-190 | See note 6 |
| F-F4 | Medium, Confirmed (stub), Strong inference (gate) | Upheld-with-correction | unchanged | tests/stubs.lua:797-802; tests/blizzard/check.py:646-649, 788 | See note 7 |
| F-F5 | Medium, Confirmed | Downgraded | Low, Confirmed | tests/stubs.lua:18-19, 97-118; tests/test_rares.lua:19-21; docs/compliance.md:29-30 | See note 8 |
| F-F6 | Medium, Confirmed (rule), Weak inference (effect) | Downgraded | Low, Undocumented, Confirmed | Chat.lua:304-320; docs/plans/screeninfo/pre-mortem.md:58, 119 (PM-9) | See note 9 |
| F-F7 | Low, Confirmed | Upheld | unchanged | tests/run.py:140; Bindings.xml:23, 47, 50, 53 | None |
| F-F9 | Low, Confirmed | Upheld | unchanged | tests/run.py:169-181, 195-199; tests/blizzard/check.py:235-238; tests/stubs.lua:46-50 | None |
| F-F11 | Low, Confirmed | Upheld | unchanged | docs/code-rules.md:34, 42; no `Own*.lua` in the copy | None |
| F-F12 | Low, Confirmed | Upheld | unchanged | .luacheckrc:16-33, 161 | Five of the 29 names are read by tests (ALL, AddonList, CloseLoot, MountJournal, TRAIN). Removal is still safe because `files["tests"]` ignores the 11x to 14x warnings (.luacheckrc:161). Say so |
| F-F14 | Low, Strong inference | Upheld | unchanged | tools/flight_data.py:155, 181 (`main()` at import) | None |
| F-M1 | no severity | Upheld-with-correction | n/a | tests/stubs.lua:1522 | See section 3 |

F-F8, F-F10 and F-F13 were not re-derived; no concrete doubt arose.

Note 5 (F-F2). The stub model is as described: ten guarded methods, and a frame is protected only through a secure template or `protectUp`. Corrections:

- The example "MinimapCluster:Hide() in combat does not raise" is not evidence of a gap. The UI source does not declare `MinimapCluster` protected (Blizzard_Minimap/Mainline/Minimap.xml:3). Remove it or name a frame the source shows as protected.
- The correction "let the stub guard exactly those" would remove a guard: `SetAttribute` carries no `IsProtectedFunction` flag in SimpleFrameAPIDocumentation.lua, and the stub guards it today. Use the union of the documented list and the current list.
- The call counts are for any receiver (textures and font strings included), so they are upper bounds. The report says "any receiver"; it should also say the counts do not measure exposure.
- A simpler correction exists: extend the literal list at tests/stubs.lua:1712 with the documented names that shipped code calls. A generated table written by `check.py --update` is a second artefact to maintain and is not needed for about fifteen names.
- Supporting evidence from other units that the gap has let defects through: C-F4 and D-F1 are in-combat defects that the suite passes.

Note 6 (F-F3). The skip is real: a used name that is neither documented nor defined in the source is dropped at check.py:677-680 with no output, and `GONE global` covers only names the source defined at the last pin (check.py:766-768). docs/code-rules.md:187-190 is false for these names. Count check (`V3/pins2.py`): 200 of 515 `read_globals` are in neither pin section. Two are the addon's own frame names (HaploBoxPartyFrame, HaploBoxSettings), which gives the reported 198. Corrections:

- The C_ namespaces number 34, not "about 44". Seven of them have no pinned member at all: C_AuctionHouse, C_CurrencyInfo, C_DeathRecap, C_PaperDollInfo, C_PetJournal, C_StringUtil, C_SummonInfo.
- The 166 other names include Lua and library names that no patch check applies to (bit, date, time, strsplit, LibStub, debugstack, debuglocals, geterrorhandler). "About 150 engine functions and global strings" should say so.
- `UnitBuff` and `UnitDebuff` are defined in the checkout under Blizzard_Deprecated/Classic/Deprecated_2_5_5.lua and Deprecated_1_15_8.lua. The report's "nowhere in the loaded files" holds only if the Forever load list excludes those files; state that condition.
- A simpler correction exists: print the unpinnable names in the "check by hand" block the patch check already prints (check.py:771-774). A tracked list file is not needed.

Note 7 (F-F4). The no-op fallback is as described and no stage compares called method names with a list. The recommended correction rests on a wrong premise: tests/blizzard/names.txt holds frame, mixin and template names only (check.py:788; 3,394 + 3,077 + 2,745 = 9,216 lines) and no widget method. Bounding the fallback by names.txt would reject every method. A source that exists: the 160 `method <name>` keys in tests/blizzard/pins.json (the documented methods shipped code calls), plus the stub's own `frameMethods`, plus the short list of undocumented methods from F-F3.

Note 8 (F-F5). The facts are confirmed. Severity is too high for three reasons: the limit for numbers is inherent in Lua 5.1 and no stub can remove it; it is stated at tests/stubs.lua:18, in tests/test_rares.lua:19-21 and in general terms at docs/compliance.md:29-30; and the recommended helper changes only values that pass through unread (the table stand-ins at stubs.lua:97-118 and similar). What remains is the documentation of the limit, which F-M2 already covers.

Note 9 (F-F6). The write is a recorded, analysed decision: docs/plans/screeninfo/pre-mortem.md:58 (PM-9) names the sticky values as the only game values Chat.lua changes, with the owner check recorded at :119. S-4 allows "a field the contract records as needed", so the gap is the missing contract entry and tag, as C-F5 says (Low, Undocumented). "Incorrect" and Medium are not supported; the effect is graded Weak inference by the report itself. The recommendation to teach check.py that an assignment through a `read_globals` table is a touch duplicates luacheck warning 122, which already reported this write before it was suppressed; reject that part. Merge into C-F5.

## 2. Duplicates to merge

| Keep | Merge into it | Shared root cause | Note |
| --- | --- | --- | --- |
| A-F1 | F-F1 | Core.lua:746-751 and 1934-1948 report handler errors only through `debug()` | One change in Core (errors go to `geterrorhandler()`) plus the harness part of F-F1 (stub handler records, run.py fails the test). Keep F-F1's test evidence in the merged entry |
| C-F5 | F-F6 | Chat.lua:304-320 writes `ChatTypeInfo[t].sticky` under an inline ignore, without a contract entry | Keep at Low, Undocumented; cite PM-9 |
| F-F2, F-F4, F-F5 with F-M2 | (group, not one entry) | The stub is a permissive model and its limits are not written down in one place | Three separate code corrections, one documentation block (F-M2) |
| F-F3 | the widget-method sentence of F-F4 | Names without a documentation entry are skipped silently in the patch check | Cross-reference only |
| E-F7 | E-M2 | The per-window style code exists twice (WindowManager.cs:318-333, 453-463) | One correction |
| E-F3, A-F3, B-F4, D-F4 | (group, not one entry) | README and docs/compliance.md trail the code on policy-facing statements | One compliance and README pass can close all four; the findings stay separate |

A-F8 and F-F1 cite the same test (tests/test_protocol.lua:35-53) for different reasons; cross-reference, do not merge.

## 3. Code-health corrections

Unit E:

- E-M4 is rejected (note 4): no demonstrated cost, and the change weakens a safety check.
- "Unsafe or incomplete code, Acceptable": the statement that an unchecked `SetWindowLongPtr` is covered because "the following `Position` call fails for the same cause and rolls back" holds for `Layout` only. `PlaceAccount` (WindowManager.cs:453-463) has no rollback. Limit the sentence to `Layout`.
- "Documentation quality, Needs work": add implementation.md:393 and :416 ("the app never moves it", "The app moves no cursor") to the E-M3 examples.
- "Dead and stale code, Good" and "Stale assumptions, Acceptable": the scope and limits are stated, the hidden-usage channels (JSON settings, command line, WM_COPYDATA, scripts, tests) are named, and the one stale-assumption item is graded as a candidate. No correction.
- Other ratings are evidenced and limited to the files read. Conformance to the analyzers rests on a build that was not run; the report says so.

Unit F:

- "Stale assumptions, Needs work" cites F-F2, F-F4 and F-F5. These are fidelity gaps of a test model, not premises shown false on this client. Move them under "Unsafe or incomplete code" or the testing assessment, and rate "Stale assumptions" on its own evidence or mark it Not assessed.
- "Deprecated or removed APIs, Acceptable": correct the `UnitBuff` and `UnitDebuff` sentence as in note 6.
- F-M1 understates the cost. `fire()` iterates `events[e]` with `pairs` over frame tables (tests/stubs.lua:1522). Table keys hash by address, so the order can differ between two runs of the same Lua build, not only between builds. The item names no rule from the standard; cite S-31 by analogy or mark it engineering judgement.
- F-M3: the first `HookScript` (tests/stubs.lua:602-606) is replaced at load by :1289-1293 before any frame exists, so the dead-code claim holds; no hidden-usage channel applies to a stub table field.
- F-M2, F-M4, F-M5 cite a rule or a stated cost. F-M6 and F-M7 recommend no change; they are observations and should be labelled so.
- F-F12 as a stale-list claim: the tests channel was open (five names are read by tests) and is closed by .luacheckrc:161; add that sentence.

## 4. Missed risks

Found while checking; no new audit was started.

1. Desk, `RollBack` (ItemMerge.cs:234, 243): the documented failure 1176 of a replace without a backup name leaves no live file, and line 243 deletes the replacement. Same class as E-F1; one correction covers both. Medium at most, Weak inference for reaching it.
2. Desk, S-24 wording: `SetCursorPos` causes a pointer-move message to the window under the restored position. Unit E's inventory treats it as outside "game input". This needs one sentence in the report and an owner line in docs/compliance.md. Not a new defect; it changes how E-F3 is framed.
3. Tests, event order (tests/stubs.lua:1522): address-dependent iteration order in `fire()` can make a test that depends on handler order pass or fail by run. Low, Strong inference; no flaky test was observed.
4. Report recommendations that would cause a regression if applied as written: F-F2 ("guard exactly those" drops the `SetAttribute` guard), F-F4 (names.txt has no methods), E-M4 (weaker client check before a file write). These must be corrected before the register is used for fixes.

No Critical or High risk was found in either unit's scope.

## 5. Overall verdict

| Report | Verdict | Corrections required before use |
| --- | --- | --- |
| unit-E.md | Accept-with-caveats | E-F1: cite the Win32 page, correct the reproduction, grade reachability Weak inference, add ItemMerge.cs:234. E-F2: Low; README fix only as the correction. E-F3: cite docs/roadmap.md:235, add the pointer-move sentence for S-24. E-F9: mark as an owner question with the recorded choice. E-M4: remove. Counts become Medium 2, Low 7 |
| unit-F.md | Needs-correction | F-F4: replace the names.txt correction. F-F2: remove the MinimapCluster example, keep `SetAttribute`, prefer the literal list. F-F3: correct the namespace count and the `UnitBuff` sentence, prefer the printed list. F-F5: Low. F-F6: Low, Undocumented, merged into C-F5, drop the check.py extension. F-F1: merge with A-F1. Code-health table: move the stub gaps out of "Stale assumptions"; correct F-M1. Counts become Medium 4 (F-F1 to F-F4), Low 10 before merging |

The facts in both reports held at the cited lines in every case checked. The corrections concern severity, three recommendations that do not work as written, two missed recorded decisions (docs/roadmap.md:235, pre-mortem PM-9) and counts.
