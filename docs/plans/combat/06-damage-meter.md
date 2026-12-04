# 06 - Meters: Damage, Healing, Threat

## Goal
Compact meter windows on the main window (D005, D007): damage and healing from C_DamageMeter, threat from the threat API. A window switches between damage, healing and threat, or the player opens one window per kind (one, two or all three). Deaths shown with damage. Placed in unlock mode; switchable.

## Integration analysis
- Existing code: Death.lua (deaths and release/rezz controls), Party.lua (team rows, secret-safe health display with StatusBar and SetFormattedText), Unlock.lua (placing frames), Core module framework and team order. No meter or threat display exists.
- Compared: Details (installed; on Forever a layer over C_DamageMeter, all rights reserved, families/details.md), EllesmereUIDamageMeters and its ForeverThreat type (ideas only, ellesmereui index), TinyThreat (Details plugin, UnitDetailedThreatSituation), Blizzard's own Blizzard_DamageMeter (passes totals straight to StatusBar and text). Approach taken: a lean team meter directly on C_DamageMeter like EllesmereUI, threat from UnitDetailedThreatSituation like TinyThreat; no reset monkeypatching (Details does it; a taint and conflict risk).
- Client facts (api-research.md sections 3 and 6): session tables are SecretWhenInCombat (totals, names possibly secret; classFilename and isLocalPlayer never secret); display only in combat (StatusBar and SetFormattedText), no sorting or arithmetic until combat ends; DamageMeterType DamageDone 0, HealingDone 2, Deaths 9; session Overall 0, Current 1; UnitDetailedThreatSituation is SecretWhenUnitThreatValuesRestricted. Whether values show at all in combat on Forever, whether sources come sorted and whether threat is secret are unverified: the 06.1 probe settles them before the windows are built.
- Reused: Party.lua's secret-safe display pattern, Unlock.lua placement, Death.lua for deaths where C_DamageMeter Deaths falls short, team order for "team members first".
- New: a temporary probe (MeterProbe.lua, module "meterprobe", removed after 06.1); then Meters.lua for 06.2/06.3.
- Fit: switchable; display only; no actions.
- Risks: PM-15..PM-17 in pre-mortem.md (added before 06.2 from the probe's findings).
- After the probe: Death.lua is not used for deaths (C_DamageMeter Deaths is enough); "team members first" became the game's own order, since in combat rows cannot be sorted in Lua; visibility is the main game window only (Profiles.IsMainWindow), not the leader.

## Boxes
- [x] **06.1** (product-owner) Before the windows are built: run a read-only probe command (added by the agent, removed after) in combat and report whether threat per team member and C_DamageMeter damage and healing show values.
- [x] **06.2** (agent) Meter window: damage and healing from C_DamageMeter (secret-safe display), team members first, current and overall fight, deaths; one or more windows each with its kind; main window only; tests including cold load.
- [x] **06.3** (agent) Threat kind: threat per team member on the current target, with a warning when a follower pulls aggro from the tank; tests.
- [x] **06.4** (product-owner) In game: the owner uses one, two and three windows in a dungeon.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-04)
- **Keep:** secrets only reach StatusBar values and SetFormattedText, rows in the client's order in combat, secret traps in the tests that fail on any Lua compare, sum or join; one shared combat ticker for the windows and the aggro warning; unlock mode resizes each window and keeps it on the screen; windows dock into units.
- **Fix before closing:** none. Tests 736/736 at 39e52c0.
- **Record:** after 06.4 the owner asked for resizing, undo and docking, and found that a switched-off window could not be placed in unlock mode (CH-MISS-1); all fixed in 39e52c0 (736/736 tests) and confirmed in game after that commit: the owner's "all works" (2026-12-04) answered a checklist naming undo (button and Ctrl+Z), placing meter 3 while switched off, docking, unit drag and resize, Unlink, and no docking with Snap off. PM-15 to PM-17 calibrated. Lesson added.
- **Risk:** the aggro warning itself was not named in the owner's checks (PM-16 Inconclusive).
- **Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-03 · slice 1 · 06.1 (agent part) · integration analysis; MeterProbe.lua (module meterprobe, temporary): /hb meterprobe frame and print with damage, healing and deaths sessions and threat for player and party, unavailable, empty, no session, cannot-inspect, display error and secret told apart, no secret in chat; README row. Tests 539/539 (4 new).
- 2026-12-03 · slice 2 · 06.1 (agent part) · review round 1: plain values reach the frame as words (secrets unchanged), each meter read on its own so a throwing field ends only its lines, a secret threat status shows as secret, not as nothing; tests read the frame text. Tests 541/541.
- 2026-12-03 · slice 3 · 06.1 (agent part) · review round 2: no truth test on a value before handing it to the frame (a secret false reaches the sink unchanged; chat still says secret); sink-capture test. Tests 542/542.
- 2026-12-03 · slice 4 · 06.1 · owner's probe in combat (Combat restriction 2, Encounter 0, Map 0, Chat 0): IsDamageMeterAvailable true; current-session damage and healing sources readable as a table with a plain count (4 and 1) and plain class; name, total and per-second secret but shown through SetFormattedText; sources came sorted by total (702, 193, 168, 157); deaths empty; UnitDetailedThreatSituation on the player and party3 vs target gave plain values (tanking true status 3 100% value 340; false 0 0.77% value 6). Out of combat the same values are plain. Consequences for 06.2/06.3: draw rows in the client's order in combat, no Lua sort or arithmetic then; threat can be compared in Lua (pull warning feasible).
- 2026-12-03 · slice 5 · 06.2, 06.3 · Meters.lua (module meters): 0-3 windows in the main game window only, each damage, healing, deaths or threat, this fight or all fights (title click and settings), rows in the game's order, plain values shortened out of combat, secrets only to StatusBar and SetFormattedText; damage window footer names who died; threat on the team tank's target, sorted only when plain; leader aggro warning (sound aggroPulled) on a shared combat ticker that also runs with no window; unlock placement; probe removed. Tests 565/565 (17 new, incl. secret traps that fail on any Lua compare, sum or join).
- 2026-12-03 · slice 6 · 06.2, 06.3 · review round 1: a title click goes through the same refresh as a setting (paint and the combat ticker), the ticker keeps one chain and also starts on roster and team changes in a fight; unlock preview only in the main game window; no truth test or nil compare on a possibly secret value (threat reader checks secrecy first; bar values through a secret-safe default); tests capture what reaches the text sinks, hidden threat order, the real title click, a tank set mid-fight, unlock both ways. Tests 570/570.
- 2026-12-03 · slice 7 · 06.2, 06.3 · review round 2: threat repaints on PLAYER_TARGET_CHANGED and UNIT_TARGET (player, party), so cleared targets clear the view also out of combat; an older ticker chain returns at once and never clears the current one's flag. Tests 573/573.
- 2026-12-03 · owner check · 06.4 · owner played a dungeon: "all seems good"; box ticked.
- 2026-12-04 · owner feedback · 06 · meter windows resize in unlock mode, undo, docking into units, every window placed in unlock mode (also switched off); owner: all works. Captain Hindsight CLOSE.
