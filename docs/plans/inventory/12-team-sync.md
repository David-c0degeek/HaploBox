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
- [x] **12.2** (product-owner) Five toons grouped: each sees the others' items after a change.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: whispers only to accepted team members grouped now, checked at send and at receive; the strict record parser; records taken only as answers to own requests.
- Fix before closing: none.
- Record: the owner expected to see alts that were offline; the sync only reaches grouped members by design, and Desk's merge (14) fills the rest. Lesson added: an owner check states what a feature does not cover.
- Risk: none open; 12.2 passed.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 12.1 · ItemSync.lua module "itemsync": digests, requests and paced records over kind X to grouped team members only; strict record parser; own-account keys never taken; records only as answers to own requests. HB.SendText opts (limit, check, paced); HB.ItemCharacters/HB.ItemStore; bag window lists team characters. test_itemsync.lua (13: a record before the request went out is refused; requests bounded to two out at a time, timed from when they went out, expired ones make room; also a paced big digest with a team message between, and the 5-minute digest that re-asks a lost answer). docs/item-data.md team section and wire format, README row, code-rules rows. python tests/run.py lint 0, 858/858.
