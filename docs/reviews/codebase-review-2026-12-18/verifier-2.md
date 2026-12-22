# Verifier 2: unit C and unit D

Codebase review 2026-12-18, stage 6. Reviewed: `unit-C.md` and `unit-D.md` against the frozen copy of commit 9eac7ef and the game UI source `wow-ui-source-forever`. Paths without a prefix are relative to the copy's root; "UI:" paths are relative to `Interface/AddOns` in the UI source. Standard entries (S-n) refer to `00-profile-and-standard.md`.

## Method

- Opened the cited code for every finding in both registers and for every M item.
- Re-ran the reviewers' scratch files unchanged (`python -B run_scratch.py <copy> <file>` in the scratch folders `C` and `D`): `scratch_flights.lua` (1 pass, 4 fail), `scratch_items.lua` (4 pass, 2 fail), `scratch_items2.lua` (2 pass, 1 fail), `test_d_nodes_combat.lua` (fail as predicted), `test_d_escort_order.lua` (fail as predicted). All results match the reports. `test_d_guide_saved.lua` was not re-run.
- Read in the UI source: Blizzard_MapCanvas/Blizzard_MapCanvas.lua:97-105, 280-336, 669-674, 699-703; Blizzard_MapCanvas/MapCanvas_DataProviderBase.lua:284-301; Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua (all protected entries); Blizzard_StaticPopup/StaticPopup.lua:108-117, 405-420, 903-912; Blizzard_SharedXMLBase/FrameUtil.lua:300-311; Blizzard_Game/Mainline/EventImplementation.lua:331-338.
- Not done: no in-game observation, no whole-suite run, no C# build, no new scratch file (none was needed).

## 1. Findings checked

Severity and confidence use the labels of the method reference. "No change" in the corrected column means the reviewer's labels stand.

