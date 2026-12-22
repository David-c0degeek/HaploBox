# Codebase review, 2026-12-18

Full audit of the HaploBox addon (Lua) and HaploBox Desk (C#) at commit `9eac7ef` on branch `all-in-one`, with the test and tooling layer and the documentation. Audit mode: read-only; the files in this folder are the only writes. The uncommitted work in the tree at review time (Holidays.lua and edits to QuestPins.lua, QuestTargets.lua, HaploBox.toc, .luacheckrc, tests/stubs.lua) was not reviewed.

Depth: full. Nothing was checked in the game: drawing, taint, protected-action enforcement and server behaviour are outside what this audit confirms.

Detail lives in the unit reports beside this file:

| File | Content |
| --- | --- |
| [00-profile-and-standard.md](codebase-review-2026-12-18/00-profile-and-standard.md) | Technology profile, research dossier, project standard S-1 to S-31 |
| [unit-A.md](codebase-review-2026-12-18/unit-A.md) | Addon core and shared kits |
| [unit-B.md](codebase-review-2026-12-18/unit-B.md) | Addon frames, bars and combat |
| [unit-C.md](codebase-review-2026-12-18/unit-C.md) | Addon inventory, screen info, skins, training |
| [unit-D.md](codebase-review-2026-12-18/unit-D.md) | Addon questing, guides and world |
| [unit-E.md](codebase-review-2026-12-18/unit-E.md) | HaploBox Desk |
| [unit-F.md](codebase-review-2026-12-18/unit-F.md) | Tests, tooling and documentation |
| verifier-1.md, verifier-2.md, verifier-3.md | Independent verifier pass over units A+B, C+D, E+F |

Where a unit report and this file disagree on a severity or a status, this file holds the verified value.

## 1. Verdict

The codebase is sound. No Critical and no High finding survived verification: 11 Medium and 39 Low defects, and 23 maintainability items. The trust boundaries hold where they matter most: every comm handler checks its sender against the team and the group, destructive actions (delete, sell, trade fill, abandon) re-check at run time, Desk sends no input to a game client, and Desk's write to the SavedVariables file is staged, verified and backed up. All project checks pass on this revision.

The weaknesses cluster in four places:

1. **Errors in event paths are invisible** (F-1). The dispatcher catches every handler error and reports it only when the debug setting is on, so neither the player, the addon's own error window nor a behaviour test sees it. Several other findings are silent only because of this one.
2. **The test harness cannot see four classes of in-game failure** (F-9, F-10, F-11, F-42): combat lockdown on most protected methods and on every game frame, a call to a widget method that does not exist, 198 game names the patch check does not pin, and arithmetic on a secret number. A green run is weaker evidence than the rules text says.
3. **Assumptions about what this client returns that were never checked against its UI source** (F-3, F-5): the macro id from `GetActionInfo`, and the absence of `UnitGetIncomingHeals`. Each needs one `/dump` in the game before any code change.
4. **Policy text is behind the code** (F-7, F-8, F-12): the README suggests mirrored clicks and broadcast key presses, Desk's README says it does not move the mouse while a swap puts the cursor back, and docs/compliance.md has no row for several message kinds that make another client act.

Top findings: F-1 (handler errors swallowed), F-2 (a queued follow-flight runs up to 120 seconds later with no second check), F-3 (loadout export loses or swaps macro slots), F-4 (map pins acquired in combat), F-6 (a partly failed file replace can leave the SavedVariables file under its backup name).

## 2. Technology profile

See [00-profile-and-standard.md](codebase-review-2026-12-18/00-profile-and-standard.md). In short: Lua 5.1 in the WoW Forever client (Interface 16001, 1.60.1 build 71346), 97 shipped files and 39,831 lines, no required dependency; C# 14 on net10.0-windows WinForms with analyzers at `latest-recommended` and warnings as errors, no packages; Python 3 and PowerShell tooling without a linter. Every version has its evidence there; the Python floor is `unknown`.

## 3. Research dossier and project standard

See the same file. The host's own UI source at the pinned build is the authority for every host claim; retail documentation was used only for the secret-value model. One correction was made after the reviewers ran: entry S-10 first cited a helper named `HB.Coalesce`, which does not exist; it now cites the 2026-12-04 review. No finding rested on that name.

## 4. Architecture assessment

**Addon.** One addon folder; the TOC is the load order and an in-addon module registry is the structure. Core.lua owns events, the comm protocol (34 message kinds with one `POLICY` table for sender and channel rules), the send queue, saved settings, the after-combat queue and slash words. Each part is one file that registers through its module in `OnEnable`, so a part that is off registers nothing; no load-time forward reference was found between files. Shared kits (Style, Widgets, Unlock, UnitKit, Skins) sit between the core and the parts. State ownership is clear: one owner per saved table, item data layered as record (Items), exchange (ItemSync) and readers. Risks: the dispatcher's error handling (F-1); Core.lua (2,184 lines) and Party.lua (1,686 lines) are large but cohesive enough that the verifier rejected a split as a finding; Widgets and Unlock call each other at run time.

**Desk.** A tray app with no framework and no interface layers: a window manager with three extracted parts (swap scheduler, hover focus, client restart), plain delegates as test seams, an immutable snapshot for cross-thread reads, one log sink, one settings save path. Every P/Invoke in Native.cs has a caller; `PostMessage` is used once (WM_CLOSE for Restart client), `SendInput` exists only in the test exe, and `SetCursorPos` is the one pointer write (F-8).

**Tooling.** tests/run.py runs lint, syntax, bindings, test hooks, the touch-point check and 2,046 behaviour tests, each in a fresh Lua 5.1 state with the addon loaded as the game loads it. tests/blizzard/check.py ties every tagged touch point to a contract and pins its symbols to the UI source build.

### Integration seams

| Seam | Classification | Evidence |
| --- | --- | --- |
| Desk reads the team from each account's SavedVariables file | Operational-with-limitations | TeamSource.cs and SavedVariablesReader.cs (bounded read: 2 MB, depth 32, 200,000 values, no evaluation) against Core.lua:1427-1436 and Team.lua:10-45; Desk `team` test group passes. Limitation: an account whose saved team is the addon's default empty table counts as unreadable and blocks a verified team (F-36) |
| Desk writes `HaploBoxItems` between accounts while no client runs | Operational-with-limitations | ItemMerge.cs:137-246 against Items.lua:52-63 (reads `team[key].data`); format match confirmed by reading both sides and docs/item-data.md. Limitation: one failure state of the replace is unhandled (F-6). The `item-merge` test group was not run in this audit |
| Addon profiles follow Desk's main-window swaps | Impossible-to-verify | Needs real windows; not traced in this audit |
| Addon reads QuestieDB (optional dependency) | Fully-operational offline | QuestDB.lua; tests cover absent, present and unexpected-shape data (unit D). Not checked against the installed QuestieDB in the game |
| Guild kill-on-sight sync in another addon's message format | Impossible-to-verify at this revision | EnemyGuild.lua against tests/wire/spyguildkos.md; the wire stage printed `SKIP` because that addon is not installed on this machine, so the pinned hash was not compared |
| Addon touch points against the game's UI source | Fully-operational for what is pinned | `check.py --ui` on build 71346: "no Blizzard touch point changed". Limitation: 198 of 515 read names are not pinned (F-10) |
| Addon comm protocol between team clients | Operational offline | tests/test_protocol.lua and per-part message tests; nothing checked between live clients |

## 5. Code-health assessment

Ratings per check, by unit (A core, B frames and combat, C inventory and screen, D questing and world, E Desk, F tests and tooling). G = Good, A = Acceptable, N = Needs work, – = Not assessed. Each rating covers the scope its unit report states, and the evidence for each cell is in that report's section 5. Ratings the verifier corrected are marked \*.

| Check | A | B | C | D | E | F | Headline evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Stack idioms | G | G | G | G | G | G | Lua 5.1 only; secret checks before compares at boundary reads; protected work deferred; nullable and analyzers clean |
| Dead and stale code | A\* | A\* | A | A | G | A | Three retired flags and one export in Unlock.lua (M-2); a duplicate stub definition; 29 stale lint names (F-48) |
| Stale assumptions | A | N | G | A | A | N | `GetActionInfo` and `UnitGetIncomingHeals` premises (F-3, F-5, candidates until checked in game); the stub model (F-9, F-11, F-42) |
| Duplication | A | A | A | A | A | G | Two aura readers (F-25); two sound validators (M-6); placement body repeated in Desk (F-39) |
| Parallel paths | A | A | G | G | G | G | Five ways to report a caught error (F-1) |
| Over-engineering | G | A | G | G | G | A | Every core mechanism has more than one caller; no interface or container in Desk |
| Under-structure | A\* | A\* | A | A | A | A | Large files with one concern each; no concrete blocked change shown |
| Unsafe or incomplete code | N | A | A | A | A | N | F-1, F-2, F-6, F-45; no TODO or FIXME on shipped paths |
| Deprecated and removed APIs | G | G | G | G | G | A | API use matches the 1.60.1 UI source where it documents the call |
| Modularity and coupling | A | G | G | G | G | A | Parts reach the core through module registration and `HB.*` helpers; 883 test reads of `HB.Test` internals |
| Folder layout and domains | – | A | A | A | G | A | Flat addon root is a recorded decision; docs/ mixes dated reports with living documents (M-21) |
| Naming | G | G | G | G | G | G | Consistent conventions per stack |
| Comments and docstrings | N | A | A | A | A | A | Protocol table lacks 9 of 34 kinds (M-1); six doc comments above the wrong function (M-3) |
| Documentation quality | A | A | A | A | N | A | Three wrong statements in Desk's README; desk/docs/implementation.md mixes current state with reversed decisions (M-17) |
| Consistency | A | A | A | A | G | G | Secret checks and name-update filters applied in most places, skipped in a few (F-23, F-25) |
| Generated-code smells | A | G | G | G | G | G | A loop over a one-item list; a few existence guards for APIs the one target has |

### Maintainability findings

Ordered by benefit against effort. Fields beyond these are in the unit report under the old ID.

| ID | Was | Check | Location | Observation and cost | Suggested change | Effort | Confidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M-1 | A-M1 | Comments | Core.lua:1565-1608 | The protocol table says it lists every kind; it lacks 9 of the 34 in `POLICY`. A reader who trusts it misses live kinds when checking who may send what | Complete it, or one line per kind beside each `POLICY` entry | S | Confirmed |
| M-2 | A-M2 | Dead code | Unlock.lua:43-48, 89, 96, 130-155; docs/code-rules.md:107 | `combatFrozen` is never set, `placePending` and `showPending` are never read, `U.EndDrag` has no outside caller (callers, strings, tests and docs searched). Three branches read as live combat handling | Remove the flags, make `EndDrag` local, drop the rules row | S | Confirmed |
| M-3 | F-M2 | Stale assumptions | tests/stubs.lua, tests/run.py docstring | What the stubs do not model is written down in one place for one limit only: tickers and OnUpdate are not driven, three unit functions return constants, plus F-9, F-11, F-42 | One "what the stubs do not model" block at the top of stubs.lua, named from run.py | S | Confirmed |
| M-4 | F-M1 | Unsafe code | tests/stubs.lua:1516-1528 | `fire()` walks frames with `pairs`, so the order frames receive one event is not registration order and can differ between runs | Keep frames in a list in creation order | S | Confirmed |
| M-5 | A-M3, B-M2 | Comments | Core.lua:894-896, 757; Profiles.lua:582; Style.lua:141-144; Widgets.lua:383-384, 577-583; UnitKit.lua:688-689; ClickBind.lua:142-145; Hazards.lua:6; Party.lua:156 | Doc comments above the wrong function, duplicated comment lines, two comments that state what is no longer true | Move, merge or correct | S | Confirmed |
| M-6 | A-M7 | Duplication | Core.lua:1538, 611-627, 2054-2065; Options.lua:347; Profiles.lua:528-535 | Two sound validators with different limits: a sound with "\|" or over 100 characters is saved and played but lost in an export. Group-unit and team-order loops repeated | Use the existing helpers | S | Confirmed |
| M-7 | B-M4, C-M2 | Consistency | UnitKit.lua:609-610; ClickCast.lua:253-256; Tooltips.lua:70 | Private fields written on game frames, not recorded in their contracts (S-4, S-15) | Side tables keyed by frame, or record the fields | S | Confirmed |
| M-8 | D-M2 | Unsafe code | TeamAsk.lua:25, 33-35 | `answered` gains a key per ask and is never pruned (about 1,200 per hour of questing, from the timers) | Keep the last key per leader | S | Strong inference |
| M-9 | D-M4 | Dead code | EnemyGuild.lua:527-530, 542 | The guild-roster events stay registered after `StopSync` and the handler still reads the roster | Unregister in `StopSync` | S | Strong inference |
| M-10 | D-M3 | Consistency | QuestDB.lua:173-186, 236-262, 331-344 | A failed QuestieDB decode is not cached, so the degraded state repeats `loadstring` per call | Store `false` | S | Strong inference |
| M-11 | A-M8 | Consistency | Errors.lua:355-368 | Frames and a callback are made before two registrations that can raise | Registrations first | S | Confirmed |
| M-12 | C-M3 | Duplication | Cheapest.lua:109; Supplies.lua:330 | Two `cursorEmpty` guards differ: one fails closed, one open | One helper, fail closed | S | Confirmed |
| M-13 | E-M1 | Comments | Native.cs:144-146; WindowTracking.cs:8; Program.cs:8; WindowManager.cs:173, 242 | Comments that name another product or the history of the change (S-16) | State the constraint itself | S | Confirmed |
| M-14 | F-M4, B-M3 | Comments | tests/test_frame.lua:1-2, test_protocol.lua:1-2, test_automation.lua, helpers.lua:50-53; Party.lua:24, 1047; Auras.lua:1; Indicators.lua:2-3; Cast.lua:1; Lead.lua:1, 27 | Review IDs and history in test comments; issue numbers in shipped comments (the owner decides whether those count as citations) | Replace IDs with the behaviour | S | Confirmed |
| M-15 | F-M3 | Dead code | tests/stubs.lua:602-606, 1289-1293, 1557-1581 | `HookScript` defined twice (the first is dead); test helpers live in the stub file | Delete; move | S | Confirmed |
| M-16 | B-M7, B-M8, D-M6 | Modularity | UnitKit.lua:690-700; ActionBars.lua:709-713; QuestPins.lua:510; EnemyPlayers.lua:702-709 | A map helper in the unit frame kit; a loop over a one-item list; `HB.WorldMapCanvas` serves two files from one of them; a tooltip unit tested without the secret-safe reader | Small moves | S | Confirmed |
| M-17 | E-M3 | Documentation | desk/docs/implementation.md (lines 450 against 50-52, 510 against 27-33, 223) | A newest-first decision log with reversed entries under a short current-state section | Keep the current architecture as reference; move dated entries to a history file | M | Confirmed |
| M-18 | C-M1 | Dead code (candidate) | Bags.lua:222-255 | A temporary bag-click diagnostic ships with its own test and no end condition. It is live, so removal waits for the owner's word | Owner confirms, then remove with its test | S | Open question |
| M-19 | D-M5 | Dead code (planned) | Rares.lua:1-116 | The part holds only a probe command, documented as temporary and off by default | Remove with the World plan's box that reads the probe | S | Confirmed |
| M-20 | A-M6 | Stale assumptions (candidate) | Core.lua:62-65, 297-303, 312-318 | Branches for a nil or boolean `SendAddonMessage` return, which the API documentation of the one target rules out; a nil return counts as sent | None until the owner confirms single-target fallbacks are unwanted | S | Weak inference |
| M-21 | F-M5 | Folder layout | docs/ | Eight dated audits and a review (about 180 KB, plus this one) beside the living documents, with no index of which is which | docs/reviews/ for dated reports; a short index | S | Confirmed |
| M-22 | D-M1 | Performance (candidate) | QuestTargets.lua:286-316; QuestPins.lua:330-394, 435-500; Nodes.lua:825-871; GuideArrow.lua | Periodic and per-event work that allocates or walks all data. Not measured; benefit not shown | Measure first | M | Weak inference |
| M-23 | F-M6, F-M7 | Duplication, coupling | docs/render_docs.py; tests/test_frame.lua:36-47 | Layout numbers copied from Party.lua; tests that replace an exported function to count calls | None now | n/a | Confirmed |

Rejected by the verifier: a split of Core.lua (A-M5) and of Party.lua (B-M5), for file size without a demonstrated cost; a shared `GetUnit` helper (C-M4), for no rule and no cost; moving Desk's client-running check off the timer (E-M4), because it weakens the check before a file write.

The changes that would pay off most: M-1 (the protocol table is the audit trail for every remote action), M-3 with M-4 (the suite's limits written down and its event order made deterministic), M-2 (dead combat flags in unlock mode).

## 6. Capability traceability

Each unit report has the full matrix (section 3) with a wired-usage citation per capability. Summary: every capability the README states as present is wired into real use through HaploBox.toc and a module registration. The exceptions:

| Capability | Classification | Status | Evidence |
| --- | --- | --- | --- |
| Team healers announce their heals where the client has no incoming-heal API (README:57) | documented-current | Unwired on this client (candidate) | F-5 |
| Loadout export and send of bars, keys and macros (README:324) | documented-current | Partial: macro slots | F-3 |
| Followers fly where the leader flew (README:242, 506) | documented-current | Implemented; incorrect at the edges | F-2 |
| Streamer mode keeps the game's popups (README:182) | documented-current | Partial | F-28 |
| Item data from the team (README:310) | documented-current | Partial for a very large record | F-26 |
| Desk: item data staged, checked, replaced, put back (desk/README.md:270-278) | documented-current | Partial: one failure state | F-6 |
| Desk: borderless windows recover after a crash (desk/README.md:381) | documented-current | Doc Drift | F-35 |
| Rares (README:321, 407) | planned/future | Probe only, as documented | M-19 |

Many rows carry the README's own "not yet checked in the game"; those are implemented and tested offline and stay unproven in the client.

## 7. Findings register

Severity-ordered. "Was" names the unit report entry with the full fields (location detail, safeguards checked, reproduction, regression risk). Confidence is Scale 4 after verification.

### Medium

| ID | Was | Gap · dimension | Location | Expected against actual | Standard | Confidence | Correction | Effort |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| F-1 | A-F1, F-F1, A-M4, A-F5 | Partial · reliability, testing | Core.lua:746-751, 1934-1948, 369-376, 158 | A Lua error in a HaploBox handler should reach the error handler. Every event, message and callback handler runs under `pcall` and reports through `debug()`, which prints only when the debug setting is on. A failed `ADDON_LOADED` leaves the addon partly started with no message; a throwing handler never fails a test; an unprotected queue callback stalls the send queue until the next enqueue. Reproduced in the harness | Owner rule on swallowed errors; S-31 | Confirmed | Keep the isolation; one local helper that reports through `geterrorhandler()`, as `runAfterCombat` already does (Core.lua:1871-1872), used by the dispatcher, `notify` and the queue. Expect hidden errors to surface | S |
| F-2 | C-F1 | Incorrect · trust boundary | Flights.lua:57-77, 91-96, 25 | A follow-flight should run only for the stored leader in the group with the setting on. A flight queued for up to 120 seconds runs when the flight map opens with no second check of the setting, the leader or the group. Three scenarios reproduced, each took one flight where none was expected | S-7 | Confirmed | Repeat the arrival checks in `tryPendingFlight`; clear the pending flight on a leader or group change | S |
| F-3 | B-F1 | Incorrect · correctness | Loadout.lua:83-94 | A bar slot holding a macro should export that macro. `readSlot` treats the id from `GetActionInfo` as a macro index; the game's own code reads it as a spell ID when the third return is "spell" (Blizzard_ActionBar/Shared/ActionButton.lua:1041-1054). The slot is then left out, or another macro is exported. tests/test_loadout.lua:7 stubs the assumed form. The owner's in-game import is recorded as working, so the failing case may be narrower | S-15 | Strong inference | First `/dump GetActionInfo(slot)` on a macro slot in the game. If confirmed: read the third return, find the macro by the slot's text; add the test and a contract entry | S |
| F-4 | D-F1 | Partial · combat lockdown | Nodes.lua:897-911, 931-933; QuestPins.lua:791-829, 954-956 | Protected calls should not run in combat. The world-map pin providers call `AcquirePin` in combat, which reaches the protected `SetPassThroughButtons`. Opening or changing the world map in combat refreshes every provider (Blizzard_MapCanvas.lua:97-101, 669-674, 699-703). Call path confirmed by a probe; the block itself was not seen in the game. Both the gathering part and `questPinWorldMap` are off by default | S-3 | Strong inference | An `InCombatLockdown` guard in both providers' refresh, with a refresh after combat through `HB.AfterCombat` | S |
| F-5 | B-F2, B-M1 | Unwired (candidate), Doc Drift · correctness | Heals.lua:1-2; Indicators.lua:35-39; README.md:57, 323 | The README says WoW Forever lacks the incoming-heal API, so healers announce their heals. The UI source documents `UnitGetIncomingHeals` and the game's frames call it (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1186-1187). Indicators.lua uses announcements only when the global is absent, so the messages are sent and never drawn. The tests set the global to nil. "The client's API wins where it exists" is the recorded rule, and this is an open owner check since 2026-12-04 | S-14, S-16 | Strong inference | One in-game check (`/dump UnitGetIncomingHeals`, and a heal in combat). Then retire Heals.lua with its message kind, tests and README text, or make announcements the documented source where the game's value is secret | S, then M |
| F-6 | E-F1 | Partial · data safety | desk/src/HaploBoxDesk/ItemMerge.cs:181-196, 234, 243; AppSettings.cs:88 | A failed write should leave the live file in place or stop sharing. Win32 `ReplaceFile` can fail after renaming the live file to the backup name (errors 1176 and 1177); the catch deletes the staged copy and reports `Skipped`, so `HaploBox.lua` can be missing until the game writes a new one, and the next merge overwrites the backup. `RollBack` has the same state. Not reproduced; how reachable it is in practice is not shown | S-23 | Weak inference | In the catch, when the live file is missing and the backup exists, move the backup back and report `Stop`; add an `item-merge` check through the existing test seam | S |
| F-7 | A-F3 | Doc Drift · policy | README.md:351, 432 | The compliance record excludes input broadcasting. The README presents mirrored clicks and key presses sent to all characters as ways to use the Accept popup and the key bindings. The code sends no input | S-6 | Confirmed | Remove both remarks | S |
| F-8 | E-F3 | Doc Drift · policy | desk/README.md:56-57 against 159-161; SwapScheduler.cs:49, 165-178; Native.cs:55 | The README says Desk "does not move the mouse". After a swap Desk puts the cursor back with `SetCursorPos` when a client moved it, which also delivers a pointer move to the window underneath. The owner chose the put-back (docs/roadmap.md:235); docs/compliance.md does not record it | S-24 | Confirmed | Correct the sentence to say what Desk does; add the row to docs/compliance.md | S |
| F-9 | F-F2 | Partial · testing | tests/stubs.lua:1703-1721 | The stubs should refuse protected calls in combat. They guard 10 methods on HaploBox's own secure frames and never a game frame; the UI source documents 64 protected methods, among them `SetWidth` (62 call sites in shipped code) and `EnableMouse` (44). A missing combat guard on those passes every test (F-4 is one) | S-3, S-31 | Confirmed | Extend the guarded list from the documented protected methods, keeping `SetAttribute`; apply it to stubbed game frames that are protected | M |
| F-10 | F-F3 | Doc Drift, Partial · tooling | tests/blizzard/check.py:672-681; docs/code-rules.md "Blizzard touch points" | The rules say the patch check pins every game name the code uses. It silently skips 198 of 515 `read_globals`, about 150 of them engine names such as `UnitBuff` and `GetLootMethod`, so a patch that drops one is not reported | S-15, S-31 | Confirmed | Print the skipped names as "not checkable from the UI source", and correct the two sentences in the rules | S |
| F-11 | F-F4 | Partial · testing | tests/stubs.lua:797-802 | A call to a widget method that does not exist should fail somewhere. Any capitalised missing frame method is a no-op in the stubs, so a misspelt or removed method passes lint, tests and the patch check | S-31 | Confirmed | Make the fallback raise for a name that is not among the `method` keys in tests/blizzard/pins.json | M |

### Low

| ID | Was | Gap · dimension | Location | Finding | Confidence | Correction |
| --- | --- | --- | --- | --- | --- | --- |
| F-12 | B-F4, D-F4, A-M1 (part) | Undocumented · compliance | docs/compliance.md; Loadout.lua:779-809; Streamer.lua:125-133; Quests.lua, TeamAsk.lua, Guide.lua:852, TeamQuests.lua | The feature inventory has no row for several kinds that make another client act or that use the party channel: `L` (loadout send, consent popup shows counts only), `Sm` (leader switches streamer mode on followers), the quest and guide kinds. The send-with-consent decision is recorded in the roadmap (P008); only the inventory is behind. The inventory was never compared against `POLICY` as a whole | Confirmed | Walk `POLICY` once and add the missing rows with their owner decisions |
| F-13 | A-F2 | Ambiguous · privacy | Whispers.lua:72-79, 93-99 | A stranger's whisper is forwarded to the stored leader without checking that the leader is in the group or that this toon is in the team, and without a send-time check; the reply relay shares the gate. The compliance row states no in-group condition, and the receiver is always a leader this toon accepted | Confirmed (behaviour) | Use the `leaderToTell` rule (Core.lua:446-451) for the target and the send-time check, or record that forwarding to an absent leader is intended |
| F-14 | A-F4 | Incorrect · correctness | Widgets.lua:563-571, 654-656 | The question frame's `OnHide` treats a parent hide (a movie hides UIParent) as Esc: a profile offer is dropped and the popup returns with dead buttons | Strong inference | In `OnHide`, act as Esc only when `self:IsShown()` is false |
| F-15 | A-F6 | Doc Drift · UX | Options.lua:676, 761; Profiles.lua:278-280, 687 | The Reset tooltip and the profile note say part switches are reset and stored in a profile; they are an account key and are neither | Confirmed | Correct the two texts and two comments |
| F-16 | A-F7, B-F12, C-M5, D-F3 | Missing · saved data | Core.lua:1429-1434, 615, 625, 695-702; Loadout.lua:541; SpellMacros.lua:103-137; Guide.lua:154-158, 338-354; GuideArrow.lua:115-140 | Imports and received data are validated; the toon's own saved tables are not. A wrong type in a hand-edited or damaged file raises on every event or silently empties the guide, and F-1 hides it. No shipped path produces such values | Confirmed (harness) | Type-check the saved roots and these few shapes at load; nothing more |
| F-17 | A-F8 | Incorrect · testing | tests/test_protocol.lua:35-51 | The test name says a whispered team is rejected; it is applied by design, and the assertion compares only the list length | Confirmed | Drop the whisper line or assert on names |
| F-18 | B-F3 | Partial · performance | ActionBars.lua:288-291, 715-718 | Every cooldown, usable and state event rebuilds the slot index and repaints all buttons. Cost not measured | Strong inference | Take `indexSlots()` out of the per-event path first; measure before more |
| F-19 | B-F5 | Incorrect · correctness | Loadout.lua:254, 281 | The macro name limit is 16 bytes; the game allows 16 letters, so one non-ASCII name makes the whole export fail as "damaged" | Confirmed (harness) | Raise the byte limit to 64 |
| F-20 | B-F6 | Partial · reliability | Loadout.lua:507-531 | An error inside an import step leaves `running` set; every later import or undo is refused until /reload | Confirmed (mechanism) | Run each step under `pcall` and treat an error as stopped |
| F-21 | B-F7 | Partial · untrusted message | Lead.lua:37, 96, 196 | A handover epoch far in the future is accepted and saved; every later handover is then dropped as malformed, for the whole team, across /reload. Needs a modified client on a team account | Confirmed (harness) | Refuse an epoch more than a small margin ahead of server time |
| F-22 | B-F8 | Partial · reliability | Party.lua:1072-1078, 619, 184 | A row bound to a unit whose name cannot be read raises in `HB.TeamDisplayName` when team names share a first word | Confirmed (mechanism) | Return early on a nil name |
| F-23 | B-F9 | Partial · performance | Dispels.lua:586; Cast.lua:316-328; Heals.lua:326 | UNIT_NAME_UPDATE is handled for every unit, not filtered with `HB.IsGroupUnit` as in four other files | Confirmed | Add the filter |
| F-24 | B-F10 | Partial · performance | Party.lua:1651-1652 | Each roster event runs the full team frame layout; bursts are not coalesced. Not measured | Strong inference | One layout per frame |
| F-25 | B-F11, B-M6 | Partial · secrets | UnitFrames.lua:461; UnitKit.lua:188; Lead.lua:114, 136, 137, 162; Party.lua:698-718 | Values the API documentation marks as possibly secret are tested before the secret check; Party.lua has a second aura reader without the checks Auras.lua:24-63 has. Whether these are secret for these units in play was not verified | Weak inference | Use the existing helpers; the buff line uses the checked reader |
| F-26 | C-F2 | Partial · correctness | ItemSync.lua:16, 298-307 | A character's item record above 128 pieces is never sent, prints nothing and is asked for again at every digest. A peer's oversized stamp also blocks that item key | Confirmed | Say so once in chat, and do not re-ask for a record known to be too large |
| F-27 | C-F3 | Incorrect · reliability | ItemSync.lua:303-305 | `busy` is set before `encode` runs, so one malformed own record stops all item-data answers for the session | Confirmed | Set `busy` after a successful encode, or clear it on failure |
| F-28 | C-F4 | Partial · correctness | Streamer.lua:48-57, 70 | The game re-parents each popup to UIParent on show (StaticPopup.lua:417), so a popup opening in streamer mode is hidden up to a second, or until combat ends | Strong inference | Re-parent on the popup's show; include a popup with a protected button in the in-game check |
| F-29 | C-F5, F-F6 | Undocumented · touch point | Chat.lua:303-321; .luacheckrc:34 | The write to `ChatTypeInfo[t].sticky` sits under an inline lint ignore and outside contract `chat-frames`. The write itself is a recorded decision (docs/plans/screeninfo/pre-mortem.md:58) | Confirmed (rule breach) | Add the field to the contract and tag the line |
| F-30 | C-F6 | Partial · performance | Training.lua:384, 278-285 | The training list is rebuilt on every spell event, twice while the tab is drawn. Not measured | Strong inference | Rebuild once per frame |
| F-31 | D-F2 | Partial · correctness | Quests.lua:592-610, 620-628; tests/test_automation.lua:435-470 | The escort Yes has no retry when the leader's ask arrives before the game's prompt is visible; the covering test passes on stale stub state. Handler order in the game is an open question | Strong inference | Answer when the prompt shows within the same 5-second window; fix the test's stub state |
| F-32 | D-F5 | Partial · consistency | Quests.lua:148-158 against 194-203 | The abandon popup path asks the team without the lead-key check the quest-log path uses. Follower-side checks bound the effect | Confirmed | Same check in both paths |
| F-33 | D-F6 | Partial · untrusted message | Quests.lua:79-86, 229-254 | `Q` and `B` titles match `(.+)`, so markup reaches chat, and a title-only abandon match exists that no sender produces. Reachable only from the own team | Confirmed | Require the ID; one clean field for the title |
| F-34 | D-F7 | Doc Drift · UX | GuideArrow.lua:25, 150, 211-220 | The help says "Off: it records nothing"; zone crossings are still saved | Confirmed | Correct the text or stop the write |
| F-35 | E-F2 | Doc Drift · recovery | desk/README.md:381; WindowManager.cs:188, 451, 478-493 | After a crash the next start records the borderless state as the original, so "relaunch and exit normally" does not restore the frames; "restart the game clients", in the same line, does | Confirmed | Correct the README line; no restore record |
| F-36 | E-F4 | Partial · seam | TeamSnapshot.cs:12-23; TeamSource.cs:72-86, 125; Core.lua:1430 | An account whose saved team is the addon's default empty table counts as unreadable and blocks a verified team | Strong inference | Treat an empty team table as "no team on this account" |
| F-37 | E-F5 | Incorrect · correctness | WindowManager.cs:315 | Clients above the profile's slot count are restored again on every explicit layout pass, so a hand-moved excluded client jumps back | Strong inference | Restore once, when the client leaves the profile |
| F-38 | E-F6 | Partial · state | TrayApp.cs:256-261 | Resuming from pause runs a full layout while a restart is pending, though the README says layout changes wait | Strong inference | Defer as the other entry points do |
| F-39 | E-F7, E-M2 | Incorrect · correctness | WindowManager.cs:188, 319-333, 451-463 | `WS_MINIMIZE` and `WS_MAXIMIZE` are part of the recorded and compared style, so a client minimized at discovery gets state bits written through `SetWindowLongPtr`. `PlaceAccount` repeats the per-window body of `Layout`, so the fix has two homes | Strong inference | Mask the state bits; one private placement routine |
| F-40 | E-F8 | Doc Drift | desk/README.md:409-412 | The self-test group list omits `item-merge`; six groups need no windows, not five | Confirmed | Correct the list |
| F-41 | E-F9 | Open question | AppSettings.cs:23-24; desk/settings.default.json:2 | The default display name is the name of an unrelated product ("Notepad++"). The owner decides whether that default stays | Open question | Owner decision |
| F-42 | F-F5 | Partial · testing | tests/stubs.lua (secrets), :18 | Numeric secrets allow arithmetic, compare and concatenation in the stubs. Inherent in Lua 5.1 numbers and stated at stubs.lua:18 | Confirmed | Covered by M-3; a table-typed secret where a test needs the failure |
| F-43 | F-F7 | Partial · tooling | tests/run.py:140; Bindings.xml:23 | The bindings check verifies only direct `HaploBox.X(` calls; bindings that call through another form and the three CLICK bindings are not checked | Confirmed | Check the click target frames exist after load |
| F-44 | F-F8 | Partial · tooling | tests/blizzard/check.py; Skins.lua:147-148, 208; Skins/Character.lua:78, 85, 110; Skins/Quest.lua:129; Chat.lua:183; QuestLog.lua:380-381 | The rule that a hooked game function is listed under `called` is not enforced; these hooks are not listed | Strong inference | Enforce it in check.py or list them |
| F-45 | F-F9 | Partial · tooling | tests/run.py:172-181, 191-204; tests/blizzard/check.py:233-238; tests/stubs.lua:46-56 | Four places where a check passes without having checked (an empty test glob, a missing pinned hash line raising instead of failing cleanly, a TOC without files, a missing fixture) | Confirmed | Fail on empty input in each |
| F-46 | F-F10 | Doc Drift | README.md:278-328 | The module table omits five parts and names one differently | Confirmed | Update the table |
| F-47 | F-F11 | Doc Drift | docs/code-rules.md:34, 42; tests/run.py:5 | The rules name two files that no longer exist; the docstring miscounts the stages | Confirmed | Correct |
| F-48 | F-F12 | Unwired · lint config | .luacheckrc:33, 74 | 29 `read_globals` shipped code no longer uses, two duplicates | Confirmed | Prune |
| F-49 | F-F13 | Missing · tooling | tests/*.py, tools/flight_data.py, docs/render_docs.py, desk/*.ps1 | No linter runs on the Python (ruff is installed, not configured) or PowerShell (PSScriptAnalyzer) tooling, and the gap is not recorded | Confirmed | A ruff section and one line in tests/run.py, or record the gap |
| F-50 | F-F14 | Partial · tooling | tools/flight_data.py | A failed source read can overwrite FlightData.lua with empty tables | Strong inference | Refuse to write an empty result |

### Upgrade suggestions

None. Nothing found needs a newer language, framework or dependency.

## 8. Testing assessment

**Executed in this audit** (in the disposable copy of `9eac7ef`):

| Check | Result |
| --- | --- |
| `python tests/run.py` | exit 0: lint 0 warnings (luacheck 1.2.0), syntax and bindings ok, touch points ok, 2,046 of 2,046 behaviour tests passed; `SKIP wire spyguildkos` (that addon is not installed here) |
| `python tests/blizzard/check.py --ui <Forever UI source>` | exit 0: pinned build and source both 1.60.1.71346, "no Blizzard touch point changed", 12 contracts listed for a check by hand in the game |
| `desk/test.ps1 -Groups settings,fixtures,tracking-marker,team,roles` | exit 0: `dotnet format` clean, Release build with zero analyzer findings, 85 checks passed |

**Not executed:** Desk's window, hover, hook, restart and `item-merge` groups and smoke-test.ps1 (they move windows and focus on a machine in use); ruff and PSScriptAnalyzer (not part of the project's checks); anything in the game.

**Strengths.** One fresh Lua state per test with the addon loaded as the game loads it; a cold-load test; the owner's real saved files as fixtures; message handlers tested for wrong sender, wrong channel, stale and malformed fields; the lint stage fails closed; Desk's suite runs in its own exe against mock clients with plain delegate seams.

**What the suite cannot catch** (and the docs say only part of it): an error inside any event, message or callback handler (F-1); a protected call in combat outside ten methods on own frames (F-9); a widget method that does not exist (F-11); arithmetic on a secret number (F-42); periodic work, since tickers and OnUpdate are not driven (M-3); an order-dependent defect, since event delivery order is not deterministic (M-4); and a game API whose real return differs from what the code assumed, because the stub carries the same assumption (F-3, F-5).

**Tests that would have caught the findings:** each unit report's section 6 names one per finding. The reviewers' scratch reproductions are in the session scratch folder and are not kept; the unit reports quote their output.

## 9. Remediation roadmap

Defect priorities: P0 fix now, P1 next, P2 when touching the file, P3 optional. No finding is P0.

**P1, in dependency order**

1. F-1 first. It is small, and it turns silent failures elsewhere into visible ones; expect it to surface errors that are hidden today, and treat each as a new finding.
2. In-game checks that decide two findings before any code changes: `/dump GetActionInfo(slot)` on a macro slot (F-3) and `/dump UnitGetIncomingHeals` with a heal in combat (F-5).
3. F-2 (follow-flight re-check) and F-4 (combat guard in the two pin providers).
4. F-6 (Desk: restore the live file when a replace fails half way).
5. F-7, F-8, F-12: the policy texts and the compliance inventory, one pass over `POLICY`.
6. F-9, F-10, F-11 with M-3 and M-4: make the harness see what it can and say what it cannot.

**P2:** F-13, F-14, F-16, F-19 to F-22, F-26, F-27, F-31 to F-33, F-36 to F-39, F-43 to F-45, F-50.

**P3:** the documentation corrections (F-15, F-34, F-35, F-40, F-46, F-47), the unmeasured performance items (F-18, F-23, F-24, F-30; measure first), F-17, F-25, F-28, F-29, F-42, F-48, F-49. F-41 is an owner decision.

**Maintainability, in its own order:** M-1, M-3, M-4, M-2, then M-5 to M-16 as the files are touched; M-17 and M-21 when the documents are next edited; M-18 to M-20 and M-22 wait for an owner word or a measurement.

Six findings need an owner decision before work: F-5 (retire or re-scope announced heals), F-8 and F-12 (compliance rows), F-13 (is forwarding to an absent leader intended), F-41 (default app name), M-18 (bag probe).

## 10. Verifier verdict

Three independent verifiers re-read the cited code for every Medium finding and for the Lows they doubted, re-ran the reviewers' reproductions, and checked the findings against recorded owner decisions.

| Report | Verdict | Corrections applied in this file |
| --- | --- | --- |
| unit-A | Accept-with-caveats | A-F2 Medium to Low and Ambiguous (the compliance row states no in-group condition); A-M4 and A-F5 merged into F-1; A-M5 rejected; the two "Needs work" ratings for dead code and under-structure lowered to Acceptable |
| unit-B | Needs-correction | B-F3 Medium to Low (unmeasured); B-F4 Medium to Low (the decision is recorded, the row is missing); B-F2 kept Medium but restated as unwired on this client, a candidate until the in-game check; B-F1 kept Medium with its limits stated; B-M1 merged; B-M5 rejected; ratings lowered as for unit A |
| unit-C | Accept-with-caveats | C-M4 rejected; C-M1 restated as a live temporary diagnostic; C-F5 merged with F-F6 at Low; a missed Low added to F-26 |
| unit-D | Accept-with-caveats | D-F1 kept Medium with the "default bypasses the hold" claim removed (the gathering part is off by default) and the main trigger added; D-M1 restated as an unmeasured candidate; D-M4 corrected; D-F7 raised to Confirmed |
| unit-E | Accept-with-caveats | E-F2 Medium to Low (a working remedy is in the same README line; a restore record fails KISS); E-F1 kept Medium with reachability at Weak inference and the same state in `RollBack` added; E-F3 kept, with the owner's recorded choice; E-M4 rejected |
| unit-F | Needs-correction | F-F5 Medium to Low; F-F6 Medium to Low and merged into F-29; F-F1 merged into F-1; the fixes for F-F2 and F-F4 corrected (keep the `SetAttribute` guard; use the `method` keys in pins.json) |

Every correction the verifiers required is applied above. The unit reports themselves were not rewritten, so their severities are the reviewers' own.

The verifiers found no Critical or High risk the reports missed.

## 11. Coverage ledger

| Component | Examined how | Not examined, and why |
| --- | --- | --- |
| Core, Team, Profiles, ProfileShare, Errors, Style, Widgets, Unlock, Options, Whispers, Alerts, Bindings.xml, TOC | Read in full; traced; ten harness reproductions | Most test bodies (names and counts only); README in part |
| The 22 frame, bar and combat files | Read in full; API claims checked against the UI source; harness reproductions | The 27 test files sampled; cost of the performance items not measured |
| The inventory, screen, skin and training files (37 files) | Read in full; three harness reproductions | FlightData.lua and Training/*.lua sampled as data |
| The 22 questing, guide and world files | Read in full; five probes | The installed QuestieDB and Spy Guild KOS Sync sources; frame timing |
| Desk: 22 source files, scripts, both READMEs | Read in full; every README claim checked; build and five test groups executed | SelfTest.cs sampled (harness, four groups, all check names); window, hook and restart groups not run; no hostile-input run of the parser |
| tests/run.py, check.py, test_check.py, stubs.lua, helpers.lua, contracts.json, .luacheckrc | Read in full; suite and patch check executed | 74 of 88 test files beyond script statistics; pins.json, pinned.txt, names.txt sampled |
| README.md, docs/code-rules.md, compliance.md, roadmap.md, design-notes.md | 60 and more claims checked against code | compliance.md's remote-action table row by row against `POLICY` (F-12 recommends it); docs/item-data.md; plan contents |
| Licences | Licenses/ against derived code | Only Training/* derives from a reference addon, and it is attributed |
| Uncommitted work in the tree | Not examined | Another session was editing it during the review |
| The game | Not examined | No client access in this audit |

Code-health checks ran on every unit; folder layout was not assessed for unit A (the flat root is a recorded decision).

## 12. Command log

All commands ran against a `git archive` copy of `9eac7ef` in the session scratch folder unless marked. Execution of repository code rests on the repository being the owner's own, with AGENTS.md naming `python tests/run.py` as the project's check.

| Command | Where | Result | Validates |
| --- | --- | --- | --- |
| `git archive HEAD \| tar -x` | repository | copy of 93 top-level entries at 9eac7ef | nothing (setup) |
| `python tests/run.py` | copy | exit 0 after 259 s; 2,046 of 2,046; lint 0 warnings; wire stage skipped | behaviour offline, lint, syntax, touch-point tags |
| `powershell -File test.ps1 -Groups settings,fixtures,tracking-marker,team,roles` | copy, desk/ | exit 0; format clean; build clean; 85 checks passed | buildability, analyzers, five no-window groups |
| `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` (twice) | copy | exit 0; no touch point changed at build 71346 | pins against the UI source |
| `luacheck --version`, `dotnet --version`, `python --version`, `ruff --version`, `python -c "import lupa"` | machine | 1.2.0; 10.0.405; 3.14.7; 0.15.17; lupa 2.8 with Lua 5.1 | tool versions |
| Four web searches (secret values, the Forever client, luacheck 1.2.0 warnings, C# language versioning) | web | summaries read; sources in the research dossier | external facts |
| Reviewer and verifier scratch scripts through lupa | scratch folder, against the copy | outputs quoted in the unit and verifier reports; three probes failed as predicted, the controls passed | individual findings |

The test runs left a `__pycache__` folder inside the copy and nothing in the repository. The one write to the repository is this report and its folder.
