# Guides Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

## Collaboration model

| Field | Value |
|---|---|
| Mode | `coordinated` |
| Primary owner | Claude Code (driver), paired with Codex (navigator) |
| Coordinator | same as Primary owner |
| Resume safety | required |
| Parallel branches | `no` |
| Notes | Pair session anchored at D:/repos/HaploBox-dev (review snapshot on). Roadmap plan 13. Remote: origin (github.com/David-c0degeek/HaploBox). Owner granted commit and push on branch all-in-one throughout these sessions (2026-12-02). The owner is product-owner for scope answers, in-game checks and merges. |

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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/guides/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---


## 1. Subject

HaploBox's own levelling guides for both factions, built from its own facts database and its own paths, with no dependency on another guide or its data and no GPL or unlicensed source (D001-D004). In scope: (1) a facts database (quests, NPCs, objects, items and where they are, chains, prerequisites, levels, XP, faction and race limits) built by a rerunnable script from the allowed sources with provenance per record; (2) a recorder that keeps what each toon sees while it plays (quest givers and turn-ins, objective places, NPC and object positions, flight masters and where the toon walked), merged across the account and the team; (3) a route generator that orders steps per zone and level band, with the existing multibox mode; (4) native paths: a walk graph from all recordings, flights and zone crossings, so the arrow follows walkable ground (D003). The guide page, window, tracker and arrow from the Questing plan show the result. Out of scope: dungeon positions (roadmap end-of-program note), profession paths (Extras plan subject 03, which reuses the step model), quest text, any source excluded in §6.20. A requested item leaves scope only by a user decision recorded in §4.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| A source's licence or terms are not what its page says, or change | A shipped fact we may not ship | 00 checks each licence file at a pinned revision (§6.20); the build report names each fact's source, so one source's facts can be dropped and rebuilt |
| Sources disagree or are wrong for Forever | Steps at the wrong place or for the wrong faction | Recordings from play outrank imported facts (rule set in subject 01); the owner's trial runs (manual actions) |
| Farming trails make the arrow wander | Bad directions | Trails feed only the walk graph, never the route (D003); the graph is simplified and checked against straight lines |
| Saved recordings grow large | Load time, SavedVariables size | Sizes measured in 02; grid cells instead of raw points; pruned per zone |
| Replacing QuestieDB reads breaks the existing guide, pins and tracker | Questing features regress | QuestDB.lua stays the one reader; the HaploBox source is a second backend behind the same calls, QuestieDB stays the default until parity (01.4) and the owner's acceptance (05.Q); rollback: the `questFacts` setting back to QuestieDB |

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md (plan 13 row, notes, P017, P018, P020) | Program rules and scope |
| docs/code-rules.md, docs/design-notes.md (S-1..S-8), docs/compliance.md | Code and Forever API rules |
| docs/plans/archive/Questing-Plan.md (subjects 08, 10-12; D014-D019) | The guide, window, arrow, crossings and walked ways this plan builds on |
| docs/plans/archive/Extras-Plan.md subject 03 | The step model profession paths share |
| Owner decisions 2026-12-20 and 2026-12-21 (§4 D001-D004) | Sources, MIT, factions, recordings |
| ForeverQuestDB (CC0), pfQuest (MIT), EG Link output (CC BY 4.0), the Forever client | The only fact sources (§6.20); revisions pinned in 00 |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Forever APIs |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings and the behaviour harness; baseline 2168/2168 at the start of this plan |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| Blizzard touch points | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | Every tagged game touch point against its contract (docs/code-rules.md) |
| In game | owner checks in manual-actions.md | Behaviour the harness cannot show |
| Facts build | `python tools/guide_facts.py` (sources pinned in the script; recorder exports as optional inputs) | Its tests, including a repeat build giving the same bytes, run inside `python tests/run.py` (01.1); ruff covers tools/ |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/guides/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/guides/01-facts-database.md` | Facts database and its build | 00 |
| 02 | `docs/plans/archive/guides/02-recorder.md` | Recorder and team merge; recorded facts over the shipped ones | 00 (02.6: 01) |
| 03 | `docs/plans/archive/guides/03-route-generator.md` | Route generator | 01 (03.5: 04) |
| 04 | `docs/plans/archive/guides/04-native-paths.md` | Walk graph, flights and crossings for the arrow | 02 |
| 05 | `docs/plans/archive/guides/05-trial-and-fixes.md` | Owner trials per faction and fixes | 03, 04 |

---

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan also graduates to the roadmap's Program decision log, cited in Refs.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-20 | Own data, MIT | HaploBox builds its own guides, facts database and paths and stays MIT. Facts only, from ForeverQuestDB (CC0), pfQuest (MIT), EG Link (CC BY 4.0, credit), the Forever client and our own recordings | Owner | §6.20, §6.28 |
| D002 | 2026-12-21 | Factions | Both factions | Owner: "Both factions." | §6.31 |
| D003 | 2026-12-21 | Recordings | The owner plays with the recorder on, but farms while levelling: trails are evidence of walkable ground only; routes and the arrow's line are computed | Owner: "i also farm a TON while going, so the path I follow is NOT ideal" | 02, 04, §6.30 |
| D005 | 2026-12-21 | QuestieDB stays until the trials | QuestieDB stays loaded through subject 05; whether to retire it is asked when 05.3 passes (research §8 Q1) | Agent default under the owner's autopilot instruction ("only stop if you really need me"); the decision is not needed before the trials | 01.3, 05 |
| D006 | 2026-12-21 | Questing checks and Zygor wait | The Questing plan's 08.7-08.9 and 12.5-12.6 and Zygor stay as they are; whether this plan's trials replace them, and Zygor's fate, are asked at 05 (Q2, Q3) | Agent default; nothing earlier depends on it | 04.5, 05 |
| D007 | 2026-12-21 | Bands | No pre-generated bands: the generator works at runtime for each toon's level and zone, as Guide.lua does now; the trials use the team's current band (Q4) | Agent default; the existing guide already generates per toon | 03 |
| D008 | 2026-12-21 | Recordings between accounts | Record on each account (HaploBoxDB is account-wide); team messages for follower facts only if the trials show gaps; no Desk work (Q5) | Agent default, research recommendation | 02.3 |
| D009 | 2026-12-21 | pfQuest | pfQuest's data was extracted from GPL databases (VMaNGOS, CMaNGOS), so under D001's no-GPL rule it is a cross-check in the build report only; nothing from it ships (Q6 option B). Class limits for Forever quests come from recordings and the client | Agent default, the conservative reading of D001; the owner may widen it to option A | 01.1, §6.20 |
| D010 | 2026-12-21 | Walked cells per continent | Walked ground is kept as 20-yard cells in world yards per continent, each with the directions moved out of it on foot, not per zone: world positions are continent-wide, so a zone border needs no crossing step and subject 04 gets one graph per continent | Agent and reviewer; simpler than per-zone cells plus crossings | 02.2, 04 |
| D011 | 2026-12-21 | Recorder export | The game writes no files but SavedVariables, so `/hb recorder export` names the account's saved file to give the build (after a logout or /reload) and the build reads it as data, never as code | Agent and reviewer | 02.3 |
| D012 | 2026-12-21 | Route rules | Visits of 60 yards with turn-ins first; straight-line yards within a continent until the walk graph; toon's map first, then maps by nearest entry; a chain's next quest waits only for a predecessor the guide itself offers or has taken; no tour optimisation beyond nearest next until measured | Agent and reviewer (PLAN #156-#158) | 03 |
| D013 | 2026-12-21 | Walk graph | The walk graph is the raw 20-yard cells with the observed directed steps (no step back by inference, none between cells only both walked in); a way keeps only its turning cells, nothing is cut by line of sight; the legs between a place and its nearest walked cell (40 yards at most) are reported as unverified; the team's merged cells ship inside GuideFacts.lua (walks), not in a file of their own | Agent and reviewer (PLAN #170, #171) | 04 |
| D014 | 2026-12-21 | Travel costs | A way's cost is seconds: walked yards (graph way plus its unverified legs, else the straight line, flagged) at 7 yards a second, or one flight between two known masters; the flight between two masters is the route the game is taken to fly (fewest leg seconds), timed by the measured, InFlight or leg time of that route, plus 30 s for taking it; quickest among those routes only. Ships and teleports stay with the arrow | Agent and reviewer (PLAN #175, #176) | 04 |
| D015 | 2026-12-21 | The arrow's old walks | The walks the guide arrow kept before the walk graph (HaploBoxDB.guidePaths) go into the graph through the facts build only (a chain's consecutive points in neighbouring cells give that step; a zone's continent from the client table UiMapAssignment), never by a migration in the addon; the arrow no longer reads or writes them, and the saved key stays untouched with the account until that build has read it. The learned crossings keep no direction and stay as they are until the owner decides (manual actions) | Agent and reviewer (PLAN #184, #185); owner rule: no saved-data migrations | 04 |
| D016 | 2026-12-21 | Route order by travel time | The guide's route orders visits by Travel seconds but keeps grouping and nearest places in straight yards; one working out shares a search budget of 2000 walked cells, after which its ways are straight-line estimates (an estimated order, the same for every toon on the same data); the working out runs in beats (D018) | Agent and reviewer (PLAN #189, #190; review #191, #192) | 03 |
| D017 | 2026-12-21 | The arrow's learned crossings | Owner: the crossings the arrow learned (HaploBoxDB.guideCrossings) stay as the arrow's fallback where the walk graph has no way, until the graph covers the borders the team uses; they do not become graph steps (they keep no direction) | Owner answer to manual action 04.4 | 04.4 |
| D018 | 2026-12-21 | The guide's rebuild in beats | Owner: a 3x slower rebuild that may stutter is not acceptable. Every rebuild works the steps out in a job of at most 3 ms a beat (pauses at each cost asked, each quest, and inside the walk graph's work), the first beat at once, so a small rebuild still ends in the call; the steps, the team's queue and step, the ask and GuideChanged change together only when the job ends, and only from the latest state: a newer rebuild drops a job under way; a quest log update that changes nothing the quest targets give (HB.QuestTargets.Changes) leaves it running, so the log's frequent updates cannot starve it; a finished job waits for a quest targets update already queued (it may drop the job); switched off applies at once; while a job runs the old step is not sent (resend, request answer, 30 s beat), asked about or moved on by answers, and a request to send it is answered once the new steps apply | Agent and reviewer (PLAN #196 challenge: compute apart from publication; reviews #197, #198: no obsolete result told) | 03, 04 |
| D019 | 2026-12-22 | Dungeon wings by hand | Owner: Forever's added dungeons are offered, and the dungeons played in wings are split (Scarlet Monastery, Dire Maul, Stratholme, Blackrock Spire). No data source splits their quests: QuestieDB files them under the whole dungeon and no open-licensed set has them; checking against guide sites is scraping (owner). So a hand table of each wing's bosses, rares and quest NPCs; a quest goes to each wing whose NPCs it touches, else to every wing marked "(wing not known)"; the recorder later learns wings from play, and a learned wing wins (05.5, after probe 7) | Owner answers 2026-12-22; agent and reviewer (PLAN #201 challenge) | 05.4-05.6 |
| D004 | 2026-12-20 | No author contact | No permission requests; GPL, unlicensed and Zygor-derived sources stay out | Owner | §6.20 |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/guides/00-tooling-research-and-readiness.md` | DONE 2026-12-21 (agent defaults D005-D009; hindsight CLOSE) | agent: 8, product-owner: 1 | yes (00.9) |
| [ ] | 01 | `docs/plans/archive/guides/01-facts-database.md` | TODO | agent: 5, product-owner: 1 | yes (01.5) |
| [ ] | 02 | `docs/plans/archive/guides/02-recorder.md` | IN PROGRESS (02.0-02.4, 02.6 done; waits on 02.5, 02.7, then hindsight) | agent: 5, product-owner: 2 | yes (02.5, 02.7) |
| [x] | 03 | `docs/plans/archive/guides/03-route-generator.md` | DONE (hindsight CLOSE) | agent: 5 | n/a |
| [ ] | 04 | `docs/plans/archive/guides/04-native-paths.md` | IN PROGRESS (04.1-04.4 done; owner checks 04.5, 04.6; hindsight) | agent: 4, product-owner: 2 | yes (04.5, 04.6) |
| [ ] | 05 | `docs/plans/archive/guides/05-trial-and-fixes.md` | IN PROGRESS (05.4 done) | agent: 3, product-owner: 3 | yes (05.1, 05.3, 05.6) |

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
10. **Lessons land in `docs/plans/archive/guides/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (roadmap P017): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Own data, MIT, facts only.** HaploBox stays MIT (D001). Facts (IDs, coordinates, counts, quest chains and prerequisites, levels, XP, faction and race limits) may come only from ForeverQuestDB (CC0), EG Link output (CC BY 4.0, credited in README Credits), the WoW Forever client's own tables and APIs, and HaploBox's own recordings (D001); pfQuest is a cross-check only (D009). Never quest text, never a route or step order taken from another guide. Shipped: structural facts (IDs, types, counts, coordinates, flags, levels, chains); titles and objective text come from the client at runtime when it gives them, else the step says what it knows (an ID or "unknown"). Each source's actual data export is checked for its licence at the pinned revision, not only its code; CC BY 4.0 data keeps its own attribution and is never said to be MIT. Out: Polestar, OpenXP, Ding, RushForever, forever-quests and every GPL or unlicensed guide; the Zygor-derived folders in D:/repos (open-guides, ZygorGuidesViewerForever, zygorupdate) are never opened. No author is contacted (D004). Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/guides/pre-mortem.md once a subject's pre-mortem box creates it; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** A HaploBox part that replaces an addon's feature names that addon; while both are loaded, only one acts (the part stays passive where both would, and says so). The owner uninstalls a replaced addon only after checking the HaploBox version in game (manual action).
28. **Provenance per record.** Every fact the facts database ships names its source (one of the sources in §6.20) and the source's revision; a fact two sources disagree on keeps the one the subject's rule picks and records the other in the build report. The build is a script in the repo that anyone can rerun from the sources; the shipped tables are its output, never hand-edited (hand fixes live in their own table, D-row per kind of fix).
29. **The team is the point.** Routes have the multibox mode the Questing plan built (shared pickups, escorts flagged, the team waits at the same step); recordings from every toon merge on the account and between accounts through Desk's on-disk merge where it fits, or say why not.
30. **Recordings are evidence, routes are computed (D003).** A recorded trail says only that ground can be walked; it never sets the order of steps or the line the arrow takes. Routes come from the facts and a walk graph built from all recordings.
31. **Both factions (D002).** Every subject covers Alliance and Horde; a test per faction where the data differs.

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
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/guides/`, the plan filename `Guides-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/guides/`, `Guides-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/archive/guides/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/archive/guides/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/archive/guides/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] Every open refactor backlog item done, or deferred by the owner with a reason, before subject 01 starts (P018).
- [ ] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event or registry call); with the part off, the game's (or the replaced addon's) behaviour is back after /reload.
- [ ] Every shipped fact has provenance from an allowed source (§6.20, §6.28): the build report lists none other; grep for quest text and for any table copied from an excluded source.
- [ ] README Credits name ForeverQuestDB and EG Link (CC BY 4.0 attribution) for what ships from them.
- [ ] No taint: with every new part on, the owner plays with the team in the open world and a dungeon, in and out of combat, with no "blocked action" message (manual-actions.md).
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
- If docs/plans/archive/guides/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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