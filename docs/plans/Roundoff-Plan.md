# Roundoff Plan

Open beside the Finish plan since 2026-12-23 (D006). It holds everything HaploBox still needs: unfinished work, open checks, known bugs, and ideas discussed but never planned. The ten earlier plans are closed and kept in docs/plans/archive/.

Your list of things to do, with steps and reasons, is `docs/plans/Your-Checks.md`; `docs/plans/roundoff/manual-actions.md` is its short register.

## Collaboration model

| Field | Value |
|---|---|
| Mode | `coordinated` |
| Primary owner | Claude Code (driver), paired with Codex (navigator, review snapshot on) |
| Resume safety | required |
| Parallel branches | `no` |
| Notes | Worktree D:/repos/HaploBox-dev, branch `all-in-one`; the game loads it through a junction. Commit and push on `all-in-one` are granted; a merge to main needs the owner's word. The owner is product-owner for in-game checks, scope answers and merges. |

### Checkpoint gate

Before a box is done:

- The box, the subject's Progress log, the tracker (§5) and manual-actions.md are up to date.
- `python tests/run.py` passes with 0 lint warnings, or the blocker and its command are recorded.
- A box that changes behaviour records what was observed against what was expected. A green test run alone does not close it.
- Docs that depend on the change are updated in the same checkpoint, or the log says why none are.
- Reuse and orphan searches are stated in the log and in the review request (docs/code-rules.md).
- The navigator agreed on the exact bytes; the checkpoint is committed and pushed. Pushed history is never rewritten.
- Code, commit messages and branch names carry no plan, box or decision IDs.

## 1. Subject

In scope: every open box, check and gate of the earlier plans; the open bugs; the open items of the 2026-12-18 codebase review; and the roadmap notes and owner requests that never got a plan. The program ends with this plan's gate.

Out of scope: the items under "Parked by the owner" below. They return only on the owner's word.

### Parked by the owner

| Item | Why it is parked |
|---|---|
| Classic Era support | Owner 2026-12-05: "we might add era later". The `SendAddonMessage` return branches in Core.lua stay for it (owner 2026-12-19). |
| Profession skills on the team frame | Owner 2026-12-20: no use for it yet. |
| A blessing per class or role in the buff watch | Owner 2026-12-18: any blessing counts now, per class later. |
| WoW's graphics device recovery on a Desk swap (backlog R006) | Not seen since the equal follower slots of 2026-12-02. It comes back when it happens again. |

