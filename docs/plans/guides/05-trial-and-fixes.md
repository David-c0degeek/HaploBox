# 05 - Owner Trials And Fixes

## Goal
The generated guides played by the owner's team on both factions, and what was wrong fixed in the rules or the fix table.

## Integration analysis
- **Existing code:** the Questing plan's trial boxes 08.7-08.9 (guide) and 12.5 (arrow); the fix table from 02.6.
- **Behaviour to preserve:** those checks stay open until the owner decides at 05.Q (D006).
- **Reuse / extend:** fixes go into the route rules (03) or the fix table (02.6), never into the generated tables (§6.28).
- **Integration point:** the owner's trials on the HaploBox source (01's setting).
- **Fit:** D002, D005, D006. Extras 03.4/03.5 stay their own subject.

## Boxes
- [ ] **05.1** (product-owner) Trial: a zone band on each faction with the team; note each poor step (where, what was wrong).
- [ ] **05.2** (agent) Fixes from the 05.1 notes, as route rules or fix-table rows, with tests.
- [ ] **05.3** (product-owner) The same zones with the fixes; then decide whether Zygor stays.
- [x] **05.4** (agent) Owner request: the dungeon picker offers the dungeons WoW Forever added, and the dungeons played in wings (Scarlet Monastery, Dire Maul, Stratholme, Blackrock Spire) as one entry per wing, with a quest's wing found from the NPCs it touches (D019).
- [ ] **05.5** (agent) After 05.6: the recorder learns a dungeon quest's wing from where its objectives advance, and a learned wing outranks the hand table (D019).
- [ ] **05.6** (product-owner) In game, in each wing of those four dungeons: probe 7 (does the game give each wing its own map; the line is in manual actions), and note any quest shown in the wrong wing, or marked "(wing not known)" while its wing is plain.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-22, 1, 05.4: Owner question "do we not have any of the new dungeons in our guides?": the nine Forever dungeons (areas 16544, 16550, 16554, 16611, 16620, 16667, 16732, 16842, 16919) joined HaploBox's dungeon list (QuestieDB's quest data ties few quests to them yet). Owner: "I want them split" for the wings. Evidence: QuestieDB files every quest, NPC and object of those four dungeons under the whole dungeon (inside positions -1,-1), and its wing areas (DM 10022-10027 and others) are used by no record; no open-licensed data splits them; the owner ruled out checking against guide sites (it is scraping). So: a hand table in QuestDB.lua of each wing's bosses, rares and quest NPCs (IDs checked against the facts' names; trash left out, since it may stand in several wings); a quest is in a wing when it touches one of its NPCs (givers, turn-ins, objective creatures, droppers of its items and of its start item), in every wing marked "(wing not known)" when it touches none (the mark is a per-quest set on the step, sent to the followers as an optional last list of the step message); Dire Maul's wings use their own door rows. Wing ids are area * 100 + place, used for the pick, the step, the place, the wire and the names. Tests: the wings and their doors; each membership path, two wings, none; the pick saved over a reload, the whole dungeon no pick; the leader's wing step on the wire and in a follower's window. Codex: design challenge #201 taken (one id everywhere; unknown marked, not asserted; start items counted); review #202: the item a giver hands over no longer counts as a drop (objective items, spell items and hidden objectives' refs only), and the mark reaches the followers. Checks: lint 213 files 0 warnings, ruff 0, 2281 of 2281.
