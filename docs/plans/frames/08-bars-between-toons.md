# 08 - Bars, Bindings And Macros Between Toons

## Goal
Replace Myslot: export this toon's action bars, key bindings and macros (account and character) as a HaploBox text string (P009), and import one with a preview per category; send them to a team toon in the group, who accepts in a popup (P008); every import takes a backup first and can be undone; nothing changes in combat.

## Integration analysis
- Behaviour follows Myslot (Apache-2.0, ideas only; research.md 82): slots by kind (spell by base ID then name, item, macro by name and body, flyout, mount, pet, equipment set), macros made in their pool or the other, keys per key with one save, a backup before every import.
- Existing: no action slot, macro or binding writing in HaploBox (SpellMacros makes macros on demand only, ActionBars reads slots for display). Reuse: HB.SpellName (Core), HaploBoxCharDB for the per-toon backup, the module registry and RegisterSlash; ProfileShare.lua's send, popup and undo and Core's text assembler (R001) for 08.3; the profile string's one-schema approach (P009) for 08.2.
- Do not duplicate: one reader and one writer per slot, one macro finder (name and body, read afresh), one backup record.
- Integration point: a new switchable module Loadout.lua (default off; after ActionBars.lua in the TOC) whose engine (HB.Loadout) the window (08.2) and the team send (08.3) call.
- Fit: P008 (team send with popup and undo), P009 (own text format), D006 (no libraries).
- Risks: pre-mortem.md subject 08, PM-1..PM-5.

## Boxes
- [x] **08.0** (agent) Pre-mortem on overwriting bars, bindings and macros; PM-* records. (pre-mortem.md, subject 08: PM-1..PM-5, proceed with guardrails)
- [x] **08.1** (agent) Read and write action slots (spells by ID then name through C_Spell.PickupSpell, items through C_Item.PickupItem, macros matched by name and body, flyouts, mounts and companions as Forever has them), bindings (per key, one SaveBindings) and macros (account 120, character 30); a backup before every write and an undo; an import that meets combat stops and reports what was not applied.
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
- 2026-12-06, slice 1, 08.0 08.1: pre-mortem PM-1..PM-5 (Codex: unrestorable destination slots, binding set pinned). Loadout.lua (part off by default): HB.Loadout.Capture reads bars 1-15 (spell by base ID and name, item, macro by name and body, flyout, mount, pet, equipment set; Forever's mounts and pets are summonmount and summonpet, so a plain "companion" slot is not taken, as other kinds), key bindings and account or character macros; Apply refuses in combat, takes a per-toon backup (each replaced slot, each replaced key, each macro made, the binding set), makes missing macros in their pool or the other, writes each bar as a step (place only when the pick-up worked, else reported; a slot holding a kind it cannot read back is never written and is reported; an empty export slot empties), then the keys with one SaveBindings to the pinned set; combat or a binding-set change before a step stops and reports what was not applied. Undo (/hb loadout undo) puts back slots, keys and made macros in one go, refused in combat or with another binding set active (backup kept). Pet bar not included (not in the box). tests/test_loadout.lua (13, with a game model that re-sorts macros by name); mutations (unreadable slot written, save per key, undo without the set check, no combat check per step, keys without the set check, made macros not deleted, place without a pick-up, macro index not found afresh) each fail. python tests/run.py: 1089/1089, lint 0 warnings. Review round 1: an unreadable source slot travels as a "leave alone" mark, so the receiver's slot stays (a real empty still empties); undo keeps whatever it cannot put back yet (slots, refused keys) for another undo and deletes the macros it made only once every slot is back, and only the exact macro (name, body, pool; two alike: neither); a key the game refuses is reported, never counted or saved, on import and on undo. 17 tests; mutations for each fail. 1093/1093, lint 0 warnings. Round 2: emptying a slot clears the cursor first (PickupAction swaps a held action in); undo puts a macro back only from its own pool (name, body, pool; two alike: retried later), import keeps the name-and-body then body lookup; keys carry their binding context (C_KeyBindings.GetBindingContextForAction, as the game's key binding page), read, written, backed up and undone in it. 20 tests (the model swaps on PickupAction and keeps contexts); mutations fail. 1096/1096, lint 0 warnings.
