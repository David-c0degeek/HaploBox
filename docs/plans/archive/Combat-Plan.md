# Combat Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/combat/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/combat/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 3 of the roadmap in docs/roadmap.md: Combat. HaploBox replaces Decursive, Clique (for HaploBox frames), Details, GTFO and Water Dispenser with switchable modules built for the multibox team.

In scope, in build order (owner, 2026-12-02: order ours to pick):
1. Dispels: team rows show every harmful effect a toon can remove (magic, curse, poison, disease, per class and known spells), and followers that can remove something get a decurse bar: one button per team member, lit in the effect's colour, one click removes it.
2. A big healer party frame: health in class colour, big click targets, dispel colours, range fade and aggro; column or row, placed in unlock mode (owner: built in this plan, not in Frames & bars).
3. Click-casting on HaploBox frames (team frame, healer frame) and, since D017 (owner 2026-12-03), on Blizzard's unit frames while Clique is not loaded; Clique is retired only after the owner's in-game check (03.6).
4. Water and food for the team: stock per member on the team frame, and the conjurer fills trades with team amounts.
5. Hazard warnings (GTFO): a sound when standing in something harmful, and the leader hears when a follower is.
6. Compact meter windows on the main window: damage and healing on WoW's C_DamageMeter, plus threat. One window can switch between damage, healing and threat, or the player opens one window per kind (one, two or all three) (owner, 2026-12-02).

Out of scope: input broadcasting or any action not started by the player's own click or key (docs/compliance.md); hover-casting in the world (Blizzard's unit frames came into scope by D017); boss timers (plan 9); the other unit frames and action bars (Frames & bars).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Secure frames changed in combat | Lua errors, blocked actions, taint that breaks Blizzard UI | Secure attributes only out of combat, queued to PLAYER_REGEN_ENABLED; tests for the queue; owner checks in combat |
| Secret values in combat hide debuffs or health | Decurse bar or healer frame goes blind in fights | Use Forever's secret-safe paths (aura containers with dispel filters, StatusBar values, colour curves); in-game check in combat |
| HaploBox and Clique or Decursive both claim the same clicks | Clicks do the wrong thing | One owner per frame: HaploBox stops registering its frames with Clique when its own click-casting is on; owner disables an addon only after its replacement is checked |
| A click does more than one action | Policy breach | One hardware click = one cast; no automation (docs/compliance.md) |
| Hazard or water features spam addon messages | Throttling, disconnects | Send only on change, debounce, no sends during encounters (S-rules) |

