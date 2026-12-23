> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Tests, tooling and release engineering: DaylightUI 3.0.4 vs HaploBox

Read-only study. THEIRS = D:/repos/DaylightUI (all rights reserved: techniques are described in my own words, only file:line and identifiers are cited). OURS = the HaploBox tree. Nothing of theirs was run. Items I inferred but did not check are marked UNVERIFIED.

Sizes, for scale: theirs has 340 files in tests/ (293 test_*.lua, about 286k lines with the 11.7k-line release snapshot), about 10,000 `T.test(` call sites (grep count; loops make the true number differ), a 6,049-line fake game (tests/stub.lua). Ours has 99 test_*.lua files (39.6k lines, about 2,140 tests), a 1,795-line stub (tests/stubs.lua), a 322-line runner (tests/run.py) and an 880-line touch-point checker (tests/blizzard/check.py).

---

## 1. Inventory: what THEIRS does

### Runner (tests/run.lua)
| Feature | Where |
|---|---|
| LuaJIT runner, hand-kept ordered list of test files | tests/run.lua:172-179 |
| Assertion kit as a global table (eq, near, rgb, truthy, falsy, isnil, errors, noerror, deq, count) | tests/run.lua:104-160 |
| Name filter (substring), `--one`, `--only a b`, `--all`, `--par` | tests/run.lua:1-7, 186-207 |
| SLOW set: every-combination sweeps skipped unless `--all` or named | tests/run.lua:180-185 |
| Parallel mode: one child process per test file, worker pool, results re-ordered, failures first and the count last | tests/run.lua:209-300 |
| Work claiming by renaming a ticket file, so two workers never take one file | tests/run.lua:77-93 |
| Machine-wide throttle on Windows: named mutexes per slot, plus one mutex that queues whole-suite runs | tests/run.lua:13-17, 59-76, 232-241 |
| Slot count = 3 per 8 logical cores, minimum 2; children at low priority | tests/run.lua:20-26, 259 |
| Real CPU seconds per file via GetProcessTimes; a file over 60 CPU s fails the parallel run unless it is in SLOW | tests/run.lua:44-57, 283-291 |
| Top-5 slowest files printed every run | tests/run.lua:292-297 |
| Serial mode restores the global table between files (snapshot/restore) | tests/run.lua:303-316 |
| Tests that need the private dev addon or private docs register conditionally (`T.devtest`, `T.dev`, `T.docs`) | tests/run.lua:165-170, 179 |
| GC pause raised to cut suite CPU | tests/run.lua:97-99 |

### Fake game (tests/stub.lua and friends)
| Feature | Where |
|---|---|
| Secret value = table with a metatable whose arithmetic, index, call, length and ordering metamethods raise; concat yields a new secret | tests/stub.lua:15-32 |
| Assert-only unwrap (`stub.Plain`, `stub.Text`) | tests/stub.lua:33-37 |
| Error sink: the game error handler appends to `stub.errors`; tests assert it stays empty | tests/stub.lua:43-45 |
| Widget metatable: an unknown capitalised method is a no-op only if the real client documents a method of that name, else nil (so a call fails as in game) | tests/stub.lua:172-187, tests/widget_api.lua:29-60 |
| Button-only methods are absent on a plain Frame | tests/stub.lua:166-171, 181 |
| Methods documented as refusing secret arguments raise when addon code passes a secret | tests/stub.lua:138-165, tests/widget_api.lua:32-46 |
| Caller provenance by source path: code under tests/ counts as the game (untainted), everything else as addon code | tests/stub.lua:119-123, 2311-2321 |
| Forbidden/locked objects: aura buttons made by the client and everything parented into them refuse addon calls while auras are restricted; each refusal is counted with its call site | tests/stub.lua:89-109, 124-137 |
| Combat lockdown: a guarded method raises an ADDON_ACTION_BLOCKED error when the frame, any descendant, or any frame anchored to it is protected | tests/stub.lua:488-517, 2955-2959 |
| Events: per-event listener lists in creation order; unit-event filters; a frame registering during a dispatch does not hear that dispatch (switchable) | tests/stub.lua:2376-2431, tests/test_stub_reuse.lua:29-50 |
| Event payloads turn secret for addon handlers when the API docs flag the event | tests/stub.lua:2366-2380, 5495-5509 |
| Automatic secret returns: every faked global function the docs flag is wrapped; fields flagged never-secret stay plain; nested structures follow their own flags | tests/stub.lua:5425-5539, tests/secret_api.lua:19-131 |
| Restriction states: combat, PvP match, map, chat lockdown, threat rules | tests/stub.lua:5425-5462 |
| .toc reader that understands per-locale file lines and cross-folder paths | tests/stub.lua:5577-5607 |
| Loader: each file compiled once per process, re-run per `stub.Load` for fresh locals | tests/stub.lua:5569-5576, 5621-5642 |
| Per-area fixture modules ("worlds"): abworld, ahworld, bookworld, cdmworld, charworld, craftworld, guildworld, lfgworld, mailworld, npcworld, questworld, socialworld, panelworld, hostile.lua, fake_pad*.lua, cooldown_sets.lua | tests/ (file list) |
| Seams exported for a sister addon's test suite (reset list, LoadFiles) | tests/test_stub_reuse.lua:1-27 |

