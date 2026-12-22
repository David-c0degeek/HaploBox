# 01 - One Unit Frame Kit From The Team Frame

## Goal
The parts the team frame draws for each member (secure unit button, health and power bars with secret-safe painting, name, level and status text, click-casting registration, range fade, row hooks for indicators, auras, dispels and pets) become one kit that the team frame, the new unit frames (02) and raid (06) build on. Structure only: the team frame behaves as before.

## Integration analysis
- Existing code: Party.lua builds every team row and pet tile itself (bars, painting, secure button set-up, ClickCastFrames listing); ClickCast finds frames through HB.AllPartyRows/HB.AllPetTiles and RowHooks.create/petCreate. No shared bar builder across files.
- Behaviour to keep: rows, pet tiles, painting in and out of combat, click-casting on every row and tile, Clique hand-over, row hooks for Indicators, Auras, Dispels, Pets and Lead.
- Reused and moved: Party's solid, bar, safe, the health/power/range painting and giveToClickCasters move into UnitKit.lua (HB.Kit); Party keeps its stale-row and pet-owner logic and calls the kit.
- Integration point: HB.Kit.UnitButton is the one place a secure unit button is set up; ClickCast reads HB.Kit.Buttons() and one HB.Kit.Created hook, so any later unit frame gets click-casting with no ClickCast change. HB.AllPartyRows stays (Dispels); HB.AllPetTiles and RowHooks.petCreate lose their only caller and go.
- Not moved (no second user yet): header pre-create, sizes, aggro, colours, the row hook API.
- Vision fit: one kit for every unit frame (P001 own code; §6.17 reuse).

## Boxes
- [x] **01.0** (agent) Pre-mortem (pre-mortem skill) on moving the row code; PM-* records into pre-mortem.md.
- [x] **01.1** (agent) Tests pin the team frame rows (secure attributes, painting, secret traps, row hooks, click-casting) before the move.
- [x] **01.2** (agent) The kit in its own file (bars, text, secret-safe health/power/range painting, per-unit event routing, header pre-create), the team frame built on it; click-casting gets one public way for kit frames to join (today ClickCast reads only party rows and pet tiles); the pinned tests pass unchanged; code-rules row.
- [x] **01.3** (product-owner) In a group in game: team frame, click-casting, decurse colours, pet bars and indicators behave as before. Owner 2026-12-06: all works.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

## Captain Hindsight (2026-12-06)
**Keep:** one kit (UnitKit.lua, HB.Kit) for the team frame, pet tiles and unit frames; ClickCast reaching every kit frame through HB.Kit.Created, filled only in OnEnable; painter tests for each path (plain, secret, deficit, offline, dead, no unit, range).
**Fix before closing:** none. Sweep: lint 0 warnings; every HB./Kit. export in the touched files has a shipped caller or is an HB.Test seam (HB.ApplyPartyPosition is called by name from Profiles.lua:230).
**Record:** PM-1..3 calibrated in pre-mortem.md (all Prevented Prediction: owner 01.3 "all works").
**Risk:** none beyond the gate's play check (G.1).
**Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 01.0-01.2 · pre-mortem (PM-1..3); UnitKit.lua (HB.Kit), Party rows and pet tiles through Kit.UnitButton and the kit painters, ClickCast on HB.Kit.Buttons/Created; tests/test_unit_kit.lua (click keys on header rows, direct rows, pet tiles and a later kit button; painters plain, secret, deficit, offline, dead, no unit; range; failing hook), cold-load counts HB.Kit.Created · python tests/run.py lint 0, 957/957; mutation (old frames() without the kit hook) fails 4 tests · docs: code-rules row; README n/a (no visible change) · checkpoint pending review
- 2026-12-06, 01.3: owner checked in game: all works.
- 2026-12-06, close-out: touched-files sweep (no dead export, lint 0 warnings), Captain Hindsight CLOSE; python tests/run.py 1120/1120 at 558944d (no code changed since).
