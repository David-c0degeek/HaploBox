# 05 - Training

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
What's Training's job (class spells each toon can learn now and at later levels, with cost) plus professions and recipes, and a per-toon summary on the leader ("Darkheart: 3 spells, 2 recipes, 1g 20s"); extends Train all.

## Integration analysis
Seeds from research (§2, §6): Vendor.lua Train all (150-172); What's Training (MIT) Forever spell tables may be adopted with the notice.
Seeds (00.8): Vendor.lua Train all (trainer API already used); What's Training (MIT) data; research §3.4 (the trainer list only while the window is open).

## Boxes
- [ ] **05.1** (agent) Data: What's Training's MIT class spell tables adopted with its notice (licence text kept, README credit); professions and recipes: what each profession trainer offers, recorded per toon when its trainer window is open (the list exists only then), with skill and cost. Tests: table read, a trainer visit recorded. Harness: trainer stubs (GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, C_Trainer.GetTrainerType).
- [ ] **05.2** (agent) This toon: class spells to train now and at the next levels with cost, professions and recipes it can learn now with cost; Train all (Vendor.lua) unchanged. Tests per kind.
- [ ] **05.3** (agent) Team summary on the leader: per toon "3 spells, 2 recipes, 1g 20s" over HaploBox messages. Tests: summary, a toon leaving.
- [ ] **05.4** (product-owner) In game: compare with What's Training at a class and a profession trainer; then uninstall What's Training.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