### The game's own code inside the fake (tests/blizzard.lua, tools/fetch_blizzard.py)
| Feature | Where |
|---|---|
| Fetches a fixed list of Blizzard UI Lua/XML files plus every API-documentation file at one pinned commit of the public UI-source mirror; never committed | tools/fetch_blizzard.py:34-58, 176-193, .gitignore |
| Runs those files in a sandbox env: fake-game globals first, a small table of hand fakes, then an inert stand-in that answers everything and records each name reached | tests/blizzard.lua:7-15, 39-62, 164-191 |
| Private per-world copy of the game's globals so game helpers do not leak between tests | tests/blizzard.lua:227-240, 314-346 |
| "Running as the game" depth counter: inside it secrets read plain and protected frames may be touched; addon callbacks reached from it run tainted again | tests/blizzard.lua:246-280 |
| Minimal XML template reader: inherits, mixins, key-values, layers, child frames, animations, method scripts, OnLoad once at the end | tests/blizzard.lua:282-495 |
| Tests: the game's ActionButton code is run over every one of the addon's buttons, in and out of combat, with a positive control that proves the sweep can see the failure | tests/test_gamecode.lua:56-106 |
| Committed data snapshot of a game catalogue rebuilt from a public DB dump with `--cdm` | tools/fetch_blizzard.py:115-173 |

### Static guards
| Guard | Where |
|---|---|
| Line-pattern rules, each tied to a past breakage (12 rules) with a per-file allow-list | tests/test_guards.lua:39-119, tests/guards_allow.lua |
| Lua 5.1 "ambiguous syntax" detector (LuaJIT accepts it, the client does not) | tests/test_guards.lua:121-204 |
| Bare-pcall ratchet: per-file count must equal the allow-list number, up or down | tests/test_guards.lua:206-233 |
| Hook allow-list: every hooksecurefunc on an object method needs a reason | tests/test_guards.lua:235-263 |
| SetScript on a capitalised global that the file does not declare local | tests/test_guards.lua:265-279 |
| Module "parts" list vs the files that define them, and load order before Module.lua | tests/test_guards.lua:281-347 |
| Every .toc carries the core version | tests/test_guards.lua:349-359 |
| Every Media file named in code exists in git, with format holes treated as wildcards | tests/test_guards.lua:361-424 |
| Item tooltips must be routed through one wrapper (heuristic over enclosing function headers) | tests/test_guards.lua:426-500 |
| Windows that follow a game window must not also take Escape | tests/test_guards.lua:502-521 |
| Secret scans (4 source scans) | tests/test_secrets.lua:12-20, 107-170, 172-197, 199-209, 243-266 |
| Hygiene: temp markers, look rules, accidental globals via bytecode, tests-load-what-the-toc-loads, locale sinks, spelling, grey text, typed-in colours, brand colours | tests/test_hygiene.lua (all) |
| Static check for panel-manager calls that target client windows | tests/test_panel_taint.lua:388 |

### Performance guards
| Guard | Where |
|---|---|
| Idle OnUpdate census with an allow-list of (file, count, reason) | tests/test_lag.lua:13-25, 33-46, 72-88 |
| Lua-instruction budget per idle frame (solo, in a fight) | tests/test_lag.lua:26-27, 48-61, 89-95 |
| Ticker interval floor (0.1 s) | tests/test_lag.lua:28, 169-182 |
| Per-tick instruction budget for the one shared fade ticker; grouped vs ungrouped cost ratio | tests/test_lag.lua:184-242 |
| "Costs nothing when nothing happens" call-count tests | tests/test_lag.lua:134-167, 244-282 |
| Steady-state garbage measurement helper | tests/helpers.lua:6-32 |
| Per-area "speed" tests: no allocation per repaint, one layout pass not two, event bursts coalesced to one pass a frame | tests/test_style_speed.lua, test_uf_speed.lua, test_ab_speed.lua, test_skins_speed.lua, test_interrupt_speed.lua |

### Release engineering
| Feature | Where |
|---|---|
| Release snapshot: saved data after one untouched session, every defaulted setting value, default spot of every movable frame, anchor of every nameplate piece in every spot | tests/release_check.lua:65-190, tests/release_snapshot.lua, tests/release_data.lua |
| Regression test: today's code loaded on the last release's saved data must give the same values/spots; intended moves are listed with a reason and emptied each release | tests/test_release_moves.lua:22-64, tests/release_moves.lua |
| Changelog generated from the in-game patch-notes table; a test ties the newest note to the .toc version | tools/changelog.lua:9-47, tests/test_patchnotes.lua:21, 156 |
| Tag-triggered release workflow: trim changelog to the tagged version (fails if no section), contributor thanks from merged PRs, BigWigs packager to CurseForge/Wago/GitHub, mark latest, Discord post | .github/workflows/release.yml |
| Release workflow runs no tests (suite too slow); PR workflow runs `--par` on pull requests and manual dispatch only | .github/workflows/release.yml (job comment), .github/workflows/test.yml:3-19 |
| .pkgmeta: manual changelog, move-folders to split 14 module addons out of one repo, ignore list (tests, docs, tools, examples, dev addon) | .pkgmeta |
| PR template: suite passes, checked in game, screenshots, nothing new per idle frame, combat-safe | .github/pull_request_template.md |

