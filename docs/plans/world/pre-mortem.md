# Pre-Mortem Record (World plan)

> Plan-scoped bridge between the pre-mortems (01.0, 04.0), implementation and Captain Hindsight. Prediction fields describe what was believed before implementation; once a subject's code begins, they are not rewritten. Hindsight appends calibration below.

## Prediction register

Subject 01 (error catcher), written 2026-12-15 before any code. Evidence: Interface/AddOns/Blizzard_ScriptErrors/Blizzard_ScriptErrors.lua (forever UI source): the game's HandleLuaError is set with seterrorhandler at :101; it formats the message, logs it with addframetext and C_Log.LogErrorMessage only when canaccessvalue is true (:78-84), calls handlers added by AddLuaErrorHandler, which needs a secure caller (:66-69), and passes the error to ProcessExceptionClient (:94-98). Blizzard_Game/Shared/EventImplementation.lua:90-92 shows the ADDON_ACTION_FORBIDDEN popup.

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Errors vanish from the game's own log and crash reporter while the catcher is on | An addon cannot use AddLuaErrorHandler (secure callers only), so it must replace the handler with seterrorhandler; a replacement that does not pass on loses the game's logging and ProcessExceptionClient | `[evidence: Blizzard_ScriptErrors.lua:66-69, :71-101]` | Silent | The catcher keeps the handler it replaced and calls it for every error after recording; switched off, it sets nothing; a harness test asserts the previous handler is called | Pending | 01.1 |
| PM-2 | High | An error inside the catcher (or the window it opens) loops: each error raises another | The handler or its notice code errors while handling an error | `[inference]` | Before merge | The handler records with pcall and a re-entry flag; a second error while handling is counted, not handled again; the window is never built inside the handler (the notice is deferred to the next frame) | Pending | 01.1, 01.3 |
| PM-3 | High | A secret value is saved or sent: a Lua error on secret data or a taint message carries it; saved, it turns to nil (S-4); sent, it errors | Error text, stack and locals may be secret on Forever; the game itself checks canaccessvalue before logging | `[evidence: Blizzard_ScriptErrors.lua:78-84; design-notes S-1, S-4]` | In production | Each field is tested with issecretvalue (Core's secret helper); a secret field is stored and sent as a fixed "secret" text; a harness test with a secret message | Pending | 01.1, 01.4 |
| PM-4 | Medium | Private text leaves the toon: locals hold whispers, names or chat lines, and an error message itself can carry free text (a chat line or a name formatted into it); sent over the group channel, an outsider in the group reads it | debuglocals captures every local; error text is free-form; the group channel is readable by any addon in the group (docs/compliance.md privacy) | `[evidence: Blizzard_ScriptErrors.lua:59-60; docs/compliance.md "Follow, focus, errors" row]` | Silent | Only bounded metadata is relayed: the addon folder and file:line where the error was raised (parsed from the message's "Interface/AddOns/<addon>/<file>.lua:<line>:" prefix, else "unknown"), the kind (error, blocked, forbidden, warning) and the count; no message text, stack or locals leave the follower, whose own window keeps them. Transport: addon whisper to the leader only, and only when sender and receiver are both on the team roster, checked at send and at receive (as the inventory sync does). Harness tests: an error whose message holds a whisper text relays only the metadata; a non-team leader or an outsider gets nothing | Pending | 01.1, 01.4 |
| PM-5 | Medium | Saved data grows without end: a looping error raised every frame for hours | Each distinct error kept with its stack and locals across sessions | `[inference]` | In production | One entry per distinct message and first stack line with a count; a cap on entries per session and on sessions kept; locals cut to a fixed length | Pending | 01.1 |
| PM-6 | Medium | Errors raised before HaploBox loads are missed, and the window looks complete | HaploBox's folder sorts after addons that load first; BugGrabber's folder name starts with "!" for this reason | `[evidence: installed !BugGrabber folder name; research §1]` | Silent | The window and README say errors are caught from HaploBox's load on; nothing claims all | Pending | 01.2 |
| PM-7 | Medium | Two catchers fight while BugGrabber is still loaded: double notices, the game's popup back, or one catcher sees nothing | Both replace the same error handler | `[evidence: research §1 (BugGrabber sets seterrorhandler)]` | Before production | While BugGrabber is loaded, the catcher stays passive and says so (§6.27). The owner's check (01.5) runs in two steps: with BugSack and BugGrabber loaded, HaploBox says it is passive and adds no notice; then both are disabled in the AddOns list and the game reloaded, and HaploBox catches; only then does the owner uninstall them | Pending | 01.1, 01.5 |
| PM-8 | Medium | A follower's error storm floods the leader or the addon-message throttle, delaying team messages | A repeated error relayed on each count | `[inference]` | Before production | Only a new distinct error is relayed, at most a few per minute per toon; counts are not relayed one by one | Pending | 01.4 |

## Captain Hindsight calibration

| PM ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Hindsight note / evidence |
|---|---|---|---|---|---|---|

## Misses

| ID | Failure | Observed impact | Actual detection | Why Pre-Mortem missed it | Future lesson | Evidence / refs |
|---|---|---|---|---|---|---|

## Calibration questions

- Did we predict the right failure class?
- Did we predict its severity accurately?
- Did we predict where it would be detected accurately?
- Did the chosen guardrail actually work?
- What escaped prediction entirely?
