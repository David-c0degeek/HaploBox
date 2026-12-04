# 17 - Owner Requests Before Item Data

## Goal
The owner's requests of 2026-12-04, done before subject 10 (D007): (1) water and food amounts per class; (2) much bigger Mini Heal and simple tiles; (3) much bigger decurse squares; (4) easier layout setup for profiles.

## Integration analysis
- (1) Supplies.lua give(): the fixed GIVE table becomes giveAmount(class, kind) over settings give<Kind><CLASS> (cycles none/20/40/60, range 0-120), built from one class list; a class with no row keeps 20 (other clients' classes); none suppresses auto-fill and the hand extra stack. New heading "Amounts to give" in Options SECTIONS.
- (2) Party.lua: tile views get their own caps (900x200; main keeps 500x70); the resize divides width by the tile count in a row and height by it in a column; tile text scales with height through HB.Style.SetFont and goes back to the shared font object (new HB.Style.UseFontObject) on main rows.
- (3) Dispels.lua: presets up to 128, range 12-160.
- (4) separate unit: layout per window type, big/small preview in unlock mode.

## Boxes
- [x] **17.1** (agent) Requests 1-3 with tests; README and code-rules updated.
- [ ] **17.2** (product-owner) In game: set a class amount and trade; resize Mini Heal tiles big; pick a 96 or 128 decurse square.
- [ ] **17.3** (agent) Layout per window type and the big/small preview in unlock mode (plan and pre-mortem first).
- [ ] **17.4** (product-owner) In game: set up the small-window layout from the big window, swap with Desk, layouts stay.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 17.1 · per-class water and food amounts (14 settings from one class list, fallback 20, none stops both paths), tile caps 900x200 with row/column-aware resize and height-scaled tile text (HB.Style.UseFontObject back on main rows), decurse presets to 128 (range 12-160); README, code-rules. Verified: python tests/run.py lint clean, 772/772 (new: class amounts, none by hand, tile caps vs main caps, row resize split, text scale and reset, 128 squares).
- 2026-12-04 · slice 2 · 17.1 · owner correction: per-class amounts and the mage reserve are the toon's own (new HB.Profiles.AccountKey, registered by Supplies at load), so a window swap keeps them and profile strings leave them out; README, code-rules, lesson. Verified: python tests/run.py lint clean, 773/773 (new: switch keeps both, P.Clean leaves both out; the range round-trip test now uses the decurse size).
- 2026-12-04 · slice 2 (review) · 17.1 · a reserve or amount saved in a named profile is dropped when that profile loads and the toon's own (Default's) value wins; no migration (D003; the owner's saved files hold the default 20 everywhere). Test added; 774/774.
