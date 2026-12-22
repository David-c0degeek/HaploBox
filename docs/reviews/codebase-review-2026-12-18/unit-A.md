# Unit A: addon core and shared kits

Reviewed revision: `9eac7ef`, read from the frozen copy. Line numbers are those of the copy. Standard entries (S-n) are from 00-profile-and-standard.md.

## 1. Scope and method

Files read in full: Core.lua (2,184 lines), Team.lua (422), Profiles.lua (936), ProfileShare.lua (448), Errors.lua (388), Style.lua (389), Widgets.lua (766), Unlock.lua (774), Options.lua (1,365), Whispers.lua (198), Alerts.lua (111), Bindings.xml (55), HaploBox.toc (111); docs/code-rules.md, docs/compliance.md, docs/code-review-2026-12-04.md; tests/run.py, tests/helpers.lua.

Files sampled: README.md (sections on unlock mode, follower alerts, whispers, look, profiles, modules, quick start, commands, key bindings, under the hood); tests/test_protocol.lua (first 60 lines and all test names); test names of test_core_review, test_saved_fixtures, test_cold_load, test_dependencies; test counts of the other test files in scope; tests/stubs.lua (grep for the helpers used); cleanup audits (grep only); the game UI source (grep and excerpts named below).

Method: each suspected defect was traced through its call sites, checked against existing safeguards and tests, then reproduced in a scratch harness where possible. The harness copies the loader of tests/run.py (`fresh()`: stubs.lua, the TOC files, helpers.lua, lupa Lua 5.1) and reads the frozen copy only.

Commands run (all read-only against the copy; scratch files under `<scratch>/A/`):

| # | Command | Result |
| --- | --- | --- |
| 1 | `python run_scratch.py t_core.lua` | T1, T3, T4, T5, T6a, T7, T7b reproduced (details in the findings) |
| 2 | `python run_scratch.py t_saved.lua`, `t_saved2.lua` | T6b, T6d, T6e: results in A-F7 and A-F1 |
| 3 | `python run_scratch.py t_more.lua` | T8 (silent assert at ADDON_LOADED), T9 (SeenIds compare error), T10 (Reset keeps part switches) |
| 4 | `python run_scratch.py t_items.lua` | 322 scalar settings: every default passes `HB.CheckOption`; no slider item lacks `step` |
| 5 | `python probe_load.py` | 99 TOC Lua files loaded in TOC order with a logging `__index` on `HaploBox`: 0 reads of a missing `HB.*` field at file load (probe self-test: a deliberate read is logged) |
| 6 | `python dbkeys.py` | Every literal `HB.db.<key>` in shipped files is a declared default or an account key |
| 7 | `python exports.py` | `HB.*`, `P.*`, `S.*`, `UI.*`, `U.*` definitions in scope without a reference in another shipped file: `U.EndDrag` only (`HB.ToggleView` is used by Bindings.xml) |
| 8 | `grep` over the copy (RegisterComm, UISpecialFrames, combatFrozen, placePending, showPending, EndDrag, plan labels, TODO) | cited per finding |
| 9 | `grep`/`sed` over D:/repos/HaploBox-refs/clones/wow-ui-source-forever | cited per finding |
| 10 | `git -C D:/repos/HaploBox-dev log --oneline -S"combatFrozen = true"` | 3ca72a5 "Retire HaploBox's own windows", a0fe491 (history only; the working tree was not read) |

Not run: the whole test suite, luacheck (its configuration is an executable file of the repository), anything in the game.

## 2. Architecture notes

