# 05 - Built Parts That Wait For A Check

## Goal
Everything already built is seen working in game once, and what fails is fixed.

## Boxes
- [ ] **05.1** (product-owner) **In part 2026-12-24: a holiday still runs, so /hb holidays waits; the Darkmoon Faire site was not named.** `/hb holidays` once with no event running; and which Darkmoon Faire site is up this month.
- [ ] **05.2** (agent) Darkmoon Faire site by month from 05.1. Until then its quests show at no site.
- [x] **05.3** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3).** Event quest givers show during their event and not after; the escorts that were hidden show.
- [x] **05.4** (product-owner) **Answered 2026-12-24: "Escort so far so good".** Escort: with "Say Yes" on, each follower joins without a click, or chat says the game refused.
- [ ] **05.5** (product-owner) **In part 2026-12-24: "BugSack and Buggrabber are uninstalled ... error window seems to work fine". A blocked action reaching the leader's window with its count was not reported; it waits for one to happen.** Error window, with BugSack and !BugGrabber gone or disabled: a test error, a blocked action and a follower's error show in the leader's window with the right counts.
- [x] **05.6** (product-owner) **Answered 2026-12-24: "All good." (one answer to the item's five steps).** **In part 2026-12-24: "Send to team buffs works"; Accept and Undo on the follower were not named and stay asked.** Buff watch: the leader sends it; popup, Accept and Undo on a follower.
- [x] **05.7** (product-owner) **Answered 2026-12-24: "All good." (one answer to the item's five steps).** Enemy players: the small window, sized in unlock mode, right-click on a row.
- [x] **05.8** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3), given for the item as a whole; its single steps were not reported one by one.** Interact glow. Seen working 2026-12-22: herbs, ore and the bobber. Left: a chest and a quest object; dim, flash and grey; a few effects; still glowing after a long session; nothing left changed after switching it off and /reload.
- [x] **05.9** (product-owner) **Answered 2026-12-24: "all seems okay now" (E3), given for the item as a whole; its single steps were not reported one by one.** Gathering tooltips. Seen working 2026-12-22: the skill information is right. Left: a beast; both display modes; any herb, ore vein or beast without the line; whether an ore vein or a beast still gives points when green.
- [x] **05.10** (product-owner) **Answered 2026-12-24 (D4): "good!" (one answer to the item's eight steps).** Team frame: a row for a group member outside the team, and each row part's switch.
- [x] **05.11** (product-owner) **Answered 2026-12-24: "good".** Incoming heals: a light segment after the health while a heal is cast, in and out of combat.
- [ ] **05.12** (agent) Fix what 05.1 to 05.11 and 05.14 find.
- [x] **05.13** (agent) The enemy players window shows by default in the Main view, with a button above the team frame that shows or hides it.
- [x] **05.14** (product-owner) **Answered 2026-12-24: "All good." (one answer to the item's five steps).** The enemy window shows after `/reload` in the Main view; the skull above the team frame hides and shows it, in and out of combat; the choice holds over `/reload`.
- [x] **05.15** (agent) Quartermasters among the town service pins, on the minimap and world map.
- [x] **05.16** (product-owner) **Answered 2026-12-24: "All good." (one answer to the item's five steps).** Quartermasters switched on under Town services: in a capital their pins stand at the right NPCs.
- [x] **05.17** (agent) **Built 2026-12-24 on the owner's request: "add an icon on the team frame to show who is getting ressurrected".** The team frame shows the game's resurrection icon in place of the health text on a group member someone is resurrecting, in every view; its own switch (on by default), `/hb frame rez`. It shows what the game reports (UnitHasIncomingResurrection, on INCOMING_RESURRECT_CHANGED): not who casts it, and not a soulstone or a spirit healer.
- [ ] **05.18** (product-owner) The resurrection icon seen in the game: it draws at the size of the health text, on the right member, while the cast runs, and the usual text is back afterwards; also what shows when the resurrection is cast in a fight (Your-Checks.md D6).

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-22, 1: 05.8 and 05.9 in part. Owner in game: "node/herb/bobber glow works great. tooltips show proper profession info."
- 2026-12-22, 2: 05.13. Owner: "enemies should display by default, and have a toggle button above the party frame". Followers start with the window hidden, as the meters and the quest tracker do. Each view keeps its own choice, and Esc leaves the window open.
- 2026-12-22, 3: 05.15. Owner: "Quartermaster tracking in minimap?", then "yes" and "all". QuestieDB's Forever data has them by title, by name (Argent Dawn) and as battleground supply officers; cloth quartermasters count too, hostile mobs with the name do not.
- 2026-12-24: to D5 in Your-Checks.md (buff watch Accept and Undo on a follower; the small enemy window; the skull button; quartermaster pins; a follower's blocked action shown on the leader) the owner answered "All good." 05.6, 05.7, 05.14 and 05.16 are ticked on that. The fifth step cannot be forced and was not named; it stays in the file's "Later" table until one is seen.
- 2026-12-24, 4: 05.17. Owner, in chat: "add an icon on the team frame to show who is getting ressurrected". Built in the function that paints the row's health text, so nothing is kept between paints and the "dead" text comes back by itself; a first design with a texture at the right end of the bar was dropped because it sat on that text. Verified by tests only (written first; mutations fail): the member the game names and no other, a health event keeps it, the switch, all three views, dead to icon to dead, nothing for a hidden, failing or not-true answer, `/hb frame rez` and the help line. Full run: exit 0, lint 0 warnings, 2437 of 2437. Not seen in the game: whether the atlas RaidFrame-Icon-Rez draws inside a text on Forever, and what the game answers in a fight; 05.18 is the owner's look.
