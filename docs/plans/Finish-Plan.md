# Finish Plan

Started on 2026-12-23 on the owner's word (D006). It turns the comparison with DaylightUI (docs/reviews/daylightui-comparison-2026-12-23.md) into work: tools that give a reading where today we wait for play, the places in our code that are worth a check, and the finish of HaploBox's look inside today's style.

The owner's words that bound it, all of 2026-12-23:

- "not asking for its visuals, nor its code. but code is code, game api is game api, and all those can be created by us as well."
- "I like our simple style - the black/gray and the teal colors suit me just fine. the general look is great. its the finishing touches and the lack of completion etc that bother me most."
- "If you want a new / more styles, its as ADDITION, not removing the current \"style\""

Your list of things to do, with steps and reasons, is `docs/plans/Your-Checks.md`; `docs/plans/finish/manual-actions.md` is its short register.

## Collaboration model

| Field | Value |
|---|---|
| Mode | `coordinated` |
| Primary owner | Claude Code (driver, holds the pen), paired with Codex (navigator, review snapshot on) |
| Leads | Claude: code, tests, tools (subjects 00 to 05, 09, 10). Codex: look and UX (subjects 06 to 08): its acceptance criteria are in those files and its verdict on look decides |
| Resume safety | required |
| Parallel branches | `no` |
| Notes | Worktree D:/repos/HaploBox-dev, branch `all-in-one`; every write stays there. Which checkout the game's AddOns junction points at has changed before (docs/roadmap.md), so before any in-game capture or reading its target and the commit it holds are checked and written into the log. Commit and push on `all-in-one` are granted; a merge to main needs the owner's word. The owner is product-owner for in-game checks, scope answers and merges. |

### Checkpoint gate

Before a box is done:

- The box, the subject's Progress log, the tracker (§5) and manual-actions.md are up to date.
- `python tests/run.py` passes with 0 lint warnings, or the blocker and its command are recorded.
- A box that changes behaviour records what was observed against what was expected. A green test run alone does not close it.
- Docs that depend on the change are updated in the same checkpoint, or the log says why none are.
- Reuse and orphan searches are stated in the log and in the review request (docs/code-rules.md).
- The navigator agreed on the exact bytes; the checkpoint is committed and pushed. Pushed history is never rewritten.
- Code, commit messages and branch names carry no plan, box or decision IDs, and no name of another addon.

## 1. Subject

In scope: the check tools, the thirteen candidates, the cost and behaviour items of the report where their own condition is met, and the finish of the look: action buttons, control states, team rows and bars, window edges, settings search feedback.

Out of scope: a new palette or visual language; replacing or removing today's style; rebuilding game windows; an own chat box, tooltip card, mail, auction or profession window; a plugin API, translations, packaging; saved-data migration; and every feature of the report's menu (section 7) until a decision row in §4 brings one in. Roundoff's own boxes stay in Roundoff, except 08 if the owner agrees (00.2). Look work the owner does not select (a no on a styling-list row, a no on the action buttons) is not built: its boxes are abandoned by a decision row.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| A candidate is "fixed" that was never a fault, and the fix breaks what worked | Regression in a part the owner uses daily | Subject 02: contract first, then a reading or a test that shows the fault; no change without one. Each change is its own commit |
| Restyled action buttons taint or block in combat | Keys or clicks fail in a fight | Pre-mortem first (06.1); secure handlers, hit areas, keys and paging untouched; the owner's combat check before roll-out to stance, pet and vehicle |
| The finish drifts into a restyle | The look the owner likes is lost | Subject 07 changes only what the owner marked; before and after captures at Main and follower size; today's values stay the default |
| Tools grow into a second test framework | Cost without use | Each tool box names the Roundoff box or candidate it serves; T3 starts only after one real misuse is shown that today's suite misses |
| Two open plans confuse what is next | Work asked twice, answers lost | 00.1 settles the order; boxes moved from Roundoff are cross-linked once; owner answers go into the plan the same day |

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/reviews/daylightui-comparison-2026-12-23.md and its directory | Findings, evidence kinds, the candidates S1 to S11, tools T1 to T9, cost P1 to P6, behaviour B1 to B8, Codex's look and UX sections |
| docs/plans/roundoff/styling-list.md | Every frame and what is uneven; the owner's marks |
| docs/roadmap.md, docs/code-rules.md, docs/design-notes.md, docs/compliance.md | Program rules, code rules, Forever API and policy rules |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | The Forever client's UI source: the contract for every game touch point |
| D:/repos/DaylightUI | Read for ideas only; all rights reserved. No code, art, text or layout of it enters HaploBox |
| docs/plans/finish/pre-mortem.md | The predictions made before risky work (subject 06), with the box that owns each guardrail |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | The game loads the Lua files |
| Test and lint | `python tests/run.py` | luacheck, ruff, syntax, bindings, behaviour; 2318 tests passed on 2026-12-23 |
| Game touch points | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | After a client update, after a new touch point, and at the gate |
| Desk | `desk/test.ps1` | Only if desk/ is touched |

