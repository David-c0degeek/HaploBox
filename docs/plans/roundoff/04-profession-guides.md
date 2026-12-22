# 04 - Profession Guides

## Goal
Skill-up paths for all 12 professions in the guide window: what to make, how many, trainers and reagents.

## Integration analysis
- **Existing:** ProfessionRecords.lua keeps what each profession window shows; Guide.lua's steps and GuideWindow.lua take new step kinds; trainers from HB.TownServices; vendors and drops from HB.QuestDB; the pick sits beside the zone pick on the quest log's Guide page.
- **Data:** What's Training's MIT recipe tables with its notice, our records and our play. No numbers from AtlasLoot, Zygor or Wowhead.
- **Order:** the tables ship with their first reader, so 04.2 to 04.4 land together. Skill-ups in yellow and green are chance: counts are estimates.

## Boxes
- [ ] **04.1** (product-owner) With the Professions part on and after /reload, open every profession window on each toon, then `/hb profdump`; say whether unlearned recipes have a colour.
- [ ] **04.2** (agent) Recipe tables adopted with their notice.
- [ ] **04.3** (agent) Path format and steps: train, buy, gather, craft with a count; guide window and arrow show them.
- [ ] **04.4** (agent) Paths for all 12 professions.
- [ ] **04.5** (agent) Profession pick: automatic from the toon's professions, and by hand on the Guide page.
- [ ] **04.6** (product-owner) Play one profession along its path; note where it was wrong.
- [ ] **04.7** (agent) Fix the notes.
- [ ] **04.8** (product-owner) Check each profession's guide and the pick.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
