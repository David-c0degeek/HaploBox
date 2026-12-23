# Code rules

Rules for every change to the addon, by a person or an agent. They keep each step
free of the clean-up work that a later audit would otherwise find. `python tests/run.py`
checks the ones a tool can check; the review checks the rest.

## Before writing code

- **Reuse first.** Before writing a helper, search for one that already does the job
  (`git grep -n -E "function HB\.|HB\.[A-Za-z]+ ="`, and the list below). Extend a shared
  helper instead of writing a second one next to it.
- **Local by default.** A function or value used in one file is `local` in that file.
  An `HB.*` export needs a caller in another file, in Bindings.xml or in the settings
  tables, or is one of the macro entry points players may call from `/run HaploBox.X()`
  (`HB.CastCommand`, `HB.PrintRoleControls`, `HB.ToggleLoadout`, `HB.TeamDeathAction`,
  `HB.ToggleSpellMacros`). A test alone is not a reason to export: a value only a test reads goes on
  `HB.Test` (`HB.Test.Name = fn`). Shipped files only define `HB.Test` entries and never
  read them; `python tests/run.py` fails otherwise.
- **No old paths.** Do not keep code for removed features, old saved formats or old
  message kinds "for compatibility". When a feature goes, everything that only served it
  goes in the same change: functions, settings keys, slash words, sounds, stubs, tests and
  docs.
- **No compatibility code before the first stable release.** Every character runs the
  latest build, so no code, comment or test is kept for older HaploBox builds, older
  saved data or a team on mixed versions. Client API fallbacks (one game client has an
  API another lacks) are not compatibility code. tests/test_saved_fixtures.lua loads the
  owner's saved files (tests/fixtures/savedvariables) to show a change loses nothing.

## Shared helpers to use