- **State ownership.** Core.lua owns the `HaploBox` table, the three saved roots (`HaploBoxDB`, `HaploBoxTeam`, `HaploBoxCharDB`, Core.lua:1429-1434), the send queue (304-412), the per-kind trust table `POLICY` (1601-1608), the module registry (1623-1799), the settings gate `HB.CheckOption`/`HB.SetOption` (1981-2041) and the event dispatcher (1934-1951). Team.lua owns the team list and offers. Profiles.lua owns `HB.db` (the active profile, a proxy that redirects account keys to `HaploBoxDB`, 56-65) and `HB.layout`.
- **Interfaces.** Modules receive events, comm kinds, slash words and callbacks only through `Module:Register*`; registrations are staged and applied only when `OnEnable` returns without error (1658-1660, 1783-1799). A comm kind must exist in `POLICY` and can have one owner (1691-1697).
- **Data flow.** `CHAT_MSG_ADDON` -> secret and own-sender checks (1820-1821) -> `accepted(kind, channel, sender)` (1801-1809) -> module handler or the core's M/R/F/T/S handlers. Outgoing: `enqueue` with an optional key (coalescing) and an optional send-time `check` (399-412, 361).
- **Verified design properties.** (a) Account-wide data never lands in a profile: command 6. (b) The TOC order satisfies every file-load dependency: command 5. (c) `UISpecialFrames` inserts (Widgets.lua:155, 573; Unlock.lua:137, 686; Options.lua:1124, 1339) do not taint Esc handling on this client: the game reads the list through `securecall("CloseSpecialWindows")` (UIParentPanelManager.lua:1168). (d) A refused addon send (`AddOnMessageLockdown` = 11, `TargetOffline` = 12, ChatConstantsDocumentation.lua:147-167) falls to "fail" and is dropped with its failure callback (Core.lua:313-321), which matches the recorded design rule (docs/design-notes.md:449). (e) Values that are secret during chat lockdown (`CHAT_MSG_WHISPER`, `CHAT_MSG_SYSTEM`, ChatInfoDocumentation.lua:2454, 2594) are checked before use (Whispers.lua:70, 77, 95, 181; Alerts.lua:85; Core.lua:1820).
- **Risks.** The dispatcher hides handler errors (A-F1). Core.lua carries about twelve unrelated concerns (A-M5). The protocol's written table has drifted from the code that enforces it (A-M1).

## 3. Capability traceability

| Capability (source) | Classification | Status | Wired-usage evidence |
| --- | --- | --- | --- |
| Team only from the stored leader, else Accept (README:351, 506) | documented-current | Implemented | Team.lua:293-337, 350-358; tests/test_protocol.lua:5-33 |
| New members confirmed by name, tied to the group shown (README:354; compliance "Trusted roster") | documented-current | Implemented | Team.lua:92-143 |
| Team list from settings: party channel only in a team-only party, else whispers (README:356) | documented-current | Implemented | Team.lua:245-289; send-time checks 271, 285 |
| Per-kind sender gate; whisper-only kinds dropped on group channels (README:223, 506) | documented-current | Implemented | Core.lua:1601-1608, 1801-1809; test_protocol.lua:101, 294 |
| Stats privacy in mixed groups (compliance "Privacy in mixed groups") | documented-current | Implemented | Core.lua:1146-1174; test_protocol.lua:320-398 |
| Send queue under the game's limit (README:505) | documented-current | Implemented; see A-F5 | Core.lua:297-377 |
| Follower-stopped alert, cast errors, bags, ammo, level-up (README:200-204) | documented-current | Implemented | Alerts.lua:49-111; Core.lua:1842-1845 |
| Whisper forwarding and reply relay, private (README:208-223) | documented-current | Implemented; see A-F2 | Whispers.lua:69-130, 185-198 |
| Profiles per role, views, never switched in combat (README:258-272) | documented-current | Implemented | Profiles.lua:82-93, 213-239, 252-268 |
| Profile export/import: only known, checked settings (README:270) | documented-current | Implemented | Profiles.lua:543-560, 781-819, 845-855 |
| Send profiles/layouts with popup, Accept, undo (README:269) | documented-current | Implemented; see A-F4 | ProfileShare.lua:151-181, 299-355, 370-434 |
| A part that is off registers nothing (README:276, 512; S-5) | documented-current | Implemented for the modules in scope | Whispers.lua:185-198; Alerts.lua:106-111; Errors.lua:339-388; ProfileShare.lua:445-448; no registration at file load in these files |
| Error catcher keeps every Lua error of the session (README:322) | documented-current | Partial: see A-F1 | Errors.lua:372-387 |
| Error reports to the leader: kind, addon folder, file:line only (compliance "Error reports") | documented-current | Implemented | Errors.lua:124-154, 351; Core.lua:446-481 |
| Unlock mode: move, snap, undo, closes in combat (README:93) | documented-current | Implemented | Unlock.lua:710-773 |
| "Reset" resets part switches; a profile holds the part switches (Options.lua:676, 761) | documented-current (UI text) | Doc drift: see A-F6 | Profiles.lua:19-24, 593-611 |
| Key bindings (README:430-451) | documented-current | Implemented; nested calls not checked by the bindings stage (section 6) | Bindings.xml:4-54; Core.lua:1955-1973 |

## 4. Findings register