| ID | Reviewer: severity, confidence | Verdict | Corrected severity, confidence | Deciding evidence | Correction needed |
|---|---|---|---|---|---|
| C-F1 | Medium, Confirmed | Upheld | No change | Flights.lua:57-77 (no check before `TakeTaxiNode`), :91-94 (the only check; no sender stored); S-7 names the queued re-check explicitly; scratch re-run: three scenarios fail with "expected 0, got 1". No test in tests/test_flights.lua or tests/test_protocol.lua covers the interval. The fourth failing scenario is correctly excluded: Core.lua:1801-1809 checks the name only, and a PARTY message can only come from a group member. No conflict with docs/compliance.md:76 (the feature is kept; the finding concerns the queued state). | The fix can be one condition: store the sender, and in `tryPendingFlight` require `HB.db.followFlights and HB.IsLeaderName(from) and HB.FromTeamHere(from)` (Core.lua:242, :257). "Clear when the part is switched off" is not needed: a module switch takes effect at the next load (Core.lua:1755) and the state is not saved. |
| C-F2 | Low, Confirmed | Upheld | No change | ItemSync.lua:305-306 (`finished` is both callbacks); scratch re-run: 46,745 bytes, 0 pieces, 0 lines. | None. |
| C-F3 | Low, Confirmed | Upheld | No change | ItemSync.lua:303-305 (`busy = true` before `encode` is evaluated as an argument); scratch re-run: 0 answers after the malformed record. | Merge the root cause with the saved-data group (section 2). The first option of the fix (`pcall(encode)` before `busy`) is enough; do not apply both options. |
| C-F4 | Low, Strong inference | Upheld | No change | UI: Blizzard_StaticPopup/StaticPopup.lua:417 and :909 set the parent on each show; FrameUtil.lua:304-309 returns UIParent; Streamer.lua:48-49 returns in combat, :70 one look per second; KEEP holds StaticPopup1-4 (Streamer.lua:25). | State in the finding that the proposed hook runs addon code on the popup's show path and that the in-combat part cannot be fixed by it; both need the in-game check the report already asks for. |
| C-F5 | Low, Confirmed (gap); Unable to verify (taint) | Upheld | No change | Chat.lua:304-321; UI source read of the field as cited. | Duplicate of F-F6, which rates the same lines Medium. One finding, one severity (section 2). On the evidence of both reports (confirmed record gap, taint effect not shown) Low is the supported rating. |
| C-F6 | Low, Strong inference | Upheld-with-correction | Low, Strong inference | Training.lua:384 (each event calls `recount`), :278-285 (`summary`, then `RedrawTab`). Not measured, as stated. | Gap type "Incorrect" does not fit an unmeasured cost; use "Partial". Keep it out of any headline. |
| C-M1 | Low, Confirmed | Upheld-with-correction | No change | Bags.lua:222-224 ("Temporary."); no mention under docs/ or README.md (search for the probe by name and by "probe" near "bag": no hit). | The code is live, not dead: it registers hooks and prints. S-14 (old paths of a removed feature) does not apply; S-16 does. Because no record says whether the diagnosis is finished, the action is "owner confirms, then remove with its test", not removal on the report's authority. |
| C-M2 | Low, Confirmed | Upheld | No change | As cited (Tooltips.lua:66-70; Style.lua:316-329). | Same root cause as B-M4 (section 2). Prefer the cheaper option (record the field in the contract) unless an in-game effect is shown; an own child frame is more structure. |
| C-M3 | Low, Confirmed | Upheld | No change | Cheapest.lua:109-113 (fails closed, protected call) against Supplies.lua:330 (fails open, unprotected). | None. |
| C-M4 | Low, Confirmed | Rejected as an M item | Open question | Report text: rule "n/a", "No evidence was found that it raises on this client". | No rule and no demonstrated cost; the suggested helper adds structure for an unanswered question. Keep one line as an open question for the in-game list. |
| C-M5 | Low, Strong inference | Upheld | No change | Not reproduced, as stated. | Merge into the saved-data group (section 2). |
| D-F1 | Medium, Strong inference | Upheld-with-correction | Medium, Strong inference | Call path confirmed: UI: Blizzard_MapCanvas/Blizzard_MapCanvas.lua:331 calls `CheckMouseButtonPassthrough` on every acquire; MapCanvas_DataProviderBase.lua:288-300 calls `SetPassThroughButtons` twice; SimpleScriptRegionAPIDocumentation.lua:665-669 marks it `IsProtectedFunction` and `HasRestrictions` (only three methods of that file carry both; `SetParent` at :653 carries the first only). Scratch re-run confirms the acquire in combat. Not observed in the game. Against the title: Nodes.lua:20-24 declares the part `default = false` ("Off by default: not yet checked in the game (owner)"), docs/compliance.md:93 records that as an owner decision, and the reviewer's own probe had to switch the part on (`modules = { nodes = true }`). `nodePlacesMap = true` (Nodes.lua:35) is a recorded plan choice (docs/plans/world/02-gathering.md:31, "In game: not yet (02.7)"). `questPinWorldMap = false` (QuestPins.lua:45) follows Questing-Plan D009 (docs/plans/Questing-Plan.md:172). | 1. Remove "the gathering default bypasses the project's own in-combat hold" from the title and root cause: both providers are held, one by the part's default and one by its switch, and both wait for a scheduled owner check (02.7, 04.9). The finding's value is that the source predicts those checks fail. 2. Add the main trigger, which the report omits: the map itself refreshes every provider when it is shown and when its map changes (UI: Blizzard_MapCanvas.lua:97-101, 669-674, 699-703), so opening or zooming the world map in combat reaches the same call without any team message. 3. Drop "give `nodePlacesMap` the default off": with the guard in `RefreshAllData` it is redundant, and the part default already is the hold. 4. Record as an alternative to evaluate in the game: the pin mixins may override `CheckMouseButtonPassthrough` to skip the call in combat, which keeps pins drawn in combat. |
| D-F2 | Low, Open question (effect); Confirmed (retry, test) | Upheld | No change | Quests.lua:596-610 (one attempt, no retry); tests/stubs.lua:1617 (`ConfirmAcceptQuest` does not clear `W.popup`), so tests/test_automation.lua:468-469 passes on the first half's state; scratch re-run: 0 confirms. UI: EventImplementation.lua:331-338 shows the popup from the game's own handler. | Add that the game's handler is registered before any addon loads, so the failing order is the less likely one in the game; the confirmed defect is the test. Cross-reference F-M1 (the stub's `fire` iterates frames with `pairs`, so the suite cannot pin handler order either). |
| D-F3 | Low, Confirmed (`guideSkips`); Strong inference (rest) | Upheld | No change | Guide.lua:154-157 as cited. | Merge into the saved-data group (section 2). Limit the fix to the reproduced key unless the group decision says otherwise; three separate validators for hand-edited files is more than the evidence supports. |
| D-F4 | Low, Confirmed | Upheld-with-correction | No change | docs/compliance.md:138-141 lists four kinds; the inventory (lines 61-100) has no row matching gossip, guide step, team quest reports or escort readiness (search of the file: no hit). | Assign one gap type ("Doc Drift"). Same root cause as B-F4 (section 2). |
| D-F5 | Low, Strong inference | Upheld | No change | Quests.lua:153-157 (`sendAbandon(o)` without a key) against :194-203; `sendAbandon` without a key uses the unchecked send (Quests.lua:130-134). Follower-side checks as the report states (Core.lua:1806). | None. The proposed fix is the smallest one. |
| D-F6 | Low, Strong inference | Upheld-with-correction | No change | Quests.lua:229-231 (`%d*`, `.+`), :79-86; every test sends an ID (tests/test_quests.lua:61-117, tests/test_modules.lua:221); the leader side always has a numeric ID (Quests.lua:119-122, :201). | Assign one gap type ("Incorrect"). |
| D-F7 | Low, Strong inference | Upheld | Low, Confirmed | GuideArrow.lua:25 ("Off: it records nothing"), :150 (`record` stops), :211-220 (`sample` still calls `learn`). The text and the code path are both direct evidence. | Confidence can be Confirmed for the text mismatch. |
| D-M1 | Performance, Weak inference; Benefit Medium | Downgraded | Candidate, Weak inference; benefit not shown | The report itself states "no measurement". QuestTargets.lua:362 shows the giver walk is cached per key, which the item does not mention. | A Weak inference item cannot be the first of "the three items that would pay back most" (closing paragraph of section 5). Remove it from that sentence, state the cache and when it is dropped, and keep the item as a candidate to measure in the game before any of the four proposed changes (effort M, regression risk Medium) is planned. |
| D-M2 | Reliability, Strong inference | Upheld | No change | TeamAsk.lua:25, :33-35 (`answered` only grows). | None; "keep the last key per leader" is the smaller option. |
| D-M3 | Performance, Strong inference | Upheld | No change | Not re-read beyond the cited lines; no doubt raised. | None. |
| D-M4 | Maintainability, Strong inference | Upheld-with-correction | No change | EnemyGuild.lua:527-528: the event is already registered through the module (`module:RegisterEvent`); :470-478: with the sync off the handler does not return early, it reads the whole roster. | S-5 does not apply (it covers a part that is switched off; here the part is on and a setting is off). Correct the observation and the suggested change: the cost is one roster read per event with the sync off; the fix is to unregister in `StopSync`. |
| D-M5 | Planned, Confirmed | Upheld | No change | Rares.lua header; README rows as cited. | None (no action now). |
| D-M6 | Maintainability, Strong inference | Upheld | No change | Not checked item by item; no doubt raised. | None. |

