# Pre-mortem records (Inventory plan)

## Subject 06: removing Desk's WoWWindowKit migration layer (box 06.4, 2026-12-04)

Failed future: after the removal, Desk either refuses to start on the owner's existing settings.json, or a crash leaves Windows' active window tracking on and the next start no longer repairs it, because the tracking record code that lived beside the legacy code went with it.

Evidence read: LegacyApp.cs, LegacyChooser.cs, Program.Main, TrayApp constructor, WindowTracking.cs, AppSettings.Load/JsonOptions, SelfTest groups legacy and tracking-marker, the owner's install folder and D:/repos/WoWWindowKit/dist.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Desk stops starting for the owner: settings.json still holds MigratedFrom, LegacyMarker and LegacyMarkerStamp after the properties are deleted. | Removing the properties makes those JSON keys unknown; a stricter reader would throw at startup. | [evidence: AppSettings.JsonOptions has no UnmappedMemberHandling, so System.Text.Json skips unknown keys] [evidence: the owner's settings.json has MigratedFrom set] | Before merge, only if a test loads a file with those keys | The settings fixture (it holds the three keys) must still load after the removal; the fixtures check compares every kept value and lists the three removed keys as the only difference; Save writes them no more. | 06.2; self-test group fixtures | Mitigated: the fixtures group checks the three keys are in the file, loads it, and compares every other key value for value and after a save (passes) |
| PM-2 | High | After a crash or kill, Windows' active window tracking stays on: the next start no longer reads Desk's own window-tracking.restore. | The record's file name constant (LegacyApp.MarkerName) and the TrayApp branch that chose between a blocked and a normal WindowTracking are inside the code being removed; deleting them whole loses the normal path or renames the file. | [evidence: TrayApp ownMarker = Path.Combine(BaseDirectory, LegacyApp.MarkerName); WindowTracking repairs from the marker in its constructor] [inference: a mechanical delete of LegacyApp breaks this] | Before merge: the tracking-marker self-test group, window-free | Move the name into WindowTracking first (same file name, window-tracking.restore), TrayApp always builds new WindowTracking(ownMarker); tracking-marker group passes unchanged before and after. | 06.2 first step; self-test group tracking-marker | Prevented: WindowTracking.MarkerName keeps the file name, TrayApp always builds new WindowTracking(ownMarker); tracking-marker group unchanged and passing |
| PM-3 | Medium | A fresh install starts with no settings, or asks a WoWWindowKit question, or exits. | The default-settings copy exists only inside LegacyApp.Begin's "start fresh" branch. | [evidence: Program.Main first-start block calls LegacyApp.Begin; Begin copies settings.default.json only for Choice.StartFresh] | Before production: smoke-test (packaged app starts with fresh settings) | A plain first-start step in Program copies settings.default.json and keeps the startup note about the 2560 x 1440 layouts; a new self-test check covers it (no settings.json -> the defaults, nothing asked); smoke-test still passes. | 06.2; new self-test check; smoke-test | Mitigated: AppSettings.CreateFromDefaults with settings-group checks (copies the defaults; bad or missing defaults throw and write nothing); smoke-test passes |

### Assumptions

- No old WoWWindowKit tracking record waits anywhere: D:/repos/WoWWindowKit/dist has no window-tracking.restore and the owner's settings say LegacyMarker null, so nothing is lost by dropping the apply/discard path. Checked 2026-12-04.
- WoWWindowKit no longer runs on this machine, so dropping the lease cannot let both apps fight over the windows. The owner removes the old app (manual step if it is still installed).
- Every WoW client title is "WoW n" or a class name, not "WOB n" (owner decision D004).

### Verdict

PROCEED WITH GUARDRAILS: the removal is sound; PM-1 to PM-3 travel with 06.2 as listed.
