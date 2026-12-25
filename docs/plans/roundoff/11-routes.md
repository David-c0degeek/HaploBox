# 11 - Levelling routes from HaploLeveling's data

## Goal
HaploBox shows the levelling routes the owner's HaploLeveling project computes (D:/repos/ForeverLeveling: 1 to 60 per race, a solo and a team form, dungeon and chain lists, a grade for how a quest suits a team), in its own guide window, arrow and team waiting. HaploBox stays the only addon (D008, D009). The package is released under GPL-3.0 because the route data is derived from GPL-3.0 databases; HaploBox's own files stay available under MIT.

## Integration analysis
- **Existing, reused:** Guide.lua (steps, skips, the team's queue and asks, the game's waypoint), GuideWindow.lua, GuideArrow.lua, QuestLog.lua's Guide page (the pick list), TeamQuests.lua, Quests.lua (accepting and handing in), GuideTips.lua.
- **Taken from HaploLeveling:** the generated data only (its Data folder: quest records, the 20 routes, the dungeon and chain lists) and the meaning of its record format. Its window, pointer, team messages and quest automation are not taken: HaploBox has its own.
- **Not duplicated:** no second step window, no second arrow, no second team message. A route is one more thing the guide can follow, beside a zone and a profession.
- **Build tool:** the planner stays in the other repository. A script here copies its generated data into HaploBox's format with the licence header; nothing is edited by hand.
- **Never shipped:** the other repository's Guides folder (other people's work, some of it paid). Leaving that folder out does not by itself settle where each record comes from: 11.1 does.
- **Kept rules:** nothing is accepted or handed in by the guide itself; one hardware click is one action across the team; unknown is never read as known.
- **Risks:** the routes have not been played (no play reported); the data adds about 2 MB to what the game loads; a route step the game cannot confirm (a flight path learned, an inn set) must not stall the guide.

## Boxes
- [ ] **11.1** (agent) Before anything is imported: source and licence of every data file HaploBox ships already, and of the incoming records and each of their inputs as the other repository's docs/DATA-SOURCES.md and build scripts give them (the databases, the part of QuestieDB it calls not clearly licensed, and the per-quest count taken from other guides). Each input is set against principle 6 as D008 changes it: GPL-3.0 inputs may come in and are marked; an input without a clear licence is left out of the import, or the conflict is put to the owner before 11.3. The list goes into this file's log.
- [ ] **11.2** (agent) The package under GPL-3.0: LICENSE, README (licence and credits), the roadmap's decision row; HaploBox's own files stay available under MIT and the GPL parts are named, so they can be swapped out later. Before anything from the jcdr remote's branches is merged, its authors' agreement is checked.
- [ ] **11.3** (agent) The data in HaploBox: a script that copies the generated quest records, routes and lists; a reader for them; tests on the real data (every route parses, every step names a known quest and place); the load cost measured.
- [ ] **11.4** (agent) The guide follows a route: a route is a pick on the Guide page, the default for a character whose race has one; its steps (take, do, hand in, travel, flight path, inn, hearthstone, level, dungeon) show in the guide window, the tracker and the arrow, and move on by what the game reports.
- [ ] **11.5** (agent) The team on a route: the leader's route for all, the step waits for every team toon as the guide's team mode does today, quests another race cannot take are passed over.
- [ ] **11.6** (agent) Under a step: the chain note, and for a team why a quest is slow and how many kills it takes; the dungeon list with the quests needed before each dungeon quest.
- [ ] **11.7** (product-owner) A stretch of a route played alone, once 11.4 is built, and one with the team, once 11.5 is built; each poor step noted (Your-Checks.md gets each item when its box is built).
- [ ] **11.8** (agent) Fix what 11.7 found; say which of 02.1 to 02.14 the routes replace, for the owner to confirm.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic
- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-25, 1: subject opened on D008 and D009. No box done.
