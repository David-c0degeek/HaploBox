# Pre-Mortem Record

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain
> Hindsight. Create this file as `docs/plans/archive/desk/pre-mortem.md` only when at least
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
| PM-1 | High | Owner keeps starting the old WoWWindowKit (taskbar pin, desktop and Start shortcuts, Start 5-man.cmd) after Desk is installed; with the lease the second app refuses or hands its command to nobody, so the owner either never really runs Desk or thinks the app "did nothing" | Not stated | `[evidence: D:/repos/WoWWindowKit/install-shortcut.ps1 (WoWWindowKit.lnk in Start and Desktop, pin to taskbar), build.ps1 (Start 5-man.cmd, Controls.cmd), Program.cs SendToRunningInstance with ControlWindowName "WoWWindowKit.Control.1C825122"]` | Before production (owner session) | Desk's install adds Desk shortcuts and renames the old WoWWindowKit.lnk to "WoWWindowKit (old).lnk" until the owner accepts Desk (taskbar pin named in the guide); while Desk holds the lease, Desk answers the old control window name for show controls, show settings and tray only (a legacy --exit never stops Desk); tests for both launch orders | Prevented | 01.3, 01.4, 01.5 |
| PM-2 | High | Desk starts without finding the old install and silently writes settings.default.json (display name Notepad++, 2560x1440 5-man and 10-man coordinates, default hotkeys), so the owner's layouts and hotkeys look lost on the first session | Not stated | `[evidence: Program.cs Main (settings.default.json copied when settings.json is missing); AppSettings.cs FilePath = AppContext.BaseDirectory/settings.json; old settings at D:/repos/WoWWindowKit/dist/settings.json]` | Before production (owner session) | No silent default on first start when an old install may exist: Desk looks in the old shortcut's target folder and D:/repos/WoWWindowKit/dist, else asks the owner for the folder or to start fresh; the carry-over (or the choice to start fresh) is written to app.log and shown once; tests: found, not found and asked, invalid old file | Prevented | 01.3 |
| PM-3 | Medium | After the rename, test.ps1 and smoke-test.ps1 check only the new mutex name, so a test run while the old app runs on the live session starts test clients and Desk instances beside it; a test that sends --exit or catches windows disturbs the owner's game windows | Not stated | `[evidence: test.ps1 header (both scripts rely on the mutex name to avoid touching a live session; a rename must update both); smoke-test.ps1 TryOpenExisting('Local\\WoWWindowKit.1C825122')]` | Before merge (test guard) | Both scripts refuse to run while either the Desk or the legacy WoWWindowKit mutex exists; test.ps1 keeps checking that the scripts and Program agree on both names | Prevented | 01.2, 01.3 |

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
| PM-1 | Prevented Prediction | None | Before production | Effective | Accurate | Installer renames old shortcuts and the lease refuses the old app; owner switched to Desk without starting the old app by mistake. The first install try failed for a different reason (installer run from the repo folder), see CH-MISS-1. |
| PM-2 | Prevented Prediction | None | Before production | Effective | Accurate | Owner's layouts and swaps worked on the first Desk session ("works well!"); carry-over and chooser tested in the legacy group. |
| PM-3 | Prevented Prediction | None | Before merge | Effective | Accurate | test.ps1 saw the live old app's mutex and skipped desktop groups; smoke-test.ps1 refused to run beside it. |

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
| CH-MISS-1 | The shortcut installer, run from the repository's desk folder, could not find the exe built into the install folder | Low | Before production (owner) | The pre-mortem looked at which app starts, not where the owner would run the installer from | When docs send a build to a separate install folder, check every copy of each helper script from where the owner is likely to run it | a48bc05 |
| CH-MISS-2 | The packaged smoke test ran a real first start: its throwaway copy found the owner's old WoWWindowKit through the renamed shortcut and carried its settings over (old files untouched, no tracking record present), which also failed the smoke log check; and the script never loaded System.Drawing under Windows PowerShell 5.1 | Low (no owner files changed) | Before production (first packaged smoke run) | PM-3 looked at the tests seeing the live app, not at a test copy seeing the owner's install through shortcuts | A test copy of an app that migrates on first start must start from seeded settings, or it touches the real machine's old install | this subject's smoke fix |

## Calibration questions

Captain Hindsight should be able to answer, from this file and the implementation evidence:

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?

The goal is not a perfect pessimism score. It is a progressively better ability
to notice the failures that matter before they ship.
