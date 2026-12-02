# Pre-Mortem Record

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain
> Hindsight. Create this file as `docs/plans/combat/pre-mortem.md` only when at least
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
| PM-1 | High | After someone joins, leaves or swaps places in combat, a decurse button casts on the wrong teammate | Buttons hold unit tokens set by addon code, and party tokens move in combat while addon code cannot change secure attributes | `[evidence: api-research.md §4; Cast.lua aims by name for the same reason]` | In production (owner sees the wrong member cured) | The decurse bar is a SecureGroupHeaderTemplate with a name list: the header moves units securely, also in combat; each button's spell attributes are the same for every member and never change in combat; tests that the unit comes from the header and the spell from the button | Pending | 01.3 |
| PM-2 | High | Creating or retargeting aura containers in combat errors or taints the team frame, so rows stop updating in a fight | AuraContainer is a secure-environment object; its behaviour when addon code calls it in lockdown is not documented | `[evidence: api-research.md §1 "SetUnit / SetAuraSlotCandidateFilters ... during combat are untested"]` | Before production (owner combat check) | Containers created only out of combat (with the row or button), all styling inside initializeFrame, SetUnit and filter changes only out of combat; in combat a changed unit waits and the row shows its effects as out of date | Pending | 01.2, 01.3 |
| PM-3 | Medium | The colour shown for an effect type is wrong (for example poison shown as disease) | Custom colour curves use dispel-type numbers that only Decursive documents | `[evidence: api-research.md §2, DCR_init.lua:125-145]` | Silent | Use Blizzard's own dispel colours (no custom curve), so no numbers are needed; 01.4 confirms each type's colour | Pending | 01.2, 01.4 |
| PM-4 | Medium | A click on a decurse button runs Blizzard's click binding or Clique instead of the cure | Blizzard's click bindings win on SecureUnitButtonTemplate frames, and Clique acts on frames registered in ClickCastFrames | `[evidence: api-research.md §4 SecureTemplates.lua:847-855; Party.lua:343]` | Before production (owner check) | Decurse buttons use SecureActionButtonTemplate, are never added to ClickCastFrames, and set their own type and spell per mouse button | Pending | 01.3, 01.4 |
| PM-5 | High | Clicking a row casts twice, or casts Clique's spell instead of the HaploBox binding (or the other way round after a reload) | Rows and pet bars are registered in ClickCastFrames today, so Clique also writes click attributes on them; two writers on one secure frame, last one wins | `[evidence: Party.lua ClickCastFrames[r] = true; Clique registers frames from ClickCastFrames]` | Before production (owner check with Clique on) | While click-casting is on, HaploBox rows and pet bars are taken out of ClickCastFrames before HaploBox writes its attributes, and given back when it is turned off; tests for on, off and cold load with a ClickCastFrames table present | Pending | 03.2, 03.4 |
| PM-6 | High | After a binding edit, a reload in combat or a new row from the group header, some rows click with old or no bindings until the next reload | Secure click attributes can only be written out of combat, and the header can make or reuse rows at times the module does not watch | `[inference: Party.lua header rows; 01's combat queue]` | Silent | One apply function writes every binding to every existing row and pet bar out of combat, called on module start, row creation, binding edits and profile change; a change in combat is queued for combat end; tests for each path | Pending | 03.2, 03.3 |
| PM-7 | Medium | A plain left click stops targeting or a right click loses the unit menu after click-casting is turned on with no bindings | Writing a binding set replaces the row's own type1/type2 attributes | `[evidence: Party.lua type1 target]` | Before merge (tests) | Unbound buttons keep today's attributes (left = target); bindings only add or override the button they name, and turning the module off restores today's attributes; tests | Pending | 03.2 |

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

## Calibration questions

Captain Hindsight should be able to answer, from this file and the implementation evidence:

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?

The goal is not a perfect pessimism score. It is a progressively better ability
to notice the failures that matter before they ship.
