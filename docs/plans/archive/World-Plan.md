# World Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/world/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
| Notes | Pair session anchored at D:/repos/HaploBox-dev (review snapshot on). Remote: origin (github.com/David-c0degeek/HaploBox). Owner granted commit and push on branch all-in-one throughout these sessions (2026-12-02). The owner is product-owner for scope answers, in-game checks and merges. |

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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/world/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---


## 1. Subject

Plan 10 of the roadmap in docs/roadmap.md: World. HaploBox takes over the open-world addons the team runs, as switchable parts in the HaploBox look, with what a team of toons adds: RareScanner (rare NPCs, treasures and events found near you, with an alert), NodeSight (sparkles on herbs and ore, the skill a node needs, switching between Find Herbs and Find Minerals, remembered gathering places), Spy (enemy players nearby, kill-on-sight list and alerts; the roadmap note keeps its guild KOS sync and extends it to the team) and BugSack with BugGrabber (Lua errors and blocked actions kept in a window instead of the game's popup).

**Scope: owner answers 2026-12-15 (00.9, D001-D006).** All four subjects, every part of each reference addon, in the order 01 errors, 02 gathering, 03 rares, 04 enemy players. Backlog R006 deferred again (D006). Subject 03 past its probe waits for the owner's probe result (03.2).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| A feature cannot work on Forever: no combat log, secret values, minimap names hidden | A part that promises what the client does not give | Each subject starts from the forever UI source and an owner probe where the source cannot settle it (00.4); a feature the client blocks is dropped by a decision row, not faked |
| Copying data or code from all-rights-reserved addons | Licence breach | Ideas only (§6.20); data from the game, QuestieDB at runtime or the team's own sightings (§6.28); gate grep |
| Automatic tracking switches or alerts break the one-click rule | Unfair play, the team acting on its own | The one-click rule covers multiboxing only (docs/compliance.md); on one client HaploBox does what an addon may legally do (D003); nothing reaches another toon's actions; each such part gets a docs/compliance.md row |
| Error capture hides errors the owner needs to see | Bugs go unnoticed | The catcher counts and shows every error; switched off, the game's own error handling is back after /reload; pre-mortem (01.0) |
| Guild KOS messages leave the team | Privacy, chat throttling, a guild member's client flooded | Only KOS entries go to the guild, never team data; rate limited; pre-mortem (04.0) |
| A part fights the addon it replaces while both are loaded | Double alerts, double sparkles | §6.27: only one acts; the owner uninstalls after the check |

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, notes (World, Spy: guild KOS sync extended to the team), decisions, lessons, backlog (R006 open) |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| docs/plans/archive/world/research.md | Subject 00 findings with evidence, proposed subjects, owner questions |
| docs/plans/archive/world/pre-mortem.md | PM-* predictions of subjects 01 and 04 (D007) with Plan refs; calibrated at each hindsight |
| The owner's installed addons (World of Warcraft/_forever_/Interface/AddOns: RareScanner, NodeSight, Spy, SpyGuildKOS, BugSack, !BugGrabber) | What each does on Forever; read only, never edited; ideas only (§6.20) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: vignettes, nameplates, minimap tracking, error handler and ScriptErrorsFrame |
| Nodes.lua, Alerts.lua, Hazards.lua, Minimap.lua, WorldMap.lua, MinimapMath.lua, DataBars.lua, Quests.lua (ADDON_ACTION_BLOCKED) | Existing code the subjects extend (research §2) |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings and the behaviour harness; baseline 1836/1836 at the start of this plan |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| Blizzard touch points | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | Every tagged game touch point against its contract (docs/code-rules.md) |
| In game | owner checks in manual-actions.md | Behaviour the harness cannot show |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/world/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/world/01-errors.md` | Error catcher (BugSack, BugGrabber) | 00 |
| 02 | `docs/plans/archive/world/02-gathering.md` | Gathering (NodeSight) grown into Gathering nodes | 00 |
| 03 | `docs/plans/archive/world/03-rares.md` | Rares, treasures and events (RareScanner) | 00; its boxes past 03.2 wait for the vignette probe (03.1, 03.2) |
| 04 | `docs/plans/archive/world/04-enemy-players.md` | Enemy players and kill on sight (Spy, Spy Guild KOS Sync) | 00 |

Order chosen by the owner (D001): smallest and safest first; 01 first, as its window helps check every later subject.

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan (architecture, contracts, policy) also graduates to the program decision log in docs/roadmap.md, cited in the Refs column.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-15 | Scope and order | All four subjects, in the order 01 errors, 02 gathering, 03 rares, 04 enemy players | Owner, Q0: "yes" | research §8 |
| D002 | 2026-12-15 | Rares: every RareScanner part | The alert with sound, the button with the 3D picture, and the map pins of known rares, treasures and events. "Known" means seen by a team toon (saved and shared) or marked rare in QuestieDB's NPC data read at runtime; RareScanner's own database is not copied (§6.28). How rares are found waits for the probe (03.2) | Owner, Q1: "All" | research §8 Q1 |
| D003 | 2026-12-15 | Gathering: every NodeSight part; single-client automation | Sparkles on the node in front, the skill in the tooltip, remembered places on the maps, the compass bar, the next-node arrow, and the Find Herbs / Find Minerals switch while travelling with no click. Rule: on one client, whatever an addon can do and is legal in game, HaploBox does; before a part is built, two checks: technical (the forever UI source shows the call is not protected and needs no hardware event) and policy (docs/compliance.md ground rules: one client, no input broadcasting, no bypass of client restrictions such as minimap sweeps; the Lua API allowing it is not enough); a part whose policy status stays unclear stays unbuilt until the owner rules on that part (a decision row); after it is built, the owner's in-game check shows no error or blocked action; the one-click rule stays for anything that reaches another toon | Owner, Q2: "All and yes if an addon can do it and its legal ingame we do it"; same as the owner's 2026-12-03 ruling on single-client conveniences (docs/compliance.md, trade fill). Promoted: roadmap P032 | research §8 Q2; roadmap P032 |
| D004 | 2026-12-15 | Enemy players: every Spy and Spy Guild KOS Sync part | Nearby, last hour and ignore lists, kill on sight with alerts and sound, statistics, the KOS button on the target frame; the KOS list shared between the team's toons and with the guild; guild members who run Spy Guild KOS Sync are synced too, by its message format read from the installed copy (a format, not code: ideas only, §6.20). Played back to the owner as the reading of "All" | Owner, Q3: "All"; roadmap note (2026-12-04) keeps the guild sync | research §8 Q3 |
| D005 | 2026-12-15 | Errors: replace BugSack and BugGrabber | A HaploBox catcher with its window and counter; followers' errors shown on the leader, named by toon; the owner uninstalls both after the check | Owner, Q4: "Yes" | research §8 Q4 |
| D006 | 2026-12-15 | Backlog R006 deferred again | R006 stays deferred: no device recovery seen since the equal follower slots (2026-12-02); subject 01 may start (P018) | Owner, Q5: "So far hasn't popped up again so keep deferred" | roadmap R006 |
| D007 | 2026-12-15 | Pre-mortems | Subject 01 (it replaces the client's error handler) and 04 (messages to people outside the team) each start with a pre-mortem box; 02 and 03 do not (single-client, no message beyond the team) | §6.23; research §6 | 01.0, 04.0 |
| D008 | 2026-12-15 | The game's Lua error window | Owner, 2026-12-17: "A" (the proposal). HaploBox never changes the game's "Display Lua Errors" CVar (scriptErrors); when it is on at start, one chat line says the game's own window is on too and how to switch it off; the forbidden-action popup stays the game's. Built in 01.6 | The game hides its error window only by the CVar or a hide predicate that only secure code may set (Blizzard_ScriptErrorsFrame.lua:19-23); a CVar the part changed would outlive the part, since a switched-off part runs no code to give it back | 01.3, 01.6; manual-actions 01.6 |
| D009 | 2026-12-15 | The finder switch | Owner, 2026-12-17: "B": build it, judged legal in game (D003 rule). Built in 02.4, off by default. The technical check passes; the policy check stays unclear: a switch casts Find Herbs or Find Minerals (a global cooldown and a cast event) on a timer with no key press, and the ground rules forbid bypassing client restrictions; a spell cast normally needs the player's key or click. Proposed: leave the finder switch out, or build it if the owner judges it legal in game (D003 rule) | Technical: C_Minimap.SetTracking(index, on) has no HasRestrictions (MinimapDocumentation.lua:234-243), and Blizzard calls it from its tracking menu and settings (MinimapUtil.lua:40,50; Camelot InterfaceOverrides.lua:14). The API docs carry no hardware-event field for any function, so only NodeSight's timer-driven use on Forever shows it works without a click. Policy: NodeSight's Switch.lua says a switch "costs a global cooldown" and watches the cast go through; compliance.md ground rules | 02.4; manual-actions 02.4 |

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/world/00-tooling-research-and-readiness.md` | DONE 2026-12-15 (owner answers baked in, D001-D007; hindsight CLOSE) | agent: 8; product-owner: 1 | yes |
| [ ] | 01 | `docs/plans/archive/world/01-errors.md` | IN PROGRESS: 01.0-01.4 done 2026-12-15, 01.6 done 2026-12-17 (D008); hindsight DO NOT CLOSE until the owner check 01.5 | agent: 6; product-owner: 1 | yes |
| [ ] | 02 | `docs/plans/archive/world/02-gathering.md` | IN PROGRESS: 02.1-02.3, 02.5 and 02.6 done 2026-12-15; hindsight recorded (DO NOT CLOSE); 02.4 done 2026-12-17 (D009); 02.7 owner check | agent: 6; product-owner: 1 | yes |
| [ ] | 03 | `docs/plans/archive/world/03-rares.md` | IN PROGRESS: 03.1 done 2026-12-15; 03.3 on wait for the owner's probe (03.2) | agent: 5; product-owner: 2 | yes |
| [ ] | 04 | `docs/plans/archive/world/04-enemy-players.md` | IN PROGRESS: 04.0 done 2026-12-15 (PM-9 to PM-17); 04.1 done 2026-12-16; 04.2, 04.3, 04.4 and 04.5 done 2026-12-17 | agent: 6; product-owner: 1 | yes |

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
10. **Lessons land in `docs/plans/archive/world/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (roadmap P017): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed or reference addons implement, the subject's Integration analysis compares them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. RareScanner, BugSack and BugGrabber are all rights reserved; NodeSight, Spy and Spy Guild KOS Sync state no licence: all are ideas only (research §1), unless a licence found later says otherwise (a decision row). A message format read for talking to other addons (D004) is a format, not code. Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/world/pre-mortem.md once a subject's pre-mortem box creates it; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** A HaploBox part that replaces an addon's feature names that addon; while both are loaded, only one acts (the part stays passive where both would, and says so). The owner uninstalls a replaced addon only after checking the HaploBox version in game (manual action).
28. **Runtime data, not copies.** No table from a reference addon is shipped (rare NPC lists, node spawns, enemy data). Data HaploBox needs comes from the game at runtime, from QuestieDB read at runtime (as the Questing plan does), or from what the team itself sees and records.
29. **The team is the point.** Every subject says what the team adds over the single-client addon: what a follower sees reaches the leader, lists are shared between the team's toons; or it records why nothing does.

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
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/world/`, the plan filename `World-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/world/`, `World-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/archive/world/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/archive/world/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/archive/world/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] Every open refactor backlog item (R006) done, or deferred by the owner with a reason, before subject 01 starts (P018): R006 deferred 2026-12-15 (D006).
- [ ] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event or registry call); with the part off, the game's (or the replaced addon's) behaviour is back after /reload.
- [ ] No code or data from a reference addon shipped: grep the addon for copied tables (§6.20, §6.28).
- [ ] Every single-client action without a click (the finder switch) has a docs/compliance.md row (D003).
- [ ] No taint: with every new part on, the owner plays with the team in the open world, a dungeon and near enemy players, in and out of combat, with no "blocked action" message (manual-actions.md).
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
- If docs/plans/archive/world/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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