# 04 — Unlock mode

## Goal
One unlock mode for every HaploBox element (concept "UI - unlocked.webp"): show movers, drag, snap to grid and to other elements, nudge, reset; positions saved per element in the active profile. Modules register their elements with save/load/reset callbacks. Blocked in combat.

## Integration analysis
TBD before 04.1. Starting points: ellesmereui/core.md (RegisterUnlockElements with save/load/clear/apply, banner HUD, grid, snapping, anchors); HaploBox's current lock/move/resize in Party.lua (:766 handle, lock and resize; :957 layout out of combat), Lead button Shift-drag, teamLocked option. Compare with Blizzard Edit Mode, Bagnon frame moving and other installed movers per §6.20.

## Boxes
- [ ] **04.1** (agent) Integration analysis and the element registration contract; decide Blizzard Edit Mode integration (LibEditMode or own code, Forever Edit Mode in the forever UI source) vs an own unlock mode (D009).
- [ ] **04.2** (agent) Unlock mode with movers, grid, snapping, nudge and reset, styled with the kit; HaploBox frames anchor only to UIParent or HaploBox frames (S-2); combat-safe (refuses in combat, finishes on PLAYER_REGEN_ENABLED); tests.
- [ ] **04.3** (agent) Team frame, lead button and other existing movable HaploBox frames registered; their old move code removed without behaviour loss; tests.
- [ ] **04.4** (agent) README unlock mode section; /hb unlock and a key binding.
- [ ] **04.5** (product-owner) In game: move, snap and reset every element; positions survive /reload.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
