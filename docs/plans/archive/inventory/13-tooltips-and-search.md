# 13 - Tooltip Owner Lines And Search

## Goal
Item tooltips list who has the item and where (mock-up D:/repos/HaploBox/concept/itemlocationss.webp), through TooltipDataProcessor.AddTooltipPostCall for items; a search window finds items across every known character.

## Integration analysis
- Reused: HB.ItemCharacters (own + team), HB.Notify (ItemDataChanged, new TeamItemsChanged from ItemSync), UI.Input, UI.ScrollArea, UI.Button, HB.Style.ClassColor, RegisterSlash.
- One helper per job: Bags' private parseEntry became HB.ParseItemEntry with bounds (id 1..2147483647, count 1..1000000) and is also the wire check in ItemSync; Bags' placeWindow and unlockElement became HB.Unlock.PlaceWindow / WindowElement, used by the bag, bank and search windows.
- Behaviour kept: tooltip lines through TooltipDataProcessor.AddTooltipPostCall only (S-6); the Tooltip look's ALL post-call restyles them; secret ids skipped (S-1).
- Integration point: ItemOwners.lua with two modules (itemowners, itemsearch), independent switches; class stored per character and carried in the team record (x/ field).

## Boxes
- [x] **13.1** (agent) Tooltip lines and search window; tests.
- [x] **13.2** (product-owner) In game: tooltip lines and search match the data; switch Syndicator off after the check.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: owner lines only through TooltipDataProcessor's post-call; HB.ParseItemEntry as the one bounded entry reader, also the wire check.
- Fix before closing: none left; the item search's own item info reader moved to HB.ItemInfo in the sweep (fce93ef).
- Record: nothing new.
- Risk: none open; 13.2 passed.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 13.1 · ItemOwners.lua: "Item owners on tooltips" (Inventory / Total, one line per character with class icon and colour, places, account bank, ten lines + rest) and "Item search" (/hb find, Find on the bag window, names loaded on demand). HB.ParseItemEntry (bounded, also the wire check), HB.ItemOwners/KnownItemIds index, class per character and in the team record, HB.Unlock.PlaceWindow/WindowElement from Bags. test_itemowners.lua (9: names via ITEM_DATA_LOAD_RESULT, asked once, a failed load ends in nothing found), test_bags Find button. Docs: item-data.md, README rows, code-rules rows. python tests/run.py lint 37 files 0, 872/872.
