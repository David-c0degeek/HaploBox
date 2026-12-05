# HaploBox all-in-one program

The persistent plan of plans. HaploBox grows from a multibox team helper into the owner's single UI addon for WoW Forever, one plan at a time. This file is kept for the whole program: it shows what each plan delivered and what comes next. It also holds the decisions and lessons that outlive a plan, and the refactors that later work calls for. Each plan's own files in `docs/plans/<name>/` are disposable; anything worth keeping lands here at that plan's close-out.

The addon index in D:/repos/HaploBox-refs/index lists every installed addon, what it does, its licence and its overlaps.

## How the program runs

1. **One plan at a time**, in the order of the plan table. A plan is written with the c0degeek `plan-from-template` skill as `docs/plans/<Name>-Plan.md` plus `docs/plans/<name>/`, and run in a Claude Code + Codex pair session on branch `all-in-one` in the worktree D:/repos/HaploBox-dev.
2. **Captain Hindsight per subject.** Each subject inside a plan closes only with a Captain Hindsight verdict `CLOSE` and the navigator's AGREE.
3. **Program close-out per plan.** When a plan passes its gate, before its folder is archived:
   - Its row in the plan table gets status DONE, the closing commit, and a one-paragraph Captain Hindsight summary for the whole plan.
   - Lasting decisions move to the decision log below, and lasting lessons to the lessons list below.
   - Anything the hindsight says an earlier plan got wrong, or that this plan's work shows should be restructured, goes into the refactor backlog below. Nothing is silently patched.
4. **Before each new plan starts:**
   - Review the refactor backlog. Each open item is pulled into the new plan as a subject or box, deferred with a reason, or dropped with a reason.
   - Re-check the plan order against what the owner wants now.
   - Record any change in the change log.
5. **The owner can change anything at any time**: order, scope, a plan's content. Each change is a row in the change log.

## Rules for every plan

- Every module and every feature inside it can be switched off. A disabled module registers no events, hooks, frames, timers, comm kinds or slash words.
- Keep it simple and do not repeat code. Events, comms, saved settings, options, styles and slash words live once in the core.
- When several addons do the same thing, compare all of them and build on the best one. Code under all-rights-reserved licences is studied for ideas only. Syndicator and LegacyTracker source is never opened, because their licences forbid AI-derived use.
- WoW Forever only (Interface 16001).
- The game is meant to load D:/repos/HaploBox (main) through a junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox); on 2026-12-04 it pointed at D:/repos/HaploBox-dev instead, so check its target before an in-game check. D:/repos/HaploBox is never edited by the agent. Tag `v0.9.0` is the rollback point for the code; since P017 a rollback also needs the saved files from that time, because newer saved data is not read back by older code. `all-in-one` is merged into main only when the owner decides.

## Plan table

