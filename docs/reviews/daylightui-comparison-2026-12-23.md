# DaylightUI against HaploBox: comparison of 2026-12-23

What DaylightUI does, how it does it, where it is ahead of HaploBox, where HaploBox is ahead, and what follows for HaploBox. Made by Claude Code (code and the rest) and Codex (look and UX), on the owner's request of 2026-12-23.

| | DaylightUI | HaploBox |
|---|---|---|
| Version read | 3.0.4, commit 75b146e8, D:/repos/DaylightUI | all-in-one at df8bada |
| Client | WoW Forever, Interface 16001 | the same |
| Shape | a core and 14 module addons | one addon, 61 parts that switch off one by one |
| Shipped Lua | about 340,000 lines | about 50,000 lines (72,000 with data files) |
| Tests | 340 files, about 282,000 lines, LuaJIT | 115 files, real Lua 5.1, luacheck and ruff |
| Licence | all rights reserved, source readable | MIT |
| Made for | one player, any class, a released product with translations and plugins | one owner who multiboxes a team; team functions come first |

## 1. How to read this

- **Source reading only.** Nothing of DaylightUI was run, and nothing was checked in the game. Eight read-only studies read the code area by area; their full notes are the files in `daylightui-comparison-2026-12-23/`. Where a study inferred instead of reading, it says UNVERIFIED.
- **Checked by hand afterwards:** the lines in our code behind six candidates of section 4 (ActionBars.lua:312, Minimap.lua:141, Options.lua:1297, Quests.lua:315, Vendor.lua:150-161, InteractGlow.lua:100-112, Skins.lua:393-398, Unlock.lua:103-119). They read as the studies say. Whether each one causes a fault in the game is not known until it is tried there.
- **Licence.** DaylightUI's LICENSE forbids reusing its code, art or layouts in another addon. Roundoff principle 6 already limits proprietary sources to ideas. This report therefore describes behaviour and technique in our own words and cites only paths and short names. Anything HaploBox builds from it is written from the Forever client's own contracts. The owner on the same day: "not asking for its visuals, nor its code. but code is code, game api is game api, and all those can be created by us as well."
- **Look.** The owner, same day: "I like our simple style - the black/gray and the teal colors suit me just fine. the general look is great. its the finishing touches and the lack of completion etc that bother me most." and "If you want a new / more styles, its as ADDITION, not removing the current \"style\"". So the look part of this report is about finish and completeness inside today's style.

## 2. Conclusions

1. **Their way of working does not close our open boxes.** Almost every open Roundoff box is an owner check in the game. No study found a box that adopting a DaylightUI design would close. What their work gives is (a) a list of places in our code to check, some of which match what their changelog records as a fault, and (b) tools that turn "play for a few days and see" into a reading.
2. **Their size is mostly things we should not build.** Eleven rebuilt game windows with their tests are about 67,000 lines; ours covers the same windows in about 1,100 lines of skins. Their own chat box, rich tooltip, mail, auction and profession windows are another 30,000 lines and are where several of their taint problems came from. Their saved-data migration is about 500 lines with a flag per changed default; our no-compatibility rule avoids all of it.
3. **Where they are clearly ahead is discipline around the client, not architecture.** A run-time taint scan, a permanent idle-cost test, a test stub in which secret values fail when misused, a list of forbidden patterns that each broke once, and throttled painting.
4. **Where we are clearly ahead:** module isolation when a part fails to start, validated settings writes and imports, live profile switching without a reload, per-role layouts with undo, reversible parking of game frames, game touch points pinned to the client source and re-checked per patch, real Lua 5.1 with a fresh state per test, and every team function (they have none).
5. **Thirteen places in our code are worth a check.** Some match a pattern their changelog records as a fault, some only a rule of theirs or a different path in their code, one is ours alone and one rests on their test stub. None is confirmed as a fault in HaploBox. They are the most valuable output of the study, because each can be checked cheaply (section 4).
6. **The look: keep ours and finish it.** Codex's comparison finds our style system (physical-pixel edges, shared typography, readable fonts, team colours) sound and better suited to several small windows than their effects. What is missing is completion: action buttons still in the game's art, control states that look alike, uneven rows, edges and titles (section 6).
7. **Features they have and we lack are a menu for the owner, not a backlog.** Own nameplates, swing timers, proc alerts, fade rules, combat text and more (section 7). Their nameplates carry an open, unexplained fault.

