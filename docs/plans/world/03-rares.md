# 03 - Rares, treasures and events

## Goal
Rare NPCs, treasures and events a toon finds, from vignettes and units it sees: an alert with sound, a pin on the map, and the sighting shared with the team; every RareScanner part (D002): the alert with a button and its 3D picture, and pins of known rares, treasures and events.

## Integration analysis
- Existing code: Alerts.lua and Hazards.lua for alerts and sounds, WorldMap.lua and QuestPins.lua for pins, Minimap.lua and MinimapMath.lua for minimap pins, team messages (HB.SendGroup), QuestDB.lua for QuestieDB read at runtime.
- Data (§6.28, D002): rares come from the game (vignettes if the probe shows them, else units the toon sees: nameplates, target, mouseover) and from QuestieDB's NPC data if it marks rares; known places are what the team's toons saw. RareScanner's database is not copied.
- Risk: vignettes may not exist or may be secret in the vanilla world on Forever; 03.3 decides from the probe.
- Licence: RareScanner is all rights reserved; ideas only (§6.20).
- Every code box: the part is off by default and switched on on the owner's PC; switched off it registers nothing (tests/test_cold_load.lua); harness tests for the behaviour; README and docs/code-rules.md (shared helpers) updated in the same checkpoint.

## Boxes
- [x] **03.1** (agent) A probe command that lists the vignettes the client gives near the toon (each field, and whether it is secret) and the rare units on nameplates, target and mouseover; temporary, removed after 03.2.
- [ ] **03.2** (product-owner) In game near a known rare, a treasure and in a town: run the probe and report its lines. Its result decides the data source of this subject (a decision row in 03.3); boxes 03.3-03.6 are rewritten if it rules a part out.
- [ ] **03.3** (agent) Data source decision from 03.2 (a decision row) and the finder: rares, treasures and events near the toon found from that source, the probe removed.
- [ ] **03.4** (agent) Alert: a sound and a button with the rare's 3D picture and name when one is found (once per rare per while); a click targets it where the game allows it out of combat.
- [ ] **03.5** (agent) Pins: known rares, treasures and events (seen by the team, or marked rare in QuestieDB) on the world map and minimap, with when they were last seen.
- [ ] **03.6** (agent) Team: a rare one toon finds is announced on every toon and pinned on the leader.
- [ ] **03.7** (product-owner) In game: alert, button, pins and team sharing near a rare; then uninstall RareScanner (manual-actions.md).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-15, 1, 03.1: the rare probe. A new part, Rares (Rares.lua, off by default), whose only content is `/hb rares probe`. It prints the map position, every VignetteInfo field of each vignette (from Forever's VignetteInfoDocumentation; mapPin shown as present/-/secret) and the position on the player's map. It also prints the rare, rareelite, worldboss and secret-classified units on target, mouseover, focus and nameplate1-40, then a count line. Each call goes through pcall, with its success kept apart from the value. A secret result is labelled "secret" before anything compares, tests or indexes it, because the game raises an error for that. A failure is labelled "error", nil "-", and a missing vignette API "unavailable". A secret GUID in the list is not passed back to the game. Contract rare-probe; README part and command rows; manual action 03.2 tells the owner to switch the part on. Reuse: HB.Kit.PlayerMapPosition, HB.secret, the module's slash registration. Tests: test_rares.lua (3). Its secret stand-ins fail when indexed, printed or joined; the harness cannot make comparisons or truth tests fail, so those rest on reading the code. Removal after 03.2: box 03.3. In game: not yet (03.2).