Rollback: every feature is its own switchable module; main keeps 72ae7a2 until the owner merges; the replaced addons stay installed until the owner switches each off after its check.

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, notes carried (multibox visuals, decurse bar, healer frame), backlog, decisions P001-P012, lessons |
| D:/repos/HaploBox-refs/index/families/{decursive,clique,details,gtfo,water-dispenser}.md | What each addon does, how, Forever notes, HaploBox relevance and licence |
| D:/repos/HaploBox-refs/clones/{Decursive,Details,Water-Dispenser} | Code references (Decursive GPLv3 and Details all rights reserved: ideas only; Water Dispenser MIT: reuse with attribution) |
| Installed Clique and GTFO in the AddOns folder | Ideas only (Clique all rights reserved; GTFO licence unknown, data built independently) |
| concept/EllesmereUI (RaidFrames ClickCast, DebuffManager, DamageMeters, ForeverThreat) | Ideas only (all rights reserved) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for aura containers, C_DamageMeter, C_UnitAuras, secure templates |
| Party.lua, Auras.lua, Heals.lua, SpellMacros.lua, Core.lua, Modules, Options, Unlock | Existing team frame, aura reading, heal helpers, spell macros, module and settings system |
| README.md, docs/design-notes.md (Forever API standard S-1..S-8), docs/compliance.md | Project conventions and constraints |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build (addon) | `python tests/run.py` (compile step) | Lua 5.1 syntax of every TOC file |
| Test (addon) | `python tests/run.py` | 431/431 at 72ae7a2 |
| Lint/format | `python tests/run.py` (stage 0: luacheck 1.2.0, `.luacheckrc`) | Added at the gate, 2026-12-04; was wrongly `n/a` |
| Plan-specific gate | Owner checks in game, in and out of combat | manual-actions.md; API notes in docs/plans/archive/combat/api-research.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/combat/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/combat/01-dispels-and-decurse-bar.md` | Team rows show removable harmful effects; followers get a decurse bar | 00 |
| 02 | `docs/plans/archive/combat/02-healer-frame.md` | Big healer party frame | 01 |
| 03 | `docs/plans/archive/combat/03-click-casting.md` | Click-casting on HaploBox frames | 02 |
| 04 | `docs/plans/archive/combat/04-water-and-food.md` | Water and food for the team | 00 |
| 05 | `docs/plans/archive/combat/05-hazard-warnings.md` | Hazard warnings for the player and the leader | 00 |
| 06 | `docs/plans/archive/combat/06-damage-meter.md` | Compact meter windows: damage, healing, threat | 00 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-02 | Build order | Dispels, healer frame, click-casting, water and food, hazards, damage meter | Owner: "you pick"; the team's survival features first, the healer frame before click-casting so clicks have a frame | §3 |
| D002 | 2026-12-02 | Dispel scope | Every harmful effect the toon can remove or help with (magic, curse, poison, disease) | Owner: "decurse should work also on poison etc." | 01 |
| D003 | 2026-12-02 | Click-casting scope | HaploBox frames only; Clique stays for Blizzard frames | Owner choice | 03 |
| D004 | 2026-12-02 | Healer frame placement | Built in this plan | Owner choice | 02 |
| D005 | 2026-12-02 | Damage meter | Compact window, main window only | Owner choice | 06 |
| D007 | 2026-12-02 | Threat on the meters | Meters show damage, healing or threat; one window switches between them, or one window per kind (1, 2 or 3 windows) | Owner: "also need to have threat display on the meters" | 06 |
| D008 | 2026-12-02 | Decurse buttons like Decursive | Each mouse button (with modifiers) is set to one cure spell before combat; the player picks the cure by the button pressed; HaploBox never picks a cure in combat | Owner: "yes - just like Decursive"; Lua cannot read debuff types in combat (api-research.md) | 01 |
| D009 | 2026-12-02 | Felhunter Devour Magic | Not on the decurse bar for now: a pet spell needs a check that a secure button can cast it; the owner decides in 01.4 whether it is wanted | Codex review of the 01 design | 01 |
| D010 | 2026-12-02 | Healer frame content | Health in class colour, incoming heals, missing health as a number, about 180×46 in team order, pets smaller under their owners, replaces the team frame on the healer | Owner 02.1 answers | 02 |
| D011 | 2026-12-02 | Healer frame visibility and pet range | On "auto", the team frame also shows on the team healer while the view is by role; pet bars share their owner's range fade instead of reading the pet's own range | Review: the healer is usually a follower; pets stay close to owners. Owner confirms both in 02.3 | 02 |
| D012 | 2026-12-02 | Click-casting bindings | Start empty (left click still targets), saved per character, on team rows and pet bars; the decurse bar keeps its fixed cures | Owner 03.1 answers | 03 |
| D013 | 2026-12-02 | Water and food | Count conjured items only (mage water and food, warlock healthstones); trade amounts are Water Dispenser's defaults (water 20 to mana users except mages, food 20 to all but mages, 1 healthstone to all but warlocks, the mage keeps 20 water); the leader is warned below 5 | Owner answers before 04.1 | 04 |
| D014 | 2026-12-03 | Leader hazard alert without messages | The leader's client registers the hazard aura sounds on the party tokens of team followers, with its own sound; no team messages; party only; the sound does not name the follower | AddAuraSound gives no addon callback, follower aura reads are secret in combat, addon messages can be refused in instances (S-3); the client-side sound works in combat | 05-hazard-warnings.md |
| D015 | 2026-12-03 | Trade fills itself on open | A trade with a team member fills itself when it opens (water, food, healthstones the member needs, in a rank they can use), Give adds by hand, the mage's own reserve is a setting (0/10/20/40, water and food); accepting stays the player's click | Owner: the one-click rule is about multiboxing across toons; what single-client addons such as Water Dispenser do is fine | 04-water-and-food.md, docs/compliance.md |
| D016 | 2026-12-03 | Felhunter Devour Magic on the bar | Yes: Devour Magic is a Magic cure on the warlock's decurse bar while a living Felhunter is out (pet spellbook only), on Classic Era and WoW Forever; replaces D009 | Owner: "yes" (01.5) | 01 |
| D017 | 2026-12-03 | Click-casting on Blizzard's frames | HaploBox bindings also on Blizzard's unit frames while Clique is not loaded (setting, on by default); replaces D003's "Clique stays for Blizzard frames"; Clique is switched off only after the owner's check (03.6) | Owner: "clicking on blizz frames has no clique effect", "clique can still go no?" | 03 |
| D006 | 2026-12-02 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as earlier plans | §6.19 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/combat/00-tooling-research-and-readiness.md` | DONE | agent: 9 | n/a |
| [x] | 01 | `docs/plans/archive/combat/01-dispels-and-decurse-bar.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 3; product-owner: 3 | yes |
| [x] | 02 | `docs/plans/archive/combat/02-healer-frame.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 1; product-owner: 2 | yes |
| [x] | 03 | `docs/plans/archive/combat/03-click-casting.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 3; product-owner: 3 | yes |
| [x] | 04 | `docs/plans/archive/combat/04-water-and-food.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 2; product-owner: 2 | yes |
| [x] | 05 | `docs/plans/archive/combat/05-hazard-warnings.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 3; product-owner: 1 | yes |
| [x] | 06 | `docs/plans/archive/combat/06-damage-meter.md` | DONE (Captain Hindsight CLOSE 2026-12-04) | agent: 2; product-owner: 2 | yes |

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
2. ~~C#-specific (not used: no Desk code in this plan)~~
3. ~~C#-specific~~
4. ~~.NET-specific~~
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/archive/combat/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the permanent `docs/lessons.md`); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads D:/repos/HaploBox (main) through a junction. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. 72ae7a2 is the rollback point for main. Existing features keep their behaviour, settings keys and protocol.
20. **Learn from the best, licence-clean.** For every feature several installed addons implement, the subject's Integration analysis compares all of them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. All-rights-reserved code (EllesmereUI, Bagnon, Clique, Details, BigWigs, ...) is studied for ideas only, never copied. Syndicator and LegacyTracker forbid AI-derived use: their source is not opened at all.
21. **WoW Forever only.** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat; no warband bank. Verify every API on Forever evidence (installed addons, EllesmereUI Forever paths) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/combat/pre-mortem.md (created when subject 01 or 03 runs its pre-mortem); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then retire.** A replaced addon stays installed until the owner has checked HaploBox's version in game; the owner switches the old addon off (manual action). HaploBox never assumes it is gone.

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
- [ ] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate)
- [x] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a`
- [x] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped
- [x] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold
- [x] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17)
- [x] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete")
- [x] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE`
- [x] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit
- [x] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion)
- [x] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason
- [ ] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts
- [x] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/combat/`, the plan filename `Combat-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/combat/`, `Combat-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used
- [x] `docs/plans/archive/combat/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row (e.g. a sweep ran recently, or the repo is too young to have accrued cruft). Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Findings that warrant real work open a **new** plan — never this one, which is disposable and about to be deleted (see Purpose). Report-only: a non-empty report does not block sign-off, but an un-run (un-waived) or un-triaged audit does. Distinct from the per-subject Captain Hindsight checkpoints — this is the one whole-repo pass
- [x] `docs/plans/archive/combat/lessons.md` reconciled; lasting lessons migrated to the permanent `docs/lessons.md` (create it if missing) before the `docs/plans/archive/combat/` folder is deleted (see Disposable note). Each migrated lesson ends with its origin: a commit whose tree still holds the record it came from, such as the checkpoint that added it to `docs/plans/archive/combat/lessons.md` — never a link into `docs/plans/archive/combat/`, which is deleted or archived after sign-off
- [x] If docs/plans/archive/combat/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [x] Every module can be switched off; a cold-load test per module proves a disabled module registers nothing.
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [ ] Branch `all-in-one` merged to main only by the owner's decision.
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [x] The owner switched off each replaced addon after checking its replacement (Decursive, Details, GTFO, Water Dispenser; Clique too if the owner decides so after 03.6, where Clique is switched off only for the test), mirrored in manual-actions.md.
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
- If docs/plans/archive/combat/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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
