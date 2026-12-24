# 04 - Profession Guides

## Goal
Skill-up paths for all 12 professions in the guide window: what to make, how many, trainers and reagents.

## Integration analysis
- **Existing:** ProfessionRecords.lua keeps what each profession window shows; Guide.lua's steps and GuideWindow.lua take new step kinds; trainers from HB.TownServices; vendors and drops from HB.QuestDB; the pick sits beside the zone pick on the quest log's Guide page.
- **Data:** What's Training's MIT recipe tables with its notice, our records and our play. No numbers from AtlasLoot, Zygor or Wowhead.
- **Order:** the tables ship with their first reader, so 04.2 to 04.4 land together. Skill-ups in yellow and green are chance: counts are estimates.

## Boxes
- [ ] **04.1** (product-owner) **2026-12-24: the owner typed the command and got the command list. The command is registered only while the Professions part is on (ProfessionRecords.lua:158); Your-Checks.md now says how to switch it on.** With the Professions part on and after /reload, open every profession window on each toon, then `/hb profdump`; say whether unlearned recipes have a colour.
- [x] **04.2** (agent) Recipe tables adopted with their notice.
- [x] **04.3** (agent) Path steps: train, buy, gather, craft with a count; guide window and arrow show them.
- [x] **04.4** (agent) Paths for all 12 professions, worked out from the toon's skill and recipes instead of hand-written tables.
- [x] **04.5** (agent) Profession pick: automatic from the toon's professions, and by hand on the Guide page.
- [ ] **04.6** (product-owner) Play one profession along its path; note where it was wrong.
- [ ] **04.7** (agent) Fix the notes.
- [ ] **04.8** (product-owner) Check each profession's guide and the pick.
- [ ] **04.9** (agent) Where reagents come from: after 04.6 shows whether the game gives a recipe's reagents with the profession window closed, name the source of each.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 04.2 to 04.5, built before the records of 04.1 because the paths need only the skill and the known recipes. Path rule: make the best usable recipe; visit a trainer at a new rank or for a recipe at least 25 points higher (our own spacing). Not known: when a recipe turns yellow or green, and what it costs. Recipes behind reputation, favor, a quest or a drop are used only once known. One family of items that every profession has at 20, 140 and 300 is left out: nothing shows that making it repeatedly gives points. The predictions are in pre-mortem-professions.md. Tested with stubs only; not seen in the game.