| # | Plan | Replaces / covers | Status | Closing commit | Hindsight summary |
|---|---|---|---|---|---|
| 1 | Foundation: module system, style kit, options window, unlock mode, profiles and layout sharing | EllesmereUI core, options panel and unlock mode (ideas); HaploBox's own settings and layout share | DONE (gate passed; awaiting owner sign-off) | 6e66565 (430/430 tests) | Every feature became a switchable module; one style kit, widget kit and settings window; unlock mode is the one way to move HaploBox frames; profiles per role (with leading profiles per role and starter profiles), sent between the team's accounts with a popup and undo. Worked well: owner checks after each step caught what tests could not (clipped text, close button, key repeat, per-account saves). Should have been seen earlier: each toon is its own account, so anything saved needs a way to reach the others; WoW's popups and window sizes need in-game checks. Open: main window detection on small windows (R004), one assembler for text sent in pieces (R001). |
| 2 | HaploBox Desk (was: WoWWindowKit link) | WoWWindowKit moves in as HaploBox Desk (desk/); main window detection; Desk knows the team; team layouts with window slots per role (EllesmereUI layout sets plus Desk slot sizes) | DONE (gate passed; owner signed off) | 5f078a0 (desk/test.ps1 and 431/431 addon tests) | WoWWindowKit moved in as HaploBox Desk with its history and the old repo is archived; profiles follow Desk swaps; Desk reads the HaploBox team read-only and places windows by role (leader main, healer slot, others by account key) only for a confirmed team. Worked well: owner checks on real windows caught what tests could not (installer location, Settings-first launch, the meaning of "team order"); Codex reviews found the recovery holes in the migration and the team-agreement rule. Should have been seen earlier: a test copy of an app with first-start migration touches the real machine; restate ordering rules with real names. Open: WoW DX12 device recovery on swaps (R006, mitigated by equal follower slots). |
| 3 | Combat | Clique (click-casting on HaploBox and Blizzard frames), Decursive (dispels of every removable type), Details (damage, healing and threat meters, via C_DamageMeter), GTFO (warnings), Water Dispenser (water and food for the team); the big healer frame | DONE (gate passed; owner switched the five addons off) | 5c8416e (736/736 tests) | Six switchable modules replaced Decursive, Clique, Details, GTFO and Water Dispenser: a decurse bar on a secure header (also the Felhunter's cure), the healer frame grown out of Mini Heal, click-casting on HaploBox and Blizzard frames with a spellbook binding mode, team water and food with trades that fill themselves, hazard sounds on the client (also for followers, no messages), and meter windows that read the game's own meter with secret-safe painting, resize, undo and docking in unlock mode. Worked well: the owner's dungeon checks after each subject, the secret traps in the tests, and Codex reviews that found ordering and restore holes before they shipped. Should have been seen earlier: owner checks often named fewer things than the box listed (split them, as 04.4 did); a placement tool must show every frame, also switched-off ones (CH-MISS-1); a guard that refuses a repeated ask may mean "override" (CH-MISS-2). Open: R001, R003, R007; one "unit for this name" helper and one settings registry from the 2026-12-03 audit. |
| 4 | Inventory | Syndicator features (item locations: bags, bank, mail, auctions, equipped, gold, currencies; team sync across the five accounts and own-account alts; tooltip owner lines as in concept/itemlocationss.webp; search window; then merging every account's item data on disk through WoWWindowKit, after this plan defines the versioned format), Bagnon/BagBrother (one-bag window, bank, offline view, EllesmereUI look), DeleteCheapestItem, Faster Loot | IN PROGRESS (docs/plans/Inventory-Plan.md; refactor backlog first) | | |
| 5 | Frames & bars | EllesmereUI unit frames (player, target, target of target, focus, party, raid), action bars, cast bars, auras, resource bars; Myslot | PLANNED | | Owner 2026-12-03: Clique can go once HaploBox click-casting also covers Blizzard's unit frames (follow-up to Combat subject 03) |
| 6 | Screen info | Minimap with stats bar and system buttons (MBB), chat (EllesmereUI chat look), data bars, Leatrix Plus and Leatrix Maps features | PLANNED | | |
| 7 | Questing | Questie (quest helper), Zygor (guides, plus a multibox-friendly-quests mode), What's Training, Forever Dungeon Journal, AtlasLoot, LegacyTracker | PLANNED | | |
| 8 | World | RareScanner, NodeSight, Spy, BugSack | PLANNED | | |
| 9 | Boss timers | BigWigs/LittleWigs, maybe kept as they are | LAST | | |

Kept as separate addons: TradeSkillMaster, Nova Instance Tracker, Wowhead.

## Notes carried into later plans

- **Multibox visuals (owner brainstorm 2026-12-02, profiles are built for it):** followers that are not healers see their action bars and, when they can remove debuffs, a decurse bar (one button per team member, lit in the debuff's colour, one click casts the dispel). Healers get a bigger party frame: health only in class colour, big click targets, click-casting, dispel colours, range fade and aggro; a column by default, row or column, placed in unlock mode. Gatherers get a see-through full-screen minimap (always on, key toggle, never on the main window). Followers hide the quest tracker and keep the Lead button. A follower window can become the main window and then shows the leader view. Touches the WoWWindowKit link (window slots per role), Combat (decurse, click-casting) and Frames & bars.
- **Main-window minimap (owner, 2026-12-02: "I LOVE this"):** square minimap with the clock top left and zone name top centre, system buttons down its right side, an info bar below (bag slots, gold, durability, fps, latency) with coordinates above it, the player's buffs with timers to its left, tracking and calendar buttons. EllesmereUIMinimap is the closest reference (ideas only). Screen info plan.
- **Bags (owner, 2026-12-02):** EllesmereUIBags (one bag and bank window, offline view, keyring) joins Bagnon/BagBrother in the Inventory comparison.

- **Inventory:** Forever has no warband bank. The bank is CharacterBankTab_1..9 and the keyring is bag -1.
- **Inventory, sync privacy:** inventory digests, requests and chunks go only to accepted team peers who are currently grouped, as addon whispers. The check is repeated at send and at receive, so an outsider in a mixed party receives no inventory packet.
- **Inventory, data ownership:** each toon is authoritative for the characters its own WoW account owns.
- **Questing, multibox mode:** show shared-credit quests and flag escort steps. Turn off auto-accept on escort steps that one toon could start before the others reach them. Low travel is not required.
- **WoWWindowKit and Inventory:** the on-disk merge of item data belongs to the Inventory plan (downstream of its versioned format), not to the earlier WoWWindowKit link plan.
- **World, Spy (owner, 2026-12-04: "one of the best features"):** keep Spy's guild KOS sync, and extend it to the team: a kill-on-sight list shared with the guild and between the team's toons. Verify Spy's licence before reusing any of its code.
- **HaploBox Desk:** WoWWindowKit moves into this repository as desk/ with its history (owner, 2026-12-02); the old repository gets a pointer and is archived.

## Refactor backlog

Items raised by a plan's hindsight about earlier work. Each is pulled into a plan, deferred with a reason, or dropped with a reason. Never deleted.

| ID | Raised by (plan, date) | What and why | Affects | Status | Resolved in |
|---|---|---|---|---|---|
| R001 | Foundation, 2026-12-02 (cleanup audit P3) | Text sent in pieces is assembled two ways (Core joinText, ProfileShare.lua) with their own limits and timers; one bounded assembler in Core (the layout share and its third assembler were removed on 2026-12-03) | Core, ProfileShare | DONE in the Inventory plan, subject 03 (owner checks passed 2026-12-04) | 5df3225 |
| R002 | Foundation, 2026-12-02 (cleanup audit S2) | docs/unlocked.png shows the old drag bar; re-render for unlock mode | docs, README | DONE | the owner deleted the picture on 2026-12-03; its render step is gone |
| R003 | Foundation, 2026-12-02 | SetOption value checks should come from each settings item's choices (one list, not CHOICES plus the item) | Core, Options | DONE in the Inventory plan, subject 04 (owner checks passed 2026-12-04) | 9a1cc52 |
| R004 | Foundation, 2026-12-02 | Main window detection (GetPhysicalScreenSize) not yet shown to report a small window's own size; check before the follower UI relies on it | Profiles | RESOLVED: owner saw profiles switch on Desk swaps (GetPhysicalScreenSize reports the client window) | plan 2, subject 02 |
| R006 | Desk, 2026-12-02 (owner live swap) | A swap can trigger WoW's DX12 device recovery ("OutOfMemory: AllocDescriptors Failed", then "Device context was lost", GxRestart): the client stays up but restores its saved window size and frame. Seen 2026-11-15 and 2026-12-02. Ideas to test with the owner: equal follower slot sizes so moves between companion slots never resize (the 5-man profile has 348 vs 347 px), fewer simultaneous resizes per swap, or gxApi D3D11 on followers. Restart client is the recovery today | desk WindowManager, owner WoW settings | IN TEST: 2026-12-02 owner approved equal 680x348 follower slots (no 1 px gaps, no resize between follower slots) in the install settings and the 5-man default; D3D11 not chosen | |
| R007 | Desk, 2026-12-02 (Desk cleanup audit) | Desk cleanup from docs/cleanup-audit-2026-12-02-desk.md: test-only Native declarations and the RestartClock seam; one borderless rule, one dialog builder, one window picker; smoke title and launcher list; self-test out of the product exe; one way to assign windows; when to drop the WoWWindowKit migration and the WOB title pattern; split WindowManager; implementation.md history notes | desk | DONE in the Inventory plan, subjects 06-09 (owner checks passed 2026-12-04) | c544dd7, 4444d89, aeb9da1, 0e0bea2, 92c244c, f6d602e |
| R008 | Combat, 2026-12-04 (cleanup audit P1, P2 and the 2026-12-03 P3) | Party and raid unit loops still written by hand (Core.lua SetTeamFromGroup, Cast.lua teamTank, Hazards, Pets) and three "team members in my group" helpers in Core with different scopes: one set of group helpers in Core | Core, Cast, Hazards, Pets | DONE in the Inventory plan, subject 02 (owner checks passed 2026-12-04) | 8cfba62 |
| R009 | Combat, 2026-12-04 (cleanup audit P5) | "Is this a usable number" and clamp checks written six ways: one finite/clamp helper in Core | all modules | DONE in the Inventory plan, subject 02 (owner checks passed 2026-12-04) | 8cfba62 |
| R010 | Combat, 2026-12-04 (cleanup audit O2) | Core.lua grew to about 2100 lines; the team-list editing could move to its own file | Core | DONE in the Inventory plan, subject 04 (owner checks passed 2026-12-04) | 9a1cc52 |
| R011 | Inventory, 2026-12-05 (close-out sweep of subjects 10-18) | Four spellName copies (Auras, Dispels, Heals, Nodes; Heals and Dispels with secret and pcall checks, Nodes with none) and two "a part waits for /reload" checks (Options reloadPending, Profiles partsDiffer): one helper each in Core | Auras, Dispels, Heals, Nodes, Options, Profiles | DONE: HB.SpellName and HB.ModulesWaitReload in Core, 2026-12-05 | |
| R005 | Foundation, 2026-12-02 | The leader layout share (v1) still sends today's set; font, accent and Lead button position would need a v2 message | Share | DONE | the owner dropped the layout share for profile sharing on 2026-12-03 |

## Program decision log

Decisions that outlive a single plan. Plan-local decisions stay in the plan.

| ID | Date | Decision | Rationale |
|---|---|---|---|
| P001 | 2026-12-02 | Own addon (HaploBox), not EllesmereUI | Own code and control, multibox-first, EllesmereUI too heavy and has gaps on Forever |
| P002 | 2026-12-02 | One addon folder with an in-addon module registry; module on/off applies after /reload | One junction; hooks cannot be undone; KISS |
| P003 | 2026-12-02 | Work on branch `all-in-one` in worktree D:/repos/HaploBox-dev; `v0.9.0` is the rollback point (since P017 together with saved files from that time) | The owner keeps playing main through the junction |
| P005 | 2026-12-02 | Look: Fira Sans (shipped, OFL) or the game font; accent teal or class colour; status colours keep their meaning; HaploBox's own popups use the HaploBox question widget | Owner choices in Foundation |
| P006 | 2026-12-02 | Unlock mode is the only way to move HaploBox frames; each frame keeps its own saved position format | Owner choice in Foundation; layout share untouched |
| P007 | 2026-12-02 | Profiles: the saved settings are the profile Default (rollback to v0.9.0 reads them); profiles per role with starter copies, leading profiles per role, own pick per character; switches never in combat; some saved things belong to the account | Owner choices in Foundation |
| P008 | 2026-12-02 | Every toon is its own account: profiles reach the others only by sending (whispers to team members in the group), and the receiver accepts in a popup, with undo; positions travel as screen fractions | Owner choices in Foundation |
| P009 | 2026-12-02 | Profile strings are HaploBox's own plain text (HB1), checked by one schema; no serialisation libraries | Small data, enforceable limits |
| P010 | 2026-12-02 | HaploBox Desk lives in the HaploBox repository (desk/, .NET 10, history kept); it installs outside the AddOns folder; WoWWindowKit is archived | Owner: "bring it into HaploBox and give it a good name" (Desk plan) |
| P011 | 2026-12-02 | Desk reads the addon's SavedVariables read-only (except the item data, P019) with a data-only reader; a team counts only when every account agrees or the owner chose one; which toon plays on which Desk account is the owner's map, never guessed | Each toon is its own account and nothing on a window proves its account (Desk plan) |
| P012 | 2026-12-02 | Desk places windows by role only on a confirmed team: leader in the main slot, healer in the owner's slot, the others by account key; swaps send every toon back to its own slot; changes wait until swaps settle; off by default | Owner choices in the Desk plan |
| P013 | 2026-12-03 | The one-click rule (one hardware click or key = one action) is about multiboxing across toons; what a single-client addon does on its own toon (a trade that fills itself, as Water Dispenser does) is fine; accepting stays the player's click | Owner in the Combat plan |
| P014 | 2026-12-03 | HaploBox click-casting also owns Blizzard's unit frames while Clique is not loaded; earlier values are restored on release unless another writer changed them; Clique is retired | Owner in the Combat plan ("clique can still go") |
| P015 | 2026-12-03 | Combat values the game hides (secrets) only reach StatusBar values and SetFormattedText; no Lua compare, sort, sum or join on them; rows keep the client's order in combat; tests use traps that fail on any such use | Forever hides meter and health values from addons in combat (Combat plan probe) |
| P016 | 2026-12-03 | Warnings that the game can raise on its own (aura sounds on party tokens) use the client, not team messages, so they work in combat and instances where addon messages can be refused | Combat plan, hazard warnings |
| P017 | 2026-12-04 | No compatibility code until the first stable release: no saved-data migrations, old-format readers, version-mismatch handling between toons, or paths kept for one more release; supersedes P007's v0.9.0 rollback clause | Owner: "the only one using this addon is me. and i always use latest" |
| P018 | 2026-12-04 | Every open refactor-backlog item is finished before a new plan's feature work starts; test-only exports live under one HB.Test table | Owner at the Inventory plan start |
| P019 | 2026-12-05 | Desk writes one thing into the addon's SavedVariables: the item data (HaploBoxItems), copying each account's characters to the other accounts, only while no WoW client runs, replacing only that value's bytes, with a backup and a read-back; P011 still holds for everything else | Owner: the game rewrites the whole file at logout, so a write while a client runs is lost |
| P004 | 2026-12-02 | Plan order: foundation (options window and styles first), WoWWindowKit link, combat, inventory, frames & bars, screen info, questing, world, boss timers last | Owner: the options window is used from the start, and styles set how everything looks, tooltips included; the WoWWindowKit link is made from the start, so it comes before combat |

## Program lessons

Lessons that outlive a plan, each ending with its origin commit.

- Blizzard's UI source has a `forever` branch (Gethe/wow-ui-source) that matches the installed client build; check Forever behaviour there instead of retail docs or memory. (origin a8843b6)
- A feature that depends on another module must ask whether that module is running now (HB.GetModule(id).enabled), not HB.IsModuleOn(id), which is the choice saved for the next /reload. A pending switch otherwise offers actions whose frames do not exist yet, or hides working ones too early. (origin 0b42839)
- A "reload" test must not advance time past what the case needs; a default 5-second wait hid a wall-clock regression in share ids. Pin the clock (reloadUI(0) plus a same-second assertion) when the behaviour depends on time. (origin 0b42839)
- In Lua 5.1, `a and obj:Method()` keeps only the first return value. Read multi-value APIs such as GetFont in a separate if block, and give test stubs non-default sizes and flags so the loss shows. (origin 9a39d01)
- The game reuses tooltip line strings with other font objects. A restore cache must record the newest base face whenever the face on the line is not ours, restore only while ours is still applied, and then forget the record. (origin 9a39d01)
- A mouse-enabled frame (a drag header) at the same frame level as a sibling button can take the button's clicks; templates such as UIPanelCloseButton hid this by sitting higher. Put small buttons on the frame that takes the mouse, or raise them. (origin b7cc8d6)
- One-pixel border textures on frames at fractional positions lose a side to pixel-grid snapping; draw them with SetSnapToPixelGrid(false) and SetTexelSnappingBias(0). (origin b7cc8d6)
- WoW sends one OnKeyDown per key press and no repeats while the key is held; a held-key action needs its own timer (OnUpdate) that stops on OnKeyUp. (origin 8efe6f0)
- When a change removes a control, list everything else that control's frame carries before asking the owner (the drag bar also held Send team). (origin 8efe6f0)
- Every toon of the team is its own game account, so anything saved (profiles, settings) exists only on the toon where it was made; plan how it reaches the others from the start. (origin 392ecda)
- GetPhysicalScreenSize on WoW Forever reports the game window's own size, not the monitor's, so a toon swapped into Desk's main slot switches to the main-window profile and back. (origin 39f884d)
- A helper script copied into both the repository and an install folder gets run from the repository; make it find the install folder from either place. (origin 39f884d)
- Test a data-agreement rule on the owner's real files before review: HaploBox accounts learn roles at different times, so "all role sets equal" called five matching accounts disputed. (origin 8bb642f)
- A smoke test that starts a fresh copy of an app with first-start migration must seed its settings (and manage no real game process); otherwise it migrates from, or moves, the real machine's setup. (origin 5a9bfd7)
- "In team order" was read as the addon's list order; the owner meant the account keys. Restate an ordering rule with the owner's real names before building it. (origin 6b43ef4)
- Desk can start with Settings open (Settings.cmd): anything it discovers on its timer must not depend on windows already being assigned to slots. (origin 6b43ef4)
- A readiness probe must respect the same limits as the feature: registering an aura sound is only allowed out of combat, so a probe has to split registering (out of combat) from observing (in combat). (origin 33dc0ff)
- A plan decision ID slipped into a code comment and survived four review rounds, because reviews read the behaviour, not the comments. Grep shipped files for plan labels before each review request, not only at the gate. (origin 6487e20)
- Unlock mode previewed only the frames in use, so a frame switched off could be dragged but had no frame to keep its place. A placement tool must show every frame the player may place, whatever its on/off state. (origin 5c8416e)
- An owner's "good" often covers fewer things than the check listed; split the unnamed parts into their own check instead of ticking the whole box. (origin 5c8416e)
- The tooling research recorded lint as "n/a for Lua" although luacheck is the standard Lua linter; unused locals and a dead flag then reached the audit. Research must name each stack's standard quality tools (linter, formatter, static checks) and propose them even when the repository has none. (origin 5c8416e)
- Step reviews read the diff, so duplicated helpers and functions left without callers only showed in whole-repo audits. Each review request now carries a reuse and orphan check, and each piece of work ends with a quick sweep of the files it touched (docs/code-rules.md). (origin 5c8416e)
- The priest's class colour is white; a "class colour" test on a priest looks like no colour. Pick a coloured class or teal for visual checks. (origin 392ecda)

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-02 | Program created; first plan (Foundation) written | owner + Claude |
| 2026-12-02 | Multibox visuals per role noted for discussion (minimal followers, large healer party frame) | owner |
| 2026-12-02 | WoWWindowKit link moved before Combat (now plans 2 and 3): the link should be made from the start | owner |
| 2026-12-02 | Foundation plan passed its gate (cleanup audit in docs/cleanup-audit-2026-12-02.md); decisions P005-P009, lessons and backlog R001-R005 added; owner: final check first, merge to main not yet | owner + Claude |
| 2026-12-02 | Foundation signed off and merged to main (0177e49). Plan 2 renamed HaploBox Desk: WoWWindowKit moves into HaploBox (owner: "bring it into HaploBox and give it a good name"); backlog R004 pulled into it | owner + Claude |
| 2026-12-02 | HaploBox Desk plan passed its gate (Desk cleanup audit in docs/cleanup-audit-2026-12-02-desk.md); decisions P010-P012, lessons and backlog R006 added; owner signed off and merged to main | owner + Claude |
| 2026-12-04 | Combat plan passed its gate (cleanup audit in docs/cleanup-audit-2026-12-04.md); decisions P013-P016 and lessons added; the owner switched off Decursive, Details, GTFO, Water Dispenser and Clique; all-in-one merged to main earlier the same day on the owner's word | owner + Claude |
| 2026-12-04 | Inventory plan started (docs/plans/Inventory-Plan.md). Owner: order unchanged; every open backlog item (R001, R003, R007-R010) pulled in before the features; test-only exports all move to HB.Test now; Desk R1 test exe, R2 Controls and tray only, R3 and R5 removed; Hazards sound migration and layout-share leftovers removed; no compatibility code until the first stable release (P017, P018); decurse and meter in-game checks passed | owner + Claude |
