# 11 - Dungeon Guides

> IN PROGRESS (D013, owner 2026-12-15): 11.0, 11.1 done.

## Goal
A dungeon's quests as a guide: the player picks a dungeon in the Guide picker (beside the zone and the level band, 09.4) and the guide's steps become that dungeon's quests in order: take each one (givers in the world, often in other zones), the steps inside the dungeon, then the hand-ins. It is generated from QuestieDB like the zone guide (no copied guide data, D001), shows in the same three places (the quest log's Guide page, the tracker, the guide window) and keeps the team on one step (the multibox mode of 08).

## Integration analysis
- **What exists.** HB.Guide works the steps out from QuestieDB per pick (Pick/SetPick { map, min, max }, workOut, the team queue, Skip and undo), HB.Guide.Zones for the picker, HB.QuestDB.Details (zoneOrSort: the quest's area, a positive area ID that ordinary zone quests have too), Givers/TurnIns/Objectives with places, and the pins' Shift tooltip already names a dungeon quest's instance: QuestPins.lua classifies the quest as dungeon or raid by its tag first (tagOf, TAG_SWITCH), then names the area with GetAreaInfo. The dungeon list does the same: the tag decides that a quest is a dungeon quest, zoneOrSort only which dungeon. Inside an instance QuestieDB has no coordinates (QuestDB.lua: -1,-1 left out), so a step inside has no place.
- **Reuse.** The pick gains a dungeon field; the steps keep their kinds (accept, do, turnin) and the same text, waiting and team queue. No second step builder: workOut filters by the dungeon's quests instead of the zone's.
- **Learn from the best.** Guide addons' dungeon guides (ideas only, §6.20): the quests to take before the run, where each giver is, what to do inside, where to hand in; breadcrumbs and chain quests first.
- **Vision.** P031 kept: no new window; the picker and the three places exist.

## Boxes
- [x] **11.0** (agent) Pre-mortem: PM-* risks with Plan refs, at least: a dungeon's quest list wrong (another dungeon's area, a quest for the other faction or class), steps inside with no place shown as a wrong place, the team queue across a run (a toon that cannot take a dungeon quest), a dungeon name the client cannot read, the pick saved for a dungeon the client no longer has.
- [x] **11.1** (agent) The dungeon list and each dungeon's quests: a quest whose tag (the pins' reader, shared, not a second one) says dungeon, grouped by its zoneOrSort area, named by the client (GetAreaInfo); raid quests and untagged quests are not in it; filtered as the zone guide's quests are (race, class, faction, level band, done); a dungeon offered in the picker only with at least one quest this toon can still do. Tests: a dungeon's quests, a world quest of the same area ID kind and a raid quest left out, the other faction's left out, a done quest left out, an unknown area.
- [ ] **11.2** (agent) The Guide picker's dungeon entry and the steps: take steps first (chain and breadcrumbs in their order, nearest giver first as today), then one do step per quest with its objectives and "Inside <dungeon>" as its place line, its point the dungeon's entrance (D019: the arrow leads there while outside, the game's waypoint as D015 (arrow part on: only with its switch; off: as before), both paths tested; inside the instance no arrow), then the hand-ins; the pick per character as today; "Current zone" goes back to the zone guide. The team waits per step as today. Tests: the order, the inside place line, the entrance as the point outside and no arrow inside, the pick saved and restored, the team queue on a dungeon pick, back to the zone guide.
- [ ] **11.3** (product-owner) In game: pick a dungeon with the team; the steps take you to each giver, say what to do inside and where to hand in; the team waits right; the Guide page, tracker and window agree.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; Captain Hindsight close-out.

## Progress log
- 2026-12-15: subject added (D013). Doc only.
- 2026-12-15, 11.0: pre-mortem PM-37 to PM-42. QuestieDB's dungeon table (ZoneDB.private.dungeons: name, alternative area IDs, parent zone, entrances) is the source for a dungeon's areas and entrance; it also lists raids and battlegrounds, and some dungeons' quests sit under an alternative area; the game's quest tag is not reliably readable for quests not in the log (PM-37). The table is QuestieDB's private data: 11.1 checks its shape at runtime. Its entrances could give the inside steps a point, which 11.2 leaves out today: only with a Decision-log row (PM-39).
- 2026-12-15: D019 (owner): outside, the arrow leads to the dungeon's entrance; inside, no arrow. 11.2 and PM-39 updated.
- 2026-12-15, 11.1: HB.QuestDB.Dungeons (QuestieDB's dungeon table, shape-checked, HaploBox's own list of dungeon areas), HB.QuestDB.IsRaid, T.Givers rows carry their zone, HB.Guide.Dungeons (the dungeons with a quest this toon can take in the band or has in its log; raid quests left out). D020: no game tag.
