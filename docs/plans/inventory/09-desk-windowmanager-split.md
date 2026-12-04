# 09 - WindowManager Split

## Goal
WindowManager is split along its seams into classes that own their state: SwapScheduler, HoverFocus and ClientRestart, with the whole self-test (the swaps, hover, live-tracking and restart groups included) as the guard (R4). Behaviour unchanged.

## Integration analysis
Recorded before the first box:
- Audit R4: UI-thread-only seams; implementation.md lock table and thread rules must stay true.
- First take was partial-class files (no runtime change), because the desktop groups had failed on this desktop. With Desk closed they pass (296 checks), and the owner asked for the real restructure ("make sure the end result is up to snuff"), so the parts became classes.
- Kept in WindowManager: accounts, discovery and the process cache, layout and rollback, drift observation, own slots, assign/forget, the published InputState, and the seams two parts share (ReadBounds, MouseInputHeld). The swap path of the layout is MoveForSwap(main, swapId), which returns its moves; the shared recordedMoves and issuingSwapId fields are gone.
- Each part reaches the others only through the manager (manager.Swaps, manager.Hover, manager.Restart); no forwarding members, so callers and tests use the parts directly.
- Pre-mortem PM-4 to PM-6 in pre-mortem.md.

## Boxes
- [x] **09.1** (agent) Pre-mortem run; extraction done; implementation.md updated; desk/test.ps1 green.
- [ ] **09.2** (product-owner) Live swaps and a client restart behave as before.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 09.1 · pre-mortem PM-4..6; SwapScheduler, HoverFocus and ClientRestart extracted from WindowManager (494 lines left), MoveForSwap returns the swap's moves; callers and tests on manager.Swaps/Hover/Restart; implementation.md parts, thread rules and lock table; a new activation check that every swap cancellation drops queued activations. Verified: format both projects, Release build 0 warnings; full self-test with Desk closed 297/297 (296 before the change, identical check list; +1 new); build.ps1 and smoke-test.ps1 pass.
