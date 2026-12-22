# Questing Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/questing/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
>
> Location note: the plan lives in `docs/plans/` (program rule, roadmap) instead of the template's `tasks/`.
>
> Terms, placeholder rules and box/slice/checkpoint definitions: c0degeek `plan-from-template` skill.

## Collaboration model

| Field | Value |
|---|---|
| Mode | `coordinated` |
| Primary owner | Claude Code (driver), paired with Codex (navigator) |
| Coordinator | same as Primary owner |
| Resume safety | required |
| Parallel branches | `no` |
| Notes | Pair session anchored at D:/repos/HaploBox-dev (review snapshot on). Remote: origin (github.com/David-c0degeek/HaploBox). Owner granted commit and push on branch all-in-one throughout these sessions (2026-12-02). The owner is product-owner for in-game checks and merges. |

Mode rules: see the skill. `coordinated` because in-game verification and merging are owner actions in `manual-actions.md`.

### Parallel work tracker

n/a (Mode is `coordinated`).

| Subject | Owner | Branch | Dependencies | Conflict-risk files | Status | Handoff notes |
|---|---|---|---|---|---|---|
| | | | | | | |

### Checkpoint gate

> A box is not truly done until the work can be resumed by someone else.
> A single checkpoint may cover several related boxes.

Before considering a box done:

- Update the box, subject Progress log, §5 tracker, and any affected §4
  decisions / lessons / manual actions.
- Run the relevant verification command from the §2 Verification-commands
  table, or record the exact blocker and reproduction command.
