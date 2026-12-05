# 15 - Delete The Cheapest Item

## Goal
A HaploBox-styled window lists the cheapest stacks in the bags by vendor value, with the number of free bag slots, and a Delete button on each row (DeleteCheapestItem Reloaded's main window, D009). Nothing is deleted except by a click on a row's Delete button. The window opens by slash command or key, by itself when the bags are full while looting, and when the items offered in a trade need more slots than are free (2 free and 1 offered: no; 3 offered: yes). Switchable. Own code: DeleteCheapestItem is all rights reserved, ideas only.

## Integration analysis
- Existing: Core.lua bagSpace() counts free general-bag slots (local; Bags.lua footer counts again by itself), Loot.lua tracks the loot window and ERR_INV_FULL (closeLootWhenFull closes the loot window 0.3 s later; the delete window stays open), Supplies.lua owns trade handling for its own trades, ItemOwners.lua's search window is the HaploBox window pattern (S.Border, HB.UI.Button, HB.UI.ScrollArea, HB.Unlock.PlaceWindow / WindowElement, a layout corner).
- Behaviour kept: the full-bags loot close and Supplies' trades are unchanged; the new window only listens.
- Reuse: share Core's free-slot count (one helper for Bags.lua and the new window); the window follows the search window's build; Bags.lua's money text becomes shared if the rows need it.
- Not copied: no auto delete, no ignore list, no auction prices, no sell button, no soul shard limit (owner: no more than the DCI window).
- Risks: deleting the wrong item (pre-mortem PM-15 to PM-17).

## Boxes
- [x] **15.1** (agent) Pre-mortem (deleting the wrong item); feature with tests.
- [x] **15.2** (product-owner) In game: the window lists and deletes the expected item; it opens by itself with full bags while looting and for a trade that needs more slots than are free; switch DeleteCheapestItem off after the check.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: one place deletes (the row's Delete click); every filter fails closed and runs again at the click.
- Fix before closing: none left. The sweep's shared item info made an unrelated item's info settle a waiting delete early (Codex reproduced it); fixed with queueRedraw and a regression test (fce93ef).
- Record: PM-15 to PM-17 Prevented Prediction (tests; the owner saw only the expected deletes). PM-22 Prevented Prediction. CH-MISS-4: the early settlement, which no prediction named. Lesson added.
- Risk: none open; 15.2 passed.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 15.1 · Cheapest.lua module cheapest (off by default): window with free slots and the cheapest listable stacks (general bags only; Hearthstone, quest, soulbound, above Uncommon, equipment set, locked and unreadable left out), Delete per row with slot, cursor and post-delete checks; opens by /hb cheapest, binding, full bags while looting (game loot count, independent of the Loot module) and a trade offering more items than free slots. HB.BagSpace and HB.FormatMoney shared in Core (Bags.lua uses FormatMoney). test_cheapest.lua (11, including a bag that changed kind, an unknown item class, an unreadable slot after the delete and overlapping delete checks). README, compliance row, code-rules row. python tests/run.py lint 38 files 0, 890/890.
