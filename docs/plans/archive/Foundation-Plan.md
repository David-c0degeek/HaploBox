# Foundation Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/foundation/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
>
> Location note: the plan lives in `docs/plans/` (owner's choice, D001) instead of the template's `tasks/`.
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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/foundation/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 1 of the roadmap in docs/roadmap.md: the foundation every later HaploBox module stands on. In scope: a module system so every feature can be switched on or off (today's features become modules with no behaviour change); a style kit (fonts, colours, borders, backgrounds, status bar textures, tooltip look) in EllesmereUI's design language that all modules use; an EllesmereUI-style options window with a module sidebar, used from the start for every setting; an unlock mode to move and size every HaploBox element; and profiles with team layout sharing, extending today's leader layout share.

Out of scope here: every feature group in docs/roadmap.md plans 2-9 (WoWWindowKit link, combat, inventory with item locations, frames and bars, screen info, questing, world, boss timers). They get their own plans in that order. Classic Era is out of scope.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Module refactor changes behaviour the owner relies on in play | Team play breaks (follow, invites, heals, macros) | Work only on branch `all-in-one`; main stays live through the junction; 281 behaviour tests plus new module tests per slice; owner in-game check before merge; rollback = point the junction back to D:/repos/HaploBox or `git checkout v0.9.0`. |
| Saved settings lost or reset when features move into modules | Owner loses configuration on 5 accounts | Subject 01 keeps flat HaploBoxDB keys and explicit false values with no migration. Subject 05 introduces profiles only through a recorded first-profile compatibility decision: existing values stay intact and v0.9.0 can still read them (rollback). |
| Mixed-version team (branch on one toon, main on others) stops talking | Team features silently fail | Protocol kinds, channel/sender policy and queue unchanged (PM-3); layout share keeps the legacy wire contract or a versioned path with fallback (05.3). |
| Style kit or options window taints Blizzard frames | Errors or blocked actions in combat | Skin only HaploBox's own frames and tooltips through hooks that never touch secure frames in combat; taint check in each in-game box |
| Profiles overwrite the owner's current settings | Configuration lost | First profile is created from current settings; profile switch is explicit; layout share keeps its undo |
| Licence breach by copying reference code | Legal / provenance problem | §6.20; reviewer checks provenance at every review. |

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| `v0.9.0` tag / `main` branch | Merge base and rollback point (release in use) |
| D:/repos/HaploBox-refs/index/README.md | Addon index: families, verdicts, licences, overlaps, usage on the 5 accounts |
| D:/repos/HaploBox-refs/index/ellesmereui/{core,frames,ui}.md | EllesmereUI deep dive: module registry, options panel, bags, offline view |
| D:/repos/HaploBox/concept/UI.webp, "UI - unlocked.webp" | Target look and unlock-mode look (untracked, main checkout only) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source, forever branch 1.60.1 (71139), matching the installed client: reference for Settings, EditMode, GameTooltip, SharedXML |
| docs/roadmap.md | Program file: plan order, rules, refactor backlog, program decisions and lessons |
| D:/repos/HaploBox/concept/EllesmereUI | Reference source (all rights reserved, ideas only) |
| docs/plans/archive/foundation/pre-mortem.md | PM-1..3 from Codex's pre-mortem of the module framework |
| README.md, docs/design-notes.md, docs/compliance.md | Project conventions and constraints |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | `python tests/run.py` (compile step) | Compiles every Lua file under Lua 5.1 (needs `pip install lupa`); same command as Test |
| Test | `python tests/run.py` | 281/281 behaviour tests at v0.9.0 |
| Lint/format | n/a | Repo has no linter; confirm in 00.3 |
| Plan-specific gate | In-game check by the owner | manual-actions.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/foundation/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/foundation/01-module-framework.md` | Module framework; existing features become modules | 00 |
| 02 | `docs/plans/archive/foundation/02-style-kit.md` | Style kit: fonts, colours, borders, textures, tooltip look | 01 |
| 03 | `docs/plans/archive/foundation/03-options-window.md` | EllesmereUI-style options window with module sidebar | 01, 02 |
| 04 | `docs/plans/archive/foundation/04-unlock-mode.md` | Unlock mode for every HaploBox element | 02, 03 |
| 05 | `docs/plans/archive/foundation/05-profiles-and-layout-share.md` | Profiles and team layout sharing | 03, 04 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-02 | Plan location | Plan in `docs/plans/`, not `tasks/` | Owner's choice: next to the code on branch all-in-one; folder renamed to foundation by D007 | this file |
| D002 | 2026-12-02 | Work branch and worktree | Branch `all-in-one` in worktree D:/repos/HaploBox-dev; tag `v0.9.0` pushed as rollback | Game loads D:/repos/HaploBox through a junction; owner keeps playing main | §6.19 |
| D003 | 2026-12-02 | One addon folder with an in-addon module registry | Not EllesmereUI's child-addon split | One junction; tiny parse cost of disabled modules; a heavy module can become LoadOnDemand later with the same API | 01 |
| D004 | 2026-12-02 | Module on/off applies after /reload | No live unhooking | hooksecurefunc cannot be undone; KISS | 01 |
| D005 | 2026-12-02 | Item tracking is clean-room | No Syndicator/Baganator source opened | Syndicator's licence forbids AI-derived use | docs/roadmap.md (Inventory plan) |
| D006 | 2026-12-02 | WoWWindowKit is a companion repo | Work in D:/repos/WoWWindowKit needs its own branch/worktree decision before it starts | The HaploBox worktree rule does not cover other repos | docs/roadmap.md (WoWWindowKit plan), §6.19 |
| D007 | 2026-12-02 | Plan restructured before any box started | This plan became the Foundation plan (modules, style kit, options window, unlock mode, profiles); item locations, search, bags and the WoWWindowKit merge moved to later plans in docs/roadmap.md. Order of later plans: WoWWindowKit link, combat, inventory, frames & bars, screen info, questing, world, boss timers | Owner: the options window and styles come first because they set how everything looks, tooltips included; the WoWWindowKit link next, then combat | docs/roadmap.md, §1, §3 |
| D008 | 2026-12-02 | TOC interface lines unchanged in this plan | HaploBox.toc keeps 16001, 11508, 120105; new work targets and is checked on 16001 only, Era/retail compatibility is not maintained | No behaviour change for the owner; a Forever-only TOC (e.g. a _Forever.toc) is a later decision | HaploBox.toc, 00.2 |
| D009 | 2026-12-02 | Library choices | No Ace3. LibSerialize (MIT) + LibDeflate (zlib) for profile strings in 05. No LibSharedMedia (02.1: one shipped font plus the game font), LibEditMode vs an own unlock mode in 04.1 | KISS; own registry and options window; permissive licences only | 00.6, 02.1, 04.1, 05.2 |
| D010 | 2026-12-02 | Shared module switches and settings checks | lead (handover + follow/assist keys), teamframe (row add-ons), quests (share + abandon) keep one switch each; SetOption value checks stay in Core | KISS; split a switch only when the owner asks; validating from the item's choices belongs with the options window rebuild | 01 settings map; 03 |
| D012 | 2026-12-02 | Multibox profiles and visuals (owner brainstorm at 05.1) | Profiles by role (leader, tank, healer, dps), any character can pin its own; a toon uses the leader profile when it becomes leader or when its game window is the main (big) window (both). Layout share sends layout and look only. Follower UI wishes, for the plan after this one: followers that are not healers see a decurse bar when they can remove debuffs (one button per member, lights in the debuff colour, one click casts the dispel) and their action bars; healers get a bigger party frame (column by default, row or column, placed in unlock mode) showing health only in class colour, with big click targets, click-casting, dispel colours, range fade and aggro; gatherers get a see-through full-screen minimap (always on, key toggle, never in main window mode); quest tracker hidden on followers; Lead button kept | Owner answers 2026-12-02 and screenshot (small follower windows with a health-only row) | 05.1; next plan |
| D013 | 2026-12-02 | Main-window minimap wish (owner, for the next plan) | On the main window the owner wants this minimap kept as the model: square minimap with the clock top left and the zone name top centre, a column of system buttons (game menu, bags, social, talents, spellbook and the rest) down its right side, a bottom info bar (bag slots, gold, durability, fps, latency) with coordinates above it, the player's buffs with timers to its left, plus the tracking and calendar buttons. Owner: "I LOVE this" | Owner screenshot 2026-12-02; the reference index has EllesmereUIMinimap (square minimap, button flyout, indicators, info; index/ellesmereui) and EllesmereUIBags (unified bag and bank window, offline view, keyring; index/ellesmereui/ui.md). Confirm which addon draws the screenshot and compare per §6.20 before building | next plan |
| D014 | 2026-12-02 | Profile strings without libraries | Own plain-text format "HB1:" + sorted path=type:value entries, percent-escaped, at most 16384 characters and 500 entries, every value checked by the profile schema; no LibSerialize/LibDeflate (replaces that part of D009) | A profile is about 3 KB, so compression buys nothing; a bounded parser with no decompression step keeps the import budget enforceable (Codex #70); nothing to vendor | 05.2 |
| D015 | 2026-12-02 | Leading from any role | A character that leads (or plays in the main window) uses the "leading as <its role>" profile when set, else the leader profile; "Default" can be picked on purpose, not set means the fallback | Owner chose option 1 of 3 (2026-12-02): the team can lead from the tank, the healer or a damage dealer | 05 |
| D016 | 2026-12-02 | Profiles between accounts | Any team toon can send all its profiles except Default (full content) and the role assignments naming them; whisper only (kind G); the receiver accepts in a popup naming sender, new and replaced profiles and role changes; undo restores the batch except what changed since; positions travel as screen fractions | Owner answers 2026-12-02: each toon is its own account; any toon sends; everything; popup; scale positions | 05; compliance.md |
| D017 | 2026-12-02 | Starter profiles, single send, HaploBox popups | First load makes Leader, Tank, Healer, Damage as copies of Default (an existing name in any case is kept) and assigns roles that have none; Send picks one profile or all; HaploBox's own popups (team offer, enroll, layout share, quest abandon, profiles) use a HaploBox-style question (HB.UI.Ask) instead of the game's popup | Owner 2026-12-02: popup looked like the game's; wanted default profiles per role; sending everything would replace the others' starter profiles | 05 |
| D011 | 2026-12-02 | Style defaults | Fira Sans (OFL, shipped in Media/Fonts); accent Teal #0CD29D or the class colour, Teal by default; tooltip styling on by default. Status colours (health, power, follow states) stay as they are | Owner's answers 2026-12-02; the existing team frame colours carry meaning | 02 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/foundation/00-tooling-research-and-readiness.md` | DONE | agent: 8 | n/a |
| [x] | 01 | `docs/plans/archive/foundation/01-module-framework.md` | DONE | agent: 6; product-owner: 1 | yes |
| [x] | 02 | `docs/plans/archive/foundation/02-style-kit.md` | DONE | agent: 5; product-owner: 1 | yes |
| [x] | 03 | `docs/plans/archive/foundation/03-options-window.md` | DONE | agent: 5; product-owner: 1 | yes |
| [x] | 04 | `docs/plans/archive/foundation/04-unlock-mode.md` | DONE | agent: 4; product-owner: 1 | yes |
| [x] | 05 | `docs/plans/archive/foundation/05-profiles-and-layout-share.md` | DONE | agent: 4; product-owner: 1 | yes |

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
2. ~~*(C#)* One class per file.~~ (not .NET)
3. ~~*(C#)* Nullable reference types enabled.~~ (not .NET)
4. ~~*(.NET)* No new build warnings.~~ (not .NET)
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/archive/foundation/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the permanent `docs/lessons.md` at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the permanent `docs/lessons.md`); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads D:/repos/HaploBox (main) through a junction. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. Work in another repository (WoWWindowKit for subject 05) needs its own branch/worktree decision in §4 before that subject starts. Tag `v0.9.0` is the rollback point. Existing features keep their behaviour, settings keys and protocol when they move into modules.
20. **Learn from the best, licence-clean.** For every feature several installed addons implement, the subject's Integration analysis compares all of them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. All-rights-reserved code (EllesmereUI, Bagnon, Clique, Details, BigWigs, ...) is studied for ideas only, never copied. Syndicator and LegacyTracker forbid AI-derived use: their source is not opened at all.
21. **WoW Forever only.** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat; no warband bank. Verify every API on Forever evidence (installed addons, EllesmereUI Forever paths) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/foundation/pre-mortem.md; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/plans/archive/foundation/00-tooling-research-and-readiness.md bind every subject (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).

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
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/foundation/`, the plan filename `Foundation-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/foundation/`, `Foundation-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used
- [x] `docs/plans/archive/foundation/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row (e.g. a sweep ran recently, or the repo is too young to have accrued cruft). Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Findings that warrant real work open a **new** plan — never this one, which is disposable and about to be deleted (see Purpose). Report-only: a non-empty report does not block sign-off, but an un-run (un-waived) or un-triaged audit does. Distinct from the per-subject Captain Hindsight checkpoints — this is the one whole-repo pass
- [x] `docs/plans/archive/foundation/lessons.md` reconciled; lasting lessons migrated to the permanent `docs/lessons.md` (create it if missing) before the `docs/plans/archive/foundation/` folder is deleted (see Disposable note). Each migrated lesson ends with its origin: a commit whose tree still holds the record it came from, such as the checkpoint that added it to `docs/plans/archive/foundation/lessons.md` — never a link into `docs/plans/archive/foundation/`, which is deleted or archived after sign-off
- [x] If docs/plans/archive/foundation/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [x] Every module can be switched off; a cold-load test per module proves a disabled module registers nothing.
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [x] Branch `all-in-one` merged to main only by the owner's decision.
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [x] Plan handed to reviewer for §8 sign-off

---

Gate run 2026-12-02: tests 430/430 (run.py: syntax of every TOC file and Bindings.xml, then behaviour tests); plan-agnostic grep clean outside docs/plans (roadmap's plan references are its job; number hits in tests are coordinates); commit subjects clean; cleanup audit docs/reviews/cleanup-audit-2026-12-02.md triaged (fix-now applied; the rest is roadmap backlog R001-R005); lessons moved to the roadmap's Program lessons (this program keeps them there instead of docs/lessons.md); decisions P005-P009; manual-actions all DONE except 05.6 DEFERRED (roadmap R004); owner played each subject in game; merge to main: owner said not yet (2026-12-02); pre-mortem: PM-1 and PM-2 Prevented, PM-3 Explicitly Accepted (observation on mixed HaploBox versions across the team is Inconclusive: no mixed-version test was run in game). Open: merge (owner) and §8 sign-off. Handed to §8 with two known gaps: a team running mixed HaploBox versions was not tested in game (PM-3), and small-window main window detection was not checked (05.6, roadmap R004).

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| 2026-12-02 | product-owner | Signed off | Owner: "signed off. you can merge to main." Merged as a fast-forward of all-in-one into main. |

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
- If docs/plans/archive/foundation/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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