## 3. Subject file index

| # | File | Subject | Lead | Depends on |
|---|---|---|---|---|
| 00 | `docs/plans/finish/00-readiness.md` | Readiness and the owner's scope answers | Claude | — |
| 01 | `docs/plans/finish/01-check-tools.md` | Tools that give a reading | Claude | 00 |
| 02 | `docs/plans/finish/02-candidates.md` | The places in our code to check | Claude | 01.1, 01.2 |
| 03 | `docs/plans/finish/03-test-fidelity.md` | Tests that catch secret misuse | Claude | 00 |
| 04 | `docs/plans/finish/04-cost.md` | Cost | Claude | 00; from 04.2 on: Roundoff 01.10; 04.5 after 06 when 06 is built |
| 05 | `docs/plans/finish/05-behaviour.md` | Small behaviour gains | Claude | 00 |
| 06 | `docs/plans/finish/06-action-buttons.md` | Finish: action, stance, pet and vehicle buttons | Codex | 07.1 (a yes on B10), 02.2 |
| 07 | `docs/plans/finish/07-controls-rows-windows.md` | Finish: control states, team rows and bars, window edges | Codex | 00.2 |
| 08 | `docs/plans/finish/08-search-and-layout.md` | Finish: settings search feedback, layout identity | Codex | 07.1 |
| 09 | `docs/plans/finish/09-menu.md` | The owner's menu: a record of decisions | owner | 00 |
| 11 | `docs/plans/finish/11-acceptance.md` | The look's acceptance at Main and follower size | Codex | 06, 07, 08 as far as selected |
| 12 | `docs/plans/finish/12-small-extras.md` | Threat percent on the target; a sample raid | Claude | 00 |
| 10 | `docs/plans/finish/10-close.md` | Clean-up, gate, sign-off | Claude | 01 to 09, 11, 12 |

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-23 | Ideas only | DaylightUI is read for behaviour and technique; nothing of its code, art, text or layouts is taken. Each thing built is written from the Forever client's contracts | Its licence; roadmap rule on all-rights-reserved code; owner: "code is code, game api is game api, and all those can be created by us as well" | report §1 |
| D002 | 2026-12-23 | The look stays | Today's black, grey and teal style, fonts and accent choices stay and stay the default. Look work is finish and completeness | Owner: "the general look is great. its the finishing touches and the lack of completion etc that bother me most" | 06 to 08 |
| D003 | 2026-12-23 | A further style is an addition | Not scheduled. If one comes, it is a table of values in Style.lua beside today's, selected by the owner, never automatic | Owner: "its as ADDITION, not removing the current style"; Codex: wait for a need shown by the Main and follower checks | report §6 |
| D004 | 2026-12-23 | Short plan shape | The template's sections without its long default texts, as Roundoff D002. Subject 00 does no new stack research: stack, sources and tools are settled | Same project, same day's test run | — |
| D005 | 2026-12-23 | No rebuilds | No game window is rebuilt and no feature of the report's menu is built by this plan without a later decision row | The report: their rebuilt windows cost about 67,000 lines against our 1,100 of skins | 09 |
| D006 | 2026-12-23 | Start and order | Finish runs beside Roundoff from today. Roundoff's in-game checks come first; Finish's readings are slotted into the same sessions where they fit | Owner: "Start now"; "Roundoff first" | 00.1; docs/roadmap.md |
| D007 | 2026-12-23 | The styling pass lives here | Roundoff 08 closes as moved: 08.2 is 07.1, 08.3 is built as 06.2, 06.4, 07.2 to 07.6, 08.1 and 08.4, and 08.4 is 11.1 and 11.3 | Owner: "Move to Finish" | 00.2; Roundoff D006 |
| D008 | 2026-12-23 | The marks | Part A of styling-list.md: all nine proposals accepted as written. Part B: a frame changes only where an accepted part A rule applies; anything beyond is asked per frame when reached. B10: the action, stance, pet and vehicle buttons are restyled, one sample row first, then the owner's check in combat, then the other bars. Settings search: ranking and the destination mark are wanted | Owner: "Accept all nine"; "Follow part A"; "Yes, restyle"; "Yes" | 07.1; 06; 08.1 |
| D009 | 2026-12-23 | The menu | Selected for building, each with a switch: proc glow and attack flash (06.5), weapon enchants in the buff window (05.8), threat percent on the target and a sample raid (subject 12). Own nameplates, swing timers and fade rules: not now, a separate decision after this plan | Owner: all four small extras; "None now, seperate decision after finish" | 09.1 |
| D010 | 2026-12-23 | Three answers in chat | 02.2 (the range-check switch) closes with no change. The Mini Heal and the Simple tiles get a warning mark for a paused and for a not following team member, only while "Follow box" is on; no mark for confirmed following. The trade panel's conjure buttons get the HaploBox button look, their casting unchanged. The compass's answer ("both options") is asked back before anything changes | Owner: "Never crashed"; "Both views"; "Yes, same look" | 02.2, 07.5, 07.6 |
| D011 | 2026-12-24 | The look on every bar, by choice | The sample row is accepted. Every action, stance, pet and vehicle button gets the same look, and one setting chooses between HaploBox's look and the game's button art as the bars had it before. The owner chose the switch, not its default: proposed for 06.4 is the game's art as the code default, with HaploBox's look to be switched on on the owner's PC once the setting exists. The acceptance is of how the row looks; the sample row's check in combat was not reported and stays open as 06.3. Asked on 2026-12-24 whether 06.4 may be built before that check, against D008's order, the owner answered "Build now": the other bars and the setting are built first, and one check in combat on all bars follows; the game's art stays one setting away. The compass: the reading is confirmed, a setting between see-through and solid whose default is how it draws today (built 2026-12-24) | Owner: "Main bar looks good. but it does mean all other bars have to look the same... give me the option to chose between the 2"; compass: "You read correct, and default is how it is now" | 06.3, 06.4, 07.6 |
| D012 | 2026-12-24 | Secret fidelity as far as a finding goes | Two boxes of subject 03 are built narrower than written. 03.3: the stub answers a secret by the client's own rule for UnitIsUnit only (a compound token on a map that restricts addons), not for every call the pins flag. 03.4: the scan covers a flagged call that is itself a condition, not a call through a local alias or a result kept and tested later | Principle 3: 03.1 found one misuse and no site for the other flagged calls; the client's rules differ per predicate, so one "in combat" switch for all of them would model something the client does not do; following values through variables needs a data-flow analysis no finding asks for | 03.3, 03.4 |
| D013 | 2026-12-24 | No cost work on event handlers | Subject 04's boxes 04.3 to 04.6 are abandoned and 04.7 is not asked. /hb cpu is removed after its numbers are recorded (Roundoff 01.11) | The owner's two readings: the dispatcher's handlers took 0.31 ms a second; none shows a cost worth a change. What the client's whole-addon figure holds besides is not attributed by any reading | 04 |

