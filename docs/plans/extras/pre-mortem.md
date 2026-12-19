# Pre-Mortem Record

> Plan-scoped bridge between the pre-mortem of subject 02 (buff watch, 2026-12-18), its implementation and the Captain Hindsight review.
> **History rule.** Prediction fields describe what was believed before implementation; hindsight appends calibration alongside them.

## Pre-mortem (2026-12-18)

**Failed future.** Two weeks after the watch shipped the owner switches it off: a click on a red icon in a dungeon either did nothing with a "blocked action" message, or a buff went to the wrong member after someone left the group mid-fight; and the rows showed members in red for buffs they had (a higher rank, the group version, out of sight), so the red stopped meaning anything.

### PM-1 — High — secure icons that the window rearranges

**Failure** — The watch moves an icon from "missing" (left) to "present" (right) as buffs land. If the clickable icon is a secure button, that move (SetPoint, Show, Hide) in combat is blocked (ADDON_ACTION_BLOCKED), or the layout freezes in a state where a red icon sits over a button set for another buff or member; after a roster change in combat a button bound to a unit token (party2) casts on whoever is party2 now.
**Cause** — D006 wants a layout that reorders by state, and D009 wants the icons clickable; secure attributes and positions change only out of combat, and the rows today follow the roster by unit token.
**Basis** — [evidence: Supplies.lua:603-624 disarms its secure buttons with a combat state driver; Dispels.lua:426-470 makes every secure button out of combat through a group header so the game re-assigns units; Auras.lua overview lines are rebuilt each refresh (refreshAuraOverviews, 1 s ticker)] [inference: the watch's redraw would touch secure frames in combat].
**Detection** — Before production at best (in-game only; the test stubs do not enforce combat lockdown on secure frames), otherwise In production.
**Mitigation** — Keep drawing and clicking apart: icons are plain textures that may move at any time; the click targets are a fixed set of secure buttons laid out, given their spell and unit, and shown only out of combat, and disarmed (type and spell cleared, hidden) by a combat state driver on entering combat, so nothing secure changes or casts in combat and a roster change in combat cannot retarget a click. Out of combat a roster or list change re-places them.

### PM-2 — High — red for buffs that are there or cannot be seen

**Failure** — Members show a buff as missing when they have another rank, the group version (Arcane Brilliance for Arcane Intellect), another member's blessing, an exclusive family member (Ice Armor for Frost Armor), or when their auras cannot be read at all (too far away, offline, secret in combat, the 40-aura bound reached). The caster recasts for nothing, and the owner stops trusting the red.
**Cause** — Today's reader keeps name, icon and times but no spell ID, and treats an existing, connected unit as readable; matching is by name.
**Basis** — [evidence: Auras.lua readAuras keeps name, icon, duration, expires, source, dispel only; observable() checks UnitExists and UnitIsConnected only; buffsOf returns the list with complete=false at the bound] [inference: an empty list from a member out of sight reads as "nothing on"].
**Detection** — Silent: a wrong red looks like a right one.
**Mitigation** — Three states per icon: present, missing, unknown; only missing is red, and unknown (no read, secret, out of sight, list incomplete without the buff) is grey. A family counts any of its spell IDs (every rank, the group version, exclusive members; any blessing, D010). Tests per family, and for each unknown cause.

## Assumptions that could betray us

- A party member's auras can be read at any distance → if not, distant members show grey (PM-2 keeps this safe) → the in-game check 02.9 reports it.
- The aura container honours includeSpellIDs on party units on Forever → if not, 02.6 uses the dimmed last list (D008) → the probe 02.1/02.2 settles it before 02.6 starts.

## Plan guardrails

- [PM-1] 02.7: icons are plain textures; secure click buttons are a fixed set, set and shown only out of combat, disarmed by a combat state driver; a test that no secure attribute, point or visibility changes in combat (roster and aura changes included), and 02.9 checks for blocked actions.
- [PM-2] 02.3 and 02.4: aura reads keep the spell ID (secret-safe), families by spell ID, three icon states with unknown never red; tests for rank, group version, exclusive family, blessing, out of sight, secret and incomplete lists.

**Verdict:** PROCEED WITH GUARDRAILS.

## Prediction register

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Click icons that the watch rearranges are blocked in combat, freeze on the wrong buff, or cast on another member after a roster change in combat | D006 wants a layout that reorders by state, and D009 wants the icons clickable; secure attributes and positions change only out of combat, and the rows today follow the roster by unit token | `[evidence: Supplies.lua:603-624; Dispels.lua:426-470; Auras.lua refreshAuraOverviews]` `[inference]` | Before production | Plain-texture icons; a fixed set of secure click buttons set and shown only out of combat, disarmed by a combat state driver; test that nothing secure changes in combat; 02.9 blocked-action check | Mitigated: plain icons, secure buttons apart from the window, set only out of combat, cleared by the combat state driver and on roster changes; tests and mutations (02.7). In-game check 02.9 open | 02.7, 02.9 |
| PM-2 | High | Red for buffs the member has (rank, group version, exclusive family, another's blessing) or that cannot be read (distance, offline, secret, bound) | Today's reader keeps no spell ID and treats an existing connected unit as readable; matching is by name | `[evidence: Auras.lua readAuras, observable, buffsOf]` `[inference]` | Silent | Spell-ID families; three states, unknown never red; tests per family and per unknown cause | Mitigated: spell-ID families, three states, unknown never red, tests per family and per unknown cause (02.3, 02.4) | 02.3, 02.4 |

## Captain Hindsight calibration

| PM ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Hindsight note / evidence |
|---|---|---|---|---|---|---|

## Misses

| ID | Failure | Observed impact | Actual detection | Why Pre-Mortem missed it | Future lesson | Evidence / refs |
|---|---|---|---|---|---|---|
