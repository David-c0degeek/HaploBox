# 08 - Desk Self-Test In Its Own Exe

## Goal
The self-test and the mock test client live in a separate test project; HaploBoxDesk.exe ships without `--self-test` and `--test-client` (R1, D004).

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- SelfTest.cs, SwapTests.cs, TestClientForm, Program switches; test.ps1 and smoke-test.ps1 run them.

## Boxes
- [ ] **08.1** (agent) Test project (WinExe) runs every self-test group against the product code; the product exe has no test switches; test.ps1 updated and green.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
