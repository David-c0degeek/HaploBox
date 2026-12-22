# Extras Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/extras/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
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
| Notes | Started in its own worktree D:/repos/HaploBox-plan12 on branch next-features (owner, 2026-12-18) while a visual styling pass ran in D:/repos/HaploBox-dev; that pass landed (05cee89) and next-features was merged into all-in-one (D018), so work continues on all-in-one in D:/repos/HaploBox-dev. Pair session to be anchored at D:/repos/HaploBox-dev (review snapshot on). Remote: origin (github.com/David-c0degeek/HaploBox). Commit and push granted on all-in-one. The owner is product-owner for scope answers, in-game checks and merges. |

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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/extras/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---


## 1. Subject

Plan 12 of the roadmap in docs/roadmap.md: Extras. Three features from the roadmap notes the owner asked for on 2026-12-18: (1) a buff watch, one row per team member with the buffs that member should have as icons, present shown normally and missing in red, each toon's own class self-buffs included (roadmap note, 2026-12-12); (2) profession guides, skill-up paths per profession in the guide window with a profession pick (roadmap note, 2026-12-15); (3) seasonal event quests shown while their holiday runs (roadmap note, 2026-12-11). Subject 00 found a defect in what HaploBox hides today (research §3.1): its fix belongs to subject 01.

Out of scope: the visual styling pass (another session); dungeon navigation and walking maps (roadmap note for the very end).

