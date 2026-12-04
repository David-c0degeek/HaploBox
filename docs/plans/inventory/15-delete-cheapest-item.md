# 15 - Delete The Cheapest Item

## Goal
One key or button deletes the cheapest item in the bags (DeleteCheapestItem's feature), with the game's own confirmation where it requires one. Switchable. Ideas only from DeleteCheapestItem: value sort, a full re-check right before acting (cursor, locks, changed stack, Hearthstone, quest items, ignored items, equipment sets, quality cap) and a cursor check before DeleteCursorItem; deletion only inside the player's own click.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- DeleteCheapestItem per its licence (00.1).

## Boxes
- [ ] **15.1** (agent) Pre-mortem (deleting the wrong item); feature with tests.
- [ ] **15.2** (product-owner) In game: it deletes the expected item, and a Rare item asks for the typed confirmation; switch DeleteCheapestItem off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
