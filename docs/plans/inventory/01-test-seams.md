# 01 - Test-Only Exports Under One HB.Test Table

## Goal
Every function the addon exports only for its tests lives under one `HB.Test` table (D002), and no shipped code calls into `HB.Test`. The rule is written in docs/code-rules.md and a check in `tests/run.py` fails when shipped code reads `HB.Test`.

## Integration analysis
Recorded before the first box:
- Audit 2026-12-03 M3 counted 29 test-only exports; audit 2026-12-04 S4 asked for the rule.
- tests/run.py is the place for the check; code-rules.md holds the rule.
- Existing code: 30 `HB.X` hooks and 7 nested ones (Unlock, UI, Profiles), research.md. Reused: the TOC file list and the syntax stage of tests/run.py. Nothing new besides the table and the check. Flat names, the table name as prefix for nested hooks (UnlockMover); Core.lua makes the table because it loads first.

## Boxes
- [x] **01.1** (agent) Confirm the 37 test-only exports in research.md with a fresh repo-wide caller search (shipped callers: none); remove HB.OptionsSelect and HB.Profiles.ACCOUNT, which have no caller at all.
- [x] **01.2** (agent) Move them under `HB.Test`; tests updated; `python tests/run.py` green with the same test count.
- [x] **01.3** (agent) A check in `tests/run.py` fails when a shipped file reads `HB.Test`; rule added to docs/code-rules.md.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: every moved hook still has a test reader (UIAsking through tests/stubs.lua); the two hooks with no reader at all were removed; no comment or doc outside docs/plans and the audits names an old hook (git grep).

Captain Hindsight, 2026-12-04:
- Keep: one flat table, a guard that checks each use on its own (a line that defines one hook and reads another fails), code-rules saying where test hooks go.
- Fix before closing: none.
- Record: nothing new for the program; the guard is in code-rules.
- Risk: the guard reads text, so a hook reached through another name (an alias of HB under a new local) would pass; reviews still read the diff.
- Verdict: CLOSE (after the navigator's AGREE).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 01.1-01.3 · 37 hooks on HB.Test, HB.OptionsSelect and HB.Profiles.ACCOUNT removed, guard in tests/run.py, code-rules rule; python tests/run.py 738/738, lint 0 warnings, guard shown to fail on a planted read (Options.lua) and on read, alias, compare and define-plus-read lines.
- 2026-12-04 · slice 2 · 01.3 · review round 1: the guard allows spaces around the dots and also checks key binding bodies; shown to flag `HB . Test.FindSetting` and a planted `HaploBox.Test.UIAsking()` in a binding; 738/738, lint 0.
