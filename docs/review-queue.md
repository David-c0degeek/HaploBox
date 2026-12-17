# Review queue

Commits made while every pair reviewer was out on quota (agy until 2026-12-23, codex and codex-b until 2026-12-19). Each entry lists what to review; the owner authorized solo work on 2026-12-17 on condition that every change is logged here. A reviewer checks each entry against its commit, records the verdict in the entry, and findings are fixed in follow-up commits. The file is removed once every entry has a verdict.

Checks named in an entry ran on the committed bytes: `python tests/run.py` (lint with zero warnings, Blizzard pin check, behaviour tests).

## 1. Guide arrow: travel time after the distance

- Files: Widgets.lua, GuideArrow.lua, tests/test_guidearrow.lua, .luacheckrc, docs/code-rules.md, README.md
- What: `UI.PaintArrow` takes the seconds to get there and appends `HB.MinSec(ceil(seconds))` to the distance. On foot GuideArrow passes the distance over the player's current speed while moving, else the run speed (both from `GetUnitSpeed`, which includes the mount); an unreadable (secret) or refused value shows no time. On a taxi it passes the flight's own time left (`HB.Flights.Left`: the flight bar's known time; none when the time is unknown or has run out); codex-b STOP codex-b:122. No time on arrival or when the place is in another zone.
- Checks: 1986/1986, lint 0 warnings. Mutations caught: "always use the run speed", "no flight time on a taxi", "Flights.Left returns a run-out time".
- Pair unit 60: agy AGREEd the walking ETA (agy:50 on claude:219) before the park; the seat moved to codex-b, which asked for the flight leg's own time.
- Verdict: pending

## 2. Guild window: the Info tab without the parchment

- Files: Skins/Communities.lua, tests/test_skins.lua
- What: `GuildDetailsFrame.Info` and `GuildDetailsFrame.News` are stripped (their parchment, header strips and the metal bars between the sections faded; labels and the edit links stay) and get the same "footer" backdrop as the chat and member areas. Source: Blizzard_Communities/GuildInfo.xml (CommunitiesGuildInfoFrameTemplate) and GuildNews.xml (CommunitiesGuildNewsFrameTemplate): every texture there is unnamed art in the frame's own layers.
- Checks: 1950/1950, lint 0 warnings. Mutations "Info/News not stripped" and "no backdrop" both caught.
- Not touched: the challenge rows are child frames; their check textures keep the game's look.
- Verdict: pending

## 3. Streamer mode (new part, off by default)

- Files: Streamer.lua (new), HaploBox.toc, .luacheckrc (binding names), Core.lua (message kind Sm, policy "leader"; two binding names), Bindings.xml, README.md, tests/test_streamer.lua (new), tests/stubs.lua (GetChildren, GetScale), tests/blizzard/contracts.json (streamer-kept), pins.json, pinned.txt
- Owner's design (2026-12-16/17): each toon its own key; the leader's key toggles the team; hides everything, the game's UI included; keeps unit frames, action bars, enemy nameplates, team frame, decurse bar and cast bars; starts normal at every login and /reload. Owner then asked (2026-12-17) that the game's questions stay too: StaticPopup1-4 (resurrect, summon, trade, invites), ReadyCheckFrame, LFGDungeonReadyPopup.
- How: UIParent:Hide() (what the game's TOGGLEUI binding does through SetUIVisibility, without hiding nameplates). The kept frames, UIParent's direct children found by global name (forbidden ones skipped), are moved with SetParent to a parentless holder that covers UIParent at UIParent's scale (refitted on UI_SCALE_CHANGED and DISPLAY_SIZE_CHANGED), keeping their frame level, and moved back on the way out. Hide and SetParent on protected frames are refused in combat, so a press in combat goes through HB.AfterCombat; a second press in combat cancels it. The leader's team key sends Sm|1 or Sm|0 to the group; only the leader's message is accepted (policy "leader"); the leader's own screen is not touched. Nothing saved.
- Checks: 1958/1958, lint 190 files 0 warnings, Blizzard check ok. Mutations caught: a dialog not kept, the frame level not restored, no combat wait, any team toon accepted as sender, no rescale on UI_SCALE_CHANGED, the team key also switching the leader, frames not moved back.
- To check in the game (not provable outside it): nameplates stay with UIParent hidden; the kept protected frames (unit buttons, action bars, decurse and team headers) keep working from the holder, key bindings included; whether the game shows UIParent again by itself (cinematics, loading screens); whether the StaticPopup frames really are UIParent's children on Forever (the XML gives no parent; if they are not, they already stay shown and nothing changes).
- Review questions: is a name list the right way to choose kept frames, or should each part register its frames; should the team key also switch the leader.
- Verdict: pending

## 4. Guide arrow: to another continent by boat, zeppelin or teleport

- Files: GuideArrow.lua, tests/test_guidearrow.lua, README.md, docs/code-rules.md
- Owner's request (2026-12-16): faster travel for the team with portals, boats and class teleports, team-aware. This entry is the first step: the arrow's "another continent" case.
- What: `crossing()` picks the quickest way to the place's continent: each ship (SHIPS: two docks, kind, side) whose near dock is on the player's continent and far dock on the place's, costed as walking straight to the dock and from the far dock at RUN plus SHIP_SECONDS (120); each teleport the toon knows (TELEPORTS: Mage city teleports, Teleport: Moonglade; spell ID -> the map it ends on, its centre), costed CAST_SECONDS (10) plus the walk from there. A ship of the other side is left out (Alliance boats for the Horde, zeppelins for the Alliance). The dock then becomes the arrow's place, so the same-continent logic (flights, walked crossings, paths) leads there; the where line and NextMove say "<dock> - boat to <dock>". A teleport shows its spell name with no direction.
- Data: the dock places are my own, from public knowledge; the zeppelin docks match the QuestieDB zeppelin masters' spawns (Frezza, Snurk Bucksquick, Zapetta, Nez'raz), the boat docks sit near QuestieDB's dock NPCs (Captain Thalo'thas Brightsun in Ratchet, Bart Tidewater in Menethil). They need an in-game check; a dock off by some yards still leads to the pier.
- Checks: 1960/1960, lint 190 files 0 warnings, Blizzard check ok. Mutations caught: side filter removed, teleports never tried, the worse way chosen, no hop used.
- Not yet (next steps): the Auberdine - Rut'theran boat (its dock places are not sure enough); the Hearthstone (its bind place is a name, not a map position); chains of two ships.
- Verdict: pending

