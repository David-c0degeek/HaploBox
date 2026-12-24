# 03 - Rares, Treasures And Events

## Goal
RareScanner's job in HaploBox: find, alert, pin and share with the team.

## Integration analysis
- **Existing:** Rares.lua holds only the probe. Pins reuse the gathering places' map and minimap providers (Nodes.lua); team messages reuse the addon-whisper policy in Core.lua.
- **Licence:** RareScanner is all rights reserved: ideas only.
- **Risk:** the probe's result decides the data source and may rule parts out; 03.2 to 03.5 are rewritten then. Pre-mortem before 03.2.

## Boxes
- [ ] **03.1** (product-owner) **In part 2026-12-24, second answer. In a town: "rare probe at map 1416 0.214,0.821", "0 vignettes, 0 rare units". A screenshot shows two more probes in the chat, "rare probe at map 2521 0.429,0.520" and "0.430,0.524", each "0 vignettes, 0 rare units", with a level 8 "Vulgara the Insatiable" in view, its nameplate outlined as the target. The probe lists a target or nameplate unit whose classification is rare, rare elite, world boss or unreadable (Rares.lua unitLines), so if that unit was the target when the probe ran, the client classed it otherwise; which class is not known. Asked: the target's name and classification in one line, at Vulgara or at a sure rare.** **In part 2026-12-24: at a treasure (a screenshot shows a "Solid Chest" in front of the character): "rare probe at map 1416 0.376,0.150", "0 vignettes, 0 rare units". Near a rare and in a town are still asked.** `/hb rares probe` near a rare, near a treasure and in a town; send the lines.
- [ ] **03.2** (agent) Choose the data source from 03.1 (decision row), build the finder, remove the probe.
- [ ] **03.3** (agent) Alert: a sound and a button with the rare's picture and name, once per rare per while; a click targets it out of combat where the game allows.
- [ ] **03.4** (agent) Pins on the world map and minimap with when each was last seen.
- [ ] **03.5** (agent) Team: a rare one toon finds is told to every toon and pinned on the leader.
- [ ] **03.6** (product-owner) Check alert, button, pins and sharing near a rare; then uninstall RareScanner.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-24: the first probe line (A12 in Your-Checks.md), standing at a Solid Chest (screenshot): map 1416 at 0.376,0.150, 0 vignettes, 0 rare units. One sample: the client listed no vignette for that chest. The profession dump of the same item was not sent.
- 2026-12-24: second answer to the probe (A12). Three places so far, 0 vignettes at each: a Solid Chest (map 1416), a town (map 1416), next to a named level 8 mob on map 2521 (two probes). No rare unit listed at any. Not yet read: a mob the client classes as rare. Whether the mob in the screenshot was targeted at the moment of the probe is taken from the screenshot, not from the probe's lines.
