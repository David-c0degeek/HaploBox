# 10 - Item Data Per Character

## Goal
Each toon records its own characters' items where they are (bags, bank tabs CharacterBankTab_1..9, keyring bag -1, mail, owned auctions, equipped), gold and currencies, in a compact versioned saved format. A version change rebuilds from the game; no old-format readers (D003). Switchable module.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Feature comparison from 00.6.
- Uses the group, number and assembler helpers from 02 and 03.

## Boxes
- [ ] **10.1** (agent) Characters keyed like the game names them on Forever (name and ruleset); items stored compactly as item ID and count, the full link only when it carries more; bags 0-5 and keyring -1, bank tabs 6-14 while the bank is open, mail, owned auctions (C_AuctionHouse.GetOwnedAuctions), equipped, money, currencies. Format written down (docs) and recorded on each scan; tests; saved size measured on a full character.
- [ ] **10.2** (product-owner) In game: visit the bank, mailbox and auction house; the data matches what the character has. Also report: is there a reagent bag slot, is the keyring shown, is the guild bank in use.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
