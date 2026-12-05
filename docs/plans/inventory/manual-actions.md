# Manual actions (Inventory plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 02.4 | product-owner | In a group in game: team frame, tank pick, hazard sounds and pet bars behave as before. | 02 | DONE (owner, 2026-12-04: "Everything works perfectly") | |
| 03.2 | product-owner | In game: send a profile to a team member; the popup and undo work as before. | 03 | DONE (owner, 2026-12-04: "Everything works perfectly") | |
| 05.3 | product-owner | After /reload on every toon: no Lua errors, settings as expected. | 05 | DONE (owner, 2026-12-04: "Everything works perfectly") | |
| 06.3 | product-owner | Desk starts, swaps and restarts a client as before. | 06 | DONE (owner, 2026-12-04: "Everything works perfectly") | |
| 07.2 | product-owner | Assign and forget a window from Controls and tray. | 07 | DONE (owner, 2026-12-04: "Checked: both fine") | |
| 09.2 | product-owner | Live swaps and a client restart behave as before. | 09 | DONE (owner, 2026-12-04: "Checked: both fine") | |
| 10.2 | product-owner | In game: visit the bank (with the account bank tab too), mailbox and auction house; the data matches what the character has (`HaploBoxItems` in the account's SavedVariables after a /reload). Also report: is there a reagent bag slot, is the keyring shown, is the guild bank in use. | 10 | TODO | |
| 11.2 | product-owner | Switch Bagnon/BagBrother off, then Settings > Parts on or off > Bag window on, /reload. In game, also in combat (the item template is not secure, so this is the check that item use works): open and close with B and the bag buttons, at a vendor and the mailbox; use, move, split and sell items; at the bank, right-click deposit from the bags and right-click withdrawal from a bank slot as two separate checks, the account bank tab, the "Blizzard bank" button; keyring; the character menu showing an alt's bags and bank. | 11 | TODO | |
| 11.3 | product-owner | Keep Bagnon/BagBrother off (uninstall) once 11.2 passes; otherwise switch the Bag window off again and report what failed. | 11 | TODO | |
| 12.2 | product-owner | Five toons grouped: each sees the others' items after a change. | 12 | TODO | |
| 13.2 | product-owner | In game: tooltip lines and search match the data; switch Syndicator off after the check. | 13 | TODO | |
| 14.1 | product-owner | Decide when Desk may write SavedVariables (for example only while no client is running). | 14 | DONE 2026-12-05: only while no client runs (D008) | |
| 14.3 | product-owner | After a merge and login: each toon sees every account's items (set WtfFolder in settings.json, or start Desk with one client and close all clients; app.log says "item merge: <account> got N characters"). | 14 | TODO | |
| 15.2 | product-owner | In game: the window lists and deletes the expected item; it opens by itself with full bags while looting and for a trade that needs more slots than are free; switch DeleteCheapestItem off after the check. | 15 | TODO | |
| 16.2 | product-owner | In game: loot is fast; full bags and bind-on-pickup prompts still work; switch Faster Loot and Leatrix Plus "faster auto loot" off after the check. | 16 | TODO | |
| 06.6 | product-owner | If WoWWindowKit is still installed (D:/repos/WoWWindowKit/dist, Start or desktop shortcuts, a taskbar pin), remove it: Desk no longer keeps it from running beside Desk. | 06 | DONE (2026-12-04, agent at the owner's request: folder and Start-menu shortcut deleted) | |
| 17.2 | product-owner | In game: set a class amount and trade; resize Mini Heal tiles big; pick a 96 or 128 decurse square | 17 | TODO | |
| 17.4 | product-owner | In game: set up the small-window layout from the big window, swap with Desk, layouts stay | 17 | TODO | |
| 18.5 | product-owner | In game: Mini Heal dispel fill, ding report, loot with full bags, vendor gossip, quest accepted reports, decurse stops a cast, linked meters resize together, sent layouts carry the decurse bar, no "-0", team frame text after editing layouts | 18 | TODO | |
