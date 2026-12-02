# 02 - Healer Frame

## Goal
A big party frame for the healer: health only, in class colour, big click targets, the dispel colours from 01, range fade and aggro; a column by default, row or column, placed in unlock mode; shown with the healer profile. Switchable.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Party.lua team frame (SecureGroupHeaderTemplate rows), Profiles (role profiles, main window), Unlock mode, Style kit; EllesmereUI RaidFrames (ideas only); roadmap note 'Multibox visuals'.

## Boxes
- [x] **02.1** (product-owner) Brainstorm: what the healer frame shows and how it looks (sizes, order, names, mana, pets), with a mock-up to react to.
- [ ] **02.2** (agent) Healer frame module as agreed: secure rows built out of combat, secret-safe health, dispel colours, range fade, aggro, row or column, unlock mode, healer profile default; tests including cold load.
- [ ] **02.3** (product-owner) In game: the healer plays a dungeon with the frame and confirms it.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 02.1 · owner brainstorm: health in class colour with incoming heals and the missing health as a number; big (about 180×46), team order; pets as smaller bars under their owners; on the healer it replaces the normal team frame. Name not ticked: kept as today (inside the tile) until the owner says otherwise in 02.3.
