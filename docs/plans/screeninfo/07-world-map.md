# 07 - World Map: Coordinates, No Fade, Move And Scale

## Goal
Player and cursor coordinates on the world map, no fade while moving, and a movable and scalable map; Leatrix Maps stays installed for its map data, so the two must not fight.

## Integration analysis
TBD at 00.8 (existing code, behaviour to preserve, reuse, integration point, references compared).

## Boxes
- [ ] **07.1** (agent) Coordinates, no fade, move and scale, each its own switch; 00.8 settles who owns each overlapping feature while Leatrix Maps stays installed (HaploBox's copy on with Leatrix's option off, or the reverse), so two handlers never act on the same map; tests.
- [ ] **07.2** (product-owner) In game with Leatrix Maps installed and its overlapping options off: HaploBox's coordinates, no fade, move and scale work; switching HaploBox's off and Leatrix's back on restores Leatrix's behaviour without both acting; nothing in combat breaks.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
