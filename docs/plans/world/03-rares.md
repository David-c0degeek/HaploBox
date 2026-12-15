# 03 - Rares, treasures and events

> Proposed by subject 00; boxes are written in 00.8 after the owner's answers (00.9).

## Goal
Rare NPCs, treasures and events a toon finds, from vignettes and units it sees: an alert with sound, a pin on the map, and the sighting shared with the team; the parts the owner picks (Q1).

## Integration analysis
Seed from research §2 and §4; completed in 00.8 before any box. Existing: Alerts.lua and Hazards.lua for alerts and sounds, QuestPins/WorldMap for pins, team messages. Data from the game or QuestieDB at runtime only (§6.28); RareScanner's database is not copied. Risk: vignettes may not exist or may be secret in the vanilla world on Forever (probe first).

## Boxes
- [ ] **03.1** (agent) A probe command that lists the vignettes the client gives near the toon (each field, and whether it is secret) and the rare units on nameplates, target and mouseover; temporary, removed after 03.2.
- [ ] **03.2** (product-owner) In game near a known rare, a treasure and in a town: run the probe and report its lines. Its result decides the data source of this subject (a decision row); the other boxes are written after it.
- Other boxes: TBD after 00.9 and 03.2.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
