# 06 - Meters: Damage, Healing, Threat

## Goal
Compact meter windows on the main window (D005, D007): damage and healing from C_DamageMeter, threat from the threat API. A window switches between damage, healing and threat, or the player opens one window per kind (one, two or all three). Deaths shown with damage. Placed in unlock mode; switchable.

## Integration analysis
To fill before the first box: existing code, behaviour to keep, what is reused or extended, what must not be duplicated, the chosen integration point and why, fit with the roadmap rules, and risks. Compare every installed addon doing this feature (index: D:/repos/HaploBox-refs/index) and name the approach taken (§6.20).
Starting points: Death.lua (deaths), Party.lua; EllesmereUIDamageMeters and its ForeverThreat (ideas only); Details and Tiny Threat (ideas only); Blizzard's own damage meter.

## Boxes
- [ ] **06.1** (product-owner) Before the windows are built: run a read-only probe command (added by the agent, removed after) in combat and report whether threat per team member and C_DamageMeter damage and healing show values.
- [ ] **06.2** (agent) Meter window: damage and healing from C_DamageMeter (secret-safe display), team members first, current and overall fight, deaths; one or more windows each with its kind; main window only; tests including cold load.
- [ ] **06.3** (agent) Threat kind: threat per team member on the current target, with a warning when a follower pulls aggro from the tank; tests.
- [ ] **06.4** (product-owner) In game: the owner uses one, two and three windows in a dungeon.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
