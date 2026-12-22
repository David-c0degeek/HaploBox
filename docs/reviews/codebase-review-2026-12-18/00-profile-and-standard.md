# Codebase review 2026-12-18: technology profile and project standard

Reviewed revision: `9eac7ef` (branch `all-in-one`), read from a disposable `git archive` copy. Uncommitted work in the tree at review time (Holidays.lua, QuestPins.lua, QuestTargets.lua, HaploBox.toc, .luacheckrc, tests/stubs.lua) is out of scope.

## Technology profile

### Unit A: the addon (Lua)

| Item | Value | Evidence |
| --- | --- | --- |
| Language and role | Lua, the whole addon (97 shipped files, 39,831 lines) | HaploBox.toc file list; `git ls-files '*.lua'` |
| Language version | Lua 5.1 | tests/run.py:4 ("lupa ... embeds a real Lua 5.1, the dialect WoW clients run"); .luacheckrc `std = "lua51"` |
| Host | WoW Forever client, Interface 16001, client 1.60.1 build 71346 | HaploBox.toc:1; tests/blizzard/pins.json `build`; D:/repos/HaploBox-refs/clones/wow-ui-source-forever/version.txt (branch `forever`, commit 733304d, 2026-12-09) |
| Host API generation | Retail-era API with secret values, Edit Mode, C_* namespaces | .luacheckrc read_globals (C_EditMode, C_DamageMeter, C_Secrets-style use); UI source Blizzard_APIDocumentationGenerated (`SecretArguments` fields in tests/blizzard/pinned.txt) |
| Application type | Single addon folder with an in-addon module registry | HaploBox.toc; docs/roadmap.md decision P002 |
| Persistence | SavedVariables HaploBoxDB, HaploBoxTeam, HaploBoxItems; per character HaploBoxCharDB | HaploBox.toc:6-7 |
| Dependencies | None required; optional QuestieDB | HaploBox.toc:9 |
| Compatibility promise | WoW Forever only; no compatibility with older HaploBox builds or saved data | docs/roadmap.md "Rules for every plan"; docs/code-rules.md "No compatibility code before the first stable release" |
| Tooling | luacheck 1.2.0 (zero warnings required), lupa 2.8 with Lua 5.1, tests/run.py, tests/blizzard/check.py | tests/run.py; local `luacheck --version`; `python -c "import lupa"` |
| Domain constraints | Blizzard input-broadcasting policy; one hardware action per click across the team | docs/compliance.md; docs/code-rules.md "Game rules" |

### Unit B: HaploBox Desk (C#)

| Item | Value | Evidence |
| --- | --- | --- |
| Language and role | C#, a WinForms tray app (22 source files, about 3,900 lines; tests about 1,800 lines) | desk/src/HaploBoxDesk |
| Target framework | net10.0-windows, WinForms, nullable enabled, implicit usings | desk/Directory.Build.props |
| Language version | C# 14 (compiler default for .NET 10; no `LangVersion` set) | Directory.Build.props has no LangVersion; learn.microsoft.com language-versioning table (read 2026-12-18 through search summary) |
| SDK | .NET SDK 10.0.405 installed; no global.json pin | `dotnet --version`; no global.json in the tree |
| Analysis | `AnalysisLevel=latest-recommended`, `EnforceCodeStyleInBuild`, `TreatWarningsAsErrors`; `dotnet format --verify-no-changes` in test.ps1 | Directory.Build.props; desk/test.ps1 |
| Packages | None | both csproj files |
| Platform | Windows x64, per-monitor layouts in physical pixels, Win32 P/Invoke (hooks, window styles, foreground activation) | desk/README.md; Native.cs |
| Version | 1.0.12 | HaploBoxDesk.csproj |
| Tests | Own test exe with an in-process integration suite and mock clients | desk/tests/HaploBoxDesk.Tests; desk/test.ps1 |

### Unit C: tooling (Python, PowerShell)

