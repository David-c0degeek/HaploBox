# 17 - Owner Requests Before Item Data

## Goal
The owner's requests of 2026-12-04, done before subject 10 (D007): (1) water and food amounts per class; (2) much bigger Mini Heal and simple tiles; (3) much bigger decurse squares; (4) easier layout setup for profiles.

## Integration analysis
- (1) Supplies.lua give(): the fixed GIVE table becomes giveAmount(class, kind) over settings give<Kind><CLASS> (cycles none/20/40/60, range 0-120), built from one class list; a class with no row keeps 20 (other clients' classes); none suppresses auto-fill and the hand extra stack. New heading "Amounts to give" in Options SECTIONS.
- (2) Party.lua: tile views get their own caps (900x200; main keeps 500x70); the resize divides width by the tile count in a row and height by it in a column; tile text scales with height through HB.Style.SetFont and goes back to the shared font object (new HB.Style.UseFontObject) on main rows.
- (3) Dispels.lua: presets up to 128, range 12-160.
- (4) Layouts: the owner chose a small-window layout per role, a fresh start and a separate send button. Profiles.lua owns HaploBoxDB.layouts and HB.layout (LAYOUT checks reused); every frame reads HB.layout; Unlock's undo snapshot follows HB.layout; ProfileShare's transfer, assembler, popup and undo pattern carry the layouts (profile position fitting removed). Pre-mortem PM-7 to PM-10.

## Boxes
- [x] **17.1** (agent) Requests 1-3 with tests; README and code-rules updated.
- [x] **17.2** (product-owner) In game: set a class amount and trade; resize Mini Heal tiles big; pick a 96 or 128 decurse square.
- [x] **17.3** (agent) Layout per window type and the big/small preview in unlock mode (plan and pre-mortem first).
- [x] **17.4** (product-owner) In game: set up the small-window layout from the big window, swap with Desk, layouts stay.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: layouts per window type with size stamps and fitting; toon-owned settings through HB.Profiles.AccountKey.
- Fix before closing: none.
- Record: PM-7 to PM-10 Prevented Prediction (grep and tests; the owner set up the small layout from the big window and swapped, 17.4). The toon-or-profile lesson is already recorded.
- Risk: none open.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 17.1 · per-class water and food amounts (14 settings from one class list, fallback 20, none stops both paths), tile caps 900x200 with row/column-aware resize and height-scaled tile text (HB.Style.UseFontObject back on main rows), decurse presets to 128 (range 12-160); README, code-rules. Verified: python tests/run.py lint clean, 772/772 (new: class amounts, none by hand, tile caps vs main caps, row resize split, text scale and reset, 128 squares).
- 2026-12-04 · slice 2 · 17.1 · owner correction: per-class amounts and the mage reserve are the toon's own (new HB.Profiles.AccountKey, registered by Supplies at load), so a window swap keeps them and profile strings leave them out; README, code-rules, lesson. Verified: python tests/run.py lint clean, 773/773 (new: switch keeps both, P.Clean leaves both out; the range round-trip test now uses the decurse size).
- 2026-12-04 · slice 2 (review) · 17.1 · a reserve or amount saved in a named profile is dropped when that profile loads and the toon's own (Default's) value wins; no migration (D003; the owner's saved files hold the default 20 everywhere). Test added; 774/774.
- 2026-12-04 · slice 3 · 17.3 · layouts per window: HaploBoxDB.layouts main/tank/healer/dps (account), HB.layout in use (main window or my role; no role: damage), all frames read and write HB.layout; profiles and profile strings carry no positions or sizes (old ones left inert, owner chose start fresh); unlock banner Layout picks the edited one with that window's team frame view; Send layouts to the team / Undo received layouts (+ /hb layout send|undo) on the shared transfer; sets stamped and fitted per screen size; team frame position in UIParent units. Docs: README Layouts, Profiles, commands, modules table; Options note; code-rules. Verified: python tests/run.py lint clean, 783/783 (9 new layout tests, 4 new sharing tests; profile tests moved to non-layout settings).
- 2026-12-04 · slice 3 (review) · 17.3 · Codex STEERs: a screen size change closes unlock mode before refitting (its steps hold old coordinates); a window swap during unlock takes effect on close; profiles and layouts sent back to back: the second kind waits for the first transfer, and the receiver keeps one offer per kind (two popups). 785/785.
- 2026-12-04 · slice 3 (review 2) · 17.3 · the team frame scale belongs to the layout (Codex): HB.Option(key) reads and HB.SetOption writes a layout-owned setting in HB.layout (P.InLayout); the Settings scale control, quick settings and /hb frame scale go through them; it travels and undoes with the layouts, never in a profile. 786/786.
