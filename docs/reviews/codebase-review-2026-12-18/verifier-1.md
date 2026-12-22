# Verifier 1: units A and B

Stage 6 verification of unit-A.md and unit-B.md against the frozen copy at `9eac7ef`, the game UI source at 1.60.1.71346 (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) and the project standard (00-profile-and-standard.md). File and line references without a prefix are in the frozen copy; `UI:` is the game UI source under Interface/AddOns.

## Scope and method

- Every Medium finding and Medium maintainability item of both units was checked against the cited code, docs/compliance.md, docs/roadmap.md and the UI source.
- Low findings were checked where a reproduction existed or a concrete doubt arose. Low findings not listed in the table were not re-examined.
- Reproductions re-run (read-only on the copy): `python run_scratch.py t_core.lua` (scratchpad/A) and `python run_b.py <copy> repro_b.lua` (scratchpad/B). Both printed the output the reports quote (T1, T3, T4, T5, T6a-c, T7, T7b; the five B cases).
- Not run: the project suite, luacheck, anything in the game, C#.

## Findings checked

| ID | Reviewer: severity, confidence | Verdict | Corrected severity, confidence | Deciding evidence | Correction needed |
| --- | --- | --- | --- | --- | --- |
| A-F1 | Medium, Confirmed | Upheld | Medium, Confirmed | Core.lua:746-751, 1934-1948 (`pcall`, error to `debug`); Core.lua:158 (prints only with `debug` on); contrast 1869-1872; T3 re-run: handler saw nil, 0 chat lines | No recorded owner decision covers the debug-only report (searched code-rules.md, roadmap.md, design-notes.md). Count A-M4 and the fix of A-F5 under this finding. |
| A-F2 | Medium, Confirmed (behaviour) / Strong inference (impact) | Downgraded | Low, Confirmed (behaviour) / Weak inference (impact); status Ambiguous | Whispers.lua:72 (no leader-in-group or own-team check); docs/compliance.md row "Whisper forwarding" ("Addon whisper to the leader", mixed group "Not affected", "Kept": no in-group or roster condition, unlike the "Error reports" row); S-8 "Applies when" lists stats, items, profiles, heals, enemy lists; Team.lua:293-296, 350-357 (a leader is stored only from the follower's own Accept or its stored leader) | The behaviour is as reported (T7, T7b re-run). The recorded row does not make it a violation, and the receiver is always a leader this toon accepted, so the privacy impact needs a stored leader that is no longer the owner's character. Report it as an inconsistency with `leaderToTell` (Core.lua:446-451) for an owner decision. Smallest fix if the owner wants the rule: add `HB.TeamMemberHere(leader)` to the gate at Whispers.lua:72; exporting `leaderToTell` or a send-time check is not needed for one caller. The reply relay (Whispers.lua:73-79) shares the gate and belongs to the same decision. |
| A-F3 | Medium, Confirmed | Upheld | Medium, Confirmed | README.md:351, 432; docs/compliance.md "Ground rules" and its opening paragraph (the policy forbids mirroring input across accounts); desk/README.md:26-42 states the opposite position | None. No owner decision permits the two sentences (searched compliance.md, roadmap.md). |
| A-F4 | Low, Strong inference | Upheld | Low, Strong inference | Widgets.lua:516 (parent UIParent), 563-571; UI:Blizzard_FrameXML/MovieFrame.lua:62, 82 and Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:445 (`UIParent:Hide()` for movies and full-screen panels) | Add the full-screen panel path to the failing condition. T5 runs the script by hand; the stubs do not model a parent hide, as the report says. |
| A-F5 | Low, Confirmed | Upheld | Low, Confirmed | Core.lua:369-376; T4 re-run (8 sent, 9 after 120 s, 13 after one more enqueue) | `e.check()` at Core.lua:361 is unprotected in the same loop; include it. Fix together with A-F1. |
| A-F7 | Low, Confirmed | Upheld-with-correction | Low, Confirmed | Core.lua:1429-1434 (only HaploBoxCharDB is type-checked); T6a-c re-run | The only failing input is a hand-edited file; S-9 is Recommended. Limit the correction to the root type checks already used for HaploBoxCharDB. Running the active profile through `P.Clean` at every load is out of proportion to the cost. Same root cause as B-F12. |
| A-F8 | Low, Confirmed | Upheld | Low, Confirmed | T1 re-run: the whispered team is applied, list size unchanged | None. |
| A-M1 | Medium, Confirmed | Upheld-with-correction | Medium, Confirmed | Core.lua:1565-1600 lists 25 kinds; `POLICY` (1601-1606) holds 34; missing A, Er, Np, Es, Ea, Ek, Eh, El, Sm; whisper sentence names 18 of 23 and 12 of 17 | The S-6 link for `Sm` is not shown: Streamer.lua:120-133 switches a display mode, not a gameplay action. Move the missing compliance row to the merged compliance item below. |
| A-M4 | Medium, Confirmed | Upheld-with-correction (duplicate) | Not counted separately | Same sites as A-F1 and A-F5 | Same root cause and same fix as A-F1; listing it as a second Medium double-counts. Keep it as the recommended shape of the A-F1 fix. `pcall` followed by `geterrorhandler()(err)` (Core.lua:1869-1872) reports the dispatcher's stack, not the failing handler's; say so in the correction. |
| A-M2 | Low, Confirmed | Upheld | Low, Confirmed | `combatFrozen`, `placePending`, `showPending`: no writer or reader outside Unlock.lua:43-48, 89, 96, 130-131 (grep over shipped files, XML, tests, docs); `U.EndDrag` only at Unlock.lua:100; not in the macro API list (roadmap.md:138, P027) | None. Hidden-usage channels are closed. |
| A-M5 | Low, Strong inference | Rejected as an M item | Observation | The only cited cost is one misplaced comment (A-M3) | A new file for about 150 lines (Effort M, load-order risk) is not backed by a demonstrated cost and conflicts with the project's smallest-change rule. |
| A-M6 | Low, Weak inference (candidate) | Upheld | Low, candidate | UI:Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:528-531 (`result`, non-nilable) | Correctly graded as a candidate; S-14 lists client API fallbacks as an exception. |
| B-F1 | Medium, Strong inference | Upheld-with-correction | Medium, Strong inference (in-game check required before the fix) | Loadout.lua:83, 91-94; UI:Blizzard_ActionBar/Shared/ActionButton.lua:1038-1043, 1049-1054 and Mainline/AssistedCombatManager.lua:205-208 (for `"macro"` with sub type `"spell"` the id is a spell ID) | State the limits: (1) the UI source does not show what the id is for a macro whose sub type is not `"spell"`; (2) UI:Blizzard_ActionBar/WoWLabs/ActionButtonOverrides.lua:111-115 passes the id to `GetMacroSpell` (another game type's override, but contrary evidence in the same source); (3) docs/plans/frames/pre-mortem.md:106 records the owner's in-game import and team send as working; (4) the harness case is circular: its stub returns what the finding assumes. Add `/dump GetActionInfo(<macro slot>)` on this client as the first step. |
| B-F2 | Medium, Strong inference | Upheld-with-correction | Medium, Strong inference; status Unwired on this client (candidate) with Doc Drift | UI:Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1269-1284; unguarded calls at Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1186-1187 (TOC line 99, no game-type filter) and Blizzard_PersonalResourceDisplay.lua:396-397 (camelot); Indicators.lua:33-39; Heals.lua:202 (sends without looking at the global) | Not "Incorrect": choosing the source by the global's existence is the recorded rule (docs/compliance.md row "Team heal announcements": "the client's API wins where it exists"; Heals.lua:16; Indicators.lua:33-34). What is stale is the premise that Forever lacks the API (Heals.lua:1-2, README.md:57). It is a known open owner check (docs/code-review-2026-12-04.md:81), not a new discovery. Until the in-game check, "never displayed" is a candidate. Merge B-M1 into it. |
| B-F3 | Medium, Strong inference (not measured) | Downgraded | Low, Strong inference for the code path, Weak inference for the impact | ActionBars.lua:273-291, 715-718 (the path is as described); S-10 exception "Measured as cheap"; no measurement in either direction; the owner's in-game action bar checks are recorded without a frame-time complaint (docs/plans/frames/pre-mortem.md:77-78) | An unmeasured cost does not carry Medium. Smallest fix first: take `indexSlots()` out of the per-event path (it is needed only on slot, page and bar changes). Per-aspect updates and coalescing (Effort M, regression risk Medium) only if a measurement shows a cost. |
| B-F4 | Medium, Confirmed | Downgraded | Low, Confirmed; status Doc gap | docs/compliance.md has no row for the send (grep: 0 hits for "loadout", "bars, keys"); the mechanism is a recorded decision: roadmap.md:119 (P008: send by whisper to team members in the group, receiver accepts in a popup, undo), docs/plans/frames/08-bars-between-toons.md:4, 39, roadmap.md:37 (plan signed off by the owner) | "The owner's decision on this remote action is not recorded" is overstated: the decision is recorded in the roadmap, the compliance row is missing. The hostile case needs a modified client on a team account and the receiver's Accept (Loadout.lua:779, 809). Correction: add the row. A details view of macro bodies and key changes is new structure without an owner request; list it as an owner option, not as part of the fix. |
| B-F5 | Low, Confirmed / Strong inference | Upheld | Low | Loadout.lua:254; UI:Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:1845 (`letters="16"`); re-run: 20-byte name, `Encode -> nil damaged` | None. |
| B-F6 | Low, Confirmed | Upheld | Low | Re-run: second Apply answers "an import is still running" | None. |
| B-F7 | Low, Confirmed | Upheld | Low | Lead.lua:37, 96, 196; re-run | None. Needs a modified client on a team account, as the report says. |
| B-F11 | Low, Weak inference | Upheld-with-correction | Low, Weak inference | UnitKit.lua:186-188: line 188 is reached only when `inRange` is not secret; both returns carry the same `SecretReturns` flag | The UnitKit item is weaker than the other three; say so. Merge B-M6 into it. |
| B-F12 | Low, Strong inference | Upheld-with-correction | Low | As A-F7 | Same root cause as A-F7: one item, minimal type checks. |
| B-M1 | Medium, Strong inference | Upheld-with-correction (duplicate) | Not counted separately | Same evidence as B-F2 | Merge into B-F2. "Benefit High" depends on the in-game check. |
| B-M5 | Low, Confirmed | Rejected as an M item | Observation | Cost stated is file size ("every change touches the largest file") | Size alone is not a cost; the fix is Effort L with Medium regression risk. Row add-ons are already separate through `HB.RowHooks`. |

Low findings and items not listed (A-F6, A-M3, A-M7, A-M8, B-F8, B-F9, B-F10, B-M2, B-M3, B-M4, B-M7, B-M8) were not re-examined beyond confirming that the cited lines exist where they were opened (B-F9: Dispels.lua:586, Cast.lua:316-328).

## Duplicates to merge

| Merge | Root cause | Keep as |
| --- | --- | --- |
| A-F1 + A-M4, with A-F5 as a second site | Callback errors have no single report path | A-F1 (Medium); A-F5 stays a Low instance fixed by the same helper |
| B-F2 + B-M1 | Announced-heals path behind a global that exists on this client | B-F2 |
| B-F11 (Party.lua:698-718 part) + B-M6 | Second aura reader without the secret checks | B-F11 |
| A-F7 + B-F12 | Saved tables used without a shape check | One Low item across units |
| A-M1 (the `Sm` row) + B-F4 (the `L` row) | docs/compliance.md inventory behind the protocol (`POLICY`) | One documentation item: see "Missed risks" 1 |
| A-F2 + the reply relay gate (not reported) | Whispers.lua:72 gate does not use the leader-in-group rule | A-F2 |

A-F5 and B-F6 share a pattern (an unprotected callback or step leaves state stuck) but are different sites with different fixes; no merge.

## Code-health corrections

Unit A:

- "Dead and stale code: Needs work" rests on one Low item (A-M2). The evidence supports "Acceptable".
- "Under-structure: Needs work" rests on A-M5, rejected above. The evidence supports "Acceptable".
- Section 2, verified design property (c) (no taint from `UISpecialFrames` inserts) is a taint statement taken from the source (UIParentPanelManager.lua:1168). The standard caps such statements at Strong inference; it should not be listed as verified.
- Section 4 counts "Medium 3"; with A-M1 and A-M4 the report carries five Medium labels. After this verification: Medium A-F1, A-F3, A-M1; A-F2 Low; A-M4 merged.
- A-M6 is correctly graded as a candidate with its proof for the send path; no change.
- A-M2 dead-code claim: hidden-usage channels checked and closed (events, slash words, Bindings.xml, macro API list P027, settings tables, tests); no change.

Unit B:

- "Stale assumptions: Needs work" lists B-F1 and B-F2 as shown. Both rest on the UI source without the in-game proof and should be graded as candidates; B-F5 is shown.
- "Dead and stale code: Needs work" rests on B-F2 (candidate) and a one-item loop (B-M8). The evidence supports "Acceptable, pending the in-game check".
- "Under-structure: Needs work" rests on file size and function length (B-M5, rejected). The evidence supports "Acceptable".
- B-M3: "#N" numbers are issue numbers (docs/compliance.md:3, README.md:524); S-16 exempts a cited upstream issue. The Ambiguous label is right; it is an owner question, not a violation.
- Section 2 "No unguarded protected call was found in this unit" is limited to reading; taint and protected enforcement cannot be shown offline. The limit is stated in section 1 and should be repeated beside the claim.
- The note that S-10 cites a helper `HB.Coalesce` that does not exist is correct (no hit in the copy) and is a correction for the standard.

## Missed risks

None at High. Found while checking:

1. **Compliance inventory against the protocol was not compared as a whole.** `POLICY` (Core.lua:1601-1606) has 34 kinds. docs/compliance.md has no row for bars, keys and macros (`L`), streamer mode on followers (`Sm`), team item data (`X`), enemy player reports (`Ep`, `Es`, `Ea`, `Ek`, `Eh`, `El`) or the guide and team quest kinds (`U`, `J`, `V`, `O`): grep for "loadout", "streamer", "item data", "enemy", "guide" gives 0 hits. Information-only kinds have rows elsewhere in the table (for example "Remembered gathering places"), so the inventory is expected to cover them. Each unit reported one missing row; neither ran the full comparison. Severity Low to Medium (documentation; S-6 for any kind that makes a follower act). Not audited here: whether each of those kinds is information only.
2. **Reply relay shares the A-F2 gate.** Whispers.lua:73-79: a direct whisper from the stored leader's name within 5 minutes of a forward is re-sent as a chat whisper to the third party; the leader need not be in the group. Same owner decision as A-F2; Low.
3. **Test stubs for undocumented engine functions carry the code's assumption.** tests/test_loadout.lua:7 and tests/stubs.lua:829-834 return two values from `GetActionInfo`; no contract in tests/blizzard pins the three-value form the UI source uses (ActionButton.lua:1038). B-F1 mentions the test stub; the missing contract is the durable gap (S-15).

## Verdict per unit report

**unit-A.md: Accept-with-caveats.** Findings are grounded in the cited code and the reproductions repeat. Corrections before use:

1. A-F2: Medium to Low, status Ambiguous, impact confidence Weak inference; cite the compliance row; reduce the fix to the one-line gate or an owner decision.
2. A-M4: merge into A-F1; do not count it as a separate Medium.
3. A-M5: remove as a maintainability item (keep as an observation); set "Under-structure" and "Dead and stale code" to Acceptable.
4. A-F7: limit the correction to root type checks; merge with B-F12.
5. A-M1: drop the S-6 claim for `Sm` or move it to the compliance inventory item.
6. Section 2 (c): grade as Strong inference.

**unit-B.md: Needs-correction.** The code observations hold, but three of four Medium findings carry a severity or status the evidence does not support, and two host-behaviour claims are stated more firmly than the UI source allows. Corrections before use:

1. B-F1: keep Medium; add the contrary evidence and the limits listed above; make the in-game `GetActionInfo` check the first step; mark the harness case as illustrative.
2. B-F2: status "Unwired on this client (candidate) with Doc Drift", not "Incorrect"; cite the compliance row and the 2026-12-04 open check; merge B-M1.
3. B-F3: Medium to Low until measured; put the one-line fix first.
4. B-F4: Medium to Low, status Doc gap; correct the statement on the owner decision (roadmap P008, plan 08); the details view is an owner option.
5. B-M5: remove as a maintainability item; set "Under-structure" to Acceptable; mark "Stale assumptions" and "Dead and stale code" as pending the in-game checks.
6. B-F11: mark the UnitKit.lua:188 item as the weakest; merge B-M6. B-F12: merge with A-F7.