Counts: Critical 0, High 0, Medium 3, Low 5.

### A-F1 · Medium · Partial · Reliability
- **Location:** Core.lua:746-751 (`notify`), 1934-1948 (event dispatcher); contrast Core.lua:1863-1876 (`runAfterCombat` hands errors to `geterrorhandler()`), 1795 (module start failure is printed).
- **Expected:** a Lua error in HaploBox's own handlers is visible to the player or to the error handler (README:322 "keeps every Lua error ... of each session"; the owner rule against swallowed errors).
- **Actual:** every core handler, module event handler, claim, callback and comm handler runs under `pcall`; the error goes to `debug()`, which prints only when the `debug` setting is on (Core.lua:158; default off, Core.lua:57). The game's error handler, and so the Error catcher part, never sees it.
- **Failing condition:** any error in an event path with `debug` off. This includes the whole `ADDON_LOADED` sequence (Core.lua:1427-1443): a failure in `Profiles.Start`, `Style.Apply` or `HB.CreateOptions` leaves the addon partly started with no message. The `assert`s that guard module declarations (Options.lua:137, 140) are silent in the game for that reason.
- **Safeguards checked:** `enableModules` prints an `OnEnable` failure (1795); `runAfterCombat` forwards (1871-1872); Profiles `settle` prints (Profiles.lua:134-135). None covers the dispatcher.
- **Evidence / reproduction:** T3: a module event handler and a callback that raise; error handler saw `nil`, 0 chat lines; with `debug` on, one grey chat line. T8: a module naming an unknown settings section; `ADDON_LOADED` returns normally, error handler saw `nil`, 0 chat lines, `HaploBoxOptions` not created; the same call made directly raises "module zzbad: no settings section nosuchsection". T6d: `HaploBoxDB` not a table; `HB.db` stays nil, no module starts, 0 chat lines.
- **Root cause:** the dispatcher isolates handlers (needed) but reports through the debug channel. Shared with A-M4.
- **Confidence:** Confirmed (harness).
- **Impact:** defects in event paths are invisible in normal play and in the project's own error window; a failed start looks like a working addon with missing parts.
- **Correction:** keep the `pcall` isolation, and report through the one path `runAfterCombat` already uses (`geterrorhandler()`, falling back to `print_`).
- **Effort:** S. **Regression risk:** errors hidden today become visible (the game's error window if `scriptErrors` is on); Errors.lua already guards re-entry (`busy`, `forwarding`).

### A-F2 · Medium · Partial · Security and trust boundaries (privacy)
- **Location:** Whispers.lua:72, 93-99; contrast Core.lua:446-451 (`leaderToTell`) and 464 (send-time check).
- **Expected (S-8):** data leaves a client only to an accepted team member who is in the group, checked again when a queued message goes out. The Error reports path does this ("both ends on the team roster", docs/compliance.md).
- **Actual:** a whisper from outside the team is forwarded when the toon is in any group, has a stored leader and is not that leader. Not checked: that the leader is in the group, that this toon is in the team, and nothing is rechecked at send time (`HB.SendText` is called without `opts.check`).
- **Failing condition:** the stored leader is not in the current group (a pickup group without the leader, a stale leader name), or the toon is not on the team list.
- **Safeguards checked:** a leader change drops queued whispers to the old leader (Core.lua:723-729); the receiver shows a forward only when it leads and the sender is on its team list (Whispers.lua:103; `POLICY.W`). These limit display, not what leaves the client. docs/compliance.md's row for whisper forwarding does not state an in-group condition, so the intent is partly open.
- **Evidence / reproduction:** T7 (Elya in a party with Mallory only, stored leader Haplo absent): `WHISPER -> Haplo: W||Bob|1|1|secret text`. T7b (Zed, not on the team list): the same send.
- **Confidence:** Confirmed for the behaviour; Strong inference for the impact (needs a stale or foreign stored leader).
- **Impact:** a third party's whisper text and name go to a character that may not be part of the current team session.
- **Correction:** take the target from the existing `leaderToTell` rule (export it or use `HB.LeaderQueue`) and pass the same rule as `opts.check` to `HB.SendText`; or record in docs/compliance.md that forwarding to an absent leader is intended.
- **Effort:** S. **Regression risk:** forwarding stops while the leader is outside the group; tests in test_protocol.lua:135-260 use a leader in the party and should hold.

### A-F3 · Medium · Doc Drift · Documentation (policy)
- **Location:** README.md:351 ("one click if you mirror clicks to all windows"), README.md:432 ("If you send key presses to all characters at once, one press sets up the whole team").
- **Expected (S-6; docs/compliance.md "Ground rules"):** no input broadcasting or key forwarding; the policy cited there forbids mirroring input across accounts.
- **Actual:** the README presents mirrored clicks and broadcast key presses as a way to use the Accept popup and the key bindings.
- **Safeguards checked:** neither the addon nor the bindings send input (Bindings.xml:4-54 call local functions only). The gap is in the text.
- **Confidence:** Confirmed (text). Whether the owner wants the sentences is an Open question.
- **Impact:** the documentation recommends a practice the project's own compliance record excludes.
- **Correction:** remove both remarks. **Effort:** S. **Regression risk:** none. Cross-unit: the README belongs to the documentation review.

### A-F4 · Low · Incorrect · Functional correctness
- **Location:** Widgets.lua:563-571 (`OnHide` of the question frame), 654-656 (`answer`); ProfileShare.lua:336-344 (`dismiss` drops the offer).
- **Expected:** a question ends by an answer or by Esc; a question that is still on screen can be answered.
- **Actual:** `OnHide` treats every hide as Esc. A frame's `OnHide` also runs when its parent hides; the frame's own shown flag stays set. The question is then recorded as dismissed (`asking = nil`, `dismiss` called), and when the parent shows again the popup is visible with its old text and both buttons do nothing (`answer` returns when `asking` is nil) until Esc or the next question.
- **Failing condition:** `UIParent` is hidden while a question shows: the game does this for movies (MovieFrame.lua:62 `UIParent:Hide()`).
- **Safeguards checked:** `quiet` covers only the kit's own `Hide` (584-588). The team offer survives (`/hb accept` still works, Team.lua:350); a profile or layout offer is discarded (`dismiss = gone`).
- **Evidence / reproduction:** T5 runs the `OnHide` script without hiding the frame (what a parent hide does): `dismissed=1 asking=nil frame IsShown=true`; a click on Accept afterwards: `accepted=0`, frame still shown. The stubs do not model parent visibility.
- **Confidence:** Strong inference (engine behaviour for parent hides is not shown by the UI source).
- **Impact:** a shared-profile offer lost without a message; a dead popup.
- **Correction:** in `OnHide`, act as Esc only when `self:IsShown()` is false; otherwise leave `asking` as it is. **Effort:** S. **Regression risk:** the unlock banner uses the same pattern on purpose (Unlock.lua:687) and is not affected.

### A-F5 · Low · Incorrect · Reliability
- **Location:** Core.lua:369-376 (`drainQueue` calls `e.onFail()` / `e.onOk()` unprotected); contrast 394-396 (`dropQueued` uses `pcall`).
- **Expected:** one failing callback does not hold the queue.
- **Actual:** an error in a callback leaves `drainQueue` before `scheduleDrain()` (376). Messages still queued are sent only when something else is enqueued.
- **Evidence / reproduction:** T4: 12 whispers, the ninth with a raising `onOk`; 8 sent at once, 9 after 60 s and after 120 s, all 13 after one more enqueue.
- **Safeguards checked:** stats, focus and follow traffic normally triggers a new drain within seconds, which bounds the delay; idle toons have no such traffic.
- **Confidence:** Confirmed (harness). **Impact:** delayed team messages after a callback error (callbacks in scope redraw settings views, Team.lua:260-269).
- **Correction:** call both callbacks through the reporting helper of A-F1. **Effort:** S. **Regression risk:** low.

### A-F6 · Low · Doc Drift · User experience
- **Location:** Options.lua:676 (Reset tooltip: "Settings, sounds and part switches back to the defaults"), Options.lua:761 ("A profile holds every HaploBox setting, the sounds and the part switches"); comments Profiles.lua:278-280, 687.
- **Actual:** part switches are an account key (Profiles.lua:19-24) and are neither stored in a profile, exported nor reset; README.md:260 and 272 say so correctly.
- **Evidence / reproduction:** T10: after `P.Reset()` the Whispers switch stays off while `autoAcceptInvite` returns to its default; the export string holds no `modules` entry.
- **Confidence:** Confirmed. **Impact:** the settings window promises a reset it does not perform; the same note lists the truth two sentences later.
- **Correction:** correct the two UI texts and the two comments. **Effort:** S. **Regression risk:** test_options_window may pin the text.

### A-F7 · Low · Missing · Reliability (saved data, S-9)
- **Location:** Core.lua:1429-1434 (roots created only when nil), Core.lua:615, 625 (`ipairs(HaploBoxTeam.order or {})`), 695-702 (`classCache`), 1361-1363 (`SeenIds.old`), Profiles.lua:172-186 (`P.Start` fills missing defaults but keeps a saved value of the wrong type).
- **Expected (S-9, Recommended):** saved data is validated at load.
- **Actual / evidence:** T6a `HaploBoxTeam.order = "x"`: "bad argument #1 to 'ipairs'" on every team check; T6b `classCache = 7`: `HB.ClassOf` raises; T6d `HaploBoxDB = "broken"`: no start, no message; T6c saved `ammoLow = {}` and `autoAcceptInvite = "no"` are kept as they are; T9 a non-number in `profileShareNewest`: "attempt to compare number with string". Imports and received profiles are validated (`P.Clean`, Profiles.lua:543-560); the toon's own saved tables are not.
- **Failing condition:** a hand-edited or otherwise damaged saved file. HaploBox Desk writes only `HaploBoxItems`, so no shipped path produces these values.
- **Confidence:** Confirmed (harness). **Impact:** errors on every event, silent because of A-F1.
- **Correction:** type-check the three roots and `HaploBoxTeam.order/roles/leader` at `ADDON_LOADED`; run the active profile through the existing `P.Clean` rules for scalar settings. **Effort:** S-M. **Regression risk:** tests/test_saved_fixtures.lua must still show nothing lost.

### A-F8 · Low · Incorrect · Testing
- **Location:** tests/test_protocol.lua:35-51 ("M| is rejected when malformed, by whisper, or from outside the group").
- **Actual:** the whispered team from the stored leader in the group is applied (by design: M is a whisper kind for mixed groups, Core.lua:1607). The test compares only the length of the team list, which is 3 before and after.
- **Evidence:** T1: `IsTeamName(Zed) after whisper M = true, order size 3`.
- **Confidence:** Confirmed. **Impact:** the test name states a rule the code does not have, and the assertion cannot detect a wrongly applied team of the same size.
- **Correction:** drop the whisper line or assert on names. **Effort:** S.

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Negative evidence and limits |
| --- | --- | --- | --- | --- |
| Stack idioms and best practice | Good | 13 files read; Lua 5.1 constructs, secret handling, combat guards | Secret checks precede compares at every boundary read (Core.lua:68-112, 1820; Errors.lua:32-37, 135); protected work is deferred (Profiles.lua:227-231, 473-477; Unlock.lua:712, 766-773; Style.lua:374-386) | luacheck not run; taint cannot be shown offline |
| Dead and stale code | Needs work | grep for writers and readers of every flag in Unlock.lua; export scan (command 7) | A-M2 | Export scan is regex based; string dispatch checked for slash words and bindings only |
| Stale assumptions | Acceptable | Core.lua send path and sound fallbacks against the API docs | A-M6 (candidate) | code-rules allows client API fallbacks; SOUNDKIT names not compared one by one |
| Duplication (DRY) | Acceptable | Helper table in code-rules.md against the 13 files | A-M7 | Only literal repeats were searched |
| Parallel paths | Acceptable | Error reporting, combat deferral, validation paths | A-M4; two sound validators (A-M7) | Profiles' own `waiting` state next to `HB.AfterCombat` was accepted in the 2026-12-04 review (D6) |
| Over-engineering | Good | Registry, queue, assembler, question queue read against their callers | Each mechanism has more than one caller in shipped files (`HB.NewAssembler`: Whispers, ProfileShare, others; `HB.LeaderQueue`: Errors and others) | Callers outside the unit were counted by grep, not read |
| Under-structure | Needs work | Core.lua section map | A-M5 | Team.lua, Profiles.lua, ProfileShare.lua, Errors.lua, Unlock.lua, Whispers.lua, Alerts.lua are each one concern |
| Unsafe or incomplete code | Needs work | TODO/FIXME grep (none in scope); swallowed errors; unvalidated input | A-F1, A-F5, A-F7; no TODO markers | Comm input in scope is range-checked (Core.lua:1123-1138; ProfileShare.lua:357-364; Errors.lua:147-150; Team.lua:293-309) |
| Deprecated and removed APIs | Good | Game calls in scope against the 1.60.1 UI source | `GetCallstackHeight`/`GetErrorCallstackHeight`/`debuglocals` used as Blizzard_ScriptErrors.lua:53-60 does; `EventRegistry` "SetItemRef" is triggered at ItemRefHandlersShared.lua:281; `ChatFrameUtil.OpenChat` exists (ChatFrameUtil.lua:448); `CHAT_MSG_ADDON` payload order matches (ChatInfoDocumentation.lua:803-816) | `UnitSetRole` and `C_ChatInfo.SendChatMessage` carry `HasRestrictions = true`; what the restriction is cannot be read from the source (Unable to verify) |
| Modularity and coupling | Acceptable | Dependency direction at load and at call time | Command 5: no load-time forward reference; modules reach the core only through `Module:Register*` and `HB.*` helpers | Widgets.lua calls `HB.Unlock` (709-727) while Unlock.lua builds on Widgets: a two-way call-time dependency between the kits |
| Folder layout and domains | Not assessed | Outside this unit's question | | The flat layout is a recorded decision (profile, "Considered and rejected") |
| Naming | Good | Exports and locals in 13 files | PascalCase exports, camelCase locals throughout; kit tables `S`, `UI`, `U`, `P` used consistently | `HB.print`, `HB.debug`, `HB.secret`, `HB.formatToPattern` are lower-case exports (Style only) |
| Comments and docstrings | Needs work | Every comment block in the 13 files | A-M1, A-M3; one dated history note (Profiles.lua:370) | Most comments state constraints and reasons |
| Documentation quality | Acceptable | README sections listed in section 1 against the code | A-F3, A-F6; the rest of the sampled claims hold (section 3) | README read in part only |
| Consistency | Acceptable | Error handling, registration order, validation | A-M4, A-M8 | |
| Generated-code smells | Acceptable | Wrappers, redundant guards, restating comments | `HB.SettingsDeferred` only wraps `InCombatLockdown` (Core.lua:2052); existence guards for APIs the one target has (A-M6) | No placeholder text or forwarding-only layers found |

### Maintainability findings (benefit against effort)

**A-M1 · Comments and docstrings · Medium · Doc Drift · Confirmed**
- Location: Core.lua:1565-1600 against 1601-1608.
- Observation: the protocol table says it lists every kind, sender and accepted origin. `POLICY` holds 34 kinds; the table lacks A, Er, Np, Es, Ea, Ek, Eh, El and Sm. The sentence on whisper kinds names 18 of the 23 in `WHISPER_KINDS` and 12 of the 17 in `WHISPER_ONLY`. The S row lacks the `portals` field (810-811).
- Rule: S-16; S-6 (the table is the trace from a message kind to its owner decision). `Sm` (leader to group, switches streamer mode on followers, Streamer.lua:125-133) is a leader-triggered kind and docs/compliance.md has no row for it.
- Cost: a reviewer who trusts the table misses nine live kinds when checking who may send what.
- Suggested change: complete the table, or replace it by one line per kind beside each `POLICY` entry. Effort S. Benefit: one place to audit the protocol. Regression risk: none.

**A-M2 · Dead and stale code · Low · Unwired · Confirmed**
- Location: Unlock.lua:43-48, 89, 96, 130-133 (`combatFrozen`, `placePending`, `showPending`), Unlock.lua:143-155 (`U.EndDrag`), docs/code-rules.md:107.
- Observation: nothing sets `combatFrozen` and nothing reads `placePending` or `showPending` (grep over the whole copy); `U.EndDrag` has no caller outside Unlock.lua:100, though its comment and the code-rules row describe a caller that ends a drag before combat. The setter went with commit 3ca72a5.
- Rule: S-14 (no old paths), S-12 (export without an outside caller).
- Channels checked: callers by grep in all shipped files and XML, string use, tests, docs. No dynamic access to these names exists.
- Cost: three branches and an export that read as live combat handling.
- Suggested change: remove the three flags and their branches, make `EndDrag` local, drop the code-rules row. Effort S. Regression risk: test_unlock.lua may reference the flags (not found by grep).

**A-M3 · Comments and docstrings · Low · Doc Drift · Confirmed**
- Location: Core.lua:894-896 (the ammo comment; `ammoCount` is at 1062), Core.lua:757 (a cast-bar remark in the callback list), Profiles.lua:582 (describes `replace`, placed above `P.Hold`), Style.lua:141-144 (describes `S.Thick`, placed above `S.Unsnapped`), Widgets.lua:383-384 (describes `UI.ScrollArea`, placed above `UI.TextLines`), Widgets.lua:577-583 (describes `UI.Ask`'s argument, placed above `hideQuietly`).
- Rule: S-16. Cost: six doc comments document the wrong neighbour; the argument contract of `UI.Ask` is 44 lines from the function.
- Suggested change: move each to its function. Effort S. Regression risk: none.

**A-M4 · Consistency / Parallel paths · Medium · Parallel · Confirmed**
- Location: Core.lua:749, 1938-1946 (`debug`), 1795 (`print_`), 1871-1872 (`geterrorhandler`), 395 (`pcall`, result dropped), 371-373 (unprotected); Profiles.lua:134-135 (`HB.print`), 585-591 (rethrow); Widgets.lua:567-570 (rethrow).
- Observation: seven sites isolate a callback, with five different ways to report its error.
- Rule: engineering judgement; the owner rule on swallowed errors. Cost: A-F1 and A-F5 are instances; each new callback site must pick a style.
- Suggested change: one local helper in Core.lua (`pcall`, then `geterrorhandler()`), used by the dispatcher, `notify`, the queue and `runAfterCombat`. Effort S. Regression risk: as A-F1.

**A-M5 · Under-structure · Low · n/a (convention) · Strong inference**
- Location: Core.lua, sections at 67 (helpers), 292 (send queue), 513 (group trust), 600 (team sync), 732 (events, follow, focus), 800-1226 (stats, bag space, money text, item info cache, spell and CVar readers, ammo, portals), 1227 (text pieces, assembler), 1411 (defaults, load), 1564 (protocol), 1617 (modules), 1848 (after combat), 1953 (bindings), 1975 (settings), 2067 (slash).
- Observation: the stats section is interleaved with the item-info cache and unrelated readers; `myStats` (1086) depends on locals declared at 818, 876, 1062 across those blocks.
- Rule: engineering judgement. Cost: the misplaced ammo comment (A-M3) is a result; a change to the stats message crosses 400 lines of unrelated helpers.
- Suggested change: move the item-info cache and the game readers (`HB.ItemInfo`..`HB.CVarBool`, about 150 lines) into their own file after Core.lua; nothing else. Effort M. Regression risk: load order of the new file; TOC and .luacheckrc entries.

**A-M7 · Duplication · Low · Parallel · Confirmed**
- Location: Core.lua:1538 and Options.lua:347 repeat the party/raid token pattern of `HB.IsGroupUnit` (Core.lua:679-681, listed in code-rules as the UNIT_NAME_UPDATE filter); Core.lua:611-627 repeats the team-order loop in `isTeamName` and `HB.InTeamOrder`; sound values are checked by `HB.SetSound` (Core.lua:2054-2065, any text) and by `sound()` (Profiles.lua:528-535, no "|", at most 100 characters).
- Rule: S-13. Cost: a sound typed with a "|" or longer than 100 characters is saved and played but changes or vanishes in an export or a copied profile.
- Suggested change: `HB.SetSound` uses the Profiles check; `isTeamName` calls `HB.InTeamOrder`; the two filters call `HB.IsGroupUnit` with the player excluded. Effort S. Regression risk: low.

**A-M8 · Consistency · Low · n/a (convention) · Confirmed**
- Location: Errors.lua:355-356, 366 before 367-368.
- Observation: the window, the counter and an `EventRegistry` callback are made before `RegisterComm` and `RegisterSlash`, which can raise. The module rule (Core.lua:1781-1782; README:512) is registrations first, frames and hooks last.
- Cost: if a registration assert fails, frames and the chat-link callback stay while the module counts as not started.
- Suggested change: move the two registrations above `build()`. Effort S.

**A-M6 · Stale assumptions · Low · Overbuilt · Weak inference (candidate)**
- Premise: `SendAddonMessage` may return nothing or a boolean on "older clients", and `Enum.SendAddonMessageResult` or SOUNDKIT names may be missing (Core.lua:62-65, 297-303, 312-318).
- Current range: WoW Forever, Interface 16001 only (HaploBox.toc:1; code-rules "No compatibility code before the first stable release").
- Proof for the send path: the function returns a non-nilable `SendAddonMessageResult` (ChatInfoDocumentation.lua:529-532; enum at ChatConstantsDocumentation.lua:147-167). Not shown for the SOUNDKIT names.
- Cost: a nil return is counted as sent and runs `onOk`.
- Suggested change: none until the owner confirms that client API fallbacks for a single target are unwanted; then drop the nil/boolean branches. Effort S.

The changes that would pay off most: A-M4 with A-F1 (one error path), A-M1 (protocol table), A-M2 (retired window flags).

## 6. Testing assessment

What the tests exercise (by name and count): test_protocol (31: team trust, per-kind gate, whisper forwarding and relay, stats routing), test_core_review (27), test_profiles (30), test_profileshare (40), test_modules (25), test_errors (38), test_unlock (26), test_widgets (15), test_options_window (16), test_style (13), test_assembler (10), test_settings (9), test_setting_items (3), test_dependencies (3), test_saved_fixtures (2), test_cold_load (1), plus test_teamlist (10), test_layouts (15), test_group_helpers (10), test_readers (9). Every test runs in a fresh Lua 5.1 state with the files loaded in TOC order.

What they cannot catch:
- Errors inside event handlers: `fire` goes through the dispatcher's `pcall`, so a handler that raises still passes unless the test asserts on its effect (A-F1). test_dependencies "runs without errors" has the same blind spot for event-time errors.
- Engine behaviour: parent visibility and `OnHide` (A-F4), taint, restricted functions, send lockdown.
- Damaged saved data: the fixtures are well-formed owner files (A-F7).
- The bindings stage of tests/run.py checks `HaploBox.<name>(` only (run.py:140); bindings that call `HaploBox.Unlock.Toggle()`, `HaploBox.GuideArrow.Toggle()`, `HaploBox.Streamer.Toggle()` and `HaploBox.Streamer.ToggleTeam()` (Bindings.xml:23, 47, 50, 53) are compiled but their targets are not checked to exist. All four exist at this revision (Unlock.lua:751, GuideArrow.lua:585, Streamer.lua:112, 120).

Missing test per finding:

| Finding | Test that would have caught it |
| --- | --- |
| A-F1 | A harness rule: `fire` fails the test when a handler raised (install an error handler in stubs and assert it stayed unused) |
| A-F2 | "no forward while the stored leader is outside the group" and "none from a toon outside the team" |
| A-F4 | A stub that runs `OnHide` on children when a parent hides, and a question shown across it |
| A-F5 | A queued send whose callback raises, followed by a count of what was sent |
| A-F6 | Reset followed by an assertion on a part switch, or a text check against the account-key list |
| A-F7 | Fixture variants with wrong-typed roots and fields |
| A-F8 | The existing test with name-based assertions |

## 7. Coverage ledger

| Component / path | Examined how | Evidence collected | Not examined, and why |
| --- | --- | --- | --- |
| Core.lua | Read in full; send queue, protocol gate, registry, stats, settings traced; executed in harness | A-F1, A-F5, A-F7, A-M1, A-M4, A-M5, A-M6, A-M7 | In-game throttling and taint |
| Team.lua | Read in full; offer, accept, send paths traced | No finding; safeguards cited in sections 2-3 | |
| Profiles.lua | Read in full; switch, layout, import/export traced; executed | A-F6, A-F7, A-M3 | Screen-fit arithmetic not re-derived |
| ProfileShare.lua | Read in full; send, receive, accept, undo traced | A-F4 (consumer); otherwise in good shape | |
| Errors.lua | Read in full; what leaves the client traced; API use checked against the UI source | A-M8; otherwise in good shape | |
| Style.lua | Read in full | A-M3; otherwise in good shape | Pixel maths not verified in the game |
| Widgets.lua | Read in full; question queue traced; executed | A-F4, A-M3 | |
| Unlock.lua | Read in full; combat guards traced | A-M2; otherwise in good shape | |
| Options.lua | Read in full | A-F6; otherwise in good shape | Layout of controls not judged |
| Whispers.lua | Read in full; executed | A-F2 | |
| Alerts.lua | Read in full | In good shape | |
| Bindings.xml | Read in full; each target looked up | Section 6 | |
| HaploBox.toc | Read in full; load order probed (command 5) | No load-order defect | |
| Tests in scope | Sampled (names, counts, test_protocol.lua:1-60, helpers.lua) | A-F8, section 6 | Bodies of most tests not read; the suite was not run |
| README.md, docs | Sampled as listed in section 1 | A-F3, section 3 | docs/roadmap.md, design-notes.md not read beyond grep hits |
| Code-health checks | All 16 worked on the 13 shipped files; "Folder layout" not assessed | Section 5 | luacheck not run |
