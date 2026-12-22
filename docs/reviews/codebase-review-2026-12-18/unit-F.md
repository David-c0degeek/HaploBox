# Unit F: tests, tooling and documentation

Codebase review 2026-12-18, frozen copy of commit 9eac7ef. All file:line references are relative to the repository root and use the line numbers of that copy.

## 1. Scope and method

**In scope:** tests/ (run.py, stubs.lua, helpers.lua, 88 test files, blizzard/, wire/, fixtures/), tools/, docs/ (living documents, plans tree by structure), README.md, .luacheckrc, .gitignore, HaploBox.toc and Bindings.xml as inputs of the checks, LICENSE and Licenses/, Sounds/README.txt, and the plan-label and attribution rules as they apply to shipped Lua and C#.

**Read in full:** tests/run.py, tests/blizzard/check.py, tests/blizzard/test_check.py, tests/stubs.lua, tests/helpers.lua, .luacheckrc, .gitignore, HaploBox.toc, Bindings.xml, tests/wire/spyguildkos.md, tests/test_saved_fixtures.lua, tests/fixtures/savedvariables/follower-character.lua, Sounds/README.txt, LICENSE, Licenses/ (3 files), tools/flight_data.py, docs/render_docs.py, README.md, docs/compliance.md, docs/item-data.md, and 14 test files (test_setting_items, test_feedback, test_blizzparty, test_frame, test_simple, test_dependencies, test_gossip, test_streamer, test_rares, test_group_helpers, test_cold_load, test_assembler, test_protocol, test_saved_fixtures).

