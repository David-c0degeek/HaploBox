# 01 - Dispels And Decurse Bar

## Goal
Every team row shows the harmful effects this toon can remove (magic, curse, poison, disease; D002), in combat too, coloured by type. Followers that can remove something get a decurse bar: one button per team member, lit in the effect's colour, and one click removes it with the right spell. Switchable as a module; placed in unlock mode.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Auras.lua (drops secret auras today), Party.lua team rows (secure header), SpellMacros.lua; Decursive's AuraContainer with dispel-type filters (ideas only, GPLv3); EllesmereUI DebuffManager (ideas only); roadmap note 'Multibox visuals'.

## Boxes
- [ ] **01.1** (agent) One removal table: per class, the Forever spells that remove each effect type, checked against the toon's known spells; tests per class.
- [ ] **01.2** (agent) Team rows show removable effects in and out of combat, coloured by type, without reading secret values. Visual cues only: where Forever cannot show an effect's type safely, the row shows "unknown" rather than guessing. Tests; in-game check in combat.
- [ ] **01.3** (agent) Decurse bar module: one secure button per team member, shown only on toons that can remove something, placed in unlock mode, switchable. What a click does is fixed out of combat from the toon's known spells: each mouse button and modifier is bound to one removal spell on that button's member (for example left = Remove Curse, right = Cure Poison), and the button lights in the colour of what the member has. When several types are on one member, the player picks with the button they press; HaploBox never chooses or changes the action from aura data or team messages in combat. A roster change in combat waits for combat to end (the button shows that it is out of date). Tests: the right member and spell for each button and modifier with two active types; nothing changes in combat; cold load.
- [ ] **01.4** (product-owner) In game, in combat: each toon removes the types its class can remove (for example the mage curses, the priest magic and disease, the druid curses and poison) from teammates with one click each, choosing with the mouse button when a member has two types; each type shows its own colour (confirms the colour-curve numbers).

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