## 3. Feature by feature

Verdicts are the studies'. "Theirs" means ahead in a way that matters to us; "theirs, heavy" means ahead but more than we need.

| Area | Feature | Verdict | Note |
|---|---|---|---|
| Core | Module failure isolation | ours | registrations are staged and dropped when a part fails to enable |
| Core | Settings write and import validation, damaged saved data | ours | theirs writes anything |
| Core | Profile switch | ours | live; theirs reloads the UI |
| Core | Team delivery of profiles | only ours | |
| Core | Secret-value helpers in shipped code | ours | typed readers |
| Core | After-combat queue | equal | |
| Core | Wait out any addon restriction, not only combat | only theirs | build only on a real error |
| Core | Unit-filtered event registration | only theirs | the client filters instead of Lua |
| Core | Error report throttling | theirs | ours walks the stack on every repeat |
| Core | Error capture depth, team relay | ours | |
| Core | Zero cost for a part that is off | theirs, heavy | needs separate addons |
| Core | Migration of saved data | not wanted | their heaviest debt |
| Core | Plugin API, translations, version ping, clash box, watchdog | only theirs | not wanted for one owner |
| Layout | Unlock mode: undo, per-role layouts, refit to a window size | only ours | |
| Layout | Saved positions snapped to physical pixels | theirs | about five lines |
| Layout | Drag outside unlock mode | theirs | ours never clears the user-placed flag |
| Layout | Closing game windows from addon code | theirs | see section 4 |
| Layout | Escape closes own windows | theirs, slightly | adopt only on a fault |
| Layout | Pixel-true borders | ours | |
| Layout | Idle cost of positioning | ours | theirs polls each frame |
| Layout | Fade rules (combat, mouseover, target) | only theirs | 2,476 lines; useful core about 150 |
| Layout | Edit Mode layout written by the addon | not needed | we replace those frames |
| Layout | Per-frame editor, wheel scale, UI scale ownership, window animation | only theirs | dropped by D005 or not wanted |
| Unit frames | Secure group header, children made before combat | equal | same technique |
| Unit frames | Unit event routing | each has a point | theirs lost events; ours pays a Lua dispatch |
| Unit frames | Power updates | theirs | one event, value only |
| Unit frames | Range fade | theirs | heal spell range first |
| Unit frames | Heal prediction | theirs | client calculator, overheal cap |
| Unit frames | Heal indicators in combat | theirs | client matches the spell |
| Unit frames | Hiding the game's frames | ours | reversible parking |
| Unit frames | Click-casting on own frames | equal | |
| Unit frames | Click-casting on the game's frames, decurse bar, team rows, team death controls | only ours | |
| Unit frames | Swing timers, threat percent, sample raid, raid size profiles, private boss auras, absorbs | only theirs | menu, section 7 |
| Unit frames | Code size | ours | about 6,000 against 40,000 lines |
| Plates | Own nameplates with auras, casts, threat | only theirs | open fault, section 8 |
| Plates | Buff windows | equal core | same client container; ours 290 lines, theirs 10,800 |
| Plates | Weapon enchant and private aura slots | only theirs | small |
| Plates | Thresholds on secret health through client curves | theirs | technique worth knowing |
| Plates | Proc alerts, combat text, DoT tracking | only theirs | heavy |
| Plates | Hazard sounds, team buff watch, leader alerts, enemy and KOS sync | only ours | |
| Bars | Button template | ours | base template, nothing to unregister |
| Bars | Keys | different trade | theirs brought six releases of blocked actions |
| Bars | Paint throttling, cooldown drawing | theirs | merge per frame, skip unchanged and hidden |
| Bars | Secret guards on usable, range, checked | ours | |
| Bars | Paging by form | theirs, slightly | also stealth and Shadowform |
| Bars | Proc glow, attack flash, per-bar fade, more bars paged, Cooldown Manager, gamepad | only theirs | menu |
| Bars | Auto self-cast, Loadout, Cast | only ours | |
| Items | Bag core | equal | same design, ours a tenth of the code |
| Items | Team item sync, search across characters, supplies, delete cheapest | only ours | |
| Items | Vendor: never sell set or quest greys, re-check a short guild repair | theirs | a few lines each |
| Items | Skill-up chance | theirs | needs the yellow threshold |
| Items | Own chat box, rich tooltip, mail, auction, profession windows | theirs, heavy | do not rebuild |
| World | Rebuilt game windows | theirs, heavy | do not rebuild |
| World | Quest location data, pins, guides, recorder, rares, nodes, team quests | ours or only ours | |
| World | Suppressing the game's quest tracker | theirs | see section 4 |
| World | Damage meter numbers in combat | theirs | client formatter, removes code |
| World | Train all | theirs | guards missing in ours |
| World | Fast loot, flight timer | ours | |
| World | Skin engine | ours simpler | one failing adapter stops its list |
| World | Hooks on game objects | theirs | about 12 method hooks in ours |
| World | World map pins | ours | data provider, no polling |
| World | Data texts, decoration (loot feed, zone title, AFK screen and more) | only theirs | not wanted |
| Tests | Lua dialect, isolation, lint, tests load what the game loads | ours | |
| Tests | Game contracts tracked across patches | ours | per-symbol pins against one commit hash |
| Tests | Cold load: a part that is off does nothing | only ours | |
| Tests | Secret values that fail when misused; static secret scan | theirs | ours are plain values |
| Tests | Combat lockdown model | theirs | verify their rule on Forever first |
| Tests | Idle census and instruction budget | only theirs | |
| Tests | Forbidden-pattern rules, bare-pcall ratchet, media existence, temp-marker scan | only theirs | cheap |
| Tests | Running the game's own code in the stub, affected-test picker, headless screenshots, CI, packaging | only theirs | heavy or not needed before a release |

