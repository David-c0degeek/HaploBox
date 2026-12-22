# Pre-Mortem Record

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain
> Hindsight. Create this file as `docs/plans/archive/foundation/pre-mortem.md` only when at least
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
| PM-1 | High | A default-enabled feature misses initialization, or options appear empty after reload | Not stated | `[evidence: Core.lua:1292-1314 sets HB.db and creates options at ADDON_LOADED; Core.lua:1322 and feature event frames (e.g. Cast.lua:309-321) act on PLAYER_LOGIN]` | Before merge | Defined startup sequence: initialize saved settings, resolve enabled modules and register their handlers, build options, then dispatch later events; cold-load test for one disabled and one enabled module with login initialization | Prevented | 01.1, 01.5 |
| PM-2 | High | A supposedly disabled module still mutates secure UI, or an active teamframe crashes because another module is disabled | Not stated | `[evidence: Death.lua:39, Lead.lua:143, Heals.lua:307 and Nodes.lua:636 create frames at file scope; Core.lua:628-630 can schedule module callbacks]` | Before merge | Move all runtime registration and frames into enabled initialization; test a real disabled feature, secure bindings with their existing names, and a dependency-off combination (a registry-only sentinel test cannot catch these leaks) | Prevented | 01.3, 01.4 |
| PM-3 | Medium | Mixed-version teams silently stop accepting messages after handlers move | Not stated | `[evidence: Core.lua:1650-1666 encodes channel and sender policy before dispatch; Share.lua:244 adds current-group/accepted-leader checks]` | Silent | Preserve the existing kind/channel/sender policy and queue semantics throughout the move; rerun protocol and share tests per slice; keep existing flat settings keys and explicit false values | Explicitly Accepted | 01.2, §1 Risks |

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
| PM-1 | Prevented Prediction | None | Prevented | Effective | Accurate | Fixed order in Core.lua ADDON_LOADED (settings with module defaults, enableModules, CreateOptions); cold-load tests in test_modules.lua; options built from running modules with per-module tests in test_settings.lua (340/340 at ce7ec80). In-game load still part of 01.7. |
| PM-2 | Prevented Prediction | Low | Before merge | Effective | Accurate | The failure class appeared during the moves and was caught by navigator review, not shipped: spell macro modes offered while cast was off (codex #23), and a check on the saved choice instead of the running module (codex #24). test_dependencies.lua: each module off alone and all off, no handler errors, secure buttons exist only while their module runs. |
| PM-3 | Inconclusive | Unknown | Not observed | Partial | Not observable | Kinds, channel/sender policy and queue unchanged; protocol and share tests green after every move. A mixed-version team (branch on one toon, main on others) has not been played yet; settles with 01.7. Final (01.7): owner play unchanged; a mixed-version team cannot occur with one shared AddOns folder, so the risk is accepted rather than observed. |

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
| CH-MISS-1 | Two meanings of "on": the saved choice for the next load and the running state were mixed up in a dependency check | Low (offered actions whose buttons did not exist after a pending switch) | Before merge | The pre-mortem looked at load order and leaks, not at the window between a switch and /reload | A module API with a deferred switch needs two named states, and dependent features read the running one; test a pending switch both ways | codex #24; lessons.md 2026-12-02 cast/spellmacros; test_spell_macros.lua pending-switch tests |

## Calibration questions

Captain Hindsight should be able to answer, from this file and the implementation evidence:

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?

The goal is not a perfect pessimism score. It is a progressively better ability
to notice the failures that matter before they ship.
