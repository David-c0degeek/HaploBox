# 13 - Tooltip Owner Lines And Search

## Goal
Item tooltips list who has the item and where (mock-up D:/repos/HaploBox/concept/itemlocationss.webp), through TooltipDataProcessor.AddTooltipPostCall for items; a search window finds items across every known character.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- Tooltip hooks follow S-1..S-8 and the existing tooltip restyle code.

## Boxes
- [ ] **13.1** (agent) Tooltip lines and search window; tests.
- [ ] **13.2** (product-owner) In game: tooltip lines and search match the data; switch Syndicator off after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
