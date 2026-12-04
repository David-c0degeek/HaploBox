# 05 - Remove Every Compatibility Path

## Goal
No code stays for older builds, older saved data or toons on a different version (D003). The Hazards sound migration and the layout-share leftovers already went in 2da09f6. Left (research.md): W, Y and K still accepted on the group channel, and comments and test titles written for older builds. Current-data handling listed under Keep in research.md stays.

## Integration analysis
Recorded before the first box:
- 00.4 lists every path and what is lost.
- Roadmap P007 rollback clause superseded by P017.
- 05.0 finding: the game's AddOns/HaploBox is a junction to HaploBox-dev, not main, so the all-in-one tree of the time wrote every saved file. Three formats on disk (leader 12-04 11:57, followers 12-04 11:24 and 12-03 23:21); fixtures from all three, sanitized (names, GUID; profile-share text and macro names checked decoded, Codex review), provenance as inferred commit ranges in tests/fixtures/savedvariables/README.md. On the code before this subject they load with nothing lost; login only adds clickBlizzard to the oldest.
- Kept, as agreed in research.md: the stats parser still reads a short or empty field as unknown (input checking, not a version path); client API fallbacks.

## Boxes
- [x] **05.0** (agent) Before any edit: capture sanitized fixtures of the owner's current HaploBox saved files (research.md, Fixtures) with source path, date and build recorded; a test loads them as they are today. Find out which build really wrote each file (the game loads main; merges are the owner's), and if that format differs from all-in-one, cover it too. Provenance paths are redacted, and the fixture content is checked for private values (names, realms, whispers, notes) before it is committed.
- [x] **05.1** (agent) The fixtures from 05.0 (owner's current saved data) load with no loss after the change; W, Y and K whisper-only, test_protocol's old-peer case removed, older-build comments and test titles reworded; orphan search repo-wide.
- [x] **05.2** (agent) docs/code-rules.md: no compatibility code before the first stable release.
- [x] **05.3** (product-owner) After /reload on every toon: no Lua errors, settings as expected.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: nothing left reads the removed group-channel path for W, Y and K; git grep for older-build wording (older build/version/HaploBox, old peer/format, 0.9.0 or later) finds only docs/plans, the roadmap, the changelog and a dated audit report, which record history. No new helper: the fixture test uses login() from tests/helpers.lua.

Captain Hindsight, 2026-12-04:
- Keep: fixtures of real saved files with a no-loss test, run before and after the change.
- Fix before closing: none in code.
- Record: lesson on the junction (lessons.md); AGENTS.md's "the game loads it" is wrong, for the owner to reword.
- Risk: the fixtures are a snapshot; a later change that renames a setting will fail the test, which is the point, but the fixture must then be refreshed from the game, not edited by hand.
- Verdict: CLOSE (navigator AGREE; the owner's /reload check 05.3 passed 2026-12-04).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 05.0-05.2 · fixtures + test_saved_fixtures.lua (passes before and after); W, Y, K whisper only, the group-channel test replaced by a denial test for all three (Codex); older-build comments in Core, Party, README and test titles reworded; code-rules rule. python tests/run.py 765/765, lint 0.
- 2026-12-04 · owner check · 05.3 · the owner reported every in-game and Desk check fine ("Everything works perfectly").
