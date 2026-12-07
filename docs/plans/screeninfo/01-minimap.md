# 01 - Main-Window Minimap

## Goal
A square minimap in the HaploBox look with the clock top left, the zone name top centre, system buttons down its right side, tracking, calendar and mail; placed in unlock mode; the game's minimap decorations put away while the part is on.

## Integration analysis
TBD at 00.8 (existing code, behaviour to preserve, reuse, integration point, references compared).

## Boxes
- [ ] **01.1** (agent) Minimap part (off by default): the real Minimap restyled square with a HaploBox border, clock, zone text, tracking, calendar and mail; the game's cluster decorations parked (P021) out of combat; unlock element; tests including the part off.
- [ ] **01.2** (agent) System buttons (the game menu and its micro buttons) down the minimap's right side, each its own switch; tests.
- [ ] **01.3** (product-owner) In game: the minimap, clock, zone, tracking, calendar, mail and system buttons work in and out of combat; part off and /reload brings the game's minimap back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
