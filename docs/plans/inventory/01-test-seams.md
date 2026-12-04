# 01 - Test-Only Exports Under One HB.Test Table

## Goal
Every function the addon exports only for its tests lives under one `HB.Test` table (D002), and no shipped code calls into `HB.Test`. The rule is written in docs/code-rules.md and a check in `tests/run.py` fails when shipped code reads `HB.Test`.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Audit 2026-12-03 M3 counted 29 test-only exports; audit 2026-12-04 S4 asked for the rule.
- tests/run.py is the place for the check; code-rules.md holds the rule.

## Boxes
- [ ] **01.1** (agent) Confirm the 37 test-only exports in research.md with a fresh repo-wide caller search (shipped callers: none); remove HB.OptionsSelect and HB.Profiles.ACCOUNT, which have no caller at all.
- [ ] **01.2** (agent) Move them under `HB.Test`; tests updated; `python tests/run.py` green with the same test count.
- [ ] **01.3** (agent) A check in `tests/run.py` fails when a shipped file reads `HB.Test`; rule added to docs/code-rules.md.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
