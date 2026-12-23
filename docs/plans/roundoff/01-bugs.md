# 01 - Open Bugs

## Goal
Known faults diagnosed from evidence, fixed at the cause, each with a test where the harness can show it.

## Integration analysis
- **Popup border:** Skins/Popups.lua skins the buttons with K.Button; the edge comes from K.Backdrop (Skins.lua) and S.Border (Style.lua). All four edges get the same colour and size, so the code alone does not explain a missing left edge.
- **Bag use blocked (roadmap R029):** the game reads BankPanel.bankType on every right-click use, and that value is tainted after a bank visit. Likely cause, from the game's source (2026-12-22), not yet confirmed in the game: closing HaploBox's bag window calls the game's CloseAllBags from addon code, which leaves the game's FRAME_THAT_OPENED_BAGS tainted. At the next bank visit the bank's OnShow runs OpenAllBags, reads it, and from there writes BankPanel.bankType tainted. The trade hook (OpenAllBags, CloseAllBags) does the same; opening the bags from the bag bar or the minimap runs the game's bag code from addon code too. On a character whose first bank slot is still free to take, the same tainted visit would also have PurchaseBankTab refused (BankFrameMixin:PurchaseFirstSlot).
- **Buy slot blocked:** the bank window's Buy slot opened the game's question from addon code, so its Yes is refused by the game's rules. The owner's error of 2026-12-22 ("tried to call PurchaseBankTab()") fits that, but which step raised it is not confirmed: the bank taint above can raise the same error on opening the bank. The owner's later words (a fresh character, "i can open the bank again") point to the opening. The game has a button template for addons (BankPanelPurchaseButtonScriptTemplate).
- **Bag click probe:** Bags.lua reports a right-click on a bag slot that the game never handled. The owner kept it on 2026-12-19 while still looking.
- **Desk's slow focus:** the owner's log of 2026-12-21 and 22 has 907 swaps and 219 focus changes of 40 ms or more, 17 of them refused. Three refusals were for a window with no title, two for a client still titled "World of Warcraft"; those fit a client closing or starting. Account 1 is slow most often: 57 slow swaps of 303, median 202 ms, against 44 to 66 ms for the slow swaps of the others. The worst took 8.8 s. The old log line does not say which Windows call waited, so the cause is unknown.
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
- [x] **01.14** (agent) Desk logs, for a focus change of 40 ms or more, the window that had focus and the result and end time of each Windows call. The hover test group no longer depends on the window order or the swap position earlier checks leave behind.
- [ ] **01.15** (product-owner) Play a normal session with the updated Desk; say when a switch felt stuck and what that client was doing.
- [ ] **01.17** (agent) Reported 2026-12-24: on a hunter, the pet's happiness is not on the unit frame. Show it on the pet frame.
- [x] **01.18** (agent) Reported 2026-12-24: the raid mark (skull, star and the others) is not visible on the target frame. Fixed from the contract; the owner's look is 01.22.
- [ ] **01.22** (product-owner) Mark a target (skull, star): does the mark show on HaploBox's target frame, and go when the mark is cleared?
- [ ] **01.19** (agent) Reported 2026-12-24: the buff window shows no stack count; the owner: "as you can see Well-Rested has up to 3 stacks", with a screenshot of the buff window without a count.
- [ ] **01.20** (agent) Reported 2026-12-24: Fast loot seems slower. Find what changed or what waits; fix it or record why not.
- [x] **01.21** (agent) Reported 2026-12-24 with a screenshot: the damage meter's per-second value shows a long tail of decimals ("1.8K (83.636363636364)"); the owner: "round down to max 2 after decimal point". Done: cut to two decimals, rounded down.
- [ ] **01.16** (agent) Read the "Slow activation" lines from 01.15; fix the step that waits, or record why Desk cannot avoid it.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-22, slice 1: 01.12. Buy slot uses the game's template; a test fails with the old code and passes now. The purchase itself can only be seen in the game (01.13). Source reading gave the likely cause of the bank taint, written above; 01.3 now tests it directly.
- 2026-12-22, slice 2: 01.4. The owner reports the bank of a fresh character opens again, one reading "true"; the second reading was not given, so the cause stays likely, not confirmed. The bag window keeps its own open state and only hooks the game's bag functions; 8 of the changed tests fail on the old code, one of them counting its calls of those functions. After its X the game still counts its hidden bags as open, so the next Esc can be used up closing those. With the bag window part off, the minimap's bag and gold cells take no click. Only the game can show that the taint is gone (01.3, 01.5).
- 2026-12-22, slice 3: 01.3. The owner ran the check with the fix in: both readings "true", and the Hearthstone casts after the bank visit. The failing state was never read in the game before the fix, so the cause itself stays the likely one; 01.5 watches it in play.
- 2026-12-23, slice 4: 01.14. The hover group failed for two reasons of its own, on the old Desk as well: its stubbed activation left another window over the new main, and a later part started on the position the last swap was still holding. Both checks pass; the old test still ends on "Stationary after swap". The PC was locked, so the checks that need Windows to give focus or deliver mouse input (end of hover, hooks, live-tracking) did not pass and wait for 10.4. All other groups pass. The new log line was not seen from a slow client.
- 2026-12-24, slice 5: four reports from play become boxes 01.17 to 01.20 (pet happiness, the raid mark on the target frame, stack counts in the buff window, Fast loot's speed).
- 2026-12-24, slice 6: 01.21. The client's short form leaves a number under a thousand as it is, decimals included; the total is whole, the per-second amount is not. A readable per-second amount is now cut to two decimals, rounded down, before the short form (83.63; 456.4 stays; 999.999 gives 999.99; 1.8K stays 1.8K), as the owner asked. A hidden amount (the game hides the values in some fights) cannot be rounded in Lua and goes through the client's form as before; whether a tail shows there is for the owner to say. Test first. Review round 1: my first version rounded to whole numbers, which is not what was asked; changed.
- 2026-12-24, slice 7: 01.18. Cause, from the client's API documentation: GetRaidTargetIndex is one of the calls whose result the game may hide from addons (SecretReturns, as UnitHealth), and the frame showed the mark only for a readable number, so a hidden index meant no mark. The game's own setter takes the index as it is (Texture:SetSpriteSheetCell accepts a hidden cell from addon code), so the index now goes through unread and the mark shows when the setter took it; no index, or a refusing setter, shows none. Test first (a hidden index: not shown). Contract raid-target-icon, pinned. Not established here: that the index is in fact hidden in the open world; the owner's look (01.22) shows whether this was the cause.