## 2. Duplicates to merge

| Merge | Reason | Note |
|---|---|---|
| C-F5 and F-F6 | Same lines (Chat.lua:304-321), same rule breach, same fix. | Severities differ (Low, Medium). One entry; Low is the rating both reports' evidence supports. |
| C-F3 (root cause), C-M5, D-F3, A-F7, B-F12 | All are S-9 (Recommended): a saved value of the wrong shape is used without a type check. | One decision item for the owner: validate saved roots once at load, or accept the risk for hand-edited files. Keep C-F3's `busy` ordering as its own small fix, since it turns one bad record into a stuck queue. |
| C-M2 and B-M4 | Private fields on game frames outside the contracts (S-4 exception not recorded). | One item: record the fields or move them to side tables. |
| D-F4 and B-F4 | docs/compliance.md inventory and privacy list not updated for later plans (S-6, S-8). | One documentation task. B-F4 keeps its own severity for the Loadout content. |
| C-F3 and D-F3 (visibility), A-F1, F-F1 | The stuck or empty state is silent because the core runs handlers under `pcall` and reports only in debug mode. | Not duplicates of the defects; cross-reference A-F1/F-F1 as the reason these failures give no message. |
| D-F1 (test gap) and F-F2 | The stub's combat model does not cover the map canvas call. | Cross-reference; the test D-F1 asks for needs the stub change F-F2 describes. |
| D-F2 (test gap) and F-M1 | Handler order is not modelled by the stub. | Cross-reference. |

