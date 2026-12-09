# 04 - Map Pins And Tooltips

> SCOPED (D001, owner 2026-12-09): boxes are written in 00.8.

## Goal
Full Questie-style pins: quest givers, objectives and turn-ins on the world map and minimap, and objective lines on tooltips, from the installed QuestieDB read at runtime, plus the team layer.

## Integration analysis
Seeds from research (§2, §6): Nodes.lua pins on the minimap and world map; WorldMap.lua; QuestieDB's API docs invite runtime use but ask for a hard dependency (docs/api.md:5-14); an optional dependency is a proposed deviation: verify load order, LibQuestieDB.RequireContract and the fallback when it is missing before adopting it.

## Boxes
- [ ] **04.1** (agent) TBD after D001.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
