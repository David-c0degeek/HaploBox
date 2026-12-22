# Desk Plan

> **Closed.** This plan is a record and no longer tracks work.

> **Disposable.** This plan and its `docs/plans/archive/desk/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/desk/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 2 of the roadmap in docs/roadmap.md: HaploBox Desk. The owner's window tool WoWWindowKit (D:/repos/WoWWindowKit, .NET 10 WinForms, 17 commits) moves into the HaploBox repository as `desk/` with its history and is renamed HaploBox Desk (owner, 2026-12-02). Then the addon and Desk are linked: the addon knows reliably whether its window is the main window, Desk knows the team (names, roles, leader) from HaploBox's saved settings, and team layouts give each role its window slot, combining Desk's slot sizes with the addon's layouts per window size (EllesmereUI's layout sets are the idea reference).

In scope: the move and rename (build, tests, settings carried over from the old install, old GitHub repository pointed here and archived); main window detection in the addon (roadmap backlog R004); Desk reading HaploBox's saved settings; window slots per role and the addon layouts that go with them.

Out of scope: input broadcasting or any key or click sent to a game client (docs/compliance.md; Desk's own README rules); launching WoW; the on-disk merge of item data (Inventory plan); every later roadmap plan. The follower UI (healer frame, decurse bar, gather minimap) builds on this plan but belongs to the Combat and Frames & bars plans unless the owner moves it.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| The renamed Desk loses the owner's settings, layouts or hotkeys | Windows land wrong; hotkeys lost on 5 accounts | First start of HaploBox Desk copies settings.json from the old install when its own is missing; the old files stay untouched; the old WoWWindowKit build keeps working until the owner removes it. |
| Old and new app run at the same time | Two hook sets fight over focus and window positions | Desk refuses to start while WoWWindowKit runs (its mutex or window), and says so. |
| Desk's source inside the addon folder disturbs the game | Load errors or a big AddOns folder | WoW loads only files the .toc names; desk/ has no .toc; bin/obj/dist/artifacts stay ignored; check the game loads clean in 01. |
| Mouse focus or Windows active-window tracking left on after a crash | Desktop behaves oddly | Keep WoWWindowKit's window-tracking.restore repair unchanged; rename its file only with a carry-over of the old one. |
| Desk reads saved settings while the game writes them | Torn read, wrong roles | Read only, tolerate a bad file (keep the last good read), never write into WTF. |
| A small window reports the monitor size | Followers use the leader profile | Subject 02 proves the detection in game before anything depends on it. |
| Licence or policy | Provenance or ToS problem | EllesmereUI ideas only; Desk keeps "no input broadcasting, no automation". |

Rollback: main keeps the Foundation merge (0177e49); this plan works on branch all-in-one. The old WoWWindowKit repository is archived (it can be unarchived on GitHub) and its build in D:/repos/WoWWindowKit/dist still runs; Desk's install keeps settings.json.bak and settings.json.before-equal-slots.

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| D:/repos/WoWWindowKit (main, 8904051) and github.com/David-c0degeek/WoWWindowKit | Source of Desk: README (features, policy), docs/implementation.md (threads, locks, decisions), settings.default.json, build.ps1, test.ps1, smoke-test.ps1 |
| docs/roadmap.md | Program file: plan order, rules, backlog R001-R005, decisions P001-P009, lessons |
| Profiles.lua, Core.lua | Main window detection today (GetPhysicalScreenSize), roles, team names, saved settings layout |
| docs/plans/archive/desk/pre-mortem.md | PM-1..3 for moving WoWWindowKit in (subject 01) |
| D:/repos/HaploBox-refs/index | Addon index; EllesmereUI layout sets (ideas only) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for display size APIs and events |
| README.md, docs/design-notes.md, docs/compliance.md | Project conventions and constraints |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build (addon) | `python tests/run.py` (compile step) | Lua 5.1 syntax of every TOC file |
| Test (addon) | `python tests/run.py` | 430/430 at 0177e49 |
| Build (Desk) | `dotnet build desk/src/<project>.csproj -c Release` (also run by test.ps1); publish: `desk/build.ps1` | .NET SDK 10.0.403 |
| Test (Desk) | `desk/test.ps1`; `desk/smoke-test.ps1` only with the live app closed | 233 pass, 4 live groups skipped at 8904051 while the owner's app ran |
| Lint/format | n/a for Lua; Desk: no new build warnings | |
| Plan-specific gate | Owner checks in game and on the desktop | manual-actions.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/desk/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/desk/01-bring-in-desk.md` | WoWWindowKit moves in as HaploBox Desk | 00 |
| 02 | `docs/plans/archive/desk/02-main-window-detection.md` | The addon knows reliably whether its window is the main window | 00 |
| 03 | `docs/plans/archive/desk/03-desk-knows-the-team.md` | Desk reads the team (names, roles, leader) from HaploBox's saved settings | 01 |
| 04 | `docs/plans/archive/desk/04-window-slots-per-role.md` | Team layouts: window slots per role and the addon layouts that go with them | 02, 03 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-02 | Plan order kept | Desk (former WoWWindowKit link) is plan 2, before the follower UI | Owner: "keep" | roadmap P004 |
| D002 | 2026-12-02 | WoWWindowKit joins HaploBox | Moves into the HaploBox repo as `desk/`, named HaploBox Desk, history kept (git subtree), old GitHub repo gets a pointer and is archived | Owner: "bring it into HaploBox and give it a good name"; chose HaploBox Desk and keep history + archive | 01 |
| D003 | 2026-12-02 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as Foundation; owner merged Foundation to main 2026-12-02 | §6.19 |
| D004 | 2026-12-02 | Gate cleanup audit split | desk/ swept now (docs/reviews/cleanup-audit-2026-12-02-desk.md); the addon relies on the same day's Foundation sweep, as no addon code changed since | Avoids repeating a same-day sweep of unchanged code | §7 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/desk/00-tooling-research-and-readiness.md` | DONE | agent: 9 | n/a |
| [x] | 01 | `docs/plans/archive/desk/01-bring-in-desk.md` | DONE | agent: 5; product-owner: 2 | yes |
| [x] | 02 | `docs/plans/archive/desk/02-main-window-detection.md` | DONE | agent: 2; product-owner: 1 | yes |
| [x] | 03 | `docs/plans/archive/desk/03-desk-knows-the-team.md` | DONE | agent: 3; product-owner: 1 | yes |
| [x] | 04 | `docs/plans/archive/desk/04-window-slots-per-role.md` | DONE | agent: 3; product-owner: 2 | yes |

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
2. *(C#, Desk)* One class per file for new Desk code; existing WoWWindowKit files keep their shape unless a subject splits them.
3. *(C#, Desk)* Nullable reference types stay as the project has them (confirm in 00.2).
4. *(.NET, Desk)* No new build warnings.
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/archive/desk/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the permanent `docs/lessons.md` at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the permanent `docs/lessons.md`); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads D:/repos/HaploBox (main) through a junction. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. Desk lives in desk/ of this repository (D002); the old WoWWindowKit repository is not edited except for its final README pointer. Merge commit 0177e49 is the rollback point for main. Existing features keep their behaviour, settings keys and protocol when they move into modules.
20. **Learn from the best, licence-clean.** For every feature several installed addons implement, the subject's Integration analysis compares all of them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. All-rights-reserved code (EllesmereUI, Bagnon, Clique, Details, BigWigs, ...) is studied for ideas only, never copied. Syndicator and LegacyTracker forbid AI-derived use: their source is not opened at all.
21. **WoW Forever only.** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat; no warband bank. Verify every API on Forever evidence (installed addons, EllesmereUI Forever paths) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/desk/pre-mortem.md; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 (made in the Foundation plan's subject 00; 00.8 here copies them into docs/design-notes.md so they outlive plan folders) bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).

---

## 7. Gate review (run last; tick everything)

> Run only when §5 is fully ticked. §7 is the engineering gate the agent
> ticks; §8 is human acceptance that follows it.
>
> A row that records a number is derived after the last change to its inputs.
> A row that asserts a process was followed is checked against the artefacts
> that would show it.

- [x] All §5 subjects done (or explicitly `ABANDONED` with a §4 row)
- [x] Subject 00 completed, or explicitly waived/abandoned with a §4 row
- [x] Build command from the §2 Verification-commands table passes with 0 errors and 0 new warnings
- [x] Test command from the §2 Verification-commands table passes; coverage gate met if the repo enforces one
- [x] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate)
- [x] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a`
- [x] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped
- [x] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold
- [x] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17)
- [x] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete")
- [x] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE`
- [x] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit
- [x] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion)
- [x] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason
- [x] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts
- [x] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/desk/`, the plan filename `Desk-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/desk/`, `Desk-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used
- [x] `docs/plans/archive/desk/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row (e.g. a sweep ran recently, or the repo is too young to have accrued cruft). Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Findings that warrant real work open a **new** plan — never this one, which is disposable and about to be deleted (see Purpose). Report-only: a non-empty report does not block sign-off, but an un-run (un-waived) or un-triaged audit does. Distinct from the per-subject Captain Hindsight checkpoints — this is the one whole-repo pass
- [x] `docs/plans/archive/desk/lessons.md` reconciled; lasting lessons migrated to the permanent `docs/lessons.md` (create it if missing) before the `docs/plans/archive/desk/` folder is deleted (see Disposable note). Each migrated lesson ends with its origin: a commit whose tree still holds the record it came from, such as the checkpoint that added it to `docs/plans/archive/desk/lessons.md` — never a link into `docs/plans/archive/desk/`, which is deleted or archived after sign-off
- [x] If docs/plans/archive/desk/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [x] Every module can be switched off; a cold-load test per module proves a disabled module registers nothing.
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [x] Branch `all-in-one` merged to main only by the owner's decision.
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [x] HaploBox Desk builds and its tests pass from desk/; the owner ran a play session with Desk instead of WoWWindowKit and confirmed no regression (mirrored in manual-actions.md).
- [x] Plan handed to reviewer for §8 sign-off

Gate evidence (2026-12-02): desk/test.ps1 319 checks, 0 groups skipped (Desk closed); quick window-free run 109 checks; desk build 0 warnings; python tests/run.py 431/431; smoke-test.ps1 passed at G.3 (later changes touched RolePlan, TrayApp's team path, settings defaults and docs, all covered by the full self-test run); git grep outside docs/plans and git log since c11d0a8: no plan IDs, D-IDs, plan paths or "slice" (roadmap names Desk-Plan.md as the program file, by design); one type per file for new Desk code (TeamSnapshot, TeamView, TeamState, TeamSource, LuaTable split at the gate); cleanup audit run for desk/ (docs/reviews/cleanup-audit-2026-12-02-desk.md, triaged; fix-now items done, the rest in R007), addon covered by the same day's Foundation sweep (no addon code changed since); lessons migrated to the roadmap's Program lessons with origin commits; decisions P010-P012 in the roadmap; PM-1..PM-3 Prevented with calibration, CH-MISS-1 and -2 with lessons; modules: no addon module added or changed (cold-load tests from Foundation still pass in the 431); G.1 and all manual actions DONE.

---


## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| 2026-12-02 | Owner (product-owner) | Accepted | "approved, all good" on the role layouts; "go, yes" to the final check, sign-off and merge to main |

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
- If docs/plans/archive/desk/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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
