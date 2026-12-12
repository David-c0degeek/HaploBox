# Manual actions (Own windows plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 00.9 | product-owner | Confirm the window order (plan §3: 01 clock and add-on list, 02 character information tabs, 03 spellbook, 04 gear, inspect and socketing, 05 mounts, pets and toys, 06 talents, 07 trainer, NPC dialog, merchant and loot, 08 macros, books, dressing room and game menu, 09 social, 10 the rest) and the keep-skinned list (plan D002), or say what to move. | 00 | DONE 2026-12-12: owner "yes" (order and keep-skinned list as proposed) | |
| 00.10 | product-owner | In game: `/dump C_SocialUI.IsSystemEnabled()`; paste the answer. | 00 | DONE 2026-12-12: true (SocialUIFrame) | |
| 01.2 | product-owner | In game, on one toon: (1) `/console taintLog 1`, then `/reload`. (2) One method per UI session: type `/reload`, then the command, then open the windows listed; after each opening wait a second, then close it with Esc (say if one Esc press is not enough or a window looks wrong). `/hb takeprobe none`, then `hide`, `hidepanel` and `park` (each after a /reload): press C, open Esc > AddOns, click the minimap clock, talk to an NPC with gossip, a quest giver and a vendor; then at a training dummy in combat press C. `/hb takeprobe unregister`: a gossip NPC and a quest giver (no window should open; walk away to end the talk). `/hb takeprobe register`: a vendor (a dark HaploBox stand-in box instead of the vendor window; Esc or a click closes it). `/hb takeprobe binding`: press C (the stand-in toggles), then C again in combat. (3) `/hb takeprobe off`, then log out. Claude reads the probe's log (each line names its method) from the SavedVariables and World of Warcraft/_forever_/Logs/taint.log. | 01 | OPEN | |
| 01.7 | product-owner | In game: the clock and the add-on list open as ours from every entry point (key, button, game menu, minimap clock); the game's window never shows; a game panel opened next sits where it should; Esc closes ours in one press; they work in combat; no new taint. | 01 | OPEN | |
| 02.6 | product-owner | In game: C and the micro button open our character window on every tab, with the square HaploBox portrait; each tab matches the game's data (compare through the game window button); watching a faction moves the XP bar; combat works; no taint. | 02 | OPEN | |
| 03.6 | product-owner | In game: P and the micro button open our spellbook; casting, dragging, flyouts and pet spells work; the Training and Spell Macros pages and click binding mode work; combat behaves as recorded; no blocked action or taint. | 03 | OPEN | |
| 04.6 | product-owner | In game: the gear tab, inspect and socketing work as the game's did; equip, swap, gear sets and titles work; combat behaves as recorded; no taint. | 04 | OPEN | |
| 05.6 | product-owner | In game: Shift+P and the micro button open our collections; mounts, pets and toys work; combat behaves as recorded; no taint. | 05 | OPEN | |
| 06.1 | product-owner | In game: run the spec switch probe; paste the result. | 06 | OPEN | |
| 06.4 | product-owner | In game: N opens our talents; learning, undo, apply and the spec switch work; no taint. | 06 | OPEN | |
| 07.5 | product-owner | In game: trainers, quest givers, vendors and loot open ours; quests with reward choices, vendors with special costs and TSM still work; no taint. | 07 | OPEN | |
| 08.5 | product-owner | In game: macros, books, the dressing room and the game menu open as ours from every entry point and work; no taint. | 08 | OPEN | |
| 09.6 | product-owner | In game: the guild bank, guild view, friends, calendar and channels open as ours and work; no taint. | 09 | OPEN | |
| 10.1 | product-owner | In game: the heirloom and mail attach probes; paste the results. | 10 | OPEN | |
| 10.7 | product-owner | In game: heirlooms, appearances, mail, trade, stable, flight list and quest log list open as ours and work; TSM's mail still works; no taint. | 10 | OPEN | |
| G.1 | product-owner | With every own window on: open each in and out of combat, from every entry point; no blocked action or new taint compared with the game's window. | gate | OPEN | |
| G.2 | product-owner | Play the branch in game (junction pointed at the worktree) and confirm no regression. | gate | OPEN | |
| G.3 | product-owner | Decide when `all-in-one` is merged to main. | gate | OPEN | |