## 5. Master progress tracker

| Done | # | Subject | Status | Boxes |
|---|---|---|---|---|
| [x] | 00 | Readiness | DONE 2026-12-23 (Captain Hindsight: CLOSE) | agent and owner |
| [x] | 01 | Check tools | DONE 2026-12-24: the owner's readings (01.2) came in; one mark (the chat box's autoCompleteParams) showed each time, cause not confirmed, no blocked action, no change (Captain Hindsight: CLOSE) | agent and owner |
| [ ] | 02 | Candidates | Agent boxes 02.1 to 02.9 done 2026-12-23 (02.2 closed with no change, D010; 02.5 and 02.8 closed on the owner's readings of 2026-12-24; 02.6 pending on evidence); WAITS on the owner's readings (02.10, 02.11, 02.13, 02.14) | agent and owner |
| [x] | 03 | Test fidelity | DONE 2026-12-24: 03.1 to 03.6 built; the owner's reading 03.7 ("seems to work.") (Captain Hindsight: CLOSE) | agent and owner |
| [x] | 04 | Cost | DONE 2026-12-25: 04.1 done 2026-12-23; 04.2 from the owner's readings, 04.3 to 04.7 abandoned (D013); the owner's look 04.8 ("no game window, great. chat stayed calm.") (Captain Hindsight follow-up: CLOSE) | agent and owner |
| [ ] | 05 | Behaviour gains | 05.1 to 05.3 and 05.8 done 2026-12-23; 05.4 closed with no change 2026-12-24 (reading 05.10: the two range tests agree at both spots); 05.5 open only on a report (Roundoff 01.26 closed with no change 2026-12-24); 05.6 and 05.7 wait on Roundoff 05.11, 04.6; 05.9 in part | agent and owner |
| [x] | 06 | Action buttons | DONE 2026-12-24: every bar in the look with its choice (D011), proc glow and attack flash; the owner's checks in combat "All seems good", a follower "seems to work"; a real vehicle pending by name with Roundoff 06.2, the wash-or-ring decision carried to 11.1 (Captain Hindsight: CLOSE; pre-mortem calibrated) | agent and owner |
| [x] | 07 | Controls, rows, windows | DONE 2026-12-24: the mapping, the nine rules, the state looks rolled out on the owner's yes, the tile marks; the owner's look at the smallest tile: "works" (Captain Hindsight: CLOSE) | agent and owner |
| [x] | 08 | Search and layout | DONE 2026-12-24: 08.1 and 08.2 built 2026-12-23; 08.4 (the banner names the layout) built on the owner's 08.3; the owner: "Title is clear." (Captain Hindsight: CLOSE) | agent and owner |
| [x] | 09 | The owner's menu | DONE 2026-12-23 (D009; the three rows answered "not now" go to the roadmap at 10.6; Captain Hindsight: CLOSE) | owner and agent |
| [x] | 12 | Small extras | DONE 2026-12-24: 12.1 and 12.2 built 2026-12-23; the owner's look 12.3 (threat percent "Good", sample raid "yes"); 12.4 no change (Captain Hindsight: CLOSE) | agent and owner |
| [ ] | 11 | The look's acceptance | 06 to 08 closed 2026-12-24; open: the before-and-after look (11.1, 11.3) ; the wash-or-ring decision is made (2026-12-24: "wash, good, works."). The compass bar is off its list: the owner does not use the Gathering nodes part | owner and agent |
| [ ] | 10 | Close | TODO | agent and owner |

## 6. Cross-cutting principles

1. KISS, YAGNI, DRY. docs/code-rules.md binds every change. A thing of theirs that is heavier than we need is not built.
2. Every box has an owner and a stable ID. Owner boxes are mirrored in manual-actions.md.
3. Evidence before change: a candidate is changed only after a shown contract violation, a failing reproduction or a reading from the client names it. "They do it differently", "the contract would allow another way" and "it would be cleaner" are not faults. A check that shows nothing ends as "no change"; a check that cannot decide stays pending.
4. Every new part can be switched off and is off by default in code; on the owner's PC new parts are switched on. A tool command is not a part: it registers nothing until it is typed.
5. WoW Forever only. Every game API is checked on the Forever UI source or in game; every new touch point gets its contract and pin.
6. Secure frames, bindings and attributes change only out of combat. One click or key is one action across toons.
7. HaploBox stays MIT. DaylightUI gives ideas only (D001). Code comments never name another addon.
8. Fight information never waits: no easing on health, casts, cooldowns, threat or follow state.
9. The look is finished, not replaced (D002). Shared style first: Style, Widgets, Skins, then single frames.
10. Work with real risk gets a pre-mortem first (02, 06). Findings are fixed in the unit that finds them. Lessons go to lessons.md as they happen.
11. A subject closes with a sweep of the touched files and a Captain Hindsight verdict `CLOSE` (the `captain-hindsight` skill).

## 7. Gate review

- [ ] Every subject is DONE, or abandoned with a decision.
- [ ] The verification commands pass.
- [ ] Every candidate S1 to S11 (with S5b and S7b) has an outcome: fixed with its evidence, no change with its evidence, or pending with what is still needed and who gives it.
- [ ] Every changed behaviour was exercised and recorded; every subject that was not abandoned has a `CLOSE` verdict.
- [ ] The risks table was read again; each rollback step still works as written.
- [ ] Every owner box is answered, or deferred by the owner with a reason and a place it lives on. The menu is the exception: rows of 09.1 without an answer are recorded as unselected.
- [ ] New parts: switch, cold-load test, no undisclosed unused surface. New touch points: contract and pin.
- [ ] If a pre-mortem file exists, every prediction has a final resolution and its calibration.
- [ ] The look, as far as selected: the owner's record at Main and follower size (11.1, 11.3) is in; every marked row of styling-list.md has an outcome. If the styling pass stayed in Roundoff (00.2), Roundoff 08.4 is that record.
- [ ] Shipped code and commit messages carry no plan references and no other addon's name.
- [ ] README and the living docs match what ships.
- [ ] The cleanup audit ran and every finding has an outcome.
- [ ] Lasting decisions and lessons moved to docs/roadmap.md.

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| | | | |
