# 09 - An Arrow Inside Dungeons

## Goal
Find out whether the guide arrow can work inside instances, then build it or drop it for good.

## Integration analysis
- **Existing:** GuideArrow.lua stops at the instance door by decision.
- **Idea source:** ForeverDungeonJournal works the position out from the screen and camera with known points per instance. It ships no licence: idea only, no code or numbers.
- **Input:** 02.1 shows whether the game gives a position inside an instance.

## Boxes
- [ ] **09.1** (agent) Research after 02.1: what the client gives inside an instance, what a solution costs to build and keep, whether it is within docs/compliance.md. Ends with a recommendation.
- [ ] **09.2** (product-owner) Build it or drop it.
- [ ] **09.3** (agent) Build it with its own pre-mortem, or record the drop.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-24: the reading 09.1 waited for (Roundoff 02.1, F5): inside Scarlet Monastery, the one instance read, UnitPosition("player") gives "nil nil nil 189", and no map is given either (02.8's lines). Without a position inside an instance an arrow has nothing to point from. Recommendation for 09.2: drop it; the dungeon guide says what to do inside. The owner's word is asked (G1 in Your-Checks.md; they had answered "decide after F5").
