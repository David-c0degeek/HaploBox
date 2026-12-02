# 05 - Hazard Warnings

## Goal
A sound when the player stands in something harmful (GTFO), and the leader hears when a follower does. Built on Forever's aura sounds with HaploBox's own data.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Core sound playback (follow alerts); GTFO (ideas only, data built independently); C_UnitAuras.AddAuraSound and restriction state (00.5).

## Boxes
- [ ] **05.1** (agent) Hazard engine: registers the client's aura sounds per scope (zone, instance, encounter) and re-registers that set when restrictions lift; a hazard alert itself is never queued, so an alert that could not play is dropped, not played late. Sound settings and a test button; tests including cold load.
- [ ] **05.2** (agent) Hazard data for Forever dungeons and raids, built independently, with a report command to tune it.
- [ ] **05.3** (agent) The leader hears "follower X is in fire" from fresh team messages, sent only to accepted teammates in the group (the mixed-party rule); stale alerts are dropped when restrictions apply, the effect ends, or the zone or group changes; tests.
- [ ] **05.4** (product-owner) In game: warnings fire in a dungeon for the player (a sound registered out of combat plays in combat) and, where the client allows team messages, for the leader.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
