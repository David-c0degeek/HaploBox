# Unit D: addon questing, guides and world

Codebase review 2026-12-18. Reviewed copy: frozen snapshot of commit 9eac7ef (`<scratch>/snap`). All file:line references are relative to the repository root and taken from that copy. Standard entries (S-n) refer to `00-profile-and-standard.md` in this folder.

## 1. Scope and method

**Read in full (22 source files, 9,635 lines):** Quests.lua (664), TeamQuests.lua (337), TeamAsk.lua (119), Escorts.lua (141), Gossip.lua (75), QuestDB.lua (723), QuestTargets.lua (497), TownServices.lua (343), Nodes.lua (1384), Nodes.xml (12), QuestPins.lua (1001), QuestPins.xml (12), Guide.lua (873), GuideTips.lua (17), GuideWindow.lua (396), GuideArrow.lua (621), EnemyGuild.lua (546), EnemyPlayers.lua (936), Rares.lua (116), QuestTracker.lua (274), QuestLog.lua (383), QuestTips.lua (165).

**Read in full (references):** 00-profile-and-standard.md, docs/code-rules.md, docs/compliance.md, tests/wire/spyguildkos.md, tests/run.py, tests/helpers.lua (head and map canvas stub).

**Sampled:** Core.lua (message policy and dispatch 1570-1900, event dispatch 1925-1950, item loading 903-950, saved-variable load 1432); README.md (lines 227-241, 298-321, 405-412, 518 by feature); the unit's tests (test names of all files; bodies of test_automation.lua 425-470, test_quests.lua 1-40, test_nodes.lua 1-40 and 1040-1100, test_guide.lua 1-60 and 240-256); docs/code-review-2026-12-04.md and docs/cleanup-audit-*.md (rows naming this unit's files, to avoid re-reporting); docs/plans/Questing-Plan.md (D009), docs/plans/world/02-gathering.md, docs/roadmap.md (plan rows 7, 10); tests/blizzard/contracts.json (finder-switch, minimap-frame, quest-abandon-hooks, map-canvas-pins, quest-objectives, soft-interact-sparkle).

**UI source consulted (D:/repos/HaploBox-refs/clones/wow-ui-source-forever, read-only):** Blizzard_MapCanvas/Blizzard_MapCanvas.lua (AcquirePin 280-336; provider iteration), Blizzard_MapCanvas/MapCanvas_DataProviderBase.lua:284-300, Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:665-675, UnitDocumentation.lua (UNIT_SPELLCAST_* payloads), TooltipInfoDocumentation.lua, QuestLog/quest event payload documentation, Blizzard_StaticPopup_Game/GameDialogDefs.lua:1617-1627, Blizzard_Game/Mainline/EventImplementation.lua:331-338, Blizzard_SharedXMLGame/Tooltip/TooltipUtil.lua:34-42.

**Commands run (all read-only against the copy; scratch files only under `<scratch>/D/`):**

