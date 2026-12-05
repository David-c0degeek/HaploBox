# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: what the team frame code holds that a unit frame kit would share; the Forever APIs and Blizzard UI source for unit frames, cast bars, auras, class resources, raid group headers, secure action buttons, action bar paging, stance and pet bars, hiding Blizzard's frames and bars without taint, key bindings and macros; what Myslot exports and imports. Compare EllesmereUI's unit frames, action bars, raid frames, resource bars and aura kit (ideas only) and Myslot (Apache-2.0). Turn findings into rules, gates and boxes.

## Boxes
- [ ] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, family index files); record each reference addon's licence and what may be read.
- [ ] **00.2** (agent) Prior-art map: where each subject belongs; what Party.lua, Indicators.lua, Auras.lua, Dispels.lua, ClickCast.lua, Pets.lua and Heals.lua draw per row today, and which of it a unit frame kit shares (01); the existing aura reading and secret handling (04); click-casting targets (02, 06); profile and layout plumbing a bar layout reuses (07); ProfileShare's send, popup and undo (08).
- [ ] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [ ] **00.4** (agent) Verify on the forever UI source each API and template the subjects rely on: SecureUnitButtonTemplate, unit events, UnitHealth/UnitPower secret behaviour, cast info, C_UnitAuras, class power types on Forever's classes, SecureGroupHeaderTemplate for raid, SecureActionButtonTemplate and ActionBarButtonTemplate, action paging (actionpage, bonus bars, stance, possess, vehicle if any), pet action bar, the binding names of Blizzard's bars (ACTIONBUTTON1.., MULTIACTIONBAR..), SetOverrideBindingClick, macro APIs (CreateMacro, EditMacro, limits), PickupAction/PlaceAction and their combat limits; how Blizzard's player, target, focus, cast bar and action bars can be hidden safely; mark each verified (source file:line) or unverified with the in-game check that settles it.
- [ ] **00.5** (agent) Compare EllesmereUI unit frames, action bars, raid frames, resource bars and aura kit (ideas only) and Myslot's export, import, backup and clear flows; record the approach per subject.
- [ ] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject; set up only approved tooling.
- [ ] **00.7** (agent) Test harness gaps: stubs the subjects need (unit frames, auras, action slots, bindings, macros) and how secret traps extend to them.
- [ ] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes, Integration analysis seeds); doc surfaces to touch; confirm which subjects run a pre-mortem (at least 01, 06, 07, 08); readiness summary.

## Findings
Full notes with file:line evidence in `research.md`.

## Readiness summary
TBD

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
