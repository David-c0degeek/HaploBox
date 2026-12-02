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
- The game loads D:/repos/HaploBox (main) through a junction. It is never edited by the agent. Tag `v0.9.0` is the rollback point. `all-in-one` is merged into main only when the owner decides.

## Plan table

| # | Plan | Replaces / covers | Status | Closing commit | Hindsight summary |
|---|---|---|---|---|---|
| 1 | Foundation: module system, style kit, options window, unlock mode, profiles and layout sharing | EllesmereUI core, options panel and unlock mode (ideas); HaploBox's own settings and layout share | ACTIVE: docs/plans/Foundation-Plan.md | | |
| 2 | WoWWindowKit link | Team layouts with window slots (EllesmereUI layout sets plus WoWWindowKit slot sizes) | PLANNED | | |
| 3 | Combat | Clique (click-casting), Decursive (dispels), Details (damage meter, via C_DamageMeter), GTFO (warnings), Water Dispenser (mage water for the team) | PLANNED | | |
| 4 | Inventory | Syndicator features (item locations: bags, bank, mail, auctions, equipped, gold, currencies; team sync across the five accounts and own-account alts; tooltip owner lines as in concept/itemlocationss.webp; search window; then merging every account's item data on disk through WoWWindowKit, after this plan defines the versioned format), Bagnon/BagBrother (one-bag window, bank, offline view, EllesmereUI look), DeleteCheapestItem, Faster Loot | PLANNED | | |
| 5 | Frames & bars | EllesmereUI unit frames (player, target, target of target, focus, party, raid), action bars, cast bars, auras, resource bars; Myslot | PLANNED | | |
| 6 | Screen info | Minimap with stats bar and system buttons (MBB), chat (EllesmereUI chat look), data bars, Leatrix Plus and Leatrix Maps features | PLANNED | | |
| 7 | Questing | Questie (quest helper), Zygor (guides, plus a multibox-friendly-quests mode), What's Training, Forever Dungeon Journal, AtlasLoot, LegacyTracker | PLANNED | | |
| 8 | World | RareScanner, NodeSight, Spy, BugSack | PLANNED | | |
| 9 | Boss timers | BigWigs/LittleWigs, maybe kept as they are | LAST | | |

Kept as separate addons: TradeSkillMaster, Nova Instance Tracker, Wowhead.

## Notes carried into later plans

- **Multibox visuals (owner, 2026-12-02), discuss and brainstorm with the owner before designing:** follower toons get a very minimal UI with no clutter (no quest display and similar). Healers get a special, larger party frame that is easy to click. The leader view comes up in the same talk. Touches Foundation profiles (05.1 starts with this talk), the WoWWindowKit link (window slots per role) and Frames & bars.

- **Inventory:** Forever has no warband bank. The bank is CharacterBankTab_1..9 and the keyring is bag -1.
- **Inventory, sync privacy:** inventory digests, requests and chunks go only to accepted team peers who are currently grouped, as addon whispers. The check is repeated at send and at receive, so an outsider in a mixed party receives no inventory packet.
- **Inventory, data ownership:** each toon is authoritative for the characters its own WoW account owns.
- **Questing, multibox mode:** show shared-credit quests and flag escort steps. Turn off auto-accept on escort steps that one toon could start before the others reach them. Low travel is not required.
- **WoWWindowKit and Inventory:** the on-disk merge of item data belongs to the Inventory plan (downstream of its versioned format), not to the earlier WoWWindowKit link plan.
- **WoWWindowKit link:** D:/repos/WoWWindowKit is a separate repository. Decide its branch or worktree, and how the pair session may write there, before that plan starts.

## Refactor backlog

Items raised by a plan's hindsight about earlier work. Each is pulled into a plan, deferred with a reason, or dropped with a reason. Never deleted.

| ID | Raised by (plan, date) | What and why | Affects | Status | Resolved in |
|---|---|---|---|---|---|

## Program decision log

Decisions that outlive a single plan. Plan-local decisions stay in the plan.

| ID | Date | Decision | Rationale |
|---|---|---|---|
| P001 | 2026-12-02 | Own addon (HaploBox), not EllesmereUI | Own code and control, multibox-first, EllesmereUI too heavy and has gaps on Forever |
| P002 | 2026-12-02 | One addon folder with an in-addon module registry; module on/off applies after /reload | One junction; hooks cannot be undone; KISS |
| P003 | 2026-12-02 | Work on branch `all-in-one` in worktree D:/repos/HaploBox-dev; `v0.9.0` is the rollback point | The owner keeps playing main through the junction |
| P004 | 2026-12-02 | Plan order: foundation (options window and styles first), WoWWindowKit link, combat, inventory, frames & bars, screen info, questing, world, boss timers last | Owner: the options window is used from the start, and styles set how everything looks, tooltips included; the WoWWindowKit link is made from the start, so it comes before combat |

## Program lessons

Lessons that outlive a plan, each ending with its origin commit.

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-02 | Program created; first plan (Foundation) written | owner + Claude |
| 2026-12-02 | Multibox visuals per role noted for discussion (minimal followers, large healer party frame) | owner |
| 2026-12-02 | WoWWindowKit link moved before Combat (now plans 2 and 3): the link should be made from the start | owner |
