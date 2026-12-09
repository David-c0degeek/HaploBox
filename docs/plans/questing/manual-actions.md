# Manual actions (Questing plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 00.9 | product-owner | Answer the scope questions below (research.md §8) and the backlog questions; carry the R006 deferral forward or pull it in. | 00 | DONE 2026-12-09: answers in Questing-Plan.md D001, D002 and D004 | |
| B.1 | product-owner | In game: the Copy chat window (`/hb copy`) and the Spell Macros window (Settings > Spell macros > Open Spell Macros, and the spellbook tab) show above the settings window, move by a drag and in unlock mode, and keep their place after /reload. | backlog | OPEN | |
| G.1 | product-owner | Gate: play the branch in game (questing with the team, map, quest log) and confirm no regression and no taint. | gate | OPEN | |
| G.2 | product-owner | Gate: decide whether to merge all-in-one to main. | gate | OPEN | |
| G.3 | product-owner | §8 sign-off of the plan. | gate | OPEN | |

## 00.9 questions for the owner

Answered 2026-12-09 (Questing-Plan.md D001, D002, D004). Follow-ups asked the same day: no shared-credit marks; guides generated from QuestieDB plus HaploBox's own fixes; quest windows styled here, the other windows in a new plan; a per-toon training summary on the leader. The owner then corrected answer 7: class spells are in (What's Training's job) as well as professions and recipes.

1. **Quest automation:** (a) like Leatrix Plus had it: accept, turn in, skip quests that cost something, Shift skips; (b) turn-in only; (c) none. When a quest offers several rewards: pick one by itself, or stop and let you choose? Should HaploBox take over Zygor's auto accept and turn-in (you switch Zygor's off), or stay off while Zygor is loaded?
2. **Map pins:** (a) full Questie-style pins read from the installed QuestieDB (Questie itself uninstalled, QuestieDB kept); (b) only the game's own quest markers plus the team's objectives; (c) keep Questie for pins and build only the team layer.
3. **Quest tracker:** (a) HaploBox's own tracker with team progress; (b) the game's tracker in the HaploBox look; (c) keep it hidden and rely on the team view.
4. **Zygor guides:** (a) out of scope, keep Zygor; (b) a team-sync arrow over the leader's tracked quest, no guide content; (c) recreate guides (very large, needs our own guide content).
5. **Shared credit:** is "all open objectives are kills" the right first meaning? Shown as a mark per quest, or as a separate list?
6. **Escorts:** no toon auto-accepts an escort or party-accept quest, and an offer HaploBox cannot classify is left to you. Should the leader confirm the escort popup on every follower with one click (a remote action, like Release team), or must each follower click Yes itself?
7. **Training:** (a) class spells only; (b) class spells plus professions and recipes. A cost summary per toon on the leader?
8. **Dungeon journal:** (a) a full replacement for Forever Dungeon Journal; (b) team dungeon-quest readiness and a run log only, keeping it; (c) out of scope. First a check in game: does the game's Adventure Guide open on Forever and list the Forever dungeons?
9. **Loot tables:** (a) read the installed AtlasLoot at runtime; (b) the Encounter Journal only; (c) no loot browser. (A separate GPLv2 HaploBox data addon would be a scope decision of its own, outside this proposal.)
10. **Legacy view:** (a) this toon plus the team; (b) this toon only; (c) the game's own Legacy window is enough.
11. **Backlog first (P018):** R017: is `_G.HaploBox` a macro API (keep HB.CastCommand, HB.PrintRoleControls, HB.ToggleLoadout, HB.TeamDeathAction public), so the other 21+ exports go local? R019: should the chat copy window and the spell macro window keep their place through unlock mode (then both become HaploBox windows)? R006 (Desk DX12 recovery, in test with you): keep it deferred, or pull it in?
