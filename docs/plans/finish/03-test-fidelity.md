# 03 - Tests That Catch Secret Misuse

## Goal
The test stub and a source scan catch the misuse of secret values that today only the game shows. Built only as far as 03.1 shows a need. Report §5, T3, T7, T9.

## Integration analysis
- **Existing:** tests/stubs.lua marks secrets as plain values in a set; HB.secret, HB.Str, HB.Readable, HB.Read guard shipped code; tests/blizzard/pinned.txt already carries the client's flags for secret returns (89 entries) and secret arguments (332), and nothing reads them.
- **Preserve:** real Lua 5.1; a fresh state per test; the stubs' documented limits in one place.
- **Reuse:** pinned.txt as the one source of which calls answer secrets; the luacheck pass for anything a linter can already say.
- **Risk:** a stricter stub fails many tests at once for reasons that are the tests' own. Switch it on file by file.

## Boxes
- [ ] **03.1** (agent) Show one real misuse first: a place in shipped code where a secret is compared, added, indexed or tested and today's suite stays green. Recorded with file and line. If none is found in a bounded search, 03.2 to 03.4 are abandoned with a decision row.
- [ ] **03.2** (agent) Secrets in the stub that raise on arithmetic, ordering and indexing, for the files 03.1 points at first.
- [ ] **03.3** (agent) Calls flagged in pinned.txt answer secrets in the stub while a test says "in combat".
- [ ] **03.4** (agent) A source scan for what a run cannot raise: a truth test or equality on a value that came from a flagged call without a guard between.
- [ ] **03.5** (agent) The combat-lockdown rule for frames anchored to a protected frame: read the client source; only if it holds on Forever does the stub learn it.
- [ ] **03.6** (agent) Raw protected calls counted per file, the count only allowed to fall; and a finder for functions in table fields, default keys and settings nothing reads. Both feed Roundoff 10.6.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