### Tools
| Tool | What it does | Where |
|---|---|---|
| api.lua | Looks a function, event or widget method up in the fetched API docs; prints args, returns, when it is secret, whether it refuses secret arguments, and the first call sites in shipped code | tools/api.lua |
| affected.py | Maps changed files to test files (module flag, window word, file named in a test, always-run guards, release-move files, locale text changes); says when only the whole suite covers a file | tools/affected.py:26-63, 127-218 |
| fetch_blizzard.py | See above | tools/fetch_blizzard.py |
| unused.lua | Word-count based finder: functions nothing names, test-only functions, local functions never called, default settings no code reads, translations whose English key is gone | tools/unused.lua |
| settings_check.lua | Audits a real SavedVariables file against defaults: type mismatches, stale keys, unknown modules; runs migrations first | tools/settings_check.lua |
| snap.lua + snap.py | Headless screenshot: dumps the fake game's frame tree to JSON, a Python/PIL renderer lays it out and draws PNG or GIF | tools/snap.lua:1-18, tools/snap.py:1-22 |
| locale.lua | Key list, missing lines per language, reviewed/draft/missing stats | tools/locale.lua |
| changelog.lua | Renders CHANGELOG.md from the notes table | tools/changelog.lua |
| link_dev.ps1 | Junctions the repo and each module into the game's AddOns folder; idempotent | tools/link_dev.ps1 |
| png.lua | Pure-Lua PNG decoder so tests can assert on image content (power-of-two sizes, sheet rows) | tests/png.lua:1-8, tests/test_media.lua:519-532 |

---

## 2. How THEIRS does it

### Architecture
One process-global fake client (`stub`), reset per `stub.Load`. Tests are plain Lua files that register closures with `T.test`; the runner executes them in list order. Isolation is per file in parallel mode (own process) and by a global-table snapshot in serial mode (tests/run.lua:303-316). The suite outgrew one process: the parallel runner, the CPU budget per file, the SLOW set and the machine-wide mutexes all exist to keep a 286k-line suite usable on a PC that is also running the game.

### Provenance instead of a taint engine
There is no taint propagation. The stub asks "who is calling" from `debug.getinfo(...).source`: a chunk whose path is not under tests/ is addon code (tests/stub.lua:119-123). That single test drives three behaviours: secret payloads for event handlers (2366-2374), refusal of secret arguments (143-160) and refusal of locked objects (172-177). Game code loaded from tests/blizzard/ is therefore "untainted" for free. A depth counter (`stub.inGame`, `stub.inSecure`) covers the reverse direction, and `Blizz.Tainted` drops back to addon rules when game code calls an addon hook (tests/blizzard.lua:268-280).

### Secret values
Three layers:
1. Runtime: secrets are tables with raising metamethods (tests/stub.lua:15-32). Catches arithmetic, ordering comparisons, indexing, length, calls.
2. Automatic coverage from the docs: secret_api.lua maps each documentation flag to a condition name (tests/secret_api.lua:19-40), then `stub.WrapSecrets` wraps every faked function carrying a flag (tests/stub.lua:5517-5539). A test never has to remember which API is secret.
3. Static scans for what Lua cannot trap. A table-based secret is truthy and `==` against a non-table never calls a metamethod, so truth tests and equality cannot fail at runtime. test_secrets.lua therefore scans source: (a) a local assigned from a flagged function is tracked until the next top-level function, and any later line that truth-tests or compares it without first naming it in a secret check is reported (tests/test_secrets.lua:128-170); (b) on a line that does call the secret check, nothing to the left of the check may already compare the same name (177-197, 247-266); (c) two files get a blanket "no bare nil comparison" rule (12-20, 199-209). Each scan asserts a minimum number of tracked values so it cannot silently go empty (168).
Known holes, stated in their own header: the scan is line- and name-based, so a value passed through a field, a return or another function is not followed.

### Combat lockdown
`guard` raises on protected frames in combat, and "protected" spreads to ancestors and to frames another protected frame is anchored to (tests/stub.lua:494-517). Two real incidents are cited as the reason for each spreading rule. Tests then count `ADDON_ACTION_` strings in `stub.errors` (tests/helpers.lua:51-60). State drivers and secure snippets are also modelled (tests/stub.lua:2955-2976, 3262). The production rule is "queue with AfterCombat/AfterRestrictions" (CONTRIBUTING.md, "Combat lockdown").

### Hook policy
CONTRIBUTING.md forbids hooking methods of game objects; test_guards.lua enforces it with an allow-list keyed file|object|method where every entry carries a reviewed reason (tests/guards_allow.lua:9-75). The list distinguishes game objects, their own frames and other addons' tables.

### Idle cost and throttling
test_lag.lua logs in with every module on, settles 3 simulated seconds, then:
- walks every frame and collects those whose OnUpdate is set and that are visible; groups by defining source file via `debug.getinfo(fn).short_src`; fails when a file has more than its allowed count (33-46, 72-88). The fix it steers toward is "hide the driver frame when idle".
- switches the JIT off, installs a count hook every 10 VM instructions, runs 120 frames of only those drivers, and compares instructions per frame with a fixed budget (48-61, 89-95). Instruction counts are machine-independent, which is why a hard number works in CI.
- lists every live ticker with an interval under 0.1 s (169-182).
Each test also asserts that the thing it measures exists ("went hollow" checks at 181, 206, 218, 260).

### Settings, defaults and options, as tests see them
Defaults live in per-module Defaults.lua; options are declared as data rows (`ns.OPTIONS`) that the window and the search both read (CONTRIBUTING.md, "Options"). Tooling leans on that: release_check.lua flattens every defaulted setting (tests/release_check.lua:78-96), unused.lua walks the defaults for keys no code reads (tools/unused.lua:136-161), settings_check.lua type-checks a saved file against them (tools/settings_check.lua:65-83), locale.lua collects every option label from data (tools/locale.lua:15-23).

