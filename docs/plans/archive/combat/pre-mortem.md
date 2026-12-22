# Pre-Mortem Record

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain
> Hindsight. Create this file as `docs/plans/archive/combat/pre-mortem.md` only when at least
> one material `PM-*` risk survives the pre-mortem. Keep it with the disposable
> plan until sign-off; durable lessons still graduate to the project's normal
> ADR / lessons surfaces.
>
> **History rule.** Prediction fields describe what was believed *before*
> implementation. Once implementation begins, do not rewrite them to match what
> happened. Hindsight appends calibration alongside the prediction instead.

## Prediction register

> `PM-*` IDs are stable and plan-scoped. Never renumber or reuse an ID. If a
> later pre-mortem adds risks to the same plan, continue from the highest number.
>
> Resolution starts `Pending` and becomes exactly one of `Prevented`,
> `Mitigated`, `Disproven / Not Applicable`, or `Explicitly Accepted` before
> final sign-off. `Plan refs` names the box IDs, gate, decision, or other plan
> location that owns the response.
>
> `Cause` is the risk's **Cause** line from the pre-mortem. When the pre-mortem
> states no cause, write `Not stated`; never reconstruct one in hindsight.
> `Guardrail` is the risk's **Mitigation** line plus any Plan Guardrails bullet
> that cites the PM ID.
>
> Replace the placeholder row below with the retained predictions. Do not keep a
> synthetic starter row in a live plan.

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | After someone joins, leaves or swaps places in combat, a decurse button casts on the wrong teammate | Buttons hold unit tokens set by addon code, and party tokens move in combat while addon code cannot change secure attributes | `[evidence: api-research.md §4; Cast.lua aims by name for the same reason]` | In production (owner sees the wrong member cured) | The decurse bar is a SecureGroupHeaderTemplate with a name list: the header moves units securely, also in combat; each button's spell attributes are the same for every member and never change in combat; tests that the unit comes from the header and the spell from the button | Mitigated: the decurse bar is a SecureGroupHeaderTemplate with a name list; spell attributes per button, set out of combat; tests for token swaps (14006a1) | 01.3 |
| PM-2 | High | Creating or retargeting aura containers in combat errors or taints the team frame, so rows stop updating in a fight | AuraContainer is a secure-environment object; its behaviour when addon code calls it in lockdown is not documented | `[evidence: api-research.md §1 "SetUnit / SetAuraSlotCandidateFilters ... during combat are untested"]` | Before production (owner combat check) | Containers created only out of combat (with the row or button), all styling inside initializeFrame, SetUnit and filter changes only out of combat; in combat a changed unit waits and the row shows its effects as out of date | Mitigated: containers made and retargeted only out of combat; a unit changed in combat waits (14006a1) | 01.2, 01.3 |
| PM-3 | Medium | The colour shown for an effect type is wrong (for example poison shown as disease) | Custom colour curves use dispel-type numbers that only Decursive documents | `[evidence: api-research.md §2, DCR_init.lua:125-145]` | Silent | Use Blizzard's own dispel colours (no custom curve), so no numbers are needed; 01.4 confirms each type's colour | Prevented: the game's own dispel colours, no custom numbers (14006a1); colours checked in 01.4 | 01.2, 01.4 |
| PM-4 | Medium | A click on a decurse button runs Blizzard's click binding or Clique instead of the cure | Blizzard's click bindings win on SecureUnitButtonTemplate frames, and Clique acts on frames registered in ClickCastFrames | `[evidence: api-research.md §4 SecureTemplates.lua:847-855; Party.lua:343]` | Before production (owner check) | Decurse buttons use SecureActionButtonTemplate, are never added to ClickCastFrames, and set their own type and spell per mouse button | Mitigated: SecureActionButtonTemplate buttons, never in ClickCastFrames, own type and spell per mouse button (14006a1) | 01.3, 01.4 |
| PM-5 | High | Clicking a row casts twice, or casts Clique's spell instead of the HaploBox binding (or the other way round after a reload) | Rows and pet bars are registered in ClickCastFrames today, so Clique also writes click attributes on them; two writers on one secure frame, last one wins | `[evidence: Party.lua ClickCastFrames[r] = true; Clique registers frames from ClickCastFrames]` | Before production (owner check with Clique on) | While click-casting is on, HaploBox rows and pet bars are taken out of ClickCastFrames before HaploBox writes its attributes, and given back when it is turned off; tests for on, off and cold load with a ClickCastFrames table present | Mitigated: rows and pet tiles leave ClickCastFrames while click-casting is on and return when it is off; tests on, off and cold load | 03.2, 03.4 |
| PM-6 | High | After a binding edit, a reload in combat or a new row from the group header, some rows click with old or no bindings until the next reload | Secure click attributes can only be written out of combat, and the header can make or reuse rows at times the module does not watch | `[inference: Party.lua header rows; 01's combat queue]` | Silent | One apply function writes every binding to every existing row and pet bar out of combat, called on module start, row creation, binding edits and profile change; a change in combat is queued for combat end; tests for each path | Mitigated: one apply function on start, row creation, edits and profile change; combat queue; tests per path | 03.2, 03.3 |
| PM-7 | Medium | A plain left click stops targeting or a right click loses the unit menu after click-casting is turned on with no bindings | Writing a binding set replaces the row's own type1/type2 attributes | `[evidence: Party.lua type1 target]` | Before merge (tests) | Unbound buttons keep today's attributes (left = target); bindings only add or override the button they name, and turning the module off restores today's attributes; tests | Mitigated: unbound buttons keep target and menu; module off restores them; tests | 03.2 |
| PM-8 | High | A Give click puts water or food into a trade with someone else than the member it was meant for | The trade was closed and reopened with another player between showing the panel and the click, or the plan was computed once at trade open and reused | `[inference: TRADE_SHOW/TRADE_CLOSED can come between clicks; Water Dispenser re-plans per fill]` | Silent | Every click re-checks the open trade (a session number set on TRADE_SHOW and cleared on TRADE_CLOSED), the partner's name and that the partner is a team member, and computes the amount from the trade slots and bags at that moment; tests for reopen with another partner and a non-team partner | Mitigated: each Give re-checks the session, partner, team and the trade window; tests for reopen with another partner and a non-team partner (199d9cf) | 04.2 |
| PM-9 | High | An item stays on the cursor, lands in the "will not be traded" slot, or replaces something already offered | The bag-to-trade move is cursor based (pick up or split, then click a trade slot) and fails part way when the slot is taken or the split does not happen | `[evidence: Water Dispenser Bag-Moves.lua:216-290 and Dispenser.lua:199-254 guard the cursor]` | In production (owner sees it) | Only empty slots 1-6; ClearCursor before; after the pick-up check CursorHasItem and the item ID, else ClearCursor and stop; the bag slot's item and count are re-read just before the pick-up; tests | Mitigated: only empty slots 1-6; a cursor HaploBox did not fill is refused, never cleared (differs from the planned ClearCursor before); its own pick-up is checked and put back on any change; tests (199d9cf) | 04.2 |
| PM-10 | Medium | Two quick clicks give twice the amount | The trade API reports a placed item late, so the second click still sees the slot empty and the need unmet | `[evidence: Water Dispenser Dispenser.lua:32 notes ClickTradeButton lags]` | Before production (owner check) | A placed stack counts as given until TRADE_PLAYER_ITEM_CHANGED confirms it (or a short timeout); while one is pending a click does nothing; tests | Mitigated: a placed stack waits until its state is observed (slot shows item and amount, or the whole stack seen back unlocked); no timeout, a failed read keeps the wait; tests incl. delayed, wrong item, stale event, split remainder (199d9cf) | 04.2 |
| PM-11 | Medium | The conjure button casts a rank the partner cannot use, or errors because its attribute changed in combat | Spell attributes are protected; the best rank depends on the partner's level | `[inference: secure buttons; Water Dispenser Conjure-Buttons.lua picks rank by use level]` | Before merge (tests) | The conjure button is a secure action button set only out of combat at trade open (trades cannot open in combat), to the highest known rank whose item the partner can use; it only conjures (placing stays a Give click); tests | Mitigated: conjure buttons set out of combat only after a fresh check, to the best known rank for the partner's level; a secure combat state clears them; tests (199d9cf); live check in 04.3 | 04.2 |
| PM-12 | High | The leader hears "follower in fire" for the wrong toon, or for someone who left, after a roster change in a fight | Aura sounds are tied to a unit token; party tokens shift when someone joins or leaves, and registration is refused while restricted | `[evidence: UnitConstantsDocumentation.lua:47 unitToken; 00 risk note on stale aura sounds]` | Silent | On any roster or team change, follower registrations are removed at once (RemoveAuraSound has no restriction flag) and registered again only when unrestricted, for the tokens then held by team members; tests | Mitigated: follower registrations are keyed by token and the follower's name; any change removes them at once (also while restricted) and they come back when allowed; tests incl. same-token swap (4630fb1); live check 05.4 | 05.1, 05.3 |
| PM-13 | Medium | No sound ever plays although the hazard data and settings are right | The chosen sound is a sound kit or a wrong file ID (AddAuraSound only takes a file name or file ID), or registration returns nil silently | `[evidence: UnitConstantsDocumentation.lua:49-50]` | Before production (owner check) | Only file IDs in the hazard sound choices; the test button plays the same file ID; a nil auraSoundID is counted and shown by the report command; live check 05.4 | Mitigated: only file paths or file IDs accepted, sound kits refused with a reason in /hb hazards; refusals counted and shown; the test button plays the same path (4630fb1); defaults heard in 05.4 | 05.1, 05.4 |
| PM-14 | Medium | Warnings silently stop after an instance change or a fight, until /reload | A refresh requested while restricted is lost, or registered sounds from the last instance pile up | `[inference: GTFO keeps pending refresh flags replayed on ADDON_RESTRICTION_STATE_CHANGED]` | Silent | One desired set per scope; every refresh removes all of HaploBox's handles first, then registers; a refresh while restricted sets one pending flag replayed when every relevant restriction is inactive (event and PLAYER_REGEN_ENABLED); report shows pending and counts; tests | Prevented: keyed diff instead of re-adding (no pile-up), unwanted ones removed at once, one owed refresh replayed on the restriction event and PLAYER_REGEN_ENABLED, Map refusal retried once; tests (4630fb1) | 05.1 |
| PM-15 | High | The meter window throws Lua errors or goes blank in every fight | Code compares, sorts, adds or formats in Lua the secret totals and names C_DamageMeter gives in combat | `[evidence: owner probe 2026-12-03: name, total, per second secret in combat; api-research.md section 6]` | Before production (owner check) | In combat values only go to StatusBar SetMinMaxValues/SetValue and FontString SetFormattedText; rows in the client's order (it sorts); no Lua arithmetic, comparison or concatenation on them; each row painted in pcall; tests with secret values | Mitigated (tests; owner check 06.4 passed 2026-12-03) | 06.2 |
| PM-16 | Medium | The leader gets "X pulled aggro" alerts that are wrong or spam | No tank set, the leader's own target is not what the tank fights, a tank swap, or the alert repeats every update | `[inference: threat is per unit and mob; probe showed plain threat values on the player's target]` | In production (owner sees it) | Only on the leader, in combat, with a team tank in the group; the mob is the tank's target (tank's party token .. "target"), else none; a non-tank follower must hold status 3 while the tank does not; once per member per mob change and at most every 5 s; switchable; tests | Mitigated (tests; 06.4 window check 2026-12-03; the aggro alert checked live by the owner 2026-12-04) | 06.3 |
| PM-17 | Medium | Numbers in the window are unreadable (long decimals) or show "?" | String formats on secret numbers may not round in the client the way they do in Lua | `[evidence: probe printed 36.947368421053 per second through %s]` | Before production (owner check) | Out of combat plain numbers are shortened in Lua (1.2k, 3.4m); in combat SetFormattedText with "%.0f" in pcall, falling back to "%s"; live check 06.4 | Mitigated (tests; owner check 06.4 passed 2026-12-03) | 06.2 |

## Captain Hindsight calibration

> Append or update one row for each `PM-*` risk relevant to the completed review
> target. Do not edit the prediction register to make the prediction look better
> in hindsight.
>
> Outcome is one of:
> - `Prevented Prediction` — the risk was credible and the guardrail prevented it.
> - `Confirmed Prediction` — the predicted failure occurred or was observed during verification.
> - `False Positive / Noise` — later evidence shows the prediction was not materially credible.
> - `Inconclusive` — evidence or observation horizon is insufficient.
>
> A risk that simply has not happened *yet* is not automatically a false positive.
> If its predicted horizon has not elapsed, use `Inconclusive`.
>
> Observed impact: `None`, `Low`, `Medium`, `High`, `Critical`, or `Unknown`.
> Actual detection: `Prevented`, `Before merge`, `Before production`, `In production`, `Silent`, `Not observed`, or `Unknown`.
> Mitigation effectiveness: `Effective`, `Partial`, `Ineffective`, `Not exercised`, or `N/A`.
> Severity calibration: `Underestimated`, `Accurate`, `Overestimated`, or `Not observable`.
>
> The table begins empty. Add a row only when Captain Hindsight has evidence to
> calibrate that prediction; use `Inconclusive` when evidence is insufficient.

| PM ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Hindsight note / evidence |
|---|---|---|---|---|---|---|
| PM-8 | Prevented Prediction | None | Prevented | Effective | Accurate | Tests reopen the trade with another partner and with a non-team partner; every Give and every auto-fill step re-checks the session, partner and team. The owner used auto-fill live with no wrong-partner trade (04.3). |
| PM-9 | Prevented Prediction | None | Before merge | Effective | Accurate | Review rounds tightened the guard before merge (placed only when the slot shows the item and amount; released only when the whole stack is back). The planned ClearCursor before a pick-up was replaced by refusing a cursor HaploBox did not fill, so the player's own cursor is never cleared. No stuck cursor reported live. |
| PM-10 | Prevented Prediction | None | Before merge | Effective | Accurate | The guardrail's timeout was dropped: a stack waits until it is seen; review found the split-remainder case before merge. Auto-fill (D015) reuses the same wait, so it never doubles a stack. |
| PM-11 | Inconclusive | Unknown | Not observed | Not exercised | Not observable | Tests cover the out-of-combat set and the combat clear; the owner's 04.3 answer did not name the Conjure buttons after a fight or a low-level rank. |
| PM-11 | Prevented Prediction | None | Prevented | Effective | Accurate | 2026-12-04 update: 04.4 confirmed the Conjure buttons after a fight and the rank for a low-level member in game; no combat error reported. |
| PM-1 | Inconclusive | None | Not observed | Not exercised | Not observable | Tests cover token swaps; the owner's combat checks (01.4, 01.6) did not include a roster change in a fight. |
| PM-2 | Prevented Prediction | None | Prevented | Effective | Accurate | Rows kept updating in every owner dungeon (01.4, 02.3, 03.4); no taint or error reported. |
| PM-3 | Prevented Prediction | None | Prevented | Effective | Accurate | The owner confirmed each type's colour in 01.4. |
| PM-4 | Prevented Prediction | None | Before production | Effective | Accurate | 01.4: a Blizzard click binding did not take over the bar. |
| PM-5 | Prevented Prediction | None | Prevented | Effective | Accurate | Owner played with Clique loaded (03.4) and with it off (03.6); no double cast reported. |
| PM-6 | Inconclusive | None | Not observed | Not exercised | Not observable | A silent-class risk; tests cover each path, and no stale binding was reported in 03.4 or 03.6. |
| PM-7 | Prevented Prediction | None | Before merge | Effective | Accurate | Plain left click targets and right click opens the menu (03.4, 03.6). |
| PM-12 | Inconclusive | None | Not observed | Not exercised | Not observable | Tests cover the same-token swap; a follower token swap in a fight was not seen live (05.4). |
| PM-13 | Prevented Prediction | None | Before production | Effective | Accurate | Default sounds heard and warnings played in 05.4. |
| PM-14 | Prevented Prediction | None | Prevented | Effective | Accurate | Warnings kept firing through a whole dungeon in 05.4; no /reload needed. |
| PM-15 | Prevented Prediction | None | Prevented | Effective | Accurate | No Lua error or blank window in the owner's dungeons with one, two and three windows (06.4) or after the later meter changes (2026-12-04). |
| PM-16 | Inconclusive | Unknown | Not observed | Not exercised | Not observable | The aggro warning was not named in the owner's checks. |
| PM-16 | Prevented Prediction | None | Before production | Effective | Accurate | 2026-12-04 update: the owner checked the leader's aggro warning in a dungeon ("both done and approved"); no wrong or repeated alert reported. |
| PM-17 | Prevented Prediction | None | Before production | Effective | Accurate | Numbers read shortened in the owner's dungeon (06.4). |

## Misses

> A miss is a meaningful failure, regression, or material risk discovered after
> implementation that the pre-mortem did not predict. Misses use their own
> stable, plan-scoped IDs: `CH-MISS-1`, `CH-MISS-2`, and so on. Never renumber or
> reuse them.
>
> The table begins empty. Do not retain a placeholder `CH-MISS-*` row in a live
> plan; append the next ID only when a real miss is found.

| ID | Failure | Observed impact | Actual detection | Why Pre-Mortem missed it | Future lesson | Evidence / refs |
|---|---|---|---|---|---|---|
| CH-MISS-1 | A meter window switched off could be moved in unlock mode but always went back to its default place | Low | In production (owner) | The pre-mortem looked at combat values, not at placement; unlock preview showed only the windows in use, so the switched-off one had no frame | Unlock mode must show every frame the player may place, also ones switched off | 06; fixed 39e52c0 |
| CH-MISS-2 | A second Give click said "nothing more to give" while the mage still held its reserve | Low | In production (owner) | The pre-mortem covered wrong partners and doubled stacks, not a click that does nothing; the reserve rule blocked every later click | When a guard refuses an action the player asked for twice, check whether the second ask means "override" | 04; fixed 16f48b5 |

## Calibration questions

Captain Hindsight should be able to answer, from this file and the implementation evidence:

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?

The goal is not a perfect pessimism score. It is a progressively better ability
to notice the failures that matter before they ship.
