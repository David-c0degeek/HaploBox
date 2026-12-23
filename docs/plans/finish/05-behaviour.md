# 05 - Small Behaviour Gains

## Goal
The behaviour items of report §5 (B1 to B8), each built only on its own condition. Nothing here is a new part; each lands in the part it belongs to.

## Integration analysis
- **Existing:** Unlock.lua saves places in UI units; UnitKit reads range with the general test; Meters formats hidden numbers itself; Vendor has a keep list (HB.IdSet); Indicators shows one heal segment; ProfessionRecords records when a recipe turned grey.
- **Preserve:** per-role layouts and refit; the secret guards around every read; the meters' docking.
- **Reuse:** S.Thick and the physical-pixel helpers in Style.lua for B1; HB.SpellKnown for B2; the client's number formatter for B3; HB.BuffFamilies and the aura container for B7.

## Boxes
- [x] **05.1** (agent) **Done.** B1: saved places and nudges on physical pixels (Unlock.lua:383-386). Test: a saved place lands on a pixel at two UI scales.
- [x] **05.2** (agent) **Done.** B3: hidden meter numbers shortened by the client's formatter; our own shortening for hidden numbers removed (Meters.lua:167-172).
- [x] **05.3** (agent) **Done.** B4: greys that belong to a set or a quest are never sold; a guild repair that paid only part is looked at again (Vendor.lua:30-36, 97-116).
- [ ] **05.4** (agent) B2: range by the class's heal spell first, then the general test (UnitKit.lua:180-192). Only for classes with such a spell. **Pending** on the owner's reading 05.10: no fault is shown yet.
- [ ] **05.5** (agent) B8: bar page by form for stealth and Shadowform. Only if Roundoff 01.9 still shows the wrong page.
- [ ] **05.6** (agent) B5: incoming heals through the client's calculator, capped at missing health. Only if Roundoff 05.11 fails.
- [ ] **05.7** (agent) B6: a recipe's skill-up chance between yellow and grey, shown only when our table and the client's colour agree. Only with Roundoff 04.6's notes.
- [ ] **05.8** (agent) B7: weapon enchants (poisons, stones, oils) in the buff window, with a switch. Selected by the owner on 2026-12-23 (D009).
- [ ] **05.10** (product-owner) The range reading for 05.4 (one chat line at two spots, in manual-actions.md).
- [ ] **05.9** (product-owner) Look at 05.1 to 05.4 in play: frames keep sharp edges after a move, meter numbers read well in combat, a quest grey stays in the bag, range dims a far team member.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 05.1.
  - Before: a move handed the element its corner in UIParent units as it fell (after the grid or line-up snap), and a nudge stepped one unit. One screen pixel is 768 / screen lines / UI scale units (0.711 at 1080 lines and scale 1), so a saved corner was on a pixel only by chance. Failing first, without the change: "tests/test_unlock.lua:674: Snap off, scale 1: 203.3, 597.4" and "tests/test_meters.lua:956: the dragged window's corner is on a pixel: 710.3, 590.2".
  - Now: both exits of a move (the unlock mover's commit and the drop of a window dragged outside unlock mode) round the corner to whole screen pixels with S.Pixel() after the snap, at most half a pixel away; a nudge steps 1, 10 (Shift) or 3 (held) pixels. Sizes and the saved format are untouched. A place saved before stays where it is until the frame is moved.
  - Observed in the tests at 1080 lines, UI scale 1 and 0.64, the team frame at its own scale of 1.25: the saved corner is a whole number of pixels with Snap off and on; five presses move five pixels with no drift across; a docked meter dragged by its title lands on a pixel, its root moves by the same amount and the dock stays (the root's own corner is not made whole: it follows the dragged window).
  - Tests' screen: the stub's default screen went from 1080 to 768 lines, where a unit is a pixel at scale 1, so the 28 tests that give and expect places in whole units stay as written; the one style test that expected the 1080 default now sets it. Measured both ways: 28 failures with the default kept, 2 with it changed.
  - Not known: whether the uneven thin edges the owner sees come from this. 05.9 is the owner's look.
  - Checks: reuse: S.Pixel (no new helper outside Unlock.lua). Orphans: none. README's unlock paragraph says pixels.
- 2026-12-23, slice 2: 05.2.
  - Before: a plain amount went through our own shortening ("12k (456)"), a hidden one through "%.0f (%.0f)", so in combat a row read like "1234567 (45678)". Failing first: "expected %s (%s), got %.0f (%.0f)".
  - Contract: AbbreviateNumbers(number) takes a hidden number from addon code (LocalizationDocumentation.lua:26-40, SecretArguments AllowedWhenTainted) and returns its text. In tests/blizzard/contracts.json as short-numbers, tagged at its two users (the meter row and the unit frames' health and power text).
  - Now: one path. Total and per-second amount each go through the client's formatter and the two texts into the row; our shortening and the plain/hidden split at that spot are removed. An amount the formatter refuses (a missing one) empties the row's numbers; zero is shown.
  - Choice of formatter: the first design used AbbreviateLargeNumbers, the one the game's own meter calls (Blizzard_DamageMeter/DamageMeterEntry.lua:125-131). The lint then showed the addon already writes health and power with AbbreviateNumbers (UnitKit.lua), so the meter uses that one: one look for a number everywhere. What either writes exactly (K or k, decimals) is not in the UI source; no claim that the two agree.
  - Behaviour change, stated: out of combat the text also changes, from our "12k (456)" to what the client writes. The stub's text for a plain number is its own guess and says so.
  - For the owner in 05.9: how the client's text reads at the row's width, in and out of combat.
  - Checks: reuse: the formatter already in use, HB.PCall, put(). Orphans: short() removed with its only use; one raw pcall fewer in Meters.lua (11 to 10 in tests/raw-pcall.json). README's meters paragraph says it. Not run in the game.
- 2026-12-23, slice 3: 05.3, the first of its two parts (the box stays open until the repair part).
  - Before: the sale asked only grey, a price, not locked, not on the keep list. Failing first: nine greys of which eight are a quest item, start a quest, are in a set, are of the quest class, or have a hidden or missing answer: "expected 0:9, got 0:1 0:2 0:3 0:4 0:5 0:6 0:7 0:8 0:9".
  - Contract: C_Container.GetContainerItemQuestInfo and GetContainerItemEquipmentSetInfo (ContainerDocumentation.lua:281-295, 158-173); in tests/blizzard/contracts.json as slot-protected, pinned.
  - Now: the rule the cheapest-items list already had inline is one shared helper, HB.SlotProtected(bag, slot), used by that list and by the sale; no answer, or a hidden one, counts as protected and nothing hidden is indexed or compared. The sale also leaves an item of the quest class, on the item read it already makes for the price (HB.QUEST_CLASS, shared with the list).
  - Behaviour changes, stated: a grey whose slot answer, price or class cannot be read is not sold (before: sold, a missing price counted as 0). A queued grey that becomes protected before its turn stays and the next one still sells.
  - Checks: reuse: the list's rule moved, not copied; HB.PCall, HB.Readable. Orphans: the list's own class number and its two raw pcalls (Cheapest.lua 10 to 8 in tests/raw-pcall.json). docs/code-rules.md has the helper row; README's vendor paragraph says it. Not run in the game.
- 2026-12-23, slice 4: 05.3, its second part (guild repair).
  - Before: guild funds were used only when they covered the whole cost; else everything came from own money. Failing first: with a limit of 300 on a cost of 500, "the guild's part first: expected guild, got own".
  - Client reading: the game's own guild repair button (MerchantFrame.xml:347-385) reckons the guild's amount as the bank for a limit of -1, else the smaller of limit and bank; for a greater cost its tooltip says personal funds are needed for the difference, and its click is RepairAllItems(true) in every case. In tests/blizzard/contracts.json as guild-repair.
  - Now: the guild's amount is reckoned the same way. It covers the cost: as before. It covers part and own money covers the difference: the guild call, the message "repair: guild funds first (X)" (no claim who paid what), and one look half a second later that pays what is left from own money only when it is no more than the share accepted; more than that, or unchanged, is said and not paid. The look is dropped when the vendor closed or opened again, the part or Repair at vendors went off, or the vendor does not repair. It covers nothing, or own money is short of the difference: own money as before.
  - Not known: whether the game's guild repair takes the personal share itself (then the look finds nothing left) or stops at the guild's amount (then the look pays the rest); and whether half a second is enough for the cost to settle. Nothing was run in the game. For the owner when a guild with a repair limit is at hand: one repair above the limit, and the chat lines it gives.
  - Checks: tests for the paid rest, one look only, nothing left, unchanged cost, lower but above the share (500, 300, left 250), own money gone meanwhile, closed and opened with Shift, the switch off, no repairing vendor, selling alongside; the old case "limit 100 of 500: own money" now expects the guild first, and limit 0 and an empty bank stay on own money. Reuse: none needed. Orphans: none. README and the option's help say it.
- 2026-12-23, slice 5: 05.4 read, no change; pending.
  - Read: the range fade asks UnitInRange(unit) (UnitKit.lua, K.PaintRange), as the game's own raid frames do (CompactUnitFrame.lua:1048, CompactUnitFrame_UpdateInRange). C_Spell.IsSpellInRange(spell, unit) exists and answers true, false or nil for a check that cannot be made (SpellDocumentation.lua:948-962); its answer is not marked as hidden, UnitInRange's is (UnitDocumentation.lua:1700-1714).
  - Why no change: the case for the heal spell is that the general test fades a member who can still be healed. How far the general test reaches is not in the UI source, and the comparison report marks that claim as not verified. Nothing here shows a fault, so by the plan's rule nothing is built.
  - What decides it: reading 05.10, which asks both tests about the same unit the team frame asks about ("party1"), at the spot where the row has just faded and one step closer. A reading counts only when the general test prints two plain values with the second one true (the range was checked): "false true" at the faded spot and "true true" one step closer. Then the heal spell true at both spots shows the fault and 05.4 is built; the heal spell false and then true agrees with the general test and 05.4 closes as no change. Anything else (nil, an unchecked range, an error, answers that do not fit) leaves 05.4 pending.
  - 05.5, 05.6 and 05.7 wait on Roundoff 01.9, 05.11 and 04.6, all three still open on the owner's side; nothing to read for them before that.
