# 05 - Class Resource Bars

## Goal
The class resources WoW Forever's classes have beyond the main power bar (00.4 lists them: combo points, druid mana while shapeshifted, others) as bars or pips on the player frame or on their own, placed in unlock mode.

## Integration analysis
- Existing code: Kit.Bar (01), the player frame and apply()/unlock element shape (02, 04), Kit.HideBlizzard with still() (02), HB.MyClass (Core.lua).
- Behaviour to keep: the game's ComboFrame while our combo bar is off or the class has none; note ComboFrame is parented to TargetFrame on Forever (ComboFrame.lua:15), so with our target frame on and our combo bar off there are no combo points (said in help, Codex #420).
- Reused: Kit.Bar for both bars (a status bar takes secret values; no pips, which would need number compares); element() and Unlock.PlaceWindow; Kit.HideBlizzard.
- Integration point: the unitframes module, one "Class resources" window.
- Vision fit: own frames (D001); each resource switchable; other classes only on a new need (research 47-50).
## Boxes
- [x] **05.1** (agent) Combo points (rogue; druid in cat form; read from the target, `COMBO_TARGET_CHANGED`) and druid mana while shapeshifted (`UnitPower("player", Enum.PowerType.Mana)`), secret-safe; any other class need the owner's team shows is a new box.
- [x] **05.2** (agent) Options and unlock placement; switchable.
- [x] **05.3** (product-owner) In game on a rogue or druid (and each class 00 names): the resource matches the game's. Owner 2026-12-06: yes (druid mana shown as wanted).

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

## Captain Hindsight (2026-12-06)
**Keep:** the class resources window (combo points, druid mana and the classes subject 00 named), reading the game's power values and passing hidden ones on untested.
**Fix before closing:** none. Owner 05.3, answering the check as listed (class resources match the game's on each class 00 names, combo points and druid mana among them): "yes", with "nice resource / druid mana display!". Combo points were not called out separately in the answer.
**Record:** none. No pre-mortem ran for this subject.
**Risk:** classes the owner has not played since are covered by tests only.
**Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 05.1-05.2 · "Class resources" window in unitframes (HaploBoxClassResources, ufResourcesPos): combo points bar (UnitPowerMax ComboPoints / GetComboPoints straight into the bar, dividers at the readable max or fifths), druid mana in forms (last readable form kept through secrets); ufCombo, ufDruidMana; ComboFrame hidden only for a rogue or druid with the bar on and built; unlock element · tests +8 cases (rogue, secret points and max, druid cat/bear/caster, secret form, warrior, combo off with the game's target frame, druid mana off, unlock preview with no hide) · python tests/run.py lint 0, 1001/1001; mutations (hide for any class, form not kept) fail their tests; dividers re-anchored only when the maximum or bar width changes (Codex #421), test checks visible dividers and an unchanged anchor · checkpoint pending review
- 2026-12-06, 05.3: owner checked in game: yes (druid mana shown as wanted).
- 2026-12-06, close-out: touched-files sweep (no dead export, lint 0 warnings), Captain Hindsight CLOSE; python tests/run.py 1120/1120 at 558944d (no code changed since).
