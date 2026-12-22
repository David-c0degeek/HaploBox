# 01 - Open Bugs

## Goal
Known faults diagnosed from evidence, fixed at the cause, each with a test where the harness can show it.

## Integration analysis
- **Popup border:** Skins/Popups.lua skins the buttons with K.Button; the edge comes from K.Backdrop (Skins.lua) and S.Border (Style.lua). All four edges get the same colour and size, so the code alone does not explain a missing left edge.
- **Bag use blocked (roadmap R029):** the game reads BankPanel.bankType on every right-click use, and that value is tainted after a bank visit. Likely cause, from the game's source (2026-12-22), not yet confirmed in the game: closing HaploBox's bag window calls the game's CloseAllBags from addon code, which leaves the game's FRAME_THAT_OPENED_BAGS tainted. At the next bank visit the bank's OnShow runs OpenAllBags, reads it, and from there writes BankPanel.bankType tainted. The trade hook (OpenAllBags, CloseAllBags) does the same; opening the bags from the bag bar or the minimap runs the game's bag code from addon code too. On a character whose first bank slot is still free to take, the same tainted visit would also have PurchaseBankTab refused (BankFrameMixin:PurchaseFirstSlot).
- **Buy slot blocked:** the bank window's Buy slot opened the game's question from addon code, so its Yes is refused by the game's rules. The owner's error of 2026-12-22 ("tried to call PurchaseBankTab()") fits that, but which step raised it is not confirmed: the bank taint above can raise the same error on opening the bank. The owner's later words (a fresh character, "i can open the bank again") point to the opening. The game has a button template for addons (BankPanelPurchaseButtonScriptTemplate).
- **Bag click probe:** Bags.lua reports a right-click on a bag slot that the game never handled. The owner kept it on 2026-12-19 while still looking.
- **Busy city:** HaploBox cost 2.26 ms a frame standing in Stormwind on 2026-12-19, against 0.12 ms in a Stockade fight. Several event costs were cut after that; no new measurement exists.

## Boxes
- [ ] **01.1** (product-owner) Popup, Yes and No buttons: does the missing edge follow the mouse, and are all edges there with the mouse away?
- [ ] **01.2** (agent) Fix the missing left edge from 01.1.
- [x] **01.3** (product-owner) Bank taint after 01.4: the check in manual-actions.md, a bank visit before and after closing the bag window with its X. Both must read "true".
- [x] **01.4** (agent) Fix the likely cause of the blocked right-click use: HaploBox no longer opens or closes the game's bags from its own code (the bag window's close, the trade hook, the bag bar, the minimap's cells).
- [ ] **01.5** (product-owner) Right-click bag items after a bank visit for a few days; report any blocked action or "bag probe" line.
- [ ] **01.6** (agent) Remove the bag click probe and its test once 01.5 is clean and the owner agrees.
- [ ] **01.7** (product-owner) The name of the Scarlet Monastery quest that did not count for its dungeon on 2026-12-20, or that it shows right since the wings were split.
- [ ] **01.8** (agent) Fix how that quest is filed, if 01.7 still shows it wrong.
- [ ] **01.9** (product-owner) Fixes never confirmed: the bear page after the bear macro, borders after a Desk swap in combat, the flight timer on a route flown before, and no cursor jump on a swap.
- [ ] **01.10** (product-owner) `/hb cpu` in a busy city, standing still for 30 s; send the lines.
- [ ] **01.11** (agent) Cut the costliest handlers if 01.10 shows a real cost, else record the numbers; then remove `/hb cpu`.
- [x] **01.12** (agent) Buy slot clicks through the game's own button template, so the purchase is not refused.
- [ ] **01.13** (product-owner) Buy slot at the bank, then Yes: the slot is bought, no blocked action. Buy slot again and close the bank with the question open: the question closes too.
## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-22, slice 1: 01.12. Buy slot uses the game's template; a test fails with the old code and passes now. The purchase itself can only be seen in the game (01.13). Source reading gave the likely cause of the bank taint, written above; 01.3 now tests it directly.
- 2026-12-22, slice 2: 01.4. The owner reports the bank of a fresh character opens again, one reading "true"; the second reading was not given, so the cause stays likely, not confirmed. The bag window keeps its own open state and only hooks the game's bag functions; 8 of the changed tests fail on the old code, one of them counting its calls of those functions. After its X the game still counts its hidden bags as open, so the next Esc can be used up closing those. With the bag window part off, the minimap's bag and gold cells take no click. Only the game can show that the taint is gone (01.3, 01.5).
- 2026-12-22, slice 3: 01.3. The owner ran the check with the fix in: both readings "true", and the Hearthstone casts after the bank visit. The failing state was never read in the game before the fix, so the cause itself stays the likely one; 01.5 watches it in play.