### Tests mirror the load order by a second list, then test the list
The stub keeps its own file lists per module (tests/stub.lua:5541-5567, 5644). Because that duplicates the .toc, test_hygiene.lua wraps `loadfile`, loads everything, and compares the recorded sequence with each .toc: missing, extra, and first order difference (tests/test_hygiene.lua:211-289).

### Accidental globals
No luacheck. They dump LuaJIT bytecode for each shipped file and grep the listing for global-store instructions; any name outside their own prefixes and a 2-entry allow-list fails (tests/test_hygiene.lua:175-201).

---

## 3. OURS: the equivalent in HaploBox

| Area | HaploBox | Difference |
|---|---|---|
| Runner | tests/run.py: six stages, behaviour only if the first five pass (tests/run.py:318-322) | Python + lupa embedding real Lua 5.1 (tests/run.py:36); theirs is LuaJIT |
| Isolation | A fresh Lua state per test, addon reloaded from the .toc each time (tests/run.py:240-275) | Stronger than theirs (per file / snapshot); costs a full addon load per test; no filter, no parallel mode |
| File list | Read from HaploBox.toc (tests/run.py:42-47) | No second list, so no "tests load what the toc loads" guard is needed |
| Lint | luacheck with every check on and a per-file allow-list for global writes (.luacheckrc:6-12, 137-159); ruff for Python (tests/run.py:138-157); tests are linted too (.luacheckrc:162) | Theirs has no linter; they cover only global writes (bytecode) |
| Dialect | Every shipped file must compile under Lua 5.1 (tests/run.py:160-168) | Makes their ambiguous-syntax detector unnecessary for us |
| Bindings | Each Bindings.xml entry compiles, calls an existing function, names a real frame, has a BINDING_NAME (tests/run.py:199-237) | Theirs has no equivalent check that I found |
| Test hooks | Shipped code may define HB.Test entries but never read them (tests/run.py:171-196) | No equivalent in theirs |
| Game contract | tests/blizzard/check.py: tagged touch points, contracts.json (symbols / unchecked / uncalled / called), pins.json + pinned.txt (hash and text of 1,378 pinned symbols at build 1.60.1.71619: 169 events, 167 widget methods, 1,042 other), patch check with CHANGED/MISSING/MOVED/NEW/GONE/CALLED/NOT CALLED (docs/code-rules.md:164-227; tests/blizzard/check.py:1-29) | Theirs pins one commit and runs a handful of files; it has no per-symbol diff on patch day |
| Checker self-test | tests/blizzard/test_check.py runs before the check (tests/run.py:304-308) | Same idea as their "the check finds one" controls |
| Wire formats | Pinned sha256 of another addon's file whose message format we speak (tests/run.py:278-301, tests/wire/) | Theirs has a contract test against a sister addon's expectations (tests/test_mogul_contract.lua) |
| Stub honesty | Header lists what the stubs do not model (tests/stubs.lua:4-23) | Theirs states limits per feature, not in one place |
| Secrets | A secret is a plain value listed in W.secrets; `issecretvalue` is a table lookup (tests/stubs.lua:9-11, 41-42) | Much weaker: arithmetic, concat and comparison on a secret all succeed in our tests |
| Widget methods | Stubbed methods, plus the pinned set of game methods HaploBox calls as no-ops; anything else nil (tests/stubs.lua:12-14, 882-887; tests/test_stubs.lua:15-22) | Equivalent outcome (a misspelt method fails), driven by pins instead of fetched docs |
| Combat lockdown | Secure-template frames, their parents and marked game frames refuse documented-protected methods and SetAttribute in combat (tests/stubs.lua:17-19, 1770-1786; tests/test_stubs.lua:24-37) | Upward spread only; no anchor-family spread; "taint and every other restriction are not checked" |
| Errors | An error reaching the game handler fails the test automatically (tests/helpers.lua:33-41) | Stronger than theirs, where each test asserts `#stub.errors` itself |
| Time | Timers run on advance(); tickers are recorded and never run; no OnUpdate runs (tests/stubs.lua:5-6) | No idle census possible today without a small stub addition |
| Garbage | allocatedKB helper, used in one place (tests/helpers.lua:234-243; tests/test_guidearrow.lua:651-654) | Theirs takes the minimum of three rounds and has dozens of users |
| Switched-off parts | Every part off alone: its file makes no frame, hook, script, event or registry call (tests/test_cold_load.lua:1-129); every part off alone and all off still run a busy session without errors (tests/test_dependencies.lua:56-88) | Theirs has nothing equivalent for its 14 modules that I found |
| Saved data | Owner's real saved files load with nothing lost (tests/test_saved_fixtures.lua) | Theirs: synthetic last-release snapshot, plus a tool for real files |
| Build scripts | Self-tests for the data generators (tests/tools/, tests/run.py:311-315) | n/a in theirs |
| Desk app | desk/test.ps1: PSScriptAnalyzer, dotnet format check, analyzers as errors, integration exe, guard against a live session | n/a in theirs |
| CI / packaging | None: no .github, no .pkgmeta | Theirs has both |
| Tools | tools/guide_facts.py, flight_data.py, profession_recipes.py (data builders) | No lookup, unused-code, affected-test or screenshot tools |