## 5. Guide arrow: a team Mage's portals

- Files: Core.lua (stats field `portals`, `HB.Portals`, SPELLS_CHANGED refreshes the stats), GuideArrow.lua, tests/test_guidearrow.lua, tests/test_training.lua (its stats pattern takes the new last field), README.md, docs/code-rules.md
- What: each toon's stats (S|) end with a bit field of the six Mage portals it knows (bit order in `HB.Portals`, nil when none, so a non-Mage's message only grows by one "|"); the stats go out again on SPELLS_CHANGED. On another continent, `crossing()` also tries each portal of each team toon in the group, costed like a teleport, and names it "<portal> from <name>". onStats already refuses a negative or fractional field; a bit beyond the six names nothing.
- Checks: 1961/1961, lint 0 warnings, Blizzard check ok. Mutations caught: wrong bit, team portals never read, SPELLS_CHANGED not refreshing the stats.
- Review question: SPELLS_CHANGED fires often (talents, spellbook updates); the stats send waits 1 s and goes out only when the message changed, as for the other triggers.
- Verdict: pending

## 6. Guide arrow: ships, teleports and portals on the same continent

- Files: GuideArrow.lua, tests/test_guidearrow.lua, README.md
- What: `crossing()` is asked on every beat for the place's own continent too, and returns its seconds; the way is taken only when it beats walking straight by FLY_MARGIN (30 s). SHIPS gains the Undercity - Grom'gol zeppelin (Hin Denburg's and Squibby Overspeck's spots in QuestieDB).
- Known limit for review: the choice is made before flights are looked at, against a straight walk; a flight straight to the place that beats the ship is not compared (the flights then only lead to the dock). Teleports have no cooldown or reagent check.
- Checks: 1962/1962, lint 0 warnings. Mutations caught: no margin, a way always taken.
- Verdict: pending