**Sampled:** docs/code-rules.md (rules sections read; the helper table checked by script: all 216 HB names it lists are defined), docs/roadmap.md (program rules, plan table, refactor backlog), docs/design-notes.md and docs/fork-integration.md (headings and file references), tests/blizzard/contracts.json, pins.json, pinned.txt and names.txt (through check.py's own loaders), the other 74 test files (by script: assertion counts, HB.Test reads, secret and combat set-ups), tests/fixtures/savedvariables/README.md, docs/code-review-2026-12-04.md and docs/cleanup-audit-*.md (searched so that items recorded there as fixed are not repeated).

**Commands run** (all read-only against the copy; scratch scripts lived outside it, Python run with -B):

- Scratch Python scripts importing tests/blizzard/check.py from the copy: hooksecurefunc sites against the contracts' "called" lists; tag spans; read_globals against pins.json; read_globals against identifiers used in shipped Lua; widget methods the UI source's API documentation marks IsProtectedFunction against the stub lockdown model; Bindings.xml bodies against the bindings check; the code-rules helper table against definitions; a normalised-line similarity scan of shipped Lua against 11,472 Lua files of the reference addons; a path and link check over the Markdown files.
- Scratch lupa (Lua 5.1) loads of tests/stubs.lua plus the TOC files, to observe stub behaviour (secret values, combat lockdown, missing methods) and one reproduction (F-F1).
- grep over shipped Lua, XML, TOC, desk C# and PowerShell for plan labels.
- The full suite was not run. The audited run's log was read instead: "ok lint: 192 files, 0 warnings", "SKIP wire spyguildkos: SpyGuildKOS/SpyGuildKOS.lua is not installed here", "2046 of 2046 behaviour tests passed", exit 0.
- Not run, by instruction: ruff, PSScriptAnalyzer, any C# build.

Host behaviour was judged only from D:/repos/HaploBox-refs/clones/wow-ui-source-forever (build 1.60.1.71346).

## 2. Architecture notes

- tests/run.py is the single gate: lint (luacheck 1.2.0 over TOC files and tests), Lua 5.1 syntax of every TOC file, Bindings.xml, the HB.Test read check, the Blizzard touch-point coverage check (check.py with its self-test), the wire-format pin and the behaviour tests. Each behaviour test runs in a fresh Lua state: stubs.lua, then the 99 TOC Lua files, then helpers.lua and the test file.
- tests/stubs.lua is a model of the client with one world table W. It models secret values (issecretvalue is a lookup in W.secrets), combat lockdown for frames made from a template whose name contains "Secure", events (fire), timers (advance), addon messages (addon), and frames whose missing methods are no-ops.
- tests/blizzard/check.py has two modes. Coverage mode (run by run.py) checks that every recognised touch point in shipped Lua and XML sits under a "blizzard: <id>" tag whose contract exists. Patch mode (--ui, run by hand) compares pinned hashes of the Blizzard symbols the contracts and the code use against a UI source checkout.
- Documentation is layered: README.md (user manual and module table), docs/code-rules.md (rules, shared-helper table, touch-point procedure, review checklist), docs/compliance.md (policy and remote actions), docs/roadmap.md (program, backlog, decisions), docs/design-notes.md, docs/item-data.md, and docs/plans/ (9 plans with subject files).

## 3. Capability traceability

| Capability | Classification | Status | Wired evidence |
|---|---|---|---|
| Lint with zero warnings, fails when luacheck is missing | documented-current | Implemented | tests/run.py:57-87; .luacheckrc |
| Lua 5.1 syntax of every TOC file | documented-current | Implemented | tests/run.py (syntax stage), HaploBox.toc |
| Key bindings compile, call an existing function, have a menu name | documented-current | Partial (F-F7) | tests/run.py:134-150 |
| Shipped files never read HB.Test | documented-current | Implemented | tests/run.py:103-122 |
| Every Blizzard touch point tagged with a contract | documented-current | Implemented for recognised touch kinds; blind spots in F-F4, F-F6, F-F8 | tests/blizzard/check.py; tests/run.py blizzard() |
| Patch check against a new UI source | documented-current (manual) | Partial (F-F3) | tests/blizzard/check.py:672-681; docs/code-rules.md:197-205 |
| Other addon's wire format pinned | documented-current | Implemented when the addon is installed; skipped in the audited run (F-F9) | tests/run.py:191-204; tests/wire/spyguildkos.md |
| Behaviour tests in a fresh state per test | documented-current | Implemented, 2046 tests | tests/run.py:172-181 |
| A switched-off module registers nothing (S-5) | documented-current | Implemented | tests/test_cold_load.lua; tests/test_dependencies.lua |
| The owner's saved files load with nothing lost (S-9) | documented-current | Implemented | tests/test_saved_fixtures.lua; tests/fixtures/savedvariables |
| Handler errors fail a test | implied-current | Missing (F-F1) | Core.lua:1934-1948; tests/stubs.lua:1516-1528 |
| Combat lockdown and secret values modelled | implied-current | Partial (F-F2, F-F5) | tests/stubs.lua:1703-1721 |
| Flight data regenerated from sources | documented-current | Implemented, no sanity floor (F-F14) | tools/flight_data.py; FlightData.lua header |
| README pictures rendered from code | documented-current | Implemented, layout numbers copied by hand (F-M6) | docs/render_docs.py |
| Third-party attribution | documented-current | Implemented | Licenses/; FlightData.lua header; Training/*.lua headers; Supplies.lua:5-8; README.md:528-536 |
| Lint of Python and PowerShell tooling (S-30) | planned (open question in docs/cleanup-audit-2026-12-09.md:210) | Missing (F-F13) | none |

## 4. Findings register

Counts: Critical 0, High 0, Medium 6, Low 8.

### F-F1: An error in an event, message or callback handler never fails a test

- **Severity · gap type · category:** Medium · Missing · testing (fail closed)
- **Location:** Core.lua:1934-1948 (event dispatcher), Core.lua:746-751 (notify), Core.lua:158 (debug); tests/stubs.lua:1516-1528 (fire); tests/test_dependencies.lua:15-21
- **Expected vs actual:** Expected: a Lua error raised by shipped code during a test fails that test. Actual: the core calls every event handler, module event handler, claim and callback under pcall and passes the error only to debug(), which prints only while HB.db.debug is set. The stub's fire() calls the frame's OnEvent script, so the error stays inside the core. Addon messages arrive as an event and take the same path. A test whose handler throws continues, and every assertion of the form "nothing changed", "nothing sent" or "nothing printed" then passes.
- **Standard entry:** S-31 (a green run that checked nothing); concrete failure below.
- **Root cause:** The harness has no channel for errors the core isolates, and the core has no error channel other than the debug print.
- **Evidence:** Only 8 of 88 test files ever log in with debug = true (test_dependencies, test_frame, test_loot, test_minimap, test_modules, test_nodes, test_options_window, test_protocol). test_dependencies is the only systematic net: it fires a fixed list of 20 events and 5 messages per module set and scans the printed lines for ".lua:<line>:". Negative assertions that would pass on a crash include tests/test_protocol.lua:38-53 (malformed M| messages: "team unchanged") and the "the gossip stays" cases of tests/test_gossip.lua. A module whose OnEnable throws prints "module <id> did not start" (Core.lua:1783-1799) and the test also continues.
- **Reproduction:** Scratch test under the real stubs and all TOC files: log in with debug off, replace UnitPowerType with a function that errors, fire UNIT_POWER_UPDATE, then make HB.Norm error and deliver "F|S|Haplo" from a team member; assert that nothing was printed and that an error handler set with seterrorhandler was not called. The test passes.
- **Confidence:** Confirmed.
- **Impact:** A regression that makes a handler throw is caught only when a test asserts a positive effect of that same handler. Sender-gate and privacy tests (S-7, S-8) are mostly negative assertions, so they are the least protected. In the game the same errors are shown only under /hb debug; the AfterCombat path (Core.lua:1869-1872) does pass its errors to geterrorhandler(). Whether the Error catcher part should see them is a question for the core unit.
- **Recommended correction:** Give the dispatcher and notify one error sink that calls geterrorhandler() (as AfterCombat does) and keep the debug line; in stubs.lua make the default error handler record the error in W; in run.py fail a test when W holds an unexpected error (a test that expects one clears it). No per-test change is needed.
- **Effort:** S. **Regression risk:** Low to Medium: existing tests that provoke an error on purpose (test_frame "unit-event errors show under /hb debug", test_gossip "the quest count cannot be read") must mark it as expected.

### F-F2: The stub's combat lockdown covers 10 methods and never a game frame

- **Severity · gap type · category:** Medium · Partial · testing (stub fidelity)
- **Location:** tests/stubs.lua:1703-1721
- **Expected vs actual:** Expected: a test with W.combat = true fails when shipped code calls a protected method on a protected frame (S-3). Actual: a frame is protected only when it was made from a template whose name contains "Secure", or has such a parent; only Show, Hide, SetShown, SetPoint, ClearAllPoints, SetAllPoints, SetSize, SetParent, SetAttribute and SetFrameLevel raise. Every other method is allowed in combat, and frames that stand in for the game's own protected frames are never protected.
- **Standard entry:** S-3.
- **Root cause:** The model was grown from the cases the tests needed; it is not derived from the client's list.
- **Evidence:** The UI source's API documentation marks 64 widget methods "IsProtectedFunction = true" (for example SetFrameStrata, SetScale, EnableMouse, SetWidth in Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua, SimpleScriptRegionAPIDocumentation.lua and SimpleScriptRegionResizingAPIDocumentation.lua). Methods on that list that the stub does not guard and that shipped code calls (any receiver): SetWidth 62 sites, SetHeight 51, EnableMouse 44, SetFrameStrata 29, RegisterForClicks 18, SetEnabled 18, SetClampedToScreen 14, SetScrollChild 14, SetScale 8, StopMovingOrSizing 6, EnableMouseWheel 6, SetVerticalScroll 5, SetID 4, StartMoving 3, EnableKeyboard 2.
- **Reproduction:** Scratch: CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate"), W.combat = true; Show and SetAttribute raise, SetWidth, SetHeight, SetScale, SetFrameStrata and EnableMouse do not. MinimapCluster:Hide() in combat does not raise.
- **Confidence:** Confirmed for the stub. Whether shipped code has such a call on a protected frame in combat was not assessed in this unit (Unable to verify here; the frame units own that question).
- **Impact:** 39 test files set W.combat = true; their "in combat nothing moves" results hold only for the ten modelled methods on HaploBox's own secure frames. A resize, scale, strata or mouse change of a secure button in combat, or any change to a protected game frame, passes the suite and is blocked in the game.
- **Recommended correction:** Take the method list from the documentation the check already loads (one generated Lua table of the IsProtectedFunction names, written by check.py --update next to pins.json) and let the stub guard exactly those; add a W flag or a name list for the protected game frames the tests create. State the remaining limit in the run.py docstring.
- **Effort:** M. **Regression risk:** Medium: the stricter model may fail existing tests, each of which is then either a real defect or a test that must leave combat first.

### F-F3: The patch check silently leaves 198 of 515 game names unpinned, and the rules say it pins them

- **Severity · gap type · category:** Medium · Partial and Doc Drift · tooling (patch-day traceability)
- **Location:** tests/blizzard/check.py:672-681; docs/code-rules.md, "Blizzard touch points" (lines 152-205)
- **Expected vs actual:** Expected (docs/code-rules.md: the patch check "finds and pins them itself"): every game name the code reads is pinned or reported as not found. Actual: in pin_all a name that is used by the code but is neither an API documentation entry nor found in the UI source is skipped with "continue" unless a contract lists it as a whole symbol; nothing is printed.
- **Standard entry:** S-15, S-31.
- **Root cause:** Engine-provided functions and strings have no Lua definition in the UI source, so there is nothing to hash; the code path treats "not found" as "nothing to do" instead of reporting it once for a hand check.
- **Evidence:** 198 of the 515 read_globals in .luacheckrc are in neither pins.json section. About 44 are C_ namespaces whose members are pinned separately; about 150 are engine functions and global strings, among them GetNumGroupMembers, InCombatLockdown, CreateFrame, GetLootMethod, TakeTaxiNode, UnitBuff and UnitDebuff. UnitBuff and UnitDebuff appear nowhere in the 3,365 loaded UI source files (code or documentation); shipped code calls them guarded at Party.lua:706-708 and Auras.lua:38. The same gap applies to widget methods without a documentation entry: AddDoubleLine, NumLines, SetAction, SetBagItem, SetInventoryItem, SetItemByID, SetSpellByID (for example Bags.lua:823, Cheapest.lua:184, ActionBars.lua:492), although the rules say the check "pins every widget method our code calls".
- **Reproduction:** Compare .luacheckrc read_globals with the keys of pins.json "symbols" and "globals" (scratch script; counts above).
- **Confidence:** Confirmed.
- **Impact:** A client patch that removes or renames one of these names produces no line in the patch check. For a guarded call the feature goes quiet; for an unguarded one the first use raises in the game.
- **Recommended correction:** Make the skip visible: write the unpinnable names to a tracked list (as pinned.txt does for the pinned ones) and have the patch check print the list's size and any change to it; correct the two sentences in docs/code-rules.md to say that engine names without a Lua definition or documentation entry are listed, not pinned.
- **Effort:** S. **Regression risk:** Low.

### F-F4: A call to a widget method that does not exist passes every stage of the gate

- **Severity · gap type · category:** Medium · Partial · testing (stub fidelity)
- **Location:** tests/stubs.lua:797-802; tests/blizzard/check.py (widget method pinning)
- **Expected vs actual:** Expected: a misspelt or removed frame method fails somewhere before the game. Actual: the frame metatable returns a no-op for any missing key that starts with a capital letter; luacheck cannot check methods; the patch check pins a method only when the API documentation has an entry for it and stays silent otherwise (F-F3).
- **Standard entry:** S-31; concrete failure: "attempt to call method '<name>' (a nil value)" in the game only.
- **Root cause:** The no-op fallback keeps the stub small (about 60 methods are modelled); nothing bounds the fallback to names the client has.
- **Evidence:** Scratch: CreateFrame("Frame"):NoSuchMethodAtAll() returns without error under tests/stubs.lua.
- **Reproduction:** As above.
- **Confidence:** Confirmed for the stub; Strong inference for the gate as a whole (no stage was found that compares called method names with a list).
- **Impact:** The one class of error the syntax and behaviour stages exist to catch before a /reload is not caught for the largest API surface the addon uses.
- **Recommended correction:** Bound the fallback by names.txt (9,216 names the check already extracts from the UI source and documentation): the no-op is returned only for a method name on that list plus a short list of the undocumented methods from F-F3; any other name raises.
- **Effort:** S to M. **Regression risk:** Low: a failure it introduces is a real typo or a name to add to the short list.

### F-F5: Secret numbers do not behave as secrets in the stubs

- **Severity · gap type · category:** Medium · Partial · testing (stub fidelity)
- **Location:** tests/stubs.lua (issecretvalue, W.secrets); tests/test_rares.lua:19-32 documents the limit for one file only
- **Expected vs actual:** Expected: a test that marks a value secret fails when shipped code compares, adds, concatenates or indexes with it (S-2). Actual: a secret is any value listed in W.secrets. For a number (30 of the 34 secret set-ups in the tests) arithmetic, comparison, concatenation and use as a table key all succeed. For the table stand-in (4 set-ups) arithmetic raises, but ==, use as a table key and tostring do not.
- **Standard entry:** S-2.
- **Root cause:** Lua 5.1 numbers cannot carry a metatable per value; the tests use plain numbers because the code under test expects numbers.
- **Evidence:** Scratch: with W.secrets = { [42] = true }, 42 + 1, 42 > 1, 42 .. "" and t[42] run without error.
- **Reproduction:** As above.
- **Confidence:** Confirmed.
- **Impact:** These tests prove that the code asks issecretvalue and takes the guarded branch when it does. They cannot prove that no unguarded use remains on another path, which is the failure S-2 describes. The documentation's general sentence ("The stubs model what the code expects, not what a client does", docs/compliance.md) does not tell a reader that secret-value tests have this limit.
- **Recommended correction:** Add one helper in tests/helpers.lua that returns a userdata or table stand-in whose metatable raises on arithmetic, comparison (__lt, __le), concatenation, length, index and call, registers it in W.secrets, and use it where the value only passes through; keep number secrets only where the code needs a number after the guard. Write the remaining limit (== and table keys cannot be trapped in Lua 5.1) once in helpers.lua.
- **Effort:** M. **Regression risk:** Low.

### F-F6: A write to a game table is hidden from the lint and from the touch-point check

- **Severity · gap type · category:** Medium · Incorrect · tooling (inline suppression)
- **Location:** Chat.lua:303-320 (luacheck: push ignore 122 at :309, pop at :319); .luacheckrc:34
- **Expected vs actual:** Expected (S-4): no writes to game tables; (S-15): a touch point carries a "blizzard:" tag and a contract. Actual: stickyTypes() writes ChatTypeInfo[t].sticky (0, then the saved value back) under an inline suppression of warning 122. No contract names ChatTypeInfo, the lines carry no tag, and the coverage check does not see a field write to a game table as a touch.
- **Standard entry:** S-4, S-11, S-15.
- **Root cause:** check.py recognises frames, hooks, templates and mixins as touches, not plain game tables; the lint warning that would have raised the question was suppressed at the site.
- **Evidence:** The game reads the field at Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua:442 ("if ( ChatTypeInfo[type].sticky == 1 )"). The only other inline suppression in shipped Lua is Profiles.lua:58, a write to HaploBox's own saved table.
- **Reproduction:** grep "luacheck:" over shipped Lua; grep ChatTypeInfo over tests/blizzard/contracts.json (no hit).
- **Confidence:** Confirmed for the rule breach and the missing tag. Weak inference for a visible effect: the edit box reads an addon-written value, which taints that code path; no blocked action was demonstrated.
- **Impact:** The one deliberate exception to S-4 found in this unit is invisible to the patch check, so a change to how the client reads or stores sticky types would not be reported.
- **Recommended correction:** Either record the exception (a contract for ChatTypeInfo with the edit box file as its symbol, the tag on Chat.lua:303, and the reason beside the suppression), or drop the write if the chat unit finds a route without it. Teach check.py that an assignment through a read_global table is a touch.
- **Effort:** S. **Regression risk:** Low.

### F-F7: The bindings check verifies only direct HaploBox functions

- **Severity · gap type · category:** Low · Partial · tooling
- **Location:** tests/run.py:140; Bindings.xml (HAPLOBOX_UNLOCK at :23, HAPLOBOX_GUIDE_ARROW, HAPLOBOX_STREAMER, HAPLOBOX_STREAMER_TEAM, three CLICK bindings)
- **Expected vs actual:** Expected (run.py docstring: every key binding must "call an existing function"). Actual: the pattern "HaploBox\.(\w+)\(" matches a function directly on the addon table. Four of 18 bindings call a nested function (HaploBox.Unlock.Toggle, HaploBox.GuideArrow.Toggle, HaploBox.Streamer.Toggle, HaploBox.Streamer.ToggleTeam) and are not checked; the three CLICK bindings have empty bodies, so the button they name is not checked either.
- **Standard entry:** S-31.
- **Root cause:** The pattern predates the nested module tables.
- **Evidence:** The four targets exist today at file scope (Unlock.lua:751, GuideArrow.lua:585, Streamer.lua:112 and :120), so there is no live defect.
- **Reproduction:** Rename HB.Streamer.Toggle in a scratch copy: the bindings stage still prints "ok".
- **Confidence:** Confirmed (pattern and binding bodies); the scratch rename was reasoned from the pattern, not executed.
- **Impact:** A renamed nested function leaves a dead key with a green run.
- **Recommended correction:** Run each binding body in the fresh Lua state the stage already has, after a login with every module on, and fail on an error; for CLICK bindings check that the named button exists.
- **Effort:** S. **Regression risk:** Low.

### F-F8: The rule that a hooked game function is listed under "called" is not enforced

- **Severity · gap type · category:** Low · Partial · tooling
- **Location:** tests/blizzard/check.py (contract checks); docs/code-rules.md, "Blizzard touch points"; Skins.lua:147-148 and :208, Skins/Character.lua:78, :85 and :110, Skins/Quest.lua:129, Chat.lua:183, QuestLog.lua:380-381
- **Expected vs actual:** Expected (code-rules: "A new hooksecurefunc on a game function lists it under called", so that the patch check reports a function the game no longer calls). Actual: of 45 hooksecurefunc sites, 22 hook a name that no contract lists under "called". Ten of them are game functions or mixin methods listed only under "symbols": PanelTemplates_SelectTab, PanelTemplates_DeselectTab, SetPaperDollBackground, QuestInfo_Display, FCFTab_UpdateColors, QuestMapFrame_ShowQuestDetails, QuestMapFrame_OpenToQuestDetails and three mixin methods. For these the "NOT CALLED" report cannot fire.
- **Standard entry:** S-15.
- **Root cause:** The coverage check verifies that a tag exists, not that the contract's lists match what the tagged lines do. The same looseness shows elsewhere: 40 of 411 touches sit under a contract that does not list the touched name (the name is then pinned automatically), and 7 tags span 50 lines or more (the largest 102 lines, QuestLog.lua:239).
- **Evidence:** Scratch script over check.py's own tokenizer and contracts.json. All ten functions are defined and called in build 71346.
- **Reproduction:** As above.
- **Confidence:** Confirmed.
- **Impact:** A patch that keeps one of these functions but stops calling it turns the hook into dead code without a report.
- **Recommended correction:** In coverage mode, fail when the first argument of a hooksecurefunc on a global or mixin is missing from the "called" list of the contract its tag names.
- **Effort:** S. **Regression risk:** Low (ten contract entries to add).

### F-F9: Four places where a check passes without having checked

- **Severity · gap type · category:** Low · Partial · tooling (fail closed)
- **Location:** tests/run.py:191-204; tests/run.py:172-181; tests/blizzard/check.py:233-238; tests/stubs.lua:46-56
- **Expected vs actual:**
  1. Wire pin: the "sha256:" line of tests/wire/spyguildkos.md is used only when the other addon is installed. With the addon absent, a missing or malformed line still prints SKIP; with it present, a malformed line is an AttributeError traceback instead of a FAIL. The audited run skipped this stage, so the pin was not exercised.
  2. Behaviour: there is no floor. An empty glob prints "0 of 0 behaviour tests passed" and returns 0; a test file that registers no test passes.
  3. xml_elements returns nothing on ET.ParseError, so a shipped XML file that does not parse contributes no touch points and no failure in this check. No file fails today.
  4. The hooksecurefunc stub returns silently when the target is not a function, so a hook on a name the stubs do not define is neither installed nor reported.
- **Standard entry:** S-31.
- **Root cause:** Each is an early return written for convenience.
- **Evidence:** Source lines cited; log line "SKIP wire spyguildkos".
- **Reproduction:** By reading; item 4 by scratch (hooksecurefunc("NoSuchFunction", function() end) returns nothing).
- **Confidence:** Confirmed (1 to 3 by reading, 4 by execution). The client's behaviour for item 4 was not looked up (Unable to verify from the UI source, which does not contain hooksecurefunc's implementation).
- **Impact:** Low today; each is a way for a later mistake to stay green.
- **Recommended correction:** Validate the pin line before the installed check; fail when a test file yields no test; raise on an XML parse error; make the stub raise for a missing target unless the test declares the function absent.
- **Effort:** S. **Regression risk:** Low; item 4 may expose tests that load a module without the game function it hooks.

### F-F10: README's module table omits five parts and names one differently

- **Severity · gap type · category:** Low · Doc Drift · documentation
- **Location:** README.md:278-328
- **Expected vs actual:** Expected: the table lists every part with its default. Actual: Guides (Guide.lua:18), Escort readiness (Escorts.lua:13), Team quest state (TeamQuests.lua:16), Quest objectives on tooltips (QuestTips.lua:8) and Quest pins (QuestPins.lua:36) are missing. The row "Free-for-all loot" describes the module titled "Loot" (Loot.lua:13). The 49 rows that are present all match their NewModule default.
- **Standard entry:** S-16 (docs say what the code does now).
- **Root cause:** The table is maintained by hand; nothing compares it with HB.modules.
- **Evidence:** Scratch comparison of the table with the NewModule declarations.
- **Reproduction:** As above.
- **Confidence:** Confirmed.
- **Impact:** A user cannot find five switches from the manual.
- **Recommended correction:** Add the rows; add one behaviour test that reads README.md and fails when a module title or default is missing from the table (ADDON_SOURCE already gives tests file text; README needs the same).
- **Effort:** S. **Regression risk:** None.

### F-F11: code-rules names two files that do not exist; run.py's docstring miscounts its stages

- **Severity · gap type · category:** Low · Doc Drift · documentation
- **Location:** docs/code-rules.md:34 ("OwnDialog.lua") and :42 ("OwnTrainer.lua"); tests/run.py:5 ("Three stages")
- **Expected vs actual:** The helper table's "Where" column names files removed with the own windows (roadmap plan 9, retired 2026-12-14). The claim rows themselves are still valid (RegisterClaim is used by Quests.lua and Gossip.lua; TrainAll by Vendor.lua). The run.py docstring lists three numbered stages and two "Also" lines; the script runs seven checks and the review checklist (docs/code-rules.md:211-212) lists six.
- **Standard entry:** S-14, S-16.
- **Root cause:** The orphan search after the removal did not cover the "Where" column.
- **Evidence:** Markdown path check over the copy.
- **Confidence:** Confirmed.
- **Impact:** Minor misdirection.
- **Recommended correction:** Remove the two names; renumber the docstring.
- **Effort:** S. **Regression risk:** None.

### F-F12: .luacheckrc carries 29 names shipped code no longer uses, and two duplicates

- **Severity · gap type · category:** Low · Incorrect · tooling
- **Location:** .luacheckrc (read_globals; duplicates PlayerSpellsUtil and PlayerSpellsFrame_LoadUI at lines 33 and 74; comment at lines 14-15 sits away from what it describes)
- **Expected vs actual:** Expected: the allow-list equals the game names shipped code reads, so that the lint flags a misspelt or newly removed name. Actual: 29 entries are not used as an identifier in any shipped Lua file: ADD, ALL, AddonList, AutoEquipCursorItem, CLASS, COLLECTIONS, C_PaperDollInfo, C_VignetteInfo (used only as a string key), CloseLoot, GetInventoryItemBroken, GetInventoryItemCooldown, GetInventoryItemEquippedUnusable, GetInventoryItemQuality, GossipFrame, HandleModifiedItemClick, IsInventoryItemLocked, MountJournal, PET, PetJournal, PickupInventoryItem, QuestInfo_Display (string only), SetItemButtonNormalTextureVertexColor, SetItemButtonTextureVertexColor, SetOverrideBinding, SocketInventoryItem, TRAIN, ToyBox, UnitHasRelicSlot, UnitUsesAmmo.
- **Standard entry:** S-11, S-14.
- **Root cause:** Names are added by hand with a feature and not removed with it (most of the 29 belonged to the retired own windows); the list is unsorted, which hides duplicates.
- **Evidence:** Scratch tokenizer pass over the TOC files.
- **Confidence:** Confirmed (a name read only through _G["..."] counts as unused here, which is correct for the lint).
- **Impact:** A stale entry is a name the lint will accept in new code although nothing pins it. Short names such as ADD, ALL, CLASS, PET and TRAIN are plausible typos or shadowing candidates.
- **Recommended correction:** Remove the 29 and the duplicates, sort the list, and add a step to the lint stage that fails on a read_global no shipped file uses.
- **Effort:** S. **Regression risk:** Low (the lint run shows any entry that was needed after all).

### F-F13: Python and PowerShell tooling has no linter and the gap is recorded only as an open question

- **Severity · gap type · category:** Low · Missing · tooling
- **Location:** tests/run.py, tests/blizzard/check.py (835 lines), tests/blizzard/test_check.py, tools/flight_data.py, docs/render_docs.py; desk/*.ps1
- **Expected vs actual:** Expected (S-30): ruff and PSScriptAnalyzer run, or the gap is recorded. Actual: no ruff configuration (no pyproject.toml, ruff.toml or setup.cfg) and no PSScriptAnalyzer settings file are tracked; run.py lints Lua only. The gap appears as open question 3 in docs/cleanup-audit-2026-12-09.md:210 and as "unchanged" in docs/cleanup-audit-2026-12-10.md:11; docs/code-rules.md and the review checklist do not mention it.
- **Standard entry:** S-30.
- **Confidence:** Confirmed (absence of configuration and of a call). Neither linter was run for this review, by instruction, so the number of findings they would report is unknown.
- **Impact:** check.py gates every change and has only its own self-test.
- **Recommended correction:** Add a minimal ruff configuration and a lint call in run.py with the same missing-tool rule as luacheck; record the PowerShell decision in docs/code-rules.md.
- **Effort:** S. **Regression risk:** Low.

### F-F14: tools/flight_data.py can overwrite FlightData.lua with empty tables

- **Severity · gap type · category:** Low · Partial · tooling
- **Location:** tools/flight_data.py (main, called at import)
- **Expected vs actual:** Expected: a generator that replaces a shipped data file refuses an implausible result. Actual: the script fetches from two network sources and writes whatever it parsed; a response that yields no rows produces a syntactically valid file with empty tables. main() runs at import, so the module cannot be imported for a test.
- **Standard entry:** S-31 by analogy; concrete failure: flight times and the flight bar silently lose their data after a regeneration.
- **Confidence:** Strong inference (by reading; not run, because it needs the network and writes into the tree).
- **Impact:** Caught only if the owner reads the diff; the behaviour tests that use flight data would catch part of it.
- **Recommended correction:** Guard main() with the usual __name__ check and exit with an error when a table has fewer rows than a stated floor.
- **Effort:** S. **Regression risk:** None.

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Limits |
|---|---|---|---|---|
| Stack idioms | Good | run.py, check.py, stubs.lua, helpers.lua read in full | Python uses pathlib, re, expat and lupa plainly; Lua stubs are idiomatic 5.1 | flight_data.py and render_docs.py not run |
| Dead and stale code | Acceptable | stubs.lua, .luacheckrc by script | Duplicate frameMethods.HookScript (stubs.lua:602-606 replaced at :1289-1293); 29 stale read_globals (F-F12) | Stub globals not re-checked one by one (done in the 2026-12-09 audit) |
| Stale assumptions | Needs work | Stub model against UI source documentation | F-F2, F-F4, F-F5 | Only the documented protected-method list was compared |
| Duplication | Good | Test helpers, 14 tests in full | Shared set-up lives in helpers.lua (login, party, standardTeam, addon, advance) | Local set-up functions per test file were sampled, not compared pairwise |
| Parallel paths | Good | run.py stages, check.py modes | One runner, one checker with two modes | |
| Over-engineering | Acceptable | check.py | 835 lines with its own tokenizer and self-test for a hand-run patch check; justified by S-15, but F-F3 and F-F8 show the precision is uneven | |
| Under-structure | Acceptable | stubs.lua | 1,722 lines in one file mixing API stubs, the frame model and test helpers (checkWindowDrag, :1557-1581) | |
| Unsafe or incomplete code | Needs work | Fail-closed review of run.py and check.py | F-F1, F-F9; lint stage itself is fail-closed (run.py:57-87) | Suite not run |
| Deprecated or removed APIs | Acceptable | read_globals against pins and UI source | UnitBuff and UnitDebuff are absent from the UI source and unpinned (F-F3), guarded at their two call sites | Engine-side existence cannot be checked from the UI source |
| Modularity and coupling | Acceptable | HB.Test use by script | 112 HB.Test hooks in shipped code, 883 reads in 59 of 88 test files; enforced one-way by run.py:103-122 | Not judged hook by hook |
| Folder layout and domains | Acceptable | Tree | tests/, tools/, docs/plans/<plan>/ are clear; docs/ mixes eight dated audit reports with living documents; docs/render_docs.py is a tool outside tools/ | |
| Naming | Good | Test names in 14 files | Test names state the behaviour and the condition in plain words | |
| Comments and docstrings | Acceptable | stubs, helpers, 14 tests | Limits are stated where known (helpers.lua:8-12, test_rares.lua:19-21); review IDs and history in test comments (F-M4) | |
| Documentation quality | Acceptable | 60+ README and code-rules claims checked against code | Numeric claims, slash words, options pages and defaults all matched; drift in F-F10, F-F11 and the two patch-check sentences (F-F3) | roadmap.md, design-notes.md and plans sampled only |
| Consistency | Good | Tests | One assertion style (eq, assert), one world table, one login path | |
| Generated-code smells | Good | Tests and tooling | No placeholder tests or assertion-free bodies beyond the two smoke tests in test_dependencies, which are deliberate | Sampled 14 of 88 files in full |

### Maintainability findings

**F-M1** · Check: Unsafe or incomplete code · Location: tests/stubs.lua:1516-1528 · Observation: fire() walks the frames with pairs, so the order in which frames receive one event is not the registration order and can differ between runs of different Lua builds. · Rule: deterministic tests. · Cost: an order-dependent defect can pass or fail by table layout. · Labels: testing. · Suggested change: keep frames in a list in creation order and iterate it. · Effort: S · Benefit: Medium · Regression risk: Low.

**F-M2** · Check: Stale assumptions · Location: tests/stubs.lua (C_Timer.NewTicker, OnUpdate); tests/run.py docstring · Observation: tickers are recorded and not run by advance() (14 NewTicker sites in shipped code; 5 tests reach into W.tickers and call fn by hand), OnUpdate scripts are not driven by advance() (21 shipped sites), UnitInParty, UnitIsConnected and UnitInRange return constants, and reloadUI keeps old hooks. Only the last is written down (helpers.lua:11-12). · Rule: S-31 spirit: say what the harness cannot catch. · Cost: a reader takes a green suite as covering periodic work. · Suggested change: one "What the stubs do not model" block at the top of stubs.lua covering these, F-F2, F-F4 and F-F5; the run.py docstring points to it. · Effort: S · Benefit: Medium · Regression risk: None.

**F-M3** · Check: Dead and stale code, Under-structure · Location: tests/stubs.lua:602-606 and :1289-1293; :1557-1581 · Observation: HookScript is defined twice (the first is dead); test helpers such as checkWindowDrag live in the stub file instead of helpers.lua. · Rule: S-14. · Suggested change: delete the first definition; move the helpers. · Effort: S · Benefit: Low · Regression risk: Low.

**F-M4** · Check: Comments and docstrings · Location: tests/test_frame.lua:1-2, tests/test_protocol.lua:1-2, tests/test_automation.lua (28 hits for F-n, M-n); tests/test_feedback.lua:1; tests/helpers.lua:50-53 ("tests written before the starter profiles per role") · Observation: test comments cite findings of a past review and describe history. Shipped Lua, XML, TOC and desk sources are clean (no R/P/D numbers, no "subject" or "box" labels). · Rule: S-16 applies to shipped files and docs; the owner's comment rules apply to all code. · Suggested change: replace the IDs with the behaviour they stand for; in helpers.lua state what the defaults are, not when tests were written. · Effort: S · Benefit: Low · Regression risk: None.

**F-M5** · Check: Folder layout and domains · Location: docs/ · Observation: eight cleanup audits and one code review (about 180 KB) sit beside the living documents, and there is no index saying which documents are current rules and which are dated records; docs/design-notes.md keeps "Built (offline, 2026-11-17)" status sections for parts that have since shipped. · Suggested change: move dated reports to docs/reviews/, add a five-line index to README's development section, trim design-notes status lines to the current state. · Effort: S · Benefit: Medium · Regression risk: None (update the paths roadmap.md cites).

**F-M6** · Check: Duplication · Location: docs/render_docs.py · Observation: the script copies team frame layout numbers from Party.lua with a "change both together" note, depends on Windows font paths and takes no arguments. · Suggested change: none required while the pictures are rarely rendered; if they are refreshed, read the numbers from Party.lua. · Effort: S · Benefit: Low · Regression risk: None.

**F-M7** · Check: Modularity and coupling · Location: tests/test_frame.lua:36-47 and similar · Observation: some tests replace an exported function (HB.LayoutPartyFrame) to count calls, and 59 test files read HB.Test internals. The coupling is deliberate and enforced one-way, but it means a refactor of internals touches many tests. · Suggested change: none now; prefer observable frame state in new tests. · Effort: n/a · Benefit: Low.

The three maintainability items with the best return are F-M2 (write the harness limits down in one place), F-M1 (deterministic event order) and F-M5 (separate dated reports from living documents).

## 6. Testing assessment

**What the tests exercise well.** The 14 files read in full assert observable outcomes: messages sent (channel, target, text), printed lines, frame state, saved tables. Hostile and malformed input is covered for the team protocol (tests/test_protocol.lua: non-leader, outsider, whisper channel, duplicate names, wrong leader). Timing behaviour is tested through advance() with boundary values (assembler idle and life limits, whisper relay windows, throttled sends). tests/test_cold_load.lua instruments CreateFrame, hooksecurefunc, the frame metatable and the module registry and proves for every module that switching it off registers nothing (S-5); tests/test_dependencies.lua runs each module off alone and all off. tests/test_saved_fixtures.lua loads the owner's real saved files (S-9). Each test has a fresh Lua state, so there is no order dependence between tests; within a file, module-level stubs (for example tests/test_feedback.lua:3-9) are re-run with the file for each test.

**What the harness cannot catch.**

- Errors inside handlers the core isolates (F-F1).
- Protected calls in combat beyond ten methods on HaploBox's own secure frames (F-F2).
- A call to a method the client does not have (F-F4).
- Unguarded use of a secret number (F-F5).
- Taint, drawing, real event order, server behaviour (stated in the run.py docstring).
- Periodic work: tickers and OnUpdate handlers run only when a test calls them by hand (F-M2).
- Anything about another addon's wire format on a machine where that addon is not installed (F-F9).
- Engine functions that a patch removes (F-F3), because the patch check has nothing to compare.

The documentation states the general limit in two sentences (run.py docstring; docs/compliance.md). It does not state the specific limits above.

**Missing test or check per finding.**

| Finding | Check that would catch it |
|---|---|
| F-F1 | Runner fails a test on any error recorded by the stub error handler; self-test: a handler that throws must fail |
| F-F2 | Stub guards the documented protected-method list; self-test: SetScale on a secure button in combat raises |
| F-F3 | Patch check prints and tracks the unpinnable names; self-test in test_check.py for a used name with no source |
| F-F4 | No-op fallback bounded by names.txt; self-test: an unknown method raises |
| F-F5 | Helper for a raising secret stand-in, used by the secret tests |
| F-F6 | check.py treats a field write through a read_global table as a touch |
| F-F7 | Bindings stage executes each body after a login |
| F-F8 | Coverage mode compares hooksecurefunc targets with "called" |
| F-F9 | Pin line validated first; zero tests in a file is a failure; XML parse error raises |
| F-F10 | Test comparing README's module table with HB.modules |
| F-F11 | Path check over docs in run.py (file names in backticks must exist, with an allow-list for Blizzard files) |
| F-F12 | Lint stage fails on an unused read_global |
| F-F13 | ruff call in run.py |
| F-F14 | Row-count floor in the generator |

## 7. Coverage ledger

| File or group | Status | Note |
|---|---|---|
| tests/run.py | read | |
| tests/blizzard/check.py, test_check.py | read | Also executed through scratch imports (no writes) |
| tests/blizzard/contracts.json, pins.json, pinned.txt, names.txt | traced | Loaded by script; not read entry by entry |
| tests/stubs.lua, tests/helpers.lua | read | Behaviour probed in scratch Lua states |
| tests/test_*.lua, 14 files named in section 1 | read | |
| tests/test_*.lua, other 74 files | sampled | By script: counts of assertions, HB.Test reads, secret and combat set-ups, debug logins, comment IDs |
| tests/wire/spyguildkos.md | read | Hash not compared (addon not installed in the audited run) |
| tests/fixtures/savedvariables/ | sampled | README and follower-character.lua read; leader.lua and follower.lua not examined (owner data, exercised by the test) |
| .luacheckrc, .gitignore | read | |
| HaploBox.toc, Bindings.xml | read | As inputs to the checks |
| tools/flight_data.py | read | Not run (network, writes into the tree) |
| docs/render_docs.py | read | Not run |
| README.md | read | Over 60 claims checked against code |
| docs/code-rules.md | sampled | Rules, touch-point section and checklist read; helper table checked by script |
| docs/compliance.md, docs/item-data.md | read | compliance.md: remote-action table not re-verified row by row against the comm handlers (27 registered kinds); item-data.md not verified against Items.lua and ItemSync.lua |
| docs/roadmap.md | sampled | Program rules, plan table, backlog; decision log, lessons and change log not examined |
| docs/design-notes.md, docs/fork-integration.md | sampled | Headings and file references only |
| docs/plans/ (9 plans, about 70 files) | sampled | Structure only; plan content not examined |
| docs/code-review-2026-12-04.md, docs/cleanup-audit-*.md | sampled | Searched to avoid repeating recorded items |
| LICENSE, Licenses/, Sounds/README.txt | read | Training/*.lua compared with the WhatsTraining clone at 59763c2 (identical apart from the header); similarity scan against the reference addons found no other copied block. MinimapMath.lua:8-9 holds the same minimap radius constants as one reference addon (game facts, not code). Licenses/InFlight-LICENSE.txt lacks the "used by" preface the other two files have |
| concept/ | not examined | Images and an archive folder; no claims to verify |
| docs/*.png | not examined | Rendered pictures |
| Shipped Lua (99 files), Skins/, Training/ | traced | Only for the mechanical checks above (plan labels, read_globals, hooks, protected-method call counts, inline lint comments, licence headers); behaviour belongs to the other units |
| desk/ | sampled | grep for plan labels and for linter configuration only; no build, by instruction |
