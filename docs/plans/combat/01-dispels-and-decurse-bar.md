# 01 - Dispels And Decurse Bar

## Goal
Every team row shows the harmful effects this toon can remove (magic, curse, poison, disease; D002), in combat too, coloured by type. Followers that can remove something get a decurse bar: one button per team member, lit in the effect's colour, and one click removes it with the right spell. Switchable as a module; placed in unlock mode.

## Integration analysis
- Existing code: Party.lua team rows (SecureGroupHeaderTemplate children, RowHooks create/clear/refresh), Auras.lua (reads auras in Lua and shows "unknown" when they are secret: it cannot show effect types in combat), Cast.lua (secure buttons, aims by name, combat queue), Unlock.lua (frame placement), Options SECTIONS.
- Compared: Decursive (GPLv3, ideas only): AuraContainer per unit with one slot per cure priority, fixed mouse buttons per cure, filters changed out of combat; EllesmereUI RaidFrames DebuffManager (all rights reserved, ideas only): dispel-type atlases on raid frames; Clique: click routing (not used). Chosen: Decursive's model (container slots and fixed buttons) on HaploBox's own header and rows; colours from the game's defaults.
- Reused: the team frame's rows through RowHooks (new HB.AllPartyRows for rows made before the part starts), HB.TeamOrder/HeaderName for the bar's name list, HB.Unlock for placement, the option system (new Combat section), Core OptionEffects. Not duplicated: no second aura reader; Auras.lua keeps its out-of-combat lists.
- New: Dispels.lua (module "dispels"), because no existing surface holds secure cure buttons or aura containers.
- Fit: every feature switchable (module, dispelRows, decurseBar); one hardware click = one cast (compliance).
- Risks: PM-1..PM-4 in pre-mortem.md.

## Boxes
- [x] **01.1** (agent) One removal table: per class, the Forever spells that remove each effect type, checked against the toon's known spells; tests per class.
- [x] **01.2** (agent) Team rows show removable effects in and out of combat, coloured by type, without reading secret values. Visual cues only: where Forever cannot show an effect's type safely, the row shows "unknown" rather than guessing. Tests; in-game check in combat.
- [x] **01.3** (agent) Decurse bar module: one secure button per team member, shown only on toons that can remove something, placed in unlock mode, switchable. What a click does is fixed out of combat from the toon's known spells: each mouse button and modifier is bound to one removal spell on that button's member (for example left = Remove Curse, right = Cure Poison), and the button lights in the colour of what the member has. When several types are on one member, the player picks with the button they press; HaploBox never chooses or changes the action from aura data or team messages in combat. A roster change in combat: the game moves the secure button to the right member at once; only its colour waits (hidden) until combat ends. Tests: the right member and spell for each button and modifier with two active types; nothing changes in combat; cold load.
- [x] **01.4** (product-owner) In game, in combat: each toon removes the types its class can remove (for example the mage curses, the priest magic and disease, the druid curses and poison) from teammates with one click each, choosing with the mouse button when a member has two types; each type shows its own colour; a Blizzard click binding set while HaploBox runs does not take over the bar; one press casts once with the game's "cast on key down" setting both on and off; and whether the warlock Felhunter's Devour Magic should be on the bar (D009).

- [x] **01.5** (product-owner) Decide whether the warlock Felhunter's Devour Magic should be on the decurse bar (D009); split out of 01.4, which the owner passed without answering it. Owner 2026-12-03: yes (D016).
- [x] **01.6** (product-owner) In game on the warlock with the Felhunter out: a click on the decurse bar removes magic from a teammate with Devour Magic, with "cast on key down" on and off; with the Imp out or no pet, no bar for the warlock.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-04)
- **Keep:** one cure table by class and known spell; the decurse bar as a secure group header, so the game moves members to the right button in combat and only the colour waits; a fixed mouse-button map set out of combat, never changed from aura data or messages in combat; the game's own dispel colours instead of custom numbers; the Felhunter's Devour Magic read from the pet's spellbook and re-planned on pet changes, after combat when needed.
- **Fix before closing:** README said the Felhunter cure was not yet checked in game; that sentence is gone. Shipped files hold no plan IDs (git grep outside docs/plans: only the older Desk audit's own history). Tests 736/736 at 39e52c0.
- **Record:** 01.6 passed (owner 2026-12-04: Felhunter cure approved in game). PM-1 to PM-4 calibrated in pre-mortem.md.
- **Risk:** a roster change in the middle of a fight (PM-1) was not seen live; the secure header owns that move, and tests cover token swaps.
- **Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 01.1-01.3 · Dispels.lua (module dispels): cure table by class and known spell, fixed mouse-button map (D008), aura-container cues on team rows and the decurse bar (game colours), bar as a SecureGroupHeaderTemplate of the team, combat queue, name check on roster events; Party.lua HB.AllPartyRows; Combat settings section; README and design-notes. Tests 444/444 (11 new: cures per class, Cleanse, button map, no Clique, in-combat queue, same-token swap, token swap, settings, no aura containers, switched off). 01.2 and 01.3 stay open until the owner's in-game check (01.4).
- 2026-12-02 · slice 2 · 01.2, 01.3 · review round 1: bar labels follow the button's current unit on roster and name events and after combat ("?" when unreadable); both click edges registered so the game's key-down setting picks one cast; bar and row switches chosen explicitly; the header is shown again when the bar is turned back on (found by the new test). Tests 445/445.
- 2026-12-02 · slice 3 · 01.2, 01.3 · Codex AGREE round 2; checkpoint 14006a1 pushed; 01.4 owner check widened (key-down setting both ways).
- 2026-12-03 · owner feedback · 01.2 · decurse bar without names, 20 px squares with 2 px gaps, the dispel colour fills the square (aura container style PreserveAsset on a white texture, border style where the client lacks it); the tooltip still names who and which cure. Look checked by the owner in 01.4. Tests 551/551.
- 2026-12-03 · owner feedback · 01.2 · bar squares get an edge in the class colour of whoever each one casts on (recoloured on unit change and same-token swaps, also in combat; grey when unknown); square size setting decurseSize 16-64 (default 20, per profile), applied out of combat. Tests 555/555.
- 2026-12-03 · owner check · 01.2-01.4 · owner: decurse bar good (cures in combat, class-colour edges, square size); boxes ticked.
- 2026-12-03 · slice 4 · 01.5, 01.6 · owner: yes to the Felhunter (D016). Devour Magic ranks 1-4 as a Magic cure, known only from the pet's spellbook (modern pet bank, legacy fallback) while a living pet is out, on Classic Era and Forever only; re-planned on UNIT_PET and PET_BAR_UPDATE, after combat when in combat. Tests 632/632. 01.6 owner check open.
- 2026-12-04 · owner check · 01.6 · owner: the Felhunter cure works in game; box ticked. Captain Hindsight CLOSE.
