# 02 - Main window detection

## Goal
The addon knows reliably whether its own game window is the main window, so the leader profile (and later the follower UI) follows the window and not the monitor. Closes roadmap backlog R004.

## Integration analysis

TBD before 02.1: today Profiles.lua compares GetPhysicalScreenSize to a threshold; what the Forever client reports for a small windowed or borderless client (00.5 evidence plus an in-game probe); events when Desk resizes a client; how Desk swaps (resize in place) interact with profile switches (out of combat only).

## Boxes
- [ ] **02.1** (product-owner) Probe in game: in a follower window and in the main window, run the probe command (00.5 writes it) and report what each prints; also after a Desk swap.
- [ ] **02.2** (agent) Detection uses what 02.1 showed works; it reacts to the resize a Desk swap makes (switch after combat when needed) and shows the reason under /hb profile; tests cover main, follower, swap in and out, combat.
- [ ] **02.3** (agent) Settings show the detected state ("This window: main / follower") so the owner can see it without reading tiny text; docs updated.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