---

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Lua dialect fidelity | ours better | Real 5.1 via lupa (tests/run.py:36, 160-168). Theirs runs LuaJIT and needed a hand-written detector after a 5.1-only parse failure shipped (tests/test_guards.lua:121-204) |
| Test isolation | ours better | Fresh state per test (tests/run.py:262-273) vs per file or snapshot (tests/run.lua:303-316) |
| Suite speed controls (filter, parallel, slow set, CPU budget) | missing in ours | tests/run.lua:186-300; ours has no arguments at all (tests/run.py:318-322) |
| Machine-wide run throttling | theirs only; not needed | tests/run.lua:13-17, 232-241. Exists because many sessions run a 2-minute suite beside the game |
| Lint | ours better | luacheck + ruff, zero-warning gate (tests/run.py:106-157). Theirs: none |
| Accidental global writes | equal | luacheck per-file allow-list (.luacheckrc:137-159) vs bytecode scan (tests/test_hygiene.lua:184-201). Both exact |
| Game-contract tracking across patches | ours better | Per-symbol pins and diff (docs/code-rules.md:213-227) vs one pinned commit hash to bump by hand (tools/fetch_blizzard.py:34) |
| Running the game's real code against our frames | missing in ours | tests/blizzard.lua, tests/test_gamecode.lua:91-100. Finds runtime interactions pins cannot. Heavy (500-line sandbox + XML reader) |
| Runtime secret model | theirs better | Raising metatable (tests/stub.lua:15-32) vs plain value in a set (tests/stubs.lua:9-11, 41-42) |
| Automatic secret returns from docs | missing in ours | tests/secret_api.lua + tests/stub.lua:5517-5539. Our pinned.txt already carries the flags (89 pinned entries with a Secret-returns flag, 332 with SecretArguments) but nothing reads them |
| Static secret scan | missing in ours | tests/test_secrets.lua:128-170, 177-197, 247-266 |
| Secret-argument refusal on widget methods | missing in ours | tests/stub.lua:138-165 |
| Combat-lockdown model | theirs better | Descendant and anchor-family spread (tests/stub.lua:494-511) vs upward only (tests/stubs.lua:1770-1786) |
| Forbidden / locked aura buttons | missing in ours | tests/stub.lua:89-109; tests/test_locked.lua. Relevant only if we touch client-made aura buttons |
| Uncaught error = failed test | ours better | tests/helpers.lua:36-40 (automatic) vs per-test assertion |
| Idle per-frame census | missing in ours | tests/test_lag.lua:33-46, 72-88; ours runs no OnUpdate (tests/stubs.lua:5-6) |
| Instruction budget per idle frame | missing in ours | tests/test_lag.lua:48-61, 89-95 |
| Ticker interval floor | missing in ours | tests/test_lag.lua:169-182; ours records tickers in W.tickers but never audits them |
| Allocation tests | theirs better | min-of-3 helper (tests/helpers.lua:15-32) and five *_speed files vs one use (tests/test_guidearrow.lua:651) |
| Hook discipline | equal, different axis | Theirs: allow-list with reasons (tests/guards_allow.lua). Ours: every hook must carry a contract tag and its target is pinned and checked to still be called (docs/code-rules.md:171-184). Ours also survives patches |
| Bare pcall ratchet | missing in ours | tests/test_guards.lua:206-233. We have HB.Call as the shared helper (docs/code-rules.md:47) and 339 raw `pcall(` sites in shipped Lua (grep count), unguarded |
| Regression pattern rules ("this broke before") | missing in ours | tests/test_guards.lua:39-102. Ours encodes history in contracts and code-rules prose, not as greps |
| Media file existence | missing in ours | tests/test_guards.lua:361-424. We name Media/*.tga and font paths in code with no existence check found |
| Tests load what the game loads | ours better | By construction (tests/run.py:42-47); theirs needs a 78-line guard for its duplicate list (tests/test_hygiene.lua:211-289) |
| Bindings check | missing in theirs | tests/run.py:199-237 |
| Switched-off part does nothing | missing in theirs | tests/test_cold_load.lua, tests/test_dependencies.lua |
| Test-hook hygiene | missing in theirs | tests/run.py:171-196 |
| Temp/debug marker scan | missing in ours | tests/test_hygiene.lua:42-61 |
| Look rules as tests (one widget kit, no typed colours) | missing in ours | tests/test_hygiene.lua:63-159, 441-634. Only useful once a shared style is the rule |
| Release-move snapshot | missing in ours; not needed yet | tests/release_check.lua, tests/test_release_moves.lua. Pre-stable, one user, no-legacy rule |
| Real saved-file audit | equal | tools/settings_check.lua (type and stale-key report) vs tests/test_saved_fixtures.lua (nothing lost, in the suite) |
| Unused-code finder | theirs better | tools/unused.lua covers table-field functions, default keys and translations; luacheck sees only locals |
| API lookup CLI | missing in ours | tools/api.lua. Our data is already in pinned.txt |
| Affected-test picker | missing in ours; heavier than we need | tools/affected.py is 262 lines of heuristics for a 293-file suite |
| Headless screenshots | missing in ours; heavy | tools/snap.lua (2,351 lines) + tools/snap.py (634) |
| CI on pull requests | missing in ours | .github/workflows/test.yml |
| Packaging and release pipeline | missing in ours | .pkgmeta, .github/workflows/release.yml |
| Changelog from one source | missing in ours | tools/changelog.lua, tests/test_patchnotes.lua:21, 156 |
| Stub limits documented in one place | ours better | tests/stubs.lua:4-23 |
| Python/PowerShell tooling quality gates | ours better | ruff, PSScriptAnalyzer, dotnet format (tests/run.py:138-157, desk/test.ps1) |

---

## 5. Ideas worth adopting, ranked by value against effort

1. **Idle census: no part runs per frame while idle unless listed.** After login with every part on and a few seconds advanced, list every shown frame that still has an OnUpdate script and every live ticker with its interval; compare with a short allow-list of (file, count, reason); fail on anything new and on a ticker under a floor. Our stub already stores scripts per frame and records tickers (tests/stubs.lua:5-6, 496-500), so this needs a frame registry walk and one new test file. Lands in tests/test_idle.lua plus a few lines in tests/stubs.lua. Removes no code; gives box 01.11 a regression guard that does not depend on the owner standing in a city. Effort: small.

2. **Instruction budget for the idle frame and for the costliest event handlers.** `debug.sethook` with a count mask is standard Lua 5.1, so it works under lupa; counts are identical on every PC. Run the allowed idle drivers for N simulated frames and assert instructions per frame under a recorded number; same for a burst of BAG_UPDATE / UNIT_AURA through the dispatcher. Lands in the same tests/test_idle.lua. This is the deterministic twin of `/hb cpu` and can outlive it when 10.3 removes the probe. Effort: small after idea 1. UNVERIFIED: that lupa exposes the debug library unrestricted (our tests already call debug.getinfo, tests/test_cold_load.lua:11, so it is loaded).

3. **A secret that fights back.** Replace "plain value listed in W.secrets" with one helper that returns a table whose arithmetic, concat, ordering, index and call metamethods raise, and make `issecretvalue` recognise it. Existing tests that pass a table as the secret keep working. Lands in tests/stubs.lua (helper) and tests/helpers.lua. Removes the caveat at tests/stubs.lua:9-11 and the three hand-rolled `local s = {}; W.secrets[s] = true` blocks at tests/stubs.lua:124-145. Effort: small; expect a few tests to fail on first run, which is the point.

4. **Static secret scan driven by our own pins.** pinned.txt already holds the documentation entry of every game function we call, including its secret flags. A check that (a) collects the flagged function names from the pins, (b) tracks `local x = Flagged(...)` within a function, (c) reports a later truth test or comparison of `x` with no `issecretvalue(x)` / `HB.Call` guard first. check.py already has a Lua tokenizer with block matching (tests/blizzard/check.py:68-118), so ours can be scope-aware where theirs is line-based. Lands in tests/blizzard/check.py as one more coverage rule, or a sibling script run by tests/run.py. Effort: medium. This closes the one class of bug neither runtime model can catch (truth test and equality on a secret).

5. **Bare-pcall ratchet.** Count raw `pcall(` per shipped file; a JSON of allowed counts that may only go down; anything new must use HB.Call or justify itself. Lands in tests/run.py as a 20-line stage next to test_hooks. Effort: small. It removes code over time rather than at once. KISS note: with 339 existing sites the first allow-list is just today's counts; do not try to review them all in the same change.

6. **Media existence check.** Every `Interface\\AddOns\\HaploBox\\Media\\...` or `Sounds\\...` literal in shipped Lua must exist on disk; a literal that ends in a separator or a dash is a prefix and needs at least one matching file. Lands in tests/run.py syntax stage. Effort: small. The client draws nothing and reports nothing for a missing texture, so nothing else catches a rename.

7. **Name filter for the runner.** `python tests/run.py guide` runs the cheap stages plus only test files whose name contains the word. Lands in tests/run.py (behaviour()). Effort: tiny. A process pool over test files is the next step if the full run is slow; UNVERIFIED how long our full run takes (not run in this study). Their mutexes, CPU budget and ticket files are heavier than we need.

8. **Anchor-family and descendant spread for protection in the stub.** Make a frame count as protected when a descendant is protected (we only go upward via protectUp, tests/stubs.lua:814-816) and when a protected frame is anchored to it. Both rules are cited by them as seen in game (tests/stub.lua:488-493). Lands in tests/stubs.lua. Effort: small to medium. Directly serves the gate line "no blocked action". UNVERIFIED against the Forever client by me; check the rule in the UI source or in game before encoding it (cross-cutting principle 4).

9. **Temp-marker scan for the program close.** A stage that fails while a shipped file or the slash table still names a listed temporary tool (the bag click probe, cpu, recorder probe, rares probe). Lands in tests/run.py, switched on at box 10.3. Effort: tiny. Removes nothing itself; proves 10.3.

10. **API lookup from the pins.** `python tests/blizzard/check.py --api UnitHealth` prints the pinned doc entry in plain words (secret when, refuses secret args) and our lines that use it. check.py already maps names to our lines for the patch report. Effort: small. Saves reading the 1.9 MB pinned.txt by hand.

11. **Unused fields and default keys finder for the cleanup audit.** A script that lists `HB.X.Y = function` names and DEFAULTS keys whose name appears once in shipped code. Lands in tools/ (dev-only). Effort: small. Heuristic by design; output is a reading list, not a gate. Use at 10.6.

12. **At first public release only:** a .pkgmeta with an ignore list (tests, docs, tools, desk, concept, .pair-programming), and a snapshot of default values and default frame spots with a "returning player sees no move" test. Their snapshot/accepted-moves split is a clean design (tests/release_check.lua:78-96, 159-190; tests/release_moves.lua). Not before: our rule is no legacy code until stable.

Not worth adopting:
- Running Blizzard's code in the stub (tests/blizzard.lua). Our pin-and-diff model answers "what changed in the game" better; theirs answers "does the game's code still run over our buttons", which matters for an addon that reuses the game's ActionButton mixins inside its own secure buttons at their scale. Revisit only if a blocked-action bug in ActionBars.lua survives the pins.
- affected.py. A name filter gives most of the benefit.
- snap.lua/snap.py. Nearly 3,000 lines to approximate the client's renderer.
- Look-rule greps (spelling lists, grey detection, brand colours). They are project style, not correctness.
- Shipping a private dev addon with its own tests (tests/test_dev.lua is 1,277 lines testing probes). Our HB.Test hook rule plus "remove the probe when done" is lighter.

---

## 6. What HaploBox does better or has that they lack (keep)

- Real Lua 5.1 for every check (tests/run.py:36). Their whole ambiguous-syntax guard exists because LuaJIT is more permissive.
- One state per test (tests/run.py:262-273). Their serial mode had cross-file leaks that needed a global snapshot (tests/run.lua:303-316).
- The .toc is the only file list (tests/run.py:42-47).
- luacheck with a zero-warning gate and file-scoped global writes (.luacheckrc).
- Touch-point contracts with pins and a patch-day procedure (docs/code-rules.md:164-227). Their patch-day procedure is "bump the commit hash, re-fetch, run everything" (tools/fetch_blizzard.py:3-7).
- `called` / `uncalled` contract fields: we learn when the game stops calling a function we hook, or starts calling a path that undoes ours. Nothing in theirs does that.
- An uncaught addon error fails any test (tests/helpers.lua:36-40).
- Cold-load and dependency tests per switchable part (tests/test_cold_load.lua, tests/test_dependencies.lua).
- Binding checks (tests/run.py:199-237) and test-hook hygiene (tests/run.py:171-196).
- Real saved files as fixtures inside the suite (tests/test_saved_fixtures.lua).
- Stub limits written at the top of the stub (tests/stubs.lua:4-23).
- Tooling linted and self-tested: ruff, tests/tools/, tests/blizzard/test_check.py, desk/test.ps1.

---

## 7. Their known problems in this area (do not inherit)

- **The fake game is the bottleneck.** 6,049 lines and growing; CONTRIBUTING.md tells contributors to teach it each newly found client rule. affected.py has to special-case the stub so that touching it does not trigger the whole suite (tools/affected.py:44-47). A stub that models everything becomes a second product.
- **Suite cost.** About 2 minutes in parallel by their own figure (CONTRIBUTING.md, Tests; not measured by me). Single test files have used gigabytes of memory, and the runner needed slot limits, low priority, cross-process mutexes and a full-run queue to stop it freezing the PC (tests/run.lua:13-26, 209-241, per its own header). Seven sweep files are excluded from the default run (tests/run.lua:184-185).
- **CI is partial.** Tests run on pull requests and manual dispatch only, not on pushes to main; the release job runs none and relies on a local run before tagging (.github/workflows/test.yml:3-7; release.yml job comment). A release can ship untested by CI.
- **LuaJIT is not the client's Lua.** One line LuaJIT accepted reached players and stopped a core file from loading; the guard was written afterwards (tests/test_guards.lua:121-126, per its header; I did not find the matching CHANGELOG line, UNVERIFIED there).
- **Truth tests and equality on secrets cannot fail at runtime in their stub** (tests/stub.lua:6-13). Each secret scan cites an in-game error that the suite had passed over (tests/test_secrets.lua:243-246; tests/test_guards.lua:97-101). The scans are regex and line based, with name tracking reset only at column-0 function headers (tests/test_secrets.lua:139), so nested functions and multi-line expressions are blind spots.
- **Duplicate file lists.** The stub repeats every .toc (tests/stub.lua:5541-5567, 5644); a file missing from a release produced a login error (CHANGELOG.md:3055) and a guard plus a restart-prompt mechanism followed (tests/test_guards.lua:281-347).
- **Bare pcall hid failures from both the error addon and the tests**; they now ratchet it (tests/test_guards.lua:206-233).
- **Hooks on game object methods** produced call-a-nil-value floods; the allow-list still carries around 60 entries, most on other addons' tables, a few on game objects with the note that the old failure was never traced to hooking itself (tests/guards_allow.lua:23-32).
- **Taint from addon-opened game UI**: chat box, static popups, item-delete confirm, panel functions. Each is now a grep rule (tests/test_guards.lua:53-76) and test_panel_taint.lua. These are production lessons that reached tests only after players hit them.
- **Heuristic guards need their own controls.** Several scans have "finds one" tests and "went hollow" assertions because a regex guard that matches nothing passes forever (tests/test_hygiene.lua:161-165, 514-517, 563-566, 632-634; tests/test_lag.lua:181).
- **An unsolved production bug the suite cannot reproduce** (vanishing nameplates) is documented with what was ruled out (CONTRIBUTING.md, "Open issue"). A large headless suite does not replace in-game checks.
- **Unverified assumption in the secret model**: the event-level payload flag is read as "restricted only", stated as an assumption (tests/secret_api.lua:42-48).
- **Private pieces break the public suite's completeness**: tests depending on the unshipped dev addon and private docs are skipped for outside contributors (tests/run.lua:165-170, 179), so a contributor's green run is not the owner's green run.

---

## 8. Their tests for this area and what they check

| Test file | Checks |
|---|---|
| tests/test_guards.lua | See section 1. Self-tests for the ambiguous-syntax detector (183-192) and the tooltip-routing heuristic (472-482) |
| tests/test_secrets.lua | Docs loaded (26-31); event-name validity agrees with registration (35-42); health always secret, max health only under restriction (46-57); enemy class secret in a PvP match (59-66); aura fields secret in combat (68-75); payload secrecy per handler origin (79-105); own casts plain, a mob's secret (214-230); the four source scans |
| tests/test_hygiene.lua | See section 1; plus the shipped-file list is non-empty and the dev addon is not in it (161-165) |
| tests/test_lag.lua | See section 2 |
| tests/test_gamecode.lua | Fetched files present; the game's ActionButton file loads; an unknown name becomes a recorded stand-in; positive control for the sweep; every game-template handler on every addon button in combat with secret times; same out of combat; unknown widget method reads nil |
| tests/test_blizzard.lua | Not a tooling test: hiding and parking the game's unit frames, deferral in combat, re-park after the game re-parents, no write onto the game frame (26-35), controller-mode cases, never reading a possibly secret IsMouseEnabled (220-237) |
| tests/test_stub_reuse.lua | The stub's reset list, exported loader and mid-dispatch registration rule |
| tests/test_locked.lua | The stub's locked-aura-button model, then that settings changes in a battleground touch no locked part |
| tests/test_panel_taint.lua | After every window is shut, the client's panel bookkeeping must be untouched; and a source search (line 388) fails when any shipped file passes a client window to the client's panel show or hide calls |
| tests/test_release_moves.lua | Values, frame spots and nameplate anchors unchanged from the last release's snapshot unless listed |
| tests/test_patchnotes.lua | Notes well formed; newest release equals the .toc version (21); CHANGELOG.md equals the rendered notes (156) |
| tests/test_media.lua | Among UI tests: every image has power-of-two sides (519), each animation sheet's rows fill the image (532), via png.lua |
| tests/test_*_speed.lua | Allocation-free repaint paths, single layout pass, coalesced event bursts (list in section 1) |
| tests/test_core.lua | Error throttling (same error reported at 1, 10, 100, 1000), SafeCall isolation, AfterCombat queue semantics, the /dui taint lister |
| tests/test_mogul_contract.lua | The API surface a sister addon depends on stays as promised |
| tests/test_dev.lua | The private dev addon's probes and profilers (dev-only) |
| tests/test_plugin_quarantine.lua | Third-party plugins cannot place options on the core's pages |
| tests/test_locale.lua | Fallback to English, locale detection, a pseudo-language sweep that finds text drawn without the locale table (header 1-3) |

---

## 9. Open Roundoff boxes this area touches

| Box | Touch | Could their approach close it? |
|---|---|---|
| 01.10 (owner: `/hb cpu` in a busy city) | Measures real event cost in game | No. It is an in-game measurement. Ideas 1 and 2 give a repeatable number beforehand and narrow what to look at |
| 01.11 (agent: cut the costliest handlers or record the numbers; remove `/hb cpu`) | Needs a guard so the cost does not return after the probe is gone | Partly. An instruction budget per handler burst and the idle census (test_lag.lua technique) are the guard that remains after `/hb cpu` is removed. The decision still needs 01.10's lines |
| 01.5 / 01.6 (bag click probe, blocked action after a bank visit) | Taint/blocked-action class | No. Their stub models lockdown, not taint propagation; their answer to this class was in-game diagnosis followed by grep rules. Idea 8 would catch a protected-child case, if that is the cause (UNVERIFIED) |
| 01.13 (bank slot popup, no blocked action) | Game popup opened from addon code | Not closable by tests. Their guard list records that addon-opened game popups taint later game popups (tests/test_guards.lua:68-76): useful input for the fix, to be verified on Forever |
| 06.4, 10.8 and the gate line "no blocked action" | Owner play sessions | No, but idea 8 and a test that counts protected-call refusals during test_dependencies' busy session would shrink what the owner can find |
| 08.3 (styling pass, shared style first) | Keeping a shared style from eroding | Their look-rule greps (tests/test_hygiene.lua:63-159, 519-561) show the cheap form: a ban on typed-in text colours and on widgets built outside the kit, with an allow-list. Worth one or two rules after 08.3 lands, not the full set |
| 10.3 (no temporary tool left) | Proving probes are gone | Yes, mechanically: idea 9 (their MARKERS scan, tests/test_hygiene.lua:42-61, turned into a list of our probe names) |
| 10.5 (run the suite and the touch-point check) | Verification commands | Already ours; nothing to adopt. A name filter (idea 7) only speeds the loop |
| 10.6 (whole-repo cleanup audit) | Finding dead code | Partly: idea 11 (tools/unused.lua technique) produces the candidate list for table-field functions and default keys that luacheck cannot see |
| Gate: "New parts: switch, cold-load test" | Test coverage per part | Already ours (tests/test_cold_load.lua); theirs has no equivalent |
| 02.7 (remove old saved walks from the saved file) | Saved-data safety | Their settings_check.lua idea (audit a real saved file for stale keys before deleting) is a 30-line check; our fixtures test already covers "nothing lost". Optional |
| 10.10 (merge to main) | Release readiness | No CI or packaging on our side. Not required for a one-user branch; idea 12 at first public release |
