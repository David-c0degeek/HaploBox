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
- [x] **02.0** (agent) Pre-mortem: secure buttons in combat and on roster changes, the retired setting, aura reads in combat; register in docs/plans/extras/pre-mortem.md.
- [x] **02.1** (agent) Probe: an aura container slot limited to a buff's spell IDs on a party member's unit (`/hb buffprobe`), reporting what it draws in and out of combat.
- [ ] **02.2** (product-owner) In game: run the probe on a buffed and an unbuffed member, in and out of combat; report its lines.
- [x] **02.3** (agent) Buff families by spell ID: buffs cast on others and self-buffs per class, every rank and group version, exclusive families; and which of them this toon can cast, sent to the team. Aura reads keep the spell ID, secret-safe (PM-2).
- [ ] **02.4** (agent) The watch window: the Team buffs window as one row per member, missing in red on the left, present on the right, out of combat from live reads. Three states: present, missing, unknown (no read, secret, out of sight, incomplete list); only missing is red; tests per family and per unknown cause (PM-2).
- [ ] **02.5** (agent) The owner's buff list: buffs by name or spell ID (food, the sleeping bag buff and the like), a condition (below level N) and the members; a switch per buff per member; "Buffs everyone should have" retired with its code, tests and docs.
- [ ] **02.6** (agent) In combat: the game's drawing over the red icons if 02.2 shows it works, else the last list, dimmed (D008).
- [ ] **02.7** (agent) Click to cast: the icons stay plain textures; a fixed set of secure click buttons, given spell and unit and shown only out of combat, disarmed by a combat state driver on entering combat, re-placed out of combat after a roster or list change; casting on that member from the clicking toon's own client; a test that nothing secure changes in combat; docs/compliance.md row (D009, PM-1).
- [ ] **02.8** (agent) Blessings: any blessing counts (D010).
- [ ] **02.9** (product-owner) In game: the watch with the team, missing and present buffs, a food buff and the sleeping bag buff below 60, a click on a missing buff, in and out of combat, no blocked action.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-18, 1, 02.0: pre-mortem in docs/plans/extras/pre-mortem.md: PM-1 (secure icons rearranged or retargeted in combat) and PM-2 (red for buffs present or unreadable), verdict PROCEED WITH GUARDRAILS; guardrails put into 02.3, 02.4, 02.7.
- 2026-12-18, 2, 02.1: /hb buffprobe <unit> <spell IDs> (Auras.lua, temporary, out of combat only): a box with an aura container slot limited to those IDs (includeSpellIDs) on the unit; lines on the command, at combat start and end and on that unit's aura changes (once a second at most): the slot frame's IsShown when readable, else "unreadable", and our own read of the unit's buffs by spell ID (or "secret"). The owner's look at the box is the evidence; no child counting (pair review). Test in test_auras; the stub's AddAuraSlot returns the slot frame as the game does.
- 2026-12-19, 3, 02.3: BuffFamilies.lua (TOC before Auras.lua): 15 families (D023) with every rank by spell ID, group versions and exclusive sets; HB.BuffFamily(id) (nil for secret or other IDs), HB.BuffCast(family) (highest known rank of the first line known), HB.BuffCasts() as bits, looking up only this toon's class (nil when the class is unreadable); the team's stats gain "buffs" at the end (0: none; a bit beyond the families is dropped); SPELLS_CHANGED already resends. readAuras keeps spellId from the record or UnitBuff's 10th value when it is a plain number, else nil, and keeps the rest of the read (heal-over-time and overview displays need no ID); the watch must treat an aura with no ID as unknown, never as absent (02.4). IDs: 125 of the 147 are in the Forever trainer data (Training/*.lua), including the server's own Aspect of the Beast ranks 1299445-1299447; 22 are not (Arcane Brilliance, the Prayers, Gift of the Wild, Might 25291, Wisdom 25290, Salvation, Light, Sanctuary, Sanctity Aura, Battle Shout 25289, Aspect of the Hawk 25296, Greater Salvation, Light and Sanctuary); /hb buffids checks every ID in game (temporary, goes with /hb buffprobe). Tests (test_bufffamilies): family per rank, group, exclusive, blessing, this server's rank, secret; every trainer chain from a family's first rank stays in the family (a removed Forever rank fails it); cast pick; stats bits, 0 and out of range; spellId kept, a secret one nil with the rest of the read kept; another class's spells left out of the bits. Checks: tests/run.py EXIT 0, 2078 of 2078 behaviour tests passed, lint 0.
