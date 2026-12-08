# 06 - Interface And System Options; Leatrix Plus Retired

## Goal
One named Edit Mode layout on every toon, hide red error text, the tooltip anchor, a flight timer bar and max camera zoom, each its own switch; then the owner uninstalls Leatrix Plus.

## Integration analysis
- Existing: Flights.lua already post-hooks `TakeTaxiNode` (:85-86); Core.lua:350 uses UIErrorsFrame for HaploBox's own messages; HB.CVar for CVars (Nodes.lua:136).
- Preserve: following the leader's flights, HaploBox's own error-frame messages, each toon's Edit Mode layout when the part is off.
- Reuse: the Flights taxi hook for the timer (no second hook); HB.CVar.
- Integration point: the flight bar in Flights.lua; layout, error text, tooltip anchor and camera in one Interface module (one job: the game's own interface settings).
- References: Leatrix Plus (ideas only); D009.
- Pre-mortem: yes (06.1).

## Boxes
- [x] **06.1** (agent) Pre-mortem on the Edit Mode layout and the flight timer data; PM-* records. Edit Mode layout by name at login; hide error text; tooltip anchor; max camera zoom; tests.
- [ ] **06.2** (agent) Flight timer bar on taxi flights (times learned per route, not shipped data); tests.
- [ ] **06.3** (product-owner) In game: the layout is applied on every toon; error text hidden; tooltip at the chosen anchor; flight bar counts down; camera zooms out further.
- [ ] **06.4** (product-owner) Uninstall Leatrix Plus after the check.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 06.1: pre-mortem PM-13..16 recorded. Interface.lua (module "interface", off by default; Settings > Interface & camera): Edit Mode layout by name via C_EditMode.SetActiveLayout only (index = presets + saved place), out of combat (else after combat), once at the first EDIT_MODE_LAYOUTS_UPDATED and when the name changes, a missing name said in chat; UI_ERROR_MESSAGE unregistered from UIErrorsFrame while on, inventory full and quest log full shown again (secret text never); GameTooltip_SetDefaultAnchor post-hook puts GameTooltip at the mouse when chosen; cameraDistanceMaxZoomFactor 2.6 while on, the game's default when switched off. The tooltip anchor is in this module (not the Tooltip look part) so each stays switchable on its own. Tests: tests/test_interface.lua (10); mutations caught (preset offset, once-per-login, combat wait, secret check, GameTooltip only). README section and parts row. compliance.md n/a (single-client interface settings, no game action).
