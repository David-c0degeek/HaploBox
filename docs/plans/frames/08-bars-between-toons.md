# 08 - Bars, Bindings And Macros Between Toons

## Goal
Replace Myslot: export this toon's action bars, key bindings and macros (account and character) as a HaploBox text string (P009), and import one with a preview per category; send them to a team toon in the group, who accepts in a popup (P008); every import takes a backup first and can be undone; nothing changes in combat.

## Integration analysis
To be completed before the first box (seeds from 00):
- ProfileShare.lua (send, popup, undo, assembler), Core text assembler (R001), SpellMacros (macro creation), Myslot (Apache-2.0) for the action types it handles.

## Boxes
- [ ] **08.0** (agent) Pre-mortem on overwriting bars, bindings and macros; PM-* records.
- [ ] **08.1** (agent) Read and write action slots (spells by ID then name through C_Spell.PickupSpell, items through C_Item.PickupItem, macros matched by name and body, flyouts, mounts and companions as Forever has them), bindings (per key, one SaveBindings) and macros (account 120, character 30); a backup before every write and an undo; an import that meets combat stops and reports what was not applied.
- [ ] **08.2** (agent) Text export and import window with a preview per category (bars 1-n, bindings, account macros, character macros), checked by one schema.
- [ ] **08.3** (agent) Team send: the chosen categories to a team toon in the group, popup to accept, undo.
- [ ] **08.4** (product-owner) In game: export on one toon, import on another; a team send accepted and undone; spells the receiver does not know are reported, not placed.
- [ ] **08.5** (product-owner) Switch Myslot off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