Not coming: boss timers (BigWigs and LittleWigs stay) and a loot browser or dungeon journal (AtlasLoot and Forever Dungeon Journal stay).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| An old item is lost in the move | Work silently dropped | carried-over.md lists every open item with its new box; the reviewer checks it against the archive |
| Most boxes wait for the owner in game | The plan stalls | Checks are grouped into play sessions, unblocking ones first; agent boxes that need no check go on meanwhile |
| Retiring QuestieDB too early | Guides, pins and tracker lose data | It goes only after the parity numbers, the trials and the owner's word (02.13, 02.14) |
| New look work breaks windows that are fine | Regressions late in the program | Subject 08 starts after the checks of 06; each new part has a switch |

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program rules, decisions, lessons, backlog |
| docs/code-rules.md, docs/design-notes.md, docs/compliance.md | Code, Forever API and policy rules |
| docs/plans/archive/ | Research, decisions and pre-mortems of the earlier plans. A carried box keeps the decisions of the plan it came from |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | The Forever client's UI source |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | The game loads the Lua files |
| Test and lint | `python tests/run.py` | luacheck, ruff, syntax, bindings, behaviour; 2281 tests passed at the start |
| Game touch points | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | After a client update and at the gate |
| Desk | `desk/test.ps1` | All groups need Desk closed and an idle desktop |
| Facts build | `python tools/guide_facts.py` | Subject 02 |

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/roundoff/00-close-old-plans.md` | Close the old plans and carry everything over | — |
| 01 | `docs/plans/roundoff/01-bugs.md` | Open bugs and the busy-city cost | 00 |
| 02 | `docs/plans/roundoff/02-guides.md` | Guides: facts, recorder, arrow, dungeons, trial | 00 |
| 03 | `docs/plans/roundoff/03-rares.md` | Rares, treasures and events | 00 |
| 04 | `docs/plans/roundoff/04-profession-guides.md` | Profession guides | 00 |
| 05 | `docs/plans/roundoff/05-built-parts.md` | Built parts that wait for a check | 00 |
| 06 | `docs/plans/roundoff/06-skins-and-carried-checks.md` | Skins and the checks earlier plans carried | 00 |
| 07 | `docs/plans/roundoff/07-settings-and-look.md` | Settings window, look options, tracker comfort | 06 |
| 08 | `docs/plans/roundoff/08-styling-pass.md` | The big styling pass | 06 |
| 09 | `docs/plans/roundoff/09-dungeon-navigation.md` | An arrow inside dungeons | 02 |
| 10 | `docs/plans/roundoff/10-program-close.md` | Clean-up, gate, merge, sign-off | 01-09, 11 |
| 11 | `docs/plans/roundoff/11-routes.md` | Levelling routes: licence, a reader for HaploLeveling, guide | 00 |

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-22 | One open plan | The ten earlier plans are closed and archived; every open item moves here | Owner: "I want to close off all old plans ... EVERYTHING we still need to finish, check, test, as well as unplanned things we discussed" | carried-over.md |
| D002 | 2026-12-22 | Short plan shape | No new tooling research: the stack, sources and tools are settled in the archived plans. The plan keeps the template's sections and leaves out its long default texts | The owner called the old plans a mess; docs/code-rules.md already holds the rules | — |
| D003 | 2026-12-22 | One guide trial, proposed | The guide trials of the Questing plan and the Guides plan are the same play, so they run as one trial here. The owner confirms at 02.13 that it replaces the older ones; if not, those return as boxes | The Guides plan left this decision to the owner | 02.11-02.13 |
| D004 | 2026-12-22 | Checks that no longer apply | Dropped: the follower window-size check (the size detection was removed, roadmap P029), the error catcher beside BugSack (the owner deleted BugSack on 2026-12-17) and Combat's merge to main (merged since) | Nothing left to check | carried-over.md |
| D005 | 2026-12-22 | No look options | Subject 07 is dropped: settings tabs, look preset, wheel scaling, flat-colour skin and planned tracker work. What bothers the owner in play is reported as it comes up and becomes a box in the subject it belongs to | Owner: "none of these. ill keep remarking as we play if things need changing" | 07 |
| D006 | 2026-12-23 | The styling pass moved | Subject 08 closes as moved to the Finish plan (docs/plans/Finish-Plan.md, its D007): 08.2 is its 07.1, 08.3 is built in its subjects 06 to 08, 08.4 is its 11.1 and 11.3. This plan's in-game checks still come first | Owner: "Move to Finish"; "Roundoff first" | 08 |
| D007 | 2026-12-24 | No arrow inside dungeons | Subject 09 is dropped. The guide arrow keeps stopping at the instance door; the dungeon guide says what to do inside | The client gave no position and no map inside the one instance read (UnitPosition "nil nil nil 189"); owner: "drop it." | 09 |
| D008 | 2026-12-25 | One addon, the package under GPL-3.0 | HaploBox takes in the levelling routes of the owner's HaploLeveling project (D:/repos/ForeverLeveling), whose facts come from GPL-3.0 databases. The package is then released under GPL-3.0; HaploBox's own files keep their MIT notice, and the route data and anything taken from GPL addons is marked GPL-3.0, so the GPL parts can be swapped out later. Order: (1) HaploLeveling is tested in the game as its own addon; (2) the package licence and credits are switched; (3) only the route data, the dungeon and chain lists and the team grading move in, shown by HaploBox's own guide window, arrow, team sync and quest automation; (4) the planner stays in its own repository as the build tool, and its Guides folder is never shipped. Nothing is switched before (1) | Owner: "nah i want 1 addon to rule them all. I guess we go GPL."; then the owner pasted their other session's advice, ending "go GPL for the package, keep our own files MIT, test the routes in game first", without adding words of their own: taken as the decision, the owner can correct it. That session reports, not re-measured here: of the 1,974 quests the 20 routes use, open data alone knows giver, turn-in, objectives and a place for 1,231 and the pre-quest links too for 988. Replaces the owner's decision of 2026-12-20 (own guides, MIT, no GPL facts) from step (2) on | 02.15-02.17 |
| D009 | 2026-12-25 | No separate addon, the data comes in directly | Step (1) of D008 is withdrawn: HaploLeveling is not installed or tested as its own addon. The route data comes into HaploBox directly (subject 11): first the licence switch, since the data is GPL-3.0, then the data and its reader, then the guide shows the routes. The routes are first played inside HaploBox | Owner: "i don't want the addon copied. Just take the data into HaploBox." and "Haplobox stays the only addon" | 11; 02.15 |
| D010 | 2026-12-25 | The routes are read from HaploLeveling at run time | HaploLeveling stays a separate, optional GPL-3.0 addon. HaploBox ships none of its route, quest or dungeon data and copies none into its files, tests or saved data (a route key and a step number may be saved; tests use made-up routes). It reads the routes through the global HaploLeveling when that addon is loaded and its API is 1, shows them in its own guide window, arrow and team mode, and sets HaploLeveling.StandBy while it does (changed 2026-12-25, later that day, on the owner's "when haplobox is installed with the HaploLeveling addon, i don't want to see the HaploLeveling addon's own guide screens etc": with the part Levelling routes on, HaploLeveling stands by for the whole session). Without HaploLeveling the guide is as today. This replaces D009 and step (3) of D008; the package stays GPL-3.0. The three unsettled inputs of the route data belong to the other repository and no longer block HaploBox | Owner, in Your-Checks.md under G3: "neither a nor b. Nothing gets imported, so no rebuild is needed.", followed by a block they placed there as a quote from their other session, which states the rest and says "This replaces the earlier decision to bring the routes into HaploBox directly." It withdraws the owner's earlier "Haplobox stays the only addon" | 11 |

## 5. Master progress tracker

| Done | # | Subject | Status | Boxes |
|---|---|---|---|---|
| [x] | 00 | Close the old plans | DONE 2026-12-22 | agent |
| [ ] | 01 | Open bugs | 01.17 to 01.19, 01.21, 01.26, 01.31 done 2026-12-24. 01.2 closed without change and 01.11 done (/hb cpu removed) 2026-12-24. WAITS on the owner: 01.20 (built 2026-12-24: an empty auto-loot window is closed; their look, N5), 01.28 (built 2026-12-26: an offered delivery the bags hold is picked; their look, N2), 01.8 (01.7), 01.16 (01.15) | agent and owner |
| [ ] | 02 | Guides | WAITS on session 1 | agent and owner |
| [ ] | 03 | Rares | WAITS on the probe (03.1) | agent and owner |
| [ ] | 04 | Profession guides | WAITS on owner checks (04.1, 04.6, 04.8); the guide itself is built | agent and owner |
| [ ] | 05 | Built parts | WAITS on checks | mostly owner |
| [ ] | 06 | Skins and carried checks | WAITS on checks | mostly owner |
| [x] | 07 | Settings window and look | ABANDONED 2026-12-22 (D005) | none |
| [x] | 08 | Styling pass | MOVED 2026-12-23 to the Finish plan (D006); 08.1 closed 2026-12-23 (Captain Hindsight: CLOSE) | agent |
| [x] | 09 | Dungeon navigation | DROPPED 2026-12-24 (D007): no position inside an instance; the owner: "drop it." | agent and owner |
| [ ] | 10 | Program close | TODO | agent and owner |
| [ ] | 11 | Levelling routes read from HaploLeveling | 11.1, 11.2 done 2026-12-25. D010 (2026-12-25): no import; 11.3 and 11.9 abandoned. 11.10 built and 11.4 in part 2026-12-25 (tests only). 11.11 done 2026-12-25 (the API answered in the game). WAITS on the owner's 11.7 alone (three parts to switch on); NEXT for the agent: the rest of 11.4, then 11.5 | agent and owner |

## 6. Cross-cutting principles

1. KISS, YAGNI, DRY. docs/code-rules.md binds every change.
2. Every box has an owner and a stable ID. Owner boxes are mirrored in manual-actions.md.
3. Every part can be switched off and is off by default in code; on the owner's PC new parts are switched on.
4. WoW Forever only. Check every game API on the Forever UI source or in game.
5. Secure frames, bindings and attributes change only out of combat. One click or key is one action across toons.
6. HaploBox stays MIT. Facts come only from ForeverQuestDB, EG Link, the client and our own recordings; GPL, proprietary and unlicensed sources give ideas at most. Polestar data and Zygor-derived guides are not opened, and guide sites are not scraped. From the licence switch of D008 and D009 on (11.2) this principle is replaced: GPL-3.0 sources may then be used and are marked as such; proprietary and unlicensed sources, Zygor-derived guides and paid guides stay out. From D010 on: the rule stays as it is for everything HaploBox ships; reading an addon the player installed, at run time, is allowed and copies nothing (HaploLeveling, as with QuestieDB).
7. The owner uninstalls a replaced addon only after checking HaploBox's version.
8. Integration analysis before new code. Work with real risk gets a pre-mortem first (03, 04, 09).
9. Findings are fixed in the unit that finds them. Lessons go to lessons.md as they happen.
10. A subject closes with a sweep of the touched files and a Captain Hindsight verdict `CLOSE` (the `captain-hindsight` skill).

## 7. Gate review

- [ ] Every subject is DONE, or abandoned with a decision.
- [ ] Every row of carried-over.md has an outcome.
- [ ] The verification commands pass.
- [ ] Every changed behaviour was exercised and recorded; every subject has a `CLOSE` verdict.
- [ ] New parts: switch, cold-load test, no undisclosed unused surface.
- [ ] No temporary probe or diagnostic is left (10.3).
- [ ] Shipped facts have an allowed source; README Credits name ForeverQuestDB and EG Link.
- [ ] Shipped code and commit messages carry no plan references.
- [ ] README and the living docs match what ships.
- [ ] The cleanup audit ran and every finding has an outcome.
- [ ] The owner played with every part on: open world, dungeon, in and out of combat, no blocked action.
- [ ] Lasting decisions and lessons moved to docs/roadmap.md; the backlog has no open row except parked ones.
- [ ] main merged on the owner's word.

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| | | | |
