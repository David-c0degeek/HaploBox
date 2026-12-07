# 06 - Interface And System Options; Leatrix Plus Retired

## Goal
One named Edit Mode layout on every toon, hide red error text, the tooltip anchor, a flight timer bar and max camera zoom, each its own switch; then the owner uninstalls Leatrix Plus.

## Integration analysis
TBD at 00.8 (existing code, behaviour to preserve, reuse, integration point, references compared).

## Boxes
- [ ] **06.1** (agent) Pre-mortem on the Edit Mode layout and the flight timer data; PM-* records. Edit Mode layout by name at login; hide error text; tooltip anchor; max camera zoom; tests.
- [ ] **06.2** (agent) Flight timer bar on taxi flights (times learned per route, not shipped data); tests.
- [ ] **06.3** (product-owner) In game: the layout is applied on every toon; error text hidden; tooltip at the chosen anchor; flight bar counts down; camera zooms out further.
- [ ] **06.4** (product-owner) Uninstall Leatrix Plus after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
