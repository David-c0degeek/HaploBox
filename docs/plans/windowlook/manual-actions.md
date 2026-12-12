# Manual actions (Window look plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 00.9 | product-owner | Answer the design questions below. | 00 | DONE 2026-12-11: answers in WindowLook-Plan.md D002 | |
| 00.10 | product-owner | In game: `/dump <window>:IsProtected()` on each target window (research §3); which group finder Forever shows (the modern one or the vanilla style); whether the item text window has a parchment background; whether transmog and item upgrade windows exist on Forever. | 00 | DONE 2026-12-11: CharacterFrame, FriendsFrame and MerchantFrame not protected; CollectionsJournal protected (IsProtected true); the group finder is the vanilla style "Looking For Group" window (LFGParentFrame) with side tabs; the item text and open mail windows have a parchment background; transmog or item upgrade NPCs exist on Forever. PlayerSpellsFrame not probed. | |
| 01.4 | product-owner | In game, with the Window look part on: the quest windows look as before; switching the quest group off puts the game's look back at once, and on brings ours back at once (no /reload). | 01 | OPEN 2026-12-11: owner: the windows show our look (a reload was needed then; switches are live now), buttons and close X unstyled (controls next, D004) | |
| 02.3 | product-owner | In game: each template window looks right, works in and out of combat; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected). | 02 | OPEN | |
| 03.3 | product-owner | In game: each load-on-demand window looks right; the spells window opened by keybind in combat works; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected). | 03 | OPEN | |
| 03.1 | product-owner | In game, with the spellbook open: `/dump PlayerSpellsFrame:IsProtected()`, then switch on "Window look: spellbook and talents" (left off on this PC until then). Also: do the item interaction and scrapping windows exist on Forever (an NPC or item that opens them)? | 03 | DONE 2026-12-12: the probe printed `true, false` (protected, not explicitly), handled (skinned only out of combat), and the group is on in the owner's saved settings; the owner never saw the item interaction or scrapping windows on Forever, so they are dropped (D005). | |
| 04.3 | product-owner | In game: loot, settings, help, world map and character window look right and work, in and out of combat; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected). | 04 | OPEN | |
| 05.4 | product-owner | In game: tabs, buttons, scroll bars and drop-downs work, in and out of combat; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected). | 05 | OPEN | |
| 06.2 | product-owner | In game: each custom-art window looks right and works: the flight master's map (routes still drawn), the guild log, guild control, the guild bank (also with the bags part on), the calendar and its event dialogs, achievements (banner above kept), the group finder's three pages (one backdrop, no darker stacking), the game menu with its pooled buttons. | 06 | OPEN | |
| 05.2 | product-owner | Choose the portrait style: the game's portrait kept as it is, or in the HaploBox style (a square icon with our edge) where the window allows. | 05 | DONE 2026-12-12: square, in the HaploBox style; moves to the Own windows plan with the windows it applies to (D005). | |
| G.1 | product-owner | Gate: with every group on, open each skinned window in and out of combat and compare with the same attempt unskinned; the pass is no new blocked action or taint from the skin. | §7 | OPEN | |
| G.2 | product-owner | Gate: play the branch in game (junction pointed at the worktree) and confirm no regression. | §7 | OPEN | |
| G.3 | product-owner | Gate: merge all-in-one to main when satisfied. | §7 | OPEN | |

## 00.9 design questions (answered 2026-12-11, D002)

1. Quest windows: fold the quest windows part into the one Window look part as one more group, or keep it its own part?
2. Default: is every group off until you have checked it in game (as the quest windows are), or on?
3. Controls: skin only the window shell (edge, background, title), or also tabs, buttons, scroll bars and drop-downs (subject 05)?
4. Portrait (the round picture at the top left): keep it, or hide it?
5. Custom-art windows (achievements, calendar, guild bank, guild log, vanilla group finder, flight master, guild control, game menu): skin each, or leave them as the game draws them?
6. Auction house: leave it to TSM (not skinned), or skin it too?
7. Bank: skin the game's bank window only while the Bags part is off (the Bags window replaces it otherwise)?

The in-game open checks are box 00.10 above.
