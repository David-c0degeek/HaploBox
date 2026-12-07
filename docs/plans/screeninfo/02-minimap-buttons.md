# 02 - Minimap Button Collection

## Goal
Addon minimap buttons collected into one flyout by the minimap, with pinned buttons that stay out, collected and placed out of combat only.

## Integration analysis
- Existing: none in HaploBox; 01's minimap holder is the anchor.
- Preserve: every collected addon button's click, drag and tooltip; LibDBIcon's own saved positions when collection is off.
- Reuse: the 01 holder and its out-of-combat queue; Widgets for the flyout; Unlock when detached.
- Integration point: the minimap module (a second part, own switch) rather than a separate module, since it only exists with the HaploBox minimap; split into its own file if it grows past one job.
- References: D007 (LibDBIcon first, guarded scan with MBB's ignore-list idea, no method overrides).
- Pre-mortem: yes, before 02.1.

## Boxes
- [ ] **02.1** (agent) Collection (its own switch): addon buttons found on the minimap (and LibDBIcon's list) reparented into a HaploBox flyout out of combat, their scripts kept; an ignore list for the game's own; pin and order; tests.
- [ ] **02.2** (agent) Settings: which buttons are collected or pinned, flyout direction and buttons per row; unlock placement when detached; tests.
- [ ] **02.3** (product-owner) In game: every addon button opens its addon from the flyout; pinned ones stay; nothing moves in combat.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
