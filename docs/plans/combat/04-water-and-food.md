# 04 - Water And Food

## Goal
The team sees each member's water, food and healthstones, and the conjurer (mage, warlock) fills a trade to a teammate with that member's amount in one click.

## Integration analysis
- Existing code: Core's team stats (S message: level, XP, money, bag space, ammo; team/mixed/raid routing, throttling, StatsChanged callback), Party's stats line (bags and ammo), Alerts.lua (ammo low/out to the leader, once per crossing), SpellMacros conjure macros.
- Compared: Water Dispenser (MIT, reused with attribution: item and spell rank tables, use levels, default amounts per class, split-to-count, combat safety); no other installed addon counts team supplies. Its auto-fill on trade open is not taken: one click = one action (compliance).
- Reused: the S message gets three more fields (water, food, healthstones), as ammo did before (older builds ignore extra fields); Party's stats line; the StatsChanged callback for the low alert. Not duplicated: no second stats message or routing.
- New: Supplies.lua (module "supplies"): the counts, the text on the line, the leader's low alert, and (04.2) the trade fill.
- Fit: switchable; counts only inform, never start an action; trades never in combat.
- Risks: trade-fill risks to be added before 04.2.

## Boxes
- [ ] **04.1** (agent) Team stock: each toon reports its water, food and healthstone counts on change; the team frame shows them; low-stock alert to the leader; tests including cold load.
- [ ] **04.2** (agent) Trade fill: on a trade with a teammate, each click places one stack of that member's configured item (split to the amount still needed) or starts one conjure when stock is short; accepting the trade stays the player's own click. Before every click HaploBox re-checks the trade partner, that the trade is still the same one (closing and reopening starts over), and the bag slot and count. Never in combat; only configured items. Stock counts and team messages only inform; they never start an action. Tests.
- [ ] **04.3** (product-owner) In game: the mage feeds the team through trades.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · — · owner answers recorded (D013); integration analysis filled.
