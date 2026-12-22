# Frames Plan

> **Closed.** This plan is a record and no longer tracks work.

> **Disposable.** This plan and its `docs/plans/archive/frames/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
- Commit the coherent checkpoint and push the branch. If the repo has no
  remote, record that once in the Collaboration model Notes and treat the
  local commit as the checkpoint.
- Adopting this plan does not grant commit or push permission: checkpoint
  commits and pushes need an explicit grant that names the covered actions, or
  a per-action approval where the host or user requires one.
- Never rewrite pushed checkpoint history — no force-push, rebase, or reset
  of checkpoint commits.
- Keep commit messages, branch names, and PR titles/descriptions
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/frames/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 5 of the roadmap in docs/roadmap.md: Frames & bars. HaploBox draws its own unit frames (player, target, target of target, focus), cast bars, auras and class resource bars in the HaploBox look; the team frame grows to raids; HaploBox has its own action bars on the game's secure action buttons; and bars, key bindings and macros move between toons by a team send (popup with undo) or a text string, replacing Myslot. Owner choices, 2026-12-05: "Own frames", "Own bars", "Grow to raid", "Team send + string" (D001).

In scope, in build order:
1. Unit frame kit (01, refactor): the parts the team frame draws today (secure unit button, health and power bars with secret-safe painting, name and level text, click-casting hook, range fade, row hooks) become one kit every unit frame uses; the team frame behaves as before.
2. Player, target, target of target and focus frames (02) on the kit, placed in unlock mode; Blizzard's are hidden while the part is on.
3. Cast bars (03) for player, target and focus; Blizzard's player cast bar hidden while on.
4. Auras (04): player buffs and debuffs, target and focus auras, with the game's aura data (secret-safe).
5. Class resource bars (05): whatever WoW Forever's classes have beyond the power bar (combo points, druid mana in forms, others found in 00).
6. Raid (06): the team frame shows raid groups up to 40 with the same look and click-casting.
7. Action bars (07): HaploBox bars on the game's secure action buttons, same action slots and key bindings, paging, stance and pet bars, per-profile layout placed in unlock mode; Blizzard's bars hidden while on.
8. Bars, bindings and macros between toons (08): string export and import, and a team send with an accept popup and undo, replacing Myslot.

Out of scope: nameplates; the minimap, chat and data bars (Screen info plan); boss timers; anything that acts on more than one toon from one click (docs/compliance.md); a retail talent loadout (Forever has no talent loadouts in Myslot's sense; 00 confirms).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| The kit refactor changes the team frame the owner relies on | Rows, click-casting, decurse colours, pet bars break | Tests pin the team frame before the move; structure-only subject (§6.28); owner check |
| Hiding Blizzard's frames or bars taints secure code | "Action blocked" in combat, broken bars | Hide with the forever source's supported path, never in combat; taint check in game per subject; the part off gives Blizzard's back |
| Own action bars lose the owner's slots or bindings | Abilities missing in combat | Same action slots as Blizzard's (no copying of actions); bindings through the game's own binding names; owner check before Blizzard's bars are hidden |
| Secret values in combat break frames that compare health or power | Lua errors, wrong colours | P015: values only into StatusBars and SetFormattedText; secret traps in tests |
| Import overwrites bars, bindings or macros by mistake | Lost setup on a toon | Preview of what changes, accept per category, a backup taken before every import and an undo; nothing applied in combat |
| Raid sizes make the team frame slow or huge | FPS drop, frame off screen | Secure group header for raid; size and layout per profile; measured in 06 |

Rollback: every feature is its own switchable module; switching it off and /reload gives Blizzard's frame or bar back; main keeps the last merge until the owner merges again; Myslot stays installed until the owner switches it off after its check.

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, notes (multibox visuals: followers that are not healers see their action bars; healer frame), decisions P001-P020, lessons, backlog |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| D:/repos/HaploBox/concept/EllesmereUI (main checkout, read only): EllesmereUIUnitFrames, EllesmereUIActionBars, EllesmereUIRaidFrames, EllesmereUIResourceBars, EllesmereUI_AuraKit.lua | Ideas only (all rights reserved) |
| D:/repos/HaploBox-refs/index/families/myslot.md, clones/Myslot | What Myslot exports and how it imports (Apache-2.0) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: unit frames, cast bars, action bars and their hiding, secure templates, bindings, macros |
| docs/plans/archive/frames/research.md | Subject 00 findings with file:line evidence |
| docs/plans/archive/frames/pre-mortem.md | PM-* predictions and their guardrails (created at the first pre-mortem) |
| Addon Lua files (Party, Indicators, Auras, Dispels, ClickCast, Pets, Unlock, Profiles, ProfileShare, Style, Widgets) | Existing code |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build (addon) | `python tests/run.py` (compile step) | Lua 5.1 syntax of every TOC file |
| Test (addon) | `python tests/run.py` | 949/949 at 231ce7b |
| Lint/format (addon) | `python tests/run.py` (stage 0: luacheck, `.luacheckrc`) | zero warnings |
| Build and test (Desk) | `desk/test.ps1` | only if a subject touches desk/ |
| Plan-specific gate | Owner checks in game (taint, combat, raid) | manual-actions.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/frames/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/frames/01-unit-frame-kit.md` | One unit frame kit from the team frame | 00 |
| 02 | `docs/plans/archive/frames/02-unit-frames.md` | Player, target, target of target and focus frames | 01 |
| 03 | `docs/plans/archive/frames/03-cast-bars.md` | Cast bars | 02 |
| 04 | `docs/plans/archive/frames/04-auras.md` | Auras on the unit frames | 02 |
| 05 | `docs/plans/archive/frames/05-resource-bars.md` | Class resource bars | 02 |
| 06 | `docs/plans/archive/frames/06-raid.md` | The team frame in raids | 01 |
| 07 | `docs/plans/archive/frames/07-action-bars.md` | Action bars | 00 |
| 08 | `docs/plans/archive/frames/08-bars-between-toons.md` | Bars, bindings and macros between toons | 07 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-05 | Scope | Own unit frames (player, target, target of target, focus) with Blizzard's hidden while on; own action bars on secure action buttons; the team frame grows to raid; Myslot replaced by a team send plus a text string | Owner answers at the plan start ("Own frames", "Own bars", "Grow to raid", "Team send + string") | §1 |
| D002 | 2026-12-05 | Backlog before features | The only open backlog item, R006 (Desk DX12 recovery, IN TEST with the owner's equal follower slot sizes), waits on the owner's live swaps, not on code. Subject 00 research may start; no implementation subject (01-08) starts until R006 has its live result or the owner's explicit deferral recorded here. Owner, 2026-12-05: "Defer, start" (not settled yet; defer R006 and start the frames and bars work) | P018 | roadmap R006 |
| D004 | 2026-12-05 | Hiding Blizzard's frames and bars | Out of combat only: unregister the frame's events and reparent it to one hidden HaploBox frame (Blizzard buttons also get `statehidden`); never the Edit Mode-overridden Hide/SetShown; held off while Edit Mode is open; switching the part off and /reload gives them back | 00.4: every Blizzard frame and bar on camelot is an Edit Mode system with Lua Hide/SetShown overrides that re-lay out and can block in combat | 02, 03, 04, 06, 07; roadmap P021 |
| D005 | 2026-12-05 | Cancelling a buff | SUPERSEDED by D007. Requirement: the player's buff icons cancel by right-click only out of combat; in combat right-click never cancels. SecureAuraHeaderTemplate is classic only on camelot, so the cancel buttons are secure `cancelaura` buttons whose index is written only out of combat, and a secure state driver (`[combat]`) disables them in combat, so nothing insecure is written at combat entry. Mechanism unverified until the live combat-transition check (04.3) proves right-click cannot cancel a stale aura | 00.4; docs/code-rules.md (no secure changes in combat) | 04.2, 04.3 |
| D006 | 2026-12-05 | No libraries | Frames, bars and sharing are HaploBox's own code; LibActionButton-1.0 and oUF are not embedded | P001, P009; licences not confirmed (00.6) | all; roadmap P023 |
| D007 | 2026-12-05 | Cancelling a buff | Replaces D005 entirely. Right-click cancels a buff on HaploBox's buff row at any time, in or out of combat, like the game's own buff frame: the row's game aura buttons get `SetCancelAuraButtons("RightButtonUp")`, so the game cancels the exact aura shown (`C_UnitAuras.CancelAuraByInstanceID`); no index, no stale aura, no secure cancelaura buttons. Owner, 2026-12-05: "1" (behave like the game; the in-combat block was the plan's own rule, never asked for, and its click cover would have cost the tooltips in combat). A native buff or debuff frame is hidden only while its row was built and configured (Codex challenge #415) | Blizzard_AuraButton.lua 22-30, 90-104, 228-241; Codex #415-#418 | 04.2, 04.3; roadmap P023 |
| D008 | 2026-12-05 | Unit frames look | The unit frames' look is accepted for now (dark tone, 2 px border, shadow switches); a full visual styling pass for every HaploBox frame comes at the very end of the program. Owner, 2026-12-05: "good enough. well do a massive visual styling etc at the very end perhaps. for now, keep going." | owner in game, three rounds of screenshots | 02, 04; roadmap notes (visual styling pass) |
| D009 | 2026-12-06 | Two ways to put the game's frames away | D004's hide (Kit.HideBlizzard: events unregistered, reparented, back on /reload) stays for frames replaced for the whole session (unit frames, buff and debuff frames, combo frame). Frames that a live switch or state shows and hides again use Kit.ParkBlizzard: reparented only, events kept, given back at once when the switch or state turns (PartyFrame and CompactRaidFrameContainer with the team frame; the game's action bars per HaploBox bar). Both wait out combat and Edit Mode | the raid switch and per-bar switches must give the game's frames back without a /reload; events kept so the given-back frame works at once | 02, 06, 07; roadmap P021 |
| D003 | 2026-12-05 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as earlier plans | §6.19 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/frames/00-tooling-research-and-readiness.md` | DONE (Captain Hindsight CLOSE 2026-12-05, Codex AGREE) | agent: 8 | n/a |
| [x] | 01 | `docs/plans/archive/frames/01-unit-frame-kit.md` | DONE (Captain Hindsight CLOSE 2026-12-06) | agent: 3; product-owner: 1 | yes |
| [x] | 02 | `docs/plans/archive/frames/02-unit-frames.md` | DONE (Captain Hindsight CLOSE 2026-12-06) | agent: 3; product-owner: 1 | yes |
| [x] | 03 | `docs/plans/archive/frames/03-cast-bars.md` | DONE (Captain Hindsight CLOSE 2026-12-07) | agent: 2; product-owner: 2 | yes |
| [x] | 04 | `docs/plans/archive/frames/04-auras.md` | DONE (Captain Hindsight CLOSE 2026-12-06) | agent: 2; product-owner: 1 | yes |
| [x] | 05 | `docs/plans/archive/frames/05-resource-bars.md` | DONE (Captain Hindsight CLOSE 2026-12-06) | agent: 2; product-owner: 1 | yes |
| [x] | 06 | `docs/plans/archive/frames/06-raid.md` | DONE (Captain Hindsight CLOSE 2026-12-06) | agent: 3; product-owner: 1 | yes |
| [x] | 07 | `docs/plans/archive/frames/07-action-bars.md` | DONE (Captain Hindsight CLOSE 2026-12-07) | agent: 4; product-owner: 2 | yes |
| [x] | 08 | `docs/plans/archive/frames/08-bars-between-toons.md` | DONE (Captain Hindsight CLOSE 2026-12-07) | agent: 3; product-owner: 2 | yes |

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
10. **Lessons land in `docs/plans/archive/frames/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (D003): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed or reference addons implement, the subject's Integration analysis compares them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. EllesmereUI (all rights reserved) is studied for ideas only, never copied; Myslot is Apache-2.0 (reuse allowed with attribution, but HaploBox writes its own format, P009). Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/frames/pre-mortem.md (created when a subject runs its pre-mortem: at least 01, 06, 07 and 08); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** Blizzard's own unit frames, cast bars and action bars are hidden only while the HaploBox part that replaces them is on; switching the part off and /reload gives Blizzard's back. Myslot stays installed until the owner has checked the HaploBox version in game and switches it off (manual action).
28. **Refactors keep behaviour.** Subject 01 changes structure only: tests pin the team frame's behaviour before the move and pass unchanged after it; any behaviour change needs a §4 row.

---

## 7. Gate review (run last; tick everything)

> Run only when §5 is fully ticked. §7 is the engineering gate the agent
> ticks; §8 is human acceptance that follows it.
>
> A row that records a number is derived after the last change to its inputs.
> A row that asserts a process was followed is checked against the artefacts
> that would show it.

- [x] All §5 subjects done (or explicitly `ABANDONED` with a §4 row) (2026-12-07: 00-08 DONE)
- [x] Subject 00 completed, or explicitly waived/abandoned with a §4 row (DONE 2026-12-05)
- [x] Build command from the §2 Verification-commands table passes with 0 errors and 0 new warnings (2026-12-07: python tests/run.py compile stage, 43 files)
- [x] Test command from the §2 Verification-commands table passes; coverage gate met if the repo enforces one (2026-12-07: 1160 of 1160 at 3fb8944; no coverage gate in this repo)
- [x] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate) (each subject's runtime work has subject-level owner checks in game recorded in its subject and manual-actions.md (01.3, 02, 03.0/03.3, 04, 05, 06.4, 07.3/07.5, 08.4); narrower cases (for example a spell dragged in combat, 07 PM-5, Inconclusive) are covered by the test harness only)
- [x] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a` (lint 0 warnings in the same run; plan-specific gate: owner checks done (manual-actions.md); desk/ untouched by this plan, so desk/test.ps1 n/a)
- [x] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped (2026-12-07: still accurate; Myslot is uninstalled now, so its rollback line is history)
- [x] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold (2026-12-07: every part switchable (test_cold_load generic), no libraries, Forever only, no compatibility code (gate grep), plan-agnostic shipped text)
- [x] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17) (all of 01-08 have the section; the close-out sweeps found no parallel code left)
- [x] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete") (close-out sweeps: every HB.* and K.* export added has a non-test caller; test-only values live on HB.Test)
- [x] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE` (03 and 07 on 2026-12-07)
- [x] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit (each subject file logs every slice with its checkpoint commit)
- [x] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion) (roadmap P021 (D004, D009), P022 (cast timing in combat), P023 (D006, D007, behaviour models); D001-D003 and D008 are plan scope or already roadmap notes)
- [x] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason (README, code-rules and design-notes updated in each change; nothing pending)
- [x] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts (2026-12-07: pushed with the gate commit; only the untracked .localpilot.toml, not this plan's)
- [x] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes (n/a: mode is not parallel)
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/frames/`, the plan filename `Frames-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11 (2026-12-07: only numbers in test data and saved-variable fixtures; re-run at sign-off if code changes)
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/frames/`, `Frames-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages) (2026-12-07: 56c6e69..d9d1928 clean; the one hit since main, 1f92d32 "PM-2", is from 2026-11-14, before this plan, and pushed history is not rewritten)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used (branch all-in-one; no PR)
- [x] `docs/plans/archive/frames/manual-actions.md` — every human-owned box resolved or explicitly deferred (all owner rows DONE except G.3, which is the §8 sign-off itself)
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only. (2026-12-07: docs/reviews/cleanup-audit-2026-12-07.md; F1-F3 fixed, F4 roadmap R016, F5 CastProbe removed after the channel sample. Re-run on touched files if 03 or 07 change code before sign-off.)
- [x] `docs/plans/archive/frames/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit. (2026-12-07: all eight moved to roadmap Program lessons with origin commits)
- [x] If docs/plans/archive/frames/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson. (no Pending resolution; calibrations for 01, 06, 07, 08; unelapsed ones Inconclusive; CH-MISS-1..3 each have a lesson)
- [x] R006 resolved, or explicitly deferred by the owner, before subject 01 started (D002). (D002: owner "Defer, start" before 01)
- [x] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event, row hook or registry call); with the part off, Blizzard's own frame or bar is back after /reload. (test_cold_load covers every part generically; owner saw the game's bars back with the part off (07.5) and the unit frames (02))
- [x] No taint: with every new part on, the owner plays a dungeon and changes bars, targets and focus in and out of combat with no "blocked action" message (manual-actions.md). (scope of the evidence: the owner played dungeons with the new parts on, changed targets and focus in and out of combat during the cast bar checks, and reported no blocked action; a run with every part on at once was not itemised, the owner accepted the branch as "all good" on 2026-12-07)
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md. (G.1, 2026-12-07: "all good")
- [x] Branch `all-in-one` merged to main only by the owner's decision. (2026-12-07: owner said merge; main fast-forwarded to f9c13db, then to ed5e07c on the owner's second "merge"; plan-record commits after it need another merge)
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row. (2026-12-07: plan row DONE at ed5e07c with summary, P021-P023, lessons, change-log row; no new backlog item (R016 done))
- [x] The owner switched off Myslot after checking its replacement, mirrored in manual-actions.md. (manual-actions 08.5 DONE: uninstalled)
- [x] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage. (2026-12-07: zero hits after triage; re-run at sign-off if code changes)
- [x] Plan handed to reviewer for §8 sign-off (2026-12-07: to the owner, manual-actions G.3)

---

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| 2026-12-07 | Owner | Signed off | "1. yes" after the gate review; code merged to main at ed5e07c |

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
- If docs/plans/archive/frames/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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
