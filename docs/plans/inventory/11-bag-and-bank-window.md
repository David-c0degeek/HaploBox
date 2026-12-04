# 11 - Bag And Bank Window

## Goal
One bag window and a bank window, the keyring, and an offline view of any known character, in the HaploBox style kit; replaces Bagnon/BagBrother. Placed in unlock mode; switchable.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Bagnon/BagBrother and EllesmereUIBags: ideas only (00.1 licences).
- Secure item templates; no secure changes in combat.

## Boxes
- [ ] **11.1** (agent) Pre-mortem; item buttons on ContainerFrameItemButtonTemplate made out of combat; Blizzard bag and bank frames hidden by reparenting from hooksecurefunc (never replacing their globals); window, bank tabs and keyring; offline view; tests.
- [ ] **11.2** (product-owner) In game, also in combat (the item template is not secure, so this is the check that item use works): use, move, split and sell items; bank and keyring; offline view of an alt.
- [ ] **11.3** (product-owner) Switch Bagnon/BagBrother off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
