# 04 - Enemy players and kill on sight

## Goal
Every Spy and Spy Guild KOS Sync part (D004): enemy players the toons see on nameplates, target, focus and mouseover in a nearby list, a last-hour list and an ignore list; a kill-on-sight list with alerts and sound, a KOS button on the target frame, a mark on nameplates and in tooltips; statistics (wins and losses); the KOS list shared between the team's toons and with the guild, guild members who run Spy Guild KOS Sync included.

## Integration analysis
- Existing code: Alerts.lua and Hazards.lua for alerts and sounds, team messages (HB.SendGroup and addon whispers), Tooltips.lua for tooltip lines, UnitFrames.lua for the KOS button on HaploBox's target frame (the game's target frame when that part is off); HaploBox has no nameplate code yet, so the nameplate mark is new code on the game's nameplates (NAME_PLATE_UNIT_ADDED), shared with 02.3's sparkles, not written twice; HB.Unlock.Window for the lists.
- Forever has no combat log for addons (S-5): sightings come from unit tokens and UNIT_SPELLCAST_SUCCEEDED; kills from PARTY_KILL. Unit fields may be secret in combat (S-1): read out of combat or skip.
- Guild sync (D004): only KOS entries go to the guild, rate limited, never team data; last writer wins with removals kept; Spy Guild KOS Sync's message format is read from the installed copy for talking to its users (a format, not code).
- Licence: Spy, Spy Guild KOS Sync state none; ideas only (§6.20).
- Pre-mortem: PM-9 to PM-17 in docs/plans/world/pre-mortem.md bind 04.1-04.6 (their Plan refs). Each box meets its guardrails and their harness tests before it is ticked.
- Every code box: the part is off by default and switched on on the owner's PC; switched off it registers nothing (tests/test_cold_load.lua); harness tests for the behaviour; README and docs/code-rules.md (shared helpers) updated in the same checkpoint.

## Boxes
- [x] **04.0** (agent) Pre-mortem (D007): PM risks of sending KOS data to the guild and of reading other addons' messages (privacy, throttling, a bad message, a list that grows without end), added to docs/plans/world/pre-mortem.md with Plan refs.
- [x] **04.1** (agent) Sightings: enemy players seen on nameplates, target, focus and mouseover (and by any team toon, relayed to the leader) in a nearby list and a last-hour list, with level, class and guild; an ignore list.
- [x] **04.2** (agent) Kill on sight: a KOS list (players and whole guilds) with an alert and sound on sight, a KOS button on the target frame, a mark on nameplates and a tooltip line.
- [ ] **04.3** (agent) Statistics: wins and losses per enemy from PARTY_KILL and the toon's own deaths, kept per toon and summed for the team.
- [ ] **04.4** (agent) Team sync: the KOS and ignore lists shared between the team's toons (last writer wins, removals kept).
- [ ] **04.5** (agent) Guild sync: the KOS list shared with the guild, HaploBox users and Spy Guild KOS Sync users alike, rate limited.
- [ ] **04.6** (product-owner) In game: lists, alerts, KOS button and sync with the team and a guild member; then uninstall Spy and Spy Guild KOS Sync (manual-actions.md).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-15, 1, 04.0: pre-mortem written before any code: PM-9 to PM-17 in pre-mortem.md. They cover team data reaching the guild, a bad or hostile message, throttling, lists without end, format drift, echoes and loops, secret unit fields, coexistence with Spy, and lists that stay different under the protocol's HELLO. Each has a guardrail, a harness test and Plan refs to 04.1-04.6. Evidence: the installed SpyGuildKOS.lua, read for its message format only (prefix, ops, protocol version, timers, tombstones, the Forever echo). The integration analysis now points at them. No code.
- 2026-12-16, 2, 04.1: new part EnemyPlayers.lua ("enemies", off by default; with Spy loaded it stays off, PM-16). Sightings from NAME_PLATE_UNIT_ADDED, target, focus, mouseover and UNIT_SPELLCAST_SUCCEEDED on those tokens; the shown plates, target and focus read again on PLAYER_REGEN_ENABLED and every 15 s, so a name secret in combat is read after it (PM-15: a secret name skips the sighting, a secret field stays unknown). In memory only: nearby 60 s, last hour 3600 s, at most 200 (PM-12); the ignore list saved for the account, at most 500, checked at load. A follower whispers each sighting to the leader (Ep, team, whisper only; again after 30 s) through HB.LeaderQueue, now shared with the error catcher's reports; the leader checks every field. Window /hb enemies with Nearby, Last hour and Ignored; right-click a row to ignore or stop ignoring. Tests: tests/test_enemies.lua (16).
- 2026-12-17, 3, 04.2: EnemyPlayers.lua: a kill-on-sight list saved for the account (enemyKos: name key -> name, "guild:" .. lower guild -> guild name; at most 500, checked at load as the ignore list, PM-12), one loader for both lists. A sighting of a listed player or a member of a listed guild (this toon's or a follower's relayed one) gives HB.LeaderAlert with the guild, zone and who saw it, and the new sound enemyKos (RAID_WARNING), again after 60 s at the earliest. A red "KOS" text over the nameplate (C_NamePlate.GetNamePlateForUnit, only when the plate has no secret aspect), hidden with the plate; a tooltip line ("Kill on sight", "Kill on sight: guild X"); a KOS +/- button over the target frame (HaploBox's, else the game's TargetFrame) for an enemy player target, shift-click for the guild; a Kill on sight tab and row-menu entries. Ignoring a player takes it off the kill-on-sight list and the other way round. Unit fields read through HB.Read and clean (PM-15). Contracts enemy-kos-plates and enemy-kos-target. Tests: tests/test_enemies.lua (+4). Made while the reviewers were out (docs/review-queue.md entry 7).
