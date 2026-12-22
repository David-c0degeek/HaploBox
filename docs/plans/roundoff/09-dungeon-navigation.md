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
