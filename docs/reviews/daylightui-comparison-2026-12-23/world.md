> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# World: quests, information panels, quality of life and restyled game windows

DaylightUI 3.0.4 (THEIRS, D:/repos/DaylightUI) against HaploBox (OURS, the HaploBox tree). Read-only study of 2026-12-23. Nothing was run and nothing was checked in the game. All text here is our own wording; THEIRS is cited by file:line and identifier only.

How this file was made: six sub-area studies read the code in parallel and wrote the sub-area notes below; the summary blocks at the top of each section and the spot checks are the coordinator's. Paths without a root are relative to the repository named in the sentence; in the sub-area notes "T:", "Q/", "C:"/"CLIENT"/"UI/" mean THEIRS, DaylightUI_Quests and the Forever client source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever).

Spot checks done by the coordinator against the files (all held): OURS QuestTracker.lua:42-62 and :90, Vendor.lua:150-161, Meters.lua:167-172, Minimap.lua:137-142, Whispers.lua:177, Skins.lua:393-398, WorldMap.lua:144-147, Guide.lua:644-646, Interface.lua:62-80, InteractGlow.lua:97-109; THEIRS Windows/Follow.lua:440, DaylightUI_Quests/Blizzard.lua:38-78, tests/test_guards.lua:36-60, DaylightUI_QoL/Defaults.lua:46-56, Taint.lua. One correction to a sub-area note: OURS does have a static check of its game touch points (the `blizzard:` tags with tests/blizzard/check.py, docs/code-rules.md "Blizzard touch points"); what it lacks is a list of forbidden call patterns and an idle OnUpdate budget.

UNVERIFIED everywhere unless a line says otherwise: any statement that a pattern taints or blocks something in the game. THEIRS' evidence is its own changelog and guard tests; whether OURS shows the same fault needs a check in the game.

## Headline answers

- **Rebuilt windows: neither replaced nor skinned.** For Character, Spellbook and Talents, Trainer, Gossip, Quest dialog, Merchant, Group finder, Social, Guild, Inspect and Legacy, THEIRS keeps the game's window alive and opened by the game's own key, button or event, reparents it under a hidden holder (or a 1x1, alpha 0, tiny-scale holder when the game frame must stay really shown), and shows its own unprotected window while the game frame reads as shown (Windows/Follow.lua:38-50, 167-178). A script with no throttle polls every followed frame each frame for the whole session (Windows/Follow.lua:402-441). OURS skins all of them: art faded by alpha, own backdrop behind, post-hooks (Skins.lua:1-3, 52-76).
- **Cost of their way:** window kit 4,489 lines, Character/Book/Npc 14,429, Lfg/Social/Guild/Inspect/Legacy 18,088, plus about 30,000 lines of tests and stub worlds. OURS covers the same windows in roughly 1,100 lines of Skins. Verdict: rebuild none.
- **What is worth taking is small:** about a dozen fixes and guards, most under 20 lines, several of which remove code. They are ranked in section 5.
- **What OURS has and THEIRS lacks in this area:** guides with routing, own quest facts and pins, recorder, walk graph, rares, gathering nodes and the gatherer map, team functions, flight times with the exact route, profession guides, the touch-point contract check.

## 1. Inventory: what THEIRS does

### Quests, guides and world data

| Part | File | What it is |
|---|---|---|
| Module shell | Q/Module.lua:6-97 | One registered module with parts, defaults and an options table; setting changes are routed by path prefix; switching the tracker asks for a reload (58-72) |
| Game tracker off | Q/Blizzard.lua | Stops the game's objective tracker from ever getting content; loads first in the toc (toc:18) |
| Own tracker | Q/Tracker.lua, Data.lua, Layout.lua, Rows.lua, Details.lua, Animate.lua, Scroll.lua | Snapshot of the log, layout build, diff, pooled rows, effects |
| Quest item buttons | Q/Items.lua | Own secure buttons beside tracker rows |
| Location data | Q/Spots.lua, QuestieBridge.lua, QuestieAside.lua | Reads the separate QuestieDB addon; resizes Questie's icons; flips some Questie settings |
| Waypoint | Q/Route.lua | Sets the game's user waypoint on the nearest objective |
| Arrow | Q/Arrow.lua | Own arrow, off by default (Defaults.lua:70) |
| On-screen marker | Q/Nav.lua | Rides the game's navigation frame, off by default (Defaults.lua:65) |
| Clicks | Q/Clicks.lua | Configurable click actions on rows |
| Journal | Q/Journal.lua | Own quest log overlay next to the world map |
| Others | Q/Gather.lua, Choice.lua, Progress.lua, GiverTips.lua, Voice.lua | GatherMate node hint, reward choice, progress messages, giver tooltips |
| Auto accept / turn-in | QoL/Quests.lua | Small, rule-light |
| Auto gossip | QoL/Gossip.lua | One service option |
| Options | Q/Options.lua:56-302, Defaults.lua:14-112 | Options declared as data |
| Tests | tests/test_quests.lua (4503 lines), test_api_quests.lua, test_guards.lua, test_lag.lua, questworld.lua | See section 8 |

Optional dependencies in the toc: other trackers, QuestieDB, GatherMate2 (Q toc:16). They have **no guide, no step route, no recorder, no walk graph, no own map pins, no team functions**.

### Info panel: XP bar, meters, threat, minimap, data texts

Module shape: one addon, 28 Lua files, ~16,100 lines (DaylightUI_InfoPanel.toc file list; Module.lua:5-17 registers parts, defaults, options and three callbacks).

| Feature | Where | What it does |
|---|---|---|
| Panel | Panel.lua:1-7, 40-48, 1180-1250 | One top-right frame: XP bar on top, meter and minimap side by side, data texts under the map. Meter slides out of a chosen map side, can detach. Moves as one unit. |
| Damage meter | Meter.lua:1-10, 27-42 | 11 game modes (damage, dps, enemy taken, healing, hps, absorbs, taken, avoidable, interrupts, dispels, deaths) plus a threat mode. Current / overall / any earlier fight the game still keeps (Meter.lua:412-421, 910-925). Wheel scroll, own row pinned (Meter.lua:819-828), class colours, rank, share, rate. |
| Extra meter windows | MeterWindows.lua, MeterFrame.lua; Meter.lua:1003-1018 | Up to a fixed maximum of player-made windows from presets, each with its own mode, fight and look; summary table view (Summary.lua). |
| Hover breakdown and breakdown window | Breakdown.lua:58-118, 224-255; BreakdownWindow.lua | Per-player spells and targets from the game's per-source query; merges same-name spells and folds extra swings into the attack row (Breakdown.lua:188-208). |
| Death log | DeathLog.lua:41-84 | Last 12 events before a death from C_DeathRecap by recap ID. |
| Report to chat | Report.lua:19-30, 88-128 | Top N lines to party/raid/instance/guild/say/whisper; refused in combat and for sample data (Report.lua:89-90). |
| Auto reset rules | Meter.lua:396-399, 1061-1087 | Keep / ask / reset on joining a group and on entering an instance; reload, login and corpse run do not count. |
| Threat meter | ThreatMeter.lua:1-13, 192-280; ThreatView.lua | Slides out in combat when grouped or with a pet; rows per group member (raid 40, party 4, player, pet), pull line, tank mark, "tank only" rule, free window option. |
| Shared threat reads | Threat.lua:36-43, 48-52, 57-70, 98-135 | Secret predicate, "does this unit keep a threat list", level (aggro / warn / safe), cached tank role and other tanks. |
| Minimap | Minimap.lua:1-4, 1121-1257 | Game Minimap reparented into the panel, square or round mask, wheel zoom, clock, fps, zone name, coordinates, calendar and tracking buttons restyled, mail, queue eye, durability figure and capture bars re-homed, hybrid (dungeon) map fixed. |
| Target/focus on minimap | MapTrack.lua:1-5, 37-48 | Sets the game's own Target and Focus tracking filters after each loading screen. |
| Addon button drawer | Drawer.lua:1-9, 122-133, 340-408, 468 | Collects addon minimap buttons into a strip; one extra square opens the addon compartment as a menu; drag to reorder, order saved. |
| XP bar | XPBar.lua:106-134, 236-250, 663-676 | XP, rested band, band for XP waiting in finished quests, reputation at cap or on gain, ticks, vertical option, detachable; hides the game's bar. |
| XP gain effects | XPGain.lua, XPOrbs.lua:1-16, XPSource.lua:1-12 | "+N" flash and orbs flying from the kill or quest giver into the bar. Purely cosmetic. |
| Data texts | DataTexts.lua:1-6, 1388-1855 | 3-5 slots under the map; ~27 built-in texts (gold, durability, bags, friends, guild, fps/latency, time, XP, XP/hour, location, coords, combat, volume, item level, played, professions, crit, AP, SP, hit, shards, ammo, speed, hearthstone, equipment sets). Tooltip and click per text. |
| Data bar | DataBar.lua:1-7 | Optional bottom bar built from three strips of the same texts; off by default (Defaults.lua:131). |
| LibDataBroker | Broker.lua:1-7, 72-100, 136-146 | Any LDB object can fill a slot under key prefix `ldb:`; plugin-made texts too. |
| Game quest tracker placement | Tracker.lua:1-9 | Positions the game's tracker under the panel only by writing Edit Mode layout offsets. |
| WorldWatch (core) | WorldWatch.lua:1-17 | Not an info panel feature. See section 2.8. |

### Quality of life

Lines are whole-file counts (`wc -l`). Default from DaylightUI_QoL/Defaults.lua:88-209.

| Feature | File (lines) | Default | What it does |
|---|---|---|---|
| Delete fill-in | Delete.lua (51) | on | Types the confirm word into the destroy-good-item popup; player still clicks (Delete.lua:34-49) |
| Fast loot | Loot.lua (34) | off | On LOOT_READY, if auto loot applies, LootSlot every slot, 0.3 s throttle (Loot.lua:9-25) |
| Train all | Trainer.lua (155) | on | Button on ClassTrainerFrame; buys one service per 0.2 s (Trainer.lua:71-88, 109-126) |
| Auto accept / turn in | Quests.lua (138) | off/off | QUEST_DETAIL/PROGRESS/COMPLETE/GREETING + GOSSIP_SHOW (Quests.lua:127-136) |
| Skip gossip | Gossip.lua (62) | off | Presses an NPC's single service option (Gossip.lua:36-50) |
| Skip cinematics | Cinematics.lua (45) | off | CINEMATIC_START / PLAY_MOVIE, Shift to watch (Cinematics.lua:18-35) |
| Hide tutorials | Tutorials.lua (43) | off | showTutorials CVar + hides two tutorial frames (Tutorials.lua:11-28) |
| Camera distance | Camera.lua (94) | 1 (=untouched) | cameraDistanceMaxZoomFactor as a share of default; probes client max (Camera.lua:42-51) |
| Loot sparkles | Sparkles.lua (139) | off | One CVar; re-applied after a graphics preset; respects a hand change (Sparkles.lua:58-107) |
| Keep tracking | Tracking.lua (106) | on | Remembers active tracking spells per character, turns them back on (Tracking.lua:47-76) |
| Quiet errors + soft sound | Errors.lua (86) | on/on | Hides ~50 spam error types by type id; plays one soft tick (Errors.lua:24-70) |
| Error text restyle | ErrorText.lua (268) | on | Own 3-row error display replacing UIErrorsFrame output (ErrorText.lua:160-205) |
| Flight timer + welcome + map time | Flight.lua (1172) + FlightPaths.lua (302) | on | Banner with route line, stops, land-early button, landing splash, flight time on taxi-map tooltip |
| Loot feed | LootFeed.lua (1103) | on | Ribbons for looted items/money/skill-ups; optional scrollable log |
| Level-up banner | LevelUp.lua (301) | on | Own animation; game toast blanked by alpha (LevelUp.lua:246-256) |
| Zone title | ZoneTitle.lua (511) | on | Own zone text; game's four strings set to alpha 0 (ZoneTitle.lua:48, 490-496) |
| Reputation banner | RepBanner.lua (394) | on | Banner on standing rise (RepBanner.lua:353-368) |
| Campfire scene + sleeping bag | Campfire.lua (878) | on / off | Firelight overlay, UI hush, countdown (Campfire.lua:1-16) |
| Last light (death scene) | LastLight.lua (614) | on | Dim shade on death, UI hush (LastLight.lua:1-14) |
| AFK screen | Afk.lua (591) + AfkFacts.lua (239) | on | Fades UIParent, character model + card (Afk.lua:476-511) |
| Right-click fishing + bait | Fishing.lua 1-262 | off | Temporary override binding on BUTTON2 to a secure button (Fishing.lua:246-262) |
| Fishing/forge/brew/workshop/sewing scenes | Fishing.lua 264-1059 | on (5 switches) | Screen-bottom animations while fishing/crafting |
| Cursor ring | CursorRing.lua (426) | off | Ring at cursor with GCD/cast rings |
| Battleground timers | Battleground.lua (1377) | on | AV/AB capture chips, AB winner estimate, start countdown, shift-click to announce |
| Options page | Options.lua (508) | — | Data rows |
| (removed) Object glow | Defaults.lua:46-86 | — | Only a one-time CVar give-back remains |

Not QoL-like, not covered: core Interrupt.lua, Dodges.lua, Weapons.lua (not read; out of sub-area by name — UNVERIFIED).

### Skins and the world map

