# 11 - Bag And Bank Window

## Goal
One bag window and a bank window, the keyring, and an offline view of any known character, in the HaploBox style kit; replaces Bagnon/BagBrother. Placed in unlock mode; switchable.

## Integration analysis
- Existing code: Items.lua (10) holds the offline data (HaploBoxItems, entry format in docs/item-data.md); no window existed. Reused: HB.Style.Border, HB.UI.Button and Dropdown, HB.Unlock.Register, layout corners (Profiles LAYOUT and CORNERS: bagsPos, bankPos), HB.Option, HB.Clamp, HB.AfterCombat, HB.IsForever, HB.UnitIdent.
- Game code reused rather than copied: ContainerFrameItemButtonTemplate for bag slots and CamelotBankItemButtonTemplate for bank slots (their click, drag, split, sell, deposit and withdrawal code); the per-slot drawing calls the same template methods as the game's UpdateItems.
- Integration point: own module Bags.lua (off by default), after Items.lua in the TOC. Blizzard frames are reparented, never replaced; the window follows IsBagOpen.
- Bagnon/BagBrother and EllesmereUIBags: ideas only (licences). Pre-mortem PM-11..14 in pre-mortem.md.
- Out of scope: sorting, search (13), guild bank, the bag slot bar, buying bank tabs (the Blizzard bank button covers it).

## Boxes
- [x] **11.1** (agent) Pre-mortem; item buttons on ContainerFrameItemButtonTemplate made out of combat; Blizzard bag and bank frames hidden by reparenting from hooksecurefunc (never replacing their globals); window, bank tabs and keyring; offline view; tests.
- [ ] **11.2** (product-owner) In game, also in combat (the item template is not secure, so this is the check that item use works): use, move, split and sell items; bank and keyring; offline view of an alt.
- [ ] **11.3** (product-owner) Switch Bagnon/BagBrother off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 11.1 · Bags.lua module "bags" (off by default): bag window (bags, reagent bag, keyring), bank window (character tabs, account bank), offline view of any recorded character, Blizzard bag frames reparented and followed through IsBagOpen, BankFrame kept shown under a tiny frame with a Blizzard bank button, slots per row setting, unlock elements. test_bags.lua (12: tab strip wraps inside an 8-column window; also one bank tab at a time with tab buttons, an unscanned offline bank shows nothing, no bank template keeps Blizzard's bank, a build error gives it back, a 98-slot tab scrolls in a window that fits a 360-high screen); container and key helpers shared from Items.lua (code-rules); test_settings generalised to modules off by default. README section and module row, manual actions 10.2/11.2/11.3 reworded. python tests/run.py lint 0, 843/843.
- 2026-12-05 · slice 2 · 11.2 (owner feedback) · owner asked for everything at once: the bank tab strip is gone, every bank tab then the account bank in one scrolling grid; the bags flow on in one grid; setting bagLayout ("one" default, "split" = each bag or tab on its own rows), applied at once through the option effects; the padlock strip was the keyring past GetKeyRingSize() (the game marks those slots locked), now not shown; footer free count from HB.BagSpace() (normal bags). Picker shows no "nil" before the key is known. Tests: all tabs shown with their own tab and slot and bank type, mid-row bag boundary in both layouts, keyring 4 of 32 and 0, picker text before and after the realm is readable. python tests/run.py lint 0, 895/895.
- 2026-12-05 · slice 3 · 11.2 (owner feedback) · Sort buttons in the footer: bags C_Container.SortBags(); bank Sort (Character) and Sort A (Account, when viewable) through C_Container.SortBank(type), needing bought tabs, asking with HB.UI.Ask while bankConfirmTabCleanUp is on and checking again on yes; refused in combat; hidden offline. The bank seen on a visit shows away from the bank without a reload (it read live data already; the key was the blocker). Tests: quick visit shown from the bags Bank button, sort calls and combat refusal, confirm and a stale yes after the visit. python tests/run.py lint 0, 898/898.
- 2026-12-05 · slice 4 · 11.2 (owner feedback) · drag and drop: a redraw (ITEM_LOCK_CHANGED at the pickup) hid and showed every button, ending the drag; it now hides only the buttons it no longer uses. Both windows move by dragging their header (HB.Unlock.DragWindow, saved as an unlock move; a layout change while held saves nothing). Owner: 10.2 good; other toons items show only while all are grouped (team sync) until Desk merges; the Desk merge after all clients closed filled every account (app.log item merge, 5 characters per account). Tests: no Hide on kept buttons across two lock changes, only removed slots hidden; header drag saves the corner, a layout swap while held saves nothing. python tests/run.py lint 0, 901/901.