**Scope: owner answers 2026-12-18 (00.9, D002-D016).** All three subjects, in the order 01 event quests, 02 buff watch, 03 profession guides; all 12 professions.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Copying threshold, quest or buff data from GPL or proprietary addons | Licence breach (HaploBox is MIT) | What's Training (MIT) may be adopted with its notice; every other number comes from the game, QuestieDB read at runtime, or our own observation (§6.20, §6.28); gate grep |
| Buff state hidden in combat (secret auras) | A watch that is wrong in combat | The game's aura container draws present buffs by spell ID; an in-game probe before the in-combat design is built (research §1.2) |
| Click-to-cast buttons in combat or across toons | Taint, or a remote action that breaks the one-click rule | Secure buttons set only out of combat; a click casts on the clicking toon's own client only (docs/compliance.md) |
| The calendar read changes shared calendar state or the player's filters | A surprised player, a broken Calendar window | Read only, no CVar flipped; month view restored; Darkmoon filter respected (research §3.3) |
| Merge conflicts with the visual pass | Lost work | Own worktree and branch; merge after that pass lands; small, file-local changes |

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, notes (buff watch, profession guides, event quests), decisions, lessons, backlog |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| docs/plans/archive/extras/pre-mortem.md | Subject 02 pre-mortem: PM-1, PM-2 with their guardrails and resolutions |
| docs/plans/archive/extras/research.md | Subject 00 findings with evidence, proposed subjects, owner questions |
| docs/plans/archive/Questing-Plan.md and docs/plans/archive/questing/ | The guide, its window, its picker and the quest pins this plan extends |
| The owner's installed addons (QuestieDB read at runtime; What's Training's recipe data, MIT) | Data sources; read only |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: auras and aura containers, trade skills, calendar |
| Auras.lua, Party.lua, Buffs.lua, UnitKit.lua, Dispels.lua, Training.lua, Guide.lua, GuideWindow.lua, QuestLog.lua, TownServices.lua, QuestDB.lua, QuestTargets.lua, QuestPins.lua | Existing code the subjects extend (research §1-§3) |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings and the behaviour harness; baseline 2028/2028 at the start of this plan (00.3) |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| Blizzard touch points | run inside the Test command | Every tagged game touch point against its contract (docs/code-rules.md) |
| In game | owner checks in manual-actions.md | Behaviour the harness cannot show |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/extras/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/extras/01-event-quests.md` | Seasonal event quests (and the hidden-quest defect) | 00 |
| 02 | `docs/plans/archive/extras/02-buff-watch.md` | Buff watch | 00 |
| 03 | `docs/plans/archive/extras/03-profession-guides.md` | Profession guides | 00 |
| 04 | `docs/plans/archive/extras/04-interact-glow.md` | Interact glow (the soft-interact object glows by kind, Lueur's effects) | 00 |
| 05 | `docs/plans/archive/extras/05-gathering-tooltips.md` | Gathering tooltips (the skill a herb, vein or beast needs, with its colour steps) | 00 |

Proposed order (owner to confirm, 00.9 Q0): 01 first, as it fixes quests hidden all year today and is the smallest; then 02; then 03, the largest.

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan (architecture, contracts, policy) also graduates to the program decision log in docs/roadmap.md, cited in the Refs column.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-18 | Own worktree | Plan 12 is built in D:/repos/HaploBox-plan12 on branch next-features and merged into all-in-one after the visual pass lands | Owner's choice: the visual pass edits Party.lua, Auras.lua, Buffs.lua in HaploBox-dev | Collaboration model |
| D002 | 2026-12-18 | Order | 01 event quests, 02 buff watch, 03 profession guides | Owner, Q0: "yes" | research §4 |
| D003 | 2026-12-18 | Quests hidden by mistake | Show the quests hidden only by specialFlags bit 2 and the non-event "Special" (-284) quests, on the owner's condition that quests not available (holiday quests outside their event, and the like) stay reliably hidden: an event quest is known by its holiday sort, by HaploBox's own table of event quest IDs for -22, -284 and the Darkmoon Faire quests filed under cities, and a quest under -22 missing from that table stays hidden (fails closed). 01.1 checks the condition before the change ships | Owner, Q1: "if we can RELIABLY hide quests that simply aren't there / available ... then yeah" | research §3.1-§3.2; 01.1 |
| D004 | 2026-12-18 | Which holidays are on | Read the game's calendar (no setting or filter changed; the month view restored), with a switch per holiday in the settings as a manual override | Owner, Q2: "a with c as manual override" | research §3.3; 01.3, 01.5 |
| D005 | 2026-12-18 | Darkmoon Faire site | Worked out from the month, once an in-game check confirms Forever's rotation; until then its quests show at no site | Owner, Q3: "b" | 01.4, 01.6 |
| D006 | 2026-12-18 | Buff watch home | The Team buffs window grows into the buff watch (a row per member, missing on the left in red, present on the right); "Buffs everyone should have" is retired | Owner, Q4: "a" | 02 |
| D007 | 2026-12-18 | Which buffs | Automatic: the buffs anyone in the team can cast on others and each toon's own self-buffs; plus the owner's own buff list (food buff, the sleeping bag buff and the like), each with a condition such as "below level 60" and the members it applies to; a switch per buff per member | Owner, Q5: "c", "i also want ... food buff, sleeping bag buff under lvl 60 etc" | 02 |
| D008 | 2026-12-18 | In combat | The game draws present buffs over the red icons (aura container limited to spell IDs) if the in-game probe shows it works; else the last list read before the fight, dimmed | Owner, Q6: "b falling back to a" | 02.1, 02.2 |
| D009 | 2026-12-18 | Click to cast | A click on a missing icon casts that buff on that member, on the clicking toon's own client, out of combat; nothing reaches another toon's actions (the client allows a cast only from that client's own key or click) | Owner, Q7: "b"; compliance.md one-click rule | 02.8 |
| D010 | 2026-12-18 | Blessings | Any blessing counts; a blessing per class or role later | Owner, Q8 | 02 |
| D011 | 2026-12-18 | Profession numbers | HaploBox records what each toon's profession window shows (difficulty, grey level, skill) and the paths are built from those records plus our own play; no numbers from AtlasLoot, Zygor or Wowhead | Owner, Q9: "a"; §6.28 | 03.2, 03.5 |
| D012 | 2026-12-18 | Recipe base | Adopt What's Training's MIT recipe tables with its notice | Owner, Q10: "yes" | 03.1 |
| D013 | 2026-12-18 | First release | All 12 professions | Owner, Q11: "a" | 03.5 |
| D014 | 2026-12-18 | Team | Each toon follows its own profession guide; the leader sees each toon's profession skills on the team frame | Owner, Q12 | 03.7 |
| D015 | 2026-12-18 | Profession pick | Automatic from the toon's own professions, and a pick beside the zone pick on the quest log's Guide page | Owner, Q13: "c" | 03.6 |
| D016 | 2026-12-18 | Backlog R006 | Stays deferred | Owner, Q14: "yes" | roadmap R006 |
| D017 | 2026-12-18 | Pre-mortem | Subject 02 starts with a pre-mortem (secure click-to-cast buttons, a retired setting, aura reads in combat); 01 and 03 do not (no secure frames, no message beyond the team) | §6.23 | 02.0 |
| D018 | 2026-12-18 | Back to all-in-one | The visual pass landed (05cee89); next-features merged into all-in-one and the plan continues in D:/repos/HaploBox-dev | Owner: the other session finished | Collaboration model, §6.19 |
| D019 | 2026-12-18 | Interact glow | The soft-interact object glows by kind as in Lueur, in a part of its own ("Interact glow"), separate from Gathering nodes | Owner: "Seperate yes, cause the Gathering nodes i don't use, its... subpar" | 04 |
| D020 | 2026-12-18 | Sparkles retired | Gathering nodes loses its sparkles and their setting; the new part replaces them | Owner: yes to the settings change | 04.4 |
| D021 | 2026-12-18 | All 15 effects | Every Lueur effect, adopted from Lueur 2.2.1 (MIT per its CurseForge licence page) with its notice | Owner: "all 15" | 04.3 |
| D022 | 2026-12-18 | Order | Subject 04 now, then the buff watch (02.3 on) | Owner: "now then buff watch" | 04, 02 |
| D023 | 2026-12-19 | Buff families | 15 families by spell ID: on others Arcane Intellect, Fortitude, Divine Spirit, Shadow Protection, Mark of the Wild, Thorns, any blessing; self Mage/Ice/Frost Armor, Inner Fire, Demon Armor/Skin, Lightning Shield, Trueshot Aura, Battle Shout, any aspect, any paladin aura. A family counts every rank, the group version and its exclusive members; the cast is the first line known, highest rank (preference: Mage Armor, Ice, Frost; Demon Armor; Kings, Might, Wisdom; Hawk; Devotion). Out: situational or proc buffs (Amplify/Dampen Magic, Unending Breath, Righteous Fury), weapon poisons and imbues (not auras). Every ID is checked in game with /hb buffids; 22 of the 147 are not in the Forever trainer data | Agent, pair challenge: D007 means every maintained family, including Battle Shout, aspects and auras; per-member switches turn off what is not wanted | 02.3 |
| D024 | 2026-12-20 | Team frame skills deferred | The leader's view of each toon's profession skills (D014's second half, 03.7) waits until the owner sees a use for it | Owner: "deferr, i dont see the use of it yet" | 03.7 |
| D025 | 2026-12-20 | Gathering tooltips | Hovering a herb, an ore vein or a beast shows the skill it needs, either only that or every colour step (red, orange, yellow, green, grey) with its level, picked in the settings; WoW Forever's numbers (research §6) | Owner: "i want to see the skill needed as well as skill up range and color per range ... You should be able to select what you can show" | 05 |
| D026 | 2026-12-20 | One node table, one skill line | Gathering nodes' node table moves to GatherSkills.lua for both parts; its tooltip skill line and setting (nodeSkill) are retired for Gathering tooltips, losing that line on minimap tooltips; veins only Classic lists keep their need | Agent, pair review: two parts must not add two skill lines to one tooltip; the owner does not use Gathering nodes (D019); one user, no legacy | 05 |

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/extras/00-tooling-research-and-readiness.md` | DONE 2026-12-18 (owner answers D002-D016; hindsight CLOSE) | agent: 8, product-owner: 1 | yes (00.9) |
| [ ] | 01 | `docs/plans/archive/extras/01-event-quests.md` | IN PROGRESS (01.1-01.3, 01.5 done) | agent: 6, product-owner: 2 | yes (01.4, 01.7) |
| [ ] | 02 | `docs/plans/archive/extras/02-buff-watch.md` | TODO | agent: 8, product-owner: 2 | yes (02.2, 02.9) |
| [ ] | 03 | `docs/plans/archive/extras/03-profession-guides.md` | TODO | agent: 6, product-owner: 3 | yes (03.3, 03.5, 03.8) |
| [ ] | 04 | `docs/plans/archive/extras/04-interact-glow.md` | IN PROGRESS | agent: 4, product-owner: 1 | yes (04.5) |
| [ ] | 05 | `docs/plans/archive/extras/05-gathering-tooltips.md` | IN PROGRESS | agent: 2, product-owner: 1 | yes (05.3) |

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
10. **Lessons land in `docs/plans/archive/extras/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads HaploBox through a junction; before an in-game check the owner confirms which tree it points at. Work happens on branch all-in-one in D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (roadmap P017). Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed or reference addons implement, the subject's Integration analysis compares them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. What's Training is MIT (adopt with its notice); QuestieDB is read at runtime only; Questie, AtlasLoot (GPLv2), Decursive (GPLv3), EllesmereUI, Zygor and TradeSkillMaster are ideas only (research). Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/extras/pre-mortem.md once a subject's pre-mortem box creates it; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** A HaploBox part that replaces an addon's feature names that addon; while both are loaded, only one acts (the part stays passive where both would, and says so). The owner uninstalls a replaced addon only after checking the HaploBox version in game (manual action).
28. **Runtime data, not copies.** No table from a GPL or proprietary addon is shipped (skill thresholds, holiday quest lists, buff lists). Data comes from the game at runtime, QuestieDB read at runtime, What's Training's MIT tables with their notice, or HaploBox's own tables written from our own play and the game's reports; quest and spell IDs are facts, checked in game.
29. **The team is the point.** Every subject says what the team adds over a single-client addon (the leader sees every toon's missing buffs and skills; event quests for the whole team), or records why nothing does.
30. **Pre-Mortem obligations** live in docs/plans/archive/extras/pre-mortem.md; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.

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
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/extras/`, the plan filename `Extras-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/extras/`, `Extras-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/archive/extras/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/archive/extras/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/archive/extras/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] Every open refactor backlog item done, or deferred by the owner with a reason, before subject 01 starts (P018): R006 deferred (owner, 2026-12-17: still not seen).
- [ ] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event or registry call); with the part off, the game's (or the replaced addon's) behaviour is back after /reload.
- [ ] No code or data from a reference addon shipped: grep the addon for copied tables (§6.20, §6.28).
- [ ] Every new click-to-cast or single-client action has a docs/compliance.md row.
- [ ] No taint: with every new part on, the owner plays with the team in the open world and a dungeon, in and out of combat, with no "blocked action" message (manual-actions.md).
- [ ] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [x] Branch next-features merged into all-in-one after the visual pass landed (2026-12-18, D018); all-in-one merged to main only by the owner's decision.
- [ ] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [ ] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [ ] If docs/plans/archive/extras/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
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
- If docs/plans/archive/extras/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
- Modularity: the module can be switched off and then registers no events, hooks, frames, comm kinds or slash words; no module hard-requires another.
- Licence and clean room: no code copied from all-rights-reserved addons; no Syndicator or LegacyTracker source opened.
- Plan references that leaked into shipped code, tests, comments, identifiers,
  commit messages, branch names, PR titles, or PR descriptions.
- If docs/plans/archive/extras/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.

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