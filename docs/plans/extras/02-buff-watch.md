# 02 - Buff Watch

## Goal
One row per team member with the buffs that member should have as icons, present shown normally and missing in red (missing on the left, present on the right), each toon's own class self-buffs and the owner's own buff list included, so the caster sees what to cast and casts it with a click (D006-D010).

## Integration analysis
- **Existing code:** the Team buffs overview window (Auras.lua:260-405) becomes the watch; readAuras and buffsOf (Auras.lua:24-103) read and remember auras; teamRequiredBuffs (Party.lua:35, :72-73; Auras.lua:105-205) is retired with its tests and docs (D006); Kit.AuraRow (UnitKit.lua:321-375) and Dispels.lua:212-256 show the container-drawn pattern for combat; Training/*.lua give rank spell IDs (MIT); the S| stats message (Core.lua:1085-1105) carries known spells as a bitmask; secure buttons as in Supplies.lua:603-624 and Dispels.lua:434-458.
- **Behaviour to preserve:** the team frame's buff timers (teamShowBuffs), the debuff overview window, unlock-mode placement.
- **New:** a buff family table by spell ID (written by us; ranks, group versions, exclusive families such as the mage armours); the owner's buff list with conditions and members; per-member switches; secure click-to-cast icons.
- **Team:** each toon reports which watched buffs it can cast; the leader's (and each caster's) watch shows who lacks what.
- **Risks:** pre-mortem 02.0.

## Boxes
- [ ] **02.0** (agent) Pre-mortem: secure buttons in combat and on roster changes, the retired setting, aura reads in combat; register in docs/plans/extras/pre-mortem.md.
- [ ] **02.1** (agent) Probe: an aura container slot limited to a buff's spell IDs on a party member's unit (`/hb buffprobe`), reporting what it draws in and out of combat.
- [ ] **02.2** (product-owner) In game: run the probe on a buffed and an unbuffed member, in and out of combat; report its lines.
- [ ] **02.3** (agent) Buff families by spell ID: buffs cast on others and self-buffs per class, every rank and group version, exclusive families; and which of them this toon can cast, sent to the team.
- [ ] **02.4** (agent) The watch window: the Team buffs window as one row per member, missing in red on the left, present on the right, out of combat from live reads.
- [ ] **02.5** (agent) The owner's buff list: buffs by name or spell ID (food, the sleeping bag buff and the like), a condition (below level N) and the members; a switch per buff per member; "Buffs everyone should have" retired with its code, tests and docs.
- [ ] **02.6** (agent) In combat: the game's drawing over the red icons if 02.2 shows it works, else the last list, dimmed (D008).
- [ ] **02.7** (agent) Click to cast: secure icons, set out of combat, casting on that member from the clicking toon's own client; disarmed by a roster change in combat; docs/compliance.md row (D009).
- [ ] **02.8** (agent) Blessings: any blessing counts (D010).
- [ ] **02.9** (product-owner) In game: the watch with the team, missing and present buffs, a food buff and the sleeping bag buff below 60, a click on a missing buff, in and out of combat, no blocked action.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
