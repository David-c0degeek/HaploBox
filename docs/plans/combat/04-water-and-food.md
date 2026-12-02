# 04 - Water And Food

## Goal
The team sees each member's water, food and healthstones, and the conjurer (mage, warlock) fills a trade to a teammate with that member's amount in one click.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Team frame already shows bag space and ammo from team messages (Core comms); SpellMacros conjure macros; Water Dispenser (MIT: rank tables and rules may be reused with attribution).

## Boxes
- [ ] **04.1** (agent) Team stock: each toon reports its water, food and healthstone counts on change; the team frame shows them; low-stock alert to the leader; tests including cold load.
- [ ] **04.2** (agent) Trade fill: on a trade with a teammate, each click places one stack of that member's configured item (split to the amount still needed) or starts one conjure when stock is short; accepting the trade stays the player's own click. Before every click HaploBox re-checks the trade partner, that the trade is still the same one (closing and reopening starts over), and the bag slot and count. Never in combat; only configured items. Stock counts and team messages only inform; they never start an action. Tests.
- [ ] **04.3** (product-owner) In game: the mage feeds the team through trades.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