| # | Command | Result |
|---|---|---|
| 1 | `wc -l` over the 22 scope files | 9,635 lines |
| 2 | `grep` over the UI source for QUEST_ACCEPT_CONFIRM, ConfirmAcceptQuest, quest event payloads | Payloads as used by the code; the game shows StaticPopup "QUEST_ACCEPT" from its own QUEST_ACCEPT_CONFIRM handler |
| 3 | `grep`/`sed` over Blizzard_MapCanvas and the API documentation for AcquirePin, CheckMouseButtonPassthrough, SetPassThroughButtons | AcquirePin always calls `pin:CheckMouseButtonPassthrough("RightButton")`, which calls `SetPassThroughButtons` twice; documented `IsProtectedFunction = true, HasRestrictions = true` |
| 4 | `grep -rn "SetPassThroughButtons\|PassThrough"` over the copy | No mention in code, contracts or docs |
| 5 | `grep` over docs/code-review-2026-12-04.md, docs/cleanup-audit-*.md, docs/plans, docs/roadmap.md for this unit's files and topics | Prior items noted; none of the findings below is recorded there as fixed |
| 6 | `python -B <scratch>/D/run_scratch.py <snap> <scratch>/D/test_d_nodes_combat.lua <scratch>/D/test_d_guide_saved.lua` (loads the copy's tests/run.py `fresh()` with bytecode writing off) | 4 probes: nodes-in-combat probe FAIL as predicted ("pins acquired while InCombatLockdown(): expected 0, got 1"); control ok; `guideSkips = 5` probe FAIL as predicted (no steps); `guidePoint = 5` probe ok (no defect shown) |
| 7 | `python -B <scratch>/D/run_scratch.py <snap> <scratch>/D/test_d_escort_order.lua` | 1 probe FAIL as predicted ("Yes said: expected 1, got 0") |

The whole suite was not run (per the brief). Nothing was written into the copy; `tests/blizzard/__pycache__` in the copy carries a time stamp (20:09:07) earlier than this unit's first Python run (20:20) and was not created by it.

## 2. Architecture notes

- Every file in scope is a switchable module (`HB.NewModule`), registering events, message kinds and slash words only in its `OnEnable`. QuestDB, QuestTargets, TownServices and TeamAsk are libraries without a switch, used by the modules.
- Quest data comes from the optional QuestieDB addon, read through QuestDB.lua only (contract check, `pcall` reads, shape validation, `loadstring` in an empty environment). Unknown data is "unknown", never a guess: automation that depends on it stays off.
- Team messages go through Core's dispatch, which checks the sender against a per-kind policy (stored leader or team member; group channel or whisper) before a handler runs. Handlers add their own length, field, age and membership checks. The guild kill-on-sight sync is the only reader of a foreign prefix and of non-team senders; it is bounded on every axis (message, spool, depth, pairs, values, string, name, replies).
- Remote actions in this unit (abandon on team, escort Yes, share/accept) follow docs/compliance.md: only the stored leader triggers them, the quest is re-checked on the follower, reward choices are never automated.
- World-map pins use the game's map canvas with data providers and pin templates in XML (QuestPins.xml, Nodes.xml); minimap pins are own frames positioned through MinimapMath.

## 3. Capability traceability

| Capability (source) | Class | Status | Wired usage |
|---|---|---|---|
| Accept quests from NPCs/objects, hand in with one or no reward (README:230) | documented-current | Implemented; reward choice not automated (Quests.lua:390-396) | Quests.lua:24, events in OnEnable 632-662; tests/test_automation.lua |
| Share on accept, followers accept only from leader; `/hb share` (README:230, 409) | documented-current | Implemented | Quests.lua:645; tests/test_quests.lua:138-219 |
| Abandon on team (README:237) | documented-current | Implemented; see D-F5, D-F6 | Quests.lua:638-639; tests/test_quests.lua:32-108 |
| Followers report quests taken (README:230, 298) | documented-current | Implemented | Quests.lua:640; tests/test_quests.lua:257-299 |
| Say Yes to the leader's escort (README:298; default off) | documented-current | Partial: order-dependent, see D-F2 | Quests.lua:641, 596-628; tests/test_automation.lua:444-470 |
| Escort readiness, `/hb escort` (README:230, 412) | documented-current | Implemented | Escorts.lua:13, 140; TeamAsk.lua:80; tests/test_escorts.lua |
| Team quest state (README:230) | documented-current | Implemented | TeamQuests.lua:329; tests/test_teamquests.lua |
| NPC gossip skip (README:299) | documented-current | Implemented; no compliance.md row (D-F4) | Gossip.lua:7; tests/test_gossip.lua |
| Quest tracker, `/hb tracker` (README:240, 300) | documented-current | Implemented | QuestTracker.lua:10, 254; tests/test_questtracker.lua |
| Team in the quest log (README:241, 301) | documented-current | Implemented | QuestLog.lua:9; tests/test_questlog.lua |
| Quest objectives on tooltips (README:238) | documented-current | Implemented | QuestTips.lua:8; tests/test_questtips.lua |
| Quest pins on minimap and world map, town services (README:239) | documented-current | Implemented; world-map pins default off pending the in-combat check (QuestPins.lua:45; Questing-Plan D009) | QuestPins.lua:36, 791-829; TownServices.lua; tests/test_questpins.lua, test_townservices.lua |
| Guides, guide window, guide arrow (README:231-233, 302-303, 411, 448) | documented-current | Implemented; see D-F3, D-F7 | Guide.lua:18, 852, 861; GuideWindow.lua:11; GuideArrow.lua:11, 602; tests/test_guide*.lua |
| Gathering nodes: markers, remembered places, world map, compass, arrow, finder swap (README:319, 405, 518) | documented-current, marked "not yet checked in the game" | Implemented; world-map places default on, see D-F1 | Nodes.lua:21, 1342-1345; tests/test_nodes.lua |
| Enemy players, kill-on-sight, team sharing (README:320, 406) | documented-current | Implemented | EnemyPlayers.lua:16, 912-922; tests/test_enemies.lua |
| Guild kill-on-sight sync in the Spy Guild KOS Sync format (README:320) | documented-current | Implemented | EnemyGuild.lua:532; tests/test_enemyguild.lua; tests/wire/spyguildkos.md |
| Rares: probe only (README:321, 407) | documented-current (stated temporary); rest planned (World-Plan 03) | Implemented as stated | Rares.lua:6, 109; tests/test_rares.lua |

## 4. Findings register

No Critical or High finding. One Medium, six Low.

### D-F1: world-map pin providers acquire pins during combat; the gathering default bypasses the project's own in-combat hold

- **Severity, gap type, category:** Medium · Incorrect · compatibility (combat lockdown)
- **Location:** Nodes.lua:35 (default), 572-583 (`onPlace`), 897-911, 931-933; QuestPins.lua:45, 791-829, 954-956
- **Expected:** S-3: no protected call from addon code during combat. The project decided (docs/plans/Questing-Plan.md, D009; QuestPins.lua:45 "until checked in game in combat") that world-map pins stay off by default until the in-combat behaviour is checked in the game.
- **Actual:** Both providers call `map:AcquirePin` from `RefreshAllData` with no `InCombatLockdown()` check. In the client's map canvas, `AcquirePin` always calls `pin:CheckMouseButtonPassthrough("RightButton")`, which calls `SetPassThroughButtons`, documented as a protected function with restrictions. For gathering places the switch `nodePlacesMap` defaults to **true**, and a redraw is triggered by a team message (`onPlace`) and by every own gather while the map is shown, so the D009 hold does not cover it. For quest pins the same path is reached once the user switches `questPinWorldMap` on.
- **Standard entry:** S-3, S-4, S-15
- **Root cause:** The map canvas dependency on a protected region method is not recorded (contract `map-canvas-pins` lists neither `CheckMouseButtonPassthrough` nor `SetPassThroughButtons`); the gathering provider was added after D009 without inheriting its default or a combat guard.
- **Evidence:** Blizzard_MapCanvas/Blizzard_MapCanvas.lua:280-336 (line 331); MapCanvas_DataProviderBase.lua:288-300; SimpleScriptRegionAPIDocumentation.lua:665-669. Scratch probe (command 6): with `W.combat = true`, an `Np` whisper from a team member reaches `AcquirePin` once.
- **Reproduction:** Gathering nodes part on (defaults otherwise), world map open on the zone, in combat; a team toon gathers a node (or this toon does). Expected in game: "action blocked" for HaploBox on `SetPassThroughButtons`, and the pin keeps the pass-through state of its last use. In-game observation was not possible here.
- **Confidence:** Strong inference. The call path in combat is confirmed by source and probe; that the host blocks the call in combat follows from the documentation flags and was not observed. The owner's out-of-combat probe passed (D009).
- **Impact:** Possible blocked-action error in combat for users of the Gathering nodes part with the world map open (both the part and the feature state "not yet checked in the game"); the same for quest world-map pins when switched on. No effect on game actions.
- **Recommended correction:** In both `RefreshAllData` implementations (or one shared helper next to `HB.WorldMapCanvas`), do not acquire pins while `InCombatLockdown()`; redraw once through `HB.AfterCombat`. Until the in-game combat check is done, give `nodePlacesMap` the same default (off) and comment as `questPinWorldMap`. Add the two method names to the `map-canvas-pins` contract and a test that a redraw in combat acquires nothing and happens after combat.
- **Effort:** S · **Regression risk:** Low (pins appear after combat instead of during it)

### D-F2: escort "Yes" depends on the game's popup being shown before HaploBox's own handler runs; the covering test passes on stale stub state

- **Severity, gap type, category:** Low · Ambiguous · reliability / testing
- **Location:** Quests.lua:592-610, 620-628; tests/test_automation.lua:435-438, 460-470
- **Expected:** README:298 and the test name ("ask before or after the prompt"): the follower says Yes in either order.
- **Actual:** `sayYes()` requires `StaticPopup_FindVisible("QUEST_ACCEPT")`. When the leader's ask (`C`) arrived first, the only later attempt is inside HaploBox's own QUEST_ACCEPT_CONFIRM handler. The popup is shown by the game's handler for the same event (Blizzard_Game/Mainline/EventImplementation.lua:331-338). If HaploBox's handler runs first, the popup is not yet visible, `sayYes` returns, and nothing retries. The test's "ask first" case passes only because `W.popup` is still set from the first prompt of the same test.
- **Standard entry:** S-6 (the feature row), testing strategy (behaviour proven by test)
- **Root cause:** No deferred re-check after QUEST_ACCEPT_CONFIRM; the stub's popup state is not reset between the two halves of the test.
- **Evidence:** Scratch probe (command 7): ask, then the event with no popup visible, then the popup: 0 confirms after 5 s.
- **Reproduction:** As the probe. In the game the outcome depends on the order in which frames receive the event, which the UI source does not define.
- **Confidence:** Open question for the in-game effect (handler order unverified); Confirmed for the missing retry and for the test gap.
- **Impact:** A follower may not say Yes when the ask arrives before the prompt (the normal order, since the ask is sent when the leader accepts). The user clicks Yes by hand; nothing unsafe happens.
- **Recommended correction:** In `onAcceptConfirm`, try again on the next frame (`C_Timer.After(0, sayYes)`) when the popup is not yet visible; in the test, clear `W.popup` before the second half and set it after the event.
- **Effort:** S · **Regression risk:** Low

### D-F3: per-character guide data is used without type checks; a wrong type silently stops the guide

- **Severity, gap type, category:** Low · Incorrect · reliability (saved data)
- **Location:** Guide.lua:154-158 (`guideSkips`), 338-341 and 353-354 (`guidePoint`, `guideQuest`); GuideArrow.lua:115-140 (`learn` reads saved crossing fields that `findRoute` validates with `HB.Finite`)
- **Expected:** S-9: saved data is validated at load or at the point of use; Core only guarantees that `HaploBoxCharDB` is a table (Core.lua:1432). `guidePick` in the same file is validated.
- **Actual:** `skips()` indexes whatever is saved. With `guideSkips` a number the step build raises on every rebuild; Core's event dispatch catches the error (Core.lua:1934-1943), so the guide shows no steps with no message outside debug output.
- **Standard entry:** S-9
- **Root cause:** Validation applied to the newest key only.
- **Evidence:** Scratch probe (command 6): `HaploBoxCharDB = { guideSkips = 5 }` gives no steps; the control with clean data gives steps. `guidePoint = 5` did not fail in the probe (the comparison path was not reached), so only the read at 353-354 is by reading.
- **Reproduction:** As the probe.
- **Confidence:** Confirmed (`guideSkips`); Strong inference (`guidePoint`, GuideArrow `learn`).
- **Impact:** Only after a damaged or hand-edited saved file; the guide stays empty until the key is removed.
- **Recommended correction:** `if type(HaploBoxCharDB.guideSkips) ~= "table" then ... = {} end` in `skips()`; make `pinned()` return the value only when it is a table with numeric `map`, `x`, `y`; let `learn` skip a crossing whose fields fail the check `findRoute` already uses.
- **Effort:** S · **Regression risk:** Low

### D-F4: docs/compliance.md does not list this unit's group-channel messages and three automations

- **Severity, gap type, category:** Low · Doc Drift / Undocumented · documentation (policy record)
- **Location:** docs/compliance.md:136-141 ("Privacy in mixed groups") and its feature inventory; senders in Quests.lua (kinds `Q`, `C`), TeamAsk.lua (`J`, `V` asks), Guide.lua:852 (`O`), TeamQuests.lua (`U` request)
- **Expected:** S-6, S-8: every automation has a row; the list of what goes to the party channel (readable by anyone listening on the prefix) is complete.
- **Actual:** The party-channel list names follow state, focus target, cast errors and flight destinations. It omits the abandon request (quest ID and title), the escort ask, the escort-readiness and guide asks, the leader's guide step and the team-quest request. The inventory has no row for the guide's team step, the team quest reports, the escort readiness check or the NPC gossip skip (README:299, on by default).
- **Standard entry:** S-6, S-8
- **Root cause:** Document not updated with the Questing and World plans.
- **Evidence:** Full read of compliance.md against the `RegisterComm` lines and send calls of the unit.
- **Reproduction:** n/a
- **Confidence:** Confirmed
- **Impact:** The policy record understates what a mixed group can read (quest IDs and titles only; no control). No behavioural effect.
- **Recommended correction:** Add the kinds to the privacy paragraph and one inventory row per automation named above.
- **Effort:** S · **Regression risk:** None

### D-F5: the abandon popup path asks the team without the lead key the quest-log path uses

- **Severity, gap type, category:** Low · Parallel · correctness (consistency)
- **Location:** Quests.lua:148-158 (`accept` calls `sendAbandon(o)`), compared with 194-203 (`abandonOnTeam` checks `HB.LeadingKey() ~= key` twice and passes the key to the send)
- **Expected:** One rule for "ask the followers to abandon": the lead and the group are the same as when the action was offered.
- **Actual:** The popup can stay open while the lead or the group changes; Yes then sends `Q` with no key check. The quest-log menu path refuses in that case.
- **Standard entry:** S-13 (one place for one rule), S-6
- **Root cause:** The key was added with the quest-log action and not carried back to the popup path.
- **Evidence:** Code reading; `sendAbandon`'s second parameter is nil on the popup path.
- **Reproduction:** Leader abandons a quest, leaves the popup open, the group changes, then clicks Yes.
- **Confidence:** Strong inference (not run). Safeguard checked: followers act only on a `Q` from their stored leader (Core policy) and only on a quest they have (Quests.lua:99-107, 237), so no toon outside the team and no former follower's wrong quest is affected.
- **Impact:** A request can go to a group composition the user was not asked about; bounded by the follower-side checks.
- **Recommended correction:** Capture `HB.LeadingKey()` in the offer and pass it to `sendAbandon` from the popup's `accept`.
- **Effort:** S · **Regression risk:** Low

### D-F6: abandon messages accept a free-form title, and a title-only match that no sender produces

- **Severity, gap type, category:** Low · Incorrect / Overbuilt · security hardening (trusted senders only)
- **Location:** Quests.lua:79-86 (`find`), 229-248 (`onQuestAbandon`), 250-254 (`onAbandonResult`)
- **Expected:** S-7: fields of an addon message are validated before use; S-14: no path kept for a format nobody sends. The "taken" report in the same file refuses a title that is not one clean field (tests/test_quests.lua:299).
- **Actual:** `Q|<id>|<title>` and `B|<result>|<title>` match the title with `(.+)`, so it may contain `|` and is printed as chat markup on the receiver. The ID is optional (`%d*`): with an empty ID `find` falls back to "the one quest with that title", though the only sender always sends the ID (Quests.lua:129). The ID is parsed with `tonumber` instead of `HB.WireNumber`.
- **Standard entry:** S-7, S-13, S-14
- **Root cause:** Earliest message format of the module, not brought to the later handlers' standard.
- **Evidence:** Code reading; no test for a `Q` or `B` with markup in the title or without an ID.
- **Reproduction:** A team member's client sends `Q||Some Title` or `B|done|x|cffff0000y`.
- **Confidence:** Strong inference. Safeguard checked: Core admits `Q` only from the stored leader on a group channel and `B` only from a team name by whisper, and `abandon()` confirms the game selected the same quest ID (Quests.lua:105), so only the user's own toons can reach these paths.
- **Impact:** None from outside the team. Inside it: a title-only abandon is possible, and markup can reach the chat frame.
- **Recommended correction:** Require the ID (`^Q|(%d+)|([^|\r\n]+)$` with `HB.WireNumber`), drop the title-only branch of `find`, and use the same one-clean-field pattern for `B`.
- **Effort:** S · **Regression risk:** Low (one test for the title-only match, if any, goes with the branch)

### D-F7: the guide arrow's "Follow the ways my toons walk" help says "Off: it records nothing", but zone crossings are still recorded

- **Severity, gap type, category:** Low · Doc Drift · documentation (in-game text)
- **Location:** GuideArrow.lua:25 (help), 150 (`record` stops when the switch is off), 211-220 (`sample` still calls `learn`, which writes `HaploBoxDB.guideCrossings`)
- **Expected:** Help text matches behaviour. README:233 describes crossings as always remembered and the walked ways as the switch's subject.
- **Actual:** With the switch off the walked ways are not recorded, the crossings are.
- **Standard entry:** documentation quality (code-health check 14)
- **Root cause:** Help text written before the crossings and the ways were separated.
- **Evidence:** Code reading.
- **Reproduction:** Switch off, walk over a zone border, inspect `HaploBoxDB.guideCrossings`.
- **Confidence:** Strong inference (not run)
- **Impact:** A user who switches it off to stop recording still has crossings saved (zone IDs and map positions, account-local).
- **Recommended correction:** Reword the help: "Off: it records no ways and points straight inside a zone; zone crossings are still remembered."
- **Effort:** S · **Regression risk:** None

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Negative evidence and limits |
|---|---|---|---|---|
| 1 Stack idioms | Good | All 22 files read | Locals throughout, forward declarations, `pcall`/`HB.PCall` around host reads, secret-safe readers, module pattern | Lua 5.1 only checked by reading; lint not run |
| 2 Dead and stale code | Acceptable | Full read plus caller greps | Title-only branch of `find` (D-F6); `win.lines`/`page.lines` in GuideWindow.lua look test-only (not confirmed); Rares.lua is a stated temporary probe | Exports checked by grep for five names only; earlier audits covered exports up to 2026-12-10 |
| 3 Stale assumptions | Acceptable | Host contracts checked against the UI source for quests, map canvas, tooltips, spell-cast events | Map canvas protected call not recorded (D-F1); event handler order assumed (D-F2) | UNIT_SPELLCAST_* payloads are documented `SecretWhenUnitSpellCastRestricted`; Nodes.lua:605 compares `unit` directly. Whether that can be secret for the player's own cast was not determined |
| 4 Duplication | Acceptable | Full read; prior audits | Remaining items are already recorded in cleanup-audit-2026-12-10 (`inLog`, quest level, team report reading); not re-reported | No new duplicate block of note found |
| 5 Parallel paths | Acceptable | Full read | Two abandon-ask paths with different guards (D-F5); two world-map providers with different defaults (D-F1) | |
| 6 Over-engineering | Good | Full read | Bounds and state machines match a stated need (guild sync limits follow tests/wire/spyguildkos.md) | Judged against stated needs only |
| 7 Under-structure | Acceptable | File sizes and function lengths by reading | Nodes.lua (1384 lines) holds six features: markers, places, world map, sparkles, compass, arrow, finder swap; QuestPins.lua 1001 | No function found that could not be followed; split is optional |
| 8 Unsafe or incomplete | Acceptable | Full read, three probes | D-F1, D-F3; Rares incomplete by plan | No unbounded input from outside the team found |
| 9 Deprecated APIs | Good | APIs used compared with the UI source where touched | C_QuestLog, C_Map, C_TooltipInfo-era tooltip processing, Menu API in QuestLog | Not every API call was looked up; tests/blizzard/check.py not run |
| 10 Modularity | Good | Module registration and cross-file calls | Every feature a module; libraries without state leaks; QuestDB the only QuestieDB reader | `HB.WorldMapCanvas` is defined in QuestPins.lua and used by Nodes.lua (D-M6) |
| 11 Folder layout | Good | TOC order 70-107 | Dependencies load before users; XML after its Lua | Flat root is the project's convention |
| 12 Naming | Good | Full read | Consistent short verbs; message kinds documented at the handlers | |
| 13 Comments | Acceptable | Full read against S-16 | Mostly "why" comments; duplicate/stale comment at Guide.lua:45-47; mis-indented block Quests.lua:655-661 | |
| 14 Documentation quality | Acceptable | README rows and compliance.md against code | README matches behaviour for all rows checked; D-F4, D-F7 | README paragraphs of 2-3 KB per feature were compared by claim, not word by word |
| 15 Consistency | Acceptable | Cross-file comparison of the same job | Saved-data validation differs by key (D-F3); wire-field validation differs by handler (D-F6); chunked QuestieDB walk in TownServices, synchronous in QuestTargets (D-M1) | |
| 16 Generated-code smells | Good | Full read | No placeholder text, no unused scaffolding, no narrating comments in bulk | |

Closing: the unit is in good shape for its size. Message handling, QuestieDB reading and the guild sync are careful and well tested. The three items that would pay back most: bound the per-tick work of the map, guide-arrow and gathering refreshers (D-M1), prune `TeamAsk`'s `answered` table (D-M2), and cache negative QuestieDB results (D-M3).

### Maintainability findings (ordered by benefit against effort)

**D-M1: periodic and per-event work that is not bounded or cached**
- Check: 8 (performance side of S-10). Labels: Performance, Weak inference (no measurement; the test harness cannot time frames).
- Location: QuestTargets.lua:286-316 (`workOutGivers` walks every QuestieDB quest synchronously on each accept, removal, turn-in and level-up, while TownServices.lua chunks the same kind of walk at 2000 rows per frame); QuestPins.lua:330-394 (`build` allocates one table per place on every coalesced QUEST_LOG_UPDATE) and 435-500 (`refresh` every 0.2 s over all points of every same-continent map, with new tables per call); Nodes.lua:825-871 (`refresh` every 0.1 s sorts markers and allocates a position table per pin, up to 300 places) and the compass OnUpdate (0.05 s, sort plus allocations); GuideArrow.lua `aim` calls `crossing()` every 0.1 s (ship loop with string and table allocation, `HB.SpellKnown` per teleport) outside the route cache; GuideWindow.lua `tick` every 1 s re-parses `HB.QuestDB.Items`; TownServices.lua:334-343 reruns every waiting callback per loaded item, and QuestPins passes its full `build`.
- Rule: S-10 (bounded per-frame work).
- Cost: garbage and CPU in the open world, highest with the wide-map quest pins and many remembered places.
- Suggested change: reuse scratch tables in the refreshers; cache `crossing()` by zone pair and invalidate on spell or group change; chunk `workOutGivers` with the TownServices walker; coalesce `ItemLoaded` callbacks to one per frame.
- Effort: M. Benefit: Medium. Regression risk: Medium (pin timing); the existing tests cover results, not timing.

**D-M2: `TeamAsk` keeps one key per ask for the whole session**
- Check: 8. Location: TeamAsk.lua:25, 33-35. Observation: `answered["leader|epoch|seq"]` is never removed; the guide asks again on each rebuild after its window (about every 3 s while questing). Rule: S-10. Cost: slow table growth on followers over long sessions (about 1,200 keys per hour of questing). Labels: Reliability, Strong inference (growth rate from the timers, not measured). Suggested change: keep only the last key per leader, or drop keys older than the accepted age window (`PAST`). Effort: S. Benefit: Low-Medium. Regression risk: Low.

**D-M3: negative QuestieDB results are not cached**
- Check: 15. Location: QuestDB.lua:173-186 (`maps`), 236-262 (`Q.Dungeons`), 331-344 (`hostileGroups`). Observation: when the installed data has an unexpected shape, each call repeats `loadstring` and the table walk. Rule: S-10. Cost: repeated work per pin build in exactly the degraded state. Labels: Performance, Strong inference. Suggested change: store `false` for a failed decode, as the positive path stores the table. Effort: S. Benefit: Low. Regression risk: Low.

**D-M4: guild-roster event registration outlives `StopSync`**
- Check: 2. Location: EnemyGuild.lua:527-530, 542. Observation: the roster events registered at start are not released when the sync is switched off; the handler returns early. Rule: S-5 (an off part registers nothing). Labels: Maintainability, Strong inference. Suggested change: register through the module so that switching off removes them, or unregister in `StopSync`. Effort: S. Benefit: Low. Regression risk: Low.

**D-M5: Rares.lua ships a temporary probe as a module**
- Check: 8. Location: Rares.lua:1-116; README:321, 407. Observation: the part contains only `/hb rares probe`; documented as temporary, default off, waiting for the owner's probe result (World-Plan subject 03). Rule: S-14 once the probe has served. Labels: Planned, Confirmed. Suggested change: none now; remove the probe with box 03.3. Effort: S. Benefit: Low. Regression risk: None.

**D-M6: small clean-ups**
- Check: 13, 10, 3. Locations and observations: Guide.lua:45-47 duplicate comment; Quests.lua:655-661 indentation; `HB.WorldMapCanvas` lives in QuestPins.lua:510 but serves Nodes.lua:918 as well (belongs with the shared map helpers, with a code-rules row); EnemyPlayers.lua:702-709 tests `not unit` on the tooltip's unit where QuestTips.lua:112-113 uses the secret-safe reader for the same value; Nodes.lua:1247-1301 turns Find Herbs on when neither finder is active (`active == 1 and 2 or 1`), which the compliance row allows but the option text does not state. Labels: Maintainability, Strong inference. Effort: S. Benefit: Low. Regression risk: Low.

## 6. Testing assessment

- 18 test files cover the unit (about 545 tests by `^test(` count: quests 18, questdb 10, questlog 39, questpins 75, questtips 10, questtracker 13, teamquests 16, escorts 13, gossip 3, guide 68, guidearrow 45, guidewindow 17, townservices 30, nodes 81, rares 3, enemies 42, enemyguild 31, automation 31). TeamAsk and QuestTargets have no file of their own and are exercised through their users.
- Strengths: each test runs in a fresh Lua state with the addon loaded as the game loads it; message handlers are tested for wrong sender, wrong channel, stale and future time stamps, malformed fields and bounds (test_teamquests, test_escorts, test_enemyguild, test_nodes); the foreign wire format is pinned by hash.
- Gaps found: (a) no test drives a world-map provider while `W.combat` is true; the map canvas stub's `AcquirePin` does not model the protected pass-through call (D-F1). (b) the escort "ask first" case passes on popup state left from the first half of the same test (D-F2). (c) no test loads wrong-typed `guideSkips`/`guidePoint` (D-F3). (d) no test sends `Q`/`B` with markup in the title or without an ID (D-F6). (e) per-tick cost is not testable in this harness (D-M1); the run.py header states that drawing, taint and server behaviour need the game.
- Not run in this unit: the suite, luacheck, tests/blizzard/check.py (brief: no whole-suite run). Three scratch probes were run; results in section 1.

## 7. Coverage ledger

| Component | Examined how | Evidence | Not examined and why |
|---|---|---|---|
| Quests.lua | Full read; probe 7; tests sampled | D-F2, D-F5, D-F6 | In-game event order |
| TeamQuests.lua | Full read; test names | No finding | |
| TeamAsk.lua | Full read | D-M2 | Growth not measured |
| Escorts.lua, Gossip.lua | Full read; test names | D-F4 (gossip row) | |
| QuestDB.lua | Full read | D-M3 | Not run against a real QuestieDB |
| QuestTargets.lua | Full read | D-M1 | Walk time not measured |
| TownServices.lua | Full read | D-M1 | |
| Nodes.lua, Nodes.xml | Full read; probe 6; UI source for map canvas and cast events | D-F1, D-M1, D-M6 | Secret state of UNIT_SPELLCAST_* unit for own casts; in-game combat behaviour |
| QuestPins.lua, QuestPins.xml | Full read; UI source for map canvas | D-F1, D-M1 | In-game combat behaviour (owner check open, D009) |
| Guide.lua, GuideTips.lua | Full read; probe 6 | D-F3, D-M6 | |
| GuideWindow.lua | Full read | D-M1 | Secure item button taint in game |
| GuideArrow.lua | Full read | D-F3, D-F7, D-M1 | Route quality; flight and boat data correctness |
| EnemyGuild.lua | Full read against tests/wire/spyguildkos.md; test names | D-M4 | Installed Spy Guild KOS Sync source not opened (pinned copy used) |
| EnemyPlayers.lua | Full read; UI source for tooltip unit | D-M6 | Whether the tooltip unit token can be secret |
| Rares.lua | Full read | D-M5 | |
| QuestTracker.lua, QuestLog.lua, QuestTips.lua | Full read; test names | No finding | Taint of the quest-log row marks in game |
| Core.lua (comm policy, event dispatch) | Sampled as the safeguard for this unit's handlers | Policy per kind confirmed | Rest of Core belongs to another unit |
| Unit tests | Names of all; bodies sampled | Section 6 | Not read line by line (10,729 lines); not run |
| README.md, docs/compliance.md | README by feature rows; compliance.md in full | Section 3, D-F4 | README wording compared by claim |
