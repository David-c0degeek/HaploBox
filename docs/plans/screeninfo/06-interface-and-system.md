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
- [x] **06.2** (agent) Flight timer bar on taxi flights (times learned per route; since D020 also estimated from shipped leg lengths, with stop marks and a next-stop row); tests.
- [x] **06.3** (product-owner) In game: the layout is applied on every toon; error text hidden; tooltip at the chosen anchor; flight bar counts down; camera zooms out further.
- [x] **06.4** (product-owner) Uninstall Leatrix Plus after the check.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

**Keep:** the Edit Mode layout switched only through C_EditMode.SetActiveLayout, out of combat, once per login and on a name change; one HB.HoldCVar for the camera and the world map; the flight timer's time order (this account's measured route, then InFlight's times under its MIT licence with the licence file, then the leg estimate marked "~", then counting up); Leatrix Plus uninstalled (06.4).
**Fix before closing:** two decision IDs were taken twice (D012, D013); the 2026-12-08 flight decisions are now D020 and D021, their references in this file and PM-16 updated (this close-out).
**Record:** PM-13..PM-16 calibrated in pre-mortem.md; D022 (layout anchors) and D023 (bag bar) logged; lesson on taking a decision ID from the whole log.
**Risk:** PM-16's residual case: a flight the server ends without the early-landing call could still teach a short time; not seen.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-08, 1, 06.1: pre-mortem PM-13..16 recorded. Interface.lua (module "interface", off by default; Settings > Interface & camera): Edit Mode layout by name via C_EditMode.SetActiveLayout only (index = presets + saved place), out of combat (else after combat), once at the first EDIT_MODE_LAYOUTS_UPDATED and when the name changes, a missing name said in chat; UI_ERROR_MESSAGE unregistered from UIErrorsFrame while on, inventory full and quest log full shown again (secret text never); GameTooltip_SetDefaultAnchor post-hook puts GameTooltip at the mouse when chosen; cameraDistanceMaxZoomFactor 2.6 while on, the game's default when switched off. The tooltip anchor is in this module (not the Tooltip look part) so each stays switchable on its own. Tests: tests/test_interface.lua (10); mutations caught (preset offset, once-per-login, combat wait, secret check, GameTooltip only). README section and parts row. compliance.md n/a (single-client interface settings, no game action).
- 2026-12-08, 2, 06.2: Flights.lua flight timer bar (flightBar, on by default with the Flights part; Settings > Quests & travel): the existing TakeTaxiNode post-hook (one hook) notes the flight master's own node (CURRENT, from TAXIMAP_OPENED) and the destination; the flight counts once UnitOnTaxi turns true within 10 s; times per "start > end" route in HaploBoxCharDB.flightTimes, learned when UnitOnTaxi ends unless TaxiRequestEarlyLanding ran or the player is dead; a known route counts down, a new one counts up "(first flight)"; switched off on the way it hides and learns nothing; a /reload in the air shows nothing. Bar movable in unlock mode (flightBarPos in the layout). Tests: tests/test_flights.lua (6); mutations caught (early landing, 10 s window, route key, switch-off). README. compliance.md n/a (display only).
- 2026-12-08, 3, 06.2 (D020, owner screenshots): the bar looks like Leatrix's: destination (short name) and time left, a draining bar with a spark and a mark per stop, and while a stop is left a second row with the next stop and the time to it. Route read at the click from GetNumRoutes/TaxiGetNodeSlot, checked hop by hop (each hop starts where the one before ended, the last ends at the clicked node; else start and end only). Time: the account-wide measured time of that exact route (HaploBoxDB.flightTimes, key "A > B > C"; the per-character store is gone), else an estimate "~" from FlightData.lua (yards / 30 + 2 s a leg, the player's side); a route with a leg missing counts up. Only a route whose hops checked out is measured or looked up (Codex #582); the next-stop time is always marked "~" (a share of the route by length). FlightData.lua built by the new tools/flight_data.py (wowf 1.60.1.71309: 145 Alliance, 154 Horde legs). Tests: tests/test_flights.lua (17); mutations caught (hop join check, learning an unchecked route). README.
- 2026-12-08, 4, 06.2 (D021): InFlight's measured times adopted (MIT; commit 38c6a71a612f): tools/flight_data.py reads its Defaults.lua (global_classic with global_forever on top per destination, digit-keyed entries only; the two gossip routes keyed by name are left out), maps node IDs to the client's names: 449 Alliance, 478 Horde times. Order: this account's exact route (HaploBoxDB.flightBase, without speed bonus; the 533a95c flightTimes key is left unread, Codex #584), else InFlight's start-to-end time, else the leg estimate (~), else count up. Frequent Flier (Adventure legacy tree node 110300) shown x 1/1.2, measured / that. Licenses/InFlight-LICENSE.txt, README credit. Tests 20; mutation caught (learning without removing the perk).
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
- 2026-12-08, owner check, 06.3-06.4: owner in game: interface works; Leatrix Plus deleted. Docs only.
- 2026-12-08, close-out, Hindsight: Captain Hindsight review recorded, verdict CLOSE. Docs only.
