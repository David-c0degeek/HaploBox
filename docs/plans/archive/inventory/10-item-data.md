# 10 - Item Data Per Character

## Goal
Each toon records its own characters' items where they are (bags, bank tabs CharacterBankTab_1..9, keyring bag -1, mail, owned auctions, equipped), gold and currencies, in a compact versioned saved format. A version change rebuilds from the game; no old-format readers (D003). Switchable module.

## Integration analysis
- Existing code: Supplies.lua reads bags (C_Container through pcall, only for conjured supplies); Core.lua counts free slots. Neither keeps item data; nothing to extend into a store.
- Reused: HB.NewModule (switch), HB.secret and HB.Str, HB.UnitIdent (key name), HB.AfterCombat (combat wait). New shared helper HB.IsForever (Core), also used by Dispels' client check, which had its own copy.
- Integration point: own module Items.lua and its own saved variable HaploBoxItems, outside settings and profiles, so profile strings and Desk read stay apart.
- Client scope: WoW Forever only (Codex: Classic Era and Retail container numbers collide with Forever's); containers by Enum.BagIndex names, never literals.
- Mail and currency coverage recorded (loaded/total, partial) so 12 and 13 never take unseen data as removed.

## Boxes
- [x] **10.1** (agent) Characters keyed like the game names them on Forever (planned: name and ruleset; shipped: the full Forever name, surname included, with no realm or ruleset part, because Forever gives no readable realm, see docs/item-data.md and slice 4); items stored compactly as item ID and count, the full link only when it carries more; bags 0-5 and keyring -1, bank tabs 6-14 while the bank is open, mail, owned auctions (C_AuctionHouse.GetOwnedAuctions), equipped, money, currencies. Format written down (docs) and recorded on each scan; tests; saved size measured on a full character.
- [x] **10.2** (product-owner) In game: visit the bank, mailbox and auction house; the data matches what the character has. Also report: is there a reagent bag slot, is the keyring shown, is the guild bank in use.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: the compact entry format and the keep-the-last-read rules for partial reads (mail, auctions, bank tabs still loading).
- Fix before closing: none.
- Record: CH-MISS-1 (pre-mortem.md): the key depended on a realm name WoW Forever does not give, so nothing was saved and only the owner's check showed it, twice. CH-MISS-5: a bank tab still loading (0 slots) replaced a filled tab with nothing; Codex found it before merge, fixed with readTabs keeping the last read (tests/test_items.lua). Lessons added.
- Risk: the key is the "First Last" name with no realm; two characters of the same name on two realms would share a record. Accepted: Forever gives no readable realm, and the name is unique in the region.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 10.1 · Items.lua module "items", HaploBoxItems format 1 (docs/item-data.md), HB.IsForever shared with Dispels, README row, code-rules row. Tests test_items.lua (16): compact entries, link rule, keyring gate, unreadable and secret keep previous, bank kept after close, combat wait, equipped/money/currencies with partial, mail partial and complete empty, mailbox closed before the read and unknown total keep the last mail, auctions only on a full answer (partial then full empty) and only active ones (sold skipped), currency mail attachments skipped, an unreadable currency row keeps the last list,  format replace, other client and module off write nothing, full character 20975 bytes. python tests/run.py lint 0, 828/828.
- 2026-12-05 · slice 2 · 10.1 · owner request: the shared account bank (AccountBankTab_1..9, bags 15-23) recorded once under HaploBoxItems.account while the bank is open and C_Bank.CanViewBank(Account) is true; same keep-the-last-read rules. docs/item-data.md, README. Test: not viewable writes nothing, tabs read, not in the character bank, closed before the read and unreadable keep the last read.
- 2026-12-05 · slice 3 · 10.2 · owner check: chars stayed empty on all five accounts (bag picker showed "nil"): WoW Forever gives no GetNormalizedRealmName, so the key was never known. HB.RealmName() in Core (normalized name, else GetRealmName without spaces or hyphens) used by HB.CharKey and the item tooltips; the keyring keeps GetKeyRingSize() slots (HB.ContainerSlots). Owner answers: a reagent bag yes, keyring shown. 10.2 stays open for the recheck. Test: Forever realm "Pv P" saves under "Haplo-PvP"; keyring 32 reported, 4 kept.
- 2026-12-05 · slice 4 · 10.2 · second owner check: still empty. Neither realm function is readable on WoW Forever, so the key is now the character name alone (HB.CharKey = UnitIdent; HB.RealmName and the tooltip short name removed). The bank is read at once on opening as well as a moment later (a quick visit closed before the timer), and tabs still showing no slots keep the last read. Tests: key with both realm functions nil, quick open/close, a loading tab keeps the last read.