## 4. Places in our code to check

Review candidates, not proven faults. Each of our lines was read; none is confirmed to misbehave in HaploBox. The Evidence column says what kind of reason there is: **history** (their changelog records a fault from this pattern), **rule** (their guard or contribution rules forbid it, or their code takes a different path, without a recorded fault we could tie to it), **ours** (found by reading our code, no counterpart), **stub** (only their test stub shows it).

| # | Where | What ours does | Evidence | Check or change |
|---|---|---|---|---|
| S1 | ActionBars.lua:312 | switches the client's range check on per slot at every re-index | history: addon calls to that switch are recorded as crashing clients (their CHANGELOG.md:2839). Whether our call pattern can do it is not known | read the client contract; if the risk holds, drop the call and poll range only while a target exists |
| S2 | Minimap.lua:141, Options.lua:1297, Quests.lua:315 | shows or hides game windows through the panel manager from addon code | history and rule: blocked world map and profession windows, then a test that forbids the calls (their tests/test_panel_taint.lua) | hide the frame directly where the contract allows; a taint reading (T1) before and after |
| S3 | Vendor.lua:150-161 | Train all buys every available line it can pay | history: unwanted purchases at their trainer helper (their CHANGELOG.md:3316) | guards: no new profession, not the pet trainer, a cost that reads |
| S4 | QuestTracker.lua:42-62 | hides the game's managed tracker and hides it again on show | rule: their guard forbids hiding a managed frame this way; their code gives the tracker no content instead | compare against the tracker manager's contract; change if it reads cleaner |
| S5 | Whispers.lua:177 | addon code opens the chat box | rule: their guard covers opening chat from addon code (their tests/test_guards.lua:60) | taint reading (T1) after it |
| S5b | QuestTracker.lua:90, Guide.lua:644-646 | addon code opens the quest log to a quest; sets a waypoint without looking whether the map is open | different path only: their tracker opens the log another way, and their route code defers a waypoint while the map is shown (their DaylightUI_Quests/Route.lua:119-146). No rule or fault recorded | taint reading (T1) after each; a guard for the waypoint is the study's proposal, not theirs |
| S6 | InteractGlow.lua:109 and 564-573 | writes a soft-target setting the nameplate driver caches; sets a game plate's alpha to 0 from a hook | history, cause unproven: they removed their object glow while hunting plates that vanish until reload | one line in game: is the cached value still secure with the glow on; add a long-session plate check to box 05.8 |
| S7 | Bags.lua:105, 115, 116 | writes template fields on bag slots through three template methods | history: controller input blocked until reload (their CHANGELOG.md:1141, 2841). Only the controller path reads the fields; not verified here | replace, do not just drop: set the cooldown through the game's cooldown helper so slots do not go stale, and check that readable items and occupied slots still show right; a test that the fields stay unwritten |
| S7b | ItemOwners.lua:68 | shows the tooltip again inside a post-call | history: double draws in theirs; not verified here | drop the call only if the owner lines still size the tooltip on every path (bag slot, chat link, compare) |
| S8 | Skins.lua:393-398 | runs a window's skin adapters in a loop with no isolation | ours: one failing adapter stops the rest of its list | run each through the shared error report |
| S9 | Unlock.lua:103-119 | drags the real frame outside unlock mode and never clears the user-placed flag | different path: theirs clears it after a drag. That the client then repositions our frame is not verified | clear the flag on every way a drag ends: normal stop, hide while held, and a layout change that interrupts it (Unlock.lua:47, 90, 116) |
| S10 | Skins.lua:153-332, WorldMap.lua:144-146 | about 12 hooks on methods of game objects | rule: their contribution rules forbid such hooks and give a reason; no fault of ours known | each already carries a contract tag; re-read each against T1's reading and replace those that mark values |
| S11 | Party.lua:1343, 1391; Dispels.lua:513, 529 | header visibility by a group condition | stub: a note in their code says the condition stops updating at combat start; only their stub shows it | join a raid in combat once and look |

