# 05 - Training

> SCOPED (D001, owner 2026-12-09): boxes are written in 00.8.

## Goal
What's Training's job (class spells each toon can learn now and at later levels, with cost) plus professions and recipes, and a per-toon summary on the leader ("Darkheart: 3 spells, 2 recipes, 1g 20s"); extends Train all.

## Integration analysis
Seeds from research (§2, §6): Vendor.lua Train all (150-172); What's Training (MIT) Forever spell tables may be adopted with the notice.

## Boxes
- [ ] **05.1** (agent) TBD after D001.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
