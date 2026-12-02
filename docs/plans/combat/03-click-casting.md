# 03 - Click-Casting

## Goal
Click-casting on HaploBox frames only (team frame, healer frame; D003): a mouse button with optional modifiers casts a chosen spell or macro on that row's unit. One click is one cast. Clique keeps Blizzard frames.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Party.lua registers rows in ClickCastFrames for Clique today; SpellMacros.lua; the healer frame from 02; EllesmereUI RaidFrames ClickCast (ideas only); Clique (ideas only, all rights reserved).

## Boxes
- [x] **03.1** (product-owner) Choose the binding set to start with and how to edit it (per role profile or per toon).
- [ ] **03.2** (agent) Click-cast engine: bindings applied as secure attributes out of combat on HaploBox rows; HaploBox frames stop registering with Clique while this module is on; conflicts with Blizzard click bindings reported; tests including cold load.
- [ ] **03.3** (agent) Binding editor in the options window (mouse button, modifiers, spell or macro), saved in the profile; tests.
- [ ] **03.4** (product-owner) In game: the healer heals and removes effects by clicking the healer frame, in combat.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 03.1 · owner: start with no bindings (left still targets), saved per character, on team rows and pet bars (the decurse bar keeps its fixed cures). Pre-mortem PM-5..PM-7 added.
