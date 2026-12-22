# 02 - Main window detection

## Goal
The addon knows reliably whether its own game window is the main window, so the leader profile (and later the follower UI) follows the window and not the monitor. Closes roadmap backlog R004.

## Integration analysis

Found: Profiles.lua P.IsMainWindow compares GetPhysicalScreenSize width with mainWindowWidth (default 1600, choices 0/1280/1600/1920/2560) and re-checks on DISPLAY_SIZE_CHANGED; switches wait for the end of combat (P.Waiting, Core PLAYER_REGEN_ENABLED); Options shows "This game window: W x H pixels (main window / not the main window)" and the reason in "In use". Nothing new is needed beyond a test for a Desk swap; no parallel code.

## Boxes
- [x] **02.1** (product-owner) Probe in game: in a follower window and in the main window, run the probe command (00.5 writes it) and report what each prints; also after a Desk swap.
- [x] **02.2** (agent) Detection uses what 02.1 showed works; it reacts to the resize a Desk swap makes (switch after combat when needed) and shows the reason under /hb profile; tests cover main, follower, swap in and out, combat.
- [x] **02.3** (agent) Settings show the detected state ("This window: main / follower") so the owner can see it without reading tiny text; docs updated.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Captain Hindsight, 2026-12-02:
- Keep: the Foundation's detection (width threshold + DISPLAY_SIZE_CHANGED + switch after combat) holds; the owner's live evidence beats a numeric probe.
- Fix before closing: none.
- Record: roadmap R004 resolved; lesson below.
- Risk: the threshold is a width; a very wide companion slot (over 1600 px) would count as main, and the owner can change the width in settings.
- Verdict: CLOSE.

## Progress log
- 2026-12-02 · slice 1 · 02.1-02.3 · owner in game with Desk: chat shows "HaploBox profile Leader (main window)" when a toon is swapped into the main slot and "Healer (healer)" / "Damage (dps)" when it goes back, so GetPhysicalScreenSize reports the client window, not the monitor. Existing detection kept; new test "a window swap: growing to the main slot ... after combat if needed; shrinking switches back"; settings already show the window size and state. python tests/run.py 431/431.
