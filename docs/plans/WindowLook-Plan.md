# Window Look Plan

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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/windowlook/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 8 of the roadmap in docs/roadmap.md: Window look. Every game window that the Questing plan does not style (character, spellbook and talents, social, group finder, merchant, mail, trade, professions, trainer, collections, system windows and the rest) in the HaploBox look, as switchable groups (owner, 2026-12-09, roadmap P028). The quest windows already have this look (Questing subject 07, QuestWindows.lua on HB.WindowSkin).

**Entry gate.** Nothing past subject 00 starts until the Questing plan has closed (or the owner deferred its open boxes), the owner has answered the design questions in manual-actions.md 00.9, and every open refactor backlog item is done or deferred (P018).

Proposed subjects (research §2; the owner's answers in 00.9 may cut or reorder them):
1. One window-look part (01): a single "Window look" module with one switch per window group; one shared panel spec and one load-on-demand table (window addon name to its windows) instead of QuestWindows's one-off code. The quest windows fold in as one more group (D002).
2. Template windows (02): windows built on the game's ButtonFrame or PortraitFrame templates that the shared spec fits as is (friends, communities and guild, channels, raid, mail, merchant, trade, petition, guild registrar, tabard, item text, dressing room, addon list, pet stable, the bank while Bags is off).
3. Load-on-demand windows (03): the same for windows that load later (spellbook and talents, collections, professions, trainer, macros, inspect, clock, click bindings, item socketing and the rest), skinned when their addon loads, out of combat.
4. Spec variants (04): windows that need their own spec (loot, settings, help, the world map's border, the character window).
5. Controls (05): tabs, buttons, scroll bars, drop-downs and the portrait (kept, styled); one primitive per control kind in WindowSkin, each all or nothing (D002).
6. Custom-art windows (06): achievements, calendar, guild bank, the guild log, the vanilla group finder, the flight master's map frame, guild control, the game menu: each with its own art list (D002).

Out of scope: the barber shop (full screen), Edit Mode's manager, the flight map canvas, static popups and other dialogs, secure community dialogs, the Encounter Journal and the professions book (not on Forever); any change to a window's layout, size or position; anything copied from EllesmereUI.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Taint from touching a game window (the panel manager keeps layout in attributes; some windows hold protected buttons) | "Blocked action" in combat, a window that will not open | Skin, never rebuild (§6.27): no move, size, re-parent, attribute or field write; HookScript and hooksecurefunc only; protected children never touched; load-on-demand windows skinned out of combat; owner check in and out of combat |
| A client update renames a frame or parentKey | The window silently stays unskinned, or a half skin | All or nothing per window and per control kind (§6.28); every path a contract in tests/blizzard/contracts.json, so check.py flags the rename |
| Another HaploBox part already handles a window (Bags parks the bank, Supplies anchors to trade, WorldMap moves the map, Vendor adds Train all, spell pages anchor to the spellbook) | Double art, a panel under our edge | Integration analysis per subject names each part; the bank is skinned only when Bags is off; our edge stays inside the window |
| Another skin addon (EllesmereUIBlizzardSkin) skins the same windows | Double art | Detect it being loaded and stay passive for that window group, saying so, as WorldMap does for Leatrix Maps |
| A window looks wrong in a way the harness cannot show | Ugly or unreadable window | Every group off by default in the addon (D002); the owner checks each in game |

Rollback: every group is its own switch; switching it off gives the game's look back at once (a protected window in combat when combat ends), and the part switch off with a /reload removes it all; main keeps the last merge until the owner merges again.

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order (P028), rules, notes, decisions, lessons, backlog |
| docs/code-rules.md | Shared helpers (HB.WindowSkin, HB.Style, AnchorSafe), review checklist |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| docs/plans/windowlook/research.md | Subject 00 findings: window inventory with Forever file:line, template fit, risks, reference addons |
| docs/plans/questing/07-quest-windows.md, docs/plans/questing/pre-mortem.md (PM-11..PM-13) | How the quest windows were skinned and the risks already predicted |
| docs/plans/windowlook/pre-mortem.md | PM-1..PM-5 for this plan, each with Plan refs |
| WindowSkin.lua, QuestWindows.lua, Bags.lua, Supplies.lua, WorldMap.lua, Vendor.lua, SpellbookPages.lua, Options.lua | Existing code the subjects extend or must not disturb (research §1, §3) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: every window, template and control |
| D:/repos/HaploBox/concept/EllesmereUI/EllesmereUIBlizzardSkin | Ideas only (all rights reserved): one engine, a primitive per control kind, per-window switches |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings, Blizzard contracts and the behaviour harness; baseline 1663/1663 at 2836903 |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| Contracts | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | Every window and path pinned; run inside the Test command |
| In game | owner checks in manual-actions.md | Looks, combat behaviour, taint |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/windowlook/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/windowlook/01-window-look-part.md` | One window-look part: groups, shared spec, load-on-demand table | 00 |
| 02 | `docs/plans/windowlook/02-template-windows.md` | Template windows | 01 |
| 03 | `docs/plans/windowlook/03-load-on-demand-windows.md` | Load-on-demand windows | 01 |
| 04 | `docs/plans/windowlook/04-spec-variants.md` | Windows with their own spec | 01 |
| 05 | `docs/plans/windowlook/05-controls.md` | Tabs, buttons, scroll bars, drop-downs, portrait | 01 |
| 06 | `docs/plans/windowlook/06-custom-art-windows.md` | Custom-art windows (skin or leave) | 01, 05 |

---

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan also graduates to the roadmap's Program decision log, cited in the Refs column.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-11 | Plan drafted, scope pending | Subjects proposed from the read-only research; the design questions (manual-actions.md 00.9) wait for the owner; no implementation before the entry gate (§1) | Design choices are the owner's | research §2; roadmap P028 |
| D002 | 2026-12-11 | Owner's design answers | (1) The quest windows fold into the one Window look part as one more group. (2) Every group is off by default in the addon; on the owner's PC every part is switched on. (3) Controls too: tabs, buttons, scroll bars, drop-downs (subject 05 in scope). (4) The portrait is kept, in the HaploBox style where possible. (5) Custom-art windows are skinned (subject 06 in scope). (6) The auction house is skinned only while TSM shows the game's window (its "Blizzard UI" mode); in TSM's own mode it is left to TSM. (7) The bank window is skinned (while the Bags part is off, since Bags replaces it otherwise). In-game checks (00.10): CollectionsJournal is protected, so it is skinned only out of combat and nothing of ours is created on it in combat; the group finder is the vanilla style window (subject 06); item text and open mail keep their parchment; transmog and item upgrade windows exist (subject 03) | Owner's choice | manual-actions.md 00.9, 00.10 |
| D003 | 2026-12-11 | Entry gate passed by the owner's word | The owner said "start" (2026-12-11) with the Questing plan's escort checks (02.5, 02.7) and guide checks (08.7-08.9) deferred and its other subjects closed; agent box 02.6 (acting on the escort probe's result) is carried forward with them, blocked on the 02.5 probe, and 08.8 (fixes from the 08.7 notes) on 08.7, by the same instruction; the design answers are in (D002); the refactor backlog's one open item (R006, a Desk swap issue) stays deferred as the owner kept it at the Questing start | The gate allows deferred boxes | Questing-Plan.md §5; roadmap R006 |
| D004 | 2026-12-11 | Controls before the other window groups; no EllesmereUI coexistence code | Owner at 01.4: the quest dialog's Accept/Decline buttons and close X still showed the game's look, so subject 05 (controls) runs next, before 02, and each new group lands with its controls; the owner does not run EllesmereUI ("i just love the way it looks, is organized, and what it offers, thats why we use it as reference"), so 01.3's detection was removed and EllesmereUI stays an ideas-only reference. Group switches now apply at once (a reload was needed and nothing said so) | Owner feedback | 01-window-look-part.md progress 3 |
| D005 | 2026-12-12 | Own windows replace the skins | After the in-game check the owner chose HaploBox's own windows over skinned game windows, all of them in the end (roadmap P030, plan 9 Own windows); the game's art inside them may go. Here: the item interaction and scrapping windows were never seen on Forever and are dropped (03.1 done); the square HaploBox portrait (05.2) and the in-game findings on the spellbook, talents, appearances, character, reputation and skills windows (game art and controls left) move to the Own windows plan, since those windows are to be replaced; the skins stay until their window is replaced. Small findings on windows that keep their skin for now (the add-on list's "Load out of date AddOns" tick box) and on HaploBox's own chat tabs are fixed here | Owner's choice | roadmap P030 |
| D006 | 2026-12-12 | In-game checks deferred | The owner's open in-game checks (01.4, 02.3, 03.3, 04.3, 05.4, 06.2, G.1, G.2) and the subjects' hindsight verdicts that wait on them are deferred; the skins stay switched on and are retired window by window by the Own windows plan (its §6.29). The merge decision (G.3) stays with the owner | Owner's sequencing decision: "yes" to starting the Own windows plan first. Most of these windows are being replaced there; the deferral also covers the windows kept skinned under the Own windows plan's D002 (that plan retired 2026-12-14, roadmap P031) | roadmap P030 |
| D007 | 2026-12-14 | The bank moves to the Skins part, fallback included | The merchant, charter, registrar, tabard, bank and flight master windows move from Window look to the Skins part. The game's bank window is skinned also when the Bags part hands it back for a visit, superseding D002 (7): the owner's goal is every game window in the HaploBox look, and Skins only fades art and adds a child backdrop, which go with the frame when Bags reparents it | Owner: "all good, carry on" (autopilot) after rejecting mixed looks | README Skins |
| D008 | 2026-12-14 | The auction house moves to the Skins part, parked or not | The auction house leaves Window look (its trade group and switch go) for the Skins part, which skins it once when its addon loads, also while TradeSkillMaster parks it off screen at a tiny scale, superseding D002 (6): Skins changes only alpha and adds a child backdrop, so the parked window is unaffected and TradeSkillMaster's "Blizzard UI" mode shows it skinned; WindowLook's scale watch goes | Same program; the owner wants every game window in the HaploBox look | README Skins |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/windowlook/00-tooling-research-and-readiness.md` | DONE 2026-12-11: research, owner answers (D002) baked into the subjects; verdict CLOSE | agent: 8; product-owner: 2 | yes |
| [ ] | 01 | `docs/plans/windowlook/01-window-look-part.md` | IN PROGRESS: 01.1, 01.2 done, 01.3 won't do (D004); owner check 01.4 and hindsight deferred (D006) | agent: 3; product-owner: 1 | yes |
| [ ] | 02 | `docs/plans/windowlook/02-template-windows.md` | IN PROGRESS: 02.1, 02.2 done; owner check 02.3 and hindsight deferred (D006) | agent: 2; product-owner: 1 | yes |
| [ ] | 03 | `docs/plans/windowlook/03-load-on-demand-windows.md` | IN PROGRESS: every agent box done (03.1 answered: item interaction and scrapping dropped, D005); owner check 03.3 and hindsight deferred (D006) | agent: 2; product-owner: 1 | yes |
| [ ] | 04 | `docs/plans/windowlook/04-spec-variants.md` | IN PROGRESS: 04.1, 04.2 done (loot, help, settings, world map with quest log, character window); owner check 04.3 and hindsight deferred (D006) | agent: 2; product-owner: 1 | yes |
| [ ] | 05 | `docs/plans/windowlook/05-controls.md` | IN PROGRESS: every agent box done (the square portrait moves to the Own windows plan, D005); owner check 05.4 and hindsight deferred (D006) | agent: 3; product-owner: 1 | yes |
| [ ] | 06 | `docs/plans/windowlook/06-custom-art-windows.md` | IN PROGRESS: 06.1 done (flight master, guild log, guild control, guild bank, calendar and its dialogs, achievements, group finder; game menu from 01); owner check 06.2 and hindsight deferred (D006) | agent: 1; product-owner: 1 | yes |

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
10. **Lessons land in `docs/plans/windowlook/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads D:/repos/HaploBox (main) through a junction; before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release: saved settings keys may change freely, since every toon runs the latest build. A window looks like the game's until its group is switched on.
20. **Learn from the best, licence-clean.** EllesmereUIBlizzardSkin is all rights reserved: ideas only, no code (research §4). No permissive reference skins Blizzard windows; ElvUI, Aurora and NDui are not in the refs and their licence is checked before anything is read. Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/windowlook/pre-mortem.md (created by box 01.1); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off. The Questing plan's PM-11 to PM-13 (taint, a skin on a changed layout, a load-on-demand window) are the starting point.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Skin, never rebuild.** A window keeps the game's frame, scripts, layout and position; HaploBox fades the game's art and adds its own decoration in a child frame of its own. Nothing moves, sizes, re-parents or sets an attribute on a game window, and nothing writes a field on it (state lives in HaploBox's own weak tables). Hooks are HookScript or hooksecurefunc only. Protected children (spell, binding and secure buttons) are never touched.
28. **All or nothing, and put back.** Every window, and every control kind in it, is skinned only when every piece it needs can be read; otherwise it is left exactly as the game drew it. Switching a group off puts the game's art back at /reload, as the quest windows do. Every window name and parentKey path HaploBox reads is a contract in tests/blizzard/contracts.json, so a client update that renames one is flagged instead of silently left unskinned.

---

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
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/windowlook/`, the plan filename `WindowLook-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/windowlook/`, `WindowLook-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/windowlook/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/windowlook/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/windowlook/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] The Questing plan closed (or its open boxes deferred by the owner) and the owner answered 00.9 before subject 01 started.
- [ ] Every open refactor backlog item done, or deferred by the owner with a reason, before subject 01 started (P018).
- [ ] Every window group can be switched off, and tests/test_cold_load.lua covers it (a group that is off makes no frame, hook, script, event or registry call); with a group off, the game's look is back after /reload.
- [ ] Every skinned window and control kind is all or nothing and puts the game's art back on a refusal (tests per kind, §6.28); nothing moves, sizes, re-parents, sets an attribute on or writes a field on a game window (§6.27).
- [ ] Every window name and parentKey path read is pinned in tests/blizzard/contracts.json and `python tests/blizzard/check.py` passes on the Forever UI source.
- [ ] No taint: with every group on, the owner opens each skinned window in and out of combat (spellbook and talents on a keybind in combat included) and compares with the same attempt unskinned; a refusal the game gives without the skin too is expected, and the pass is no new blocked action or taint from the skin (manual-actions.md G.1).
- [ ] No code copied from EllesmereUI or any other all-rights-reserved addon (§6.20).
- [ ] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression (manual-actions.md G.2).
- [ ] Branch `all-in-one` merged to main only by the owner's decision (manual-actions.md G.3).
- [ ] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [ ] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [ ] Plan handed to reviewer for §8 sign-off

---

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
- If docs/plans/windowlook/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
- Skin, never rebuild: no game window moved, sized, re-parented or written on; every skin all or nothing with the game's art put back on a refusal.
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