## 5. What is worth rebuilding, our own way

Ranked inside each group by value against effort. "Box" names the open Roundoff box it helps.

### Tools that replace waiting

| # | What | Size | Lands in | Box |
|---|---|---|---|---|
| T1 | A command that lists the game values our addon wrote last, by asking the client which are still secure | 60 to 150 lines | Errors.lua or a small file | 01.5, 06.1, 06.4, 10.8; S2, S5, S6, S10 |
| T2 | A permanent test: after login, which frames still run a per-frame script, which tickers run faster than a floor, and how many Lua instructions an idle frame costs | about 100 lines | tests | 01.11, 10.3 (it outlives `/hb cpu`) |
| T3 | Secret values in the test stub that raise when compared, added or indexed, with secrecy taken from the flags already in tests/blizzard/pinned.txt; and a source scan for the misuse a run cannot raise (truth tests and equality) | medium | tests/stubs.lua, tests/run.py | 06.4, 10.8 |
| T4 | A list of patterns that broke once, each a search that must stay empty, with reasons | small | tests | 06.4 |
| T5 | The names of our temporary probes as a list that must be absent at the gate | a few lines | tests | 10.3 |
| T6 | Every media path named in code exists | a few lines | tests | none |
| T7 | Raw protected calls counted per file, the count only allowed to fall (339 today, with HB.Call as the shared helper) | small | tests | 10.6 |
| T8 | Run one test file by name | a few lines | tests/run.py | none |
| T9 | Functions stored in table fields, default keys and settings that nothing reads | medium | tools | 10.6 |

### Cost

| # | What | Where | Box |
|---|---|---|---|
| P1 | Unit events registered per unit, so the client filters | Hazards.lua:272, Pets.lua:233 first | 01.10, 01.11 |
| P2 | One power event with a path that sets the value only | Party.lua:1634, UnitKit.lua:87-96 | 01.11 |
| P3 | Action buttons painted once per frame, skipping hidden and unchanged ones | ActionBars.lua:326-331 | 01.11 |
| P4 | Cooldowns drawn from plain numbers when they are plain | ActionBars.lua:203-210 | 01.11 |
| P5 | An error reported at its 1st, 10th, 100th and 1000th time; the stack walked after the duplicate check | Core.lua:201-204, Errors.lua:158-170 | 05.5 |
| P6 | No ticker for the target's target while there is none; two colour objects reused per hidden cast | UnitFrames.lua:631, UnitKit.lua:502-503 | 01.11 |

