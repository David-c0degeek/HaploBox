# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: what the team frame code holds that a unit frame kit would share; the Forever APIs and Blizzard UI source for unit frames, cast bars, auras, class resources, raid group headers, secure action buttons, action bar paging, stance and pet bars, hiding Blizzard's frames and bars without taint, key bindings and macros; what Myslot exports and imports. Compare EllesmereUI's unit frames, action bars, raid frames, resource bars and aura kit (ideas only) and Myslot (Apache-2.0). Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, family index files); record each reference addon's licence and what may be read.
- [x] **00.2** (agent) Prior-art map: where each subject belongs; what Party.lua, Indicators.lua, Auras.lua, Dispels.lua, ClickCast.lua, Pets.lua and Heals.lua draw per row today, and which of it a unit frame kit shares (01); the existing aura reading and secret handling (04); click-casting targets (02, 06); profile and layout plumbing a bar layout reuses (07); ProfileShare's send, popup and undo (08).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [x] **00.4** (agent) Verify on the forever UI source each API and template the subjects rely on: SecureUnitButtonTemplate, unit events, UnitHealth/UnitPower secret behaviour, cast info, C_UnitAuras, class power types on Forever's classes, SecureGroupHeaderTemplate for raid, SecureActionButtonTemplate and ActionBarButtonTemplate, action paging (actionpage, bonus bars, stance, possess, vehicle if any), pet action bar, the binding names of Blizzard's bars (ACTIONBUTTON1.., MULTIACTIONBAR..), SetOverrideBindingClick, macro APIs (CreateMacro, EditMacro, limits), PickupAction/PlaceAction and their combat limits; how Blizzard's player, target, focus, cast bar and action bars can be hidden safely; mark each verified (source file:line) or unverified with the in-game check that settles it.
- [x] **00.5** (agent) Compare EllesmereUI unit frames, action bars, raid frames, resource bars and aura kit (ideas only) and Myslot's export, import, backup and clear flows; record the approach per subject.
- [x] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject; set up only approved tooling.
- [x] **00.7** (agent) Test harness gaps: stubs the subjects need (unit frames, auras, action slots, bindings, macros) and how secret traps extend to them.
- [x] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes, Integration analysis seeds); doc surfaces to touch; confirm which subjects run a pre-mortem (at least 01, 06, 07, 08); readiness summary.

## Findings
Full notes with file:line evidence in `research.md`.
- **Baseline (00.3):** lint 0 warnings, 949/949 at 231ce7b.
- **Prior art (00.2):** the team rows hold every kit part (bars, secret-safe painting, range, secure header, row hooks); no shared bar builder across files; click-casting has no public way in for new frames; no action bar, binding or slot code yet.
- **APIs (00.4):** camelot is mainline-family: `MainActionBar`, `PlayerCastingBarFrame`, Edit Mode on every Blizzard frame and bar (overridden Hide/SetShown; reparent to a hidden frame instead). SecureAuraHeaderTemplate is classic only. Cast times are secret in combat; whether addon code may feed `UnitCastingDuration`/`UnitChannelDuration` into `SetTimerDuration` is unverified (probe 03.0). Combo points on the target; no Blizzard druid-mana bar in forms. Use C_ActionBar, C_Spell.PickupSpell, C_Item.PickupItem (old globals are deprecation wrappers or gone).
- **Comparison (00.5):** all written fresh; EllesmereUI ideas (per-unit event routing, reparent hiding, state-driver paging with `[form:N]`, override bindings on one owner frame); Myslot pitfalls (macro re-sorting, unknown spells, one SaveBindings, backup first, no combat check mid-import).
- **Capabilities (00.6):** LibActionButton and oUF rejected (no embedded libraries; licences not confirmed); nothing set up.
- **Tests (00.7):** stub list for bindings, action slots, C_ActionBar, cursor, macros, cast durations, combo points and the Blizzard frames to hide.
- **Baked in (00.8):** D002 (owner deferral of R006), D004-D006; boxes updated in 01, 03, 04, 05, 07, 08; pre-mortems before 01, 06, 07 and 08.

## Readiness summary
Baseline green (949/949, lint clean). Nothing adopted. Command: `python tests/run.py`. No blockers: R006 deferred by the owner (D002). Open facts settled in game: the owner's classes for 05.3, taint checks in 02.4, 06.4 and 07.3/07.5.

## Hindsight checkpoint
- [x] Sweep: n/a (research only, no code changed)
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Captain Hindsight, 2026-12-05:
- Keep: file:line evidence from the forever source for every API a subject leans on; licences settled before design; the owner's R006 deferral recorded before any implementation subject.
- Fix before closing: none. Two plan assumptions were wrong and are corrected in the boxes: right-click buff cancel cannot use SecureAuraHeaderTemplate on camelot (D005), and Blizzard's frames cannot be hidden with Hide (D004).
- Record: lesson below (camelot loads mainline-family UI files: check each template's TOC load condition before planning on it).
- Risk: the in-combat cast duration path and the buff-cancel mechanism are unverified until 03.0 and 04.3; taint from hiding Edit Mode systems is only proven in game (02.4, 06.4, 07.3, 07.5); stance buttons are not action buttons, settled in 07.0; classes in the owner's team decide 05's scope.
- Verdict: CLOSE (after the navigator's AGREE).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · plan skeleton · Codex AGREE · 56c6e69 pushed
- 2026-12-05 · slice 2 · 00.1-00.8 research.md, findings baked into the plan · tests 949/949 · checkpoint pending review
