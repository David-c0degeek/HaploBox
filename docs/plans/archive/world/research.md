# World plan research (subject 00)

Evidence for the World plan's proposals. Sources: the owner's installed addons in World of Warcraft/_forever_/Interface/AddOns (read only), the forever UI source clone (D:/repos/HaploBox-refs/clones/wow-ui-source-forever), and HaploBox's own code. Gathered 2026-12-15 at the start of the plan.

## 1. The references and what may be read

| Addon | Version on the owner's PC | Licence | What it does on Forever | Use |
|---|---|---|---|---|
| RareScanner | 1.60.1.22 | All Rights Reserved (TOC X-License) | Rare NPCs, treasures and events: alert with a button, a 3D miniature and a sound; world map pins of the rares it knows; its own database of rare NPCs, containers and events | Ideas only |
| NodeSight | 4.1.1 (Krelock) | None stated (TOC, files); its Spawns.lua credits GatherLite (MIT) and a GPL-3.0 source for spawn data | Sparkles on the herb or ore in front of you (on the soft-interact target's nameplate, with the interact CVars on), the skill a node needs in its tooltip, switching Find Herbs and Find Minerals while travelling (C_Minimap.SetTracking), gathering places remembered and shown on the minimap, world map, a compass bar and a next-node arrow | Ideas only, unless its author states a licence |
| Spy | 0.1.34, a Forever port of Spy 1.3.8 | None stated in the installed copy | Enemy players near you: a Nearby list, Last hour, Ignore and Kill on sight lists, alerts with sound, statistics, a KOS button on the target frame. On Forever the combat log is closed, so it reads nameplates, target, focus and mouseover every second, their casts (UNIT_SPELLCAST_SUCCEEDED) and PARTY_KILL with the death recap (its Forever.lua header) | Ideas only |
| Spy Guild KOS Sync | 2.1.8 | None stated | Spy's KOS list synced across the guild (last writer wins, removals kept as tombstones), attribution, guild win/loss pooled, whole guilds on sight, nameplate outlines and arrows, tooltip lines | Ideas only |
| BugSack + !BugGrabber | v12.1.13 / v12.1.4 | All Rights Reserved ("free to fork and modify on GitHub, please ask us about anything else") | BugGrabber sets the error handler (seterrorhandler) and listens to ADDON_ACTION_BLOCKED, ADDON_ACTION_FORBIDDEN, LUA_WARNING and SCRIPT_ERROR; BugSack keeps them per session in a window with a counter on a minimap/broker button | Ideas only |

## 2. What HaploBox already does (prior art)

| Feature | HaploBox today | Overlap |
|---|---|---|
| Gathering | Nodes.lua ("Gathering nodes", off by default): herbs and ore a follower hovers or gathers go to the leader as minimap markers with an age; WoW Forever keeps minimap tooltip text secret | NodeSight's remembered places and team sharing: extend Nodes, never a second gathering part |
| Team alerts | Alerts.lua (leader alerts: follow stop, cast errors relayed, bags, ammo, level-up); Hazards.lua (sounds) | Rare and enemy alerts reuse the alert and sound paths |
| Blocked actions | Quests.lua registers ADDON_ACTION_BLOCKED for its own quest check | An error catcher must not take the event from it |
| Minimap and map pins | Minimap.lua, MinimapMath.lua, QuestPins.lua, WorldMap.lua | Rare pins, gathering places and enemy sightings use the same pin code |
| Team messages | HB.SendGroup, addon whispers to the leader (Nodes, Alerts) | Team sharing of sightings and KOS lists |

## 3. Forever APIs (forever UI source)

- Vignettes: C_VignetteInfo.GetVignettes, GetVignetteInfo, GetVignettePosition, FindBestUniqueVignette, GetHealthPercent (Blizzard_SharedMapDataProviders/VignetteDataProvider.lua:114-611); events VIGNETTES_UPDATED and VIGNETTE_MINIMAP_UPDATED (Blizzard_APIDocumentationGenerated/VignetteInfoDocumentation.lua:106, 117). Whether the vanilla world on Forever has vignettes for rares, and whether their fields are secret, the source cannot tell: an in-game probe settles it (boxes 03.1 and 03.2, Q1).
- Nameplates: NAME_PLATE_UNIT_ADDED and NAME_PLATE_UNIT_REMOVED (three files); Spy and RareScanner both scan nameplate, target and mouseover units.
- Combat log: COMBAT_LOG_EVENT_UNFILTERED exists in the source, but Forever gives addons no payload (design-notes S-5; Spy's Forever.lua header).
- Minimap tracking: C_Minimap.SetTracking (3 files). NodeSight calls it from its own code without a click; whether a switch on a timer is allowed under docs/compliance.md is the owner's call (Q2).
- Errors: seterrorhandler, ADDON_ACTION_BLOCKED, ADDON_ACTION_FORBIDDEN, LUA_WARNING, ScriptErrorsFrame (11 files).
- Soft interact: PLAYER_SOFT_INTERACT_CHANGED (RareScanner, NodeSight's sparkles).

## 4. What a team of toons adds (§6.29)

- Errors: a follower's Lua errors and blocked actions reach the leader's catcher, named by toon, so five windows need not be checked.
- Gathering: Nodes already sends followers' nodes to the leader; remembered places shared by every toon.
- Rares: a rare one toon sees is shown and announced on every toon (the leader's map pin, a sound).
- Enemy players: a sighting on any toon is on the leader's list; the KOS list is shared between the team's toons and, per the roadmap note, with the guild.

## 5. Capability discovery

Named web searches, 2026-12-15 ("Spy addon World of Warcraft enemy detection license github", "NodeSight WoW Forever addon Krelock license", "RareScanner addon license All Rights Reserved curseforge"). Only the result lists were read; no project page was opened. So a licence the table calls checked comes from the installed TOC, and "none found" means not stated in the installed copy and not checked on a project page.

| Reference | Licence: checked statement | Project links seen in the results (not opened) | Status |
|---|---|---|---|
| RareScanner | "All Rights Reserved", installed TOC X-License | curseforge.com/wow/addons/rarescanner | Checked: ARR |
| BugSack, !BugGrabber | "All Rights Reserved: You are free to fork and modify on GitHub, please ask us about anything else" (BugSack TOC); "All Rights Reserved" (BugGrabber TOC) | github.com/funkydude/BugSack (TOC X-Website) | Checked: ARR |
| Spy 0.1.34 (Forever port of Spy 1.3.8) | None in the installed copy (TOC, README.md) | curseforge.com/wow/addons/spy, /spy-forever, /spy-classic, /spy2, /spy-tbc-classic, /forever-simple-spy, /spynet-forever | Unverified: which project the installed port is, and its licence |
| Spy Guild KOS Sync 2.1.8 | None in the installed copy (TOC, README.md) | none found | Unverified |
| NodeSight 4.1.1 (Krelock) | None in the installed copy; its Spawns.lua names GatherLite (MIT) and a GPL-3.0 source for spawn data | none found | Unverified |

Every unverified licence is ideas only (§6.20) until a project page or the author states one; a decision row records it. Forever addons doing parts of this, seen in the same results: Glowing Nodes (curseforge.com/wow/addons/glowing-nodes: node glow with a rare alert) and NodeRadar (curseforge.com/wow/addons/node-radar-by-thpi). Nothing adopted.

## 6. Proposed subjects (order: smallest and safest first)

1. **01 Error catcher** (BugSack, BugGrabber): one error handler, blocked and forbidden actions, Lua warnings; a window in the HaploBox look with the session's errors and counts; a counter on the data bar or minimap button; followers' errors relayed to the leader. Small, testable, useful for every later subject.
2. **02 Gathering** (NodeSight) grown into Nodes: the skill a node needs in its tooltip, remembered places on the maps, optional sparkles on the soft-interact target, the finder switch if the owner allows it (Q2).
3. **03 Rares** (RareScanner): rares, treasures and events from vignettes and units the toon sees, an alert with sound, a map pin, shared with the team. Its feasibility hangs on the vignette probe (Q1).
4. **04 Enemy players** (Spy, Spy Guild KOS Sync): enemies seen on nameplates, target and mouseover; a nearby list; KOS list with alerts, shared with the team and the guild.

Each subject gets a pre-mortem box where it touches the game's frames or sends messages to people outside the team (04: the guild).

## 7. Harness gaps

Stubs the subjects need: seterrorhandler and the error events (01); C_TooltipInfo or GameTooltip lines for node skills, PLAYER_SOFT_INTERACT_CHANGED and C_Minimap.SetTracking (02); C_VignetteInfo (03); nameplate units with UnitIsEnemy, UnitIsPlayer and guild info, guild channel sends (04). Each lands with the subject's first code box.

## 8. Questions for the owner (00.9)

- **Q0 Order and scope.** Keep all four subjects in the order 01 errors, 02 gathering, 03 rares, 04 enemy players? Drop or move any?
- **Q1 Rares.** Which parts of RareScanner do you use: the alert with sound, the button and miniature, the world map pins of known rares, treasures and events? First step would be a probe: do vignettes show for rares on Forever?
- **Q2 Gathering.** Which NodeSight parts: sparkles on the node in front of you, the skill in the tooltip, switching Find Herbs and Find Minerals by itself while you travel (an action without a click: is that fine on a single toon, as the one-click rule covers multiboxing only?), remembered places on the maps, the compass bar, the next-node arrow?
- **Q3 Enemy players.** Which Spy parts: the nearby list, the KOS list and its alerts, the statistics, the KOS button on the target frame; and the sync: with the team only, or the guild too (the roadmap note says both)? Must it talk to guild members who run Spy Guild KOS Sync (their message format), or only to other HaploBox users?
- **Q4 Errors.** Replace BugSack and BugGrabber with a HaploBox catcher, with followers' errors shown on the leader?
- **Q5 Backlog.** R006 (DX12 device recovery on Desk swaps) is the one open backlog item: defer it again, or test it with you first?

### Answers (owner, 2026-12-15) and how the plan reads them

- Q0 "yes": all four subjects, order 01, 02, 03, 04 (D001).
- Q1 "All": alert with sound, button with 3D picture, map pins of known rares, treasures and events; "known" from the team's sightings and QuestieDB, never RareScanner's data (D002).
- Q2 "All and yes if an addon can do it and its legal ingame we do it": every NodeSight part, the finder switch without a click included; the rule holds for every single-client part (D003, roadmap P032).
- Q3 "All": every Spy part; KOS shared with the team and the guild, guild members on Spy Guild KOS Sync included (D004). This is the plan's reading of "All" for the two sync questions; the owner corrects it if not meant.
- Q4 "Yes": a HaploBox catcher replaces BugSack and BugGrabber, followers' errors on the leader (D005).
- Q5 "So far hasn't popped up again so keep deferred": R006 deferred (D006).
