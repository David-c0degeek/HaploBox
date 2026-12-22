# 01 - Open Bugs

## Goal
Known faults diagnosed from evidence, fixed at the cause, each with a test where the harness can show it.

## Integration analysis
- **Popup border:** Skins/Popups.lua skins the buttons with K.Button; the edge comes from K.Backdrop (Skins.lua) and S.Border (Style.lua). All four edges get the same colour and size, so the code alone does not explain a missing left edge.
- **Bag use blocked (roadmap R029):** the game reads BankPanel.bankType on every right-click use, and that value is tainted after a bank visit. The step that taints it is not known. Bags.lua touches the bank frames.
- **Bag click probe:** Bags.lua reports a right-click on a bag slot that the game never handled. The owner kept it on 2026-12-19 while still looking.
- **Busy city:** HaploBox cost 2.26 ms a frame standing in Stormwind on 2026-12-19, against 0.12 ms in a Stockade fight. Several event costs were cut after that; no new measurement exists.

## Boxes
- [ ] **01.1** (product-owner) Popup, Yes and No buttons: does the missing edge follow the mouse, and are all edges there with the mouse away?
- [ ] **01.2** (agent) Fix the missing left edge from 01.1.
- [ ] **01.3** (product-owner) Bank taint: the check in manual-actions.md after each way of closing the bank.
- [ ] **01.4** (agent) Fix the blocked right-click use from 01.3.
- [ ] **01.5** (product-owner) Right-click bag items after a bank visit for a few days; report any blocked action or "bag probe" line.
- [ ] **01.6** (agent) Remove the bag click probe and its test once 01.5 is clean and the owner agrees.
- [ ] **01.7** (product-owner) The name of the Scarlet Monastery quest that did not count for its dungeon on 2026-12-20, or that it shows right since the wings were split.
- [ ] **01.8** (agent) Fix how that quest is filed, if 01.7 still shows it wrong.
- [ ] **01.9** (product-owner) Fixes never confirmed: the bear page after the bear macro, borders after a Desk swap in combat, the flight timer on a route flown before, and no cursor jump on a swap.
- [ ] **01.10** (product-owner) `/hb cpu` in a busy city, standing still for 30 s; send the lines.
- [ ] **01.11** (agent) Cut the costliest handlers if 01.10 shows a real cost, else record the numbers; then remove `/hb cpu`.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