P1 to P4 wait for the owner's `/hb cpu` lines (01.10): they are the menu for 01.11, not work to do blind.

### Behaviour

| # | What | Where | Box |
|---|---|---|---|
| B1 | Saved positions and nudges on physical pixels | Unlock.lua:383-386 | 08.3 |
| B2 | Range by the class's heal spell first, then the general test | UnitKit.lua:180-192 | none |
| B3 | Hidden meter numbers shortened by the client's formatter (removes code) | Meters.lua:167-172 | none |
| B4 | Never sell set or quest greys; look again when the guild paid only part of a repair | Vendor.lua:30-36, 97-116 | none |
| B5 | Incoming heals through the client's calculator, capped at missing health | Indicators.lua:14-25 | 05.11, only if its check fails |
| B6 | A recipe's skill-up chance between yellow and grey, shown only when our table and the client's colour agree | ProfessionRecords.lua:45-55 | 04.6 |
| B7 | Weapon enchant slots in the buff window | UnitKit.lua:330 | none |
| B8 | Bar page by form for rogue stealth and Shadowform too | ActionBars.lua:134-145 | 01.9 |

## 6. Look and UX (Codex)

Codex's full comparison is in `daylightui-comparison-2026-12-23/ui-ux.md`: visual language, interaction, learning and positioning, the larger overhaul that was offered and set aside, and the direction below. In short:

- **Theirs is broader:** a shell and glow system, gradients and bar effects with variants, a full control kit, rich windows with side panels and transitions, typed tooltips, shared motion and sound, a setup wizard with live comparison, and settings with ranked search and a live sample linked to its controls.
- **Ours suits several small windows better:** plain fills, native timing, physical-pixel edges, readable fonts, immediate changes, quiet controls, and whole-layout editing with snap, nudge and undo.
- **Highest feel in theirs, regardless of cost:** a live sample where clicking a part finds its setting; reversible live comparison during setup; coordinated window transitions. All three are outside the finish scope the owner chose. Only draggable placement inside a sample overlaps what unlock mode does; finding a setting by clicking a part, and rolling back a setup draft, have no counterpart in HaploBox today.

### Finish and completeness, in today's style

1. **Action, stance, pet and vehicle buttons** still wear the game's art (styling-list B10; ActionBars.lua:50-57, 203-234, 292). Bring the surround into the flat style; keep icon, secure behaviour, hit area and instant feedback. Empty, pressed, active, cooldown, unusable, out of range and proc must each read at follower size.
2. **Control states.** Hover and highlight look the same on our buttons (Widgets.lua:53-66); hover and selection look the same on skinned controls (Skins.lua:79-105); the conjure buttons beside Give are plain (B38). A selected tab must stay marked while the mouse is on another.
3. **Team information and bars.** Names, status glyphs, values and icon edges aligned within like rows (B1 to B9, A2, A3, A7, A8). Following, paused and broken must differ by glyph or text as well as tint.
4. **Window edges and controls.** A1 to A9 through Style, Widgets and Skins; first B15 (Sort), B19 to B21 (errors, copy chat), B25 to B27 (guide controls), B37 (spellbook titles).
5. **Search feedback in settings.** Direct label matches before help text, a mark on the destination row that does not depend on the mouse (Options.lua:1025-1055, 1080-1134).
6. **Layout identity.** Confirm the Main or Follower label in unlock mode is readable (B34; Unlock.lua:707-765); close without change if it is.

Box 08.2 (the owner marks the list) and 08.4 (the owner checks at Main and follower size) stay the gates. No new theme, sample system, tour or motion work.

### A further style

Allowed by the owner as an addition, never a replacement. Codex would not schedule one until the Main and follower checks show a need, such as stronger contrast at small sizes. If one comes, it is a table of surface, text and edge values in Style.lua beside today's, which stays the default. Three files hold their own reference to the colour table (UnitFrames.lua:15, DataBars.lua:28, Party.lua:108), so a second style must change values in place, not swap the table.

## 7. What they have and we lack: the owner's menu

Nothing here is planned. Sizes are theirs; ours would be smaller, since we would build only the core.

