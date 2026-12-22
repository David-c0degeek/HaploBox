# Inventory Plan

> **Closed.** This plan is a record and no longer tracks work.

> **Disposable.** This plan and its `docs/plans/archive/inventory/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/inventory/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 4 of the roadmap in docs/roadmap.md: Inventory. First the whole open refactor backlog is cleared (owner, 2026-12-04: "All refactors should be complete before we proceed"), with every compatibility path removed (owner, 2026-12-04: one user, always on the latest build, no legacy code before the first stable release). Then HaploBox replaces Bagnon/BagBrother, Syndicator's features, DeleteCheapestItem and Faster Loot with switchable modules built for the multibox team.

In scope, in build order:
1. Refactors (subjects 01-05, addon): test-only exports under one HB.Test table (all of them now); one set of group helpers (R008) and one finite/clamp helper (R009); one bounded text assembler (R001); settings value checks from each item's choices (R003) and the team-list editing out of Core (R010); every compatibility path removed.
2. Desk cleanup (subjects 06-09, R007): the audit's safe items and the WoWWindowKit migration and WOB title removal; one way to assign windows (Controls and tray); the self-test in its own test exe; WindowManager split along its seams.
3. Item data (10): every character's items where they are (bags, bank tabs, keyring, mail, auctions, equipped), gold and currencies, in a versioned saved format.
4. Bag and bank window (11): one bag window, the bank, the keyring, an offline view of any known character, in the HaploBox look.
5. Team sync (12): item data shared between accepted team peers who are grouped (and the own account's alts), each account authoritative for its own characters.
6. Tooltip owner lines and a search window (13).
7. Desk merges every account's item data on disk (14), reading the versioned format.
8. Delete the cheapest item (15) and faster loot (16).

Out of scope: a warband bank (Forever has none); guild bank unless 00 finds Forever has one in use; auction house tooling (TradeSkillMaster stays); anything that acts on more than one toon from one click (docs/compliance.md).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| A refactor changes behaviour the owner relies on | Features break across modules (team frame, cast, hazards, pets, profile sending) | Tests pin behaviour before each move; owner smoke check per refactor subject; one subject per commit, revertable |
| Removing compatibility paths drops saved data the owner still has | Lost settings on a toon | Only retired formats and older-build handling may go (D003); current saved data must load with no loss, proven on sanitized fixtures of the owner's files captured before the edits (05.0, 06.5) |
| Desk legacy removal and the WindowManager split break swaps or restarts | Windows misplaced, DX12 recovery | desk/test.ps1 self-test groups (swaps, restart) run before and after; owner live swap check |
| A HaploBox bag window taints Blizzard's bag or bank frames | Blocked actions, using items fails in combat | Item buttons on the game's secure item templates; no secure changes in combat; in-game check with items in combat |
| Item data leaks to outsiders in a mixed group | Privacy | Send and receive both check accepted peer + grouped now (roadmap note); tests with an outsider |
| Sync traffic throttles or disconnects | Messages dropped, kicks | Digest first, chunks only on change, bounded assembler, blackout rule S-3 |
| Desk writes a SavedVariables file the game later overwrites at logout | Merged data lost or a file corrupted | 00 and 14.1 settle how and when Desk may write (owner decision); read-only until then |
| Saved item data grows large | Slow login, big files | Compact versioned format; size measured in 10 |

Rollback: every feature is its own switchable module; main keeps the owner's last merge until the owner merges again; replaced addons stay installed until the owner switches each off after its check.

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, Inventory notes (no warband bank, bank tabs, keyring, sync privacy, data ownership, Desk merge), backlog R001, R003, R007-R010, decisions, lessons |
| docs/reviews/cleanup-audit-2026-12-02-desk.md | Desk items H1-H7, M1-M10, R1-R6 for subjects 06-09 |
| docs/reviews/cleanup-audit-2026-12-04.md, docs/reviews/cleanup-audit-2026-12-03.md, docs/reviews/code-review-2026-12-04.md | Test exports (M3, S4), group helpers (P1, P2, P3), finite/clamp (P5), Core size (O2), legacy leftovers (R1, R2) |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| D:/repos/HaploBox-refs/index/families/{bagnon,syndicator,deletecheapestitem,fasterloot}.md | What each addon does, Forever notes, licence |
| D:/repos/HaploBox-refs/clones/{Bagnon,BagBrother,DeleteCheapestItem,FasterLoot} | Ideas only: Bagnon, BagBrother and DeleteCheapestItem all rights reserved, FasterLoot AGPL v3; Syndicator source never opened |
| docs/plans/archive/inventory/research.md | Subject 00 findings with file:line evidence |
| D:/repos/HaploBox/concept/EllesmereUI (EllesmereUIBags; main checkout, read only) | Ideas only (all rights reserved) |
| D:/repos/HaploBox/concept/itemlocationss.webp (main checkout, read only) | Tooltip owner lines |
| docs/plans/archive/inventory/pre-mortem.md | PM-* predictions and their guardrails (subject 06 onwards); every PM-* gets a resolution before sign-off |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source: containers, bank tabs, mail, auctions, currencies, loot |
| Addon Lua files, desk/ (src, test.ps1, smoke-test.ps1, docs) | Existing code |
| README.md, docs/design-notes.md (S-1..S-8), docs/compliance.md | Conventions and constraints |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build (addon) | `python tests/run.py` (compile step) | Lua 5.1 syntax of every TOC file |
| Test (addon) | `python tests/run.py` | 738/738 at 2da09f6 |
| Lint/format (addon) | `python tests/run.py` (stage 0: luacheck, `.luacheckrc`) | zero warnings |
| Build and test (Desk) | `desk/test.ps1` | 319 checks at 2da09f6; build warnings count as failures (§6.4) |
| Lint/format (Desk) | `dotnet format <csproj> --verify-no-changes` (desk/.editorconfig: LF) runs first in desk/test.ps1; the build runs the .NET analyzers at latest-recommended with code style and warnings as errors | 13 whitespace findings, 6 CA1806 and 2 CA1838 at 2da09f6, all fixed in 06.0; zero now |
| Plan-specific gate | Owner checks in game and on real Desk swaps | manual-actions.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/inventory/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/inventory/01-test-seams.md` | Test-only exports under one HB.Test table | 00 |
| 02 | `docs/plans/archive/inventory/02-group-and-number-helpers.md` | One set of group helpers and one finite/clamp helper | 01 |
| 03 | `docs/plans/archive/inventory/03-text-assembler.md` | One bounded assembler for text sent in pieces | 01 |
| 04 | `docs/plans/archive/inventory/04-settings-choices-and-team-list.md` | Settings checks from item choices; team-list editing out of Core | 01 |
| 05 | `docs/plans/archive/inventory/05-no-compatibility-paths.md` | Remove every compatibility path (addon) | 01 |
| 06 | `docs/plans/archive/inventory/06-desk-cleanup-and-legacy.md` | Desk safe cleanup, WoWWindowKit migration and WOB title removal | 00 |
| 07 | `docs/plans/archive/inventory/07-desk-assignment-ui.md` | One way to assign windows in Desk | 06 |
| 08 | `docs/plans/archive/inventory/08-desk-test-exe.md` | Desk self-test in its own test exe | 06 |
| 09 | `docs/plans/archive/inventory/09-desk-windowmanager-split.md` | WindowManager split along its seams | 08 |
| 10 | `docs/plans/archive/inventory/10-item-data.md` | Item data per character in a versioned format | 02, 03, 04, 05, 07, 09 |
| 11 | `docs/plans/archive/inventory/11-bag-and-bank-window.md` | Bag and bank window with offline view | 10 |
| 12 | `docs/plans/archive/inventory/12-team-sync.md` | Item data sync between team peers | 10 |
| 13 | `docs/plans/archive/inventory/13-tooltips-and-search.md` | Tooltip owner lines and search window | 12 |
| 14 | `docs/plans/archive/inventory/14-desk-item-merge.md` | Desk merges every account's item data on disk | 12 |
| 15 | `docs/plans/archive/inventory/15-delete-cheapest-item.md` | Delete the cheapest item | 10 |
| 16 | `docs/plans/archive/inventory/16-faster-loot.md` | Faster loot | 02, 03, 04, 05, 07, 09 |
| 17 | `docs/plans/archive/inventory/17-owner-requests.md` | Owner requests before item data (done before 10, D007) | 09 |
| 18 | `docs/plans/archive/inventory/18-owner-requests-2.md` | Owner requests, second batch (done before 10, D007) | 17 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-04 | Refactors first | Every open backlog item (R001, R003, R007, R008, R009, R010) is done in subjects 01-09 before any inventory feature | Owner: "All refactors should be complete before we proceed" | §3 |
| D002 | 2026-12-04 | Test-only exports | All existing test-only exports move to one HB.Test table now; new ones go there too | Owner choice on audit S4 ("Move all now") | 01 |
| D003 | 2026-12-04 | No compatibility code | No migrations, old-format readers, version-mismatch handling between toons, or kept-for-one-release paths until the first stable release; this removes the Hazards sound migration and the layout-share leftovers, and drops the cross-version saved-data guarantee: a rollback to v0.9.0 restores the code together with the saved files from that time (roadmap P003) | Owner: "the only one using this addon is me. and i always use latest" | 05, 06, roadmap P017 |
| D004 | 2026-12-04 | Desk cleanup choices | Self-test to its own test exe (R1); Controls window and tray keep window assignment, Settings loses it (R2); WoWWindowKit migration and the WOB title pattern removed, "WoW n" titles kept (R3, R5); WindowManager split (R4) | Owner answers; Codex asked for R4 so R007 closes whole | 06-09 |
| D005 | 2026-12-04 | Desk subject numbering | The Desk cleanup runs as subjects 06-09 (agreed in the pair as 06a-06d) | One subject file per review boundary | §3 |
| D007 | 2026-12-04 | Owner requests before 10 | Per-class water and food amounts, bigger Mini Heal tiles, bigger decurse squares, and an easier layout setup for profiles (one layout per window type with a big/small preview in unlock mode) are done before subject 10 | Owner messages after the refactors closed | 17 |
| D006 | 2026-12-04 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as earlier plans | §6.19 |
| D008 | 2026-12-05 | When Desk writes SavedVariables | Desk writes item data into SavedVariables only while no WoW client runs (at Desk start or when the last client exits), after a backup, by an atomic replace; it changes only the item data and leaves every other byte as it was, reads the file back and restores the backup when the check fails | Owner: "yes" to the no-client-running rule; the game rewrites the whole file at logout or /reload, so a write while a client runs is lost silently | 14 |
| D009 | 2026-12-05 | Delete cheapest item scope | A window only (no key that deletes on its own, nothing deleted without a click on a row's Delete button), styled as HaploBox: free bag slots, the cheapest stacks by vendor value, a Delete button per row. It opens by command or key, by itself when the bags are full while looting, and when the items offered in a trade need more slots than are free | Owner: the DeleteCheapestItem Reloaded window "is great", "no auto deleting of cheapest items. only using this menu", "styled to haplobox" | 15 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/inventory/00-tooling-research-and-readiness.md` | DONE (Captain Hindsight CLOSE 2026-12-04, Codex AGREE) | agent: 8 | n/a |
| [x] | 01 | `docs/plans/archive/inventory/01-test-seams.md` | DONE (Captain Hindsight CLOSE 2026-12-04, Codex AGREE) | agent: 3 | n/a |
| [x] | 02 | `docs/plans/archive/inventory/02-group-and-number-helpers.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed) | agent: 3; product-owner: 1 | yes |
| [x] | 03 | `docs/plans/archive/inventory/03-text-assembler.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 04 | `docs/plans/archive/inventory/04-settings-choices-and-team-list.md` | DONE | agent: 2 | n/a |
| [x] | 05 | `docs/plans/archive/inventory/05-no-compatibility-paths.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed) | agent: 3; product-owner: 1 | yes |
| [x] | 06 | `docs/plans/archive/inventory/06-desk-cleanup-and-legacy.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed, WoWWindowKit removed) | agent: 5; product-owner: 2 | yes |
| [x] | 07 | `docs/plans/archive/inventory/07-desk-assignment-ui.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 08 | `docs/plans/archive/inventory/08-desk-test-exe.md` | DONE (Captain Hindsight CLOSE 2026-12-04, Codex AGREE) | agent: 1 | n/a |
| [x] | 09 | `docs/plans/archive/inventory/09-desk-windowmanager-split.md` | DONE (Captain Hindsight CLOSE 2026-12-04, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 10 | `docs/plans/archive/inventory/10-item-data.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 11 | `docs/plans/archive/inventory/11-bag-and-bank-window.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner checks passed, Bagnon/BagBrother and Syndicator removed) | agent: 3; product-owner: 3 | yes |
| [x] | 12 | `docs/plans/archive/inventory/12-team-sync.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 13 | `docs/plans/archive/inventory/13-tooltips-and-search.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 14 | `docs/plans/archive/inventory/14-desk-item-merge.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 2 | yes |
| [x] | 15 | `docs/plans/archive/inventory/15-delete-cheapest-item.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 16 | `docs/plans/archive/inventory/16-faster-loot.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 1; product-owner: 1 | yes |
| [x] | 17 | `docs/plans/archive/inventory/17-owner-requests.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner checks passed) | agent: 2; product-owner: 2 | yes |
| [x] | 18 | `docs/plans/archive/inventory/18-owner-requests-2.md` | DONE (Captain Hindsight CLOSE 2026-12-05, owner check passed) | agent: 4; product-owner: 1 | yes |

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
2. *(C#, Desk)* One class per file for new Desk code; files keep their shape unless a subject splits them.
3. *(C#, Desk)* Nullable reference types stay as the project has them (confirm in 00.2).
4. *(.NET, Desk)* No new build warnings.
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/archive/inventory/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (D003): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed addons implement, the subject's Integration analysis compares all of them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. All-rights-reserved code (EllesmereUI, Bagnon, Clique, Details, BigWigs, ...) is studied for ideas only, never copied. Syndicator and LegacyTracker forbid AI-derived use: their source is not opened at all.
21. **WoW Forever only.** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat; no warband bank. Verify every API on Forever evidence (installed addons, EllesmereUI Forever paths) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/inventory/pre-mortem.md (created when a subject runs its pre-mortem: 06, 09, 11, 14 and 15); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then retire.** A replaced addon (Bagnon/BagBrother, Syndicator, DeleteCheapestItem, Faster Loot) stays installed until the owner has checked HaploBox's version in game; the owner switches the old addon off (manual action). HaploBox never assumes it is gone.
28. **Refactors keep behaviour.** Subjects 01-04 and 06-09 change structure only: tests pin the behaviour before the move and pass unchanged after it; any behaviour change needs a §4 row.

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
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/inventory/`, the plan filename `Inventory-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/inventory/`, `Inventory-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used
- [x] `docs/plans/archive/inventory/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row (e.g. a sweep ran recently, or the repo is too young to have accrued cruft). Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Findings that warrant real work open a **new** plan — never this one, which is disposable and about to be deleted (see Purpose). Report-only: a non-empty report does not block sign-off, but an un-run (un-waived) or un-triaged audit does. Distinct from the per-subject Captain Hindsight checkpoints — this is the one whole-repo pass
- [x] `docs/plans/archive/inventory/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md before the `docs/plans/archive/inventory/` folder is deleted (see Disposable note). Each migrated lesson ends with its origin: a commit whose tree still holds the record it came from, such as the checkpoint that added it to `docs/plans/archive/inventory/lessons.md` — never a link into `docs/plans/archive/inventory/`, which is deleted or archived after sign-off
- [x] If docs/plans/archive/inventory/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [x] Every module can be switched off; a cold-load test per module proves a disabled module registers nothing. (tests/test_cold_load.lua, R014 done in febb825)
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [x] Branch `all-in-one` merged to main only by the owner's decision. (owner 2026-12-05: "merge after all fixes")
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [x] The owner switched off each replaced addon after checking its replacement (Bagnon/BagBrother, Syndicator, DeleteCheapestItem, Faster Loot), mirrored in manual-actions.md.
- [x] Roadmap backlog items R001, R003, R007, R008, R009 and R010 marked DONE with the commit that closed each.
- [x] No compatibility path left: grep the addon and desk/ for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [x] Plan handed to reviewer for §8 sign-off


Gate evidence (2026-12-05, after b7b4052): python tests/run.py lint 0 warnings, 918/918; desk/test.ps1 format clean, 0 build warnings, 311 checks passed, 4 desktop groups skipped because the owner's Desk was running (swap, hover, pointer and live tracking). Full-run baseline: 319 checks, none skipped, on 78ed3c4, the last Desk change (subject 14); no Desk file changed since (git log). Behaviour: every runtime box has an owner check in manual-actions.md. Risks table: rollback still holds (each part is a switchable module; main untouched; the replaced addons stayed installed until checked). Decisions promoted: D001/D002 as P018, D003 as P017, D008 as P019; D004-D007 and D009 are plan-local. New public surface (HB.ItemInfo, HB.ItemLoading, HB.ItemClass, HB.SpellName, HB.ModulesWaitReload, the item helpers) has callers and code-rules rows. Plan-reference grep outside docs/plans: only timestamps, version numbers and rule ids (S-1..S-8); commit messages since 2da09f6 clean. Compatibility grep: Dispels "upgrade" is a spell rank, Program.cs SetCompatibleTextRenderingDefault is WinForms; desk's three removed keys stay in its fixture because the owner's real settings file still has them. Cleanup audit: docs/reviews/cleanup-audit-2026-12-05.md, triaged (R012, R013 waiting for the owner, owner questions in G.4). Lessons moved to the roadmap with origin commits; pre-mortem calibrated (PM-19 Inconclusive). Module switch, row left open: test_modules shows that a part that is off registers nothing, for a synthetic module; test_dependencies switches each part off alone and all off and checks for no Lua error and the owned secure frames. A cold-load test per real module proving it registers nothing is not there; deferred as roadmap R014.
Open, R014 (agent, deferred) and the owner's: manual-actions G.2 (DeleteCheapestItem and Faster Loot off), G.3 (merge to main), G.4 (audit decisions), G.5 (sign-off); the roadmap row turns DONE with its closing commit at sign-off.

Closing evidence (2026-12-05, after febb825): the owner answered G.2-G.5 ("1. all fixes approved. 2. approved. 3. keep design history, archive them 4. delete if it adds no value. 5. remove 6. remove for now, we might add era later. 7. They are uninstalled 8. merge after all fixes 9. signed off"). Done since the gate: R013 fixes (5a34f63), the audit decisions M3, M4, L1 and WoW Forever only (3e7f23f, P020), the rest of the other-client paths (6f3a048, R015), one window builder with every window draggable (5c85832, R012) and the per-part cold-load test (febb825, R014), each agreed by Codex. python tests/run.py: lint 0 warnings, 949/949. Desk unchanged since 78ed3c4 except desk/docs/implementation.md (a doc line), so the 319-check baseline stands.

---


## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| 2026-12-05 | owner | signed off | "9. signed off", with the gate fixes approved and the merge to main after them ("8. merge after all fixes") |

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
- If docs/plans/archive/inventory/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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
