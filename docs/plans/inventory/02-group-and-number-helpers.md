# 02 - Group Helpers And Number Checks

## Goal
One set of party and raid helpers in Core replaces the hand-written unit loops and the three "team members in my group" helpers (R008); one finite/clamp helper replaces the six ways of checking numbers (R009). Behaviour stays the same.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Hand loops: Core.lua SetTeamFromGroup, Cast.lua teamTank, Hazards, Pets (audit 2026-12-04 P1, P2, P3).
- Number checks: audit P5.
- Team sync (12) will use the group helpers for "accepted peer, grouped now".

## Boxes
- [ ] **02.1** (agent) Tests pin the current behaviour of each loop and helper being replaced.
- [ ] **02.2** (agent) One set of group helpers in Core with explicit scopes; every hand loop and old helper replaced and removed; docs/code-rules.md lists the helpers.
- [ ] **02.3** (agent) One finite/clamp helper in Core; the six variants replaced and removed.
- [ ] **02.4** (product-owner) In a group in game: team frame, tank pick, hazard sounds and pet bars behave as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