## 7. Enemy players: kill on sight (World plan box 04.2)

- Files: EnemyPlayers.lua, Core.lua (sound enemyKos), Options.lua (its row), README.md, tests/test_enemies.lua, tests/blizzard/contracts.json (enemy-kos-plates, enemy-kos-target), docs/plans/world/04-enemy-players.md, docs/plans/World-Plan.md
- What: see the 04.2 progress-log line in docs/plans/world/04-enemy-players.md.
- Checks: 1966/1966, lint 0 warnings, Blizzard check ok. Mutations caught: no re-alert gap, guild entries ignored, no sound, mark not hidden with its plate, shift-click ignored, the load check skipped, no tooltip line.
- For review: the button is a plain frame of ours on UIParent anchored to the (protected) target frame; Show, Hide and SetPoint on it run in combat too. If the client refuses that in combat, the anchor must be set once out of combat. The nameplate mark is a font string on UIParent anchored to the plate, as the gathering sparkle does.
- Verdict: pending

## 8. Enemy players: wins and losses (World plan box 04.3)

- Files: EnemyPlayers.lua, Core.lua (kind Es: team, whisper only), .luacheckrc (C_DeathRecap; the part's saved fields named), README.md, tests/test_enemies.lua, docs/plans/world/04-enemy-players.md, docs/plans/World-Plan.md
- What: see the 04.3 progress-log line. Also: the list loader no longer writes HaploBoxDB through a computed key; OnEnable assigns enemyIgnore and enemyKos by name.
- Checks: 1971/1971, lint 0 warnings, Blizzard check ok. Mutations caught: any attacker counted, no team sum, no count cap, no load check, a loss against an enemy never seen.
- Open for the game: whether PARTY_KILL's GUIDs are readable on Forever in the open world, and whether C_DeathRecap gives events with sourceName after a death to a player.
- Verdict: pending

## 9. Enemy players: team sync of the ignore and kill-on-sight lists (World plan box 04.4)

- Files: EnemyPlayers.lua, Core.lua (kinds Ek, Eh, El: team, whisper only), README.md, tests/test_enemies.lua, docs/plans/world/04-enemy-players.md, docs/plans/World-Plan.md
- What: see the 04.4 progress-log line. The saved format of enemyIgnore and enemyKos changed from name to { name, at, off }; old entries are dropped at load (no compatibility code before the first stable release; the part shipped today and is off by default).
- Checks: 1976/1976; lint 0 warnings, Blizzard check ok. Mutations caught: no tie rule, no room from removals, future times taken, an ignored guild taken, every list answered, the digest sent to everyone each roster, the digest not compared, the local change dated now, no ignore removal on a KOS.
- For review: the digest is a plain polynomial hash; a collision only means two different lists are not compared until the next roster change or a change message. Whole lists go paced, so other messages are not held behind them.
- Verdict: pending

## 10. Guide arrow: the Auberdine - Rut'theran Village boat

- Files: GuideArrow.lua, tests/test_guidearrow.lua, README.md
- What: a SHIPS entry may name an island zone; the ship is then taken whenever exactly one of the player's zone and the place's zone is that island, whatever walking straight would take (no walk leads across the water). The Auberdine - Rut'theran Village boat (Alliance, island Teldrassil 1438). Dock places set by hand near the QuestieDB dock NPCs (Androl Oakhand on the Rut'theran pier); they need an in-game check.
- Checks: test_guidearrow green; mutations caught: the island rule off, the island rule for both sides.
- Verdict: pending

## 11. Enemy players: fixes from a fresh-eyes review of entries 7-9

