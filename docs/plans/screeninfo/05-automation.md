# 05 - Vendor, Summon, Loot And Trainer Automation

## Goal
Sell junk, repair (guild funds first when allowed), accept a summon out of combat, no loot warnings and a train-all button, each its own switch with a modifier key to skip, like Leatrix Plus (ideas only).

## Integration analysis
TBD at 00.8 (existing code, behaviour to preserve, reuse, integration point, references compared).

## Boxes
- [ ] **05.1** (agent) Merchant: sell grey items (a keep list), repair with guild funds first; a summary line; Shift skips; tests.
- [ ] **05.2** (agent) Accept summon (not in combat) and train all at trainers; loot warnings only as 00.8 settles them: docs/compliance.md keeps the bind-on-pickup and roll prompts for the player today (Faster Loot), so which prompts, if any, a single toon may confirm on its own is the owner's decision, recorded in §4 and compliance.md before it is built; tests.
- [ ] **05.3** (product-owner) In game: a vendor visit sells junk and repairs; a summon is accepted; loot prompts behave as decided at 00.8; train all learns every available skill.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
