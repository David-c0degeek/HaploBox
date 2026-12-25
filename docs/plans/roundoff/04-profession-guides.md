# 04 - Profession Guides

## Goal
Skill-up paths for all 12 professions in the guide window: what to make, how many, trainers and reagents.

## Integration analysis
- **Existing:** ProfessionRecords.lua keeps what each profession window shows; Guide.lua's steps and GuideWindow.lua take new step kinds; trainers from HB.TownServices; vendors and drops from HB.QuestDB; the pick sits beside the zone pick on the quest log's Guide page.
- **Data:** What's Training's MIT recipe tables with its notice, our records and our play. No numbers from AtlasLoot, Zygor or Wowhead.
- **Order:** the tables ship with their first reader, so 04.2 to 04.4 land together. Skill-ups in yellow and green are chance: counts are estimates.

## Boxes
- [ ] **04.1** (product-owner) **In part 2026-12-25: Alchemy on one character: 46 learned with colours, 0 not learned (log). Other professions and characters open.** **2026-12-24: the owner typed the command and got the command list. The command is registered only while the Professions part is on (ProfessionRecords.lua:158); Your-Checks.md now says how to switch it on.** With the Professions part on and after /reload, open every profession window on each toon, then `/hb profdump`; say whether unlearned recipes have a colour.
- [x] **04.2** (agent) Recipe tables adopted with their notice.
- [x] **04.3** (agent) Path steps: train, buy, gather, craft with a count; guide window and arrow show them.
- [x] **04.4** (agent) Paths for all 12 professions, worked out from the toon's skill and recipes instead of hand-written tables.
- [x] **04.5** (agent) Profession pick: automatic from the toon's professions, and by hand on the Guide page.
- [ ] **04.6** (product-owner) **A first note 2026-12-25, in chat: the step to Alchemy 300 named Jaxin Chong; the owner pasted the trainers that teach it (Rogvar in Stonard, Kylanna Windwhisper in Feathermoon Stronghold). Fixed that day by the trainer's title (log); still to be played.** Play one profession along its path; note where it was wrong.
- [ ] **04.7** (agent) Fix the notes.
- [ ] **04.8** (product-owner) Check each profession's guide and the pick.
- [ ] **04.9** (agent) Where reagents come from: after 04.6 shows whether the game gives a recipe's reagents with the profession window closed, name the source of each.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 04.2 to 04.5, built before the records of 04.1 because the paths need only the skill and the known recipes. Path rule: make the best usable recipe; visit a trainer at a new rank or for a recipe at least 25 points higher (our own spacing). Not known: when a recipe turns yellow or green, and what it costs. Recipes behind reputation, favor, a quest or a drop are used only once known. One family of items that every profession has at 20, 140 and 300 is left out: nothing shows that making it repeatedly gives points. The predictions are in pre-mortem-professions.md. Tested with stubs only; not seen in the game.
- 2026-12-25, slice 2: 04.6 first note, part of 04.7. Owner, in chat, on a screenshot of the guide window at the step "Alchemy: Learn Alchemy up to 300" with "Talk to Jaxin Chong": "Also step itself seems.. wrong?", with the trainers of Artisan Alchemy pasted. Cause: the step took the nearest trainer of the trade, whatever it teaches. QuestieDB's Forever data titles Jaxin Chong "Expert Alchemist", Rogvar and Kylanna Windwhisper "Master Alchemist". Now (ProfessionGuide.lua): a title of two words has a grade (Apprentice 75, Journeyman 150, Expert 225, Artisan 225, Master 300: estimates from the titles, not what a trainer is known to teach); a rank step takes the nearest trainer whose grade reaches the rank's limit, a recipe step one whose grade is past the recipe's skill; when no title reaches, the nearest whose title has no grade, never one known to be too low. The step keeps a note either way ("Picked by the trainer's title; if it does not teach this, try another"). A rank step also carries why: "At <skill> of <max> <profession>: this lifts the limit to <cap>". A cost is written without its zero parts ("5 gold", not gold, 0 silver, 0 copper). Verified by tests only (written first): the far Master before a nearer Expert, Artisan and untitled trainer; the untitled fallback and its note; only too-low trainers: no place; a recipe past an Apprentice. Not known: whether each "Master" teaches the rank on this client; the third trainer the owner pasted (Felwood) is in neither faction's list I checked.
- 2026-12-25, later: 04.1, one character. Owner (A12): "2. HaploBox Alchemy 265/300 (seen today): 46 learned: 5 yellow, 14 green, 27 grey; 0 not learned, 0 of them with a colour; colours as last seen". So the record holds the learned recipes with their colours and no recipe that is not learned: on this character the profession window listed none, and the question about their colour has no case. One profession on one character; the others not yet.
