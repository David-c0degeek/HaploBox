# 05 - Small Behaviour Gains

## Goal
The behaviour items of report §5 (B1 to B8), each built only on its own condition. Nothing here is a new part; each lands in the part it belongs to.

## Integration analysis
- **Existing:** Unlock.lua saves places in UI units; UnitKit reads range with the general test; Meters formats hidden numbers itself; Vendor has a keep list (HB.IdSet); Indicators shows one heal segment; ProfessionRecords records when a recipe turned grey.
- **Preserve:** per-role layouts and refit; the secret guards around every read; the meters' docking.
- **Reuse:** S.Thick and the physical-pixel helpers in Style.lua for B1; HB.SpellKnown for B2; the client's number formatter for B3; HB.BuffFamilies and the aura container for B7.

## Boxes
- [ ] **05.1** (agent) B1: saved places and nudges on physical pixels (Unlock.lua:383-386). Test: a saved place lands on a pixel at two UI scales.
- [ ] **05.2** (agent) B3: hidden meter numbers shortened by the client's formatter; our own shortening for hidden numbers removed (Meters.lua:167-172).
- [ ] **05.3** (agent) B4: greys that belong to a set or a quest are never sold; a guild repair that paid only part is looked at again (Vendor.lua:30-36, 97-116).
- [ ] **05.4** (agent) B2: range by the class's heal spell first, then the general test (UnitKit.lua:180-192). Only for classes with such a spell.
- [ ] **05.5** (agent) B8: bar page by form for stealth and Shadowform. Only if Roundoff 01.9 still shows the wrong page.
- [ ] **05.6** (agent) B5: incoming heals through the client's calculator, capped at missing health. Only if Roundoff 05.11 fails.
- [ ] **05.7** (agent) B6: a recipe's skill-up chance between yellow and grey, shown only when our table and the client's colour agree. Only with Roundoff 04.6's notes.
- [ ] **05.8** (agent) B7: weapon enchants (poisons, stones, oils) in the buff window, with a switch. Selected by the owner on 2026-12-23 (D009).
- [ ] **05.9** (product-owner) Look at 05.1 to 05.4 in play: frames keep sharp edges after a move, meter numbers read well in combat, a quest grey stays in the bag, range dims a far team member.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
