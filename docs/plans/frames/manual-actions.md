# Manual actions (Frames plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 01.3 | product-owner | In a group in game: team frame, click-casting, decurse colours, pet bars and indicators behave as before. | 01 | DONE 2026-12-06 | |
| 02.4 | product-owner | Switch the Unit frames part on (Settings > Parts on or off, /reload). In game: the four unit frames show the right units in and out of combat, menus and click-casting work, no blocked-action message; part off and /reload brings Blizzard's back. | 02 | DONE 2026-12-06 | |
| 03.0 | product-owner | Probe in game: in combat, can addon code feed UnitCastingDuration / UnitChannelDuration into SetTimerDuration (cast and channel)? Player cast sampled 2026-12-06, target cast and target channel 2026-12-07: all work. | 03 | DONE 2026-12-07 (target channel in combat: read ok, bar ok; channel bar seen draining) | |
| 03.3 | product-owner | In game: casts, channels and interrupts on the player, target and focus bars; Blizzard's cast bar gone while on. | 03 | DONE 2026-12-07 (casts and channels fill or drain in combat, pushback, interrupt flash, the game's cast bars hidden) | |
| 04.3 | product-owner | In game: your buff and debuff windows, the block under the player frame, and the target's and focus's auras all show icons; auras, timers and stacks match the game's; right-click cancels the buff clicked, in and out of combat, also while buffs change (no other buff goes); tooltips show; a new target or focus shows its own auras at once. | 04 | DONE 2026-12-06 | |
| 05.3 | product-owner | In game: class resources match the game's on each class 00 names. | 05 | DONE 2026-12-06 | |
| 06.4 | product-owner | In a raid: rows, click-casting and decurse colours work; no blocked-action message; no frame-rate drop with the raid frame on. | 06 | DONE 2026-12-06 | |
| 07.3 | product-owner | With Blizzard's bars still shown: HaploBox bars show the same actions, page with forms and stealth, bindings press them. | 07 | DONE 2026-12-06 | |
| 07.5 | product-owner | In a dungeon: bars, paging, pet and stance bars work in combat; the game's bars put away while their HaploBox bar is on and back when it goes off; the vehicle exit leaves an ordinary and a skinned vehicle and cuts a flight short, also in combat; in a skinned vehicle the micro menu stays on screen; part off and /reload brings Blizzard's back. | 07 | DONE 2026-12-07 (owner: dungeon and vehicle checks done; a key of a button left out of a shorter bar still casts) | |
| 08.4 | product-owner | Export on one toon, import on another; a team send accepted and undone; spells the receiver does not know are reported, not placed. | 08 | DONE 2026-12-07 | |
| 08.5 | product-owner | Switch Myslot off after the check. | 08 | DONE 2026-12-07 | |
| G.1 | product-owner | Gate: play the branch in game (dungeon, raid if possible) and confirm no regression and no taint; in a big raid (up to 40) in combat, no frame-rate drop the owner notices with the raid frame on (open from 06, PM-5). Owner 2026-12-07: big raid, no drop so far; follow-stop notices seemed a little late once, owner watching. | gate | DONE 2026-12-07 (owner after the dungeon and cast bar checks: "merge, go. all good."; no blocked action or frame-rate drop reported) | |
| G.2 | product-owner | Gate: decide whether to merge all-in-one to main. | gate | DONE 2026-12-07 (owner: merge; origin/main fast-forwarded to f9c13db, then to ed5e07c on the second "merge") | |
| G.3 | product-owner | §8 sign-off of the plan. | gate | DONE 2026-12-07 (owner: "yes") | |
