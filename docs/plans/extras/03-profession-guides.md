# 03 - Profession Guides

## Goal
Skill-up paths for all 12 professions in the guide window with a profession pick: what to make and how many, the trainers, and where the reagents and recipes come from (D011-D015).

## Integration analysis
- **Existing code:** Guide.lua's step model (:148-149, :762-782) and the guide window (GuideWindow.lua) take new step kinds (train, buy, craft, gather) instead of a second guide; the pick sits beside the zone pick on the quest log's Guide page (QuestLog.lua:198, :281); trainers from HB.TownServices (TownServices.lua:25-38, :291-298); vendors and drops from HB.QuestDB.ItemSale/ItemSources (QuestDB.lua:411-443); Training.lua records trainer visits (:84-130).
- **Behaviour to preserve:** the quest guide, its picker, arrow and team sync.
- **New:** What's Training's recipe tables (MIT, with its notice, D012); a recorder of each toon's profession window (difficulty, grey level, skill; D011); HaploBox's own path tables per profession built from those records and our play; profession skills on the leader's team frame (D014).
- **Team:** each toon follows its own profession guide (D014); the leader sees every toon's skills.
- **Risks:** thresholds only from our records and play (§6.28); skill-ups in yellow and green are chance: counts are estimates; Questing 08.8's hand-written data format is not built yet, so the path format is defined here once and the quest guide reuses it later.

## Boxes
- [ ] **03.1** (agent) Adopt What's Training's Forever recipe tables (Crafting/Recipes/Camelot) with its notice.
- [x] **03.2** (agent) Recorder: with a profession window open, each recipe's difficulty, grey level and the toon's skill are kept per character (and unlearned recipes when the window lists them); `/hb profdump` prints them for building the paths.
- [ ] **03.3** (product-owner) In game: open each profession window on each toon once (unlearned recipes shown), then run `/hb profdump`; report whether unlearned recipes have a colour.
- [ ] **03.4** (agent) Path format and steps: train, buy, gather, craft (with a count) in the guide's step model; the guide window and arrow show them.
- [ ] **03.5** (product-owner + agent) Paths for all 12 professions from the records (03.3) and our own play; the owner plays a profession along a draft path and notes where it was wrong.
- [ ] **03.6** (agent) Profession pick: automatic from the toon's professions, and a pick beside the zone pick on the Guide page.
- [ ] **03.7** (agent) Team frame: each toon's profession skills on the leader. Deferred (D024).
- [ ] **03.8** (product-owner) In game: each profession guide, the pick, the team frame skills.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-19, 1: 03.2 the recorder (ProfessionRecords.lua, part "Professions", off by default): the window's profession and every recipe it lists (GetFilteredRecipeIDs; a search or filter adds nothing wrong: recipes are added, never removed, each with the skill and time it was last seen at), /hb profdump one line per profession; contract tradeskill-records. 03.1 stays open: the recipe tables come in with their first reader (03.4/03.5). Navigator challenge #84 (filtered reads must not erase) absorbed before the build.
