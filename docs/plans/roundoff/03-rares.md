# 03 - Rares, Treasures And Events

## Goal
RareScanner's job in HaploBox: find, alert, pin and share with the team.

## Integration analysis
- **Existing:** Rares.lua holds only the probe. Pins reuse the gathering places' map and minimap providers (Nodes.lua); team messages reuse the addon-whisper policy in Core.lua.
- **Licence:** RareScanner is all rights reserved: ideas only.
- **Risk:** the probe's result decides the data source and may rule parts out; 03.2 to 03.5 are rewritten then. Pre-mortem before 03.2.

## Boxes
- [ ] **03.1** (product-owner) **In part 2026-12-24: at a treasure (a screenshot shows a "Solid Chest" in front of the character): "rare probe at map 1416 0.376,0.150", "0 vignettes, 0 rare units". Near a rare and in a town are still asked.** `/hb rares probe` near a rare, near a treasure and in a town; send the lines.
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
