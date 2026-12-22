# 08 - Desk Self-Test In Its Own Exe

## Goal
The self-test and the mock test client live in a separate test project; HaploBoxDesk.exe ships without `--self-test` and `--test-client` (R1, D004).

## Integration analysis
Recorded before the first box:
- SelfTest.cs, SwapTests.cs, TestClientForm, Program switches; test.ps1 ran them (smoke-test.ps1 tests only the packaged Desk and is unchanged).
- Chosen: a WinExe test project, desk/tests/HaploBoxDesk.Tests, referencing Desk; Desk exposes its internals to it (InternalsVisibleTo). The suite keeps its namespace, so the moved files did not change beyond the summary comment. The mock client is the test exe started with --test-client N (SelfTest.StartClient spawns its own exe, as before).
- Shared: desk/Directory.Build.props holds the framework, WinForms and lint settings for both projects; Program.ConfigureApplication is the one WinForms start-up both mains call. The settings fixture moved to the test project; Desk's settings.default.json reaches the test output through the project reference.
- Guard: the settings group checks that Desk's assembly has no SelfTest, TestClientForm or TestNative; test.ps1 fails when the test output lacks the fixture or the defaults.

## Boxes
- [x] **08.1** (agent) Test project (WinExe) runs every self-test group against the product code; the product exe has no test switches; test.ps1 updated and green.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: no test type left in desk/src (git grep SelfTest, TestClientForm, TestNative); the shared start-up is one helper (Program.ConfigureApplication); the lint settings live once in desk/Directory.Build.props.

Captain Hindsight, 2026-12-04:
- Keep: the assembly check in the settings group, which fails if test code comes back into Desk.
- Fix before closing: none.
- Record: the test exe is the mock client too, so a desktop run needs no second build.
- Risk: none open.
- Verdict: CLOSE (navigator AGREE).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 08.1 · test exe project, three files moved, TestClientForm in its own file, Desk's test switches gone, Directory.Build.props, test.ps1 on the test exe. Verified: dotnet format both projects and Release build 0 warnings; groups settings, fixtures, tracking-marker, team, roles, controls-ui, assignment, restart, hotkeys, activation, hooks 206 pass (mock clients spawned from the test exe; two synthetic-pointer checks skipped, Desk running); build.ps1 dist holds no test exe or fixture; smoke-test.ps1 passed.