| Need | Use | Where |
|---|---|---|
| Run something once combat ends | `HB.AfterCombat(key, fn)`, `HB.CancelAfterCombat(key)` | Core.lua |
| An event several parts may answer, only one of them (GOSSIP_SHOW: the automatic choices, then HaploBox's dialog): by order, the first handler that returns true takes it | `M:RegisterClaim(event, order, fn)` | Core.lua, Quests.lua, Gossip.lua |
| Party units that exist (the player first with `true`) | `HB.PartyUnits(withMe)` | Core.lua |
| Party or raid units that exist | `HB.GroupUnits()` | Core.lua |
| A unit token that is the player or a party or raid member (a UNIT_NAME_UPDATE filter) | `HB.IsGroupUnit(unit)` | Core.lua |
| Whether the cursor holds nothing (false too when the game cannot tell) | `HB.CursorEmpty()` | Core.lua |
| A sound setting as it is saved and exported (false, a sound kit id, or a text without "\|" of at most 100 letters), else nil | `HB.SoundValue(v)` | Core.lua |
| Team members in my group, never me | `HB.TeamMembersInGroup("party" \| "raid" \| "any")` | Core.lua |
| A usable number (not secret, NaN or infinite), in bounds | `HB.Finite(v, lo, hi)`, `HB.Clamp(v, lo, hi, fallback)` | Core.lua |
| Compare names | `HB.Norm(name)` | Core.lua |
| The buff watch's switches per member as a settings block (a line per member, an icon per buff that can be on it, a click switches it); account-wide, the same in every profile. The last block of its page: it sets the page's height. Returns the next y, a refresh function and the grid | `HB.WatchSwitches(parent, y, width)` | Auras.lua, Party.lua |
| The item or spell IDs typed in a setting ("123, 456") as a set | `HB.IdSet(text)` | Core.lua, Vendor.lua, Hazards.lua |
| Is a value one the game hides (secret); a text that is set, not secret and not empty, else nil; a value addons may read (not secret, not a secret table) of a Lua type, or one field of such a table, else nil | `HB.secret(v)`, `HB.Str(v)`, `HB.Readable(v, type)`, `HB.ReadField(t, key, type)` | Core.lua |
| Call a game function that may be missing, error or answer a secret: its first result, else nil; that result only when readable and of one kind; or pcall's status and results when a nil result must be told from a failed call | `HB.Call(fn, ...)`, `HB.Read(kind, fn, ...)`, `HB.PCall(fn, ...)` | Core.lua |
| Work done once on the next frame for a burst of events (a pending flag around `C_Timer.After(0)`) | `HB.NextFrame(fn)` | Core.lua |
| Report an error caught so the other handlers still run (an event, hook or callback dispatcher): to the game's error handler, the chat when there is none | `HB.ReportError(where, err)` | Core.lua |
| The toon gains no more experience (switched off, or at the level cap the game's rules give) | `HB.AtMaxLevel()` | Core.lua |
| The leader asks the team toons in its group one fresh question and collects their answers (epoch, seq, freshness, once per ask, a window) | `HB.TeamAsk(kind, def)` | TeamAsk.lua |
| A whole number read from addon message text (at most 10 digits), else nil | `HB.WireNumber(s)` | Core.lua |
| A group message from this toon's stored leader, in the group, while this toon does not lead (a question to answer) | `HB.LeaderAsks(sender, channel)` | Core.lua |
| A follower's addon whispers to the team's leader, queued and spaced, dropped when the leader changes | `HB.LeaderQueue(name, waiting, gap)` | Core.lua |
| The leader this toon may tell: this toon is in the team and does not lead, the leader is in the group; else nil | `HB.LeaderToTell()` | Core.lua |
| Speak another addon's prefix: send on the guild lane (its own allowance, only while no team message waits) and hear that prefix from other players | `HB.SendLane(prefix, msg, channel, target, onOk, onFail, check)` (check: made when it goes; false drops it), `HB.OnPrefix(prefix, fn)` | Core.lua |
| The NPC or object ID in a readable GUID of the kinds in a set (`{ Creature = true, Vehicle = true }`) | `HB.NpcIDFromGUID(guid, kinds)` | Core.lua |
| A name or role for the team message | `HB.CleanName(name)`, `HB.ValidRole(role)` | Core.lua |
| A unit's full name | `HB.UnitIdent(unit)` | Core.lua |
| Is this WoW Forever | `HB.IsForever()` | Core.lua |
| A spell's name (secret, empty or failing answers give nil) | `HB.SpellName(id)` | Core.lua |
| A gear set's name (nil for an ID that names no set: the game's lookup errors on one) | `HB.EquipmentSetName(id)` | Core.lua |
| Does this character know a spell (nil: known; "book": known or in the spellbook; "pet": the pet's); false when unreadable | `HB.SpellKnown(id, mode)` | Core.lua |
| A game setting (CVar) as text or true/false; nil when unreadable | `HB.CVar(name)`, `HB.CVarBool(name)` | Core.lua |
| Is a unit token me or in my group; this character's class file; the server clock in seconds (one clock for anything sent between toons) | `HB.FromGroup(src)`, `HB.MyClass()`, `HB.ServerTime()` | Core.lua |
| A unit's buffs or debuffs with every field checked for secrets: a list sorted by time left, or nil when the client does not say | `HB.ReadAuras(unit, filter)` | Auras.lua |
| Does a part's saved switch differ from how it was loaded (a /reload applies it) | `HB.ModulesWaitReload()` | Core.lua |
| The game's item info (name, quality, level, icon, price, class, the level it needs), asking the game to load it once; is it still loading (answer: callback `ItemInfoLoaded(id)`); class and subclass from the instant info | `HB.ItemInfo(item)`, `HB.ItemLoading(id)`, `HB.ItemClass(item)`, `HB.ItemSpell(item)` (the name of the spell it casts; asks the same way) | Core.lua |
| Every known character's item data (own account's and the team's); the saved item data | `HB.ItemCharacters()`, `HB.ItemStore()` | Items.lua |
| Read an item entry (saved or received), with its bounds | `HB.ParseItemEntry(e)` -> id, count, item string | Items.lua |
| Who has an item and where; every known item id | `HB.ItemOwners(id)`, `HB.KnownItemIds()`, `HB.ItemPlaces` | Items.lua |
| This character's item data key; which bags, bank tabs and account bank tabs exist and their usable slots (keyring: `GetKeyRingSize`); can it see the account bank | `HB.CharKey()`, `HB.BagContainers()`, `HB.BankContainers()`, `HB.AccountBankContainers()`, `HB.ContainerSlots(bag)`, `HB.AccountBankShown()` | Items.lua |
| A name without its realm | `HB.ShortName(name)` | Core.lua |
| A text without its leading and trailing spaces; seconds as minutes:seconds | `HB.Trim(s)`, `HB.MinSec(seconds)` | Core.lua, Auras.lua, Nodes.lua, ProfileShare.lua, Profiles.lua, Meters.lua, Flights.lua |
| A buff's family by spell ID (every rank, group version, exclusive set; nil for others or a secret); the spell this toon casts for a family; the families it can cast as bits (the team's stats field "buffs") | `HB.BuffFamily(id)`, `HB.BuffCast(family)`, `HB.BuffCasts()`, `HB.BuffFamilies` | BuffFamilies.lua; Core, Auras |
| This toon's rank in a skill line with its bonuses (0 without the skill), the skill's name when readable, and the rank without bonuses; nil when the client gives no readable answer | `HB.SkillRank(lineID)` | Core.lua; Nodes, InteractGlow, GatherTips |
| Herb and ore vein names with their kind and WoW Forever's skill steps (needed, yellow, green, grey; a vein no Forever list covers has the need alone), and the Herbalism, Mining and Skinning skill lines; a beast's Skinning steps by its level and the highest beast level a skill takes | `HB.GatherSkills.NODES`, `HB.GatherSkills.LINE`, `HB.GatherSkills.SKINNING`, `HB.GatherSkills.SkinSteps(level)`, `HB.GatherSkills.SkinLevel(skill)` | GatherSkills.lua; Nodes, InteractGlow, GatherTips, ProfessionGuide |
| A profession's way from this toon's skill to 300 as guide steps, this toon's professions, a step's reagent and note lines; what a profession window last showed of a recipe, damaged fields left out (callback `ProfessionRecordsChanged`); the ranks and recipes come from `tools/profession_recipes.py` | `HB.ProfessionGuide.Steps(pick, skips, pause)`, `HB.ProfessionGuide.Mine()`, `HB.ProfessionGuide.Lines(step)`, `HB.ProfessionRecord(line, spell)`, `HB.PROFESSIONS` | ProfessionGuide.lua, ProfessionRecords.lua, ProfessionRecipes.lua; Guide, GuideWindow, QuestLog |
| Free and total slots of the general bags; money as text with coin icons and thousands commas (compact: the bigger coins only); a whole number with thousands commas | `HB.BagSpace()`, `HB.FormatMoney(copper, compact, coins)`, `HB.Commas(n)` | Core.lua, Minimap.lua, Bags.lua, DataBars.lua |
| A member's class | `HB.ClassOf(name, unit)` | Core.lua |
| A member's role, the team order | `HB.RoleOf(name)`, `HB.TeamOrder()` | Core.lua, Party.lua |
| Put text sent in pieces back together | `HB.NewAssembler(opts)` with `:Add(key, i, n, piece)`; `HB.SplitText`, `HB.SendText` to send (opts: `limit` pieces, a send-time `check`, `paced` for a long text so other messages are not held) | Core.lua |
| Take a text sent in pieces once: the newest id seen from each sender, saved | `HB.SeenIds(dbKey, keep)` -> `.old(sender, id)`, `.remember(sender, id)` | Core.lua |
| Change a setting | `HB.SetOption(key, value)` (checks the value, redraws once) | Core.lua |
| Hold a game setting (CVar) while a HaploBox switch is on, the game's default back when it is turned off | `HB.HoldCVar(name, valueOrNil, justChanged)` | Core.lua, Interface.lua, WorldMap.lua |
| Redraw after another profile or layout is put in use | `self:RegisterCallback("ProfileChanged", fn)` in the part's OnEnable (team frame row files: the module their enable hook gets) | Core.lua, Profiles.lua |
| The unit frame shown for a unit ("target", ...), nil while off | `HB.UnitFrame(id)` | UnitFrames.lua |
| Room a cast bar takes right under a unit frame (0 when none) | `HB.CastBarUnder(id)`; news: `CastBarsPlaced`, `UnitFramesPlaced` callbacks | CastBars.lua, UnitFrames.lua |
| Play a HaploBox sound (at most every half second per sound; force for a test click) | `HB.PlaySound(key, force)` | Core.lua |
| News that the team, the leader or a role changed (after the core's own refresh) | callback `TeamChanged` (not a hook on `HB.LayoutPartyFrame`, which also runs for settings and views) | Core.lua (sends); Auras, Meters, QuestTracker, Loot, Cast (0.2 s later), Hazards, Supplies, Dispels |
| News that a team member's reported stats changed | callback `StatsChanged(name, stats, old)` | Core.lua (sends); Party, Alerts, Pets, Supplies |
| An NPC, not a player, in a unit ("questnpc", "npc"); unreadable is no | `HB.UnitIsNpc(unit)` | Core.lua |
| A frame's rectangle in UIParent units | `HB.Unlock.RectOf(frame)` | Unlock.lua |
| Check a saved position or size | `HB.Profiles.CheckLayout(key, value)` | Profiles.lua |
| Put a frame's layout keys back where it starts (an unlock reset): the standard Main layout's values in the Main layout, none in the others | `HB.Profiles.ResetLayout(keys)` | Profiles.lua; every unlock element's reset |
| Frame positions and sizes (read and write) | `HB.layout.<key>` (the layout in use, kept by Profiles; never `HB.db`); `HB.Profiles.LayoutKind()`, `SetPreviewLayout(kind)`; a setting kept in the layout (the team frame scale, the decurse square size and column) is read with `HB.Option(key)` | Profiles.lua, Core.lua |
| A setting that belongs to the toon, not to a profile (same in every profile, never in a profile string) | `HB.Profiles.AccountKey(key)`, called while the files load | Profiles.lua |
| Read or write one profile setting of a profile not in use (Default too) | `HB.Profiles.Setting(name, key)`, `HB.Profiles.SetSetting(name, key, value)` (true when written: only a value the setting's check keeps, never an account or layout key; the profile in use goes through `HB.SetOption`) | Profiles.lua |
| Unit frame parts: a status bar or plain texture; health, power and range painted secret-safe; a health or power value text ("6663 100%", the game formats hidden values); a unit portrait (3D model, else 2D); a secure unit button (left targets, right opens the menu) that click-casting finds; every unit button; a hook for new ones; hide a game frame a HaploBox frame replaces (out of combat, not while Edit Mode is open), or park one it covers only for a while (reversible, events kept) and ask whether it is parked now; move game frames Edit Mode lays out only when that is safe; a block of aura icons the game paints, wrapping, one group per line start (secret-safe, optional right-click cancel), its filters (icon size fixed until /reload), a refresh; a cast bar (icon, name, time) and the one cast driver for every cast bar (readable timing only, pushback re-read, interrupt flash for the shown cast) | `HB.Kit.Bar(parent, fg, bg, name)`, `HB.Kit.Solid`, `HB.Kit.PaintHealth(bar, text, unit, deficit)` (text may be nil), `HB.Kit.PaintPower(bar, unit, dim)`, `HB.Kit.PaintValue(text, unit, kind, withPercent, prefix)`, `HB.Kit.Portrait(parent)`, `HB.Kit.PaintPortrait(portrait, unit)`, `HB.Kit.PaintRange(frame, unit)`, `HB.Kit.UnitButton(f)`, `HB.Kit.Buttons()`, `HB.Kit.Created`, `HB.Kit.HideBlizzard(frame, still)`, `HB.Kit.ParkBlizzard(frame, want, changed)`, `HB.Kit.IsParked(frame)`, `HB.Kit.WhenSafe(key, fn)` (run now, or once combat has ended and Edit Mode is closed), `HB.Kit.AuraRow(parent, unit, opts)`, `HB.Kit.SetAuraRow(row, filters)`, `HB.Kit.SetAuraRowGrowth(row, fromRight)`, `HB.Kit.SetAuraRowLook(row, textShadow)`, `HB.Kit.AuraPerLine(width, size)`, `HB.Kit.RefreshAuraRow(row)`, `HB.Kit.CastBar(parent, name, opts)`, `HB.Kit.ShowCast(bar, unit, event, castGUID, interruptedBy)`, `HB.Kit.StopCast(bar, forget)` | UnitKit.lua |
| Is HaploBox's minimap the click-through gatherer map now (draw pins without the mouse) | `HB.MinimapClickThrough()` (exists only while the Minimap part runs) | Minimap.lua, Nodes.lua |
| Is the minimap square (HaploBox's Minimap part, or another minimap addon) | the game-wide `GetMinimapShape()` ("SQUARE"; nil or another answer: round) | Minimap.lua, MinimapMath.lua |
| Minimap maths: the player's map position, the map's size and a map position in world yards, one snapshot of the minimap's zoom and rotation, a map position to a minimap offset and back, is an offset on the visible minimap (round, or square with its corners), an offset beyond it moved onto its edge so a pin of the given size stays wholly on it (half its side in on a square minimap, half its diagonal on a round one); between a part's redraws, its shown pins with `mapPos = { map, x, y, edge }` moved every frame to where that spot is now (off the map: on the edge, inset by the pin's own width, with edge set, else hidden with its tooltip) | `HB.MinimapMath.PlayerMapPosition(mapID)` (the player's map, or the given one: map ID, x, y 0..1, or nil, also for a value the client hides or one outside 0..1), `PlayerPos()`, `MapSize(map)` (width, height in yards; nil when unreadable), `WorldPos(map, x, y)` (continent, world x north, world y west in yards; nil when unreadable), `Facing()` (the player's facing, radians counter-clockwise from north; nil when unreadable), `OnFoot()` (not flying, swimming, falling, on a taxi or in a vehicle, dead or in an instance; unreadable is not on foot), `Walked(prev, c, x, y, now)` (whether a move from the sample prev `{ c, x, y, at, speed }` fits the player's own speed: false for a ride, a jump, another continent or more than 3 s between, nil while a speed is not known (callers then take no step); also the speed now), `TurnTo(px, py, tx, ty, facing)` (the shortest turn, -pi..pi, from a facing as GetPlayerFacing gives it to a point; x north, y west), `Snapshot()` (one table, filled again by each call), `ToOffset(map, x, y, snap)`, `ToMap(sx, sy)`, `Inside(sx, sy, half)`, `Edge(sx, sy, half, size)`, `Follow(pins, ...)` (any number of pin lists, one snapshot for all) | MinimapMath.lua, GuideWindow.lua, GuideArrow.lua, GuideRecorder.lua, Nodes.lua |
| What the quests in the log need and where: static facts read from QuestieDB once per quest (objective records with their NPCs, objects, items, object names and places; turn-in places), the log's quests with their complete flag, the game's objective row for a record with its index in the game's list (matched by type and name, or the hidden objective's explicit index; nil when not sure), a quest's title; a part registers with `Use(fn)` and fn runs after each change | `HB.QuestTargets.Use(fn)`, `Quests()`, `ObjectiveRow(rec)`, `Title(questID)`, `LogIndex(questID)` (above 0 in the log, 0 not, nil when the game cannot say), `InLog(questID)`, `Objectives(questID)` (this toon's objectives as the game words them, `{ text, finished }`, readable rows only; second value true only when every row and its finished flag were read), `Chain(questID)` and `Breadcrumbs(ids)` (the next quests in a quest's chain and the breadcrumbs this toon's race and class allow, `{ questID, title, level }`), `TurnedIn(questID)` (true, false or nil; a quest turned in this session at once), `CannotTake(questID)` (race, class, faction, too high a level or the other quest of an exclusive pair; nil when not known), `Givers(style)` (the quests this toon can take in the level window of a low-level choice `{ kind = "game" | "all" | "offset" | "range", offset, min, max }`, as Questie, with title, level, givers' places (friendly NPCs, objects, a starting item's droppers; thinned, at most 30), repeatable and grey; worked out again only for another style, after a quest is taken, dropped or turned in, a level up, another QuestieDB or a seasonal event beginning or ending), `Refresh()` (works the quests to take out again and runs every user; nothing before the first user), `Changes()` (a number that rises whenever what the targets give may have changed: the log's quests, complete flags, objective and turn-in places, or the quests to take; an update that changes none of it leaves it), `Pending()` (whether an update waits for the next frame, and how many updates have run) | QuestTargets.lua; QuestTracker, GuideWindow |
| Seasonal events: the holiday a quest belongs to (its key, "unknown" for a quest of the game's Seasonal category not in HaploBox's table, "darkmoon", nil for none) and whether a holiday's quests can be taken now (the part on, and its setting "on", or "auto" with the game's calendar listing it running now) | `HB.Holidays.HolidayOf(questID, zoneOrSort)`, `HB.Holidays.Active(key)` | Holidays.lua; QuestTargets |
| The world map once loaded and able to take a data provider (pins of ours on it), else nil | `HB.WorldMapCanvas()` | WorldMap.lua |
| Sit beside HaploBox's minimap and follow it | `HB.MinimapEdges()` (its outer left and right edges, the buttons beside it included, and the frame; nothing while the part is off or the map not yet taken) and the `MinimapPlaced` callback after each placement | Minimap.lua, Buffs.lua, MapButtons.lua |
| Add a button to the column beside HaploBox's minimap | `table.insert(HB.MinimapStack, frame)` then `HB.UpdateMinimap()`: placed under the tracking, calendar and addon buttons, counted in the edges; the table exists only while the minimap part runs (enable after it: modules start in TOC order) | Minimap.lua, MapButtons.lua |
| Move a frame in unlock mode | `HB.Unlock.Register(id, element)` | Unlock.lua |
| Whether the unlock banner's Snap switch is on (a dropped frame snaps; meter windows dock only with it) | `HB.Unlock.snap` | Unlock.lua |
| Extra parts on every team frame row: functions run when a row is made, sized, refreshed, cleared or enabled | `HB.RowHooks.create`, `size`, `refresh`, `clear`, `enable` | Party.lua; Auras, Lead, Indicators, Pets, Dispels |
| The team frame rows shown now and their names without a shared first word | `HB.ShownRows()`, `HB.TeamDisplayName(name)` | Party.lua; Auras, Lead, Pets |
| The guide's steps for the tracker and the quest log's Guide page: the list, whom the current step waits for, skip a step, a step as one line, the waiting line; callback `GuideChanged` after the steps are worked out (in beats of at most 3 ms; the steps stay as they were until a working out ends) | `HB.Guide.Steps()`, `HB.Guide.Waiting()`, `HB.Guide.Skip(step)`, whether it can be skipped `HB.Guide.CanSkip(step)`, undo this session's last skip `HB.Guide.UndoSkip()` and `HB.Guide.CanUndo()`, `HB.Guide.Text(step)`, one quest's title of a step with its "(wing not known)" mark `HB.Guide.QuestTitle(step, i)`, `HB.Guide.WaitingText()`, each team toon's answer about the current step `HB.Guide.TeamStates()` (`{ name, state }`, nil without the team mode or while asking); the player's zone and level band, per character (`Pick()` nil for the default, `any = true` for every level and no band; `SetPick(nil)` back to it); the guide switched off on this character (saved; off: no steps) `HB.Guide.Off()`, `HB.Guide.SetOff(off)`, the zones the picker offers (the toon's continent and a saved zone from elsewhere) | `HB.Guide.Pick()`, `HB.Guide.SetPick(pick)`, `HB.Guide.Zones()`; a map's name (`map <id>` when unreadable) `HB.Guide.MapName(map)` | Guide.lua; QuestTracker, QuestLog, GuideWindow |
| Room the XP and reputation bars take at the bottom of the screen (0 while off); news when it changes | `HB.DataBarsTop()` (exists only while that part runs); callback `DataBarsPlaced` | DataBars.lua, ActionBars.lua |
| Open or close the bag window (only while that part runs); never call the game's own bag functions, it taints the bank | `HB.ToggleBags()` | Bags.lua, Minimap.lua |
| The bag bar: is it on, show or hide it | `HB.BagBarOn()`, `HB.ToggleBagBar()` | Bags.lua, Minimap.lua |
| Does a part show here: its choice setting "main" (the part's own Main view rule), "leader" or "all" | `HB.ShownOn(key, mainRule)` | Profiles.lua; Meters, QuestTracker, Auras |
| This character's view: is it the Main view, switch it; news after the profile and layout are in place | `HB.Profiles.IsMainView()`, `HB.ToggleMainView()`, callback `MainViewChanged(main)` | Profiles.lua |
| A part's setting acts at once when changed (and after a profile switch) | `self:RegisterCallback("SettingChanged", function(key, value, switching) ... end)` in the part's OnEnable, after its setup, acting on its own keys; with `switching` (a profile switch) skip a redraw the part's ProfileChanged does anyway; Core's `HB.OptionEffects` sends it | Core.lua and each part |
| A HaploBox window: border, title, close, saved corner, drag, Esc, unlock element (with `opts.sizeKey`, also a size its unlock grip changes; with `opts.stays`, Esc leaves it open); put it back at its corner and size (profile change) | `HB.Unlock.Window(name, opts)`, `HB.Unlock.PlaceWindow(w)` | Unlock.lua |
| Is the game's spellbook open | `HB.SpellbookPages.BookVisible()` | SpellbookPages.lua |
| Whether a quest starts for the whole group (escorts, group events), from the installed QuestieDB read at runtime: true, false, or nil when not known (each caller decides what nil allows: NPC pickup takes only `false`, or nil for a quest whose starter hands an item over; the team share and the followers' accept of it leave out only `true`); whether the quest starter hands an item over (QuestieDB sourceItemId): true, false, or nil when not known | `HB.QuestDB.StartsForGroup(questID)`, `HB.QuestDB.ProvidesItem(questID)` | QuestDB.lua |
| A quest's own level from QuestieDB (nil when not above 0) | `HB.QuestDB.Level(questID)` | QuestDB.lua |
| The 5-player dungeons of WoW Forever, the ones it added included (HaploBox's list of areas; names, other areas and entrances from QuestieDB's dungeon table, nil when that table is missing or changed; a dungeon played in wings is one entry per wing, from HaploBox's hand table of each wing's NPCs); whether QuestieDB flags a quest a raid quest (true, false, nil) | `HB.QuestDB.Dungeons()` (`{ id, area, name, areas, entrances, npcs?, wingNpcs? }`; id is the pick's, the step's and the wire's), `HB.QuestDB.IsRaid(questID)` | QuestDB.lua; Guide, QuestLog |
| Flight times without speed bonuses, also while the Flights part is off: a leg's from the flight data, a route's (stops in order: measured on the account, else InFlight's, else its legs); nil when not known; the factor the toon's speed bonuses give; a flight master's short name; the flight masters this toon knows on a map's continent ({ name, x, y } in world yards, its side or neutral, with legs in the flight data) | `HB.Flights.LegSeconds(from, to)`, `HB.Flights.RouteSeconds(stops)`, `HB.Flights.Factor()`, `HB.Flights.Short(name)`, `HB.Flights.Known(map)`; the seconds left of the flight under way (nil: none, not known or run out): `HB.Flights.Left()` | Flights.lua; GuideArrow |
| The guide arrow's next move on the way to the step's place ("to <zone>", "<node> - fly to <node>", "<dock> - boat to <dock>", a teleport's name); nil while the arrow is hidden or points at the place | `HB.GuideArrow.NextMove()`; hide or show the arrow (saved, at once): `HB.GuideArrow.Toggle()` | GuideArrow.lua; GuideWindow, key binding |
| An arrow to a place: a hidden frame (icon, distance, a grey `.where` line) at a saved corner, movable in unlock mode and by dragging; painted by yards (a text instead: grey, no direction; nil: "?"), the turn to the place (nil: no facing) and whether the target counts as reached (a check within 10 yards); with seconds (the time to get there) that time follows the yards | `HB.UI.Arrow(name, posKey, top, unlockId, title)`, `HB.UI.PaintArrow(arrow, yards, turn, atPlace, seconds)` | Widgets.lua; GuideArrow, Nodes |
| One quest from the leader's current report of a toon's quests: kind (nil: no current report; "done": complete or just turned in; "unknown": not in a partial report; "none"; "on"), the report's entry (complete flag, objectives) and the recent turn-in flag; callback `TeamQuestsChanged(name)` when a report comes or goes. Not readiness: an escort check asks for a fresh reply. Used by the quest tracker, the quest pins, the guide and the team in the quest log | `HB.TeamQuests.State(name, questID)` | TeamQuests.lua |
| The quest log's team actions on the leader: share a quest of this toon's log with the group (the share path of the quests part); abandon a quest here and on the team after one question naming its lost items, the followers asked only once it is gone from the log under the same lead | `HB.Quests.Share(questID)`, `HB.Quests.AbandonOnTeam(questID, key)` (key: the `HB.LeadingKey()` captured when the action was offered; nil or another lead refuses); whether the leader's automatic share leaves a quest out, so each toon takes it at the giver `HB.Quests.NotShared(questID)` (a known group start, or an item start with unknown flags) | Quests.lua (called by QuestLog.lua, Guide.lua) |
| An escort readiness check: ask the followers (says why when only a leader of a readable group can); the last check's answers for a quest, one line per follower, while its lead holds | `HB.Escorts.Check(questID)`, `HB.Escorts.Last(questID)` | Escorts.lua (called by QuestLog.lua) |
| A follower's state on a quest as one line for the leader: name, then each objective's have/need, `done`, `-` (not on it) or `?` (not known). Used by the quest tracker and the quest log's tooltip | `HB.TeamQuests.Line(name, questID)`, `HB.TeamQuests.Progress(name, questID)` (without the name, for GuideWindow.lua) | TeamQuests.lua |
| Class trainer spells by level for a faction and race ID (What's Training's tables in Training/, which register with `HB.TrainingClass(token)`) | `HB.Training.Spells(class, faction, race)` | Training.lua |
| This toon's training: class spells now (cost), at the next two levels, waiting for a talent or an earlier rank; recipes from the trainers' last listings (newest sighting decides, used wins a tie; unavailable never counts as now) | `HB.Training.Mine(level)`, `HB.Training.Recipes()`, `HB.Training.Ago(at)` ("today", "3 days ago") | Training.lua |
| A HaploBox page on the spellbook: a tab beside the book, a page of ours over its spell pages, one at a time, closed by the book's own navigation and hiding | `HB.SpellbookPages.Add(spec)` returns `{ Attach, Open, IsOpen, Toggle, Redraw }` | SpellbookPages.lua (Training and Spell Macros pages) |
| The spellbook's Training page: attach (and follow the trainingTab setting), redraw while open | `HB.Training.AttachTab()`, `HB.Training.RedrawTab()` | TrainingTab.lua (called by Training.lua) |
| A Mage's city portals for the group (spell, the teleport to the same city, the UiMapID both end on), in the order of their bits in a toon's stats field `portals` (`HB.stats[key].portals`) | `HB.Portals` | Core.lua, GuideArrow.lua |
| Hook Core's stats message reads for this toon's training counts (spells, recipes, cost; nil when not known), set by Training.lua while it runs | `HB.TrainingCounts()` | Core.lua, Training.lua |
| The quests that must be turned in before a quest (`all` from preQuestGroup, `any` from preQuestSingle), from the installed QuestieDB; nil when not known | `HB.QuestDB.Prerequisites(questID)`; who may take a quest: `Basics(questID)` (levels, race and class masks, 0 for none), `Gates(questID)` (quest gates, `unchecked` when a profession, reputation, item or spell gate is set), `RaceMask(raceID)` (contract 3), `QuestIDs()`, `Details(questID)` (objective text, reputation rewards, breadcrumbs, zoneOrSort); `IsID(n)` (a whole positive ID) | QuestDB.lua |
| Where quests happen, from the installed QuestieDB, read when asked: givers `{npcs, objects, items}`, turn-ins `{npcs, objects}`, an item's drop sources, one entry per objective (kind, IDs, text, source group and row, explicit index, places), NPC and object places as `{map, x, y}` (UiMapID, 0-1, only maps the client has, never converted again); nil when not known; `Status()` says why nothing answers (missing, contract, shape, maps). Read through the quest targets | `HB.QuestDB.Givers`, `TurnIns`, `ItemSources`, `Objectives`, `Items(questID)` (the items it hands over, needs and names in its objectives, each once), `Spawns(kind, id)`, `Name(kind, id)` (kind "dungeon": a dungeon's name by its area), `ForMyFaction(kind, ids)` (the NPCs not friendly only to the other faction, the objects whose faction template is not hostile to this toon's; not known: kept), `NpcFlagBits()` (contract 4), `NpcIDs()`, `Services(npcID)` (flags, subName), `ObjectsNamed(name)` (client language), `ItemIDs()`, `ItemSale(itemID)` (vendors, class, subClass, level), `PetFoodItems(names)` (contract 5), `HasBit(flags, b)`, `Status()` | QuestDB.lua |
| The quest facts' source (setting `questFacts`: "questie", or "haplobox" for HaploBox's own tables in GuideFacts.lua, read by QuestFacts.lua): every `HB.QuestDB` call above is answered by the picked source; a call the source cannot answer gives nil. Own facts never state class limits or gates (`Gates` carries `unknown = true`), and only the races left out are known | `HB.QuestDB.Native()` (own facts picked), `SourceKey()` (what caches compare with `~=` to forget what another source gave; a switch reads the log's quests from the new source at once through `HB.QuestTargets.SourceChanged()`, and the Guide's team queue starts again when the key changes), `Revision()` (rises when own facts gain this account's records; caches compare it too, the Guide's queue does not), `Eligible(questID, c)` (true, false, or nil when not known); `HB.QuestTargets.Eligible(questID)` for this character; `Backend(name)` (one source's own calls, for the parity report only); `HB.QuestParity.Start()` (`/hb questfacts parity`: counts per call and feature, saved as the account's `questFactsParity`). Own facts put this account's guide records (`HB.GuideRecords.Saved()`, read also with the recorder off; `HB.GuideRecords.Place(r, text)` reads one saved place, `Stamped(r, s)` checks a stamp) first: givers, turn-ins, places, services and an objective's places where its row, type and amount match; `HB.QuestFacts.Changed()` (the recorder, on a new record, giver, turn-in or service, or a new place kept) raises the revision once a frame and reads the log's quests again. Own facts also answer town services from recorded interactions (own flag bits; no repair, no titles), item sellers from recorded sales (class from the instant info, `level` nil: the caller reads the game's), objects by name and a quest's objective items; dungeons, details, prerequisites, provided item and pet food are nil. Automation takes, opens or confirms a quest under own facts only when `HB.QuestTargets.CannotTake` is false (race, class and gates known) and `StartsForGroup` is known | QuestDB.lua, QuestFacts.lua, QuestParity.lua, GuideRecorder.lua |
| The ground the toons walked on foot, as a directed graph of 20-yard cells per continent (this account's recorded cells joined with the team's merged ones in GuideFacts.lua's walks): the shortest walked way between two world points, with the unwalked legs to and from the graph apart; nil and "unknown" (no walked cell within 40 yards), "apart" (no recorded steps join them) or "limit" (search cap: not known). The cell size and direction bits the recorder writes are the graph's | `HB.WalkGraph.Way(continent, x, y, tx, ty)`, `HB.WalkGraph.Travel(continent, x, y, tx, ty, nodes, opts)` (the quickest way on foot or by one flight between the toon's known masters, in seconds; a walk with no graph way costs the straight line and sets `straight`; `opts.ground = false` walks no graph; `opts.pause` is called between parts of the work, where a caller's coroutine may yield; `opts.flights` takes `HB.WalkGraph.Flights(nodes)` made once for many calls; `opts.budget` `{ left = cells }` bounds many calls' searches together, a spent budget leaving straight estimates), `HB.WalkGraph.Flights(nodes, pause)` (the timed flights between the masters), `HB.WalkGraph.CELL`, `HB.WalkGraph.DIRS`, `HB.WalkGraph.RUN` | WalkGraph.lua; GuideArrow, Guide (route order) (cells: GuideRecorder.lua, `HB.GuideRecords.Walked()` gives the changes to the walked cells and the cap prunings among them; shipped: `HB.QuestFacts.Walks()`) |
| Where town services stand (Questie's townsfolk): innkeepers, flight masters, bankers, auctioneers, repairs, stable masters, battlemasters, spirit healers from QuestieDB's NPC flags; mailboxes, meeting stones, this toon's class trainers, each profession's trainers (kind "trainer:<profession>", by the titles the client gives them), weapon masters, riding trainers, (a Mage's) portal trainers, poison and general goods vendors and quartermasters by English name only; vendors of bags, reagents, trade goods, potions, and of the food, drink, pet food and ammo this toon's level can use, from QuestieDB's items (food and drink by the game's spell on the item); friendly NPCs only; the NPC and item lists are walked a part a frame once per QuestieDB | `HB.TownServices.Places(kind, whenReady)` (nil while walking; whenReady runs once done, and again when food or drink items load), `ItemLoaded(id)` (wired to `ItemInfoLoaded`), the professions with a trainer kind `HB.TownServices.Professions()` | TownServices.lua; QuestPins |
| A number for this login of the character that only grows, also across a same-second /reload (saved under its own key), to tell a toon's messages from two logins apart | `HB.LoginEpoch(key)` | Core.lua |
| The group as "party:"/"raid:" plus its sorted names, nil when not in a group or a name cannot be read: kept by whatever waits for a timer or a reply, which gives up when it differs | `HB.GroupKey()` | Core.lua |
| While this toon leads: its group key plus the handover epoch it holds, else nil; leader-side state waiting on a timer or replies gives up when it differs (also after leading passed away and back) | `HB.LeadingKey()` | Core.lua |
| The unlock element of a frame kept at a saved corner (posKey, defaultPoint), for a frame that is not a HaploBox window | `HB.Unlock.CornerElement(title, posKey, getFrame, extra)` (extra replaces `apply` or `preview`) | Unlock.lua, Flights.lua, Bags.lua, Auras.lua, QuestTracker.lua |
| Drag a frame by a handle outside unlock mode, saved as an unlock move: the frame's registered unlock element `id` gets `apply()` then `place(left, top, "drop")` (nothing saved after a layout change or a hide while held; refused while unlock mode is open) | `HB.Unlock.DragBy(handle, frame, id)` | Unlock.lua |
| A game window in the HaploBox look by the skin engine: art faded by alpha, our backdrop behind, post-hooks only, a /reload to switch; each window file in Skins/ registers with `HB.Skins.Add("login" or addon, fn)` | `HB.Skins.Panel(f, keep)` (its title: TitleContainer.TitleText, else TitleText; returns our backdrop, nil when the window cannot take it, so an adapter fades nothing more), `Title(fs[, height])` (bold accent title), `Strip(f, keep)`, `Keep(...)`, `Fade(region)`, `Backdrop(f, bg, out)`, `Button(b[, out])` (out as Backdrop's), `Close`, `MaxMin`, `Tab` (also a tab system's button, following SetTabSelected), `SideTab` (a check button, or a frame selected by SetChecked that starts from its SelectedTexture), `MiniTab` (MinimalTabTemplate: selection follows SetSelectedState, starts from IsSelected), `Arrow(button, direction[, out])` (returns a direction updater; out insets a plain button's edge as Backdrop's), `ScrollBar`, `Edit` (three pieces, a NineSlice or one Background), `MoneyInput`, `Dropdown`, `Check`, `Item` (edge follows the IconBorder's colour; a button without an icon key keeps its normal texture, its item), `Icon(b, ...)` (an icon button's slot art faded, its icon, overlays, glows and the regions given kept; then `Item`), `Text(fs)` (a text drawn for faded parchment in our text colour; a SimpleHTML's "P"), `Controls(f, { buttons, sidetabs, tabs, edits, dropdowns, scrollbars })` (each a key path, else a global name followed by keys), `Rows(scrollBox, fn)` and `Pool(owner, method, poolKey, fn)` (each row or pool member once, after every update or call of the method; after combat; an unreadable one at the next), `Find(f, path)`, `AnchorSafe(f)` (no secret aspect: a frame of ours may anchor to it) | Skins.lua |
| Colours, fonts, borders | `HB.Style.Color`, `HB.Style.ClassText(classFile, text)` (text in a class colour, as it is when the colour is not known), `HB.Style.ColorText(r, g, b, text)` (text in a colour code), `HB.Style.SetFont`, `HB.Style.Title(parent, size)` (a window title that follows the accent), `HB.Style.Text(parent, size, colour)` (an outlined text, white by default; colour is an RGB table or a colour name such as "gold") (and `HB.Style.UseFontObject` to go back to a shared font object; `HB.Style.FontObject(name)` is HaploBox's copy of a game font object, by the game's name), `HB.Style.Border` (one screen pixel; an optional thickness as on a 1440-line screen), `HB.Style.Shadow` (soft shadow round a frame, its rings as on a 1440-line screen, on/off), `HB.Style.Pixel(frame)` (one screen pixel in frame units), `HB.Style.Thick(frame, n)` (that line's width in the frame's units: it shrinks with the UI scale, never below one screen pixel; second value its strength, below 1 where that pixel is wider than the line should be), `HB.Style.Inset(region, frame[, thick])` (one screen pixel inside the edge by default, or the scaled border width from Thick), `HB.Style.Unsnapped(texture)` (drawn off the pixel grid: thin lines between pixels, pictures that move smoothly); borders, shadows and insets are sized again when the window or UI scale changes (in combat too, except a forbidden frame or one with a secret aspect or scale, which waits for the end of combat), then `PixelsChanged` is sent, always out of combat, for layouts sized in screen pixels (`HB.Style.Pixel` and `HB.Style.Thick`); `HB.Style.Border`'s fifth argument is a guard asked before that re-size, `HB.Style.TextShadow` | Style.lua |
| Buttons, switches, questions (a question can hold its first button for some seconds: `delay`; a money question asks gold, silver and copper and passes the amount in copper to `accept`: `money`; a text question has a text box and passes its text to `accept`, Accept waiting for some: `input`, the most letters); menus (title, divider, tick, submenu and pick rows; any row can be disabled), dropdowns and sliders (a settings item of kind "slider": range, step, format); a bordered frame's edge colour (a colour token or r, g, b); lines of text laid out top down from a pool (`Start`, `Add(text, colour, x, width)` with its top, the running height `y`, `End` hides the unused and returns the height) | `HB.UI.Button`, `HB.UI.CloseButton(parent, size)`, `HB.UI.Chevron(parent[, direction])` (returns a painter for the direction, colour and alpha), `HB.UI.Glyph(parent, kind)` (x, plus or minus), `HB.UI.Toggle`, `HB.UI.Ask`, `HB.UI.ShowMenu`, `HB.UI.Dropdown`, `HB.UI.Slider`, `HB.UI.Edge(frame, token or r, g, b)`, `HB.UI.TextLines(parent, size, minHeight)` | Widgets.lua |
| The enemy players window: show or hide it, is it shown (the table exists only while that part runs); news when it changes | `HB.EnemyWindow.Toggle()`, `HB.EnemyWindow.Shown()`, callback `EnemyWindowChanged` | EnemyPlayers.lua, Party.lua |
| Guild sync for the enemy list | `HB.EnemyGuild.StartSync(module, list)`, `HB.EnemyGuild.StopSync()` | EnemyGuild.lua, EnemyPlayers.lua |

Add a row when a new helper is shared by two or more files.

## Game rules

- Secure attributes change only out of combat (`HB.AfterCombat` for the rest).
- Values the game hides in combat (secrets) only reach StatusBar values,
  `SetFormattedText` and `SetText` (a hidden name shown as it is); no Lua
  compare, truth test, sort, sum or join on them. A call the client documents as
  answering secrets is asked through `HB.Call` or `HB.Read` before its answer is
  tested; `python tests/run.py` fails on such a call used directly as a condition.
- Every module can be switched off, and a module that is off registers nothing.
- One hardware click or key press is one action across the team (docs/compliance.md).

## Blizzard touch points

HaploBox's dependencies on the game's UI code are traceable, so a game patch shows what
it changed in them (tests/blizzard/check.py; it reads the Forever UI source, the
wow-ui-source branch for WoW Forever, as the game loads it: the TOCs' files for its game
type camelot and family mainline, and what their XML includes).

- A touch point carries a `blizzard: <id>` tag in a comment, naming a contract in
  tests/blizzard/contracts.json: why it is needed, the Blizzard symbols it depends on
  (`symbols`: frames, templates, mixins, functions and methods such as
  `MinimapClusterMixin:UpdateMinimapConfig`) and the ones the UI source cannot show
  (`unchecked`: the client's global strings, engine functions without documentation),
  and the game paths that would undo what we do but that nothing calls on Forever
  (`uncalled`: such as a function that re-parents a frame we park), and the game
  functions and methods our hooks hook (`called`: the game must keep calling them, or the
  hook never runs; an engine function too, whose body the source does not show). A
  `hooksecurefunc` on a game function or method lists it under `called` of the contract
  tagging that line (the coverage check fails otherwise; a widget method the patch check
  pins as `method M` and a hook whose target is not written out are exempt). A method is matched by its
  name on any receiver, so `called` shows that a call site exists, not that it reaches our
  frame.
- The patch check pins every widget method our code calls, on any receiver: `x:M()`, `x.M`
  read as a value, or a string of the name passed for a call. Its key is `method M`, apart from
  a global function `M`, and its pin holds every documented class's variant, so a patch that
  changes or drops one is reported. A contract lists a widget method (as `method M`) only to
  explain why it is needed.
  A tag alone on its line covers the next statement and every block it opens (a whole
  function, a table, a loop); at the end of a line, that line. In XML: `<!-- blizzard: <id> -->`.
- What is a touch point (`python tests/run.py` fails on an untagged one, on a tag that
  names no contract and on a contract no line names): `hooksecurefunc` on anything but
  HB; a lookup through `_G` or `rawget(_G, ...)` (not HaploBox's own names, other addons'
  libraries or a write); a call of a shared helper that acts on a game frame
  (`Kit.ParkBlizzard`, `Kit.HideBlizzard`; a new helper that takes
  a game frame goes into `HELPERS` in check.py); a game frame changed (`SetParent`,
  `SetPoint`, `Hide`, `HookScript` and the rest of `CHANGES` in check.py) or taken
  (assigned, returned, a field read); a game mixin; a game template (as a string, or `inherits` in XML); a game frame's name as a string.
  UIParent and GameTooltip used through their API are none.
- Not seen by the scan, so tagged by hand where the code uses them: frames reached
  through an API return or as a child of a frame (a frame's `.SpellBookFrame`,
  `GetMouseFocus()`), and what is done to them later.
- Not tagged: the game names the code only uses (frames, fonts, mixins, API functions,
  Enum tables, events, `.luacheckrc` read_globals). The patch check finds and pins those the
  UI source defines or documents, also a name the new source dropped (MISSING, and `--update`
  refuses while the code still uses it). A read_global the source neither defines nor
  documents (engine functions such as `UnitBuff`, global strings) cannot be checked: the
  check lists them as not checkable, and a patch that drops one is not reported.
- A new touch point: tag it with an existing contract or add one, then pin its symbols
  (`--update` below) in the same change.

Patch day, for a new client build:

1. Update the Forever UI source checkout to the new build.
2. Run `python tests/blizzard/check.py --ui <checkout>`. It lists, each with the lines of
   ours that depend on it: CHANGED (a diff against the pinned text), MISSING (the source no
   longer defines it), MOVED (another file), NEW (used since the last pin, nothing to
   compare), GONE globals (`.luacheckrc` read_globals the source no longer defines), CALLED
   (an `uncalled` path the source now calls, with the calling lines), NOT CALLED (a `called`
   hook target nothing calls any more), the unchecked names to try in the game, and the
   read_globals it cannot check.
3. Fix our code at those lines, or confirm the change does not touch what we rely on; run
   `python tests/run.py`.
4. Re-pin with `python tests/blizzard/check.py --ui <checkout> --update` (pins.json,
   pinned.txt, names.txt) and commit the pins with the fixes; set `## Interface:` in
   HaploBox.toc to the new build.

## Before every review request

1. `python tests/run.py` passes (the full run, with no argument; `python tests/run.py <name>` runs only the test
   files whose name contains it, for work in progress): lint (luacheck, settings in `.luacheckrc`; ruff over the Python tooling), syntax,
   bindings, test hooks, the addon's own media paths, calls that may answer secrets used as conditions, the raw pcall count per file (tests/raw-pcall.json: a game call goes through `HB.Call`, `HB.Read` or `HB.PCall`, and a file's number is lowered in the change that lowers its count), Blizzard touch points, the build scripts' self-tests (tests/tools/) and behaviour tests. The lint checks globals: a game name read for
   the first time goes in `read_globals`; a global write is allowed only in the file that
   owns it (`files[...]`): a SavedVariable, a binding or slash name, or a contract another
   addon or a template reads. The tests are linted too, with every check but the global
   ones (the stubs set the game's API as globals).
2. Reuse check: for each new function, say which existing helper was searched for and
   why none fits.
3. Orphan check: for each removed or renamed thing, search for what used it and remove
   what is now unused.
4. No plan labels in shipped files: no decision, box or risk numbers from a plan.
5. The README and docs say what the code now does.

## At the end of each piece of work

Run a quick sweep for unused code and duplicated helpers over the files the work
touched, before closing it, instead of leaving it for the plan's final audit.
`python tools/unread.py` lists functions in table fields, default keys and settings keys
that nothing else names: candidates to judge, since a key built at run time looks unread.
