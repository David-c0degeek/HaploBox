# Extras plan: manual actions

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 00.9 | product-owner | Answer the scope questions below. | 00 | DONE 2026-12-18 (D002-D016) | |
| 01.4 | product-owner | In game: `/hb holidays` during a running event and once with none; report its lines; which Darkmoon Faire site is up this month. | 01 | PARTLY DONE 2026-12-18: during Winter Veil the calendar title matched (texture 235484) and the event showed on; still open: once with no event, and the Darkmoon Faire site | |
| 01.7 | product-owner | In game: event givers show during an event and not after; the escorts that were hidden show; no event quest out of season. | 01 | TODO | |
| 02.2 | product-owner | In game: `/hb buffprobe` on a buffed and an unbuffed member, in and out of combat; report its lines. Also `/hb buffids` once on any toon; report its line. | 02 | DONE 2026-12-19: 11 paladin IDs unknown (removed); the probe box stayed empty, combat falls back to the faded list | |
| 02.9 | product-owner | In game: the buff watch with the team (missing and present, food and sleeping bag buff below 60, click to cast), in and out of combat, no blocked action. | 02 | DONE 2026-12-20: works; a leader send of the watched buffs asked for | |
| 02.11 | product-owner | In game: the leader sends the buff watch (Buff watch page, Send to the team); each follower's popup, Accept, and Undo. | 02 | TODO | |
| 03.3 | product-owner | In game: open each profession window on each toon, `/hb profdump`; report whether unlearned recipes have a colour. | 03 | TODO: ready (03.2 built; switch on the Professions part) | |
| 03.5 | product-owner | Play a profession along a draft path and note where it was wrong. | 03 | TODO | |
| 03.8 | product-owner | In game: each profession guide, the pick, the team frame skills. | 03 | TODO | |
| 05.3 | product-owner | In game: herbs, ore and beasts show the skill line in both modes; report a node without one; whether an ore vein or a beast still gives points while it shows green (ore green, the thorium veins' later steps and all skinning steps are estimates). | 05 | TODO: ready (switch on Gathering tooltips) | |
| 04.5 | product-owner | In game: herbs, ore, a chest, a quest object and the bobber glow in their colours; dim, flash and grey states; a few effects; nothing left changed after the part is switched off and /reload. | 04 | TODO: ready (part switched on on this PC; Interact glow settings in Gathering) | |

## 00.9 questions for the owner

0. **Order:** 01 event quests first (it also shows quests hidden all year today), then 02 buff watch, then 03 profession guides?
1. **Hidden quests defect:** HaploBox hides 181 ordinary quests all year (escorts and scripted quests, flagged by the game data in a way HaploBox misread as "event"), and 48 non-event quests filed as "Special". Fix it in 01 (show them as normal quests)? Recommended: yes.
2. **Which holidays are on:** (a) read the game's calendar at login (no setting changed); (b) fixed date windows; (c) a switch per holiday in the settings. Recommended: (a), with (c) as a manual override.
3. **Darkmoon Faire place:** (a) show both sites (Elwynn and Mulgore) while it runs; (b) work out the site from the month, after an in-game check. Recommended: (a) until checked.
4. **Buff watch, where:** (a) grow the existing "Team buffs" window into it (one row per member, icons, missing in red on the left); (b) a new window; (c) icons on the team frame rows. Recommended: (a); "Buffs everyone should have" (names typed by hand) goes, replaced by the watch.
5. **Buff watch, which buffs:** (a) automatic: every buff someone in the team can cast on others, plus each toon's own self-buffs; (b) lists you set per member; (c) automatic, with buffs you switch off per member. Recommended: (c).
6. **Buff watch, in combat:** the game hides aura details from addons in combat. (a) keep the last list read before the fight, dimmed (as the team frame does now); (b) let the game draw the present buffs over the red icons (needs an in-game probe first); (c) hide the watch in combat. Recommended: (b), falling back to (a) if the probe fails.
7. **Buff watch, click to cast:** (a) display only; (b) a click on a missing icon casts that buff on that member, on the clicking toon's own client, out of combat (one click, one cast, one toon); (c) the leader's click makes a follower cast (a remote action: breaks the one-click rule). Recommended: (b).
8. **Buff watch, blessings:** (a) any blessing counts; (b) a blessing per class or role you pick; (c) leave blessings out at first. Recommended: (a) at first, (b) later.
9. **Profession guides, data:** the game only tells a toon the colour of recipes of its own professions, with the profession window open, and never the yellow and green skill levels. (a) HaploBox records what each toon's window shows, and we build the paths from those records plus our own play; (b) we write every number by hand; (c) only what the game reports now, no paths. Recommended: (a). Copying other addons' numbers (AtlasLoot, Zygor, Wowhead) is not allowed by HaploBox's licence.
10. **Profession guides, recipe base:** adopt What's Training's recipe tables (MIT; learn skill, sources, vendors, cost for every Forever recipe), as HaploBox already does for class spells? Recommended: yes.
11. **Profession guides, first release:** (a) all 12 professions; (b) the crafting professions plus Cooking and First Aid; (c) one profession as a pilot, then the rest. Which pilot? Recommended: (c).
12. **Profession guides, team:** (a) each toon follows its own profession guide; (b) the leader also sees each toon's skill per profession; (c) the whole team waits on each step. Recommended: (a), with (b) on the team frame.
13. **Profession guides, pick:** (a) automatic: the toon's own professions; (b) a pick beside the zone pick on the quest log's Guide page; (c) both. Recommended: (c).
14. **Backlog first (P018):** R006 is the only open backlog item; keep it deferred?

### Answers (2026-12-18)
0 yes; 1 yes, if quests that are not available stay reliably hidden (D003); 2 a with c as manual override; 3 b; 4 a; 5 c, plus the owner's own buffs (food buff, sleeping bag buff below 60); 6 b falling back to a; 7 b (a leader's click cannot make a follower cast: the client casts only from its own key or click); 8 a now, b later; 9 a; 10 yes; 11 a; 12 a plus b on the team frame; 13 c; 14 yes.
