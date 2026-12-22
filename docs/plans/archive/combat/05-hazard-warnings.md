# 05 - Hazard Warnings

## Goal
A sound when the player stands in something harmful (GTFO), and the leader hears when a follower does. Built on Forever's aura sounds with HaploBox's own data.

## Integration analysis
- Existing code: Core's sound playback (HB.PlaySound with the sound table and options rows, used by follow, ammo and supply alerts); Core's team comms (queue, team checks, mixed-party rule); Party's team rows and HB.LayoutPartyFrame (team changes); Alerts.lua (leader alerts from team stats). Nothing in HaploBox uses C_UnitAuras.AddAuraSound or C_RestrictedActions yet.
- Compared: GTFO is the only installed addon doing this (index families/gtfo.md). On Forever it is a thin wrapper around C_UnitAuras.AddAuraSound with about 21 spell IDs, scoped per map chain, instance and encounter, deferring registration while Combat, Encounter, ChallengeMode or PvPMatch restrictions are active and replaying on ADDON_RESTRICTION_STATE_CHANGED. Its damage-based modes (friendly fire, trivial %) are dead on Forever (no combat log, S-5). Licence unknown: ideas only, data built independently. Approach taken: the same client mechanism (the client plays the sound itself, so it works in combat), HaploBox's own data and a tuning command.
- Client facts (forever UI source, UnitAuraDocumentation.lua:11-27, :533; UnitConstantsDocumentation.lua:43-53; RestrictedActionsDocumentation.lua:29, :99): AddAuraSound(trigger, {unitToken, spellID, soundFileName or soundFileID, outputChannel, throttleSeconds 0-5}) returns an auraSoundID or nil, HasRestrictions; RemoveAuraSound(id) has no restriction flag; triggers Added, ApplicationsIncreased, Removed; playback stops after 5 s; restriction types Combat, Encounter, ChallengeMode, PvPMatch, Map, Chat; ADDON_RESTRICTION_STATE_CHANGED fires before a restriction becomes active and after it ends. Sound kits are not accepted, only a file name or file ID.
- Reused: the sound options rows and test buttons; Core's team checks (who is a team member in my party); HB.LayoutPartyFrame hook for team changes, as Dispels and trade fill do. Not duplicated: no second sound player or settings page.
- New: Hazards.lua (module "hazards"): data table, registrar, report and tuning commands.
- Leader alert (05.3): the leader's client registers the same hazard sounds on the party tokens of team followers, with a second sound. The client plays it in combat with no addon code and no messages. Team messages are not used: AddAuraSound gives the follower's addon no callback, the follower's own aura reads are secret in combat, and addon messages can be refused in instances (S-3). Party only (raid tokens would need up to 40 registrations per spell). The sound cannot name the follower. Decision D014.
- Fit: switchable; registration only while unrestricted; a stale follower token is removed at once (removal is allowed in combat) and registered again when restrictions end.
- Risks: PM-12 to PM-14 in pre-mortem.md.

## Boxes
- [x] **05.1** (agent) Hazard engine: registers the client's aura sounds per scope (zone, instance, encounter) and re-registers that set when restrictions lift; a hazard alert itself is never queued, so an alert that could not play is dropped, not played late. Sound settings and a test button; tests including cold load.
- [x] **05.2** (agent) Hazard data for Forever dungeons and raids, built independently, with a report command to tune it.
- [x] **05.3** (agent) The leader hears when a team follower in the party stands in a hazard: the leader's client registers the hazard sounds on the followers' party tokens with its own sound (D014; no team messages); registrations follow roster and team changes and are removed at once when a token no longer holds a team follower; tests.
- [x] **05.4** (product-owner) In game: warnings fire in a dungeon for the player (a sound registered out of combat plays in combat) and, on the leader's client, for a team follower's party token (D014); the default sound paths play (Test button); /hb hazards shows whether the Map restriction is on there and whether any registration was refused.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-04)
- **Keep:** registrations keyed by token and the follower's name, removed at once on any change, added only while allowed, one owed refresh replayed on the restriction event and after combat; sounds only as file paths or IDs, with refusals shown in /hb hazards; hazard data built independently from spell pages, no addon data.
- **Fix before closing:** none. Tests 736/736 at 39e52c0.
- **Record:** PM-12 to PM-14 calibrated.
- **Risk:** the seed list holds eight hazards; the owner tunes the rest with /hb hazards seen, add and ignore. A follower token swap in the middle of a fight was not seen live.
- **Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-03 · slice 1 · — · integration analysis (GTFO compared, client API facts), D014 (leader alert from follower party tokens, no messages), PM-12 to PM-14; design agreed with the navigator (gates: Combat, Encounter, ChallengeMode, PvPMatch; Map reported and retried).
- 2026-12-03 · slice 2 · 05.1, 05.3 · Hazards.lua (module hazards): registrar with restriction gates and one owed refresh, remove-all-then-register, Map refusal retry, follower tokens on the leader (party only) removed at once on roster or team changes; file-path or file-ID sounds (hazardSelf, hazardFollower) with test buttons; /hb hazards report, seen, add, ignore, remove; settings on the Combat page; empty HazardData.lua; README and design notes. Tests 529/529 (9 new).
- 2026-12-03 · slice 3 · 05.1, 05.3 · review round 1: registrations are keyed; a refresh removes unwanted ones at once even while restricted (new instance, setting off, token no longer a team follower) and adds missing ones only while allowed; valid ones stay. Tests 531/531.
- 2026-12-03 · slice 4 · 05.3 · review round 2: the follower's name is part of the registration key, so a party token taken by another team follower is cleared at once and registered again when allowed. Tests 532/532.
- 2026-12-03 · slice 5 · 05.2 · HazardData.lua seeded with 8 hazards checked on Wowhead Classic spell pages (an aura with a duration on players: periodic damage, except Sand Trap, an instant hit with a lingering hit penalty): Gnomeregan, Zul'Gurub, Maraudon, Molten Core, AQ20, AQ40, plus two everywhere (shared or unconfirmed instance); no addon data used. Candidates whose player aura could not be confirmed were left out; the owner tunes the rest in game (/hb hazards seen, add, ignore). Well-formed test. Tests 533/533.
- 2026-12-03 · slice 6 · — · 05.1 to 05.3 ticked (4630fb1, 4d367ad); Sand Trap wording corrected; PM-12 to PM-14 resolved. 05.4 is the owner's.
- 2026-12-03 · owner check · 05.4 · owner played a dungeon: "all seems good"; box ticked.
- 2026-12-04 · hindsight · — · Captain Hindsight CLOSE.