| Feature | Where |
|---|---|
| Skin registry with one switch per game window (50 switches, three option cards, all default on) | T:DaylightUI_Skins/Defaults.lua:51-104, Engine.lua:23-41 |
| Dresser kit: window, panel, inset, close, button, dropdown, edit box, page/bare/icon buttons, checkbox-as-switch, row, side tab, text tab, scroll bar, progress/status bar, item slot, money, money input, row icons | T:DaylightUI_Skins/Kit.lua:731, 799, 826, 857, 1061, 1133, 1200, 1246, 1265, 1336, 1378, 1511, 1638, 1721, 1817, 1865, 1891, 2002, 2046, 2061, 2095 |
| Shape-based automatic walk of a whole window (no per-window key lists needed) | Kit.lua:2270-2365 (classifier), 2410-2481 (walk) |
| Dark parchment text made light, and put back | Kit.lua:413-570 |
| Windows covered (by switch list): flight map/taxi, books, tabard, petition, registrar, stable, calendar, trade, guild bank, collections, achievements, dungeon journal, dressing room, world map, professions book, loot, socketing, item upgrade, scrapper, game menu, addon list, macros, clock, right-click menus, static popups 1-4, role check, ready check, stack split, loot toasts, Battle.net toast, layering notice, breath bar, controller hints; plus the game windows DaylightUI normally replaces (group finder, mail, friends, guild, character, inspect, spellbook, professions, auction, legacy, quest, gossip, vendor, trainer) | Defaults.lua:52-98 |
| Context menus (every level) restyled | Packs/System.lua:1368-1839 |
| Loot window rows re-laid, loot toasts, loot roll popup skin | Packs/System.lua:144-390, 744-843, 394-742 |
| Own group-loot roll window replacing the game's popups, with who picked what | Rolls/Stack.lua, Data.lua, Card.lua, Chat.lua (Stack.lua:1-5) |
| Breath bar and loss-of-control alert in own look | Packs/Breath.lua, Packs/LossOfControl.lua |
| Third-party addon skins (Ace3, Questie, RXP, DBM, BigWigs, Bagnon, Baganator, ...), each with its own switch shown only when installed | Engine.lua:92-113, Packs/Addons/*.lua |
| Drag any of 28 game windows by the title row; spot saved per window | WindowMove.lua:24-36, 132-169 |
| Ctrl+wheel scale for every UIPanelWindows entry, clamped to the screen | WindowScale.lua:19, 77-86, 123-146 |
| World map: drag strip, corner grip scale 0.6-1.4, one slim top row, quest list beside a maximized map | MapMove.lua:27, 98-163, 246-308 |
| World map: unexplored areas drawn dimmed | MapReveal.lua:128-150 |
| World map: dungeon/raid entrances, flight masters, boats/zeppelins; merged pins; size and opacity settings | MapPins.lua:161-194, 302-341 |
| World map: quest area blob fades with the map | MapPins.lua:381-416 |
| World map: zone level range after the hovered zone name | MapLevels.lua:135-171 |
| Stand-down when the OpenMap addon owns the map | T:OpenMap.lua:36-49, MapMove.lua:184-195, MapPins.lua:323, MapReveal.lua:135 |
| Fade-in on open, fading "ghost" copy on close | Kit.lua:768-778, 784-791 |
| Developer commands: dump a window's parts, find the frame showing a text | Engine.lua:299-393 |
| Core: Escape-menu entries, game font replacement, unlock handles for game popups | T:GameMenu.lua:102-136, T:GameFonts.lua:1-9, T:GameMovers.lua:30-52 |

### Rebuilt windows A: window kit, Character, Book, Npc

##### Window kit (Windows/, 4489 lines)
- Base window: shell, header with optional round portrait, title, sub line, close X, page host; pages built once and filled on show (Windows/Frame.lua:527-555, 908-955).
- Header tabs sized to label, drag-reorder with OnUpdate only during a drag (Windows/Frame.lua:320-352, 407-490).
- Header icon row left of the X (Windows/Frame.lua:304-316).
- Drag by header, right-click reset, saved top-center spot per profile (Windows/Frame.lua:787-855).
- Resize grip with per-page saved sizes (Windows/Frame.lua:619-783).
- Ctrl+wheel scale, out of combat only (Windows/Frame.lua:589-601).
- Open/close motion stepped by hand, one OnUpdate that runs only while something moves (Windows/Feel.lua:1-60).
- Room: newest window keeps its place, older ones slide aside and return (Windows/Room.lua:79-123).
- Side panel hung on the right edge (Windows/Side.lua:21-78).
- Keys: 1-9, Enter, Space, Escape through SetPropagateKeyboardInput, off in combat (Windows/Keys.lua:31-78).
- Caster: a single secure button floated over a hovered row (Windows/Cast.lua:101-201).
- Follow: park a game window and mirror it (Windows/Follow.lua:449-459).
- Swap: per-window choice between theirs and the game's, a link on the game window and an icon on theirs (Windows/Swap.lua:59-151).
- GameClose: a secure button over their X that clicks the game's own CloseButton (Windows/Follow.lua:217-257).
- `/dui taint`: scan of `_G`, game frames and five game tables with `issecurevariable` for values written by the addon (Taint.lua:98-126, 142-151).

##### Character (Character/, 4545 lines in 14 files)
- Own window with tabs Character, Pet, Reputation, Skills, PvP, Currency, Statistics mapped to the game's subframe names (Character/Window.lua:29-37).
- Gear slots with name, item level line, enchant line, quality edge, durability dot (Character/Slots.lua:137-185, 329-387).
- Held-item / pending-enchant highlighting of fitting slots (Character/Slots.lua:659-669).
- Equipment sets (Character/Sets.lua, 777 lines), title menu (Character/Menus.lua), stats (Stats.lua, StatText.lua), model (Model.lua). Read by name and line count only: UNVERIFIED in detail.
- Module parts list names more pages (CharacterPage, PetPage, Reputation, Skills, PvP, Statistics, Currency) than files in Character/ (Character/Module.lua:22); where those live is UNVERIFIED.

##### Book (Book/, 5778 lines in 15 files)
- One list of all spells in sections, search, hide low ranks, hide passives (Book/Defaults.lua:7-15; Book/Spells.lua, 1231 lines).
- Cast by click out of combat; in combat through a secure layer (setting `fightBook`) (Book/Fight.lua:1-25).
- Drag a spell to the bars, out of combat only (Book/Spells.lua:421-430).
- Talents drawn as three trees from C_Traits/C_ClassTalents; staged buy, refund, Undo, Apply (Book/Spend.lua:5, 62-106; Book/Talents.lua:449-453).
- Talent set activation, refused in combat (Book/Spend.lua:187-190).
- Build import/export strings (Book/Builds.lua, Book/LoadoutString.lua).
- Training tab only when the addon "What's Training" is loaded (Book/Window.lua:438-445; Book/Training.lua:52).
- Inspected trees and the spec tab are handed back to the game window (Book/Window.lua:60-65, 168-175).

##### Npc (Npc/, 4106 lines in 9 files)
- One talk window for gossip, quest greeting/detail/progress/reward, vendor, trainer (Npc/Window.lua:39-47).
- Optional "immersive" scene look with camera zoom and UI fade (Npc/Defaults.lua:11-14; Npc/Scene.lua, 397 lines).
- Number keys pick a line, Space/Enter continue, Escape goes back (Npc/Defaults.lua:17-18; Npc/Window.lua:575-590).
- Vendor shelf with buy, buy-many, buyback, sell junk, repair (Npc/Shop.lua, 1080 lines).
- Trainer page with pick-then-Train and Train all (Npc/Train.lua:164; tests/test_npc_trainer.lua:100, 173).
- Popup keys: Enter answers listed yes/no StaticPopups through a secure button bound only while one shows (Npc/Popups.lua:48-68, 87-100).
- Stands down for Immersion/DialogueUI (gossip, quest) and for DaylightMogul's vendor (Npc/Module.lua:11-34; Npc/Window.lua:1351-1358).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

Line counts (wc -l): Lfg 6598 (16 files), Social 3652 (10), Guild 4257 (12), Inspect 1300 (9), Legacy 2281 (8) = 18088 lines of window code. Shared kit they stand on: Windows/ 4489 lines (Frame 1010, Follow 467, Swap 151, Keys 78, Cast 201, Feel 405, Parts 1976, Room 123, Side 78), plus Widgets, Motion, Pad (controller). Tests for this area: 14802 lines.

##### Group finder (Lfg/)
- Four tabs: List yourself, Find a group, Who, Whispers (Lfg/Window.lua:27, 460-462).
- Data from C_LFGList through one guarded caller (Lfg/Data.lua:27-37): activities and categories (GetActivityInfoTable, Lfg/Data.lua:49-57), own listing, search results, roles; who list from C_FriendList.GetNumWhoResults / GetWhoInfo (Lfg/Data.lua:624-638).
- Listing: CreateListing / UpdateListing / RemoveListing through the same caller, from a button click (Lfg/Listing.lua:128-146). Rules mirrored from the game's listing mixin (Lfg/Listing.lua:7-9).
- The listing note box is the game's own LFGListingComment edit box, reparented into their page while the page shows and returned on hide, because the client reads the note from that box and addon code cannot fill it (Lfg/Listing.lua:11-13, 272-307, 310-314).
- Search: only from a click or key; opening the window never searches, a tab click does (Lfg/Window.lua:7-11, 57-66; Lfg/Browse.lua:791-793). A keybinding searches through a zero-size button so the key press counts as a click (Lfg/Window.lua:76-95; Bindings.xml:7-8).
- "Ask to Join" is a templated whisper to the leader (this client's finder has no apply call), Invite is C_PartyInfo.InviteUnit plus an optional whisper (Lfg/Say.lua:1-50; Lfg/Data.lua:604-618). A shared 2 s rest between sends, evaluated on click, nothing ticks (Lfg/Say.lua:5, 15).
- Filters panel, saved filter sets, favourites (Lfg/Filters.lua, Lfg/Panel.lua; CHANGELOG.md:249).
- Friends and guild members sorted first with marks (Lfg/Order.lua:122, 158-162).
- Whispers tab: session-only in-memory log of received whispers with Location, Invite, Remove (Lfg/Whispers.lua:1-10).
- Location lookup: a silent /who for one player; while the question is out the game's Who list has WHO_LIST_UPDATE taken away and given back a frame after the answer (Lfg/Lookup.lua:1-20, 105-119).
- Header gear mirrors the game's "show all levels" switch but never writes the CVar (Lfg/Window.lua:331-358).
- Settings: Lfg/Defaults.lua:7-19 (enabled true, scale, activitySort, playstyle, showNotes, marks, soloSort, inviteMessage, whisperLog, allLevels, frameStyle).

##### Social (Social/)
- Tabs Friends, Recent allies, Requests, Raid (Social/Window.lua:29, 446-448).
- Friends: Battle.net friends read entry by entry with BNGetNumFriends + C_BattleNet.GetFriendAccountInfo, never the restricted search call; own search box filters locally (Social/Data.lua:6-9). Favourites / Online / Offline / Ignored sections (Social/Friends.lua:1-7).
- Status menu (Available, Away, Busy, appear offline, broadcast), one restricted call per click (Social/Window.lua:144-157; Social/Data.lua:265-283).
- BattleTag shown in a locked input for Ctrl+C because addons cannot write the clipboard (Social/Window.lua:110-142).
- Requests: accept, decline, block (Social/Data.lua:573-581; Social/Requests.lua:1-4).
- Recent allies: read only; the request call is refused to addons even from a click, so the list fills from the client's events (Social/Allies.lua:225-227).
- Raid page: 8 groups, counts, ready check marks, saved raids, convert to raid, drag to move between groups (Social/Raid.lua:1-17).
- Detail card beside the list widens the window (Social/Detail.lua:1-6; Social/Window.lua:400-427).
- Friend-of-friend view, notes, favourites, remove, report (Social/Data.lua:401-536).
- Settings: Social/Defaults.lua:7-14.

##### Guild (Guild/)
- Tabs Roster, Chat, News, Info, plus a left rail of guild + communities (Guild/Window.lua:1-13, 30, 721-723).
- Their own window covers the guild alone. For communities, invitations and the finder it gives way to the client's window (Guild/Clubs.lua:4-7).
- Roster from C_Club member data into plain rows, sortable, searchable, filter chips, member card (Guild/Data.lua:1-11; Guild/Roster.lua:1-10; Guild/Card.lua:1-9).
- Chat page on C_Club messages (SendMessage, DestroyMessage; Guild/Chat.lua:1-14, 472, 554).
- News, Info (MOTD, info text, log), voice channel icon (Guild/News.lua:1-9; Guild/Info.lua:1-8; Guild/Window.lua:366-446).
- Settings: Guild/Defaults.lua:7-11.

##### Inspect (Inspect/)
- Gear page (16 slots + model + average item level, missing-enchant warning), Talents page (read-only trees from the inspect trait config), Stats side panel summing gear stats (Inspect/Gear.lua:1-6; Inspect/Talents.lua:1-11; Inspect/Stats.lua:1-5; Inspect/Model.lua:1-5).
- Settings: Inspect/Defaults.lua:7-13.

##### Legacy (Legacy/)
- Progress (ring toward next reward, reward track), Challenges (categories, search via the client's achievement search, tracking, chat link), Trees (spend, refund, undo, apply through C_Traits) (Legacy/Progress.lua:1-11; Legacy/Challenges.lua:1-11; Legacy/Trees.lua:1-12).
- Settings: Legacy/Defaults.lua:7-11.

## 2. How THEIRS does it

### Rebuilt windows A: window kit, Character, Book, Npc: central answer

THEIRS neither skins nor truly replaces. It uses a third pattern: **park and follow**. The game window keeps running (the game's own key bindings, ToggleCharacter, ShowUIPanel, Escape, events all still act on it), but it is reparented out of sight, and an own non-protected frame is shown while the game frame's `IsShown()` is true. No binding is overridden out of combat, no `ToggleCharacter` replacement, no UIParent event unregistering, no UIPanelWindows edit, no alpha 0 on the game window, no offscreen move.

| Window | Game frame | What happens to it | What opens theirs | Protected actions |
|---|---|---|---|---|
| Character | CharacterFrame | `SetParent(hidden frame)` out of combat (Character/Follow.lua:55-61) | Per-frame poll of `g:IsShown()` + `activeSubframe` (Character/Follow.lua:204-225, 227-230) | Game's PaperDollItemsFrame with all slot buttons reparented into their page, alpha 0, laid over own icons (Character/Slots.lua:460-494) |
| Spellbook + Talents | PlayerSpellsFrame | Reparented to a 1x1, alpha 0, scale 0.001 "aside" holder so it stays truly shown (Windows/Follow.lua:43-50; Book/Window.lua:469-470) | Win.Follow poll calls `Book.Changed` (Book/Window.lua:178-191); tab via EventRegistry `PlayerSpellsFrame.TabSet` (Book/Window.lua:457-462) | One SecureActionButton floated over the hovered row out of combat (Windows/Cast.lua:101-201, Book/Cast.lua:29-42); in combat a prebuilt secure layer (Book/Fight.lua) |
| Trainer | ClassTrainerFrame | Aside holder (must stay visible or the game closes it) (Npc/Window.lua:48-52) | TRAINER_SHOW event queues `Npc.Want` (Npc/Window.lua:824-841), gated by parked game frame being shown (Npc/Window.lua:776-786) | `BuyTrainerService(index)`, unprotected (Npc/Train.lua:164) |
| Gossip | GossipFrame | Hidden holder (Npc/Window.lua:39-44, 1390) | GOSSIP_SHOW (Npc/Window.lua:808-810) | C_GossipInfo select calls (Npc/Window.lua:144-171) |
| Quest dialog | QuestFrame | Hidden holder; its QUEST_ITEM_UPDATE is unregistered while parked (Npc/Window.lua:972-975) | QUEST_GREETING/DETAIL/PROGRESS/COMPLETE (Npc/Window.lua:54, 814-816) | AcceptQuest, CompleteQuest, GetQuestReward (Npc/Window.lua:174-270) |
| Merchant | MerchantFrame | Aside holder (other addons hook its OnShow and read IsVisible) (Npc/Window.lua:48-52) | MERCHANT_SHOW (Npc/Window.lua:819-821) | BuyMerchantItem, PickupMerchantItem, BuybackItem, RepairAllItems, C_MerchantFrame.SellAllJunkItems (Npc/Shop.lua:8-9, 163, 226, 391, 413, 578, 601, 613) |

OURS skins all seven: alpha-only fade of game art, own backdrop child behind, post-hooks only (Skins.lua:1-3, 52-76; Skins/Character.lua:74-149; Skins/Spells.lua:7-15; Skins/Quest.lua:135-184; Skins/Vendors.lua:27-86).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy: central answer

All five are REPLACED by an own frame, and none of the game frames is disabled. The pattern is "follow a parked game frame":
the game frame stays loaded, keeps every event and script, and is still opened and closed by the game's own code (key, micro button, Toggle* function). DaylightUI reparents it under a hidden holder (or a near-zero-scale, zero-alpha "aside" holder) while it is closed, polls its IsShown every frame, and shows its own window whenever the game frame is "shown" out of sight. Nothing is overridden: no binding override, no Toggle* replacement, no micro button hook, no UIPanel registration of their window, no event unregistered on the game frame (one narrow exception: the Who list's WHO_LIST_UPDATE during a silent lookup).

| Window | Game frame followed | Holder | Opened by | Evidence |
|---|---|---|---|---|
| Group finder | LFGParentFrame (Blizzard_GroupFinder_VanillaStyle) | hidden | game key, micro button, queue eye, LFG_LIST_SHOW_SEARCH | Lfg/Window.lua:1-11, 33-36, 479-481 |
| Social (Friends, Recent allies, Requests, Raid) | SocialUIFrame (Blizzard_SocialUI) | hidden | O / ToggleFriendsFrame, ToggleRaidFrame, micro button | Social/Window.lua:1-11, 48-51, 465-467 |
| Guild | CommunitiesFrame (Blizzard_Communities) | hidden | guild key, micro button | Guild/Window.lua:1-13, 41-44, 749-751 |
| Inspect | InspectFrame (Blizzard_InspectUI) | aside (really shown, invisible) | game's InspectUnit / unit menu | Inspect/Window.lua:1-7, 25-28, 296-298 |
| Legacy | LegacySystemFrame (Blizzard_LegacySystem, load on demand) | aside | Legacy micro button (ToggleLegacySystemUI), achievement key (ToggleLegacyChallenges), tracked challenge click (ShowLegacyChallenge) | Legacy/Window.lua:1-11, 34-37, 359-364 |

"Legacy" is a WoW Forever system, not old content: Legacy Points = renown level of one major faction, a reward track, challenges (achievement lists worth points) and three trait trees (Professions, Adventure, Progression) that the points are spent in (Legacy/Data.lua:1-9, 36-60; Legacy/Trees.lua:1-12). Client: Blizzard_LegacySystem/Blizzard_LegacySystem_Bootstrap.lua:7 (ToggleLegacySystemUI).

### Quests, guides and world data

##### 2.1 Replacing the game's objective tracker
- At file load, before the manager's `Init` runs, they swap three methods of `ObjectiveTrackerManager` for empty functions: `AddContainer`, `AssignModulesOrder`, `SetModuleContainer` (Q/Blizzard.lua:1-11, 21, 38-51). `UpdateAll` stays. Result: the manager has no container and no module ever gets one, so nothing is laid out.
- Contract check: `Init` calls exactly those three and then `UpdateAll` (UI/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerManager.lua:190-216; the methods at 8-18). So the starve is complete. The same file has a `canAddModules` field (5, 194) they do not use.
- They never call Hide, Show, SetPoint, SetParent, SetScript or Update on `ObjectiveTrackerFrame`. Leftover pieces (frame, header, minimise button, border, timer frame) get alpha 0 and mouse off (Q/Blizzard.lua:62-78). Reason they give: it is a managed right-side frame and structural calls break the world map. Contract check: the frame inherits the right-managed template (UI/.../Blizzard_ObjectiveTracker.xml:3) and the managed container re-lays and calls `ObjectiveTrackerFrame:UpdateHeight()` when a managed frame is added or removed (UI/.../ManagedFrameSystem.lua:46-55, 93-105).
- A static test forbids those structural calls anywhere in the addon (tests/test_guards.lua:36-47, rule "tracker-structural").
- Off switch read from the saved variable at load (83-90); a list of clashing tracker addons (28-35); a watchdog that re-mutes and names the addon that showed the frame again (110-140); the names are registered with their taint log (43-47; Taint.lua:17-20).
- UNVERIFIED in game: whether the replaced methods taint the manager's later runs in a way that matters. Their changelog and guard test say it holds.

##### 2.2 Quest item buttons usable in combat
- Own buttons from `SecureActionButtonTemplate` on a full-screen holder that is a child of UIParent; each button is anchored to UIParent's bottom-left in screen coordinates and never to a tracker row, so the list stays unprotected (Q/Items.lua:1-7, 34-38, 57-60, 264-266).
- Attributes type item, item "item:<id>" (210-211); both click edges registered (60); the chat-link modifier gets an empty type and a post-click inserts the link (212-219, 78-83).
- Every placement, attribute change, show or hide goes through `DUI.AfterCombat` (193-197; Core.lua:776-794). In combat only cooldown, range tint and alpha change (303-335); a button that is no longer wanted gets alpha 0, not Hide (351-362). A secret cooldown value skips the sweep (311-314; Core.lua:564-566).
- A 0.2 s ticker runs only while a button is wanted (339-347). Positions are cached to skip no-op moves (48-55, 260-270).
- The tracker holds a layout that would move item buttons until combat ends and replays it on PLAYER_REGEN_ENABLED (Q/Tracker.lua:585-605, 711); row order is frozen in combat (175-178, 632-642).

##### 2.3 Tracker event flow
- Events registered at Q/Tracker.lua:24-30. A burst of QUEST_LOG_UPDATE waits 0.15 s, 0.5 s in combat (32, 679-707); at most one render a frame (692-707).
- Pipeline: snapshot, build layout, compare with the last one and skip when equal (568-574), else diff (607-628). Measure cache for text heights (360-433).
- Tickers: 0.1 s hover (1501-1504), 1 s timers (1505), 5 s nearest-quest (1506, 257-273). All game reads are pcall-wrapped (Q/Data.lua:21-26); player position cached with a 1 s recheck (280-319).
- Own movers, not Edit Mode (1458-1462).

##### 2.4 Where quest locations come from
- From the separate **QuestieDB** addon, asked for contract 1 through `LibQuestieDB.RequireContract`, never bundled (Q/Spots.lua:1-8, 30-41). Area to map by its zone table (44-61). Objectives matched by type and order (156-198). Caches per quest (143-152). Turn-in places (263-326).
- The game's own `C_QuestLog.GetQuestsOnMap` is the second source for the marker pin (Q/Route.lua:69-80).
- They dropped their own map pins in favour of Questie's (CHANGELOG.md:2408, 2508) and only resize Questie's icons by size and hit insets with one `hooksecurefunc` (Q/QuestieBridge.lua:1-35, 55-163, 173-184).

##### 2.5 Waypoint and arrow
- Waypoint: `C_Map.SetUserWaypoint` on the nearest objective, 2 s ticker (Q/Route.lua:16, 275); arrive at 20 yd, leave at 150 yd (18-19, 203-207, 247-252). **The waypoint is only written while the world map is closed**; a change that comes while it is open waits for the map's OnHide (119-146, HookScript at 140). Reason given: a waypoint written from addon code while the map is open taints the map. Smart routing was dropped (9-10).
- Arrow (off by default): bearing from the map-position difference scaled by the map's size, then the facing is subtracted (Q/Arrow.lua:85-98, 373-380); no arrow when the map size is unknown (86-90). OnUpdate every frame while it has a target, with eased rotation; the target is picked again every 1 s and 0.25 s after a log change (360-365, 430-434). **The OnUpdate script removes itself when there is no target** and three events wake it (407-418, 477-487). Sticky target and rest hysteresis against flicker (154-178, 207, 384-386). Distance text cached (341-347). Fades in combat (388). Straight line, same map only (214, 375).
- Marker (off by default): moves along the game's navigation frame each frame, hides the game's pieces by alpha, and gives way for the whole session on any refusal or secret (Q/Nav.lua:16-23, 83-121, 232-235, 390-485).

##### 2.6 Auto accept and turn-in
- Events at QoL/Quests.lua:131-135. Paused by Shift **or combat** (14-18). Skips PvP-flagging quests (39). Auto-accepted quests are only acknowledged (41-42). Skips when money is asked (29-33, 49). Completes when completable (50). Takes the reward only with at most one choice and **waits when the log says choices exist but the panel has not loaded them** (59-68). Greeting panel: completed first, then the first available (71-83, 119-125).
- No per-quest safety rules: no escort, group-start or item-quest check.
- Gossip: exactly one service option, not a chat icon, no quests present, once per talk (QoL/Gossip.lua:16, 30-52).

##### 2.7 Journal next to the map
- An overlay in an own UIParent holder that follows `QuestMapFrame`; it is not a child of the map (Q/Journal.lua:1-10). It follows through HookScript OnShow/OnHide on the world map and one `hooksecurefunc("UpdateUIPanelPositions")` (1594-1604). Game pieces are only made transparent (1343-1373). Events only while shown (1648-1670).
- It never calls `QuestMapFrame_OpenToQuestDetails`; the wanted quest is resolved in its own OnShow (1221-1248). Clicks open the map with `C_Map.OpenWorldMap` only (Q/Clicks.lua:7-8, 61-69).

##### 2.8 Taint rules they hold themselves to
- "Do not hook game frames" (CONTRIBUTING.md:68-70). Guard rules: tracker-structural, quest-marker-show, load-game-addon, open-chat, static-popup, special-frames, tooltip-hook, mouseisover (tests/test_guards.lua rule list).
- Progress messages: they claim the message type in `BLACK_LISTED_MESSAGE_TYPES` by writing true and removing with nil (Q/Progress.lua:1-16, 58-67; Core.lua:663-717). The table exists in the client (UI/.../Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua:77, 105, 134). The event they listen to: UNVERIFIED.

##### 2.9 Settings and option rows
- Defaults in one table (Q/Defaults.lua:14-112): tracker on (45), marker off (65), arrow off (70).
- Options are data: pages, groups, items with type, key, label, description and `disabled`/`hidden` functions (Q/Options.lua:56-302), helper factories (28-46), rows with get/set (131-140); rule in CONTRIBUTING.md:98-104.

### Info panel: XP bar, meters, threat, minimap, data texts

##### 2.1 Damage meter data source: the client API, no combat log
- Source is `C_DamageMeter` only. Session list: `GetAvailableCombatSessions` (Meter.lua:416-419). Rows: `GetCombatSessionFromType` for current/overall, `GetCombatSessionFromID` for a picked earlier fight (Meter.lua:602-619). Per-player spells: `GetCombatSessionSourceFromType/FromID` (Breakdown.lua:60-76). Length: `GetSessionDurationSeconds` (Meter.lua:629-634). Reset: `ResetAllCombatSessions` (Meter.lua:375-382). No COMBAT_LOG_EVENT parsing anywhere in the module (grep of RegisterEvent, section 2.5).
- The game's own meter window is switched off through the CVar `damageMeterEnabled`, written only when not already "0" (Meter.lua:1171-1175). CLIENT confirms the CVar: Blizzard_DamageMeter/DamageMeter.lua:1, Blizzard_EditMode/Shared/EditModeManager.xml:395.
- CLIENT contract (Blizzard_APIDocumentationGenerated/DamageMeterDocumentation.lua): the session getters are `SecretWhenInCombat` (:23, :41, :59, :79). Source fields: `sourceGUID` and `name` ConditionalSecret (:199, :201); `classFilename`, `isLocalPlayer`, `deathRecapID`, `classification` NeverSecret (:202, :206, :207, :209); `specIconID` SecretValue (:203). Enum values DamageDone 0, HealingDone 2, Deaths 9 (DamageMeterConstantsDocumentation.lua:102-111).

##### 2.2 Secret handling in the meter
- Rule stated at file head: amounts and names are passed to bar and text setters and never compared (Meter.lua:6-7). The row draw does exactly that: bar min/max from the first row's amount, value from each row, name via SetText, amount via SetFormattedText (Meter.lua:863-879).
- Sorting: none of their own. Rows are drawn in the order the game returns (Meter.lua:807-813, 834-838). The top value for the bar scale is simply row 1's field (Meter.lua:812-814).
- Number shortening that works on secrets: the client's `AbbreviateNumbers` with a breakpoint table passed as options, including a tier at 0 so an early rate below 1 stays whole (Meter.lua:129-139, 161-175). Full format uses `BreakUpLargeNumbers` (Meter.lua:164-167). CLIENT: both accept secret arguments (LocalizationDocumentation.lua:26-28, 42-44); `CreateAbbreviateConfig` does not (:73-76), hence their fallback path (Meter.lua:142-154).
- Share percent and totals are computed only from plain numbers; in a fight they are left out (Meter.lua:225-236, 267-269).
- Repaint key: class token is plain, so row colours are repainted only when the class changes; a secret token repaints every time and is never compared (Meter.lua:364-370, 847-855).
- Identity across a fight: other players' GUIDs go secret and the game refuses a secret GUID as query input, so out of combat they snapshot a class(+spec) to GUID map and use it during the fight; two players sharing the key are marked ambiguous (Meter.lua:177-221). Own row uses `isLocalPlayer` (Meter.lua:189-190, 824-825). Mobs use the plain creature ID (Meter.lua:187-188).
- Rate: when total and length are plain they compute total/length themselves because the game's out-of-combat per-second value was observed wrong (Meter.lua:245-254).
- Header total in combat: width of a secret text is itself secret, so room is measured once on a stand-in plain number (MeterHeader.lua:176-216).
- Report: refuses in combat (Report.lua:89), and again if any amount or name is still secret (Report.lua:97-100).
- Death log: waits if any field of any event is secret (DeathLog.lua:53-58).

##### 2.3 Threat source
- `UnitDetailedThreatSituation(unit, mob)` per group unit, inside pcall (ThreatMeter.lua:216-225). CLIENT: `SecretWhenUnitThreatValuesRestricted` (UnitDocumentation.lua:1086-1090).
- Secrecy decided first by `C_Secrets.ShouldUnitThreatValuesBeSecret` (Threat.lua:36-43; CLIENT SecretPredicateAPIDocumentation.lua:415-418), then by testing each returned value (ThreatMeter.lua:219).
- Secret case: no sort by numbers; fixed order tanks by assigned role, then the player, then roster order; no pull line (ThreatMeter.lua:226-239, 257). The text is the scaled percent through SetFormattedText (ThreatView.lua:190, 220; Meter.lua:867).
- Plain case: sort by raw threat, keep the player in the list even when below the cut (ThreatMeter.lua:241-252); pull line from own value/scaled percent, else tank value times 1.1 (ThreatMeter.lua:258-271; Threat.lua:20-23).
- Mob choice: target, focus, or "smart" = target if attackable else target's target (ThreatMeter.lua:79-94). Player-controlled units are excluded as having no threat list (Threat.lua:48-52).
- Group unit list is cached and rebuilt only on roster change (ThreatMeter.lua:123-159); row tables are pooled (ThreatMeter.lua:175-182).

##### 2.4 Minimap: reparented and reshaped
- The game `Minimap` frame is reparented into the panel's map area, re-anchored and resized, and gets a mask texture: square, round, or fully transparent while faded out (Minimap.lua:1129-1134, 989-999).
- Every game frame they move goes through one `pin(frame, placeFn)` registry: placed now, again on OnShow (HookScript), and again one frame after EDIT_MODE_LAYOUTS_UPDATED, PLAYER_SPECIALIZATION_CHANGED, PLAYER_ENTERING_WORLD, UPDATE_PENDING_MAIL and Edit Mode closing (Minimap.lua:40-77). A protected frame in combat is deferred with `DUI.AfterCombat` (Minimap.lua:51-57; Core.lua:776-788).
- Six setters (`IsAt/PlaceAt/ParentTo/SizeTo/ScaleTo/LevelTo`) read the current state and do nothing when it already matches (Minimap.lua:80-117). Their comment gives the cause: a repeated write of parent, anchor, size or mask, with the same values, was seen to blank the map when the roster changed (Minimap.lua:1126-1128).
- `MinimapCluster` stays shown. It is moved under UIParent, made fully transparent and deaf to the mouse, and the rest of its children go under a hidden parent (Minimap.lua:1099-1110). Their comment gives the cause: with the cluster hidden, the map turned black in cities and in doorways.
- The map is never made partly transparent: it ignores parent alpha and is held at 1 or 0, because the client stops updating the picture while it is even slightly see-through (Minimap.lua:1001-1052).
- After each loading screen, once the map is visible and solid, the zoom is stepped to a neighbour level and back in the same frame, and once more 0.5 s later, to force a redraw (Minimap.lua:922-982).
- Quest/task/dig-site blob rings are set to scale 0 and alpha 0 once, because on a square map they show as a large circle (Minimap.lua:28-32, 1143-1152). CLIENT has these setters: MinimapFrameAPIDocumentation.lua:201, 261.
- Rotating minimap forces a round mask (Minimap.lua:16-18, 146-151); reacts to CVAR_UPDATE for rotateMinimap (Minimap.lua:918-920).
- Dungeon `HybridMinimap`: strata and level moved just under the map with fixed-strata toggled off and on around the write; its circle mask replaced (Minimap.lua:1059-1097).
- Global `GetMinimapShape` is defined at file load, whether or not their map is enabled (Minimap.lua:213-214).
- Durability frame: pulled out of the game's right-side column and anchored to an unnamed frame, because Edit Mode would save a named anchor that does not exist at next login; left alone once the player moved it in Edit Mode (Minimap.lua:612-644).

##### 2.5 Addon minimap buttons
- Not LibDBIcon's list. They scan children of `Minimap` and `MinimapBackdrop` (Drawer.lua:410-452). A child counts as a button if it wears the standard ring/disc texture, or has a `LibDBIcon10_` name, or is named, clickable and at least 20 wide; names matching pin patterns or ending in a digit are refused; hidden ones are skipped (Drawer.lua:114-129). Protected, forbidden and game-owned names are refused (Drawer.lua:93-101, 39-43).
- Map pins are excluded by asking every LibStub library for a `minimapPins` table and testing membership (Drawer.lua:71-91), because pin libraries are embedded under many names.
- Crowding guard: over 1000 children they do not call GetChildren (its results live on the Lua stack, ~8000 limit) and instead walk `EnumerateFrames` (Drawer.lua:414-452). Rescans are triggered by a changed child count, checked every 0.1 s, only when not crowded (Drawer.lua:426-435, 760-763).
- Taken buttons are reparented into a cell, strata set with the fixed-strata flag toggled, size forced (Drawer.lua:210-228), ring textures hidden, icon cropped, masks removed, the icon's `UpdateCoord` field replaced on the addon's texture (Drawer.lua:165-198), drag scripts replaced by reorder-in-strip (Drawer.lua:199-207).
- Only HookScript on OnShow/OnHide/OnEnter/OnLeave, with an explicit rule against method hooks (Drawer.lua:237-243).
- Addon compartment entries stay a separate menu, read from `AddonCompartmentFrame.registeredAddons`, and are invoked the way the game's menu would (Drawer.lua:246-266).

##### 2.6 Data texts: declaration, cadence, LDB
- Declared in one table `DT.TEXTS`, key to { name, events, unitEvents, poll, text(), count(), tip, click, opens, over, wheel, right, onEvent, icon/iconOf } (DataTexts.lua:1385-1460). `text()` returns a long form with label and a short form without (DataTexts.lua:1385-1387); labels drop when the strip is narrow (DataTexts.lua:19).
- Only slotted texts register events: one private event frame per strip, an event-to-keys map, rebuilt only when the set of slotted keys changes (DataTexts.lua:2274-2286, 2329-2338, 2367-2378). Events that the client lacks are tolerated by pcall (DataTexts.lua:2371).
- Polling: one 0.5 s ticker per strip, running only if a slotted text has `poll = true` (DataTexts.lua:20, 2289-2297, 2365, 2380). Polled built-ins: fps/latency, time, coords, XP/hour, played, speed, hearthstone.
- Opening game windows without taint: a secure button is laid over the hovered text out of combat and runs `/click <game micro button>`, so the game opens its own window as a hardware click (DataTexts.lua:1102-1137). Guild window only ever through that path (DataTexts.lua:1072-1099).
- Stats that go secret in combat keep showing the last plain value (DataTexts.lua:1140-1146).
- LibDataBroker: library looked up via LibStub, never shipped (Broker.lua:21-25). Existing objects iterated, then callbacks for created objects and attribute changes (Broker.lua:136-146). Attribute changes are batched for 0.1 s and redraw only slotted keys (Broker.lua:115-131). Secret text/value from an object is ignored (Broker.lua:27-31). Object tooltip and click are forwarded (Broker.lua:57-99).

##### 2.7 Event flow and timers (THEIRS)
Events (via the core dispatcher `DUI.RegisterEvent`, Core.lua:517-529, which pcalls registration):
- Meter: PLAYER_REGEN_DISABLED/ENABLED, GROUP_ROSTER_UPDATE, DAMAGE_METER_COMBAT_SESSION_UPDATED, DAMAGE_METER_CURRENT_SESSION_UPDATED, DAMAGE_METER_RESET (Meter.lua:466-491); PLAYER_ENTERING_WORLD for the instance rule (Meter.lua:1097); PLAYER_TARGET_CHANGED for threat mode (Meter.lua:1144). CLIENT lists the three DAMAGE_METER events (DamageMeterDocumentation.lua:135, 146, 152).
- Threat: PLAYER_REGEN_*, GROUP_ROSTER_UPDATE, PLAYER_ENTERING_WORLD, PLAYER_TARGET_CHANGED (ThreatMeter.lua:728-736); cache reset on role/roster/talent events (Threat.lua:150-154).
- Minimap: place events (Minimap.lua:46-47, 71), zone events (Minimap.lua:498, 511-512), CVAR_UPDATE (918), LOADING_SCREEN_DISABLED (982), ADDON_LOADED for the hybrid map (1095).
- XP: PLAYER_XP_UPDATE, UPDATE_EXHAUSTION, PLAYER_LEVEL_UP, UPDATE_FACTION, PLAYER_ENTERING_WORLD, PLAYER_UPDATE_RESTING (XPBar.lua:236-244); QUEST_LOG_UPDATE coalesced to once per frame with `DUI.Soon` (XPBar.lua:245-250; Core.lua:591-602).

What runs while idle:
- Meter ticker 0.25 s, always on; draws only when dirty or in combat, and only if the area is visible (Meter.lua:22, 496-499, 779-781, 804-806).
- Threat ticker 0.2 s, always on; draws only while slid out (ThreatMeter.lua:24, 745-754).
- Drawer watch 0.1 s (Drawer.lua:24, 873) and map button watch 0.1 s (Minimap.lua:698, 1207-1208); both return early at rest (Drawer.lua:765-767).
- Clock ticker 1 s only while clock or fps shows (Minimap.lua:600-610). Coords ticker 0.2 s only while coords on, and writes only on change (Minimap.lua:374, 426-456).
- Data text poll 0.5 s only with a polled text slotted (DataTexts.lua:2289-2297).
- Panel hover OnUpdate, the one idle OnUpdate allowed for this module by tests/test_lag.lua:23 (Panel.lua:104).
- Conditional OnUpdates that remove themselves: compass N while rotating (Minimap.lua:199-204), fps tooltip follow (345-349), meter hover watch (Meter.lua:1037-1058), XP orbs (XPOrbs.lua:307, 435, 587), drawer animation and drag (Drawer.lua:533-559, 683-731).

##### 2.8 WorldWatch (core): what it watches
A session recorder for a "nameplates stop drawing" bug, plus a `/dui worldtest` command. Nothing to do with the minimap.
- 1 s ticker from PLAYER_LOGIN (WorldWatch.lua:26, 132-136): a late tick (2 s or more) is logged as a stall, skipped across loading screens (92-103, 126-127); frame rate reaching the background fps cap and leaving it (79-88, 104-119); Lua memory and font object count every 300 s, 12 samples kept (28-29, 73-77, 120-123).
- GX_RESTARTED counted (128-131). Total frame count via `EnumerateFrames` once 60 s after login and when a report is built (61-71, 135).
- Its lines are appended to the plate report by wrapping `R.World` (164-173).
- worldtest: five squares on UIParent / WorldFrame layers, a screenshot, UIParent hidden for 1.5 s, second screenshot, report text (176-366). Refuses in combat (317) and re-shows UIParent through `DUI.AfterCombat` if a fight started (306-313).

##### 2.9 Taint avoidance, hooks, combat lockdown (THEIRS)
- Rule (CONTRIBUTING.md:60-62): method hooks through hooksecurefunc on the client's objects are not allowed; their stated reason is that on this client such a hook disturbs protected calls the client makes itself, and events are to be used. The same note appears at Minimap.lua:43-45, Drawer.lua:237-239 and XPBar.lua:663-665. The module has one hooksecurefunc, on a holder they made themselves (Panel.lua:1206).
- HookScript is used on game frames: OnShow of each pinned frame (Minimap.lua:67), EditModeManagerFrame OnHide (Minimap.lua:74), DurabilityFrame OnHide (Minimap.lua:680), game status bars OnShow to re-hide (XPBar.lua:667-676), calendar/tracking buttons (Minimap.lua:790-792, 843-844).
- No field is stored on game buttons: looks are kept in a side table keyed by frame (Minimap.lua:690-703). Exception: they overwrite `icon.UpdateCoord` on other addons' button icons (Drawer.lua:194-197).
- Hiding game frames: `Panel.Park` reparents under a hidden frame (Panel.lua:40-48); used for zoom buttons, decor, calendar/tracking when switched off, compartment (Minimap.lua:1181-1183, 1215-1217, 1223-1224). Game XP bars are hidden with Hide plus an OnShow re-hide (XPBar.lua:667-676).
- No UIPanelWindows, UISpecialFrames, ShowUIPanel or HideUIPanel in the module (grep, no hits). tests/test_guards.lua has a "special-frames" rule (:81) and tests/test_panel_taint.lua:388 scans shipped files for panel-manager calls on game windows.
- Game quest tracker: position only through Edit Mode layout data, never moved, reparented or hidden (Tracker.lua:4-9).
- Combat lockdown: `InCombatLockdown() and frame:IsProtected()` then `DUI.AfterCombat(fn, key)`, a keyed queue where a newer fn replaces the older under the same key (Minimap.lua:51-57, 906-908, 993-996, 1067-1070; Core.lua:776-788). Own flags `Panel.inCombat` / `TM.inCombat` are set from the REGEN events because lockdown starts just after PLAYER_REGEN_DISABLED (Panel.lua:1231-1238; ThreatMeter.lua:720-727; Meter.lua:538-540). Mouse enable on their own meter frames is changed in combat (Meter.lua:1150-1167).
- Errors are isolated per meter: each tick call goes through `DUI.SafeCall` so one failing window cannot stop the ticker (Meter.lua:494-499; ThreatMeter.lua:742-754).

##### 2.10 Settings and options (THEIRS)
- Defaults: one nested table per module in Defaults.lua (Defaults.lua:19-148), read and written by path with `DUI:Get/Set(scope, "a.b.c")` (CONTRIBUTING.md:79). Per-window defaults come from a metatable `__index` that returns a template (Defaults.lua:74-79, 88-91). Profile upgrades are registered functions with a done-flag (Defaults.lua:150-165, 177-196).
- Options: rows are plain tables in Options.lua / MeterOptions.lua with type, key, label, desc and optional `disabled(get)`, `hidden(get)`, `since`, `choices()` (Options.lua:45-50, 59-68); the options window draws them and search indexes them (CONTRIBUTING.md:82-85).
- No reference to DUI.Health in Meter.lua, MeterFrame.lua, ThreatMeter.lua, ThreatView.lua, Breakdown.lua, BreakdownWindow.lua, Summary.lua (grep). The death log takes max health from C_DeathRecap (DeathLog.lua:51-52), not from Health.lua.

### Quality of life

**Module shape.** Each file appends a table to `ns.features` with `Enable(mod)` and `Refresh(mod)`; Module.lua:8-25 registers one module "QoL" and fans OnEnable/OnSettingChanged out to all features. Every feature is always wired; each handler starts with its own setting check (e.g. Loot.lua:18, Gossip.lua:37, Quests.lua:20-22). There is no per-feature unregister: the shared event frame cannot unregister (Errors.lua:74-75, ErrorText.lua:246-247; Core.lua:517-532).

**Events / idle cost.** All via `DUI.RegisterEvent` (one core frame, Core.lua:517). OnUpdate only while something shows:
- Flight: a parentless driver frame, shown only with a pending/active/resumed flight; line every frame, text every 0.1 s (Flight.lua:897-915, TICK Flight.lua:35). Parentless on purpose so landing is seen with the UI hidden (Flight.lua:905-906).
- LevelUp: every-frame check only while EventToastManagerFrame is shown (LevelUp.lua:281-287).
- LootFeed: OnUpdate set when rows exist, cleared in log mode when idle (LootFeed.lua:700, 863).
- Battleground: OnUpdate self-removes when nothing ticks; 1 re-check ticker while bases are contested (Battleground.lua:908, 923-927).
- Afk, Campfire, LastLight, Fishing scene, CursorRing: OnUpdate on a frame that is hidden when idle (Afk.lua:438, Campfire.lua:16/294, LastLight.lua:14/164, Fishing.lua:468, CursorRing.lua:11/277/403).
- tests/test_lag.lua:3-28 enforces this: any new idle OnUpdate fails unless listed; none of the QoL files is on its DRIVERS list (test_lag.lua:14-25).

**Protected actions and taint.**
- Fast loot: plain `LootSlot(i)` in an event handler, no hook, no frame touched (Loot.lua:24). Same as ours.
- Delete fill: `hooksecurefunc("StaticPopup_Show")` (global function, not a frame method), then finds the visible dialog and calls SetText on its edit box (Delete.lua:12-42, 48). It never calls the confirm API: their own guard forbids `ConfirmDeleteItem(` and addon-run `StaticPopup_Show(` because both tainted the game's popups (tests/test_guards.lua "confirm-delete-item" and "static-popup" rules, lines ~63-76 of the RULES table).
- Flight map: post-hooks on globals `TakeTaxiNode`, `TaxiRequestEarlyLanding`, `TaxiNodeOnButtonEnter` (Flight.lua:1001, 1122, 1126). Never clicks the map; the land-early button calls `TaxiRequestEarlyLanding()` from its own widget click (Flight.lua:1108-1111, 411-412). Tooltip: AddLine + Show on GameTooltip inside the post-hook (Flight.lua:983-994).
- Tracking: `C_Minimap.SetTracking(i, true)` by index found from spell id, 1 s after arrival, through AfterCombat, then a 2 s "settle" before changes count as the player's (Tracking.lua:57-76). No menu frame is touched.
- Trainer: creates its own button parented to ClassTrainerFrame from the game's UIPanelButtonTemplate, anchored to the game's Train button (Trainer.lua:109-126). Skips: non-NPC window (Beast Training) and pet trainers (Trainer.lua:23-31), new professions and non-number/secret costs (Trainer.lua:47-51), anything already asked this run (Trainer.lua:12-14, 44, 84).
- Error text: no hook and no UnregisterEvent. Writes type ids into the game's global `BLACK_LISTED_MESSAGE_TYPES` through a claim registry (Core.lua:673-733); removes its own entries instead of writing false (Core.lua:692-696). Client contract: UIErrorsMixin:ShouldDisplayMessageType reads that table (wow-ui-source-forever Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua:133-136; Forever's override list at Camelot/UIErrorsFrameOverrides.lua:1-3). Suppressed sound mirrors UIErrorsFrame:GetMessagesSuppressed (Core.lua:737-740).
- Zone title: SetAlpha(0) on the game's four zone FontStrings (ZoneTitle.lua:48, 490-496; they exist as named strings in Blizzard_FrameXML/Mainline/ZoneText.xml:11-44). No Hide, no reparent.
- LevelUp: HookScript OnShow/OnHide on EventToastManagerFrame and SetAlpha/EnableMouse on it (LevelUp.lua:246-256, 266-277). This is a frame-script hook plus a property write on a game frame — the exception to their own "don't hook the game's frames" rule (CONTRIBUTING.md:60-62).
- AFK: hides the UI only through UIParent alpha via a core fade helper (Afk.lua:476-483), never in combat or restricted content (Afk.lua:63-67), leaves on PLAYER_REGEN_DISABLED and every frame re-checks lockdown (Afk.lua:443, 555).
- Fishing click: SecureActionButtonTemplate button, attributes set and `SetOverrideBindingClick` on GLOBAL_MOUSE_DOWN out of combat only; binding dropped after 0.2 s, on PostClick, and on PLAYER_REGEN_DISABLED (Fishing.lua:209-262, 1044-1045).
- Battleground shift-click: a SecureActionButtonTemplate macro button laid over a chip while Shift is held, out of combat only; removed on PLAYER_REGEN_DISABLED (Battleground.lua:404-464).
- No UISpecialFrames, no UIPanelWindows, no SetParent of game frames anywhere in DaylightUI_QoL (grep over all files: no hit for those names).

**Secret values.** One helper `DUI.IsSecret` (Core.lua:564-566). Pattern: identify by type id / spell id, never by text. Errors.lua:52-53 drops a secret error type; ErrorText.lua:162, 197-200 draws secret text but never uses it as a key; Trainer.lua:49 refuses a secret cost; Fishing.lua:156-166, 184, 191 check GUID/name/alpha/channel id; CursorRing feeds duration objects to Cooldown widgets instead of doing math (CursorRing.lua:5-9, header).

**Combat lockdown.** `DUI.AfterCombat(fn, key)` runs now when out of combat, else queues, keyed replace (Core.lua:776-794). `DUI.Restricted()` = lockdown or an addon-restriction state (Core.lua:814-816). QoL uses it for every CVar write (Defaults.lua:71, Sparkles.lua:66, Camera.lua:79), tracking (Tracking.lua:63), fishing disarm (Fishing.lua:211-213). Quests/Gossip simply do nothing in combat or with Shift (Quests.lua:14-18, Gossip.lua:18-22).

**CVars.** Keep/give-back store per account: `KeepCVar`, `GiveBackCVar`, `OwnCVar` (Defaults.lua:10-44). Rules: write only when the value differs (Tutorials.lua:23-25, Sparkles.lua:39-41); act only on a setting change or at login while on, so an untouched switch never writes (Tutorials.lua:32-37, Camera.lua:82-88); a value the player changed by hand while held becomes theirs (Sparkles.lua:78-92).

**Settings / options.** One flat defaults table (Defaults.lua:88-209, ~120 keys for this module). Options are data rows `{ type, key, label, desc, disabled = fn(get), since }` grouped in labelled cards (Options.lua:251-298); helpers generate look/font/fade row sets (Options.lua:14, 28, 38, 81). Movers registered per visual (Flight.lua:420, 649; LootFeed.lua:1001; LevelUp.lua:104; ZoneTitle.lua:128; RepBanner.lua:97; Afk.lua:322; LastLight.lua:199; Battleground.lua:943, 1117). Test-mode samples and `/dui <name>` previews per visual (Flight.lua:1145-1149, ZoneTitle.lua:478-482).

**Flight time model.** Three sources: own last flight per route key (ids, per account: Flight.lua:99-104, 128-136), a shipped table of direct-path seconds keyed by node-id pairs (FlightPaths.lua:1-8), summed over the hops the open taxi map reports (`GetNumRoutes`/`TaxiGetNodeSlot`: Flight.lua:152-164, 208-227), else a shortest-path search over the table as a floor (Flight.lua:170-201). Guards on learned times: TRUST 25 %, AGREE 2 flights, MIN_LEARN 5 s (Flight.lua:37-39) with a separate "doubts" store (Flight.lua:106-113). Mid-flight /reload and login resume from a per-character saved record (Flight.lua:115-120, 1035-1071). Special case table for flights started from gossip (Flight.lua:54-64, 1017-1027).

### Skins and the world map

##### 2.1 Engine contract
- A skin is a table with a key and an apply function; optional load-on-demand addon name, pack, skip predicate (Engine.lua:23-27, header 1-9).
- Engine.Try runs a skin once when: enabled, not done, its addon is loaded, skip() is false. It marks it done and calls apply through the combat deferral helper; apply returning false clears "done" so it is retried (Engine.lua:73-85).
- Start: try every skin at enable, then on every ADDON_LOADED try the skins for that addon plus any still not done (Engine.lua:285-297). So "window not there yet" needs no special code: return false and wait for the next addon load.
- Engine.Window is the declarative form: frame path, strip/hide path lists, light depth, auto options, watch flag, after callback, combat flag (Engine.lua:144-158, 197-271). It dresses once, then hooks the window's own OnShow to run a second pass now and one more next frame (Engine.lua:264-267). The repeat pass visits only shown parts (Engine.lua:172-185), runs at most once per frame (Engine.lua:236-242), and the next-frame pass is skipped when a cheap structural fingerprint is unchanged (Engine.lua:240, Kit.lua:2490-2504).
- In combat the repeat pass is queued for the end of the fight unless the skin says combat-safe and the frame is not protected (Engine.lua:229-233). The game menu is declared that way (Packs/System.lua:111).
- Engine.Refresh applies skins just switched on; switching off needs a reload because art is never restored (Engine.lua:395-400).
- Third-party skins: errors are caught, the skin is disabled, the addon named once in chat (Engine.lua:46-68). First-party errors go to the error handler (Engine.lua:48-51).
- Addon pack declaration: Engine.AddonSwitch(spec) for the option, Engine.Register with thirdParty/switch/label, hooks wrapped in Engine.Safe (Packs/Addons/Questie.lua:14-42). Baganator uses the addon's public skin listener instead of hooks (Packs/Addons/Baganator.lua:86-97).

##### 2.2 Stripping game art
- Alpha 0, never Hide, on every texture region plus a fixed list of art keys and name suffixes (Kit.lua:41-45, 292-294, 327-345).
- For art the game fades back in: a fully transparent mask texture added to the region, one mask per owner frame; no hook (Kit.lua:296-320). Fallback to alpha when the region has no mask slot left.
- All per-object state is in weak-keyed tables; a "once" guard per operation also refuses forbidden frames (Kit.lua:47-61). Header claim: no fields written on game frames (Kit.lua:11-13).
- Borders for controls are textures created on the control itself (four edges plus a background), not a child frame (Kit.lua:195-207).

##### 2.3 Hooks on game frames despite the CONTRIBUTING ban
The ban text covers only method hooks: hooksecurefunc(frame, "Method") (T:CONTRIBUTING.md:60-62). The guard test matches only the three-argument form and the pcall-wrapped form, not the global two-argument form and not HookScript (T:tests/test_guards.lua:235-246).
- Method hook on a game object in Skins: exactly one site, a texture's SetTexCoord/SetTexture/SetAtlas to keep an icon crop (Kit.lua:1620-1623). Allow-listed as a KEEP (T:tests/guards_allow.lua:91).
- Other allow-listed game-object method hooks are outside Skins: totem text, Cooldown Manager items, chat AddMessage, controller bars, tooltip Show/SetShown/SetAlpha (guards_allow.lua:14-32, 85-92). All other Skins entries are other addons' own tables (guards_allow.lua:41-82).
- Global function post-hooks are used freely: PanelTemplates_SelectTab/DeselectTab (Kit.lua:1707-1710), SetItemButtonBorder/BorderVertexColor/Quality (Kit.lua:1972-1974), MoneyFrame_Update (Kit.lua:2052), ShowUIPanel/HideUIPanel/UpdateUIPanelPositions (WindowMove.lua:187-189, MapMove.lua:334-336, WindowScale.lua:154-156), NavBar_AddButton, QuestMapFrame_ShowQuestDetails, QuestInfo_Display, QuestLogQuests_Update (Packs/System.lua:1334-1357), GroupLootContainer_AddFrame/Update, AlertFrame_ShowNewAlert (Packs/System.lua:728-729, 833; Rolls/Stack.lua:627-634), paper doll and inspect slot updates (Packs/Game/Character.lua:138-141, Inspect.lua:33).
- HookScript on game frames is everywhere: window OnShow/OnHide (Engine.lua:264; Kit.lua:750, 772, 776), button OnEnter/OnLeave/OnMouseDown/OnMouseUp/OnEnable/OnDisable (Kit.lua:960-990), map OnShow (MapMove.lua:320, MapPins.lua:353, MapReveal.lua:162), a map label's OnUpdate (MapLevels.lua:168), a quest blob pin's OnUpdate (MapPins.lua:411), wheel on every UI panel (WindowScale.lua:127-131).
- Their own rule about where a script may sit: a script on a piece inside a game window runs inside the game's call that shows/hides/enables that window, ahead of the window's own OnShow, and they report it left the rest of that call tainted (Kit.lua:736-739, 1020-1029; MapPins.lua:350-352; MapMove.lua:331-333; T:tests/test_mapopen.lua:4-10). Their answer:
  - react only from the window's own OnShow/OnHide hook, which runs after the game's;
  - "quiet" controls for windows opened by game code (popups, world map): only OnEnter/OnLeave are hooked on the control; pressed/disabled looks are polled every frame while the host window is shown (Kit.lua:1030-1057; world map use at Packs/System.lua:1303-1328).
- Lists: rows are followed through the ScrollBox's own callback registry (update event, coalesced to next frame, and per-row init), not a hook on Update (Kit.lua:2126-2182). Contract checked: the list fires that event at C:Blizzard_SharedXML/Shared/Scroll/ScrollBox.lua:795 and 744, and the registry calls listeners through securecallfunction (C:Blizzard_SharedXMLBase/CallbackRegistry.lua:201-210).
- Menus: EventRegistry "MenuProxy.OnShow" only records the frame; dressing happens from a timer (Packs/System.lua:1379-1385). Contract checked: C:Blizzard_Menu/Menu.lua:1848.
- Writes fields on game objects despite the Kit claim: Escape-menu button layoutIndex/topPadding (T:GameMenu.lua:120-122); reads via rawget elsewhere.

##### 2.4 Movable and scalable windows without touching panel layout
- No UIPanelWindows edits, no UISpecialFrames, no reparenting, no SetUserPlaced persistence. A drag strip (own child frame, lifted frame level) calls StartMoving on the window, then clears user-placed and saves top-left in UIParent units (WindowMove.lua:132-157).
- The game re-docks panels, so the saved spot is re-applied after each ShowUIPanel/HideUIPanel/UpdateUIPanelPositions post-hook and on the window's OnShow, now and next frame (WindowMove.lua:159-169, 187-189).
- The game's own anchor is remembered for right-click restore (WindowMove.lua:95-97, 118-126).
- Protected window in combat: skip, queue (WindowMove.lua:73-75, 91-94).
- Scale: EnableMouseWheel + OnMouseWheel hook with Ctrl; SetScale out of combat only; clamp to the largest scale that fits, read from the panel's layout attributes; re-apply after UpdateUIPanelPositions and UI_SCALE_CHANGED (WindowScale.lua:61-107, 123-169).
- Escape for their own windows goes through one helper; a guard rule forbids other UISpecialFrames inserts (tests/test_guards.lua:77-82).

##### 2.5 World map
- Move/scale: same pattern as windows; additionally EventRegistry "WorldMapMaximized"/"WorldMapMinimized" with a next-frame re-apply, because these fire before the game sets its size (MapMove.lua:337-344; contract C:Blizzard_WorldMap/Blizzard_WorldMap.lua:42, 55, 62, 71). Maximized map is left at the game's size and scale 1 (MapMove.lua:201-207).
- Grip: SetScale from cursor distance, OnUpdate only while the button is held (MapMove.lua:236-244, 261-277). The grip is reparented to a holder outside the map when a covering panel shows, because the map is a frame-buffered frame and nothing inside can draw above a frame outside (MapMove.lua:165-179; contract C:Blizzard_WorldMap/Blizzard_WorldMap.xml:67).
- Slim top row: re-anchors the map's own NavBar and ScrollContainer and sets the window height on every layout (MapMove.lua:98-163). This writes anchors on game frames inside a possibly protected window; guarded by the combat check in Apply (MapMove.lua:189-199).
- Fog reveal: no data provider, no pin. One own frame parented to the map canvas child, frame level one below the game's exploration layer read from the map's level table (MapReveal.lua:54-59, 152-158). Draws every overlay piece from a generated table minus the pieces C_MapExplorationInfo reports as explored, tiled the way the game tiles explored art (MapReveal.lua:62-72, 98-150). Redraw on the map's OnShow hook, EventRegistry "MapCanvas.MapSet" (contract C:Blizzard_MapCanvas/MapCanvas_ScrollContainerMixin.lua:460) and MAP_EXPLORATION_UPDATED (MapReveal.lua:162-174). Texture pool reused (MapReveal.lua:82-91). Data: generated file keyed by map id (MapRevealData.lua:1-3); the generator named in the header is not in the repository (checked: T:tools/make_mapdata.py absent).
- Extra pins: same overlay idea, own frame pool, not AcquirePin (MapPins.lua:279-298, 343-349). Positions from world coordinates through C_Map.GetMapPosFromWorldPos, cached per map (MapPins.lua:123-131, 161-194). Hover only: click disabled so the map keeps clicks (MapPins.lua:289-294); mouse motion released while a waypoint is being placed (MapPins.lua:259-277). Pins keep screen size by inverse canvas scale; because zoom has no callback, an OnUpdate on the overlay compares canvas width/scale every frame while the map is shown (MapPins.lua:302-314, 362-367). Hidden when all pin kinds are off (MapPins.lua:376-377).
- Dungeon entrances: their comment says the encounter-journal entrance API returns nothing for Forever's new dungeons, so those come from a hand list (MapPins.lua:71-76).
- Zone levels: finds the area label through the map's data provider set (read only) and hooks the label's OnUpdate to rewrite its text (MapLevels.lua:154-171).

##### 2.6 Group loot rolls
Replaced, with skinning as fallback. The game's popups keep running at alpha 0 with the mouse disabled on every part, re-applied each time the game lays them out (Rolls/Stack.lua:54-80, 100-106, 627-632). Own cards are fed by START_LOOT_ROLL, CANCEL_LOOT_ROLL, CONFIRM_LOOT_ROLL, CANCEL_ALL_LOOT_ROLLS, GROUP_LEFT, GROUP_ROSTER_UPDATE, MAIN_SPEC_NEED_ROLL, LOOT_HISTORY_UPDATE_DROP, CHAT_MSG_LOOT (Rolls/Data.lua:642-668) and call RollOnLoot directly (Rolls/Card.lua:75-76). If the cards fail to draw, the game popups get alpha and mouse back (Rolls/Stack.lua:84-98). Controller UI on: stand down (Rolls/Stack.lua:17-25). With the own window off, the popups are skinned in place (Packs/System.lua:716-742).

##### 2.7 Secret values, combat, idle cost, settings, options
- Secrets: sizes/colours/text are checked with the secret test before any comparison or math (Kit.lua:414, 535, 1152, 1340, 1942, 1958, 2217-2228, 2356; WindowScale.lua:78; MapPins.lua:391-393; Rolls/Data.lua:26-29). Frames are checked for IsForbidden only; they do not check secret anchor aspects in Skins (grep HasAnySecretAspect: only T:Style.lua:4645).
- Combat: DUI.AfterCombat(fn, key) runs at once out of combat, else queues with key-based replacement (T:Core.lua:776-788). Skins use it for apply (Engine.lua:77-84), repeat passes (Engine.lua:230-232), walks (Kit.lua:2388-2391), move/scale (WindowMove.lua:91-94, WindowScale.lua:137-140, MapMove.lua:189-199).
- OnUpdate inventory: quiet-control poll, every frame while a quiet host is shown (Kit.lua:1035-1039); checkbox poll at 0.1 s while a skinned checkbox is visible (Kit.lua:1309-1334, 1348-1357); walk coroutine driver, 300 frames per rendered frame, hidden when idle or in combat (Kit.lua:2378-2407); map pin zoom watch while the map is shown (MapPins.lua:364-367); label and blob OnUpdate hooks while the map is shown (MapLevels.lua:168, MapPins.lua:411); grip while held (MapMove.lua:268-274); roll stack only while a roll is up (Rolls/Stack.lua:550, 586); menu holder (Packs/System.lua:1803). Nothing runs with all windows closed.
- Settings: one defaults table per module (Defaults.lua:5-46); switches generated from a list and written into defaults (Defaults.lua:100-104); per-window spots and scales keyed by frame name (Defaults.lua:26-27). An upgrade function migrates old group switches (Defaults.lua:109-126).
- Options: rows are plain tables (type, key, label, desc, reload, disabled(get), hidden()) grouped into cards and pages; window switches are generated from the switch list (Options.lua:8-17, 126-175).

### Rebuilt windows A: window kit, Character, Book, Npc

##### 2.1 Park and follow (the core technique)
- Two holders, both children of UIParent: a hidden frame, and an "aside" frame that is shown but 1x1, alpha 0, scale 0.001, mouse off (Windows/Follow.lua:38-50).
- `park(def)`: for each followed frame that exists, is not shown, is not lent and is not left to the game: `SetParent(holder)` (Windows/Follow.lua:167-178). Runs through `DUI.AfterCombat`, so never in combat (Windows/Follow.lua:456).
- Show and hide scripts do not fire for a frame whose parent is hidden. So a single watcher runs an OnUpdate that reads `IsShown` of every followed frame on each rendered frame, unthrottled (Windows/Follow.lua:403-441), and on a difference calls the owning module's `changed(kind, shown, away)`.
- Character has its own older copy of the same idea with its own hidden holder and watcher (Character/Follow.lua:19-20, 227-230); it early-outs when shown state, page, parked and override are unchanged (Character/Follow.lua:208-211).
- Why aside instead of hidden: the trainer closes itself unless visible; the merchant and others end their session in OnHide (Windows/Follow.lua:17-21; Npc/Window.lua:48-52).
- "Away" detection: another addon moved, shrank or reparented a parked frame; theirs closes and leaves the game session open (Windows/Follow.lua:342-354).
- Lend / Hand / Reclaim / Hold / Unpark / Release: six state moves to give a frame back to the game and take it again (Windows/Follow.lua:261-337).
- Placement: their window is put where the game placed the parked frame, computed from its first anchor (Windows/Follow.lua:365-385); Character anchors to the parked CharacterFrame (Character/Window.lua:100-109).
- Panel width: they resize the parked frame itself so the game's panel manager makes room, and never write a `UIPanelLayout-*` attribute or UIPanelWindows entry (Windows/Follow.lua:71-98).

##### 2.2 What opens their window
- Nothing of theirs intercepts the open. The game's binding runs the game's toggle; the parked frame becomes shown; the poll sees it.
- Character: `hooksecurefunc("ToggleCharacter", Follow.Toggled)` only repairs state after "closed with X in combat, then key pressed" (Character/Follow.lua:117-123, 235-238).
- Book: EventRegistry callbacks for tab set, displayed spells changed, close (Book/Window.lua:457-462).
- Npc: an own event frame listens to the talk events and queues one fill on the next frame (Npc/Window.lua:788-797, 1382-1389). The fill is dropped unless the parked game frame is shown (Npc/Window.lua:779).
- Client contract checked: `ToggleCharacter(tab, onlyShow)` exists in Blizzard_UIPanels_Game/Camelot/CharacterFrame.lua:3, 13; UIPanelWindows entries for CharacterFrame, MerchantFrame, QuestFrame, GossipFrame at Blizzard_UIParentPanelManager/Mainline/UIPanelWindows.lua:9, 18, 23, 25 and for ClassTrainerFrame at Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua:13 (all under D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns).

##### 2.3 Closing and Escape
- Kit windows that do not follow a game frame: a 1x1 named stand-in frame is inserted in `UISpecialFrames`; shown while the window is open; its OnHide calls the window's close (Motion.lua:357-383; Windows/Frame.lua:541-546).
- Windows that follow a game frame pass `escape = false`: the game's Escape closes the game frame, the poll closes theirs (Book/Window.lua:428; Npc/Window.lua:1317; Windows/Frame.lua:538-540). A guard test enforces this (tests/test_guards.lua:502-521).
- Their X never calls HideUIPanel or the toggle. It calls plain `g:Hide()` (`Win.HideGame`, Windows/Follow.lua:187-192), refused in combat for a protected frame.
- Because a plain Hide leaves the panel manager believing the window is open, a secure button is floated over their X on hover that clicks the game's own CloseButton first (Windows/Follow.lua:217-257).
- Npc X ends the talk through the game's functions: CloseMerchant, CloseTrainer, C_GossipInfo.CloseGossip, CloseQuest (Npc/Window.lua:130-140). When the parked frame hides without the server ending the talk, they call the close function themselves, since a parked frame runs no OnHide (Npc/Window.lua:1010-1017).

##### 2.4 Protected actions from own frames
- Cast from the book, out of combat: one SecureActionButtonTemplate button, child of UIParent, one strata above the window, placed by screen coordinates over the hovered row, clipped to the scroll frame, never anchored to the row (Windows/Cast.lua:101-184). It forwards hover, drag, PreClick and PostClick (Windows/Cast.lua:111-146). It hides on PLAYER_REGEN_DISABLED (Windows/Cast.lua:199).
- Attributes: `type1 = "spell"` with the spell ID; pets through a macro text; a self-cast modifier prefix when it does not collide with link/pickup modifiers (Book/Cast.lua:20-42).
- Cast in combat (`fightBook`): a separate secure layer parented to UIParent with one secure cast button per spell row, laid out before combat and re-checked on PLAYER_REGEN_DISABLED; secure snippets scroll, switch tabs and close; `SetOverrideBindingClick` takes the spellbook and talent keys and Escape for the fight (Book/Fight.lua:1-25, 43-130, 171-261, 429, 435-471).
- Pick up a spell to drag: `C_SpellBook.PickupSpellBookItem` or `C_Spell.PickupSpell`, refused in combat (Book/Spells.lua:421-430). With fightBook on, dragging in combat is not possible; the setting off gives the game's book for fights (Book/Defaults.lua:14).
- Equip: no own secure code. The game's slot buttons are borrowed; clicks, Alt flyout and drag are the game's own handlers (Character/Slots.lua:1-6, 460-494). The flyout is re-parented after each `EquipmentFlyout_UpdateItems` (Character/Slots.lua:557-565, 606).
- Buy, repair, train, quest answers, talent buy and commit: plain API calls, none of them protected (Npc/Shop.lua:226, 601; Npc/Train.lua:164; Npc/Window.lua:189-270; Book/Spend.lua:98-106).
- Talent set activation checks InCombatLockdown (Book/Spend.lua:187-190).

##### 2.5 Combat
- Own windows are deliberately not protected, so they open, fade and refresh in combat (Book/Fight.lua:1-6; Windows/Cast.lua:1-6).
- `DUI.AfterCombat(fn, key)`: runs now out of combat, else queued for PLAYER_REGEN_ENABLED; a key replaces the earlier queued call (Core.lua:776-794).
- `Win.Held(f)`: true in combat when the frame is protected or a secure layer sits on it; drag, grip, scale and Room skip it (Windows/Frame.lua:574-578; Windows/Room.lua:86-102).
- Character holds borrowed protected buttons, so its size and position change only out of combat (Character/Window.lua:89-97, 171-185).
- Character closed with X in combat: own window fades now, the game frame is hidden after combat through an `override` flag (Character/Follow.lua:85-99, 105-112).
- Book at combat start: either arm the secure layer, or `Unpark` the hidden game book so the game's key opens the game's book untainted (Book/Window.lua:250-253; Windows/Follow.lua:322-327).
- Keys frame: propagation cannot change in combat, so the keyboard is switched off at PLAYER_REGEN_DISABLED and re-applied after (Windows/Keys.lua:45-71).
- Parking, lending and width writes all wait for combat end (Windows/Follow.lua:88-91, 264, 290, 306, 333).

##### 2.6 Taint avoidance rules visible in code
- Never call HideUIPanel from addon code (Windows/Follow.lua:180-186).
- Never call ToggleCharacter to open or close; only with `onlyShow` to change page on an already open frame (Character/Follow.lua:157-163, 176).
- Never write panel layout attributes (Windows/Follow.lua:71-78; Character/Follow.lua:49-52; Book/Window.lua:244-247).
- Never `Show()` a parked game frame from addon code; hand it back and let a secure click show it (Windows/Follow.lua:270-281).
- With a controller on, do not drive the game's page change (Character/Follow.lua:125-135).
- Hide the game book from a secure snippet when closed in combat, not from addon code afterwards (Book/Fight.lua:75-84).
- CONTRIBUTING.md:60 forbids `hooksecurefunc(frame, "Method")` on game objects; exceptions need an allow-list entry (tests/test_guards.lua:248).
- They still write on game frames: `HookScript("OnShow")` on CharacterFrame (Character/Module.lua:38), on the swapped game window and its maximize button (Windows/Swap.lua:113-117), on StaticPopup1-4 (Npc/Popups.lua:93-96); they unregister an event on QuestFrame (Npc/Window.lua:974); they set width, parent, alpha, frame level and points on game frames (Windows/Follow.lua:97, 172; Character/Slots.lua:469-490).

##### 2.7 Secret values
- Geometry reads are checked with `DUI.IsSecret` before arithmetic (Windows/Room.lua:21; Windows/Follow.lua:57; Character/Slots.lua:204-212, 234-235).
- Titles are set without a truth test because a name can be secret (Windows/Frame.lua:869-874).
- Spell IDs and cooldown text checked before use (Book/Spells.lua:328, 766; Book/Talents.lua:179-192).
- The taint scan reads keys only and skips secret debug names (Taint.lua:84-96).

##### 2.8 Event flow and idle cost
- Idle: `Follow.Tick` every frame for all kit followers (Windows/Follow.lua:440), plus Character's own watcher (Character/Follow.lua:229). The kit one is a listed exception in the idle-cost test (tests/test_lag.lua:15). Whether Character's watcher is also listed is UNVERIFIED.
- Character registers its ~40 events only while shown and drops them on hide (Character/Window.lua:40-52, 462-469); refresh is coalesced to once per frame with `C_Timer.After(0)` (Character/Window.lua:293-311); aura-driven stat redraws are coalesced separately (Character/Window.lua:313-324).
- Npc: one always-on event frame (Npc/Window.lua:1382-1389); vendor and trainer refreshes coalesced per frame (Npc/Window.lua:849-863).
- Book: SPELL_UPDATE_COOLDOWN and ACTIONBAR_SLOT_CHANGED registered through the core (Book/Spells.lua:667-668).

##### 2.9 Settings and options
- Defaults are a plain table per module (Character/Defaults.lua:7-37; Book/Defaults.lua:7-15; Npc/Defaults.lua:7-20). All three windows default to **on**.
- Registration: `DUI:RegisterModule(name, { defaults, options, parts, OnEnable, OnSettingChanged, OnStyleChanged })` (Character/Module.lua:17-47; Book/Module.lua:9-30; Npc/Module.lua:36-61).
- Options are data: pages > groups > items with type, key, label, desc, min/max/step, `disabled(get)`, `invert`, `since` (Book/Options.lua:9-31).
- The `enabled` key is the swap between their window and the game's, changed live out of combat (Windows/Swap.lua:68-77, 131-143).

##### 2.10 Coexistence with their own skin pack
- Each rebuilt window exposes `Covers()`: true while the game frame is parked under it (Character/Follow.lua:279-283; Book/Window.lua:291-295; Npc/Window.lua:1272-1276).
- The skin pack skips a covered frame (DaylightUI_Skins/Packs/Game/Character.lua:14-17; DaylightUI_Skins/Packs/Game/Npc.lua:12-15, 51-52).
- When a frame is given back, the kit fires `GameWindowBack` and the skin engine dresses it on the next frame (Windows/Follow.lua:164; DaylightUI_Skins/Engine.lua:283). Beast Training fires `TrainerLent` (Npc/Window.lua:830-838; DaylightUI_Skins/Packs/NPC.lua:113).
- So they maintain both a rebuilt window and a skin for each of these frames.
- QoL Train all works on the game's trainer window, skips pet trainers and Beast Training, and remembers what it already asked for (DaylightUI_QoL/Trainer.lua:11-31, 38-50).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

##### 2.1 Park and follow (Windows/Follow.lua)
- Two holders under UIParent: one hidden, one "aside" that is shown but 1x1, alpha 0, scale 0.001, mouse off (Windows/Follow.lua:38-50). Aside is for frames that test IsVisible while opening or end a session in OnHide (Windows/Follow.lua:17-21). Inspect uses aside because InspectFrame's OnHide clears the inspect (Inspect/Window.lua:1-5, 296; client Blizzard_InspectUI/Camelot/Blizzard_InspectUI.lua:150). Legacy uses aside because its challenge page only builds its category list when it truly shows (Legacy/Window.lua:359-364).
- Parking = SetParent(holder) on a hidden game frame, out of combat only; in combat it is queued (Windows/Follow.lua:167-178, 432-434, 456).
- A frame under a hidden parent receives no OnShow/OnHide, so one always-on OnUpdate polls IsShown of every followed frame EVERY FRAME, with no throttle, for the whole session once any window is followed (Windows/Follow.lua:1-5, 402-441, 457). This is the idle cost of the design.
- State change fires the window's changed(kind, shown, away) callback (Windows/Follow.lua:411-419).
- Panel-manager spacing: instead of writing UIPanelLayout attributes (taint), the parked frame itself is resized to their window's width so the game's next panel opens beside it (Windows/Follow.lua:71-98).
- Closing the game frame from their code is a plain Hide(), never HideUIPanel, because the panel manager would then run under addon taint (Windows/Follow.lua:180-192). To also clear the panel manager's "window open" state, a secure click button is laid over their X on hover that clicks the game's own close button (Windows/Follow.lua:208-257); used by Inspect (Inspect/Window.lua:298).
- Other addons taking a parked frame (moved off screen, shrunk, reparented) are detected as "away" (Windows/Follow.lua:341-354).
- Lend / Hand / Reclaim / Hold / Unpark / Release are the six ways a frame changes owner (Windows/Follow.lua:259-337).

##### 2.2 Swap (Windows/Swap.lua)
- The module's "enabled" setting is the pick between their window and the game's (Windows/Swap.lua:1-17, 68). A swap icon in their header and a text link created as a child of the game frame switch it live; in combat the switch waits (Windows/Swap.lua:103-143).
- The link hooks OnShow of the game frame and OnShow/OnHide of its maximize button with HookScript (Windows/Swap.lua:113-118).
- When the game's window is the pick, the Skins module dresses it instead; when theirs covers it, skins skip it through a Covers() predicate (Social/Window.lua:320-326; DaylightUI_Skins/Packs/Social.lua:488-494) and a GameWindowBack event re-dresses a released frame (Windows/Follow.lua:164).

##### 2.3 Base window (Windows/Frame.lua)
- Win.New creates a plain non-secure frame on UIParent, MEDIUM strata, toplevel (Windows/Frame.lua:527-555). Pages are declared and built on first show (Windows/Frame.lua:908-956; Social/Window.lua:442-443).
- Escape: one maker registers a 1x1 named stand-in frame in UISpecialFrames; its OnHide runs the window's close (Motion.lua:357-383; Windows/Frame.lua:538-546). Windows that follow a game frame pass escape = false and let the game close its own frame, then follow it shut (Windows/Frame.lua:538-541; all five windows: Lfg/Window.lua:443, Social/Window.lua:432, Guild/Window.lua (Win.New), Inspect/Window.lua:269, Legacy/Window.lua:328). A test enforces this (tests/test_guards.lua:502-521).
- Windows/Keys.lua (number keys / Enter with SetPropagateKeyboardInput, off in combat, Keys.lua:24-57) is NOT used by these five windows: no Win.Keys / KeysOn call in Lfg/, Social/, Guild/, Inspect/, Legacy/ (grep, no hits).
- Burst coalescing: a dirty set flushed once on the next frame (Social/Window.lua:208-227; Legacy/Window.lua:87-105); Win.Soon runs only while the frame is visible (Windows/Frame.lua:986-997).

##### 2.4 Event flow and idle cost
- Lfg: LFG_LIST_ACTIVE_ENTRY_UPDATE, LFG_LIST_SHOW_SEARCH, WHO_LIST_UPDATE, CVAR_UPDATE at window level (Lfg/Window.lua:219, 386, 471-478); Browse events list (Lfg/Browse.lua:34-35); Listing events list (Lfg/Listing.lua:35-36). List and Find pages are built at login so their events keep state while shut (Lfg/Window.lua:452-457).
- Social: seven BN_* / PLAYER_FLAGS events, refresh only while open (Social/Window.lua:211-213, 461-464). Raid page: page-level OnUpdate every frame while the page shows, comparing the first card's screen position to re-place the secure layer (Social/Raid.lua:331-340, 654).
- Guild: 13 club / guild events coalesced; closed-window roster reads are limited to one per 30 s (Guild/Data.lua:271-297); the roster request is repeated on GUILD_ROSTER_UPDATE only while the window watches (Guild/Data.lua:267-269, 316-319).
- Inspect: INSPECT_READY and UNIT_INVENTORY_CHANGED (Inspect/Window.lua:294-295); three timed re-reads at 0.5, 1.5 and 3 s after INSPECT_READY because item links arrive late, cancelled by a wave counter (Inspect/Window.lua:230-240).
- Legacy: two game events plus two EventRegistry callbacks and one hooksecurefunc on the global ShowLegacyChallenge (Legacy/Window.lua:287-292, 350-358).
- Always-on: the Follow watcher OnUpdate (2.1). tests/test_lag.lua:98-136 budgets idle per-frame work, including the Whispers tab.

##### 2.5 Protected and restricted actions
| Action | How | Evidence |
|---|---|---|
| Party invite | direct C_PartyInfo.InviteUnit from the click handler | Lfg/Data.lua:611-618 |
| BN friend invite / request | C_BattleNet.InviteFriend, BNRequestInviteFriend from click | Social/Data.lua:323-337 |
| Whisper | never the game's chat box (taints it); own prompt box then C_ChatInfo.SendChatMessage or BN whisper | Pad.lua:1885-1909; tests/test_guards.lua:53-61 |
| Auto whisper (Ask to Join) | C_ChatInfo.SendChatMessage, refused in chat lockdown, for secret names or over 255 bytes; falls back to an empty prompt | Lfg/Say.lua:30-50 |
| LFG list / update / unlist | C_LFGList calls from click | Lfg/Listing.lua:128-146 |
| LFG search | click or key-as-click only | Lfg/Window.lua:76-95; Lfg/Browse.lua:185-188 |
| /who | C_FriendList.SendWho from click only | Lfg/Who.lua:79-86; Lfg/Lookup.lua:19-20 |
| Inspect request | NONE of their own: no NotifyInspect or CanInspect call in the shipped code (grep, no hits). The game's InspectFrame_Show does it (client Blizzard_InspectUI/Camelot/Blizzard_InspectUI.lua:41-44) | Inspect/Window.lua:1-5 |
| INSPECT_READY throttling | none needed: one inspect at a time, owned by the game; they only filter by guid and re-read | Inspect/Window.lua:192-228 |
| Raid target a member | SecureUnitButtonTemplate buttons in a separate full-screen layer under UIParent, placed by coordinates over rows out of combat, hidden in combat by a visibility state driver, so the window itself holds nothing secure | Social/Raid.lua:7-14, 247-271, 282-329 |
| Raid promote / demote / remove | C_PartyInfo.PromoteToLeader, PromoteToAssistant, DemoteAssistant, UninviteUnit from a menu click | Social/Raid.lua:107-115 |
| Raid move / swap | SetRaidSubgroup, SwapRaidSubgroup, out of combat | Social/Data.lua:792-800; Social/Raid.lua:380-383 |
| Guild promote / demote / remove / leave / leader | refused to addon code even inside a click; done as a slash line (/gpromote Name) run by a secure macro button laid over the control | Guild/Menus.lua:34-54, 91-104; Guild/Card.lua:4-9 |
| Guild invite | refused from macros too; a secure macro clicks the guild micro button, then a secure click button aimed at the game's own Invite button | Guild/Menus.lua:56-89 |
| Guild note, MOTD, info text edit | refused; the control hands over to the game's window | Guild/Card.lua:4-6; Guild/Info.lua:5-8 |
| MOTD read | restricted; read only inside a click and out of restrictions | Guild/Data.lua:250-265 |
| Open the game's guild window | never from addon code (taints Guild Control); always through a secure click on the micro button after the parked frame is handed back hidden | Guild/Window.lua:7-10, 516-542; Windows/Follow.lua:270-281 |
| Legacy tree spend | C_Traits purchase / refund / commit from click | Legacy/Trees.lua:8-12 |

Win.Caster is a single secure button parented to UIParent and raised one strata over the window. Outside combat it is moved by coordinates onto whichever row the mouse is over; PLAYER_REGEN_DISABLED hides it (Windows/Cast.lua:1-31).

##### 2.6 Combat
- Their windows are non-secure, so they open, close and switch pages in combat (Lfg/Window.lua:9-11; Social/Window.lua:9-11; Legacy/Window.lua:10-11).
- Everything that touches a game frame or a secure button is gated: park (Windows/Follow.lua:432-434), width write (Windows/Follow.lua:86-91), hide of a protected game frame (Windows/Follow.lua:189), swap (Windows/Swap.lua:136-139), raid layer (Social/Raid.lua:283-286), note box loan (Lfg/Listing.lua:274, 313-314).
- Deferral helper: DUI.AfterCombat(fn, key), a keyed queue flushed on PLAYER_REGEN_ENABLED (Core.lua:776-794); DUI.AfterRestrictions for addon-restriction states (Core.lua:814-830).
- Gap they accept: a window opened in combat before its game frame was ever parked shows the game's own window (Inspect/Window.lua:6-7; tests/test_inspect.lua:109).

##### 2.7 Secret values
- Each data file strips secrets at the read boundary into plain tables: Lfg/Data.lua:23-25, Social/Data.lua:23-26, Guild/Data.lua:20-22, Inspect/Window.lua:23, 30-36.
- Chat lockdown: listings are dropped before they turn secret and re-read (not re-searched) afterwards (Lfg/Browse.lua:185-198); the guild roster keeps its last plain read (Guild/Data.lua:4-8); whisper log keeps secret text and only hands it to SetText (Lfg/Whispers.lua:7-10).
- Inspect with a secret guid redraws pages fresh because identity cannot be compared (Inspect/Window.lua:203-211).

##### 2.8 Settings and options rows
- Defaults: one table per module in <Module>/Defaults.lua, passed to DUI:RegisterModule (e.g. Social/Defaults.lua:7-14; Social/Module.lua:8-28).
- Options: data tables of pages > groups > items with type/key/label/desc (Social/Options.lua:9-29); a "custom" item with build/update/height functions for the message boxes (Lfg/Options.lua:43-78).
- Every module is on by default (enabled = true in all five Defaults files).

## 3. OURS: the equivalent in HaploBox and how it differs

### Quests, guides and world data

| Topic | Ours | Difference |
|---|---|---|
| Game tracker off | QuestTracker.lua:32-62: `ObjectiveTrackerFrame:Hide()` plus HookScript("OnShow") that hides again; skipped in combat when protected; retried at login, +3 s and PLAYER_REGEN_ENABLED (255-259); never calls Update (comment 32-35). Defaults teamTracker and hideQuestTracker true (13-17) | Ours makes exactly the structural call their guard forbids. Hide on a right-managed frame runs the game's managed layout from addon code. Theirs needs no hook, no retry and no combat wait |
| Own tracker | QuestTracker.lua: pooled plain lines, one redraw a frame (184-193), events 265-271, no ticker | Much smaller. No item buttons, timers or zone groups. Has guide steps with Skip (151-166) and follower progress lines (167-176), which theirs lacks |
| Right-click on a tracker row | QuestTracker.lua:85-94 calls `QuestMapFrame_OpenToQuestDetails` out of combat | That game function sets the display mode, opens the log and shows details (UI/.../QuestMapFrame.lua:1179-1183), all then running from addon code. Theirs avoids it and uses `C_Map.OpenWorldMap` |
| Item buttons | GuideWindow.lua:145-236: same technique (secure buttons on a UIParent holder at the strip's screen position, AnyUp+AnyDown, type item, `HB.AfterCombat("guideItems")`) | Equal in principle; only in the guide window, not in the tracker. No cooldown sweep, no range tint. In combat a button for an item that is gone stays visible; theirs fades it by alpha |
| Location data | QuestDB.lua:1-27: the same QuestieDB contract call, read at runtime, never copied; or own tables (QuestFacts.lua:1-10) from the recorder (GuideRecorder.lua:1-6); parity report (QuestParity.lua:1-6). QuestTargets.lua:1-8 reads facts once per quest | Same upstream. Ours adds an own source and a plan to retire QuestieDB (box 02.14) |
| Map pins | QuestPins.lua: own minimap pins (979-989) and world map pins through a `MapCanvasDataProviderMixin` provider (789-861), deferred in combat (804-805), world map off by default (45); button as a child of the map (913-962) | Theirs has none. Ours is the larger feature |
| Waypoint | Guide.lua:623-649: super-tracks the quest, else `C_Map.SetUserWaypoint`; only when the player has not picked another target (592-598) | **No check that the world map is closed** before the write. Theirs holds it until the map hides |
| Arrow | GuideArrow.lua: off by default (15); 0.1 s ticker only while shown (444-470); turn from world yards minus facing (MinimapMath.lua:223-229, 91); route over walked ground, flights, zone crossings, ships and teleports (154-364), search sliced to 3 ms a beat (271-283, 340-348); ETA (377-383) | Ours routes; theirs is a straight line on one map. Theirs redraws every frame with easing, ours steps at 10 Hz. Ours' 1 s sampler runs while the part is on, even hidden (495) |
| Auto accept / hand-in | Quests.lua: Shift skips (281-283); accepts only when the facts say the quest does not start for the group or hands an item (285-302, 308-328); once per visit (267-270, 331-342); says why it left a quest (318-327); hand-in only from an NPC, completable, 0 or 1 choice, no money (392-405) | Ours is stricter and safer. Ours has no combat pause and no "log says choices, panel not loaded" wait. Defaults on (27-37) |
| Gossip | Gossip.lua:31-75: a switch per service kind, exactly one option of the kind, no quests | Ours finer |
| Quest log | QuestLog.lua (default off, 13): marks on the game's rows (60-115), `hooksecurefunc("QuestLogQuests_Update")`, menu and tooltip additions (383-385); **Guide page and side tabs created as children of `QuestMapFrame`** (244-356); hooks on two QuestMapFrame functions (395-396) | Theirs moved its journal out of the map into an own holder (Q/Journal.lua:1-10). Ours puts own frames inside the map, the risk they left |
| Tooltips | QuestTips.lua:158-165 post-calls; index built on log change (20-51); secret GUID guard (99-104) | Equal approach |
| Secrets | Core.lua:70-114 (`secret`, `Readable`, `ReadField`, `Call`, `Read`) used throughout, e.g. QuestTargets.lua:522-553 | Ours is typed and stricter; theirs wraps in pcall and gives way (Q/Data.lua:21-26) |
| Combat | `HB.AfterCombat(key, fn)` (Core.lua:1993-2014), keyed like theirs (Core.lua:776-794 theirs) | Equal |
| Options rows | `HB.NewModule` with `defaults` and `options` rows `{key, kind, label, help=, choices=, text=}` (Quests.lua:24-57, QuestPins.lua:36-110) | Both data-driven. Theirs has `disabled`/`hidden` functions per row; ours has ~50 flat switches on the pins page |
| Team | TeamQuests.lua:1-36, Quests.lua:167-219, 459-559, Guide.lua:880-904 | Theirs has none |

### Info panel: XP bar, meters, threat, minimap, data texts

##### 3.1 Meters (Meters.lua, 849 lines)
- Same data source: `C_DamageMeter.GetCombatSessionFromType` in pcall (Meters.lua:86-96), enum values with numeric fallbacks that match CLIENT (Meters.lua:72-83). Reset via `ResetAllCombatSessions`, out of combat only (Meters.lua:442-446).
- Four kinds only: damage, healing, deaths, threat (Meters.lua:10-11); current or overall (Meters.lua:78). No earlier fights, no dps/hps/taken/interrupt/dispel modes, no breakdown, no report, no scroll (rows capped by window height, Meters.lua:152).
- Secrets: rows in the game's order; values go to bar setters under pcall (Meters.lua:165-166). Text: plain numbers use our own `short()` (Meters.lua:59-64, 168-169); secret numbers go through `SetFormattedText("%.0f (%.0f)")`, i.e. unshortened in combat (Meters.lua:170-172). Names: secret through format, plain through `HB.ShortName` (Meters.lua:140-144).
- Threat: `UnitDetailedThreatSituation` per party unit in pcall (Meters.lua:122-127); party plus player only, never raid (Meters.lua:98-105); mob = the team tank's target, else own target (Meters.lua:107-120). Sorted by scaled percent only when every value is plain (Meters.lua:209-211); no secret predicate call, no pet row, no pull line.
- Extra that THEIRS lacks: leader aggro warning when a team member takes the tank's target (Meters.lua:548-579), auto-clear 5 minutes after a fight (Meters.lua:518-528), per-view visibility rule (Meters.lua:515-516), window docking with snap, unlink, linked resize and undo (Meters.lua:300-357, 659-691, 698-802), a small "who died" foot on the damage window (Meters.lua:179-191).
- Events: DAMAGE_METER_COMBAT_SESSION_UPDATED, DAMAGE_METER_CURRENT_SESSION_UPDATED, DAMAGE_METER_RESET, PLAYER_TARGET_CHANGED, UNIT_TARGET, GROUP_ROSTER_UPDATE, UNIT_NAME_UPDATE, PLAYER_REGEN_*, PLAYER_ENTERING_WORLD, DISPLAY_SIZE_CHANGED (Meters.lua:812-844). Repaints are coalesced to one per 0.5 s (Meters.lua:606-612). A 0.5 s timer chain runs only in combat and only while a threat window shows or the aggro alert is eligible (Meters.lua:589-604). Nothing runs while idle.
- Difference in cadence: THEIRS redraws every 0.25 s for the whole fight because, by their note, the game's update event arrives less often than the numbers change (Meter.lua:492-499). OURS depends on those events for damage/healing windows. Whether ours looks stale in a fight is UNVERIFIED (needs an in-game look).
- Game's own meter window is left as the player set it (no CVar write).

##### 3.2 Minimap (Minimap.lua 621, MinimapMath.lua 233)
- Also reparents and reshapes the game `Minimap`: parent to our holder, re-anchor, resize, square mask, hybrid mask (Minimap.lua:108-115, 396-400). `MinimapCluster` is parked under a hidden parent (Minimap.lua:620; UnitKit.lua:673-683). Compass textures get alpha 0 (Minimap.lua:402).
- Re-take trigger: `hooksecurefunc` on `MinimapCluster.UpdateMinimapConfig` and `SetHeaderUnderneath` (Minimap.lua:596-597), plus ADDON_LOADED for the hybrid map (598). Every re-take writes parent, points, size and mask again without comparing (Minimap.lua:396-400, 437-442).
- Combat and Edit Mode: all moves go through `Kit.WhenSafe(key, fn)`, which waits for both combat end and Edit Mode close, keeping only the newest fn per key (UnitKit.lua:689-695). THEIRS waits for combat only and re-places after Edit Mode closes.
- Texts: clock, zone, coords; an info row of five fixed cells (bags, gold, durability, fps, latency) declared in one `INFO` table with `text()` per item (Minimap.lua:30-38, 216-232). Events: BAG_UPDATE_DELAYED, PLAYER_MONEY, UPDATE_INVENTORY_DURABILITY, PLAYER_ENTERING_WORLD, zone events (Minimap.lua:599-605). One OnUpdate, throttled to 0.5 s, always running while the part is on, repaints clock, fps, latency and coords every tick without a changed check (Minimap.lua:97, 444-449, 473-477).
- System button strip: secure buttons with macro `/click <MicroButton>` (Minimap.lua:125-150), the same trick THEIRS uses for data text clicks. The game-menu button calls `ShowUIPanel/HideUIPanel(GameMenuFrame)` from an insecure PostClick (Minimap.lua:137-142).
- Gatherer map: the real minimap full-screen, see-through, click-through, on follower windows (Minimap.lua:320-369). THEIRS has nothing like it.
- `GetMinimapShape` is replaced only once our map is taken (Minimap.lua:313-318). No blob-ring handling, no post-loading redraw, no round option, no rotate handling (a rotating map under our square mask: UNVERIFIED how it looks).
- MinimapMath.lua is pin maths for our own pins (file head lines 1-4); THEIRS has no pin maths in this module.

##### 3.3 Addon buttons (MapButtons.lua, 195 lines)
- LibDBIcon's own list first (`GetButtonList`/`GetMinimapButton`, MapButtons.lua:75-81) and its `LibDBIcon_IconCreated` callback (187-188); then Minimap children that are named Buttons with a click script and not on a name ignore list (MapButtons.lua:28-36, 53-59, 82-88).
- Each taken button gets three method post-hooks: `hooksecurefunc(f, "SetPoint" | "Show" | "Hide")` (MapButtons.lua:68-70) with a `placing` flag to ignore our own calls (40, 127-136). Drag is unregistered (67). Buttons keep their own look.
- Rescan on PLAYER_ENTERING_WORLD +2 s and every ADDON_LOADED +1 s (MapButtons.lua:185-186). No polling.
- `{ Minimap:GetChildren() }` is wrapped in pcall (MapButtons.lua:82), so a stack overflow on a crowded map would be swallowed and the child scan silently skipped. In the gatherer map the same call is not wrapped (Minimap.lua:338).

##### 3.4 XP and reputation bars (DataBars.lua, 248 lines)
- Two thin bars, XP with rested band, watched faction; events only (DataBars.lua:237-240); game bars hidden by parking `StatusTrackingBarManager` (DataBars.lua:244-246). No quest-banked XP, no gain effects, no secret guard on UnitXP (DataBars.lua:59-65). CLIENT shows no secret marking on UnitXP/UnitXPMax returns (UnitDocumentation.lua:3474-3494), so the missing guard is not a defect on current evidence.

##### 3.5 Not present in OURS
LibDataBroker display, free data text slots, bottom data bar, meter breakdown/report/death log, XP orbs, a render-stall recorder. Death.lua is team release/resurrect controls, not a death log (Death.lua:1-4). Holidays.lua is quest-holiday state, not a data text (Holidays.lua:1-5).

##### 3.6 Settings and options (OURS)
Flat keys declared inline in `HB.NewModule(id, { defaults, options = { page = { {key, kind, label, choices, text, help, who} } } })` (Meters.lua:16-47; Minimap.lua:39-82; DataBars.lua:12-25; MapButtons.lua:11-22). Positions and sizes live in `HB.layout` keys checked by `HB.Profiles.CheckLayout` (Meters.lua:271-274, 305-308). Every part here defaults off except Meters (Minimap.lua:79, MapButtons.lua:14, DataBars.lua:16).

### Quality of life

**Module shape.** `HB.NewModule(id, {defaults, options, default=false})` per file (Core.lua:1883); events registered in `M:OnEnable` only when the part is on (e.g. Loot.lua:305-322, Interface.lua:104-119). So a switched-off part registers nothing — THEIRS always listens. Option rows are positional tuples `{ key, kind, label, help=, who= }` inside the module definition (Flights.lua:13-18, Gossip.lua:17-28).

| Feature | OURS file:line | Lines (feature part) | Difference |
|---|---|---|---|
| Fast loot | Loot.lua:204-230 | ~27 | Same event, same 0.3 s gap, same autoLootDefault XOR modifier test (Loot.lua:204-210 vs theirs Loot.lua:12-15). Ours also skips locked slots and checks secret (Loot.lua:223-224), pcalls. Ours better. |
| BoP loot / roll confirm | Loot.lua:179-303 | ~125 | THEIRS has none in QoL. Ours hooks `LootSlot`/`RollOnLoot` globals and HookScript on GroupLootFrame buttons (Loot.lua:277-302), calls ConfirmLootSlot/ConfirmLootRoll + StaticPopup_Hide (Loot.lua:246-247, 262-263). |
| Auto FFA | Loot.lua:31-177 | ~145 | Multibox only; no equivalent. |
| Train all | Vendor.lua:150-179 | ~30 | Buys every available service in one loop in one frame (Vendor.lua:152-159). No profession-slot guard, no pet-trainer / Beast Training guard, no secret/number check on cost (Vendor.lua:154 uses `or 0`). THEIRS hit all three as bugs (see §7). |
| Gossip skip | Gossip.lua:31-71 | ~45 | Ours: four switches by option icon id, only one option of that kind, zero quests, one pick total (Gossip.lua:32-37, 57, 64); routed through a claim order so only one part answers GOSSIP_SHOW (Gossip.lua:74; Core.lua:1814). THEIRS: one switch, exactly one option overall, excludes chat icons/locked options/server auto-select (Gossip.lua:16, 30-34, 43-46) plus a once-per-talk latch (Gossip.lua:41, 52). Ours handles NPCs with extra chat options; theirs handles any service kind. Ours has no combat check and no once-per-talk latch (Gossip.lua:52-71). |
| Auto accept / turn in | Quests.lua (675, outside my file list) | — | Ours exists (Quests.lua:314, 404, 612) with QuestieDB escort classification per tests/test_automation.lua:54-412; far richer. Not compared line by line (other sub-area). |
| Camera | Interface.lua:30-31, 88-90 | ~6 | Fixed "2.6" via HB.HoldCVar (Core.lua:1047-1053). THEIRS a slider with client-limit probe (94 lines). Ours simpler; enough. |
| Hide red errors | Interface.lua:62-80 | ~18 | Ours unregisters UI_ERROR_MESSAGE on UIErrorsFrame (Interface.lua:68) and re-adds two kept errors by comparing the message text to global strings (Interface.lua:34, 72-78). Hides everything else incl. "interrupted", line of sight, loot errors. THEIRS hides by type id list and keeps the rest. |
| Error speech off | Interface.lua:92-95 | ~4 | CVar Sound_EnableErrorSpeech. THEIRS replaces with a throttled soft tick (Errors.lua:52-62). |
| Flight timer | Flights.lua:104-391 | ~290 + FlightData.lua 1533 | Same hooks (`TakeTaxiNode`, `TaxiRequestEarlyLanding`: Flights.lua:405-409), same hop reading (Flights.lua:325-336), OnUpdate only in flight at 0.2 s (Flights.lua:112, 304-317). Keys by names not ids (Flights.lua:292). Has Frequent Flier perk factor (Flights.lua:117, 137-142) — THEIRS has no speed-bonus handling (no hit for trait/perk in Flight.lua 1-330, 880-1172; middle UNVERIFIED). Ours: no resume after /reload (Flights.lua:109-110 by design), no land-early button, no taxi-map tooltip time, no landing splash, no gossip-started flights. |
| Follow leader's flight | Flights.lua:21-102 | ~80 | Calls `TakeTaxiNode(n.index)` from a comm handler / timer (Flights.lua:75, 94). Multibox; user-accepted (memory: remote team actions). No equivalent. |
| Lua error catcher | Errors.lua (389) | — | Different feature from THEIRS' Errors.lua (name clash only). THEIRS has BugReport.lua in core (not in scope). |
| Vendor sell/repair, auto summon | Vendor.lua:26-145 | ~120 | No equivalent in DaylightUI_QoL (their Bags module may sell junk — UNVERIFIED). |
| Interact glow | InteractGlow.lua (926) + Glow/Effects.lua | — | THEIRS removed theirs (see §7). |
| Hazards, Escorts, Holidays, Supplies, Alerts, Death, Streamer | respective files | — | No equivalent in DaylightUI_QoL. |
| Delete fill, skip cinematics, hide tutorials, keep tracking, sparkles, loot feed, zone title, level-up, rep banner, AFK, campfire, last light, cursor ring, fishing click, BG timers | — | 0 | Missing in ours. Grep over the repo (non-test) finds none of DELETE_ITEM_CONFIRM_STRING, CINEMATIC_START, PLAY_MOVIE, MINIMAP_UPDATE_TRACKING, showTutorials, ZoneTextString, CHAT_MSG_LOOT, UnitIsAFK, EventToastManager, FACTION_STANDING_CHANGED, AREA_POIS_UPDATED, START_TIMER. `C_Minimap.SetTracking` is used once in Nodes.lua:1097 for a different purpose. |

**Combat / secret helpers, ours.** `HB.AfterCombat(key, fn)` only queues — the caller checks lockdown first (Core.lua:1997-2003; Interface.lua:48). `HB.secret`, `HB.Read`, `HB.Call`, `HB.ReadField` (docs/code-rules.md:46-47). `HB.HoldCVar` writes unconditionally and gives back the game's default, not the player's earlier value (Core.lua:1047-1053). Every game touch point carries a `blizzard: <id>` tag (docs/code-rules.md:171; e.g. Flights.lua:406, Loot.lua:275, Interface.lua:63).

### Skins and the world map

- Engine: K.Add("login" or addon name, fn) stores adapters; they run once at enable or on ADDON_LOADED, deferred as a whole when in combat; the list is then dropped (O:Skins.lua:387-410). No retry for a frame that does not exist yet, no OnShow re-pass, no per-window switch: one module switch, default off, reload to change (O:Skins.lua:400-402).
- Declaration: each window file lists exact key paths per control kind (K.Controls, O:Skins.lua:355-361; e.g. O:Skins/AuctionHouse.lua:6-29, O:Skins/Quest.lua:196-212). THEIRS infers control kinds from shape. Ours is predictable and small; theirs needs no list per window but costs the classifier, walker, fingerprint and coroutine budget.
- Stripping: same alpha-only rule (O:Skins.lua:44-61). No mask technique. Backdrop is a child Frame one level below the game frame (O:Skins.lua:64-76), not textures on the control.
- Safety gate: usable() requires not forbidden and no secret aspect before anything anchors to a game frame (O:Skins.lua:25-32). THEIRS has no such check in Skins.
- Hooks on game objects (method form, which THEIRS bans):
  - tab SetTabSelected (O:Skins.lua:153), side tab SetChecked (167), minimal tab SetSelectedState (181), stepper OnButtonStateChanged (209);
  - item IconBorder texture SetVertexColor/Show/Hide/SetShown, four per item button (O:Skins.lua:292);
  - ScrollBox Update and arbitrary owner methods for pools (O:Skins.lua:332, 338-350): game menu InitButtons (O:Skins/System.lua:72), tab systems AddTab (O:Skins/Spells.lua:12), quest log UpdateBackground (O:Skins/Quest.lua:209);
  - character frame UpdateTitle, UpdateRightPaneToggleButton (O:Skins/Character.lua:78, 85), profession row SetCraftableCount (O:Skins/Professions.lua:37), gossip UpdateFontStrings (O:Skins/Quest.lua:167), world map SynchronizeDisplayState (O:WorldMap.lua:146).
  - Global post-hooks: PanelTemplates_SelectTab/DeselectTab (O:Skins.lua:148-149), QuestInfo_Display, QuestFrame_SetTitleTextColor/SetTextColor (O:Skins/Quest.lua:142-143, 184), SetPaperDollBackground (O:Skins/Character.lua:110), UpdateUIPanelPositions (O:WorldMap.lua:147).
  - HookScript: OnEnter/OnLeave on every skinned control (O:Skins.lua:88-89), OnEnable/OnDisable on plain arrows (211), greeting panel OnShow (O:Skins/Quest.lua:147), mail OnEvent (O:Skins/Mail.lua:70), map OnShow (O:WorldMap.lua:145).
- Scripts on our own frames inside a game window: the map drag handle sits in the map's BorderFrame and has OnMouseDown, OnMouseUp and OnHide scripts (O:WorldMap.lua:137-144); the coordinate frame sits in the map's ScrollContainer with a 0.1 s OnUpdate while shown (O:WorldMap.lua:26, 61-66, 131-133). By THEIRS' reported rule the OnHide there runs inside the game's hiding of the map. UNVERIFIED that this taints anything in our case.
- Combat: adapter deferral (O:Skins.lua:393-396); row/pool passes deferred with HB.AfterCombat keyed by owner (O:Skins.lua:329-331; helper O:Core.lua:1997-2018, keyed, ordered, pcall per entry). Map placement waits when the map is protected (O:WorldMap.lua:39, 86).
- Secrets: HB.Call/HB.Read/HB.Readable/HB.ReadField wrappers on every read from a game frame (O:Skins.lua:15, 26, 55, 204, 225, 287-290; O:WorldMap.lua:49-51).
- Error containment: run() calls adapters in a plain loop (O:Skins.lua:394-396); the event dispatcher reports an error per handler (O:Core.lua:2129-2137), so an error in one adapter ends the loop and the later adapters of that list never run. Read from code, not reproduced.
- Idle: Skins has no OnUpdate and no timer at all. WorldMap has the coordinate tick while the map is shown and a drag OnUpdate while dragging (O:WorldMap.lua:61-66, 108-115).
- World map features: coordinates, no-fade CVar hold, drag by title, five fixed scale steps, small map only (O:WorldMap.lua:13-22, 81-99). Place is stored per layout profile (O:WorldMap.lua:75).
- Map pins: real data providers and the map's pin pool (O:QuestPins.lua:790-860, O:Nodes.lua:820-841, helper O:WorldMap.lua:33-38). AcquirePin sets mouse pass-through, a protected call, so pins wait for the end of combat (O:QuestPins.lua:804-805; contract C:Blizzard_MapCanvas/MapCanvas_DataProviderBase.lua:288-300).
- Group loot rolls: neither skinned nor replaced. Loot.lua only answers the bind question for the player's own roll: post-hook on RollOnLoot and OnClick hooks on the four popups' buttons (O:Loot.lua:276-303, 311).
- No window drag/scale other than the world map. Wheel scaling was dropped by decision D005 (O:docs/plans/Roundoff-Plan.md:98).
- Settings/options: declared inline in NewModule (defaults table and option rows as arrays: key, kind, label, help) (O:WorldMap.lua:9-24; O:Skins.lua:400-402).
- Traceability: every touch point carries a "blizzard: <id>" contract tag checked by the test runner (O:docs/code-rules.md:171-193; e.g. O:Skins.lua:99, 115). THEIRS has an allow-list for method hooks only.

### Rebuilt windows A: window kit, Character, Book, Npc

- Skin engine: fade by alpha, own backdrop child one level below, post-hooks; states: "nothing is moved, resized, re-scripted or written on a game frame" (Skins.lua:1-3, 44-76).
- A frame is touched only when not forbidden and `HasAnySecretAspect` is false (Skins.lua:25-32).
- Adapters register per "login" or load-on-demand addon; in combat they wait through `HB.AfterCombat` (Skins.lua:387-398, 404-410).
- Row and pool members are skinned after the owner's update method, deferred in combat (Skins.lua:318-350).
- Character: panel, mode tabs, sidebar tabs, 20 slot buttons, stats boxes, model backdrop, reputation, skills, PvP, currency, statistics, inspect (Skins/Character.lua:74-177). Hooks: `UpdateTitle`, `UpdateRightPaneToggleButton`, `SetPaperDollBackground` (Skins/Character.lua:78, 85, 110).
- Spellbook/talents: panel, max/min, two tab systems, search box, loadout dropdown, three buttons; trees and spell pages keep the game's look (Skins/Spells.lua:1-15).
- Quest and gossip: panel plus recolouring of shared QuestInfo text through post-hooks on `QuestFrame_SetTitleTextColor`, `QuestFrame_SetTextColor`, `QuestInfo_Display`, gossip `UpdateFontStrings` (Skins/Quest.lua:135-184).
- Merchant and trainer: panel, tabs, 12 ware slots, repair buttons; trainer rows keep the game's look (Skins/Vendors.lua:27-44, 78-86).
- Spellbook pages: own frames parented to the game's SpellBookFrame, opened by a side tab; closed by post-hooks on the book's navigation (SpellbookPages.lua:34-55, 94-170). Anchoring is checked with `AnchorSafe` first (SpellbookPages.lua:59-87).
- Training page: own trainer data per class (Training/*.lua, 9 files), drawn as a spellbook page; no external addon needed (TrainingTab.lua:51-104, 120-125).
- Gossip: auto-pick of the single vendor/taxi/bank/trainer option through a claim on GOSSIP_SHOW; Shift skips (Gossip.lua:52-75).
- Vendor: sell greys one per 0.2 s tick, repair (guild first), accept summon after combat, Train all button on the game's trainer (Vendor.lua:26, 74-95, 97-116, 150-161, 170-179).
- Spell macros: a spellbook page that makes and picks up a macro, refused in combat (SpellMacros.lua:93, 142-147).
- Loadout.lua is bars/keys/macros transfer between toons, not the character window (Loadout.lua:1-7). Items.lua has no character-window code (only event registrations at Items.lua:465-487).
- Combat helper: `HB.AfterCombat(key, fn)`, `HB.CancelAfterCombat(key)` (Core.lua:1997, 2004; docs/code-rules.md:33).
- Secret helpers: `HB.ReadField`, `HB.Call`, `HB.Read`, `HB.PCall` (Core.lua:100-144).
- Settings: declared inline in `HB.NewModule(name, { default, defaults, options })`; options rows are tuples `{ key, kind, label, help = ... }` grouped by settings page (Gossip.lua:7-29; Vendor.lua:7-24). Skins default off (Skins.lua:400-402).
- No OnUpdate, no idle work, no secure frames, no UIPanel or UISpecialFrames writes anywhere in these files.

Difference in one line: OURS keeps the game's window on screen and changes its look; THEIRS hides the game's window and draws a second one driven by it. OURS has no code for opening, closing, Escape, combat state or protected actions, because the game does all of it.

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

HaploBox SKINS all five game frames; it rebuilds none.
- Skin engine contract: art faded by alpha, own backdrop frame behind, post-hooks only, nothing moved, resized, re-scripted or written on a game frame; a /reload switches it (Skins.lua:1-3). Module default off (Skins.lua:400-402).
- Friends, raid parent, SocialUIFrame with pooled side tabs: Skins/Social.lua:14-43.
- Group finder LFGParentFrame and its three pages: Skins/Social.lua:49-80.
- Guild control and channels: Skins/Social.lua:85-105.
- Guild / communities and the guild log: Skins/Communities.lua:20-50.
- Inspect: Skins/Character.lua:166-177 (12 lines).
- Legacy: Skins/Quest.lua:216-217 (K.Panel only).
- Total for the five windows: about 170 lines against their 18088.
- Hooks: hooksecurefunc on the panel tab select functions and per-object SetChecked / SetSelectedState / Update methods (Skins.lua:147-154, 167, 181, 332), HookScript OnEnter/OnLeave for hover (Skins.lua:87-90). No OnUpdate, no events besides ADDON_LOADED (Skins.lua:404-410). Idle cost: zero.
- Combat: a window that loads in combat is skinned when combat ends (Skins.lua:392-398); pooled rows likewise (Skins.lua:329-331). Deferral helper HB.AfterCombat(key, fn) (Core.lua:1997; docs/code-rules.md:33).
- Secrets / forbidden frames: every frame goes through usable() (IsForbidden, HasAnySecretAspect) before it is touched (Skins.lua:23-32); reads through HB.Call / HB.Read / HB.ReadField (Core.lua:100-114).
- Protected actions in these windows: all stay the game's, so invite, whisper, inspect, promote, list and search work exactly as Blizzard ships them. HaploBox adds none of its own here. No NotifyInspect, INSPECT_READY, C_LFGList or C_FriendList use anywhere in OURS (grep over *.lua, no hits; Items.lua has no inspect code).
- Related team features that are NOT window rebuilds: role check auto-answer (Core.lua:2058-2064), leader invite auto-accept (Core.lua:1622-1628), whisper forwarding to the leader with reply relay (Whispers.lua:1-9, 15-28, 195-196), guild KOS sync over addon messages (EnemyGuild.lua:1-7), leader promote (Lead.lua:133).
- OURS already owns the same "park under a hidden parent" primitive for bars and bag frames: Kit.ParkBlizzard / IsParked / WhenSafe (UnitKit.lua:580-603, 678-695), used by Bags.lua:1213, ActionBars.lua:672, DataBars.lua:246, Chat.lua:263. It is combat and Edit Mode aware.
- Options rows: tuple rows inside the module definition (Whispers.lua:22-27); defaults in the same NewModule call (Whispers.lua:18-21).
- Tests: tests/test_skins.lua:199-251 (roster column headers, guild areas), :521-591 (friends, social, group finder, guild control, guild log), :85 (forbidden frame left alone), :112 (load in combat), :125 (rows in combat).

## 4. Verdict table

### Summary across the area

| Feature | Verdict | Reason | Evidence |
|---|---|---|---|
| Switching the game's quest tracker off | theirs better (UNVERIFIED in game) | THEIRS gives the tracker no content and only fades what is left; OURS hides a managed frame and re-hides it from an OnShow hook, the call their guard forbids | THEIRS DaylightUI_Quests/Blizzard.lua:38-78, tests/test_guards.lua:36-47; OURS QuestTracker.lua:42-62 |
| Own quest tracker list | equal for our need | THEIRS is far richer (diffed rows, effects, item buttons) at about 3,300 lines against 274 | THEIRS DaylightUI_Quests/Tracker.lua, Rows.lua; OURS QuestTracker.lua |
| Quest item buttons in the tracker | missing in ours (tracker); equal technique | OURS has the same secure-button technique only in the guide window | THEIRS DaylightUI_Quests/Items.lua:193-362; OURS GuideWindow.lua:167-236 |
| Quest locations, pins | ours better | OURS has own facts plus the QuestieDB reader and own pins; THEIRS needs QuestieDB and gave its pins up | THEIRS DaylightUI_Quests/Spots.lua:30-41, CHANGELOG.md:2408; OURS QuestDB.lua:16-27, QuestPins.lua |
| Waypoint and arrow | ours better, one fix to take | OURS routes across maps; THEIRS draws a straight line on one map but holds the waypoint write while the map is open | THEIRS DaylightUI_Quests/Route.lua:119-146, Arrow.lua:373-380; OURS GuideArrow.lua:154-364, Guide.lua:644-646 |
| Guides, recorder, rares, nodes, team quests | missing in theirs | No counterpart | OURS Guide*.lua, Rares.lua, Nodes.lua, TeamQuests.lua |
| Auto accept and hand-in | ours better | OURS has per-quest safety rules; THEIRS adds a combat pause and a wait for unloaded choices | OURS Quests.lua:285-328, 392-405; THEIRS DaylightUI_QoL/Quests.lua:14-18, 59-68 |
| Damage meter | equal source; theirs better on numbers | Both read C_DamageMeter; THEIRS shortens hidden numbers with the client's formatter, OURS prints them unshortened in combat | THEIRS DaylightUI_InfoPanel/Meter.lua:129-175, 602-619; OURS Meters.lua:86-96, 167-172 |
| Threat meter | theirs slightly better | Same source; THEIRS asks the client first whether threat values are hidden | THEIRS Threat.lua:36-43, DaylightUI_InfoPanel/ThreatMeter.lua:226-239 |
| Minimap | equal; three hardening points in theirs | Both reparent and square-mask the game's Minimap; THEIRS never hides the cluster, skips unchanged writes, zeroes the blob rings | THEIRS DaylightUI_InfoPanel/Minimap.lua:80-117, 1099-1152; OURS Minimap.lua:396-400, 620 |
| Addon minimap buttons | equal | THEIRS scans children, OURS reads LibDBIcon's list; OURS is simpler | THEIRS DaylightUI_InfoPanel/Drawer.lua:414-452; OURS MapButtons.lua:75-81 |
| Data texts, LibDataBroker, bottom bar, XP orbs | missing in ours, not needed | One user with a fixed info row | THEIRS DaylightUI_InfoPanel/DataTexts.lua:1388, 2274-2297, Broker.lua:136-146 |
| Gatherer map, window docking, aggro alert | missing in theirs | No counterpart | OURS Minimap.lua, Nodes.lua, Meters.lua |
| Train all | theirs better | OURS buys every available line with no guard for a new profession, the pet trainer or an unreadable cost | OURS Vendor.lua:150-161; THEIRS DaylightUI_QoL/Trainer.lua:12-51, CHANGELOG.md:3316, 2887 |
| Hiding red error spam | theirs better | THEIRS hides chosen error types through the game's own blacklist table; OURS unregisters the event on the game's frame and compares text | THEIRS DaylightUI_QoL/Errors.lua:24-70, Core.lua:673-733; OURS Interface.lua:62-80 |
| Fast loot | ours better | Same design plus a locked-slot skip and a secret check | OURS Loot.lua:204-230 |
| Flight timer | ours better; one small add in theirs | OURS has the exact-route key and the speed factor; THEIRS shows the time on the taxi map tooltip | OURS Flights.lua:137-142, 160; THEIRS DaylightUI_QoL/Flight.lua:969-1071 |
| Interact glow | missing in theirs (removed) | THEIRS removed it after nameplates vanished and blames a soft-target setting OURS also writes | THEIRS CHANGELOG.md:1682, 1749, DaylightUI_QoL/Defaults.lua:46-56; OURS InteractGlow.lua:97-109 |
| Decoration (loot feed, zone title, level-up, reputation banner, AFK screen, campfire, cursor ring, battleground timers) | missing in ours, skip | About 8,000 lines for look only | THEIRS DaylightUI_QoL/ |
| Skin engine | ours simpler; theirs sturdier in two places | THEIRS retries missing windows and re-passes on show; OURS has the secret-aspect gate and no polling, but one failing adapter stops the rest of its list | THEIRS DaylightUI_Skins/Engine.lua:73-85, 264-267; OURS Skins.lua:25-32, 393-398 |
| Hooks on game objects in skins and map | theirs better | THEIRS forbids method hooks (one listed exception) and uses the list's own callbacks, global setters and EventRegistry; OURS has about 12 method hooks | THEIRS DaylightUI_Skins/Kit.lua:1622, 1968-1975, 2160-2175, MapMove.lua:340-344, tests/guards_allow.lua:91; OURS Skins.lua:153, 167, 181, 209, 292, 332, WorldMap.lua:146 |
| World map pins | ours better | OURS draws through a data provider; THEIRS overlays frames and polls zoom each frame | THEIRS DaylightUI_Skins/MapPins.lua:343-367; OURS QuestPins.lua |
| Fog reveal, movable and scalable game windows, own roll cards | missing in ours | Dropped by decision D005 or too large (rolls about 3,000 lines) | THEIRS DaylightUI_Skins/MapReveal.lua, WindowMove.lua, WindowScale.lua, Rolls/ |
| Rebuilt Character, Book, Npc, Lfg, Social, Guild, Inspect, Legacy | missing in ours, do not build | See headline answers | THEIRS Windows/Follow.lua; OURS Skins/*.lua |
| Taint scan command | missing in ours | Lists the game values the addon has marked, before a fight turns them into an error | THEIRS Taint.lua:98-126 |
| Forbidden-pattern guard and idle budget tests | missing in ours | OURS checks touch points against the client source instead; it has no pattern list and no idle OnUpdate count | THEIRS tests/test_guards.lua, tests/test_lag.lua:1-28; OURS tests/blizzard/check.py |

### Quests, guides and world data

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Suppressing the game tracker | **Theirs better** | Starve at load, no structural call, no hook, no combat wait (Q/Blizzard.lua:38-78; contract UI/.../Blizzard_ObjectiveTrackerManager.lua:190-216). Ours hides a managed frame and re-hides in an OnShow hook (QuestTracker.lua:42-62) |
| Tracker content | Theirs better for a solo player; ours better for a team | Items, timers, groups, diff (Q/Tracker.lua) against guide steps and follower progress (QuestTracker.lua:151-176) |
| Item buttons in combat | Equal technique; theirs more complete | GuideWindow.lua:167-236 against Q/Items.lua:303-362 |
| Opening the log from a row | **Theirs better** | Q/Clicks.lua:61-69 against QuestTracker.lua:90 |
| Location data | **Ours better** | Same QuestieDB contract plus own facts, recorder and parity (QuestDB.lua, QuestFacts.lua, QuestParity.lua) |
| Map and minimap pins | **Missing in theirs** | QuestPins.lua; theirs dropped them (CHANGELOG.md:2408, 2508) |
| Waypoint write | **Theirs better** (safer) | Map-closed rule Q/Route.lua:119-146; ours Guide.lua:644-646 has none |
| Arrow maths | Equal | Both atan2 of the difference minus facing (Q/Arrow.lua:373-380; MinimapMath.lua:225-228); ours in world yards so it works across maps |
| Arrow routing | **Ours better** | GuideArrow.lua:154-364; theirs straight line (Q/Arrow.lua:214, 375) |
| Arrow smoothness and idle cost | Theirs better | Per-frame easing, self-removing OnUpdate (Q/Arrow.lua:360-419); ours 10 Hz ticker (GuideArrow.lua:463) and a 1 s sampler while hidden (495) |
| Auto accept | **Ours better** | Group-start and item facts, reasons printed (Quests.lua:285-328); theirs has no per-quest rule |
| Auto hand-in | Ours better; two small things missing | Combat pause (QoL/Quests.lua:14-18) and the unloaded-choices wait (59-68) are not in Quests.lua:392-405 |
| Gossip | Ours better | Per-kind switches (Gossip.lua:31-75) |
| Quest log additions | Different goals; theirs safer in placement | Own holder (Q/Journal.lua:1-10, 1594-1604) against children of the map (QuestLog.lua:244-272) |
| Guides, recorder, walk graph, town services, team quests | **Missing in theirs** | Guide.lua, GuideRecorder.lua, WalkGraph.lua, TownServices.lua, TeamQuests.lua |
| Static guard tests | **Missing in ours** (for this area) | tests/test_guards.lua; ours tests behaviour only (tests/run.py:24 says taint needs the game) |
| Idle-cost test | **Missing in ours** | tests/test_lag.lua:1-28; ours has a temporary `/hb cpu` (tests/test_cpu.lua) due for removal (box 01.11) |
| Reward choice helper, GatherMate hint, progress message claim | Missing in ours | Q/Choice.lua, Gather.lua, Progress.lua. Not asked for; not recommended |

### Info panel: XP bar, meters, threat, minimap, data texts

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Meter data source | equal | Both use C_DamageMeter session getters, no combat log (THEIRS Meter.lua:602-619; OURS Meters.lua:86-96). |
| Secret numbers shown in combat | theirs better | They shorten secrets with the client's AbbreviateNumbers (Meter.lua:129-175; CLIENT LocalizationDocumentation.lua:26-28). Ours prints unshortened `%.0f` (Meters.lua:170). |
| Meter sort under secrets | equal | Both keep the game's order (Meter.lua:834-838; Meters.lua:152-153). |
| Meter refresh in combat | theirs better (UNVERIFIED in game) | Fixed 0.25 s redraw in fights (Meter.lua:496-499) versus event-driven with 0.5 s coalescing (Meters.lua:606-612). |
| Meter modes, fight history, breakdown, report, death log | missing in ours | Meter.lua:27-42, 910-925; Breakdown.lua; Report.lua; DeathLog.lua. Ours: 4 kinds, 2 segments (Meters.lua:10, 78). |
| Meter idle cost | ours better | Ours runs nothing out of combat (Meters.lua:589-604). Theirs keeps two tickers alive (Meter.lua:496; ThreatMeter.lua:750). |
| Meter window docking and linked resize | missing in theirs | Meters.lua:300-357, 659-691. Theirs has free windows and a fixed column under the map only (tests/test_infopanel.lua:177, 226). |
| Aggro alert for a multibox team | missing in theirs | Meters.lua:548-579. |
| Auto clear | different, equal value | Ours: 5 minutes after a fight (Meters.lua:518-528). Theirs: on joining a group or entering an instance, with a corpse-run exception (Meter.lua:1061-1087). |
| Threat source | equal | Same API (ThreatMeter.lua:217; Meters.lua:124). |
| Threat under secrets | theirs better | Predicate asked first (Threat.lua:36-43), fixed order tanks/you/rest (ThreatMeter.lua:226-239). Ours keeps unit order and has no predicate (Meters.lua:199-211). Small practical gap. |
| Threat coverage | theirs better | Raid, pet row, pull line, smart mob choice (ThreatMeter.lua:79-94, 144-151, 258-271). Ours is party-only by design (Meters.lua:98-105). |
| Minimap reparent/reshape | equal in approach | Both reparent the game Minimap and mask it square (Minimap.lua:1129-1134; ours 396-400). |
| Minimap robustness (black/empty map) | theirs better | Skip-unchanged setters (80-117), cluster never hidden (1099-1110), solid alpha (1001-1052), post-loading redraw (922-982), all bought with a long bug history (section 7). Ours rewrites everything on each re-take and hides the cluster (ours 396-400, 620). Whether ours shows the bug is UNVERIFIED. |
| Quest blob rings on a square map | missing in ours | Minimap.lua:1143-1152. |
| Re-take trigger | theirs safer by their own rule | Events plus OnShow script hooks (Minimap.lua:46-77) versus our method post-hooks on MinimapCluster (ours 596-597), which their CONTRIBUTING.md:60-62 forbids for this client. |
| Edit Mode handling | ours better | Kit.WhenSafe waits for Edit Mode to close (UnitKit.lua:689-695). Theirs only re-places after it closes (Minimap.lua:72-74). |
| Gatherer map | missing in theirs | Ours Minimap.lua:320-369. |
| System button strip | missing in theirs (in this module) | Ours Minimap.lua:125-201. |
| Addon button collection | mixed | Ours asks LibDBIcon directly and listens to its callback (MapButtons.lua:75-81, 187-188): simpler and exact. Theirs detects ring-textured unnamed buttons and excludes pins by library table (Drawer.lua:64-91, 122-129): wider coverage. |
| Addon button hooks | theirs better | Script hooks only (Drawer.lua:237-243) versus three method hooks per button (MapButtons.lua:68-70). |
| Crowded map guard | theirs better | Child-count check and EnumerateFrames walk (Drawer.lua:414-452). Ours swallows the failure (MapButtons.lua:82) or does not guard (Minimap.lua:338). |
| XP bar | theirs better | Banked quest XP band (XPBar.lua:106-134), reputation on gain, own colours. Ours is the plain bar (DataBars.lua:57-73). |
| XP orbs, gain flash | missing in ours, not wanted | Cosmetic; ~1,400 lines (XPOrbs.lua, XPSource.lua, XPGain.lua). |
| Data texts | theirs better | Free slots, ~27 texts, per-text events, poll only when needed (DataTexts.lua:1388-1855, 2274-2297). Ours: five fixed cells, always-on 0.5 s tick (Minimap.lua:30-38, 473-477). |
| LibDataBroker | missing in ours | Broker.lua:136-146. |
| Opening game windows from info cells | theirs better | Secure /click overlay (DataTexts.lua:1102-1137). Ours opens only our own bag window; durability opens nothing (tests/test_minimap.lua:391). |
| WorldWatch recorder | missing in ours, not needed | Tied to their nameplate bug (WorldWatch.lua:1-3). |
| Code size for the area | ours better | ~2,150 lines versus ~16,100. |
| Off by default, restorable | ours better | Ours: parts default off and parked frames come back (UnitKit.lua:673-677). Theirs: meter, map, XP, data, threat default on (Defaults.lua:25, 45, 99, 110, 119). |

### Quality of life

| Feature | Verdict | Reason / evidence |
|---|---|---|
| Fast loot | ours better | Locked-slot skip + secret check, same size (ours Loot.lua:222-228; theirs Loot.lua:24) |
| BoP confirm | missing in theirs | ours Loot.lua:231-303 |
| Train all | theirs better | Three guards + paced buying (theirs Trainer.lua:12-14, 23-31, 47-51, 87); ours Vendor.lua:150-161 has none |
| Gossip skip | equal, different trade-off | ours tolerates extra chat options and has per-kind switches (Gossip.lua:40-49); theirs has combat pause and a once-per-talk latch (Gossip.lua:18-22, 41) |
| Quest accept/turn-in | ours better (by tests; not line-compared) | tests/test_automation.lua:54-412 vs theirs Quests.lua 138 lines |
| Camera distance | ours better for KISS | 6 lines vs 94; one user |
| Red error filtering | theirs better | By type id, keeps useful errors, no text compare, no event unregister on a game frame (theirs Errors.lua:24-43, Core.lua:684-698; ours Interface.lua:68-78) |
| Error speech | equal | ours a CVar; theirs a soft tick — decoration |
| Error text restyle | missing in ours; skip | 268 lines of look |
| Flight timer core | ours better on data, theirs better on robustness | ours has perk factor + InFlight-derived times (Flights.lua:137-142, 168); theirs has /reload resume, trust/agree guards, id keys (Flight.lua:37-41, 128-136, 1035-1071) |
| Flight time on taxi-map tooltip | missing in ours; worth it | theirs Flight.lua:969-994; ours already has the number (HB.Flights.RouteSeconds, Flights.lua:213) |
| Land-early button | missing in ours; cheap | theirs Flight.lua:1108-1111 |
| Landing welcome | missing in ours; skip | decoration |
| Delete fill | missing in ours; cheap | 51 lines theirs, ~15 needed |
| Skip cinematics | missing in ours; cheap | 45 lines theirs |
| Hide tutorials | missing in ours; trivial | one HoldCVar call |
| Keep tracking | missing in ours; medium | 106 lines; useful for Find Minerals/Herbs with our gather parts |
| Loot sparkles | missing in ours; trivial CVar, low value | Sparkles.lua:15-17 |
| Loot feed | missing in ours; skip unless asked | 1103 lines |
| Zone title / level-up / rep banner | missing in ours; skip | 1206 lines of animation |
| AFK screen, campfire, last light, craft scenes | missing in ours; skip (KISS) | 591+239+878+614+~800 lines, pure decoration |
| Cursor ring | missing in ours; skip | 426 lines |
| Right-click fishing | missing in ours; optional | ~260 lines; needs a secure button + override binding |
| Battleground timers | missing in ours; skip | 1377 lines; owner multiboxes PvE (UNVERIFIED owner interest) |
| Interact glow | missing in theirs (removed) | CHANGELOG.md:1682 |
| Vendor, summon, hazards, supplies, alerts, death, streamer, holidays, escorts | missing in theirs | §3 |

### Skins and the world map

| Feature | Verdict | Reason, evidence |
|---|---|---|
| Engine size and predictability | ours better | 1.6k lines, explicit lists (O:Skins.lua:355-361) vs classifier + coroutine walker + fingerprint (T:Kit.lua:2270-2504) |
| Coverage of lazily built parts | theirs better | OnShow re-pass of shown parts (T:Engine.lua:264-267); ours needs a method hook per lazy source (O:Skins.lua:318-350) |
| Retry when a window does not exist yet | theirs better | apply false -> retried on each addon load (T:Engine.lua:73-85, 291-295); ours runs once and drops the adapter (O:Skins.lua:397) |
| Error containment per skin | theirs better | pcall per skin (T:Engine.lua:78-83); ours: one error ends the adapter loop (O:Skins.lua:394-396) |
| Method hooks on game objects | theirs better | one allow-listed site (T:Kit.lua:1622, guards_allow.lua:91); ours about 12 sites (list in section 3) |
| List rows | theirs better | list's own callback, secure dispatch (T:Kit.lua:2160-2175; C:ScrollBox.lua:795) vs hook on Update (O:Skins.lua:339) |
| Item quality border | theirs better | three global setters hooked once (T:Kit.lua:1968-1975) vs four method hooks on a texture per button (O:Skins.lua:292); THEIRS notes hooking a texture on a secure item button broke the game's calls (T:Kit.lua:296-300, 1962-1966) |
| Code inside game-opened windows | theirs better | quiet controls + tests that list addon scripts inside a frame (T:Kit.lua:1020-1057; T:tests/stub.lua:2324-2362); ours has no such check |
| Secret-aspect gate before anchoring | ours better | O:Skins.lua:25-32; THEIRS checks only IsForbidden (T:Kit.lua:51-52) |
| Idle cost | ours better | no OnUpdate in Skins; THEIRS polls every frame while a popup or the map is shown (T:Kit.lua:1035-1039, MapPins.lua:364-367) |
| Per-window switch | theirs better (heavier) | 50 switches (T:Defaults.lua:51-99); ours one switch (O:Skins.lua:400-402) |
| Art the game re-shows | theirs better | transparent mask (T:Kit.lua:305-320); ours alpha only |
| Dark-on-parchment text | equal | both recolour after the game's display functions (T:Kit.lua:438-570; O:Skins/Quest.lua:57-106) |
| Context menus skin | missing in ours | T:Packs/System.lua:1368-1839 (470 lines, heavy) |
| Third-party addon skins | missing in ours | by design; not wanted |
| Drag/scale any game window | missing in ours | T:WindowMove.lua, WindowScale.lua; dropped by D005 |
| World map drag | equal | same re-apply-after-layout pattern (T:MapMove.lua:320-336; O:WorldMap.lua:145-147) |
| World map scale | theirs better | free grip 0.6-1.4 (T:MapMove.lua:27, 236-244) vs five steps in settings (O:WorldMap.lua:19) |
| Maximize/minimize follow | theirs better | EventRegistry callbacks (T:MapMove.lua:340-344) vs method hook (O:WorldMap.lua:146) |
| Map coordinates, no-fade | missing in theirs' Skins | O:WorldMap.lua:44-67, 122 (THEIRS may have these in another module; not in my files) |
| Fog reveal | missing in ours | T:MapReveal.lua |
| Dungeon/flight/boat pins | missing in ours (partly) | T:MapPins.lua; ours has quest, town-service and node pins (O:QuestPins.lua, O:Nodes.lua) |
| Pin drawing technique | split | ours uses the game's provider/pool contract (clicks, zoom, culling for free) but waits in combat (O:QuestPins.lua:804-805); theirs overlay works in combat but polls zoom per frame (T:MapPins.lua:364-367) |
| Zone level text on hover | missing in ours | T:MapLevels.lua |
| Group loot rolls | missing in ours | T:Rolls/ (2,981 lines) |
| Combat deferral helper | equal | T:Core.lua:776-788; O:Core.lua:1997-2018 |
| Touch-point traceability | ours better | contract tags on every touch (O:docs/code-rules.md:171-193) vs allow-list for method hooks only (T:tests/test_guards.lua:235-263) |
| Tests | theirs better in breadth | 136 skin tests incl. taint-shape assertions (T:tests/test_skins.lua); ours 35 + 10 (O:tests/test_skins.lua, test_worldmap.lua) |

### Rebuilt windows A: window kit, Character, Book, Npc

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Character window: taint risk and upkeep | ours better | 177 lines of alpha and post-hooks (Skins/Character.lua) against 4545 lines plus borrowed protected buttons, an override state machine and controller special cases (Character/Follow.lua:85-200; Character/Slots.lua:460-521) |
| Character window: information shown (item names, ilvl, enchant, missing enchant, repair warning beside slots) | missing in ours | Character/Slots.lua:329-415; Character/Defaults.lua:9-15 |
| Equipment sets UI | missing in ours | Character/Sets.lua (777 lines); ours skins the game's pane buttons only (Skins/Character.lua:116-122) |
| Spellbook: one searchable list, rank filter | missing in ours | Book/Defaults.lua:11-12; ours leaves the game's pages (Skins/Spells.lua:1-2) |
| Spellbook: cast and drag in combat | ours better | The game's book does both. Theirs needs 554 lines of secure layer and still cannot drag in combat (Book/Fight.lua:21-25) |
| Talents: three-tree view with staged Apply/Undo | equal | Both end in the game's C_Traits staging; theirs redraws it (Book/Spend.lua:5), ours leaves the game's trees (Skins/Spells.lua:1-2). Benefit is look only |
| Training list in the spellbook | ours better | Own data, no dependency (Training/*.lua; TrainingTab.lua:120-125). Theirs shows the tab only with "What's Training" loaded (Book/Window.lua:438-445) |
| Trainer window | equal | Both learn through BuyTrainerService (Npc/Train.lua:164; Vendor.lua:156) |
| Train all safety | theirs better | Skips profession-slot services, pet trainers and Beast Training, guards slow-server double buy, needs a second click (DaylightUI_QoL/Trainer.lua:12-14, 23-31, 47-50; tests/test_npc_trainer.lua:195). Ours buys every "available" line in one loop with no such checks (Vendor.lua:150-161) |
| Gossip: auto-pick service option | missing in theirs (in these files) | Gossip.lua:52-71. Theirs has QoL skip-gossip elsewhere (Npc/Window.lua:72-74), not read: UNVERIFIED |
| Gossip/quest: number keys, Space to accept | missing in ours | Windows/Keys.lua:31-78; Npc/Window.lua:575-590 |
| Quest reward page: one answer per page, late item load | theirs better (but only needed because they rebuilt it) | Npc/Window.lua:105-114, 899-905. The game's QuestFrame handles this for ours |
| Merchant: buy-many prompt, wallet in header | missing in ours | Npc/Shop.lua:413, 479; Npc/Window.lua:1373-1380 |
| Merchant: sell greys, repair on open | missing in theirs (in these files) | Vendor.lua:97-126. Theirs has a Sell junk button through C_MerchantFrame (Npc/Shop.lua:578) |
| Escape to close | ours better | Nothing to do: the game's frames are UIPanels. Theirs needs stand-ins, a guard test and a secure close button (Motion.lua:357-383; Windows/Follow.lua:217-257; tests/test_guards.lua:507) |
| Idle cost | ours better | Zero in these files. Theirs polls every frame (Windows/Follow.lua:440; Character/Follow.lua:229) |
| Coexistence with other addons | ours better | Theirs needs away-detection, a guest list, stand-down lists (Windows/Follow.lua:342-354; Character/Slots.lua:571; Npc/Module.lua:26) |
| After-combat queue | equal | DUI.AfterCombat(fn, key) (Core.lua:776-794) and HB.AfterCombat(key, fn) (Core.lua:1997) |
| Taint self-check command | missing in ours | Taint.lua:98-151 |
| Idle-work regression test | UNVERIFIED for ours | Theirs: tests/test_lag.lua:98-113. Ours has tests/test_cpu.lua, not read |
| Window move/resize/scale of game panels | missing in ours | Windows/Frame.lua:589-855. Not possible for skinned UIPanels without taint risk; owner dropped look options (docs/plans/Roundoff-Plan.md:98, D005) |

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Group finder window | missing in ours (as a rebuild); ours equal for a multiboxer | Their filters, friend-first sort, one-click ask and whisper log are real gains for pick-up grouping (Lfg/, 6598 lines). A five-toon team rarely uses the finder. Ours: 32 lines of skin (Skins/Social.lua:49-80) |
| Friends / requests / allies | theirs better as a product, not worth it for us | 3652 lines to re-create what the game ships; several calls restricted (Social/Data.lua:265; Social/Allies.lua:225) |
| Raid page | theirs heavier, no gain for us | Needs a secure layer plus a per-frame watcher (Social/Raid.lua:331-340). HaploBox has its own team frame |
| Guild window | ours better (KISS) | Their rebuild cannot do invite, promote, demote, remove, notes or MOTD edit itself and must route through secure macros or hand back to the game (Guild/Menus.lua:34-89; Guild/Card.lua:4-9); broke once (CHANGELOG.md:424, 1838). Ours leaves the game window intact (Skins/Communities.lua) |
| Inspect window | missing in ours; the only one with a plausible benefit | Item level, missing enchants, gear stat sums in 1300 lines; no protected calls (Inspect/Window.lua:1-5). See section 5 for a far smaller way |
| Legacy window | equal | 2281 lines of restyle of a new, still-changing Blizzard system; ours K.Panel (Skins/Quest.lua:216-217) |
| Idle cost | ours better | Theirs polls every followed frame each frame forever (Windows/Follow.lua:402-441); ours has no OnUpdate in Skins.lua |
| Taint exposure | ours better | Theirs reparents and resizes game frames and needs a long list of learned rules (Windows/Follow.lua:71-78, 180-186, 270-274; tests/test_guards.lua:39-102). Ours writes alpha and adds child frames only (Skins.lua:1-3) |
| Opening in combat | theirs better | Their non-secure windows open and page in combat (Social/Window.lua:9-11); game panels also open in combat, so the gain is small |
| Escape handling | equal | Theirs leaves Escape to the game frame (tests/test_guards.lua:502-521); ours never takes it away |
| Secret handling at the data boundary | theirs more developed (they need it) | Per-file plain() readers (Lfg/Data.lua:23-25); ours has HB.Read / HB.Readable (docs/code-rules.md:46-47) and reads far less |
| Switch between own and game window | theirs has it, we do not need it | Windows/Swap.lua; ours is one Skins toggle with /reload (Skins.lua:400-402) |
| Whisper forwarding for a team | missing in theirs | Whispers.lua:1-9 |
| Guild KOS sync | missing in theirs (in this area) | EnemyGuild.lua:1-7 |
| Tests | theirs far larger | 14802 lines with fake game worlds; ours one skin test per window family (tests/test_skins.lua:521) |

## 5. Ideas worth adopting, ranked by value against effort

### Ranked across the area

Each is a behaviour to rebuild from the client's contract in our own code. "Check first" means one look in the game before any change.

| # | Idea | Lands in | Size | Removes code | Note |
|---|---|---|---|---|---|
| 1 | Train all skips a line that would take a new profession slot, the pet trainer and Beast Training, and an unreadable cost; one purchase per short tick, none asked twice | Vendor.lua:150-161, test first in tests/test_vendor.lua | about 20 lines | no | It spends gold and a profession slot; THEIRS shipped these as bugs (CHANGELOG.md:3316, 2887, 1871) |
| 2 | Meter numbers through the client's AbbreviateNumbers for plain and hidden values alike | Meters.lua:167-172 and `short` | small | yes: the plain/hidden split | Check the default look first |
| 3 | One failing skin adapter must not stop the others: call each through the reporting wrapper | Skins.lua:393-398 | one line | no | Read from code, not reproduced |
| 4 | Hold the guide's waypoint write while the world map is open; apply on the map's hide | Guide.lua:644-646 | about 10 lines | no | THEIRS' reason: a waypoint written with the map open taints the map |
| 5 | Tracker right click no longer calls the game's open-to-quest function from addon code | QuestTracker.lua:85-94 | tiny | yes: the combat branch | Use C_Map.OpenWorldMap or super-track only |
| 6 | World map: listen to the EventRegistry maximise and minimise events instead of a method hook on the map; move the drag handle's OnHide off a child of the map | WorldMap.lua:144-146 | tiny | one hook | Relevant to box 06.4 |
| 7 | Skins: rows from the scroll box's own update callback; item edges from one post-hook on the global item-button setters | Skins.lua:286-293, 338-340 | small to medium | yes: about five method hooks and a closure per item button | Check the Character and Inspect adapters before switching |
| 8 | Switch the game's quest tracker off by giving it no content, and fade what is left, instead of Hide plus an OnShow hook | QuestTracker.lua:32-62, 255-259 | small | yes: the hook, the combat branch, the retries | Needs a /reload to switch and one check in the game; it writes three manager fields on purpose (THEIRS lists them as known marks, Taint.lua:17-20), so tag it as a touch point |
| 9 | Check two calls of ours that THEIRS forbids: ShowUIPanel/HideUIPanel on the game menu, and opening the game's chat box from addon code | Minimap.lua:137-142, Whispers.lua:177 | check first | maybe | Fix for the first is the secure click on the game's own button that the other minimap buttons already use |
| 10 | State the panel rules in docs/code-rules.md: never Show, Hide through the panel manager, or toggle a game panel from addon code; close with a plain Hide; never write panel layout attributes | docs/code-rules.md | three lines | no | OURS already learned this for the bags (box 01.4) |
| 11 | A taint scan command: walk the globals, named game frames and a few game tables with issecurevariable and print what HaploBox marked (keys only) | new small file or Errors.lua | about 80 lines | no | Turns boxes 06.1 and 06.4 from "play until something is blocked" into a list |
| 12 | Two test rules in tests/run.py: a short list of forbidden call patterns (ideas 4, 5, 8, 9, 10 stay fixed), and a count of OnUpdate scripts and tickers left running while idle | tests/ | small | later: /hb cpu (boxes 01.11, 10.3) | The lasting replacement for a temporary probe |
| 13 | Red errors hidden by type id through the game's blacklist table; our keys only, removed when switched off | Interface.lua:62-80, 114 | about equal | yes: the text compare, KEEP list, event (un)registering on a game frame | No claim registry: one owner of the table |
| 14 | Minimap: zero the quest, task and dig rings on the square map; write parent, points, size and mask only when they differ; check whether hiding the cluster blacks the map at doors and in cities | Minimap.lua:396-400, 620 | about 15 lines | no | Do the cluster change only if the check reproduces it; do these before or after box 06.3, not during |
| 15 | Hand-in pauses in combat and waits while the reward choices are not loaded; gossip auto-choice once per talk | Quests.lua:392-405, Gossip.lua:52-53 | five lines | no | |
| 16 | Interact glow: watch for nameplates vanishing until /reload and for the soft-target icon setting during box 05.8 | manual-actions.md note | none | no | THEIRS removed its glow for this; cause UNVERIFIED against the client |
| 17 | HoldCVar writes only when the value differs | Core.lua:1047-1053 | two lines | no | |
| 18 | Flight time on the taxi map tooltip | Flights.lua | about 15 lines | no | Owner request only; makes box 01.9 easier to check |
| 19 | Banked quest XP band on the XP bar; item level and missing-enchant marks on the skinned character and inspect slots; quest item buttons in the tracker (shared with the guide window's); delete fill-in, skip cinematics, hide tutorials | DataBars.lua, Skins/Character.lua, QuestTracker.lua plus GuideWindow.lua, Interface.lua | 15 to 100 lines each | item buttons: a shared helper | New scope: only on the owner's word, each with a switch, off by default |

Heavier than we need, plainly: park-and-follow windows with their per-frame poll and the whole window kit (Room, Feel, Side, Swap, resize, tab reorder); the in-combat secure spellbook layer (554 lines); the shape classifier and coroutine walker of their skin kit; their own roll cards; drag and wheel scale for every game window (dropped by D005); the diffing tracker row engine and journal; data text slots, LibDataBroker, the bottom bar, XP orbs, breakdown and report windows; the CVar keep/own store; and about 8,000 lines of decoration in QoL.

### Quests, guides and world data

Each is rebuilt in our own way from the game's contract, not from their code.

1. **Starve the game tracker instead of hiding it.** High value, small. Landing: QuestTracker.lua:32-62 and 255-259. At load, when the saved setting asks for it, replace the three manager methods (contract: UI/.../Blizzard_ObjectiveTrackerManager.lua:8-18, 190-216) with empty functions; set alpha 0 and mouse off on the frame. **Removes code**: the OnShow hook, the protected-in-combat branch, the three retries and `trackerHidden`. Cost: switching needs a reload, so the setting says so. Must be tagged as a touch point with the contract lines. Needs one in-game check (world map opens in combat, no blocked action).
2. **Hold the waypoint write while the world map is open.** High value, tiny. Landing: Guide.lua:623-649 (`point`): when `WorldMapFrame:IsShown()`, remember the step and apply it on the map's OnHide. Adds about ten lines, removes none.
3. **Stop calling `QuestMapFrame_OpenToQuestDetails` from the tracker.** Medium value, tiny. Landing: QuestTracker.lua:85-94: open the map with `C_Map.OpenWorldMap` on the quest's map, or super-track only. Removes the combat branch for the right click. Note QuestLog.lua:395-396 only hooks that function, which is fine.
4. **A static guard test for this area.** Medium value, small. Landing: tests/ (a new rule list beside run.py's lint): forbid `ObjectiveTrackerFrame:` structural calls, `QuestMapFrame_OpenToQuestDetails(`, and `SetUserWaypoint` outside Guide.lua. It makes ideas 1 to 3 stay fixed. No code removed.
5. **Combat pause and unloaded-choices wait in hand-in.** Small value, tiny. Landing: Quests.lua:392-405. Two conditions.
6. **Quest item buttons in the tracker.** Medium value, medium. Landing: QuestTracker.lua, reusing GuideWindow.lua:167-236 by moving `itemButton`/`syncItems` into one shared helper (then update docs/code-rules.md). Off by default. Only if the owner asks: tracker comfort was dropped (07.6, D005).
7. **Arrow: stop the 1 s sampler while it cannot learn; fade in combat.** Small value, tiny. Landing: GuideArrow.lua:495. Per-frame easing is not worth it: 10 Hz is the simpler, proven choice here.
8. **Guide page out of the map into an own holder.** Value unknown until a taint is seen; medium effort. Landing: QuestLog.lua:244-356. Do not do it on speculation; record it as a known risk and check it at 02.8.

Not worth adopting: their diffing row engine, effects, journal, Questie icon bridge, marker riding the navigation frame. All large, and the owner wants simple.

### Info panel: XP bar, meters, threat, minimap, data texts

1. **Shorten secret meter numbers with the client's formatter.** Use `AbbreviateNumbers` for both plain and secret amounts instead of our `short()` plus the raw `%.0f` path. Lands in Meters.lua (short, paintMeter). Removes code: the plain/secret split at Meters.lua:167-172 collapses to one path. Evidence the call takes secrets: CLIENT LocalizationDocumentation.lua:26-28. Check first that the default options give an acceptable look; their breakpoint-table variant (Meter.lua:129-139) is only needed for a custom K/M style.
2. **Hide the quest/task/dig blob rings on our square map.** Call the Minimap ring scalar and alpha setters with 0 once when the map is taken. Lands in Minimap.lua (own/take), about six lines, behind the existing part switch. Setters exist in CLIENT (MinimapFrameAPIDocumentation.lua:201, 261). Adds no moving parts.
3. **Check, then possibly stop hiding MinimapCluster.** Their history says a hidden cluster blacks the map in cities and at doors (Minimap.lua:1099-1101). Ours parks it under a hidden parent (Minimap.lua:620). First an in-game check (reload inside a city building, walk through a door, enter a dungeon). Only if it reproduces: keep the cluster shown at alpha 0 with the mouse off. Lands in Minimap.lua; would need a "quiet" variant beside Kit.ParkBlizzard or a local call. Do not build it before the check (KISS).
4. **Write the map's parent, points, size and mask only when they differ.** Their evidence: unchanged rewrites blanked the map on roster changes (Minimap.lua:1126-1128). Ours rewrites on every `take()` (Minimap.lua:396-400). A small compare in `take`/`mask` (cache the last mask and size; compare parent and the single anchor). Lands in Minimap.lua. Adds ~10 lines; no new helper needed unless a second part wants it.
5. **Replace method hooks on addon buttons with script hooks.** `HookScript("OnShow"/"OnHide")` instead of `hooksecurefunc(f, "Show"/"Hide")`, and re-seat on the existing rescan events instead of hooking `SetPoint`. Lands in MapButtons.lua:64-71; removes the `placing` flag (MapButtons.lua:40, 127, 136). Trade-off: an addon that re-anchors its button without hiding it would stay out of the bag until the next rescan; tests/test_map_buttons.lua:80 covers that case today and would need the rescan to satisfy it. Their reason applies mainly to game buttons, which our candidate filter already refuses (MapButtons.lua:47-59), so the risk in ours is lower than it was in theirs. Medium value.
6. **Same question for the two MinimapCluster method hooks** (Minimap.lua:596-597). Their rule forbids them (CONTRIBUTING.md:60-62); ours are post-hooks on a non-protected mixin method and have a `-- blizzard:` tag. Recommendation: keep unless an error shows; if replaced, the events to use are the ones in their place list (Minimap.lua:46-47) plus CVAR_UPDATE for rotateMinimap (CLIENT Blizzard_Minimap/Camelot/Minimap.lua:31-33, 96).
7. **Review the game-menu button's ShowUIPanel/HideUIPanel call** (Minimap.lua:137-142). Their tests/test_panel_taint.lua:1-16 documents that panel-manager calls from addon code leave tainted slot fields that later block the world map's pin setup; they scan every shipped file for such calls (:388). Whether GameMenuFrame goes through the same slot bookkeeping is UNVERIFIED. Cheap check: /hb or taint log after using the button, then open the world map. If it reproduces, the fix is the pattern we already use on the other buttons (a secure `/click` on the game's own button).
8. **Redraw meters on a fixed tick during combat.** Only if an in-game look shows stale numbers. The 0.5 s combat chain already exists; the change is to let `tickWanted` be true while any meter window shows (Meters.lua:590-596). Then the DAMAGE_METER_* handlers are needed only out of combat. Small, removes nothing.
9. **Durability cell opens the character window through a secure /click.** Reuse the `sysButton` pattern (Minimap.lua:129-150) for the info cell instead of a plain Button. Lands in Minimap.lua build(). Relates to box 01.4 (we stopped opening game windows from our code). Low value, small effort.
10. **Banked quest XP on the XP bar.** Sum reward XP of quests that are complete, recounted on QUEST_LOG_UPDATE at most once per frame (their approach: XPBar.lua:106-134, 245-250). Lands in DataBars.lua as a third band like `rested` (DataBars.lua:162-169). Useful while levelling a team; optional, behind its own switch, off by default.
11. **Exclude map pins by asking pin libraries.** Walk LibStub libraries for a `minimapPins` table and test membership (their approach: Drawer.lua:71-91). Lands in MapButtons.lua candidate(); could shorten the name ignore list (MapButtons.lua:28-36) but not replace it (non-library pins remain). Only worth it if a pin addon's frames ever land in the bag.
12. **Stop the minimap tick when nothing live is shown, and write texts only on change.** Minimap.lua:444-449, 473-477. Tiny gain for one user; do it only when touching that code.

Heavier than we need (do not adopt): the sliding panel and fold tab; the drawer's ripple animation, drag reorder and 0.1 s watch ticker; XP orbs and their source tracker; hover breakdown, breakdown window, summary view, report window; ten configurable windows with per-window templates; the bottom data bar; the plugin paint API; LibDataBroker slots (no demand with one user and a fixed info row); the coordinates "world position unchanged, skip the map read" cache (Minimap.lua:386-410); WorldWatch.

### Quality of life

1. **Harden Train all** (Vendor.lua:150-161). Rebuild three checks ourselves: skip a service whose cost call reports it is a new profession (second return of GetTrainerServiceCost; contract seen via theirs Trainer.lua:46-50), skip non-number or secret cost, and do nothing when there is no "npc" unit or the trainer type is the pet trainer. Buy one service per short tick and remember what was already asked in this run, so a slow server answer cannot buy a line twice. ~20 added lines, removes none. Highest value: prevents spending a profession slot and a blocked-action error that THEIRS shipped and fixed (CHANGELOG.md:3316, 2887, 1871).
2. **Red errors by type id instead of unregistering the event** (Interface.lua:62-80). Keep `hideErrors` but hide a fixed list of spam types by writing our own keys into the game's blacklist table and removing only our own keys when switched off; then delete `onError`, the `KEEP` list and the UI_ERROR_MESSAGE registration (Interface.lua:34, 72-80, 114). Net about equal lines, removes the text comparison and the RegisterEvent/UnregisterEvent on a game frame; "interrupted", line of sight and loot errors show again. A single owner needs no claim registry — THEIRS' registry (Core.lua:673-733) exists only because three of their features share the table; that is heavier than we need. Caveat UNVERIFIED in game: addon-written keys make that one lookup tainted inside UIErrorsFrame's handler; THEIRS ships it without reported fallout and notes why they delete rather than write false (Core.lua:693-694).
3. **Flight time on the taxi map tooltip** (Flights.lua). Post-hook the global node-enter function, add one line with `HB.Flights.RouteSeconds` × `Factor` for a reachable node. ~15 lines, own switch. We already compute it.
4. **HoldCVar: write only when different** (Core.lua:1047-1053). One comparison; avoids a CVar write (and CVAR_UPDATE fan-out) at every login for camera and speech (Interface.lua:117-118). 2 lines. Do NOT adopt their keep/own/give-back store (Defaults.lua:10-44, ~35 lines + per-feature logic): one user, default-back is fine.
5. **Delete fill-in** (new small part or in Interface.lua). Post-hook the global popup-show function, for the two "good item" popup kinds set the edit box text to the game's confirm word. ~15 lines, off by default. Do not call the confirm API ourselves (their guard explains the taint: tests/test_guards.lua confirm-delete-item rule). Note Streamer.lua:142 already post-hooks the same global — one shared hook is possible only if both parts are on; keep separate (KISS).
6. **Skip cinematics** (Interface.lua). Two events, Shift to watch. ~12 lines, off by default.
7. **Hide tutorials** (Interface.lua). One `HB.HoldCVar("showTutorials", ...)` row. ~4 lines.
8. **Land-early flag already present; add resume after /reload** only if the owner asks: ours deliberately learns nothing after a reload (Flights.lua:109-110, test_flights.lua:229). THEIRS spends ~90 lines on resume (Flight.lua:1035-1071) and four changelog fixes on it. Skip.
9. **Keep tracking** — medium (≈60 lines our way): store active tracking spell ids per character, re-enable by spell id after PLAYER_ENTERING_WORLD/alive with a short delay, ignore changes during a settle window. Useful only if the owner tracks minerals/herbs by spell; our Nodes.lua already touches SetTracking (Nodes.lua:1097) so check for overlap first.
10. **Gossip: add a once-per-talk latch and an InCombatLockdown pause** (Gossip.lua:52-53). 3 lines; prevents a loop on an option that reopens the same gossip (their reason: Gossip.lua:40).
11. **Idle-OnUpdate test** as a technique for tests/run.py: fail when a frame runs OnUpdate while nothing happens unless listed with a reason (theirs tests/test_lag.lua:3-28). Cross-cutting, not QoL-specific; ours Flights/Death/InteractGlow already stop their OnUpdate (Flights.lua:286, 310).

Say plainly — heavier than we need, skip: loot feed, error text restyle, zone title, level-up, rep banner, AFK screen, campfire, last light, craft scenes, cursor ring, BG timers, landing welcome, camera limit probe, CVar keep/own store, per-visual movers/test samples/preview slash commands. Together ≈ 8,000 lines for look only.

### Skins and the world map

1. **Rows through the list's own callback instead of a hook on Update.** Register on the scroll box for its update event and skin unskinned rows there. Lands in O:Skins.lua K.Rows (338-340). Removes one method hook on a game object per list; code size about equal. Contract is in the client (C:ScrollBox.lua:744, 795; secure dispatch C:CallbackRegistry.lua:201-210). High value, small.
2. **Item border from the global setters.** Post-hook SetItemButtonQuality, SetItemButtonBorder, SetItemButtonBorderVertexColor once and resync only skinned buttons (they exist: C:Blizzard_ItemButton/Mainline/ItemButtonTemplate.lua:132, 205, 246). Lands in O:Skins.lua K.Item (286-293). Removes four method hooks and a closure per item button. Buttons the game colours by hand (THEIRS names character slots and roll popups, T:Kit.lua:1964-1966) need a resync from their window's update; check our Character/Inspect adapters before switching. High value, small-medium.
3. **Map maximize/minimize from EventRegistry.** Listen to "WorldMapMaximized"/"WorldMapMinimized" and place again next frame (the events fire before the size is set: C:Blizzard_WorldMap.lua:42 vs 55, 62 vs 71). Lands in O:WorldMap.lua:146. Removes the method hook on the map; two lines more.
4. **No script of ours inside a game-opened window that the game's show/hide can set off.** Move the drag handle's OnHide to a hook on the map's own OnHide (O:WorldMap.lua:144). Add one test helper that walks a game frame's children and fails on any script of ours for OnShow/OnHide/OnSizeChanged/OnEnable/OnDisable, and call it for the world map and a static popup. Lands in O:tests/helpers.lua, O:tests/test_worldmap.lua, O:tests/test_skins.lua. THEIRS' evidence for the failure: a blocked SetPassThroughButtons when opening the map in a fight (T:tests/test_mapopen.lua:4-10; T:CHANGELOG.md:509, 707). Cheap insurance for box 06.4. Note our K.Arrow hooks OnEnable/OnDisable on plain arrows (O:Skins.lua:211) and method-hooks steppers (209); both sit inside the map's quest log scroll bars (O:Skins/Quest.lua:206).
5. **An error in one adapter must not stop the others.** Call each adapter through the reporting wrapper already used elsewhere. Lands in O:Skins.lua run() (393-398). One line.
6. **Audit the remaining method hooks against 06.1/06.4 results.** If a blocked action or "call a nil value" appears, the first suspects are the method hooks listed in section 3. Replacement patterns seen in THEIRS: selection read at the window's own OnShow plus the global tab functions (T:Kit.lua:1703-1711, 1781-1785); pooled buttons re-visited from the window's OnShow (T:Engine.lua:264-267) instead of hooking InitButtons/AddTab/UpdateBackground. Do not do this pre-emptively: THEIRS' claim that method hooks break protected calls on this client is their observation (T:CONTRIBUTING.md:60-62, guards_allow.lua:3-7), UNVERIFIED for our cases.
7. **Retry for a window that is not there yet.** Let an adapter return false to stay registered and be tried again on the next addon load. Lands in O:Skins.lua run(). About five lines. Only worth it if 06.1 finds a window that stays unskinned; otherwise YAGNI.
8. **Transparent mask for art that fades back in.** One mask texture per owner frame added to the stubborn region (T:Kit.lua:305-320). Lands as K.Erase in O:Skins.lua plus one 1-pixel media file. Adopt only for a concrete 06.1 finding ("still looks like Blizzard's on hover").
9. **Control edges as textures on the control, not a child frame.** Possible lead for bug 01.1 (popup button with a missing left edge, O:docs/plans/roundoff/01-bugs.md:7): our edge lives on a child frame one level below the button (O:Skins.lua:68-70), so a neighbouring frame can cover one pixel column; THEIRS draws edges on the control itself (T:Kit.lua:195-207). UNVERIFIED hypothesis; test with the 01.1 manual check before changing anything.
10. **World-coordinate pins for places the game API does not list.** DB2 world coordinates converted per map with C_Map.GetMapPosFromWorldPos and cached (T:MapPins.lua:123-131, 161-194). Useful if probe 02.1 shows the entrance API empty for Forever's dungeons (O:docs/plans/roundoff/manual-actions.md:12; THEIRS says it is empty for the new ones, T:MapPins.lua:71-76). Would land in the existing town-service data path (O:QuestPins.lua), drawn by our provider, not by an overlay.
11. **Fog reveal.** Technique is small (own frame under the exploration layer, generated piece table, subtract explored pieces; T:MapReveal.lua:54-72, 128-150), but needs our own generator from the client's overlay tables and a data file. New file O:WorldMapReveal.lua or a section in O:WorldMap.lua, off by default. Not in the Roundoff scope (D005: no look options). Park.
12. **Per-window switches.** Would make "every feature switchable" literal and let the owner switch off one bad window during 06.1. Needs a name per adapter and one settings table. THEIRS' 50 rows are heavier than one user needs; a single "windows to leave alone" list would do. Only on owner request.

Heavier than we need, do not adopt: the shape classifier and coroutine walker (T:Kit.lua:2270-2504); quiet-control per-frame polling (T:Kit.lua:1030-1057) unless item 4's test finds a real case; the context-menu skin (T:Packs/System.lua:1368-1839); the own roll window (T:Rolls/, about 3,000 lines); drag and wheel-scale for every game window (D005); the slim map top row that re-anchors the game's NavBar on every layout (T:MapMove.lua:98-163); the overlay pin pool with a per-frame zoom watch (T:MapPins.lua:364-367).

### Rebuilt windows A: window kit, Character, Book, Npc

1. **Train all safety checks.** Rebuild in Vendor.lua `trainAll`: skip a service whose cost call reports a profession; skip when the trainer type is pet or there is no `npc` unit; do not re-ask a service already asked in this run. About 10 lines added. High value: it spends gold and a profession slot. Behaviour seen at DaylightUI_QoL/Trainer.lua:12-14, 23-31, 47-50. Needs a failing test first in tests/test_vendor.lua.
2. **Taint scan command.** A `/hb taint` that walks `_G`, named game frames and a few game tables with `issecurevariable` and prints what HaploBox marked. About 80 lines, off the hot path, no settings. It turns owner checks 06.1 and 06.4 from "play until something is blocked" into a list. Lands in a new small file or beside the error window. Technique at Taint.lua:28-31, 98-126. Adds code; removes none.
3. **Rules to copy as rules, not code** (docs/code-rules.md): never HideUIPanel or toggle a game panel from addon code; never write `UIPanelLayout-*` attributes or UIPanelWindows; never Show a game panel from addon code. Ours already follows them for bags (docs/code-rules.md:114); stating them generally costs three lines. Evidence of the failures: Windows/Follow.lua:71-78, 180-186, 270-281.
4. **Floating secure button over a hovered row** (the Caster idea). Only if HaploBox ever needs a click-to-cast row in an own window (for example casting from the Training or Spell Macros page). One secure button on UIParent, placed by coordinates out of combat, hidden at PLAYER_REGEN_DISABLED. About 100 lines. Not needed now: YAGNI. Note their pitfall: do not hide it inside OnDragStop (Windows/Cast.lua:130-138).
5. **Item level and missing-enchant text on the game's slot buttons.** A font string on our backdrop child of each slot (Skins/Character.lua:95-99), filled on PLAYER_EQUIPMENT_CHANGED while CharacterFrame is shown. About 40 lines, switchable, off by default. Gives the main visible benefit of their Character window without parking anything. Only if the owner asks.
6. **Number keys in gossip/quest.** Their way (a keyboard frame with propagation, disabled in combat, Windows/Keys.lua:31-78) is 78 lines plus per-page handlers. Medium value, medium risk (stuck keys at combat start is the bug class they guard against). Not recommended now.

Not worth adopting (heavier than we need):
- Park and follow for any window. See the verdict below.
- Room, Feel, Side, Swap, resize grip, tab reorder: 3000+ lines of window management for windows HaploBox does not own. Owner dropped look options (D005).
- fightBook secure layer: 554 lines to regain in combat what the game's book already does.
- Immersive scene, popup keys.

##### Verdict: should HaploBox rebuild any of these windows?
**No.** Cost on their side for the three rebuilt windows: Windows kit 4489 + Character 4545 + Book 5778 + Npc 4106 = 18918 lines, plus about 15400 lines of tests and stub worlds, plus a skin pack for the same frames kept for the swapped-back case. HaploBox covers the same seven windows with 933 lines (Skins.lua 410, Character 177, Spells 15, Quest 218, Vendors 113).

The benefit is look and layout (one talk window, item text beside slots, one spell list). The price is that every job the game did for free must be rebuilt and kept right at each patch: open and close state, Escape, panel placement, combat, casting, dragging, equipping, other addons' attachments, controller focus. Their CHANGELOG shows each of these broke at least once (section 7). Park-and-follow also needs a per-frame poll and writes parent, width and points on protected game frames, which is the opposite of HaploBox's "nothing written on a game frame" rule (Skins.lua:1-3).

For one user who wants simple, proven patterns and every part switchable and off by default, skinning is the right choice. If one window were ever rebuilt, Npc gossip/quest is the least risky (no protected actions, plain API calls, hidden holder is enough), and Character the most risky (borrowed protected buttons).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

Overall verdict: do NOT rebuild any of the five windows. Cost on their side is 18088 lines of window code, 4489 lines of kit and 14802 lines of tests, plus a permanent per-frame poll and a taint rule book. HaploBox is a one-user multibox helper whose owner wants simple, proven patterns; skinning already delivers the look for about 170 lines.

1. (High value, tiny) Never open the game's chat box from addon code. They found that doing so taints the chat box's active/last edit box for the session (tests/test_guards.lua:53-61). OURS does it once: Whispers.lua:177 calls ChatFrameUtil.OpenChat from a reply-link click. Check in game whether that path produces a blocked action after replying to a hidden name; if so, replace with an own small input or a print of the command. Lands in Whispers.lua. Could close part of 06.4. UNVERIFIED that OURS is affected: their evidence is for their own call sites.
2. (High value, tiny) Close a game window with plain Hide(), not HideUIPanel, when our code must close one (Windows/Follow.lua:180-192). Matches our own bag finding (docs/plans/roundoff/01-bugs.md:8, box 01.4). Worth one line in docs/code-rules.md so it is not relearned. No code removed.
3. (Medium value, small) Inspect additions WITHOUT a rebuild: add average item level and a missing-enchant mark onto the skinned InspectFrame as our own child fontstrings, filled on INSPECT_READY and UNIT_INVENTORY_CHANGED with a few delayed re-reads because links arrive up to about a second late (their timing: Inspect/Window.lua:230-240). No NotifyInspect of our own: the game already requested it. Lands in Skins/Character.lua or a small new part, off by default. Roughly 60-100 lines against their 1300. Only if the owner wants it (YAGNI otherwise).
4. (Medium value, small) Key-as-click for restricted calls: a named zero-size button with a CLICK binding makes a key press a hardware click (Lfg/Window.lua:76-95). Useful pattern for any HaploBox key that must call a restricted API. Lands wherever such a key is needed; no current need in this sub-area.
5. (Low-medium, small) Secure overlay placed by coordinates over a non-secure row, hidden when combat starts (Windows/Cast.lua:1-31; Social/Raid.lua:247-271). OURS already has secure unit buttons in UnitKit (docs/code-rules.md:99); only relevant if a HaploBox window ever needs click-to-target rows. Do not build now.
6. (Low) "Aside" parking (shown, alpha 0, scale 0.001) for frames whose OnHide ends a session (Windows/Follow.lua:40-50). OURS Bags.lua:1006 already parks BankFrame under a tiny frame; nothing to add.
7. (Reject) The Follow poller, Swap, Lend/Hand/Reclaim/Hold, panel-width writing, the Guild hand-over chain: all exist only because they replace game windows. Heavier than we need.
8. (Reject) Guild slash-macro actions (Guild/Menus.lua:39-54): only needed when the game's own buttons are hidden.

## 6. What HaploBox does better or has that they lack (keep)

### Quests, guides and world data

- Guides: steps, route, team queue, Skip and undo (Guide.lua:1-21), guide window (GuideWindow.lua), profession guides.
- Arrow routing over walked ground, flights, crossings, ships, teleports and team portals (GuideArrow.lua:47-58, 154-364).
- Own quest facts, recorder and parity report; QuestieDB optional (QuestDB.lua:1-11, QuestFacts.lua, GuideRecorder.lua, QuestParity.lua).
- Own minimap and world map pins with team needs, town services and level filters (QuestPins.lua:1-13, 40-92; TownServices.lua:1-11).
- Safer auto accept with reasons (Quests.lua:285-328); escort handling (605-629); per-kind gossip (Gossip.lua).
- Team: share, abandon, reports, follower progress (Quests.lua:167-219, 459-559; TeamQuests.lua).
- Typed secret readers (Core.lua:70-114) and tagged touch points (`-- blizzard:` tags, e.g. QuestTracker.lua:37, GuideArrow.lua:376, 385).
- Behaviour tests per feature: test_guide.lua (2044 lines), test_questpins.lua (1666), test_guidearrow.lua (830), test_questlog.lua (708), test_automation.lua.

### Info panel: XP bar, meters, threat, minimap, data texts

- Gatherer map on follower windows (Minimap.lua:320-369).
- System button strip that clicks the game's own micro buttons securely (Minimap.lua:125-150).
- Leader aggro warning using team roles (Meters.lua:548-579) and the tank's target as threat mob (Meters.lua:107-120).
- Meter windows that dock, move as a unit, resize together, with undo and validation of received layouts (Meters.lua:300-357, 698-802; tests/test_meters.lua:670-885).
- Per-view visibility (`meterShowOn`, Meters.lua:21, 515).
- Zero idle work in meters (Meters.lua:589-604) and data bars (DataBars.lua:237-240).
- `Kit.WhenSafe` / `Kit.ParkBlizzard`: one helper that waits for combat end and Edit Mode close and can give a frame back without a reload (UnitKit.lua:673-695).
- LibDBIcon's own list and callback for button discovery (MapButtons.lua:75-81, 187-188): exact, no heuristics for the common case.
- `GetMinimapShape` replaced only while our map owns the Minimap (Minimap.lua:313-318); theirs replaces it at load (Minimap.lua:214).
- Every game touch point tagged `-- blizzard: <id>` (e.g. Minimap.lua:110, 128, 374, 596; MapButtons.lua:63; DataBars.lua:246).
- Secret test double that fails on any compare, sum or join (tests/test_meters.lua:7), exercising the same rule theirs states in prose.
- Size: the whole area in ~2,150 lines.

### Quality of life

- Parts register events only when switched on (Loot.lua:305-322) — theirs always listens and filters (Errors.lua:74-75).
- Fast loot skips locked slots, secret-safe (Loot.lua:223-224).
- BoP loot/roll confirm that proves the click was the player's own (Loot.lua:179-303; tests/test_loot.lua:383-499).
- Flight: Frequent Flier factor, times stored bonus-free (Flights.lua:137-142, 284); exact-route keys so a time is never reused for a different path (Flights.lua:160, 168; tests/test_flights.lua:177); follow-leader flights.
- Gossip by option kind with a claim order shared with quests (Gossip.lua:74; docs/code-rules.md:34).
- `blizzard: <id>` touch-point tags for patch maintenance (docs/code-rules.md:171) — THEIRS has a grep-rule guard list instead (tests/test_guards.lua).
- Vendor sell/repair with per-item settle check (Vendor.lua:55-95), hazards via client-played aura sounds (Hazards.lua:1-6), supplies, death controls, streamer mode, holidays, escorts, error catcher.
- Interact glow still ships; THEIRS gave theirs up.

### Skins and the world map

- Small engine with explicit per-window lists; nothing guessed by shape (O:Skins.lua:355-361).
- Secret-aspect and forbidden gate before any anchor or write (O:Skins.lua:25-32).
- No polling: Skins runs nothing while windows are open or closed.
- Map pins through the game's data-provider and pin-pool contract (O:QuestPins.lua:790-860), so zoom, culling and clicks are the game's.
- Contract tags on every game touch point, checked by the test runner (O:docs/code-rules.md:171-193).
- Keyed, ordered after-combat queue with per-entry error report (O:Core.lua:1997-2018).
- World map coordinates and the fade CVar hold with restore (O:WorldMap.lua:44-67, 122, 156).
- Map place stored per layout profile and validated (O:WorldMap.lua:75).
- Off by default, one switch, reload to change: no restore code to maintain (THEIRS also needs a reload to switch off, T:Engine.lua:395-396).

### Rebuilt windows A: window kit, Character, Book, Npc

- No write on game frames beyond alpha and a child backdrop; no idle work; no secure frames (Skins.lua:1-3).
- `usable`/`AnchorSafe` gate before touching or anchoring to a game frame (Skins.lua:25-32; SpellbookPages.lua:59-87).
- Own trainer database and Training page with costs, with no external addon (Training/*.lua; TrainingTab.lua).
- Spell Macros page (SpellMacros.lua).
- Auto-pick of service gossip options with a claim so only one feature answers GOSSIP_SHOW (Gossip.lua:51-75).
- Sell greys with per-item confirmation that the slot emptied, and guild-first repair (Vendor.lua:57-116).
- Bars/keys/macros transfer with undo (Loadout.lua).
- Contract markers (`-- blizzard: ...`) on every game touch point (Skins/Character.lua:10, 58, 73; docs/code-rules.md:180-193).
- Casting, dragging and equipping in combat work because the game's own frames do it.
- Everything here is off by default and switched by /reload (Skins.lua:400-402; Vendor.lua:11).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

- Zero idle cost and no polling for window skins (Skins.lua:404-410) against a permanent per-frame watcher (Windows/Follow.lua:438-441).
- Game frames stay where the panel manager put them; no SetParent, SetWidth or Hide on Social, LFG, Guild, Inspect or Legacy frames (Skins.lua:1-3). Every protected action keeps working untouched, in and out of combat.
- usable() gate (forbidden + secret aspects) before any touch (Skins.lua:23-32); theirs checks IsForbidden in the swap link only (Windows/Swap.lua:106).
- Touch points are traceable by "blizzard:" tags and contracts (Skins/Social.lua:7, 13, 48, 84, 98; docs/code-rules.md:178-199); theirs relies on comments and a line-pattern guard list.
- Whole feature off by default and one switch (Skins.lua:400-402); theirs is on by default per window.
- Multibox features they have nothing like: whisper forwarding and reply relay (Whispers.lua), leader invite auto-accept and role check auto-answer (Core.lua:1622-1628, 2058-2064), guild KOS sync (EnemyGuild.lua).
- Kit.ParkBlizzard is Edit Mode aware (UnitKit.lua:591-595, 680); their Follow only checks combat (Windows/Follow.lua:167-178).

## 7. Their known problems in this area (do not inherit)

Across the area the same lessons repeat in their CHANGELOG and guard tests: structural calls on the game's managed frames (the objective tracker, the minimap cluster) break the world map or black out the minimap; panel-manager calls and panel layout writes from addon code leave marks that block a later protected call; scripts of an addon on pieces inside a game-opened window can block the window's own protected setup in combat; opening the game's chat box or a game popup from addon code marks it for the session; every job a replaced window did for free (Escape, placement, combat, casting, dragging, other addons' attachments) broke at least once.

### Quests, guides and world data

From CHANGELOG.md (lines name the entries; I did not re-read each for this file): 43, 44, 314, 450, 509, 520, 594, 653, 739, 886, 1195, 1249, 1253, 1345, 1530, 1688, 2026, 2135, 2211, 2408, 2420, 2508, 2514, 2824, 2964. Themes:
- World map breaking after structural calls on the game tracker, which led to the starve and the guard rule (tests/test_guards.lua:36-47).
- Waypoint written while the map is open tainting the map (Q/Route.lua:119-146).
- Journal as a child of the map blocking pin refresh in combat, which led to the own holder (Q/Journal.lua:1-10).
- Own map pins given up for Questie's (CHANGELOG.md:2408, 2508).
- Smart routing given up (Q/Route.lua:9-10).
- The tracker toggle needs a reload (Q/Module.lua:58-72).
- Location data needs a second addon; without QuestieDB there are no spots (Q/Spots.lua:30-41).
- Size: tracker, rows and journal are thousands of lines for one list.

### Info panel: XP bar, meters, threat, minimap, data texts

Minimap going black or empty, fixed repeatedly over many releases:
- CHANGELOG.md:2042, 2142, 1905, 1893, 1876, 1840, 1685, 1654, 1245, 61 (cities, indoors, dungeons, after reload, after fading, after the screen dims). Causes named in code: hiding the cluster (Minimap.lua:1099-1101), rewriting unchanged anchors/size/mask (1126-1128), partial transparency (1001-1006), login fade-in at alpha 0 (Panel.lua:1196-1203), HybridMinimap under the panel background (Minimap.lua:1059-1062).
- A forced-zoom workaround was visible to players as the map zooming by itself (CHANGELOG.md:1893; Minimap.lua:880-881); the later version does it only once per loading screen while the map is visible.
- Rotating square map spilled outside the panel (CHANGELOG.md:1962); quest areas and the arrow ignore alpha (CHANGELOG.md:1571, 861, 749; Minimap.lua:984-987).

Hooks and taint:
- Hooking a game frame's SetPoint produced thousands of "attempt to call a nil value" errors (Minimap.lua:43-45); same for method hooks on buttons that the game calls from protected code (Drawer.lua:237-239) and on Edit Mode system frames (XPBar.lua:663-665). CHANGELOG.md:3179 lists the armor figure among the affected frames.
- Opening game windows from addon code: guild window broke officers' rank settings (CHANGELOG.md:1838; DataTexts.lua:1072-1078); controller mode "action blocked" after clicking gold/bags/gear/friends (CHANGELOG.md:1248); blocked world map after using their windows (CHANGELOG.md:342; tests/test_panel_taint.lua:1-16).
- Invites in a fight raised "game blocked" warnings from the info panel (CHANGELOG.md:508); minimap errors in a fight (CHANGELOG.md:2295).

Drawer:
- Stutter while pin addons add pins (CHANGELOG.md:1760) and errors when addons fill the map with icons (CHANGELOG.md:2142) led to the crowd guard (Drawer.lua:414-452).
- Masked or round icons errored at login (CHANGELOG.md:1755, 2295; Drawer.lua:179-190).
- Pins collected as buttons and duplicate buttons (CHANGELOG.md:2355).
- Clock stealing clicks from drawer icons because the cluster is a toplevel frame (CHANGELOG.md:380, 271; Drawer.lua:785-788).

Meters and threat:
- Long decimals for small per-second values in combat (CHANGELOG.md:2068; fix at Meter.lua:134-137). Out-of-combat per-second value from the game far off (Meter.lua:247-248).
- Lua errors from the header total in a fight (CHANGELOG.md:1246; MeterHeader.lua:176-216).
- Threat meter stopped updating in dungeons until reload (CHANGELOG.md:1247) and a combat-only threat window came back only for the first fight (CHANGELOG.md:877).
- Reset flipped Overall back to Current (CHANGELOG.md:1624; Meter.lua:959-966).
- Same spell listed twice, extra swings as separate rows (CHANGELOG.md:654, 430).
- Spec icon stays secret even out of combat (Meter.lua:197-199), consistent with CLIENT marking it SecretValue (DamageMeterDocumentation.lua:203).

Data texts:
- Text jiggle as numbers change width (CHANGELOG.md:1048); gold cut off as it grows (CHANGELOG.md:25); hearthstone text reacting to the global cooldown (CHANGELOG.md:1909); broker texts showing sample data (CHANGELOG.md:1424); login error with some broker addons (CHANGELOG.md:1961).

General cost: "rereading the same things" in minimap, data texts and tracker was a performance fix of its own (CHANGELOG.md:531, 1307, 2131).

### Quality of life

- **Object glow removed**: soft-target/nameplate CVars were suspected behind nameplates vanishing until /reload (CHANGELOG.md:1749, 1723, 1727, 1682). Their note: an addon-written `SoftTargetIconInteract` stays tainted in a cached copy the nameplates read (Defaults.lua:53-56; they now only "forget" it). OURS writes that same CVar with SetTempCVar (InteractGlow.lua:109, 133). I found no `SetCVarCachable` call for it in the Forever client source (grep of wow-ui-source-forever shows only buff/action/cooldown CVars) — so their cause is UNVERIFIED against this client; still the one thing to watch in box 05.8's long-session check.
- **Sparkles turned off Self Highlight** by writing outline-mode CVars; fixed by touching one CVar only, plus a one-time repair (CHANGELOG.md:270, 370; Sparkles.lua:20-22, 109-124).
- **Train all**: blocked-action error in Beast Training (CHANGELOG.md:3316); learned new professions / showed at pet trainers (2887); always showed 0 (3409); now asks before spending (1871 — the ask is not in Trainer.lua as read; UNVERIFIED where it lives).
- **Flight timer**: counted from a time saved over an older longer route (369); ran out early on long/multi-stop flights (433); "almost there" with minutes left (595); login error (1463); learning unreliable / reverse routes (1502); lost on relog (163). All are consequences of learned-time trust; their fix is TRUST/AGREE/doubts (Flight.lua:37-39, 106-113). Ours avoids most by exact-route keys.
- **Loot feed**: Lua error on skill-up in some locales (1534) — from matching localized chat format strings (LootFeed.lua:8-11, 47); stack count stuck (2572).
- **Battleground timers**: stuck at 0:00 on retake (164); shift-click broke twice (126, 141) — the secure-overlay approach is fragile.
- **AFK screen**: UI came back early during NPC talk (1314); faded frames stayed (1458); 3D portraits errored while the screen fades (1489).
- **Options**: red error at login from a slider declaration (879).
- **Popups/taint (cross-cutting, relevant to our Loot/Death/Vendor StaticPopup_Hide calls)**: running StaticPopup_Show or ConfirmDeleteItem from addon code tainted the game's popups and blocked logout/leave-group (tests/test_guards.lua "static-popup", "confirm-delete-item"). Ours never calls StaticPopup_Show in these files but does call StaticPopup_Hide (Loot.lua:247, 263; Vendor.lua:144; Death.lua:29-31) — same shared-state risk class, UNVERIFIED in game.
- **Always-on defaults**: most decoration is on by default (Defaults.lua:92, 117-119, 142, 165-166, 186-193) — opposite of our off-by-default rule.

### Skins and the world map

- Method hooks on game objects caused "call a nil value" floods in the game's protected calls; reviewed and removed area by area (T:tests/guards_allow.lua:3-7; T:tests/test_guards.lua:235-236; T:CONTRIBUTING.md:60-62).
- A hook placed on a texture of a secure item button (the slot background in a bag) led to failures in calls the client makes itself (T:Kit.lua:296-300).
- A script on a piece inside the world map tainted quest pin placement; opening the map in a fight raised a blocked-action warning (T:tests/test_mapopen.lua:4-10; T:CHANGELOG.md:509, 649, 707; T:MapPins.lua:350-352; T:MapMove.lua:328-333; T:Kit.lua:736-739).
- A script on a control inside a confirm box tainted the box's Cancel with the controller UI on (T:Kit.lua:1020-1029; test T:tests/test_skins.lua:869-904).
- Touching a forbidden frame raised an uncatchable error that stopped all skins at login (T:Kit.lua:48-50).
- Reading a field of a client-locked table errored in the guild window (T:Kit.lua:63-65; T:CHANGELOG.md:454, 1578).
- ScrollBox ForEachFrame on a list with no view yet errors (T:Kit.lua:2146-2149; T:CHANGELOG.md:1047).
- A secret number in a context-menu row caused an error (T:CHANGELOG.md:1594).
- Setting a waypoint from addon code with the map open taints the waypoint pin (T:MapPins.lua:259-263).
- HideUIPanel from addon code taints the panel manager; they hide game windows another way (T:GameMenu.lua:56-58). Adding a button through the game menu's own AddButton tainted controller close (T:GameMenu.lua:88-97; T:CHANGELOG.md:47).
- StaticPopup_Show from addon code taints shared popup state (T:tests/test_guards.lua:68-76).
- Hook on a frame's SetPoint made the game's protected layout of roll popups fail (T:GameMovers.lua:4-7).
- Skinning a third-party guide addon on every refresh slowed the game (T:CHANGELOG.md:2421).
- Fade/ghost effects on game windows caused a white flash and a window popping back (T:CHANGELOG.md:3072); the map opened blank once (T:CHANGELOG.md:3123).
- Another addon replacing the map's SetScale defeated the grip (T:MapMove.lua:69-80; T:CHANGELOG.md:240).
- Roll cards stuck after the group broke up; a second toast over the card (T:CHANGELOG.md:683, 1018, 1211).
- Map opened/closed froze for a moment on a controller (T:CHANGELOG.md:1372).

### Rebuilt windows A: window kit, Character, Book, Npc

From CHANGELOG.md (user-facing lines) and code comments:
- Closing their spellbook in a fight led to an error on every later cast (CHANGELOG.md:21); cause described at Book/Fight.lua:75-79.
- Blocked action when opening the world map or a profession window after using their windows (CHANGELOG.md:342); cause: HideUIPanel from addon code (Windows/Follow.lua:180-186).
- Blocked action bar error when the spellbook closes; errors dragging spells in a fight (CHANGELOG.md:1376); cause: written layout attributes (Windows/Follow.lua:71-78).
- Opening a game window during a fight gave a blocked action (CHANGELOG.md:1281).
- Controller buttons blocked until reload after the game's page change ran from addon code (CHANGELOG.md:47, 1141, 1248; Character/Follow.lua:125-129).
- Quest page Back button caused a blocked action and was removed (CHANGELOG.md:1249).
- Talents key with the world map open; floods of spellbook errors in fights (CHANGELOG.md:1285); the minimized-book case at Book/Window.lua:193-213.
- A click after scrolling could cast the wrong spell (CHANGELOG.md:2419).
- Character closed with X in a fight needed two key presses (CHANGELOG.md:2043).
- Game's own character window: slots unclickable after login, slots under the model (CHANGELOG.md:880, 939); fix at Character/Slots.lua:531-554.
- Character model invisible or flickering on open (CHANGELOG.md:3021); cause: alpha animation on an ancestor of a 3D model (Windows/Feel.lua:5-7).
- Equipment set picker crashed the client on Mac (CHANGELOG.md:588).
- Mashing Space sent the quest completion twice (CHANGELOG.md:2267; Npc/Window.lua:105-114).
- Reward items stuck on "retrieving" (CHANGELOG.md:1427; Npc/Window.lua:899-905).
- Parked QuestFrame ran its reward code on a late item event and errored (Npc/Window.lua:968-975; tests/test_npc.lua:45).
- Dropping a bag item on the vendor bought instead of sold (CHANGELOG.md:850).
- Train all in Beast Training caused a blocked action (CHANGELOG.md:3316).
- Showing a parked frame from addon code broke Guild Control for the session (Windows/Follow.lua:270-274).
- Hiding the drag's own secure button inside OnDragStop stopped the client drawing nameplates until WorldFrame was re-shown (Windows/Cast.lua:130-134).
- Text and tab widths measured under the 0.001-scale holder came back screen-wide and need a refit pass (Windows/Follow.lua:114-154).
- Other addons that take a parked frame (TSM vendor) need away-detection (Windows/Follow.lua:26-29, 342-354).

The one that applies to OURS today: Train all in Beast Training / pet trainers (Vendor.lua:170-179 shows the button on every TRAINER_SHOW).

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

- Guild: inviting, promoting, demoting and removing from their window stopped working and had to be rebuilt on secure macros (CHANGELOG.md:424; Guild/Menus.lua:34-62).
- Guild: opening the guild window from addon code broke officers' rank settings; Guild Control runs tainted when loaded or shown from addon code (CHANGELOG.md:1838; Guild/Window.lua:7-10; Windows/Follow.lua:270-274).
- Guild: errors when switching communities in a boss fight, empty roster in battlegrounds, error in dungeons (CHANGELOG.md:378, 453, 830) = secret values in chat lockdown.
- Social: Add Friend and Broadcast were blocked by the game (CHANGELOG.md:2147); Recent Allies showed a "blocked" warning (CHANGELOG.md:1935); whisper buttons caused chat errors (CHANGELOG.md:855).
- Group finder: errors in boss fights from the listing (CHANGELOG.md:309); picking an activity got a blocked call (tests/test_lfg.lua:313); writing the "all levels" CVar tainted the game's own search (Lfg/Window.lua:331-336); a note typed without an authenticator was never seen by others (CHANGELOG.md:747).
- Panel manager: HideUIPanel from addon code taints later ShowUIPanel (world map pins blocked) (Windows/Follow.lua:180-186); UIPanelLayout attributes written by an addon stay tainted (Windows/Follow.lua:71-78).
- Aside holder side effect: text measured at scale 0.001 made fit-to-text buttons and tabs come back screen-wide; needs a refit pass (Windows/Follow.lua:114-154).
- Accepted gap: first open in combat before parking shows the game window (Inspect/Window.lua:6-7).
- Guesses they flag themselves: 30 s late-answer window for /who (Lfg/Lookup.lua:31), whether SendWho works from a timer (Lfg/Lookup.lua:19-20), clubs-loaded after reload (Guild/Data.lua:307-308).
- Guard rules born from breakage: no LoadAddOn of game addons, no chat box open, no StaticPopup_Show, single UISpecialFrames maker (tests/test_guards.lua:39-102).

## 8. Their tests for this area

Cross-cutting: tests/test_guards.lua (forbidden call patterns over the source, exceptions in tests/guards_allow.lua), tests/test_hygiene.lua (shared look pieces), tests/test_lag.lua (frames allowed an OnUpdate while idle, an instruction budget, a floor for the fastest ticker), tests/test_panel_taint.lua and tests/test_mapopen.lua (panel-manager calls; scripts inside the world map). All run on LuaJIT against tests/stub.lua.

### Quests, guides and world data

- tests/test_guards.lua: static text rules over the source (1-60 and the rule list): tracker-structural, quest-marker-show, load-game-addon, open-chat, static-popup, special-frames, tooltip-hook, mouseisover. Asserts that a forbidden call pattern appears nowhere.
- tests/test_lag.lua:1-28: an allow-list of frames that may keep an OnUpdate when idle, a Lua instruction budget (1550 solo, 3700 in a fight) and a floor of 0.1 s for the fastest ticker.
- tests/test_quests.lua (4503 lines): behaviour of tracker, items, arrow, route, journal on a stub world (tests/questworld.lua:1-5). Topics start at lines 15, 21, 197, 220, 274, 356, 591, 700, 732, 962, 1013, 1078, 1486, 1582, 1731, 1796, 2005, 2070, 2163, 2329, 2403, 3852, 4460. I read the index of comments, not every assertion: per-test detail is UNVERIFIED.
- tests/test_api_quests.lua (4, 60, 122): API surface.
- Ours for comparison: tests/test_questtracker.lua:68, 155-164 assert the hide and restore of the game's tracker; test_questtracker.lua:138 the right click out of combat; test_guidewindow.lua:208-224 the secure item buttons and combat; test_guidearrow.lua:22-53 the turn maths and "no facing, no direction"; test_automation.lua:128-412 pickup and hand-in rules. Ours has no static guard and no idle budget.

### Info panel: XP bar, meters, threat, minimap, data texts

Harness: LuaJIT against a fake client (tests/stub.lua); the info panel's world is tests/panelworld.lua (fake MinimapCluster, Minimap with zoom and a "picture" state machine that models the empty-map bug, blob setters, DurabilityFrame, XP functions: panelworld.lua:20-66).

- tests/test_infopanel.lua, 178 tests (4,940 lines). Groups: panel placement and meter slide on each side (:16-545); XP bar incl. banked quest XP, vertical, colours, reputation swap (:581-971, 3485-3680); meter rows, secret pass-through (:993), 40-player scroll (:1003), menus, breakdown in and out of combat (:1125-1186), group/instance reset rules (:1322-1431); minimap: moved into the panel and cluster handling (:1746), no rewrites when already in place (:1786), round/rotating (:1842-1919), hybrid map (:2013-2039), protected map in combat waits (:2067), no self-zoom (:2138), redraw after loading screens and after fading (:2156-2290), durability and capture bars (:2290-2374), see-through never hidden (:2473-2636), clock/coords/fps (:2673-2848); drawer: collection, late buttons, unnamed ringed buttons, pins excluded, one library walk, crowded map, compartment square, reorder, masked icons (:2848-3331); "only when changed" work counters (:3680-3855, 4679-4761); threat meter (:3926-4324); report (:4433-4472).
- tests/test_meters.lua, 137 tests (2,746 lines). First checks the fake game's meter itself, including that amounts and names are secret in a fight while class is plain (:11-83). Then windows (:111-476, 670-733), row content and secret rows (:507-642), header incl. secret total width (:761-964), fights (:998-1045), threat look and windows (:1087-1370), hover tip incl. the class+spec GUID map and spell folding (:1404-1648), fight list read only on change (:1707), breakdown window (:1777-1856, 2067-2133), death log (:1891-1940), summary (:1980-2049), options rows (:2160-2265), one failing meter does not stop the others (:1288).
- tests/test_datatexts.lua, 85 tests: per-text events and redraw only on change (:205-243), counting animations, tooltips, secure click paths for guild/character/bags (:713-950), secret names in friends list (:1028), translation coverage (:1048), data bar (:1106-1224).
- tests/test_xporbs.lua, 38 tests: gain pairing across events, secret chat line and GUID (:91), burst counts.
- tests/test_maptrack.lua, 9 tests: filters set after every loading screen, waits in combat, no event loop (:32-128).
- tests/test_tracker.lua, 11 tests: game tracker placed by layout offsets only, Edit Mode left as found (:60-331).
- tests/test_worldwatch.lua, 5 tests: worldtest sequence, combat refusal, stall detection, fps cap, samples (:22-91).
- tests/test_panel_taint.lua, 11 tests: no panel-manager call from addon code on game windows, incl. a scan of shipped files (:98-388).
- Cross-cutting: tests/test_guards.lua scans shipped files for patterns tied to past bugs (rules at :40-100, e.g. special-frames :81, MouseIsOver :93, secret aura update :100); tests/test_lag.lua counts idle OnUpdates against an allow-list (InfoPanel's one entry at :23), a Lua instruction budget (:27) and forbids tickers faster than 0.1 s (:169-181); tests/test_hygiene.lua forbids debug leftovers in shipped files (:1-3).

Ours for comparison: tests/test_minimap.lua (38 tests), test_map_buttons.lua (10), test_data_bars.lua (13), test_meters.lua (~60). Ours cover combat and Edit Mode deferral (test_minimap.lua:66, 88; test_map_buttons.lua:96), secrets (test_meters.lua:82, 101, 379). Missing against theirs: a model of the empty/black map, a crowded-map case, a panel-manager taint check, an idle-work budget.

### Quality of life

LuaJIT against tests/stub.lua, `T.test(name, fn)`.

| File | Lines | Tests | What they assert (from names) |
|---|---|---|---|
| tests/test_qol.lua | 2407 | 149 | delete fill (24-36); fast loot incl. modifier flip and throttle (55-79); train all: affordable only, slow server no double buy, no plain cost skipped, no new profession, pet trainer, /reload, window close (113-181); quests (210-292, 962-970); cinematics (316-323); tutorials CVar keep/give back (346-369); camera never written at 100 %, limit probe never in a fight (400-487); gossip (510-541); sparkles incl. combat wait and own-vs-player writes (598-732); quiet errors + soft tick + secret type (832-950); error text (999-1144); fishing click/bait/scenes (1181-2096); tracking (2151-2216); old glow CVars restored once (2226); cursor ring (2265-2329) |
| tests/test_flight.lua | 914 | 52 | count up then learn; path-table estimate; trust/agree; reload and login resume; gossip-started flights; early landing not learned; pieces/sizes; map tooltip (856-900) |
| tests/test_lootfeed.lua | 844 | 42 | (names not expanded) |
| tests/test_battleground.lua | 1157 | 52 | |
| tests/test_afk.lua | 500 | 32 | |
| tests/test_campfire.lua | 683 | 28 | |
| tests/test_lastlight.lua | 586 | 27 | |
| tests/test_zonetitle.lua | 449 | 21 | |
| tests/test_repbanner.lua | 216 | 12 | |
| tests/test_levelup.lua | 121 | 7 | |

Cross-cutting: test_guards.lua (521) scans shipped lines for patterns that broke the game, with an allow list (guards_allow.lua:203-215 lists per-file counts for QoL files; which rule those counts belong to is UNVERIFIED); test_hygiene.lua (634) no debug/temp code; test_lag.lua (282) idle-frame Lua instruction budget and no unlisted idle OnUpdate (test_lag.lua:3-28).

Ours for comparison: tests/test_flights.lua 356 lines / 22 tests; test_interface.lua 168 / 14; test_loot.lua 507 / 36; test_errors.lua 574 / 38; test_automation.lua 555 / 31. Ours has no test for Train all guards (none exist to test) — grep of test names in these five files shows no trainer case (other test files UNVERIFIED).

### Skins and the world map

- T:tests/test_skins.lua (5,810 lines, 136 tests): each window's look; load-on-demand and late windows (555, 829, 1576); switches and migration (598-665); no addon script inside a confirm box, macro window, ready check, guild card (869, 954, 1109, 3651); walker budget, combat pause, once-only work (1243-1280, 1353-1425); mask instead of hook (3840); "no hook on its methods" for tabs and lists (4245-4308); secret sizes/colours (3935, 3976, 5688); map drag, grip, slim row, reveal, pins, levels (2680-3445); window scale and drag (4311-4499, 5307-5484); OpenMap stand-down (5067-5160).
- T:tests/test_addonskins.lua (2,195 lines): wait for addon, broken skin named once and stopped, switch off, per-addon cases (28-88 and following).
- T:tests/rollworld.lua: a fake roll world (roll API, loot history, chat strings, popups) driven by Drop/Pick/Roll/Win (1-5).
- T:tests/test_guards.lua: scans shipped files for banned patterns; method hooks need an allow-list entry with a reason (235-263); no SetScript on a game global (265-279); UISpecialFrames inserts only through one helper (77-82); no StaticPopup_Show (68-76); bare pcall budget per file (206-233).
- T:tests/stub.lua AddonScriptsInside: lists addon-owned scripts on the children of a frame, used as a taint-shape assertion (2324-2362).
- T:tests/test_mapopen.lua: no addon script inside the world map for the show/hide/size/enable set (4-10, 74).
- T:tests/test_lag.lua includes the skins module in its idle per-frame count (30).

### Rebuilt windows A: window kit, Character, Book, Npc

LuaJIT against a stub client; each area has a fake "world" (tests/charworld.lua 733, bookworld.lua 894, npcworld.lua 860 lines).
- tests/test_character.lua (4668 lines, 277 tests): gear lines, ammo slot, repair states (lines 45-114); the fake game window toggles like the game's (line 31).
- tests/test_character_addons.lua (2 tests): another addon's popup is moved onto their window, also when created late (lines 46, 70).
- tests/test_character_pet.lua (22 tests): Pet tab presence and content (lines 34-184).
- tests/test_book.lua (29 tests): game book held aside on load (41); keys open theirs on the right page (86, 108); their X closes the game's (149); Escape and loading screen close both (160); fightBook off hands the game's book back at combat start (176); panel width stays the game's (197).
- tests/test_book_fight.lua (28 tests): key in a fight opens theirs with no error (51); cast button per spell, none for a passive (73); wheel scrolls buttons and list together (88); Escape and X close through the layer (141); closed in a fight, the game's book opens clean afterwards (178); window cannot move in a fight (233).
- tests/test_book_spells.lua (49), test_book_spend.lua (28), test_book_talents.lua (39), test_book_training.lua (19): list content, staging through the game's calls, tree layout, "What's Training" tab.
- tests/test_npc.lua (2947 lines, 170 tests): frames parked (36); parked quest frame never runs its reward code (45); option picked by order index, quest by id (161).
- tests/test_npc_trainer.lua (29): trainer stays open under the aside holder (51, 63); click only picks, Train learns (100); Train all needs a second click (195); no key spends money (227).
- tests/test_npc_popups.lua (8), test_npc_pad.lua (2), test_api_windows.lua (22, plugin API on vendor tiles).
- Cross-cutting: tests/test_guards.lua:248 (object-method hooks need an allow-list entry), :266 (no SetScript on a named game frame), :507 (following windows pass escape = false); tests/test_lag.lua:98-113 (no new idle OnUpdate; Windows/Follow.lua is a listed exception at line 15); tests/test_hygiene.lua (no debug code, no accidental globals).

Ours for this area: tests/test_training_tab.lua (page opens, closes on the book's own navigation, secret book keeps it closed: lines 55-217), tests/test_training.lua, tests/test_loadout.lua, tests/test_gossip.lua, tests/test_vendor.lua, tests/test_skins.lua (last three exist; not read: UNVERIFIED content). No tests/test_spellbook*.lua exists.

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

LuaJIT against a stub client; each window has a "world" file that fakes the game side (tests/socialworld.lua:1-22 describes ToggleFriendsFrame, deferred tab, BN friends, hardware-only calls, raid roster). Tests advance frames by running timers, the follower tick and motion drivers (tests/test_social.lua:11-23).
- test_lfg.lua (1651): on by default, swap both ways without reload, game key opens theirs without searching, closing theirs hides the game's, categories at level, tab click searches, secret zone left out (tests/test_lfg.lua:101-450).
- test_lfg_filters.lua (1014): role, class, level, playstyle filters; secret counts pass filters; filter in a boss fight (lines 216-461).
- test_lfg_lookup.lua (503): one lookup at a time, not found, asks only from the click, game's Who list left listening when open (lines 78-424).
- test_lfg_order.lua (270), test_lfg_rows.lua (535): sort order, no friend/guild call with marks off, secret names never asked about; boss fight shows one notice and no rows; 15 s search timeout (rows 340-377).
- test_lfg_say.lua (318): message tokens, 2 s rest, nothing sent in chat lockdown, long message split (lines 50-192).
- test_lfg_whispers.lua (1077): log with class and level, pages built on first show.
- test_social.lua (2212): O opens theirs, invite restrictions by faction, raid behaviour.
- test_guild.lua (2678): plain rows, lockdown compares nothing, burst of events fires once, window never calls ToggleGuildFrame or loads a game addon (line 427), swap in a fight never shows the game's window from addon code (line 361), Escape closes (line 264), opens in a fight (line 273).
- test_inspect.lua (561), test_inspect_stats.lua (351): opens in the game's place, second inspect while open, combat-before-park falls back to the game's, late links, stale re-read dropped, secret guid cases (lines 50-295).
- test_legacy.lua (728): game addon never loaded by them, pages built on first show, both keys, challenge filters as the game's.
- Cross-cutting: test_guards.lua:104 (rule list), :248 (every method hook on an allow-list with a reason), :266 (no SetScript on a game frame), :507 (followers leave Escape to the game); test_lag.lua:98-136 (idle per-frame budget, Whispers tab glow costs nothing); test_hygiene.lua (widget and style discipline).

## 9. Open Roundoff boxes this area touches

### Summary

| Box | Could their approach close it? |
|---|---|
| 06.1, 06.4, 06.7 (skinned windows and a dungeon with every part on, no blocked action) | Not closed: they are play checks. Ideas 3, 6, 7, 9, 10 remove likely causes beforehand; idea 11 gives evidence instead of waiting for a blocked action; their problem lists in section 7 are a checklist of what to try |
| 06.2 (socketing, dual spec, vehicle bar) | No |
| 06.3 (gatherer map on a follower) | No; idea 14 touches the same code, so not during the check |
| 06.5 (meter places after /reload) | No |
| 01.1, 01.2 (popup button without its left edge) | A hypothesis only: our edge sits on a child frame one level below the button (Skins.lua:68-70); THEIRS draws edges on the control (DaylightUI_Skins/Kit.lua:195-207) |
| 01.9 (flight timer on a route flown before) | No; idea 18 makes it easier to see |
| 01.10, 01.11, 10.3 (cost in a busy city, /hb cpu) | Idea 12's idle count is a lasting replacement for the probe; it does not measure event cost in a city |
| 02.1 (probes) | THEIRS says the dungeon-entrance API is empty for Forever's new dungeons (DaylightUI_Skins/MapPins.lua:71-76), which predicts the first probe; world coordinates converted per map are the fallback |
| 02.5, 02.8 (guide session, dungeon guide) | Ideas 4, 5, 8 remove three things that could show there |
| 02.13, 02.14 (retire QuestieDB) | No: THEIRS depends on QuestieDB more than OURS |
| 03.x (rares), 04.x (profession guides), 09.x (arrow in dungeons) | No counterpart in THEIRS |
| 05.8 (interact glow) | Not closed; idea 16 says what to watch |
| 08.2 to 08.4 and styling-list A1 to A6, B25 to B28, B31, B37 | No technique to take beyond "one shared title and text-colour source", which the styling pass already proposes; their layouts are out of bounds |
| 07.x (dropped, D005) | Window drag and scale, look options and tracker comfort stay out unless the owner reopens them |

No open box covers ideas 1, 4, 5, 8, 9 or 12. They are bug-class and would be new boxes under subject 01. No open box asks for a rebuilt window, data texts, more meter modes or any QoL decoration.

### Quests, guides and world data

| Box | What it is | Could their approach close or help it? |
|---|---|---|
| 02.5 (owner) | Session checking guide window, arrow, stutter | Helps: ideas 2 and 7 remove two things that could show there (map taint from the waypoint, sampler cost). Does not close it; it is play |
| 02.8 (owner) | Dungeon guide: Guide page, tracker and window agree | Helps: this is where a taint from the Guide page inside the map (idea 8) or from the tracker hide (idea 1) would be seen |
| 02.13, 02.14 | Decide on QuestieDB; retire its reader | No. Theirs depends on QuestieDB more than ours (Q/Spots.lua:30-41); nothing to learn |
| 02.1 to 02.4, 02.6, 02.7, 02.9 to 02.12 | Probes, recorder, facts, trial | No. Theirs has no guide or recorder |
| 01.11 (agent) | Cut the costliest handlers, remove `/hb cpu` | Helps: their idle budget test (tests/test_lag.lua) is a lasting replacement for a temporary probe. Rebuild small: count OnUpdate scripts and tickers left running idle |
| 01.4 (done), 01.13 | Blocked actions | Related pattern only: ideas 1 to 3 remove three more addon-code paths into game UI |
| 07.6 (dropped, D005) | Quest tracker comfort | Idea 6 (item buttons) belongs here if the owner reopens it; carried-over.md:50 says remarks from play become boxes |
| 03.1 to 03.6 | Rares | No. Theirs has no rare finder |
| 09.1 to 09.3 | Dungeon navigation | No. Their arrow gives up when the map size is unknown (Q/Arrow.lua:86-90) |
| 05.3, 05.15, 05.16 | Event givers, quartermaster pins | No. Theirs has no pins |
| styling-list B25 to B28, B40 to B42, A1 to A6 | Look of tracker, guide window, page, arrows, pins | No technique to take; layouts of theirs are out of bounds by the licence rule |

No open box covers ideas 1 to 4. They would be new boxes under 01 (bugs) since they are taint risks, not features.

### Info panel: XP bar, meters, threat, minimap, data texts

| Box | What it is | Could their approach close it? |
|---|---|---|
| 06.3 (06-skins-and-carried-checks.md:9; carried-over.md:12; manual-actions.md:59) | Owner's in-game check of the gatherer map and view swap | No. Theirs has no gatherer map. Ideas 3 and 4 touch the same `take()` path, so do them before the owner's check, or not until after it. |
| 06.5 (06-skins-and-carried-checks.md:11; carried-over.md:10; manual-actions.md:53) | Owner's check that meter windows keep their places after /reload | No. Pure in-game confirmation of our own layout code. |
| 01.4 (01-bugs.md:18, 38), done | HaploBox no longer opens or closes the game's bags from its own code, incl. the minimap cells | Already closed our way. Their secure /click overlay (DataTexts.lua:1102-1137) is the route if clicking a cell should open a game window again (idea 9). Idea 7 is the same class of risk for the game-menu button. |
| 08 styling pass, styling-list.md A1, A6, A7, A9 (:11, :16, :17, :19) | Title looks, button heights (meters' Clear is 14), backgrounds, layers (minimap and XP bars low, gatherer map lowest) | Reference only. Their meter header uses hover-only icon buttons (tests/test_meters.lua:803), which would remove the Clear button's odd height, but that is a look decision for the owner's marks. |
| styling-list.md B11 (:37) XP and reputation bars | Marked even | No change needed. Idea 10 would add a band; keep it out of the styling pass. |
| styling-list.md B12 (:38) Minimap text sizes | Clock 14, zone/coords 12, row 11 | Theirs uses one size (11) for clock, fps, coords and zone (Defaults.lua:112-116). A data point for the owner, not a fix. |
| styling-list.md B13 (:39) Addon button bag | Dimmed icon, panel without title | Theirs strips button rings and crops icons into uniform squares (Drawer.lua:165-198). That is heavier (it edits other addons' textures and caused two bugs, CHANGELOG.md:1755, 2295). Not recommended. |
| styling-list.md B31 (:57) Meters title bar | 16 high with a coloured strip | Reference only. |
| styling-list.md B42 (:68), 03.4 (03-rares.md:15) | Pins on the minimap | Outside their module. Relevant only through idea 2 (blob rings) and the square-shape contract both sides answer (`GetMinimapShape`). |
| 10.1/10.2 (10-program-close.md:25) | Prediction calibration; "jumping minimap pins" was the one confirmed | Not addressed by anything in their info panel. |

No open box asks for more meter modes, LibDataBroker, data text slots or a data bar; none of those should be started under the Roundoff plan.

### Quality of life

- **01.9** (docs/plans/roundoff/01-bugs.md:23; manual-actions.md:39) "flight timer on a route flown before" — owner check. Their approach does not close it; their changelog shows the same class of bug (CHANGELOG.md:369, 433, 595). Our exact-route key already addresses it; the taxi-map tooltip time (idea 3) would let the owner see the stored time before flying, which makes the check easier.
- **05.8** (05-built-parts.md:14; manual-actions.md:48) Interact glow: "still glowing after a long session; nothing left changed". THEIRS' removal history (§7) is the main risk note: watch for nameplates vanishing until /reload and for SoftTargetIconInteract. Their approach cannot close the box; it tells what to look for.
- **05.1-05.3** holidays, **05.4** escort Say Yes, **05.5** error catcher (carried-over.md:22, 26; 05-built-parts.md:7-10): no THEIRS equivalent; not helped.
- **06.1** skins incl. trainer and gossip windows (06-skins-and-carried-checks.md:7): Train all hardening (idea 1) belongs to the same in-game pass at a trainer, incl. Beast Training and a profession trainer.
- **02.1** flight paths on two characters of one account (02-guides.md:12): their id-keyed routes (Flight.lua:128-136) are language-proof; ours keys by name (Flights.lua:292) — fine for one locale.
- **styling-list A2, B30** (styling-list.md:12, 56): flight timer text 13 and outlined — look only; THEIRS exposes sizes as settings (Defaults.lua:152-155), heavier than we need; pick one size in the styling pass.
- **styling-list A9, B43** (styling-list.md:19, 69): interact glow layer/name — no THEIRS counterpart.
- No open box asks for delete fill, cinematics, tutorials, tracking, loot feed or any decoration; adopting ideas 5-9 would be new scope and, per the backlog-before-new-plan rule, goes in as Roundoff chat requests only if the owner wants them.

### Skins and the world map

| Box | Relation | Could their approach close it? |
|---|---|---|
| 06.1 skinned windows in and out of combat (O:docs/plans/roundoff/06-skins-and-carried-checks.md:7) | direct | No; it is an owner check. Ideas 1, 2, 5 reduce what can go wrong before it; ideas 7, 8 are ready answers to likely findings |
| 06.2 socketing, talents with dual spec (06:8) | direct | No; owner check. THEIRS skins the same windows (T:Packs/System.lua:845; Packs/Game/Spellbook.lua:40) |
| 06.4 dungeon with every part on, no blocked action (06:10) | direct | Partly: ideas 3 and 4 remove the map patterns THEIRS found to cause blocked actions; the inside-scripts test gives an offline check |
| 06.7 fix what the checks find (06:13) | direct | Section 5 items 6-9 are the prepared fixes |
| 01.1 popup button missing left edge (O:docs/plans/roundoff/01-bugs.md:7; manual-actions.md:7) | possible | Idea 9 is a hypothesis only |
| 08.2-08.4 styling pass (O:docs/plans/roundoff/08-styling-pass.md:12-14); styling-list C "skinned game windows are checked in 06.1" (styling-list.md:76) | indirect | THEIRS' single look table with a repaint event (T:Kit.lua:105-114, 2517-2533) matches what ours already has in Style tokens; nothing to adopt |
| 02.1 probes (manual-actions.md:10-19) | indirect | THEIRS' note that the entrance API is empty for Forever's new dungeons (T:MapPins.lua:71-76) predicts the first probe's result; idea 10 is the fallback |
| 07 (dropped, D005; 07.5 flat-colour skin) (O:docs/plans/Roundoff-Plan.md:98; 07-settings-and-look.md:19) | none | Window drag/scale and look options stay out |
| carried-over "Skins: every window in and out of combat" -> 06.1; "Dungeon run, no taint" -> 06.4 (O:docs/plans/roundoff/carried-over.md:13, 48) | direct | as above |
| 09 dungeon arrow | none | nothing in this area |

### Rebuilt windows A: window kit, Character, Book, Npc

- **06.1** (owner; docs/plans/roundoff/06-skins-and-carried-checks.md:7): each skinned window used in and out of combat, including quest, gossip, trainer. Their approach does not close it. Idea 2 (taint scan) would make the check faster and give evidence.
- **06.2** (owner; same file:8): talents with dual spec. Their code confirms activation is refused in combat (Book/Spend.lua:187-190); nothing to adopt.
- **06.4** (owner; same file:10; carried-over.md:13): dungeon with every part on, no blocked action. Idea 2 helps; idea 3 documents the rules.
- **06.6** (owner; carried-over.md:20): mentions Spell Macros as a spellbook page; not affected.
- **styling-list A1, A2, A3, A4, B37** (docs/plans/roundoff/styling-list.md:11-14, 63): spellbook pages use a yellow outlined title at 14, edge space 12, own colour constants (SpellbookPages.lua:11-14, 103; TrainingTab.lua:7). Their kit has one header function and one text-colour set for every window (Windows/Frame.lua:179-235). The idea (one shared title and colour source) matches the styling pass 08; the fix lands in Style.lua and SpellbookPages.lua and would remove the local colour tables.
- **08.4** (owner): check after the styling pass; not affected.
- **D005** (docs/plans/Roundoff-Plan.md:98): look options dropped. This rules out adopting wheel scaling, resize and swap.
- No open box asks for a rebuilt Character, Book or Npc window. Idea 1 (Train all safety) is a new bug-class box for subject 01 if the owner wants it.

### Rebuilt windows B: Lfg, Social, Guild, Inspect, Legacy

- 06.1 (docs/plans/roundoff/06-skins-and-carried-checks.md:7): every skinned window in and out of combat, inspect named. Their approach would not close it; it is an owner check. Their problem list in section 7 is a ready checklist of what to try on our skinned Social, LFG, Guild and Inspect windows (boss fight / battleground, guild invite and promote, Add Friend, listing a group).
- 06.4 (same file:10; manual-actions.md:58): dungeon with whispers and windows, no blocked action. Idea 1 (chat box opened from Whispers.lua:177) is the one concrete risk their history points at.
- 06.7 (same file:13): fixes from the above land in Skins/Social.lua, Skins/Communities.lua, Skins/Character.lua, Whispers.lua.
- 01.4 / bank taint (docs/plans/roundoff/01-bugs.md:8, 18): same lesson as their HideGame rule; already fixed on our side, confirms the direction.
- 08.x styling pass and styling-list.md: skinned game windows are excluded there and referred to 06.1 (styling-list.md:76). Not touched.
- 07.4 (wheel scaling, dropped: docs/plans/roundoff/07-settings-and-look.md:18; carried-over.md:51): their Win.WheelScale exists (Windows/Frame.lua:589) but the box is dropped; no action.
- carried-over.md:48 "Skins: every window in and out of combat" maps to 06.1.
No open box asks for a rebuilt Social, LFG, Guild, Inspect or Legacy window.

## Appendix: what the sub-area studies did not verify

### quests

- Nothing was run in the game. Every taint statement is from reading code and the client source.
- Their Layout.lua, Details.lua, Animate.lua, Scroll.lua, Voice.lua, GiverTips.lua: heads only.
- The link "Hide on the game tracker causes a managed re-layout from addon code" is read from the template (UI/.../Blizzard_ObjectiveTracker.xml:3) and the container (ManagedFrameSystem.lua:93-105); the frame's own OnHide script was not read: UNVERIFIED.

### windowsb

- Whether OURS Whispers.lua:177 actually causes a blocked action (idea 1).
- Body of the Guild/Clubs hand-over function (LendOn) and the full Rows/Panel/Filters code were not read line by line; statements about them rest on file headers and tests.
- Per-file behaviour of Guild/Chat.lua, Guild/News.lua, Legacy/Challenges.lua, Legacy/Progress.lua beyond their headers.
- Whether SocialUIFrame, LFGParentFrame and CommunitiesFrame are protected in combat is taken from their comments ("seen in game": Guild/Window.lua:500-501; Social/Window.lua:9-11), not from the client source.

- Rebuilt windows A: three OURS test files (test_skins.lua, test_vendor.lua, test_gossip.lua) and several of THEIRS' Character files were not read in detail.
- QoL: the large decoration files (Campfire, LastLight, Afk, LootFeed, Battleground, Fishing, ZoneTitle) were read by header, wiring and search only.
