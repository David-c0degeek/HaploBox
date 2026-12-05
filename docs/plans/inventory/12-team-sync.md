# 12 - Team Item Sync

## Goal
Item data reaches the team: digests, requests and chunks go only to accepted team peers who are grouped now, as addon whispers, checked at send and at receive. Each account is authoritative for its own characters; the own account's alts come from the local data. Follows S-3 (no sends in blackout).

## Integration analysis
- Reused: Core's protocol table (new kind X: team, whisper only), HB.Whisper with its send-time check, HB.SendText and HB.NewAssembler (extended, not duplicated: SendText opts limit, check and paced; current callers unchanged), HB.TeamMembersInGroup, HB.Notify (ItemDataChanged from Items.lua), HB.ItemStore.
- Behaviour kept: the shared send queue's rate and order; a long item text never holds other messages (one piece queued at a time).
- Integration point: own module ItemSync.lua after Items.lua; received data under HaploBoxItems.team; readers through HB.ItemCharacters (bag window menu and offline view).
- Not sent: the account bank.

## Boxes
- [x] **12.1** (agent) Sync with tests, including an outsider in a mixed party who receives nothing.
- [ ] **12.2** (product-owner) Five toons grouped: each sees the others' items after a change.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 12.1 · ItemSync.lua module "itemsync": digests, requests and paced records over kind X to grouped team members only; strict record parser; own-account keys never taken; records only as answers to own requests. HB.SendText opts (limit, check, paced); HB.ItemCharacters/HB.ItemStore; bag window lists team characters. test_itemsync.lua (13: a record before the request went out is refused; requests bounded to two out at a time, timed from when they went out, expired ones make room; also a paced big digest with a team message between, and the 5-minute digest that re-asks a lost answer). docs/item-data.md team section and wire format, README row, code-rules rows. python tests/run.py lint 0, 858/858.
