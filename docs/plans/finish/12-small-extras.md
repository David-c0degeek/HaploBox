# 12 - Small Extras: Threat Percent, Sample Raid

Selected by the owner on 2026-12-23 (D009). Each has a switch and is off by default in code.

## Goal
The target frame can show the player's threat on the target as a percent, and unlock mode can show sample raid tiles so raid frames are placed and judged without a raid.

## Integration analysis
- **Existing, threat:** Party.lua colours team rows by threat status (592-600); Meters.lua has a threat meter on the client's own threat data and an aggro warning; UnitFrames.lua builds the target frame from UnitKit. Threat values can be secret in combat on this client.
- **Existing, samples:** unlock mode shows previews of frames that are off (Unlock.lua preview); CastBars.lua has an unlock-mode sample; the raid frames sit on a secure group header whose children are made before combat (Party.lua:1158-1178).
- **Preserve:** the header and its real children are never fed fake units; nothing of a sample survives unlock mode; secret guards on every threat read.
- **Reuse, to verify when the subject starts:** Meters.lua reads scaled threat in a helper that is local to that file (122-127), so sharing it means exporting it under the code rules or reading the client the same way; whether the client offers a formatter that shows a hidden percent is not established and is checked on the Forever source first. If a hidden value cannot be shown safely, the text hides while it is hidden. HB.Style.Text; the unlock preview hook for the samples; the raid tile's own paint functions with sample data, so a sample looks exactly like a tile.
- **Integration point:** the percent is a text on the target frame owned by UnitFrames.lua with a setting beside the frame's other texts. The samples are plain, non-secure frames shown by Party.lua while unlock mode is open and the player is in no raid.
- **Out of scope:** a choice of sample size (10, 20 or 40) was not selected; it is an idea only and is not built.
- **Risk:** a sample that reuses secure tiles would break in combat; hence plain frames. Unlock mode already closes on combat.

## Boxes
- [x] **12.1** (agent) Threat percent on the target frame: shown while the target is hostile and in combat with the player; a hidden value is never compared or computed with; it is shown only by a client call verified to accept it, else the text hides. A switch. Tests: readable value, hidden value, no target, switch off registers nothing.
- [ ] **12.2** (agent) Sample raid tiles in unlock mode: one representative set of tiles with mixed classes, roles, a dead and an offline one, painted by the real tile code; gone when unlock mode closes or combat starts. Tests: nothing left after close; never shown while in a raid; no secure frame created.
- [ ] **12.3** (product-owner) Look at both: the percent in a fight on Main; the sample raid at Main and on a follower while placing the raid frames.
- [ ] **12.4** (agent) Fix what 12.3 finds.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 12.1. Read first: UnitDetailedThreatSituation may return nothing and its values can be hidden (UnitDocumentation.lua:1086-1105); FontString:SetFormattedText accepts hidden values from addon code (SimpleFontStringAPIDocumentation.lua:539-542), so it is the call that shows one. Built: setting "Target: your threat as a percent" (ufThreat, off by default), a text in the middle of the target frame's power bar, "T 73%": the scaled percent, as the threat meter shows it. One path for a readable and a hidden value: the value goes to the formatter untouched; no answer, a failed read, an answer that is no number or a refused format empties the text. The two threat events are registered the first time the text is wanted, never in a session where the switch stays off; switched off later, nothing is read. Meters.lua's local threat helper was not shared: it serves the meter's list (three values and a flag), here one value goes straight to the format. Tests (three, failed first): readable, 0%, off the list, no target; a hidden value handed over untouched, a refusal and a failed read leave no stale text; off registers and reads nothing, on later registers once, off again stops the reads. The two events are pinned (tests/blizzard). Full run: lint 0 warnings, 2375 of 2375. On this PC the switch is the owner's to set (manual action 12.3 says where).