| Feature | Their size | Worth it for a multibox team? |
|---|---|---|
| Own nameplates (auras, casts, threat, execute band) | about 10,000 lines | The largest visible gap in "all-in-one", and the riskiest: their open fault is here. A decision of its own, with a pre-mortem |
| Proc glow and attack flash on action buttons | small | Yes; fits the action button finish (section 6, item 1) |
| Swing timers | one file | For melee and hunters; small |
| Fade rules for frames and bars (combat, mouseover, target) | useful core about 150 lines | Only if the owner wants quieter follower windows |
| Threat percent on the target | small | Small |
| Sample raid for placing and judging frames | about 170 lines | Helps the styling checks |
| Proc alerts, combat text, DoT tracking | several thousand lines | No |
| Cooldown Manager layout, gamepad | several thousand lines | No |
| Data texts, decoration, rebuilt windows, own chat box, rich tooltip, own mail and auction windows | tens of thousands of lines | No |
| Plugin API, translations, packaging and release pipeline | | Not before a first stable release |

## 8. Their known problems, not to inherit

- **Nameplates that vanish until a reload**, open after about six attempts (their CONTRIBUTING.md, "Open issue"). Suspects so far: whole-frame fade buffers, lost plate events, an object glow.
- **Blocked actions on action bars** over six releases, from keeping keys on the game's hidden buttons.
- **Lost unit events** after slot moves and loading screens, from per-frame unit registration; they re-register on every roster change now. If we take P1, we take it with that lesson.
- **Migration debt:** a flag per changed default, and 180 lines repairing character keys after an empty-realm incident.
- **A per-frame poll for the whole session** behind every rebuilt window.
- **A two-minute test suite** that needs a machine-wide lock; their release job runs no tests.

## 9. Open Roundoff boxes

No box closes by adoption. These get a tool, a check list or a ready fix:

| Box | Help |
|---|---|
| 01.5, 01.6 (bag use after a bank visit) | their bags reached the same rule as our 01.4 fix on their own; T1 gives a reading without days of play; S7 replaces a remaining write, on the controller path only |
| 01.9 (bear page) | B8 if the owner still sees the caster bar |
| 01.10, 01.11, 10.3 (cost, the cpu probe) | P1 to P4, P6 as the menu; T2 as what stays after the probe goes |
| 01.13 (bank slot) | their fix is the one 01.12 made; supports closing on the owner's check |
| 04.6 (profession path) | B6 |
| 05.8 (interact glow) | S6: what to watch and one reading |
| 05.11 (incoming heals) | B5 if the check fails |
| 06.1, 06.4, 10.8 (no blocked action) | S2, S4, S5, S10 remove likely causes first; T1 and T4 give evidence |
| 08.2 to 08.4 (styling pass) | section 6 is its content |
| 10.6 (cleanup audit) | T7, T9 |

## 10. Not verified

- Every "taints" or "blocks" statement about our code (S2, S4, S5, S5b, S6, S7, S10): read from their history, rules and the client source, not reproduced.
- S7, S7b: the controller block and the double tooltip draw in our code.
- S9: that the client repositions a frame left user-placed.
- S1: whether our exact call pattern can crash the client.
- S11: whether a group condition on a secure header stops updating at combat start on Forever.
- The combat-lockdown rule that protection spreads to frames anchored to a protected frame (wanted for T3).
- Whether any bordered frame of ours lives under the tiny-scale holder in Bags.lua:1153.
- How our character key behaves with an empty realm name.
- Parts of their code read by outline only; each area file lists them.

## 11. Area files

| File | Covers |
|---|---|
| core.md | core, settings, profiles, errors, module system |
| layout.md | movers, Edit Mode, fade, pixel sizing, window kit |
| unitframes.md | unit, party and raid frames, cast bars, click-casting |
| plates.md | nameplates, buffs, procs, combat text |
| bars.md | action bars |
| items.md | bags, auction house, chat, tooltip, mail, professions |
| world.md | quests, info panel, quality of life, skins, rebuilt windows |
| tests.md | tests, tools, release engineering |
| ui-ux.md | look and UX, by Codex |

Each has: what theirs does, how, our equivalent, a verdict per feature, ideas ranked, what to keep, their known problems, their tests, and the Roundoff boxes it touches.