- Files: EnemyPlayers.lua, Core.lua (HB.SplitText's first piece count; kind Ea), README.md, tests/test_enemies.lua, docs/plans/world/04-enemy-players.md
- What: see the 04 progress-log line "review fixes". Errors.lua was swept in the same review: no findings.
- Checks: full run green, lint 0 warnings. Mutations caught: no name tie-break, no crossing rule, no redraw after combat, no counts at greeting or on the leader's digest, counts merged instead of replaced, the local clock for list changes. Not covered by a test: the SplitText start (speed only) and the pruning of relayedAt and alerted (memory only).
- Verdict: pending

## 12. Fixes from a fresh-eyes review of entries 1-6

- Files: Streamer.lua, GuideArrow.lua, Core.lua (HB.Portals gains each portal's teleport), docs/code-rules.md, tests/test_streamer.lua, tests/test_guidearrow.lua
- What:
  - Streamer: while on, a look every second (never in combat) moves a kept frame made later (the decurse bar is made only once a dispel plan exists) into the holder; the look stops when off. The action bars are matched as "HaploBoxActionBar" plus a lower-case id, so the pet battle state handler (HaploBoxActionBarsPetBattle) stays with the interface.
  - Guide arrow: the flight-master comment and its contract tag back on knownNodes; the ships comment and aim's comment say ships also cross one continent; dock world positions worked out once per dock; the Mage city teleports come from HB.Portals (one table for both), Teleport: Moonglade stays local.
  - The "no way there" test now moves the place to a continent no ship reaches instead of removing a dock's map, since dock positions are kept.
- Entries 1 (arrow time) and 2 (guild skin): no findings.
- Checks: full run green, lint 0 warnings. Mutations caught: the old bar pattern, a move in combat, the look never stopped, the teleports not taken from HB.Portals.
- Verdict: pending

## 13. Owner rulings D008 and D009: the game's error window notice, the finder switch

- Files: Errors.lua, Nodes.lua, tests/test_errors.lua, tests/test_nodes.lua, tests/blizzard/contracts.json (error-window-cvar, finder-switch), docs/compliance.md, README.md, World plan files, docs/roadmap.md (boss timers dropped)
- What: see the 01.6 and 02.4 progress-log lines.
- For review: the finder switch casts a spell from a timer with no key press; the owner ruled it allowed (D009). It is off by default and has its own switch.
- Verdict: pending

## 14. Flight bar: a time that runs out before landing counts the extra up

- Files: Flights.lua, tests/test_flights.lua, README.md
- What: the owner saw the bar stand at 0:00 well before Rut'theran Village (InFlight's time for that route, none measured on the account yet). The bar now shows "+m:ss" past the end with an empty bar; on landing the real time is kept as before (the test checks both).
- Checks: full run green; mutation (no overtime text) caught.
- Verdict: pending

## 15. Escort: Yes for the team (Questing 02.6, D021)

- Files: Quests.lua, Core.lua (kind C comment), tests/test_automation.lua, README.md, docs/compliance.md, Questing plan files
- What: see the 02.5-02.7 progress-log line in docs/plans/questing/02-team-quests.md. The temporary escort probe is removed (cleanup-audit-2026-12-10 P1-9).
- For review: built without the leader-side probe at the owner's request; the game may refuse ConfirmAcceptQuest from an addon message (no hardware event). That case is said in chat once and left to the follower's click; the owner's check 02.8 settles it.
- Verdict: pending

## 16. Fixes for codex-b's REVISE round 1 (codex-b:125)

- Entry 1: no time when the distance is not known (GuideArrow update: `yards and speed()`); test "no position: no distance and no time" with a valid speed. PaintArrow's doc comment and the code-rules row say seconds; code-rules lists `HB.Flights.Left()`.
- Entries 1, 4, 6: on a taxi the flight steers before any ship, teleport or "far" choice; a place on another continent shows "flying" with "another continent". Test "on a taxi the flight steers, though a teleport or boat would lead on".
- Entry 10: the island rule moved into `crossing`: when an island's shore lies between the player and the place, only a way landing on the place's side counts (a ship by its landing dock's zone, a teleport by its map's zone), however long; otherwise on this continent only a way that beats walking straight. The SHIPS `island` field is read there only. Test: Teleport: Moonglade known by the place, the boat still taken.
- Entries 8, 11: a follower whose counts drop an old enemy sends its whole counts (Ea) to the leader instead of the one change; test with 500 saved counts and a new win.
- Entries 7, 9: `merge` keeps a player live on one list at most: of two live entries the later stays, at the same second the kill-on-sight one, and the other is taken off at that time, so either delivery order and whole-list merges settle the same. A toon's own change is dated after the player's last entry on either list, so setIgnored and setKos no longer send the other list's removal (each team member's merge takes it off). Tests: both orders; a later ignore takes the KOS off; the existing sync test now expects the ignore off locally.
- Entry 13: Errors uses `HB.CVarBool("scriptErrors")`; its `blizzard: error-window-cvar` tag stays at the call.
- Mutations caught: taxi first, the shore rule, nil yards, the one-list rule, the KOS tie, the eviction send.

