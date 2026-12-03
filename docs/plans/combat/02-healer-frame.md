# 02 - Healer Frame

## Goal
A big party frame for the healer: health only, in class colour, big click targets, the dispel colours from 01, range fade and aggro; a column by default, row or column, placed in unlock mode; shown with the healer profile. Switchable.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Party.lua team frame (SecureGroupHeaderTemplate rows), Profiles (role profiles, main window), Unlock mode, Style kit; EllesmereUI RaidFrames (ideas only); roadmap note 'Multibox visuals'.

## Boxes
- [x] **02.1** (product-owner) Brainstorm: what the healer frame shows and how it looks (sizes, order, names, mana, pets), with a mock-up to react to.
- [x] **02.2** (agent) Healer frame module as agreed: secure rows built out of combat, secret-safe health, dispel colours, range fade, aggro, row or column, unlock mode, healer profile default; tests including cold load.
- [x] **02.3** (product-owner) In game: the healer plays a dungeon with the frame and confirms it: shown on the healer by default; missing health in and out of combat; aggro edge; pet bars appear and go with summon/dismiss in combat (also the healer's own pet: the game may name it "playerpet" for the unit watch, not yet confirmed), click and Clique/mouseover on a pet bar hit that pet; pet range following the owner is acceptable (D011).

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 02.1 · owner brainstorm: health in class colour with incoming heals and the missing health as a number; big (about 180×46), team order; pets as smaller bars under their owners; on the healer it replaces the normal team frame. Name not ticked: kept as today (inside the tile) until the owner says otherwise in 02.3.
- 2026-12-02 · slice 2 · 02.2 · Mini Heal grown into the healer frame (D010): "by role" view default, 180×46 tiles, missing health (UnitHealthMissing in combat), aggro edge, per-owner pet bars with unit watch and a fixed pet strip, members-in-a-row; Core validator, toggle and /hb frame role; README and design notes. Tests 458/458 (13 new). 02.2 stays open until the owner's dungeon check (02.3).
- 2026-12-02 · slice 3 · 02.2 · review round 1: frame shown on the follower healer by default (auto + by role, D011); pet bars refresh on UNIT_PET and pet health/name events and clear when the pet is gone; pet range shares the owner's fade (D011, owner confirms). Tests 460/460.
- 2026-12-02 · slice 4 · 02.2 · review round 2: pet bars use the game's partypetN/raidpetN tokens and accept the party1pet alias in events. Tests 460/460.
- 2026-12-03 · owner feedback · "Healer frames shouldnt have names ... the pets should be on the right end of the row or the bottom of the column ... standalone": Mini Heal tiles are health only (1 px inset, class colour; names behind a switch); pets moved from bars under their owners to their own secure pet header (owner name list = the team, after the members, anchored to the member header's far edge); click-casting covers the pet tiles. Tests 595/595.
- 2026-12-03 · owner check · 02.3 · owner played a dungeon: "all seems good"; box ticked.
- 2026-12-03 · owner check · 02.2 · ticked with 02.3: the stated condition (owner's dungeon check) passed.
