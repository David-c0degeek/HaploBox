# 05 - Training

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
What's Training's job (class spells each toon can learn now and at later levels, with cost) plus professions and recipes, and a per-toon summary on the leader ("Darkheart: 3 spells, 2 recipes, 1g 20s"); extends Train all.

## Integration analysis
Seeds from research (§2, §6): Vendor.lua Train all (150-172); What's Training (MIT) Forever spell tables may be adopted with the notice.
Seeds (00.8): Vendor.lua Train all (trainer API already used); What's Training (MIT) data; research §3.4 (the trainer list only while the window is open).

## Boxes
- [x] **05.1** (agent) Data: What's Training's MIT class spell tables adopted with its notice (licence text kept, README credit); professions and recipes: what each profession trainer offers, recorded per toon when its trainer window is open (the list exists only then), with skill and cost. Tests: table read, a trainer visit recorded. Harness: trainer stubs (GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, C_Trainer.GetTrainerType).
- [x] **05.2** (agent) This toon: class spells to train now and at the next levels with cost, professions and recipes it can learn now with cost; Train all (Vendor.lua) unchanged. Tests per kind.
- [x] **05.3** (agent) Team summary on the leader: per toon "3 spells, 2 recipes, 1g 20s" over HaploBox messages. Tests: summary, a toon leaving.
- [x] **05.4** (product-owner) In game: compare with What's Training at a class and a profession trainer; then uninstall What's Training.
- [x] **05.5** (agent) Owner request 2026-12-09: a Training tab on the spellbook like What's Training's page: now with cost, needs a talent or an earlier rank, the next levels, recipes, total; hover and Shift-click; closes on the book's own navigation; setting trainingTab.
- [x] **05.6** (product-owner) In game: the Training tab beside the spellbook opens the page, it matches What's Training's tab, the book's own tabs close it, no blocked action.
- [x] **05.7** (agent) Owner request 2026-12-09: the Spell Macros picker is a page on the spellbook too (one shared helper for HaploBox pages on the book), instead of its own window.
- [x] **05.8** (product-owner) In game: the Spell Macros tab opens the picker over the spellbook; it fits the compact book; dragging a spell still makes the macro; /hb macros opens the book on that page; Training and Spell Macros swap; Open Spell Macros in the settings closes the settings and shows the page.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide), 2026-12-10: Training.lua, SpellbookPages.lua: `Summary` and `Trainers` made local (tests read HaploBoxCharDB.trainers); the recipe rows lost fields nothing read (level, rank, sub) and the unread sort of later; the always-true RedrawTab check removed; `activeTab` uses `HB.Call`. `HB.Training.Spells` stays exported: tests replace it to count reads (won't fix).
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** What's Training's tables under their licence; recipes from what trainers listed, newest sighting wins.
**Fix before closing:** none left (owner checks 05.4, 05.6 and 05.8 passed, 2026-12-11).
**Record:** nothing new.
**Risk:** the tabs beside the spellbook unproven in game.
**Verdict:** CLOSE (2026-12-11).

## Progress log
- 2026-12-11, owner checks 05.4, 05.6 and 05.8 passed in game.
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 05.1: What's Training's WoW Forever class tables (Classes/Camelot, 9 classes, at 59763c2) copied to Training/ with only the first lines changed (register with HB.TrainingClass), MIT text in Licenses/WhatsTraining-LICENSE.txt, README credit; not taken: quest spells, trainer factions, weapon skills, pet abilities, warlock tomes. Training.lua (module training): HB.Training.Spells(class, faction, race) filters like What's Training; profession trainer visits per toon in HaploBoxCharDB.trainers (TRAINER_SHOW/UPDATE coalesced, only while open and Tradeskills): full = last complete list (all three filters on, every service readable, at least one), latest = a newer partial one; class and pet trainers not recorded. Tests 4; 1461/1461, lint 70 files 0.
- 2026-12-09, 2, 05.1: review round 1: a service whose info, cost or requirement call fails, or whose optional level, subtext, skill or rank is hidden or of another type, makes the look partial (absent values are fine), so the full list keeps what it had; each read is bound to the window (a counter that grows on open and close) and the trainer's NPC ID it was asked for; Spells returns copies of the rows and their lists. Tests extended; 1461/1461, lint 0.
- 2026-12-09, 3, 05.1: review round 2: a read is bound to the trainer's whole GUID (the NPC ID is only the key), so another trainer of the same kind is told apart; optional values are checked for secrecy before any comparison. Test added; 1461/1461, lint 0.
- 2026-12-09, 4, 05.2: HB.Training.Mine(level) (What's Training's rules recreated: known in the book or a later rank of its overriddenGroups; talent-gated; earlier ranks; the next two levels), HB.Training.Recipes() (newest sighting per skill+name+sub across every trainer's full and latest, used > unavailable > available at the same second; only available counts as now, as seen at that visit), HB.Training.Summary(); /hb training; a level-up line (trainingNotice, uses the event's level). Train all untouched. Stubs: UnitFactionGroup, UnitRace, C_Spell.GetSpellSubtext. Tests 4; 1465/1465, lint 0.
- 2026-12-09, 5, 05.2: review round 1: a trainer seen only partly (latest without full) counts; a talent-gated spell is never listed as coming or trainable without its talent (listed as needing it up to the next two levels). Tests extended; 1465/1465, lint 0.
- 2026-12-09, 6, 05.3: the stats message S gains tspells, trecipes, tcost (Core STAT_FIELDS, filled by the HB.TrainingCounts hook; S's routes, checks and coalescing reused, no new kind); Training.lua keeps the counts cached, worked out on SPELLS_CHANGED, LEARNED_SPELL_IN_TAB, level up and a recorded trainer, and asks for a stats send only when they change; the leader's /hb training lists each toon in the group, a team member's tooltip shows the line; GROUP_ROSTER_UPDATE clears the training fields of toons no longer in the group (not our own), so a rejoin is unknown until a fresh report. Positional S parsing in the pets, profiles and supplies tests now counts fields from the start. Tests 3; 1468/1468, lint 0.
- 2026-12-09, 7, 05.3: review round 1: the tooltip line only on the leader, from a readable unit token, for a teammate in the group; the cached counts come from HB.Training.Summary(level) (one calculation); HB.TrainingCounts in code-rules; tests read the sent S payload (fields 14-16) and the part off sends them empty. 1470/1470, lint 0.
- 2026-12-09, 8, 05.5: TrainingTab.lua: a tab under the Spell Macros tab opens a HaploBox page over PagedSpellsFrame (or the book, whichever has no secret aspect; else it says once it cannot open), listing Mine() and Recipes() with icons, costs, levels and the total; hover tooltip and Shift-click link for spell rows; closed by a user tab click (CategoryTabSystem SetTab with isUserAction), SelectNextTab and a typed search, kept on the book's refresh; redrawn on recount; setting trainingTab. HB.WindowSkin.AnchorSafe exported for it. Tests 5; 1496/1496, lint 0.
- 2026-12-09, 9, 05.5: review round 1: the page uses a frame level of its own (no game value read); the tab anchors to the spells window or the book, whichever is plain, else stays hidden; recipe rows show the trainer and how long ago (HB.Training.Ago, shared with /hb training); tests for a late spellbook load, off from the start (no tab, page or hooks) and a secret spells window. 1499/1499, lint 0.
- 2026-12-09, 10, 05.7: SpellbookPages.lua (HB.SpellbookPages.Add) takes the page logic out of TrainingTab.lua: tab, page over PagedSpellsFrame or the book, own frame level, one page at a time, one set of book hooks (user tab click, SelectNextTab, typed search, book OnHide). Training and Spell Macros use it; the Spell Macros window (HB.Unlock.Window, spellMacrosPos) is gone, its controls size to the page width; /hb macros loads and opens the book on the page. Tests: tab, slash toggle, load-and-open, book that will not open, hide then reopen, swap with Training, compact width. 1503/1503, lint 0.
- 2026-12-09, 11, 05.7: owner in game: the page cut into the book's category tabs and a tab click did not close it. The page now starts 14 px under the top of the spell pages; a second close path: the book's OnActiveCategoryChanged closes the pages when the category (GetTab, readable number) differs from the one at opening, the same category (a refresh) keeps them. 1506/1506, lint 0.
