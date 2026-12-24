# 05 - Built Parts That Wait For A Check

## Goal
Everything already built is seen working in game once, and what fails is fixed.

## Boxes
- [ ] **05.1** (product-owner) **In part 2026-12-24: a holiday still runs, so /hb holidays waits; the Darkmoon Faire site was not named.** `/hb holidays` once with no event running; and which Darkmoon Faire site is up this month.
- [ ] **05.2** (agent) Darkmoon Faire site by month from 05.1. Until then its quests show at no site.
- [x] **05.3** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3).** Event quest givers show during their event and not after; the escorts that were hidden show.
- [x] **05.4** (product-owner) **Answered 2026-12-24: "Escort so far so good".** Escort: with "Say Yes" on, each follower joins without a click, or chat says the game refused.
- [ ] **05.5** (product-owner) **In part 2026-12-24: "BugSack and Buggrabber are uninstalled ... error window seems to work fine". A blocked action reaching the leader's window with its count was not reported; it waits for one to happen.** Error window, with BugSack and !BugGrabber gone or disabled: a test error, a blocked action and a follower's error show in the leader's window with the right counts.
- [ ] **05.6** (product-owner) **In part 2026-12-24: "Send to team buffs works"; Accept and Undo on the follower were not named and stay asked.** Buff watch: the leader sends it; popup, Accept and Undo on a follower.
- [ ] **05.7** (product-owner) Enemy players: the small window, sized in unlock mode, right-click on a row.
- [x] **05.8** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3), given for the item as a whole; its single steps were not reported one by one.** Interact glow. Seen working 2026-12-22: herbs, ore and the bobber. Left: a chest and a quest object; dim, flash and grey; a few effects; still glowing after a long session; nothing left changed after switching it off and /reload.
- [x] **05.9** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3), given for the item as a whole; its single steps were not reported one by one.** Gathering tooltips. Seen working 2026-12-22: the skill information is right. Left: a beast; both display modes; any herb, ore vein or beast without the line; whether an ore vein or a beast still gives points when green.
- [ ] **05.10** (product-owner) Team frame: a row for a group member outside the team, and each row part's switch.
- [x] **05.11** (product-owner) **Answered 2026-12-24: "good".** Incoming heals: a light segment after the health while a heal is cast, in and out of combat.
- [ ] **05.12** (agent) Fix what 05.1 to 05.11 and 05.14 find.
- [x] **05.13** (agent) The enemy players window shows by default in the Main view, with a button above the team frame that shows or hides it.
- [ ] **05.14** (product-owner) The enemy window shows after `/reload` in the Main view; the skull above the team frame hides and shows it, in and out of combat; the choice holds over `/reload`.
- [x] **05.15** (agent) Quartermasters among the town service pins, on the minimap and world map.
- [ ] **05.16** (product-owner) Quartermasters switched on under Town services: in a capital their pins stand at the right NPCs.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-22, 1: 05.8 and 05.9 in part. Owner in game: "node/herb/bobber glow works great. tooltips show proper profession info."
- 2026-12-22, 2: 05.13. Owner: "enemies should display by default, and have a toggle button above the party frame". Followers start with the window hidden, as the meters and the quest tracker do. Each view keeps its own choice, and Esc leaves the window open.
- 2026-12-22, 3: 05.15. Owner: "Quartermaster tracking in minimap?", then "yes" and "all". QuestieDB's Forever data has them by title, by name (Argent Dawn) and as battleground supply officers; cloth quartermasters count too, hostile mobs with the name do not.