## 17. Fixes for codex-b's REVISE round 2 (codex-b:126)

- Taxi time with no distance: `UI.PaintArrow` appends the time to a text too ("another continent 1:01"); the taxi test asserts it.
- Ignore and KOS in any order: `merge` compares a player's entries across the two lists with `decides` (the later; at the same second a live entry over a removal, a KOS over an ignore). A change the other list's entry decides over is kept as a removal; a change that decides takes the other list's live entry off at its time. Test: ignore, KOS, KOS off in three delivery orders and from whole lists: off both.
- Whole texts one at a time: `sendWhole(kind, to, head, build, limit)` sends one paced Ea or El text per kind and toon; an ask meanwhile sends once more after it ends, built then. The leader keeps a higher count it holds when whole counts come (counts only grow). Tests: three greetings give two texts in order; an Es between two Ea pieces stays.
- Mutations caught: one text at a time, the higher count kept, a removal deciding, the time after a text.

## 18. Fixes for codex-b's REVISE round 3 (codex-b:127; its ESCALATE codex-b:128 at the round cap: the owner's standing rule is to keep reviewing past three rounds while there is progress)

- Ignore and KOS: no derived removals are stored any more. Each list keeps only its own changes (`merge` back to the one-list rule); `live(list, key)` works out which list a player is on: an entry is live when it is not removed and the player's entry on the other list does not decide over it (`decides`: the later; same second: live over removal, KOS over ignore). The window's lists, marks, alerts and the button all read `live`. Order cannot change the result: each list's stored entry is its own newest change, and the view is a function of the two. Tests (via a test accessor of `live`): codex-b's K 900010, I 900020, K 900020 in both orders and after whole lists; I, K, K off in three orders and from whole lists.
- Counts: each count carries the follower's time of its last change (`Es|name|w|l|at`; whole counts `<when built>;name,w,l,at;...`). The leader keeps, per enemy, the newer counts (the later change; same second the higher), takes a whole text in place of the earlier ones and keeps a held count left out of it only when it changed after the text was built. Saved `at` is read as a whole number. Tests: 9/3 older then 2/1 newer shows 2/1 (dropped and seen again); an Es between Ea pieces stays; a count left out of a newer text goes; a count newer than the text stays.
- Mutations caught: the other-list check in `live`, the KOS tie, the time compare, the newer-than-the-text keep.

## 19. Fix for codex-b's REVISE (round count restarted; codex-b:129)

- Capacity at the cap: `makeRoom` drops the oldest entry that is not live (a removal, or one the other list's entry decides over), not only removals; a dropped entry that decided over the player's entry on the other list takes that entry along, so the visible state is kept. Tests: 500 KOS entries decided over by later ignores make room for a new KOS; a dropped KOS removal does not revive the older ignore it beat. Mutations caught: removals only, the pair drop.