## 3. Code-health corrections

Unit C:
- Documentation quality row: the statement that "S-10 cites a helper `HB.Coalesce`" is false. S-10 (`00-profile-and-standard.md`:82) says "a coalesced redraw" and names no helper. Remove the statement.
- Dead and stale code row: C-M1 is live temporary code, not dead code (see the table). The rating can stay; the wording should say "temporary diagnostic".
- C-M4 is not an M item (no rule, no cost).
- Ratings are otherwise evidenced and limited to the stated scope. The "Deprecated or removed APIs: Good" rating rests on the calls listed in section 1 of the report only, as its limits column says.

Unit D:
- Closing paragraph of section 5: D-M1 must not lead the list (Weak inference, unmeasured).
- Parallel paths row: "two world-map providers with different defaults" should say that the gathering part itself is off by default (Nodes.lua:24), so the two are held at different levels, not unheld.
- D-M4: rule and observation corrected in the table.
- Dead and stale code row: the `win.lines`/`page.lines` remark is correctly marked "not confirmed"; it must stay a candidate while `HB.Test` and the tests are an open usage channel.
- Stale assumptions row: the note on `UNIT_SPELLCAST_*` and Nodes.lua:605 is correctly left open; no proof was given either way.
- Two findings carry two gap types (D-F4, D-F6); the method allows one.

## 4. Missed risks

No missed High or Critical risk was found while checking. Three points the reports do not carry:

1. D-F1 trigger (Medium, part of D-F1): opening the world map, or changing its map, in combat refreshes every data provider (UI: Blizzard_MapCanvas.lua:97-101, 669-674, 699-703). This is the common path to the protected call and makes the in-game check simple: part on, one remembered place in the zone, open the map in combat.
2. C, item data (Low, candidate): the reviewer's own scratch test "a peer's digest can claim any key with the largest stamp; the record then never updates" passes, and the report lists it only as a trust assumption. A wrong stamp from a team client (clock error, damaged file) is saved and blocks that key with no pruning (ItemSync.lua:279-285 as cited by the report). It belongs in the register as Low, or the report should say why not.
3. C-F4 fix: any hook that re-parents a game popup from addon code runs on the path of popups whose buttons perform protected actions. The current design already re-parents them once per second; the in-game check should include a popup of that kind.

## 5. Verdict per report

**unit-C.md: Accept-with-caveats.** Findings are grounded and the reproductions hold. Before use: merge C-F5 with F-F6 under one severity; remove the `HB.Coalesce` statement; reclassify C-M4 as an open question and C-M1 as live temporary code needing owner confirmation; change C-F6's gap type; add the stamp item or the reason for leaving it out; simplify the C-F1 fix as noted.

**unit-D.md: Accept-with-caveats.** Findings are grounded; D-F1's call path is confirmed and its host effect is a sound Strong inference. Before use: correct D-F1's title, root cause, trigger list and recommendation as in the table; remove D-M1 from the closing recommendation and label it a candidate; correct D-M4; give D-F4 and D-F6 one gap type each; raise D-F7 to Confirmed; add the handler-order note to D-F2.