| Item | Value | Evidence |
| --- | --- | --- |
| Python | Python 3; declared floor unknown (searched: tests/run.py, docs, no pyproject or requirements file). Installed: 3.14.7 | `python --version` |
| Python lint | ruff 0.15.17 is installed and a .ruff_cache exists, but no ruff configuration is tracked and tests/run.py does not run it | `ruff --version`; `git ls-files` |
| PowerShell | Windows PowerShell scripts (desk/*.ps1, tools); no PSScriptAnalyzer configuration | `git ls-files '*.ps1'` |
| CI | None; checks run by hand or by the agent before a review | no .github or CI file in `git ls-files` |

## Research dossier

Sources read:

1. The host's own UI source, D:/repos/HaploBox-refs/clones/wow-ui-source-forever, at 1.60.1.71346, the build the pins name. This is the authority for frames, templates, mixins and documented API signatures.
2. The project's written conventions: docs/code-rules.md, docs/compliance.md, docs/roadmap.md, AGENTS.md, .luacheckrc, desk/Directory.Build.props, desk/.editorconfig.
3. Warcraft Wiki, Patch 12.0.0 API changes and `issecretvalue` (search summary, 2026-12-18): tainted code may store and pass secret values but may not compare, do arithmetic on or concatenate them; passing one into a widget marks it secret.
4. Microsoft Learn, C# language versioning (search summary, 2026-12-18): .NET 10 defaults to C# 14.
5. luacheck 1.2.0 warning list (docsrc/warnings.rst; codes verified locally through `--codes` output).

Limits:

- WoW Forever has no official addon documentation beyond the UI source. Community pages disagree on which retail build it derives from, so every host rule below rests on the local UI source or the project's own in-game findings, not on retail documentation. Retail wiki pages are used only for the secret-value model, which the UI source confirms (`SecretArguments`, `issecretvalue` use).
- Engine behaviour the UI source cannot show (taint propagation, protected-function enforcement, addon message throttling) is graded `Strong inference` at most unless a test or an owner check in the repo shows it.
- Nothing was checked in the game. Drawing, taint and server behaviour are outside what this audit can confirm.
- The .NET analyzer rule set was not read rule by rule; the build's own result is the evidence for conformance.

Considered and rejected:

- Ace3 or other libraries for events, comms, options or serialisation: the project decided on its own core (roadmap P002, P009) and the addon has no dependencies by design.
- Splitting the flat addon folder into subfolders by domain: the TOC is the load order and the module registry is the structure; folder depth alone is not a cost.
- Upgrading language or framework versions: nothing here needs one.
- A CI service: one owner, one machine; a missing hosted CI is recorded as an observation, not a defect.

## Project standard

| ID | Area | Rule | Tier | Applies when | Why it matters | Source | Violation looks like | Exceptions |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S-1 | correctness | Shipped Lua uses Lua 5.1 syntax and library only | Mandatory | Every file in HaploBox.toc | A 5.2+ construct fails to load in the client | tests/run.py syntax stage; .luacheckrc std | `goto`, `//`, `&`, `table.unpack`, `load` with a string | WoW additions the UI source shows (`strsplit`, `wipe`, `C_Timer`) |
| S-2 | correctness | A value the game may mark secret is checked with `issecretvalue` (HB.secret, HB.Read, HB.Readable) before any compare, arithmetic, concatenation, table key, sort or `tostring`-based logic; secrets reach only StatusBar values, SetText and SetFormattedText | Mandatory | Unit, aura, cast, cooldown, tooltip and damage-meter reads | A Lua error on the tainted path, in combat, in the frame the player relies on | docs/code-rules.md "Game rules"; Warcraft Wiki Patch 12.0.0 API changes; UI source API docs (`SecretArguments`) | `if UnitHealth(u) < x`, `name .. "-"`, `t[auraName]` without a secret check | Values the API docs mark never secret |
| S-3 | correctness | Protected frames and secure attributes change only out of combat; deferred work goes through HB.AfterCombat | Mandatory | Secure buttons, headers, anything anchored to or parenting a protected frame | "Action blocked" errors and lost layout in combat | docs/code-rules.md "Game rules" and helper table | `SetAttribute`, `Show`, `SetPoint`, `RegisterUnitWatch` on a secure frame without an `InCombatLockdown` guard | Insecure display frames |
| S-4 | correctness | No taint of the game's UI: no writes to game globals or tables, no replaced game functions; hooks are post-hooks (`hooksecurefunc`, `HookScript`) | Mandatory | Every touch point | Blocked actions in the game's own UI, far from the cause | docs/code-rules.md "Blizzard touch points"; .luacheckrc global-write rules | `SomeBlizzardFn = function`, `frame.field = x` on a game frame, `SetScript` on a game frame | A field the contract records as needed |
| S-5 | correctness | A module that is switched off registers nothing: no events, hooks, frames, timers, comm kinds or slash words | Mandatory | Every module | The switch is the owner's way to isolate a fault | docs/roadmap.md "Rules for every plan"; docs/code-rules.md | Registration at file load instead of in OnEnable | The core |
| S-6 | correctness | One hardware click or key press is one action across the team; no input broadcasting, no simulated input, no bypass of client restrictions; a new remote action needs an owner decision recorded in docs/compliance.md | Mandatory | Any message that makes another client act | Account action under Blizzard's policy | docs/compliance.md | A message kind that triggers a gameplay action on followers without a row in the feature inventory | Owner-accepted rows in docs/compliance.md |
| S-7 | correctness | Addon messages are untrusted input: the sender is checked against the team and the group at arrival (and again when a queued action runs), every field is type- and range-checked, sizes are bounded | Mandatory | Every comm handler | Anyone in the group or anyone who whispers can send any payload on the prefix | docs/compliance.md "Trusted roster", "Privacy"; tests/test_protocol.lua | A handler that acts on `sender` or a parsed number without the shared checks | None |
| S-8 | correctness | Team data leaves a client only to accepted team members who are in the group; the check repeats at send time for queued messages | Mandatory | Stats, items, profiles, heals, enemy lists | Privacy in mixed groups | docs/compliance.md "Privacy in mixed groups"; roadmap "Inventory, sync privacy" | A party-channel send of team data in a mixed group | The party-channel kinds compliance.md lists |
| S-9 | correctness | Saved data is validated at load and on import; a write never loses another module's data | Recommended | SavedVariables, profile strings, item data | Corrupt or hostile saved data becomes a load error on every login | roadmap P009; tests/test_saved_fixtures.lua | Indexing a saved table without a type check; import that skips the schema | None |
| S-10 | correctness | Work per frame or per event burst is bounded: no unthrottled OnUpdate scans, no per-event full rebuilds where a coalesced redraw exists | Recommended | OnUpdate handlers, roster and aura events in raids | Frame-time cost with 5 clients on one machine | docs/code-review-2026-12-04.md E1-E3 (one coalesced redraw per burst) | A 40-unit scan on every UNIT_AURA; allocation in OnUpdate | Measured as cheap |
| S-11 | quality | luacheck 1.2.0 passes with zero warnings under .luacheckrc; a global write is allowed only in its owning file | Mandatory (project) | Shipped files and tests | The lint is the gate for globals and unused code | docs/code-rules.md "Before every review request"; tests/run.py lint stage | Any warning; an inline `luacheck: ignore` that hides a real one | None |
| S-12 | quality | Local by default: an `HB.*` export needs a caller in another file, Bindings.xml, the settings tables or the macro API list; test-only values go on `HB.Test`, which shipped files never read | Mandatory (project) | Every export | Exports are the coupling surface between 97 files | docs/code-rules.md "Before writing code" | An `HB.X` used only in its own file or only by a test | The named macro entry points |
| S-13 | quality | Reuse the shared helpers in the code-rules table; no second helper next to an existing one; the table gains a row when a helper is shared by two files | Mandatory (project) | New and existing helpers | Duplicated rules drift | docs/code-rules.md "Shared helpers to use" | A local copy of a group loop, a class colour lookup, a secret check | Different reasons to change |
| S-14 | quality | No old paths: no code, settings key, test or comment for a removed feature, an older saved format or mixed versions | Mandatory (project) | Everything | Dead paths are read and maintained as if live | docs/code-rules.md | A migration branch, a key nothing reads, a stub for a removed API | Client API fallbacks |
| S-15 | quality | Every Blizzard touch point carries a `blizzard: <id>` tag naming a contract; contracts and pins match the UI source build | Mandatory (project) | Hooks, game frames, templates, mixins | Patch-day traceability | docs/code-rules.md "Blizzard touch points"; tests/blizzard | An untagged hook; a contract nothing names | Names the patch check pins by itself |
| S-16 | quality | Comments say why, not what; no plan labels, decision numbers or history in shipped files; docs say what the code does now | Mandatory (project) | Shipped files, README, docs | Stale or narrating comments mislead the next change | docs/code-rules.md "Before every review request" items 4-5 | "R018", "D021", "now", "fixed", a comment restating the line | A cited spec or upstream issue |
| S-17 | quality | Lua conventions the codebase already follows: one module table per file from the addon vararg, PascalCase exports, camelCase locals, tabs, early returns | Style | Shipped Lua | Consistency | observed across files; no external Lua style guide is adopted | A file with a different module pattern | Data files |
| S-20 | quality | Desk builds with zero analyzer and style findings (`latest-recommended`, warnings as errors) and `dotnet format` reports nothing | Mandatory (project) | desk/src, desk/tests | The build is the lint | desk/Directory.Build.props; desk/test.ps1 | A `#pragma warning disable` or `SuppressMessage` without a stated reason | A suppression with its reason |
| S-21 | correctness | Win32 interop is correct: delegates passed to hooks stay rooted, hooks are removed on exit, low-level hook callbacks return quickly and never block on the game, handles are released, `SetLastError` is declared where the error is read, struct layouts match | Mandatory | Native.cs and every caller | A collected delegate crashes the process; a slow hook is silently removed by Windows and input lags system-wide | Microsoft Learn: LowLevelKeyboardProc, SetWindowsHookEx (established knowledge, not re-read) | A hook delegate held only by a local; blocking work in the callback | None |
| S-22 | correctness | WinForms objects are touched on the UI thread only; timers, forms, icons and native resources are disposed | Mandatory | Forms, tray, background activation worker | Cross-thread exceptions and leaks in a long-running tray app | Microsoft Learn: Control.Invoke, IDisposable (established knowledge) | A worker thread reading a control; an undisposed NotifyIcon | None |
| S-23 | correctness | Desk writes to a WoW SavedVariables file only while no client runs, only the HaploBoxItems value, staged, verified, atomic, with a backup; reads treat the file as data, bounded in size, never executed | Mandatory | ItemMerge.cs, SavedVariablesReader.cs, LuaTable.cs | Loss of the owner's addon settings or item data | desk/README.md "Item data between accounts" | A write without the byte-for-byte recheck; unbounded recursion in the reader | None |
| S-24 | correctness | Desk never sends, copies or synthesises game input and never reads game memory; a hotkey only changes window layout and focus | Mandatory | Hooks, activation, swap code | Blizzard's input-broadcasting policy | docs/compliance.md "Ground rules"; desk/README.md policy section | `SendInput`, `PostMessage` of key or mouse messages to a client, `ReadProcessMemory` | `WM_CLOSE` for Restart client, which the README documents |
| S-25 | correctness | Settings are validated on load and save, saved atomically with a backup; a crash never leaves windows or the system tracking setting changed without a recovery path | Recommended | AppSettings.cs, WindowTracking.cs, WindowManager.cs | The app changes system-wide state | desk/README.md "Configuration", "Mouse focus" | A partial write; a system parameter changed with no restore record | None |
| S-26 | quality | C# follows the SDK analyzers and the .NET naming rules; internals that encode a Windows or game quirk carry a comment saying why | Recommended | desk/src | Interop quirks are not recoverable from the code | Directory.Build.props; project comment rule | A magic delay or style flag without its reason | Self-evident code |
| S-30 | quality | The Python and PowerShell tooling is checked by its stack's linter (ruff, PSScriptAnalyzer) or the gap is recorded | Recommended | tests/*.py, tools/*.py, docs/render_docs.py, desk/*.ps1 | The patch check is 700+ lines that gate every change | owner's engineering rules ("No linter: name the stack's standard one and report the gap") | A tooling file no linter reads | None |
| S-31 | correctness | The checks fail closed: a missing tool, a skipped stage or a parse failure is a failure or a printed skip, never a silent pass | Mandatory | tests/run.py, tests/blizzard/check.py, desk/test.ps1 | A green run that checked nothing | tests/run.py docstring | An exception swallowed into "ok"; a stage that returns 0 when its input is missing | The printed, deliberate skips |