- **Behaviour verification:** for a box that changes runtime behaviour, exercise
  the changed flow end-to-end and record observed-vs-expected output in the
  Progress log — a green build/test exit code alone does not close it. A
  command-level gate can pass while the behaviour is wrong (a service that
  listens but isn't ready, a grader that never ran); drive the flow, don't just
  compile it.
- **Doc-currency:** if the box changed behaviour, architecture, commands, usage,
  configuration, setup, troubleshooting, or developer workflow, update every doc
  that depends on it in the *same* checkpoint — user- and developer-facing alike
  (see §6.16 for the full scope) — or record in the Progress log that none
  applied and why.
- **Reuse and orphan check:** before adding a helper, search the repo for one
  that already does the job and extend it; when something is removed or
  renamed, search for what lost its last user (callers, tests, stubs, docs,
  settings) and remove it in the same checkpoint; state both searches in the
  Progress log and in the review request (docs/code-rules.md).
- **Lint clean:** the Lint/format command passes with zero warnings.
- Commit the coherent checkpoint and push the branch. If the repo has no
  remote, record that once in the Collaboration model Notes and treat the
  local commit as the checkpoint.
- Adopting this plan does not grant commit or push permission: checkpoint
  commits and pushes need an explicit grant that names the covered actions, or
  a per-action approval where the host or user requires one.
- Never rewrite pushed checkpoint history — no force-push, rebase, or reset
  of checkpoint commits.
- Keep commit messages, branch names, and PR titles/descriptions
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/questing/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 7 of the roadmap in docs/roadmap.md: Questing. HaploBox takes over the questing addons the team uses, as switchable parts in the HaploBox look, with a multibox mode: Questie (quest helper), Zygor (guides, plus a multibox-friendly-quests mode), What's Training, Forever Dungeon Journal, AtlasLoot and LegacyTracker (roadmap row 7; note "Questing, multibox mode": flag escort steps, no auto-accept on escort steps one toon could start before the others reach them, every follower on the same step before an escort starts; low travel not required; shared-credit marks dropped by the owner, D001).

**Scope (D001, owner 2026-12-09).** Nothing past subject 00 starts until every open refactor backlog item is done or deferred by the owner (D002, P018).

Subjects (build order: 02.1 first, then 01, then the rest by number):
1. Quest pickup and team share (01): HaploBox accepts (picks up) a quest offer that passes the pre-accept guard (02.1); the leader shares each quest it picks up with the team; followers accept the quests the leader shares. A finished quest is handed in at an NPC only with one reward or none and no money to pay; a reward choice is always the player's (D005); hand-in also acts while Zygor is loaded (D006). An NPC's quest with unknown flags that hands an item over is picked up too, not shared (D007). The leader's share and the followers' accept of it take a quest QuestieDB cannot classify too; only one known to start for the whole group is left out (D011). A modifier key skips. Pickup also acts while Zygor is loaded (D008, §6.27 exception); HaploBox cannot tell whether Zygor's auto accept is on without reading Zygor's data (§6.28), so both may act on one offer (owner check 01.5).
2. Team quests and escorts (02): first the pre-accept guard (02.1): an offer is accepted automatically only when it is known not to be an escort or party-accept quest; an offer that cannot be classified is left to the player; Quests.lua's existing accept of team-shared quests obeyed it (C_QuestLog.IsPushableQuest is no proof of escort status) until D011, which lets team shares take unclassified quests. Then which toons have, lack or finished each quest (feeds the tracker and the guides). Then escorts: an escort usually follows a turn-in, so before the leader starts one HaploBox shows whether every follower is on the same step (prerequisite turned in, escort not yet taken, in range). The leader confirms the followers' escort popup with one click only when every follower is ready, if the game allows it (to verify in 02); this is a new leader-triggered remote action decided by the owner (D001), not one of the actions docs/compliance.md already lists, and compliance.md is updated when it ships. Each follower's own click stays available, and is the only path if the client does not support or the harness and the owner cannot verify the leader's confirm. Shared-credit marks are not wanted (owner).
3. Quest tracker (03): HaploBox's own tracker with team progress; the game's tracker stays hidden while it is on.
4. Map pins and tooltips (04; needs the QuestieDB reader from 02.1, and 02.2 for its team layer): full Questie-style pins (givers, objectives, turn-ins) on the world map and minimap, and objective lines on tooltips, from the installed QuestieDB read at runtime (not copied), plus the team layer. Using QuestieDB as an optional source is a deviation from its own API docs, which ask for a hard dependency (CL/QuestieDB/docs/api.md:5-14); load order and the fallback when it is missing or of another contract version are verified before adopting it.
5. Training (05): What's Training's job (class spells each toon can learn now and at later levels, with cost) plus professions and recipes: what each toon can learn at its trainers and what it costs, and a per-toon summary on the leader ("Darkheart: 3 spells, 2 recipes, 1g 20s"). What's Training (MIT) data may be adopted with its notice; otherwise the game's trainer API.
6. ~~Dungeon journal and loot (06)~~: ABANDONED (D001): Forever Dungeon Journal stays installed; no loot browser.
7. Quest windows in the HaploBox look (07): the game's quest log, quest and gossip dialogs and Legacy window in the HaploBox style; no Legacy view of HaploBox's own. Every other game window (character, spellbook and the rest) is a new roadmap plan after this one (D004).
8. Guides with the multibox mode (08): HaploBox's own guide steps, generated at runtime from the installed QuestieDB (chains, levels, zones, coordinates), plus HaploBox's own hand-written fixes and routes where the generated order is poor; a multibox-friendly mode that keeps the team on the same step (escort steps as in 02). Zygor is ideas only; it is retired once the owner has checked the guides.
9. Quest-management place (09, D010): the team's quests managed in the game's quest log beside the world map: each toon's state on every quest, team actions (share, abandon on the team, escort readiness) and the guide's steps with a guide picker; no HaploBox window of its own (P031), a docked HaploBox panel only for what the log cannot take. The owner checks 02.5-02.7 and 08.7-08.9 wait for it.
10. Guide window (10, D012): a guide window of HaploBox's own beside the log's Guide page: dragged anywhere, the current step as clear directions (whom to talk to, what to kill or collect with progress, zone, coordinates and distance), Skip and the next steps, and on the leader the team's state on the step. It reads the same guide as the page and the tracker.
11. Dungeon guides (11, D013): a dungeon pick in the Guide picker; that dungeon's quests as the guide's steps (take each, what to do inside, hand in), generated from QuestieDB and kept on one step for the team.
12. Guide arrow and route (12, D014): HaploBox's own arrow to the current step's place (direction, distance, arrival) and a route of waypoints and flights for a far step; with the team each toon points at the leader's current step by its own way.

Out of scope: shipping a copy of any quest, loot or guide database HaploBox does not own (HaploBox's own hand-written guide fixes are its own content); Zygor guide content; a loot browser; a dungeon journal; anything that acts on more than one toon from one click beyond the leader-triggered remote actions the owner accepted (docs/compliance.md).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Quest pickup accepts a quest the player did not want | Quest log fills, the team chases a quest nobody chose | Its own switch; a modifier key skips; accept only; hand-in only from an NPC with one reward or none and no money (D005), never a reward choice; pickup and hand-in act beside Zygor by the owner's choice (D006, D008); the owner checks both with Zygor's auto accept on (01.5) |
| Escort and party-accept quests auto-accepted on one toon before the others arrive, or started while a follower is a step behind | The escort starts without the team; failed quest | The pre-accept guard (02.1) before any automation (01): auto-accept only an offer known not to be escort or party-accept (QuestieDB flag when installed); an unknown offer is left to the player; the followers' QUEST_ACCEPT_CONFIRM prompt is answered by the follower's own click, or by the leader's click only when every follower is on the same step and the client path is verified (02); tests for each path, Quests.lua's team-share auto-accept included |
| Reading the installed QuestieDB at runtime breaks when it updates, or loads after HaploBox | Pins or tooltips error or vanish | Proposed: optional dependency (a deviation from its docs, which ask for a hard one) with LibQuestieDB.RequireContract and a shape check, load order verified; the part reports what it could not read and stays off for that data; no copy of its data |
| Licence: GPL or proprietary code or data copied into the MIT addon | Licence breach | Adopt only MIT/permissive (What's Training) with the notice; QuestieDB read at runtime only; Questie, Zygor, Forever Dungeon Journal, AtlasLoot: ideas only (§6.20, §6.28) |
| A HaploBox part and the addon it replaces both act (two trackers, two auto accepts) | Double actions, confusion | Each part names the addon it replaces; while both are loaded the part says so and stays passive where both would act |
| Generated guide steps are in a poor order or point at the wrong place | The team runs back and forth | HaploBox's own hand-written fixes and routes override the generated order (08); the owner checks a zone run in game |

Rollback: every feature is its own switchable part; switching it off and /reload gives the game's (or the old addon's) behaviour back; main keeps the last merge until the owner merges again; the replaced addons stay installed until the owner has checked the HaploBox versions in game.

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, notes (Questing multibox mode), decisions, lessons, backlog (R017, R019 open) |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| docs/plans/archive/questing/research.md | Subject 00 findings with file:line evidence, proposed subjects, owner questions |
| docs/plans/archive/questing/pre-mortem.md | PM-* risks (PM-1..PM-5 for 01 and 02) with their Plan refs |
| D:/repos/HaploBox-refs/index (capabilities, inventory, usage, families) | What each reference does, licences, what the team has installed and set |
| D:/repos/HaploBox-refs/clones (Questie, QuestieDB, QuestieTrace, WhatsTraining, AtlasLootClassic) | Reference code and data (licences in research §1); AtlasLoot no longer needed (D001) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: quest log, quest frames, gossip, trainer, world map pins, Encounter Journal |
| Quests.lua, QuestTracker.lua, Gossip.lua, Vendor.lua (Train all), Nodes.lua (pins), Minimap.lua, WorldMap.lua, Items.lua | Existing code the subjects extend (research §2) |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings and the behaviour harness; baseline 1350/1350 at d2b8602 |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| In game | owner checks in manual-actions.md | Behaviour the harness cannot show |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/questing/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/questing/01-quest-automation.md` | Quest pickup and team share | 00, 02.1 (pre-accept guard) |
| 02 | `docs/plans/archive/questing/02-team-quests.md` | Team quests and escorts (02.0 and 02.1 before 01) | 00 |
| 03 | `docs/plans/archive/questing/03-quest-tracker.md` | Quest tracker with team progress | 02 |
| 04 | `docs/plans/archive/questing/04-map-pins.md` | Map pins and tooltips | 02.1 (the reader); its team layer (04.8) 02.2 |
| 05 | `docs/plans/archive/questing/05-training.md` | Training: class spells, professions and recipes | 00 |
| 06 | `docs/plans/archive/questing/06-dungeons-and-loot.md` | ~~Dungeon journal and loot~~ ABANDONED (D001) | — |
| 07 | `docs/plans/archive/questing/07-quest-windows.md` | Quest windows in the HaploBox look | 00 |
| 08 | `docs/plans/archive/questing/08-guides.md` | Guides with the multibox mode | 02, 03, 04 |
| 09 | `docs/plans/archive/questing/09-quest-management.md` | Quest-management place in the game's quest log | 02.2, 02.3, 08.4-08.6 |
| 10 | `docs/plans/archive/questing/10-guide-window.md` | Guide window | 08, 09.3, 09.4 |
| 11 | `docs/plans/archive/questing/11-dungeon-guides.md` | Dungeon guides | 08, 09.4, 10 |
| 12 | `docs/plans/archive/questing/12-guide-arrow.md` | Guide arrow and route | 08, 10 |

---

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan also graduates to the roadmap's Program decision log, cited in the Refs column.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-09 | Scope | Owner's answers to manual-actions.md 00.9: (1) quest pickup (accept) only, the leader shares with the team and followers accept the leader's shares; no turn-in, no reward choice (turn-in superseded by D005); (2) full Questie-style pins from the installed QuestieDB; (3) HaploBox's own tracker with team progress; (4) guides recreated: generated from QuestieDB plus HaploBox's own hand-written fixes and routes, with the multibox-friendly mode; (5) no shared-credit marks; (6) the leader confirms the followers' escort popup if the game allows it, and every follower must be on the same step first (an escort usually follows a turn-in); (7) class spells (What's Training's job) plus professions and recipes, with a per-toon cost summary on the leader (owner corrected an earlier "professions only" answer); (8) Forever Dungeon Journal stays: subject 06 abandoned; (9) no loot browser; (10) the game's windows, in the HaploBox look: quest windows here, the rest in a new plan (D004) | Owner's choice after research §8 | research §6, §8; manual-actions.md 00.9 |
| D002 | 2026-12-09 | Backlog before features | R017: _G.HaploBox is a macro API (owner); HB.CastCommand, HB.PrintRoleControls, HB.ToggleLoadout and HB.TeamDeathAction stay public, the other exports go local; done before subject 01. R019: the chat copy window and the spell macro window become HaploBox windows that keep their place and can be moved, also outside unlock mode (owner); done before subject 01. R006: stays deferred (owner), still in test | P018: backlog before a new plan's features | roadmap backlog, P027 |
| D003 | 2026-12-09 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as earlier plans | §6.19 |
| D004 | 2026-12-09 | Window look split | This plan styles the quest windows (quest log, quest and gossip dialogs, Legacy); every other game window (character, spellbook and the rest) gets the HaploBox look in a new roadmap plan after this one | Owner: "all windows should be in haplobox style"; keeps this plan to questing | roadmap plan 8, P028 |
| D005 | 2026-12-10 | Quest hand-in | HaploBox hands in finished quests at NPCs (own switch, Shift skips, passive beside Zygor): only from an NPC's window, only with one reward or none and no money to pay; a choice of rewards always waits for the player | Owner: the turn-in another addon did stopped working, "then we build it"; "do not auto pick rewards, user picks reward manually" | Quests.lua, docs/compliance.md |
| D006 | 2026-12-10 | Hand-in beside Zygor | Quest hand-in acts also while Zygor is loaded; pickup keeps its Zygor guard. If Zygor's own turn-in is on too, both act on the same window; HaploBox's steps run once per visit and a reward choice still waits | Owner, asked after the hand-in did nothing with Zygor enabled on every toon: "Hand in anyway" | Quests.lua, docs/compliance.md |
| D007 | 2026-12-10 | Item quests at NPCs | NPC pickup (detail, greeting, gossip) also accepts a quest whose QuestieDB flags are not known (0) when its starter hands an item over (sourceItemId > 0); a quest known to start for the whole group stays the player's; team share and the followers' accept of shares keep the strict guard; such a quest is not shared and chat says followers may need to accept it from the NPC | Owner: "quests that you get an item when you accept don't get auto accepted - fix"; e.g. quest 1243 (source item 5960, no flags) | Quests.lua, QuestDB.lua, docs/compliance.md |
| D008 | 2026-12-10 | Pickup beside Zygor | Quest pickup also acts while Zygor is loaded (the Zygor gate removed); Shift, the switch and the quest and team guards stay. If Zygor's own auto accept is on, both may act on one offer; the result is not verified and is an owner check (01.5) | Owner: "HaploBox's own quest pickup stays off while Zygor is loaded ... turn on haplobox" | Quests.lua, docs/compliance.md |
| D009 | 2026-12-10 | World map pins before the combat check | The owner's probe passed out of combat ("pin on map 1453 (in combat: no)", no error); the in-combat part was not reported. World map quest pins ship behind their own switch (questPinWorldMap), off by default; the owner switches it on for the in-combat check, now part of 04.9 | Owner: "keep working, only stop if you really need me"; PM-6 | QuestPins.lua, docs/plans/archive/questing/04-map-pins.md |
| D010 | 2026-12-14 | Quest-management place | A new subject 09, in Questing and not in Skins: the team's quests are managed in the game's quest log beside the world map: team columns (each toon's quest state), team actions (share, abandon on the team, escort readiness) and the guide's steps with a guide picker (zone, level range). No HaploBox window of its own (P031); a HaploBox panel docked to the log only for what the log cannot take, with its own decision row. The owner checks 02.5-02.7 and 08.7-08.9 wait for this place | Owner, 2026-12-14; the guide checks were deferred until the guide had a proper place and a choice of guides (owner chose steps and picker) | docs/plans/archive/questing/09-quest-management.md, roadmap P031 |
| D011 | 2026-12-14 | Team share of unknown quests | The leader's automatic share and the followers' accept of the leader's share take every quest except one QuestieDB knows starts for the whole group (party-accept or stay-alive flags); a quest QuestieDB cannot classify (no QuestieDB, no record, another contract, no flag mask) is shared and accepted. A quest whose ID cannot be read is not. NPC pickup keeps its guard (a known-safe record, or the item exception of D007); the leader's automatic share still skips an item quest. A failed share alerts as before. Supersedes the strict team-share guard of 02.1 and D007 | Owner, 2026-12-14: "some quests arent auto-sharing, even though when i manually press share it just works ... still try and share if questieDB doesnt know and then if it fails alert"; chose share and auto-accept. Risk accepted: an escort QuestieDB does not flag is accepted on the followers from a share; the escort itself still starts only through each follower's own confirm | Quests.lua, docs/compliance.md, PM-1 |
| D012 | 2026-12-15 | Guide window | A new subject 10: a draggable guide window in the HaploBox look (HB.Unlock.Window, position in the layout like every HaploBox window) with the current step as clear directions and the team's state on it, fully correct with the team. An addition: the quest log's Guide page (09.3, 09.4) stays. It replaces no game window, so P031 is kept | Owner, 2026-12-15: "we need to have a guide window draggable like zygor has, with clear directions ... in our style. and 100% working with team", then "i DO like the location of the guides tab in the map / quests so dont DROP that, the guide game window is an addition" | docs/plans/archive/questing/10-guide-window.md |
| D013 | 2026-12-15 | Dungeon guides | A new subject 11: a dungeon pick in the Guide picker; the dungeon's quests as guide steps (take, inside, hand in), generated from QuestieDB and team-aware like the zone guide | Owner, 2026-12-15: asked "what about guides themselves? like dungeon quest guides", then chose "Dungeon pick" over mixing them into the zone flow | docs/plans/archive/questing/11-dungeon-guides.md, roadmap notes |
| D014 | 2026-12-15 | Guide arrow and route | A new subject 12: HaploBox's own guide arrow (direction, distance, arrival) with a route of waypoints and flights for a far step | Owner, 2026-12-15: "also guide arrow like in zygor, best path, waypoints etc for guides" | docs/plans/archive/questing/12-guide-arrow.md |
| D015 | 2026-12-15 | The game's waypoint beside our arrow | While HaploBox's guide arrow is on, the guide does not set the game's user waypoint or super-track it (no game pin, no floating marker); a switch "Also use the game's waypoint", off by default, sets it as today. The guide clears only a waypoint it set itself | Owner, 2026-12-15, after asking what the installed guide viewer does (its own arrow; the game's waypoint only with an option off by default): "Like Zygor" | docs/plans/archive/questing/12-guide-arrow.md, PM-34 |
| D016 | 2026-12-15 | A follower's current step | With the team mode, a follower's guide window, tracker and arrow show the leader's current step first (with this toon's own progress on it), then the toon's own next steps; the leader sends its step, the follower keeps it only in the leader's group under the same lead with the team mode on | Owner, 2026-12-15: "Leader's step" | docs/plans/archive/questing/12-guide-arrow.md, PM-31 |
| D017 | 2026-12-15 | Walking ways for the guide arrow | The arrow follows walkable ways, not only a straight line: a crossings table per continent of HaploBox's own (shipped, plus crossings a toon walks through) for zone to zone, and learned paths inside a zone (points the toons walk on foot); straight only over a gap no source knows | Owner, 2026-12-15: "straight line is rough, can we have proper guide lines?", then "Both" (crossings table and learned paths) | docs/plans/archive/questing/12-guide-arrow.md, PM-35, PM-36 |
| D018 | 2026-12-15 | The shipped crossings table | No crossings table ships yet: there is no verified source of crossing coordinates, so none are made up. The arrow uses the crossings the account's toons walk; after the owner's play (12.5) the team's recordings ship as a table (12.6) | Owner, 2026-12-15: "agreed" | docs/plans/archive/questing/12-guide-arrow.md |
| D019 | 2026-12-15 | Dungeon steps and the arrow | A step done inside a dungeon points the arrow (and the guide's waypoint) at the dungeon's entrance from QuestieDB's dungeon table while the player is outside; inside the instance no arrow; the game's waypoint as D015 says (with the arrow part on, only with "Also use the game's waypoint"; with it off, as before). Navigation inside an instance would need the position worked out from the screen (the game's position calls are not used there by the addon that shows it), a subject of its own if wanted | Owner, 2026-12-15: "Outside the dungeon - arrow to dungeon. Inside the dungeon - no arrow" | docs/plans/archive/questing/11-dungeon-guides.md, PM-39 |
| D020 | 2026-12-15 | Which quests are a dungeon's | A dungeon is one of HaploBox's own list of 5-player dungeon areas with quests on WoW Forever (game facts); its other areas, name and entrances come from QuestieDB's dungeon table at runtime; a quest belongs to it by its area (zoneOrSort), and QuestieDB's RAID flag on a quest leaves it out. The game's quest tag is not used: it is known only once the game has the quest's data. Departs from 11.1's "whose tag says dungeon" | Agent, technical (owner: autopilot); measured on QuestieDB's Forever data: the dungeon table also holds raids, battlegrounds and the Deeprun Tram, and per-quest RAID flags are partial (Molten Core 2 of 7 quests) | docs/plans/archive/questing/11-dungeon-guides.md, PM-37 |
| D021 | 2026-12-17 | Escort Yes for the team built without the leader-side probe | The owner ran an escort with the team: readiness and the start worked, each follower clicked Yes itself (probe (b) not run). Owner: "i would LOVE if the leader could press yes for the followers". 02.6 is built without probe (b): the leader's own acceptance of the escort is the press (no extra button), each follower with escortYes on says Yes under 02.6's checks, and a refusal by the game is said in chat and left to the follower's click. The probe code is removed. Whether the game allows the Yes is settled by the owner's next escort (02.8) | Owner, 2026-12-17; 02.4-02.7 | 02.5-02.8 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/questing/00-tooling-research-and-readiness.md` | DONE: owner answered (D001); subject boxes and harness needs written | agent: 8; product-owner: 1 | yes |
| [x] | 01 | `docs/plans/archive/questing/01-quest-automation.md` | DONE 2026-12-11: owner check 01.5 passed | agent: 4; product-owner: 1 | yes |
| [ ] | 02 | `docs/plans/archive/questing/02-team-quests.md` | IN PROGRESS: 02.5 and 02.7 passed 2026-12-17 (escort worked, followers clicked Yes); 02.6 built 2026-12-17 (D021); owner check 02.8 next | agent: 6; product-owner: 2 | yes |
| [x] | 03 | `docs/plans/archive/questing/03-quest-tracker.md` | DONE 2026-12-11: owner check 03.2 passed | agent: 1; product-owner: 1 | yes |
| [x] | 04 | `docs/plans/archive/questing/04-map-pins.md` | DONE 2026-12-11: owner checks passed (04.21 last); seasonal givers and edge inset fixed at the close | agent: 16; product-owner: 5 | yes |
| [x] | 05 | `docs/plans/archive/questing/05-training.md` | DONE 2026-12-11: owner checks 05.4, 05.6, 05.8 passed | agent: 3; product-owner: 1 | yes |
| [x] | 06 | `docs/plans/archive/questing/06-dungeons-and-loot.md` | ABANDONED (D001) | none | n/a |
| [x] | 07 | `docs/plans/archive/questing/07-quest-windows.md` | DONE 2026-12-11: owner check 07.4 passed | agent: 3; product-owner: 1 | yes |
| [ ] | 08 | `docs/plans/archive/questing/08-guides.md` | IN PROGRESS: agent boxes and the close-out sweep done (2026-12-10); owner checks open: 08.7-08.9 (08.8 fixes what the 08.7 notes find; 08.9 retests those fixes); the quest-management place they waited for passed (09.5, 2026-12-15) | agent: 6; product-owner: 3 | yes |
| [x] | 09 | `docs/plans/archive/questing/09-quest-management.md` | DONE 2026-12-15: owner check 09.5 passed; hindsight CLOSE | agent: 5; product-owner: 1 | yes |
| [ ] | 10 | `docs/plans/archive/questing/10-guide-window.md` | IN PROGRESS: subject added 2026-12-15 (D012); 10.0-10.2 and 10.4 done; box 10.3 (owner) open | agent: 4; product-owner: 1 | yes |
| [ ] | 11 | `docs/plans/archive/questing/11-dungeon-guides.md` | IN PROGRESS: subject added 2026-12-15 (D013); 11.0-11.2 done (D019, D020); owner check 11.3 next | agent: 3; product-owner: 1 | yes |
| [ ] | 12 | `docs/plans/archive/questing/12-guide-arrow.md` | IN PROGRESS: subject added 2026-12-15 (D014); 12.0-12.4 done (D015-D018); owner check 12.5 next | agent: 6; product-owner: 1 | yes |

---

## 6. Cross-cutting principles

> These apply to every subject file. Violations are blockers, not nits.
> 1-11 are **trimmable defaults distilled from prior runs** — keep, cut, or
> trim each to what actually bites this plan. 12-17 are **structural** — the
> Checkpoint gate and §7 depend on them; keep them. Lift any others from
> `AGENTS.md` / `CLAUDE.md`. Principles 2-4 are **C#/.NET-specific** —
> drop them for a non-.NET plan. When cutting a principle, strike it
> (`~~...~~`) instead of deleting it so the numbering — and every `§6.x`
> reference in this file — stays stable. Never renumber.

1. KISS · YAGNI · CLEAN · SOLID · DRY (in that order when conflicting).
2. ~~*(C#, Desk)* One class per file for new Desk code.~~ (no Desk work planned)
3. ~~*(C#, Desk)* Nullable reference types stay as the project has them.~~ (no Desk work planned)
4. ~~*(.NET, Desk)* No new build warnings.~~ (no Desk work planned; if a subject touches desk/, desk/test.ps1 still runs)
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/archive/questing/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (D003): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed or reference addons implement, the subject's Integration analysis compares them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. What's Training is MIT (adopt with its notice); QuestieDB is read at runtime from the installed addon, never copied; Questie, AtlasLoot (GPLv2), Zygor (proprietary) and Forever Dungeon Journal are ideas only (research §1, §7; D001). Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/questing/pre-mortem.md (created by the first pre-mortem box: 02.0 with 01.1, then 04.1, 07.1 and 08.1); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** A HaploBox part that replaces an addon's feature names that addon; while both are loaded, only one acts (the part stays passive where both would, and says so). Exceptions (D006, D008): quest hand-in and pickup act beside Zygor by the owner's choice. The owner uninstalls a replaced addon only after checking the HaploBox version in game (manual action).
28. **Runtime data, not copies.** A quest database HaploBox does not own (QuestieDB) is read at runtime from the installed addon (version and shape checked) or not used; HaploBox ships no copy of GPL or proprietary data. AtlasLoot is not used (no loot browser, D001). Zygor and Forever Dungeon Journal are ideas only: neither their code nor their data is read, at runtime or otherwise (research §7). HaploBox's own hand-written guide fixes and routes are original content under the addon's MIT licence.

---

## 7. Gate review (run last; tick everything)

> Run only when §5 is fully ticked. §7 is the engineering gate the agent
> ticks; §8 is human acceptance that follows it.
>
> A row that records a number is derived after the last change to its inputs.
> A row that asserts a process was followed is checked against the artefacts
> that would show it.

- [ ] All §5 subjects done (or explicitly `ABANDONED` with a §4 row)
- [ ] Subject 00 completed, or explicitly waived/abandoned with a §4 row
- [ ] Build command from the §2 Verification-commands table passes with 0 errors and 0 new warnings
- [ ] Test command from the §2 Verification-commands table passes; coverage gate met if the repo enforces one
- [ ] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate)
- [ ] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a`
- [ ] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped
- [ ] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold
- [ ] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17)
- [ ] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete")
- [ ] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE`
- [ ] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit
- [ ] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion)
- [ ] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason
- [ ] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts
- [ ] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/questing/`, the plan filename `Questing-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/questing/`, `Questing-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/archive/questing/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/archive/questing/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/archive/questing/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] Every open refactor backlog item (R017, R019, R006) done, or deferred by the owner with a reason, before subject 01 started (D002, P018).
- [ ] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event or registry call); with the part off, the game's (or the replaced addon's) behaviour is back after /reload.
- [ ] A quest is handed in by automation only from an NPC with one reward or none and no money to pay, never with a reward choice (D005), and pickup follows D001; a quest QuestieDB knows is an escort or party-accept quest is never auto-accepted (D011: one it cannot classify may be, from the leader's share), and the leader's escort confirm acts only when every follower is on the same step (tests and an owner check).
- [ ] No GPL or proprietary code or data shipped: grep the addon for copied tables; runtime reads only (§6.28).
- [ ] No taint: with every new part on, the owner quests with the team, opens the map and the quest log in and out of combat with no "blocked action" message (manual-actions.md).
- [ ] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [ ] Branch `all-in-one` merged to main only by the owner's decision.
- [ ] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [ ] The owner uninstalled each addon a part replaced, after checking it, mirrored in manual-actions.md.
- [ ] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [ ] Plan handed to reviewer for §8 sign-off

---

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| | | | |

---

## Appendix: Captain Hindsight Prompt

> This appendix is embedded so copied plans are self-standing and do not depend
> on machine-local prompt files.

```text
You are now Captain Hindsight.

Review the completed subject, phase, box, or major plan section with hindsight.
Assume the work is already done, then identify what is clearer now than it was
before the work started.

Check specifically for:
- Scope drift or missed requirements.
- Spec deviations that need a Decision-log row (and whether the decision is
  durable enough to promote to the project's ADR / decision log).
- Lessons that should be recorded before context is lost.
- Tests that pin implementation details instead of observable behavior.
- Complexity, duplication, brittle design, or awkward naming that should be fixed now.
- Behaviour closed on a green build alone: a box marked done on a passing build/test exit code without the changed flow exercised end-to-end (observed-vs-expected output).
- Reuse missed or vision drift: new parallel code where existing code should have been extended, or a change that drifts from the project vision/ADRs (cross-check the subject's Integration analysis).
- Human-owned actions that need to be mirrored or resolved.
- Docs that drifted from shipped behaviour — user- and developer-facing alike (README, usage/HOWTO guides, CHANGELOG, API/command/config reference, architecture/onboarding docs, troubleshooting, examples, wiki, prompt/skill docs).
- If docs/plans/archive/questing/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
- Modularity: the module can be switched off and then registers no events, hooks, frames, comm kinds or slash words; no module hard-requires another.
- Licence and clean room: no code copied from all-rights-reserved addons; no Syndicator or LegacyTracker source opened.
- Plan references that leaked into shipped code, tests, comments, identifiers,
  commit messages, branch names, PR titles, or PR descriptions.

Before returning a verdict, confirm the claimed verification against the
artefacts: rerun the relevant verification command or cite its recorded output.
Cite recorded output only when it postdates the last change to its inputs;
otherwise rerun the command.

Return exactly these sections:

1. Keep: what was correct and should remain.
2. Fix before closing: concrete issues, missing tests, spec drift, plan hygiene, or design problems — cite the file, test, or commit for each item.
3. Record: decisions or lessons that must be added to the plan files.
4. Risk: anything still uncertain after verification.
5. Verdict: CLOSE or DO NOT CLOSE.

If the verdict is DO NOT CLOSE, list the smallest concrete actions needed before
the work can be closed.
```