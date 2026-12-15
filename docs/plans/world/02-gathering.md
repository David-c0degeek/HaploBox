# 02 - Gathering

## Goal
Every NodeSight part (D003) grown into the existing Gathering nodes part (Nodes.lua): the skill a node needs in its tooltip, remembered gathering places on the minimap and world map, sparkles on the node in front of the toon, the Find Herbs / Find Minerals switch while travelling, a compass bar and a next-node arrow; places shared between the team's toons.

## Integration analysis
- Existing code: Nodes.lua (followers' nodes as markers on the leader's minimap with an age; WoW Forever keeps minimap tooltip text secret; the gather cast matched by cast GUID), MinimapMath.lua for minimap placement, WorldMap.lua and QuestPins.lua pin code, GuideArrow.lua for an arrow to a point. HaploBox has no nameplate code yet: the sparkle on the soft-interact target's nameplate is the first, kept small so 04.2's KOS mark reuses it. Extend Nodes; never a second gathering part. The next-node arrow reuses the guide arrow's drawing, not a copy.
- Behaviour to keep: Nodes' leader markers and their expiry stay as they are unless a box replaces them.
- Data: node skill levels are game facts, written as HaploBox's own small table; no spawn table is copied (§6.28): remembered places come only from what the team's toons gather and see.
- Single-client automation: the finder switch casts nothing and acts on one client only (D003); it gets a docs/compliance.md row. Interact CVars a part changes are given back when it is switched off.
- Licence: NodeSight states none; ideas only (§6.20).
- Every code box: the part is off by default and switched on on the owner's PC; switched off it registers nothing (tests/test_cold_load.lua); harness tests for the behaviour; README and docs/code-rules.md (shared helpers) updated in the same checkpoint.

## Boxes
- [x] **02.1** (agent) Skill in the tooltip: hovering a herb or ore node shows the skill it needs, coloured by this toon's skill (as the game colours difficulty).
- [ ] **02.2** (agent) Remembered places: each gather (any team toon's) is saved per zone and shown on the minimap and the world map; the team's toons share them.
- [ ] **02.3** (agent) Sparkles: the herb or ore in front of the toon (the soft-interact target) is marked on its nameplate; the interact CVars it needs are set while on and given back when off.
- [ ] **02.4** (agent) Finder switch, under D003's condition. Before any code, two checks recorded in the Progress log: technical (on the forever UI source, C_Minimap.SetTracking is not protected and needs no hardware event; file:line) and policy (against docs/compliance.md's ground rules: it acts on this client only, sends no input, and reads nothing from the minimap, so it is no minimap sweep; the Lua API allowing it is not enough). If either check fails or the policy status stays unclear, the box waits for the owner's ruling on this part (a decision row) and nothing is built. If both pass: while the toon travels with both Find Herbs and Find Minerals, the tracking switches between them on a timer and stops in combat, indoors and when the toon stands still; a docs/compliance.md row. After the build, the owner's check (02.7) confirms in game that it works with no error or blocked action.
- [ ] **02.5** (agent) Compass bar: a bar at the top of the screen with the directions and the nearest remembered nodes.
- [ ] **02.6** (agent) Next-node arrow: the guide arrow points to the nearest remembered node of a kind the toon can gather.
- [ ] **02.7** (product-owner) In game: each part on a gatherer, with a follower sharing places; then uninstall NodeSight (manual-actions.md).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-15, 1, 02.1: Nodes.lua: the node names carry their Classic Era skill (one table for kind and skill); a line at the end of a node tooltip (world or readable minimap, owners nil/UIParent/Minimap) with the skill each named node needs, from C_SkillInfo.GetSkillLineInfoByID (182, 186; rank plus bonus; no skill reads as 0, an unreadable answer gives no line), in QuestDifficultyColors by the margin (below, +25, +50, +100). It runs on OnShow, SetText and the existing throttled re-read, rewrites its own last line when the title changes in place and blanks it when the title is no node or unreadable, keeping the blank line for the next node (review fix: no growing tooltip); setting nodeSkill (on). HB.Style.ColorText shared with ClassText (code-rules). Contract node-skill. Reuse: knownNames, the tooltip hooks, Style. Orphans: none. The line's font string read by global name is tagged under the tooltip-style contract. Checks: tests/run.py 1879 of 1879 behaviour, lint 0; Blizzard check EXIT 0 after pinning the two symbols; README row. In game: not yet (02.7).
