# 03 - Tests That Catch Secret Misuse

## Goal
The test stub and a source scan catch the misuse of secret values that today only the game shows. Built only as far as 03.1 shows a need. Report §5, T3, T7, T9.

## Integration analysis
- **Existing:** tests/stubs.lua marks secrets as plain values in a set; HB.secret, HB.Str, HB.Readable, HB.Read guard shipped code; tests/blizzard/pinned.txt already carries the client's flags for secret returns (89 entries) and secret arguments (332), and nothing reads them.
- **Preserve:** real Lua 5.1; a fresh state per test; the stubs' documented limits in one place.
- **Reuse:** pinned.txt as the one source of which calls answer secrets; the luacheck pass for anything a linter can already say.
- **Risk:** a stricter stub fails many tests at once for reasons that are the tests' own. Switch it on file by file.

## Boxes
- [x] **03.1** (agent) **Found: ClickCast.lua, the unit menu's kind (fixed).** Show one real misuse first: a place in shipped code where a secret is compared, added, indexed or tested and today's suite stays green. Recorded with file and line. If none is found in a bounded search, 03.2 to 03.4 are abandoned with a decision row.
- [x] **03.2** (agent) **Built: W.secret() in the stubs.** Secrets in the stub that raise on arithmetic, ordering and indexing, for the files 03.1 points at first.
- [x] **03.3** (agent) **Built as restricted-map coverage for UnitIsUnit only (the one documented rule a finding supports), not for every flagged call.** Calls flagged in pinned.txt answer secrets in the stub while a test says "in combat".
- [x] **03.4** (agent) **Built for direct calls only; aliases and kept results are not covered.** A source scan for what a run cannot raise: a truth test or equality on a value that came from a flagged call without a guard between.
- [ ] **03.5** (agent) The combat-lockdown rule for frames anchored to a protected frame: read the client source; only if it holds on Forever does the stub learn it.
- [ ] **03.6** (agent) Raw protected calls counted per file, the count only allowed to fall; and a finder for functions in table fields, default keys and settings nothing reads. Both feed Roundoff 10.6.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 03.1 to 03.4.
  - 03.1, the search: every function the client's generated documentation flags with a secret return (232) against direct calls in the 111 shipped files: 16 functions, 44 sites. Found: ClickCast.lua's menuKind tested UnitIsUnit three times and UnitInRaid once with no guard. The client documents UnitIsUnit as secret for "comparisons involving compound unit tokens" on a map that restricts addons (SecretPredicatesDocumentation.lua:122); the target-of-target frame's unit is "targettarget" and takes click bindings. The game raises on a truth test of a secret; a pcall around menuKind hid that, so a Menu binding on that frame did nothing in a dungeon. The suite was green because the stub answered a plain boolean. The other sites are guarded, hand the value to a widget, or ask about "player", whose identity the same file documents as never secret. For plain tokens (focus, a raid member against "pet") the rule is "based upon supplied unit tokens" and is not determinable from the source: not claimed.
  - The fix: menuKind asks through HB.Call, so a hidden answer counts as "not that one" and the next test decides; the pcall around it is gone. Not claimed: that every such unit now gets a menu. A unit that is no player and matches nothing readable still has no kind. HB.FromGroup had the same shape inside a pcall and is written the same way; it stays a strict boolean, false when nothing can be read, and a raid member behind a hidden comparison now counts (before: the error made it false).
  - 03.2: W.secret() gives a secret that raises on arithmetic, ordering, concatenation, indexing and calling; each is tested on its own. Lua 5.1 cannot raise on a truth test or on == against a plain value, and the stub's header says so.
  - 03.3: with W.restrictedMap, the stub's UnitIsUnit answers such a secret when either token is compound. Failing first: "by what can be read of it, not SELF: expected PARTY, got SELF". No other flagged call answers secrets on its own: 03.1 showed no site for them, and the client's rules differ per predicate, so "in combat" as one switch would be wrong.
  - 03.4: tests/run.py secrets(): a direct call of a function pinned.txt flags (29) that is itself a condition fails the run; "player" is exempt for the two identity predicates only. It reads the file as Lua tokens (the touch-point checker's), so a string or a comment is never code, grouping brackets and a line break inside the call do not hide a condition. Its own cases run first (negation, equality either side, and/or, while, grouping, a line break, a guarded call, an assignment, a string, a comment). On the code before the fix it named ClickCast.lua:125, 126, 129, 133 and Core.lua:1068; now none. Not covered, by design: a call through a local alias, and a result kept in a variable and tested later.
  - Checks: reuse searched: HB.Call (used), the stub's W.secrets set (extended, not replaced), run.py's hook_misuse and media as the shape for the scan. Orphans: the pcall around menuKind.
