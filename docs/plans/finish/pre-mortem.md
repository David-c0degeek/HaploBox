# Pre-Mortem Record

Predictions made before the work they belong to. The prediction fields are not rewritten afterwards; what happened goes into Resolution and into the calibration table.

## Restyling the action, stance, pet and vehicle buttons (subject 06), 2026-12-23

**Failed future:** the restyled bars look right at the desk and in the tests, and in play the game's frame comes back round some buttons, or an action is blocked in combat with HaploBox named.

**Verdict:** PROCEED WITH GUARDRAILS. The approach of 06 (keep the game's secure templates, change only what is drawn) is sound; the four guardrails travel with 06.2 to 06.6.

**Assumptions that could betray us**
- Changing a texture or a text of a protected button in combat is allowed, and of the button's own methods only the protected ones are refused. We rely on it today: in combat the icon's tint is set (paintTint), the check through the button's SetChecked (paintChecked) and the cooldown through its own frame (paintCooldown). If a region method were refused too, PM-2 would show at once in 06.3.
- The game calls its art update on our buttons only when they load. Edit Mode calls it for the buttons of its own bars (Blizzard_EditMode, EditModeSystemTemplates.lua, UpdateSystemSettingHideBarArt), and ours are on none. A client update can change that; PM-1's guardrail does not depend on it.

## Prediction register

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | The game's surround comes back on restyled buttons: the frame round the icon, the slot background, or the checked look at the game's strength | The game's own code sets that art again. Its art update sets the normal and pressed art anew and shows the slot background; the pet buttons' state update, which HaploBox calls on every pet paint, sets the checked texture's strength to 0.5 or 1 | `[evidence: Blizzard_ActionBar/Mainline/ActionButtonOverrides.lua, UpdateButtonArt; Shared/PetActionBar.lua, UpdateButtonState; ActionBars.lua, paintPet]` | Silent in the tests (tests/stubs.lua has neither the art regions nor the art update); in production, by eye | Take the art away so that a new art name or a Show does not bring it back (the region made see-through, not hidden; no method of the button replaced). The pet's checked look does not rest on the checked texture's strength. The pet's autocast overlay and attack flash, which the same state update drives, are kept as they are: they still show and go through active, inactive and autocast changes, whatever 06.5 adds later. The test double gets the art regions and replays the game's art update and the pet's state update; the tests assert the surround is still gone after each, and the pet's overlay and flash still follow the state | Pending | 06.2, 06.4 |
| PM-2 | High | A blocked action or taint in combat, with HaploBox named, after the restyle | The style is applied through a method of the protected button itself (size, level, hit rectangle, a child frame anchored to it) at a moment that can fall in combat (a look or profile change, a bar switched on), or a field is written on the button that the game's secure code reads (the template reads `bar` so) | `[evidence: ActionBars.lua, makeButton's note on the field name; apply waits for the end of combat]` `[inference]` for the rest | Before production: the owner's checks in combat with the Error catcher on (06.3, 06.6); before merge where the test double's combat lock sees the call | The rule is for the calls the restyle adds; the calls of today stay (the check through SetChecked, the cooldown through its own frame, the exit's Show, Enable and Disable), since the game allows them in combat and the tests cover them. A new call on the button as a frame is made where places and sizes are set today, which waits for the end of combat. A new state look touches regions only (textures and texts). No new field on a button under a name the game's templates use. A test paints every state with the combat lock on and expects no refused call and no call the restyle added on the button itself | Pending | 06.2, 06.3, 06.4, 06.6 |
| PM-3 | Medium | A button shows the state of the action it held before: after a page change in combat, the edge or tint of the old action stays on the new one | In combat the game may hide usable, in range and active; the paint then leaves the look as it was. Today only the icon's tint can be stale; with a state shown on the edge too, it is seen sooner | `[evidence: ActionBars.lua, paintTint and paintChecked return early on hidden values; paintAction's empty branch does not reset the tint]` | Before merge if 06.2's test covers it; otherwise in production | One function owns each state's look. A test changes a button's slot while the values are hidden and expects nothing of the old action's state on it; the same for a slot that becomes empty and is filled again | Pending | 06.2, 06.4 |
| PM-4 | Medium | Keys, clicks, places or sizes change with the look: a row shifts, the click area grows or shrinks, something over the button takes the mouse | An edge drawn outside the button's bounds, a changed scale or inset, or a new frame above the button that takes the mouse | `[inference]` from layoutBar (a button is scaled from the art size and placed by its corner) and from the game's frame reaching past the button today | Before merge | The edge is drawn inside the button's bounds; scale, points, hit rectangle, registered clicks and attributes are untouched, and so are the two cooldown geometries (3 inside the icon on an action button; 1.7 and 1 on a small one). The tests compare them, the bound keys and the paging before and after the restyle (06.4 names this) | Pending | 06.2, 06.4 |

## Captain Hindsight calibration

| PM ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Hindsight note / evidence |
|---|---|---|---|---|---|---|

## Misses

| ID | What happened | Why it was missed | Future lesson |
|---|---|---|---|
