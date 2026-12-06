# 03 - Cast Bars

## Goal
Cast and channel bars for the player, target and focus in the HaploBox look, placed in unlock mode; Blizzard's player cast bar hidden while on.

## Integration analysis
- Existing: Indicators.lua drew the team rows' slim cast bar with its own reading (UnitCastingInfo/UnitChannelInfo, secret timing shows nothing) and a GetTime OnUpdate; UnitKit.lua holds the shared frame parts and K.HideBlizzard (D004); UnitFrames.lua shows the per-frame switch, unlock element and preview pattern.
- Preserve: the row bar's behaviour (fill, drain, stop, stale rows drop it, secret timing shows nothing) and its tests.
- Reuse: one driver in the kit (K.ShowCast/K.StopCast) for the rows and the new bars; K.Bar for the bar; K.HideBlizzard for the game's bars; HB.Unlock.PlaceWindow and the layout corners; the Unit frames settings page.
- Do not duplicate: a second cast reader or tick.
- Integration point: a Cast bars part (CastBars.lua), separate from the unit frames as in Shadowed Unit Frames' and Quartz's split, since the bars do not need HaploBox's unit frames; its switches sit on the Unit frames page.
- Behaviour from Bartender4/SUF/Quartz: re-read on DELAYED and CHANNEL_UPDATE (pushback); an interrupt or failure of the shown cast (same cast id, the game's own test) flashes the game's INTERRUPTED/FAILED word; not-interruptible casts grey.
- Risks: the in-combat secret-duration path is unverified for the target and channels (03.0), so this unit ships only the readable path.

## Boxes
- [ ] **03.0** (product-owner) Probe in game (a temporary /hb probe, removed after): in combat, addon code reads `UnitCastingDuration` and `UnitChannelDuration` for the target and feeds `SetTimerDuration` on a status bar; report whether the bar runs or an error appears, for a cast and for a channel. Owner 2026-12-06: the player's own cast in combat reads (not secret) and the bar runs ("works in combat"); a target cast and a channel in combat are not sampled yet, so this stays open and CastProbe.lua stays.
- [ ] **03.1** (agent) One cast bar builder (cast, channel, interrupt, not-interruptible shield, spell name and time), shared with the row cast bar; when cast times are secret (combat), the bar runs from `UnitCastingDuration`/`UnitChannelDuration` with `SetTimerDuration` only if 03.0 proved it works from addon code; otherwise the existing fallback stays (show nothing it cannot read). No number it cannot read is shown. Open: the secret-duration path (after 03.0) and the not-interruptible shield, shown grey for now on readable casts.
- [x] **03.2** (agent) Player, target and focus cast bars; Blizzard's player cast bar (`PlayerCastingBarFrame`) hidden while on by `SetUnit(nil)` and D004; options and unlock placement. Done with D004's K.HideBlizzard alone: it unregisters every event of the bar (SetUnit(nil) unregisters only its cast events) and reparents it; the cast bars of the game's target and focus frames go the same way.
- [ ] **03.3** (product-owner) In game: casts, channels and interrupts show on all three bars; Blizzard's cast bar is gone while on.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-06, slice 1, 03.0 (partial) 03.1 (readable path) 03.2: owner probe: player cast in combat readable, SetTimerDuration ran; the probe bar ignores pushback (fed once). UnitKit.lua: K.ShowCast/K.StopCast (readable start and end only; a re-read on every unit event, so DELAYED and CHANNEL_UPDATE move the end; grey when not interruptible; flash bars show the game's INTERRUPTED/FAILED word for 1 s only for the cast they showed, by cast id, channels on an interrupt; secret timing shows nothing) and K.CastBar (icon, name, time). Indicators.lua's row bar moved onto the driver (its own reader and tick removed). CastBars.lua: Cast bars part (off by default), cbPlayer/cbTarget/cbFocus on the Unit frames page, unlock elements with preview, layout corners cbPlayerPos/cbTargetPos/cbFocusPos; PlayerCastingBarFrame and TargetFrame.spellbar/FocusFrame.spellbar hidden by K.HideBlizzard while their bar is on. Not done (03.1 stays open): the secret-duration path, waiting on the target and channel samples. tests/test_castbars.lua (15); row bar tests unchanged and green; mutations (no DELAYED re-read, any cast id flashes, no game bar hidden, a stop clears the flash) each fail the suite. python tests/run.py: 1138/1138, lint 0 warnings. Review round 1 (Codex #487): a target or focus change forgets the old unit's cast and flash (K.StopCast(bar, true)); a channel stop naming an interrupter (CHANNEL_STOP's fourth argument, secret-safe) flashes Interrupted, a plain stop hides; 03.2's hiding recorded as K.HideBlizzard alone; the shield noted open under 03.1; README settings path fixed. 2 tests added; mutations (no forgetting, no interrupter check) fail. 1140/1140, lint 0 warnings. Round 2 (#488): unlock mode's preview forgets the bar's last cast too, so a target change during it leaves nothing to flash after; code-rules signatures updated. 1 test; mutation fails. 1141/1141, lint 0 warnings.
- 2026-12-07, owner: "pushback works"; in combat the cast bars of an enemy or of the owner's toons show nothing (their timing is secret, as expected until the duration path, 03.0/03.1).
