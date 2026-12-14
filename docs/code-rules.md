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
| An event several parts may answer, only one of them (GOSSIP_SHOW: the automatic choices, then HaploBox's dialog): by order, the first handler that returns true takes it | `M:RegisterClaim(event, order, fn)` | Core.lua, Quests.lua, Gossip.lua, OwnDialog.lua |
| Tell whether an event was answered while the handlers before yours ran (a game call there fired the next event at once): the number of the delivery running now, a nested one always higher | `HB.EventNumber()` | Core.lua, OwnDialog.lua |
| The game's friendship tooltip for a faction (0: the NPC talked to) | `HB.FriendshipTooltip(owner, factionID, anchor)` | OwnCharacter.lua, OwnDialog.lua |
| Party units that exist (the player first with `true`) | `HB.PartyUnits(withMe)` | Core.lua |
| Party or raid units that exist | `HB.GroupUnits()` | Core.lua |
| A unit token that is the player or a party or raid member (a UNIT_NAME_UPDATE filter) | `HB.IsGroupUnit(unit)` | Core.lua |
| Team members in my group, never me | `HB.TeamMembersInGroup("party" \| "raid" \| "any")` | Core.lua |
| A usable number (not secret, NaN or infinite), in bounds | `HB.Finite(v, lo, hi)`, `HB.Clamp(v, lo, hi, fallback)` | Core.lua |
| Compare names | `HB.Norm(name)` | Core.lua |
| The item or spell IDs typed in a setting ("123, 456") as a set | `HB.IdSet(text)` | Core.lua, Vendor.lua, Hazards.lua |
| Train all at the trainer shown (every available skill within the money), and whether the vendor part offers it | `HB.Vendor.TrainAll()`, `HB.Vendor.TrainAllOn()` | Vendor.lua, OwnTrainer.lua |
| Is a value one the game hides (secret); a text that is set, not secret and not empty, else nil; a value addons may read (not secret, not a secret table) of a Lua type, or one field of such a table, else nil | `HB.secret(v)`, `HB.Str(v)`, `HB.Readable(v, type)`, `HB.ReadField(t, key, type)` | Core.lua |
| Call a game function that may be missing, error or answer a secret: its first result, else nil; that result only when readable and of one kind; or pcall's status and results when a nil result must be told from a failed call | `HB.Call(fn, ...)`, `HB.Read(kind, fn, ...)`, `HB.PCall(fn, ...)` | Core.lua |
| The toon gains no more experience (switched off, or at the level cap the game's rules give) | `HB.AtMaxLevel()` | Core.lua |
| The leader asks the team toons in its group one fresh question and collects their answers (epoch, seq, freshness, once per ask, a window) | `HB.TeamAsk(kind, def)` | TeamAsk.lua |
| A whole number read from addon message text (at most 10 digits), else nil | `HB.WireNumber(s)` | Core.lua |
| A group message from this toon's stored leader, in the group, while this toon does not lead (a question to answer) | `HB.LeaderAsks(sender, channel)` | Core.lua |
| The NPC or object ID in a readable GUID of the kinds in a set (`{ Creature = true, Vehicle = true }`) | `HB.NpcIDFromGUID(guid, kinds)` | Core.lua |
| A name or role for the team message | `HB.CleanName(name)`, `HB.ValidRole(role)` | Core.lua |
| A unit's full name | `HB.UnitIdent(unit)` | Core.lua |
| Is this WoW Forever | `HB.IsForever()` | Core.lua |
| A spell's name (secret, empty or failing answers give nil) | `HB.SpellName(id)` | Core.lua |
| A gear set's name (nil for an ID that names no set: the game's lookup errors on one) | `HB.EquipmentSetName(id)` | Core.lua |
| A PvP rank's title for a unit's faction and sex, as the game words it (no rank: the game's no-rank name) | `HB.PvPRankTitle(rank, unit)` | Core.lua |
| Does this character know a spell (nil: known; "book": known or in the spellbook; "pet": the pet's); false when unreadable | `HB.SpellKnown(id, mode)` | Core.lua |
| A game setting (CVar) as text or true/false; nil when unreadable | `HB.CVar(name)`, `HB.CVarBool(name)` | Core.lua |
| Is a unit token me or in my group; this character's class file; the server clock in seconds (one clock for anything sent between toons) | `HB.FromGroup(src)`, `HB.MyClass()`, `HB.ServerTime()` | Core.lua |
| Does a part's saved switch differ from how it was loaded (a /reload applies it) | `HB.ModulesWaitReload()` | Core.lua |
| The game's item info (name, quality, level, icon, price, class), asking the game to load it once; is it still loading (answer: callback `ItemInfoLoaded(id)`); class and subclass from the instant info | `HB.ItemInfo(item)`, `HB.ItemLoading(id)`, `HB.ItemClass(item)`, `HB.ItemSpell(item)` (the name of the spell it casts; asks the same way) | Core.lua |
| Every known character's item data (own account's and the team's); the saved item data | `HB.ItemCharacters()`, `HB.ItemStore()` | Items.lua |
| Read an item entry (saved or received), with its bounds | `HB.ParseItemEntry(e)` -> id, count, item string | Items.lua |
| Who has an item and where; every known item id | `HB.ItemOwners(id)`, `HB.KnownItemIds()`, `HB.ItemPlaces` | Items.lua |
| This character's item data key; which bags, bank tabs and account bank tabs exist and their usable slots (keyring: `GetKeyRingSize`); can it see the account bank | `HB.CharKey()`, `HB.BagContainers()`, `HB.BankContainers()`, `HB.AccountBankContainers()`, `HB.ContainerSlots(bag)`, `HB.AccountBankShown()` | Items.lua |
| A name without its realm | `HB.ShortName(name)` | Core.lua |
| A text without its leading and trailing spaces; seconds as minutes:seconds | `HB.Trim(s)`, `HB.MinSec(seconds)` | Core.lua, Auras.lua, Nodes.lua, ProfileShare.lua, Profiles.lua, Meters.lua, Flights.lua |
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
| Unit frame parts: a status bar or plain texture; health, power and range painted secret-safe; a health or power value text ("6663 100%", the game formats hidden values); a unit portrait (3D model, else 2D); a unit's whole model to view (the player as the character sheet's scene, another unit as the inspect window's model, or a creature display such as a mount; turn, zoom, reset; never equips); a secure unit button (left targets, right opens the menu) that click-casting finds; every unit button; a hook for new ones; hide a game frame a HaploBox frame replaces (out of combat, not while Edit Mode is open), or park one it covers only for a while (reversible, events kept) and ask whether it is parked now; move game frames Edit Mode lays out only when that is safe; a block of aura icons the game paints, wrapping, one group per line start (secret-safe, optional right-click cancel), its filters (icon size fixed until /reload), a refresh; a cast bar (icon, name, time) and the one cast driver for every cast bar (readable timing only, pushback re-read, interrupt flash for the shown cast) | `HB.Kit.Bar(parent, fg, bg, name)`, `HB.Kit.Solid`, `HB.Kit.PaintHealth(bar, text, unit, deficit)` (text may be nil), `HB.Kit.PaintPower(bar, unit, dim)`, `HB.Kit.PaintValue(text, unit, kind, withPercent, prefix)`, `HB.Kit.Portrait(parent)`, `HB.Kit.PaintPortrait(portrait, unit)`, `HB.Kit.Model(parent, opts)` (`:SetUnit(unit)` true when shown, `:SetCreature(displayID)` the same for a creature display, `:Reset()`; `opts.onDrop` for drops and left clicks on it), `HB.Kit.PaintRange(frame, unit)`, `HB.Kit.UnitButton(f)`, `HB.Kit.Buttons()`, `HB.Kit.Created`, `HB.Kit.HideBlizzard(frame, still)`, `HB.Kit.ParkBlizzard(frame, want, changed)`, `HB.Kit.IsParked(frame)`, `HB.Kit.WhenSafe(key, fn)` (run now, or once combat has ended and Edit Mode is closed), `HB.Kit.PlayerMapPosition(mapID)` (the player's map, or the given one: map ID, x, y 0..1, or nil), `HB.Kit.AuraRow(parent, unit, opts)`, `HB.Kit.SetAuraRow(row, filters)`, `HB.Kit.SetAuraRowGrowth(row, fromRight)`, `HB.Kit.SetAuraRowLook(row, textShadow)`, `HB.Kit.AuraPerLine(width, size)`, `HB.Kit.RefreshAuraRow(row)`, `HB.Kit.CastBar(parent, name, opts)`, `HB.Kit.ShowCast(bar, unit, event, castGUID, interruptedBy)`, `HB.Kit.StopCast(bar, forget)` | UnitKit.lua |
| An equipment slot of a unit as an item button: drawn with the game's item button helpers and read as the game's character window's slots (icon or empty art, count, quality, cooldown, broken or unusable tint, lock, lit while the cursor's item fits), the item's tooltip, a modified click links (the socket click opens its sockets); for the player a click, drag or drop picks up or equips the cursor's item; read-only for another unit; no right-click use (protected); a unit's gear slots in the paper doll's columns and the bottom row centred. Used by the gear tab and the inspect window | `HB.Kit.ItemSlot(parent, unit, slotName, opts)` (`opts.readOnly`, kept across `slot:SetUnit(unit)`; nil for a slot the game does not know), `HB.Kit.GearSlots(parent, unit, bottomNames, { width, size, gap, readOnly })` (slots by name, each with `slot.column`), `HB.Kit.LayoutGearRow(parent, slots, bottomNames, grid)`, `slot:Refresh()`, `slot:SetIgnored(on)` (the game's mark for a slot a gear set leaves out), `slot:EmptyArt()`, `slot.tooltipAnchor = fn(slot)` (GameTooltip:SetOwner's arguments), `HB.Kit.TintItem(button, red)` (any item button: red for broken or unusable, else white) | ItemSlots.lua |
| Is HaploBox's minimap the click-through gatherer map now (draw pins without the mouse) | `HB.MinimapClickThrough()` (exists only while the Minimap part runs) | Minimap.lua, Nodes.lua |
| Is the minimap square (HaploBox's Minimap part, or another minimap addon) | the game-wide `GetMinimapShape()` ("SQUARE"; nil or another answer: round) | Minimap.lua, MinimapMath.lua |
| Minimap maths: the player's map position and the map's size, one snapshot of the minimap's zoom and rotation, a map position to a minimap offset and back, is an offset on the visible minimap (round, or square with its corners), an offset beyond it moved onto its edge so a pin of the given size stays wholly on it (half its side in on a square minimap, half its diagonal on a round one); between a part's redraws, its shown pins with `mapPos = { map, x, y, edge }` moved every frame to where that spot is now (off the map: on the edge, inset by the pin's own width, with edge set, else hidden with its tooltip) | `HB.MinimapMath.PlayerPos()`, `Snapshot()`, `ToOffset(map, x, y, snap)`, `ToMap(sx, sy)`, `Inside(sx, sy, half)`, `Edge(sx, sy, half, size)`, `Follow(pins)` | MinimapMath.lua |
| What the quests in the log need and where: static facts read from QuestieDB once per quest (objective records with their NPCs, objects, items, object names and places; turn-in places), the log's quests with their complete flag, the game's objective row for a record with its index in the game's list (matched by type and name, or the hidden objective's explicit index; nil when not sure), a quest's title; a part registers with `Use(fn)` and fn runs after each change | `HB.QuestTargets.Use(fn)`, `Quests()`, `ObjectiveRow(rec)`, `Title(questID)`, `LogIndex(questID)` (above 0 in the log, 0 not, nil when the game cannot say), `InLog(questID)`, `Chain(questID)` and `Breadcrumbs(ids)` (the next quests in a quest's chain and the breadcrumbs this toon's race and class allow, `{ questID, title, level }`), `TurnedIn(questID)` (true, false or nil; a quest turned in this session at once), `CannotTake(questID)` (race, class, faction, too high a level or the other quest of an exclusive pair; nil when not known), `Givers(style)` (the quests this toon can take in the level window of a low-level choice `{ kind = "game" | "all" | "offset" | "range", offset, min, max }`, as Questie, with title, level, givers' places (friendly NPCs, objects, a starting item's droppers; thinned, at most 30), repeatable and grey; worked out again only for another style, after a quest is taken, dropped or turned in, a level up or another QuestieDB) | QuestTargets.lua |
| Sit beside HaploBox's minimap and follow it | `HB.MinimapEdges()` (its outer left and right edges, the buttons beside it included, and the frame; nothing while the part is off or the map not yet taken) and the `MinimapPlaced` callback after each placement | Minimap.lua, Buffs.lua, MapButtons.lua |
| Add a button to the column beside HaploBox's minimap | `table.insert(HB.MinimapStack, frame)` then `HB.UpdateMinimap()`: placed under the tracking, calendar and addon buttons, counted in the edges; the table exists only while the minimap part runs (enable after it: modules start in TOC order) | Minimap.lua, MapButtons.lua |
| Move a frame in unlock mode | `HB.Unlock.Register(id, element)` | Unlock.lua |
| Whether the unlock banner's Snap switch is on (a dropped frame snaps; meter windows dock only with it) | `HB.Unlock.snap` | Unlock.lua |
| Extra parts on every team frame row: functions run when a row is made, sized, refreshed, cleared or enabled | `HB.RowHooks.create`, `size`, `refresh`, `clear`, `enable` | Party.lua; Auras, Lead, Indicators, Pets, Dispels |
| The team frame rows shown now | `HB.ShownRows()` | Party.lua; Auras, Heals, Lead, Pets |
| The guide's steps for the tracker: the list, whom the current step waits for, skip a step; callback `GuideChanged` after the steps are worked out | `HB.Guide.Steps()`, `HB.Guide.Waiting()`, `HB.Guide.Skip(step)` | Guide.lua; QuestTracker |
| Room the XP and reputation bars take at the bottom of the screen (0 while off); news when it changes | `HB.DataBarsTop()` (exists only while that part runs); callback `DataBarsPlaced` | DataBars.lua, ActionBars.lua |
| The bag bar: is it on, show or hide it | `HB.BagBarOn()`, `HB.ToggleBagBar()` | Bags.lua, Minimap.lua |
| Does a part show here: its choice setting "main" (the part's own Main view rule), "leader" or "all" | `HB.ShownOn(key, mainRule)` | Profiles.lua; Meters, QuestTracker, Auras |
| This character's view: is it the Main view, switch it; news after the profile and layout are in place | `HB.Profiles.IsMainView()`, `HB.ToggleMainView()`, callback `MainViewChanged(main)` | Profiles.lua |
| A part's setting acts at once when changed (and after a profile switch) | `self:RegisterCallback("SettingChanged", function(key, value, switching) ... end)` in the part's OnEnable, after its setup, acting on its own keys; with `switching` (a profile switch) skip a redraw the part's ProfileChanged does anyway; Core's `HB.OptionEffects` sends it | Core.lua and each part |
| A HaploBox window: border, title, close, saved corner, drag, Esc, unlock element; put it back at its corner (profile change) | `HB.Unlock.Window(name, opts)`, `HB.Unlock.PlaceWindow(w)` | Unlock.lua |
| A HaploBox window in place of a game window (its switches, one per page for a window with tabs, the takeover of the game's window by kind: a plain frame, a UI panel, a window HaploBox never opens or closes ("keys": its keys step aside while the game's shows), or a window the game shows on the answer to a request ("request": a post-hook on the game's opener takes the request and unregisters the game frame's answer event; no Game window button), or a window the game shows from its own frames' events ("event": those events unregistered from the game's frames while its switch is on (and def.when() holds; `Reroute(id)` applies a change of it after any open session; def.begins: a session that starts before any frame shows stays with the side it began on until def.ends), at once both ways, waiting while a game session is open; closing ours ends the session; no Game window button), or a window the game's interaction manager opens ("interaction": ours registered for its interaction type and the game's other route turned off, at login only, so the switch applies after a /reload; closing ours ends the game's session; no Game window button), or a panel beside a game window that stays the game's ("beside": shown, placed by def.place and refreshed while the game window shows and the switch is on; hidden with it or at once when switched off); the game's key binding commands as override bindings; the Game window button (a window with an opener) and Shift); open it from a HaploBox entry point (a UI panel's window through the game's own opener, whose hook decides); a UI panel the game refused to show (in combat from add-on code): ours shown without its game frame | `HB.OwnWindows.Register(def)`, `HB.OwnWindows.Toggle(id)`, `HB.OwnWindows.Open(id)`, `HB.OwnWindows.OpenSession(id)`, `EndSession(id)`, `Owns(id)`, `Reroute(id)`, `Yield(id, on)` (an open session's window steps aside for another addon's window and comes back) | OwnWindows.lua |
| Secure buttons (cast a spell, use an item or toy) over the rows of a window of ours: the window under a protected layer, buttons placed by screen position and frozen in combat with the window, a secure close and toggle | `HB.SecureLayer.New(window, name)` -> `layer:Set(region, attrs, clip)`, `:Clear(region)`, `:Dirty()`, `:Sync()`, `:Locked()`, `:KeyButton(name, onClick)`; an own window gets one with `def.secure` | SecureLayer.lua |
| The same buttons over a window that stays free in combat (it shows, hides and repaints as any other): the buttons work out of combat only: a secure click guard refuses them in combat, a state handler hides them as combat starts, and they show again only once set and placed after it | `HB.SecureLayer.Overlay(window, name)`, made out of combat, with the same `Set`, `Clear`, `Dirty`, `Sync` and `Locked` | SecureLayer.lua |
| The spellbook HaploBox parts sit on: ours while in use (its window, grid, rows with the game's item fields, holds that stop casting, refill/navigate/show/hide listeners); is the book in use open | `HB.OwnSpellbook.InUse()`, `.Window()`, `.Area()`, `.Rows()`, `.Hold(kind, on)`, `.OnRefill/OnNavigate/OnShow/OnHide(fn)`; `HB.SpellbookPages.BookVisible()` | OwnSpellbook.lua, SpellbookPages.lua |
| The open flight map's nodes: index, name, reachable, current and the game's node type | `HB.TaxiNodes()` | Flights.lua |
| Is an own window in use (its part and a switch on) | `HB.OwnWindows.IsOn(id)` | OwnWindows.lua |
| Bind an own window's keys again when its page becomes available or not (def.tabOn changed without a setting change; waits for combat's end) | `HB.OwnWindows.BindKeys()` | OwnWindows.lua |
| End a held drag of a window as a drop (before combat starts) | `HB.Unlock.EndDrag(frame)` | Unlock.lua |
| Whether a quest starts for the whole group (escorts, group events), from the installed QuestieDB read at runtime: true, false, or nil when not known; every automatic accept takes only `false`, except NPC pickup of a quest whose starter hands an item over, taken when not known; whether the quest starter hands an item over (QuestieDB sourceItemId): true, false, or nil when not known | `HB.QuestDB.StartsForGroup(questID)`, `HB.QuestDB.ProvidesItem(questID)` | QuestDB.lua |
| A quest's own level from QuestieDB (nil when not above 0) | `HB.QuestDB.Level(questID)` | QuestDB.lua |
| One quest from the leader's current report of a toon's quests: kind (nil: no current report; "done": complete or just turned in; "unknown": not in a partial report; "none"; "on"), the report's entry (complete flag, objectives) and the recent turn-in flag; callback `TeamQuestsChanged(name)` when a report comes or goes. Not readiness: an escort check asks for a fresh reply. Used by the quest tracker, the quest pins and the guide | `HB.TeamQuests.State(name, questID)` | TeamQuests.lua |
| Class trainer spells by level for a faction and race ID (What's Training's tables in Training/, which register with `HB.TrainingClass(token)`) | `HB.Training.Spells(class, faction, race)` | Training.lua |
| This toon's training: class spells now (cost), at the next two levels, waiting for a talent or an earlier rank; recipes from the trainers' last listings (newest sighting decides, used wins a tie; unavailable never counts as now) | `HB.Training.Mine(level)`, `HB.Training.Recipes()`, `HB.Training.Ago(at)` ("today", "3 days ago") | Training.lua |
| A HaploBox page on the spellbook: a tab beside the book, a page of ours over its spell pages, one at a time, closed by the book's own navigation and hiding | `HB.SpellbookPages.Add(spec)` returns `{ Attach, Open, IsOpen, Toggle, Redraw }` | SpellbookPages.lua (Training and Spell Macros pages) |
| The spellbook's Training page: attach (and follow the trainingTab setting), redraw while open | `HB.Training.AttachTab()`, `HB.Training.RedrawTab()` | TrainingTab.lua (called by Training.lua) |
| Hook Core's stats message reads for this toon's training counts (spells, recipes, cost; nil when not known), set by Training.lua while it runs | `HB.TrainingCounts()` | Core.lua, Training.lua |
| The quests that must be turned in before a quest (`all` from preQuestGroup, `any` from preQuestSingle), from the installed QuestieDB; nil when not known | `HB.QuestDB.Prerequisites(questID)`; who may take a quest: `Basics(questID)` (levels, race and class masks, 0 for none), `Gates(questID)` (quest gates, `unchecked` when a profession, reputation, item or spell gate is set), `RaceMask(raceID)` (contract 3), `QuestIDs()`, `Details(questID)` (objective text, reputation rewards, breadcrumbs, zoneOrSort); `IsID(n)` (a whole positive ID) | QuestDB.lua |
| Where quests happen, from the installed QuestieDB, read when asked: givers `{npcs, objects, items}`, turn-ins `{npcs, objects}`, an item's drop sources, one entry per objective (kind, IDs, text, source group and row, explicit index, places), NPC and object places as `{map, x, y}` (UiMapID, 0-1, only maps the client has, never converted again); nil when not known; `Status()` says why nothing answers (missing, contract, shape, maps). Read through the quest targets | `HB.QuestDB.Givers`, `TurnIns`, `ItemSources`, `Objectives`, `Spawns(kind, id)`, `Name(kind, id)`, `ForMyFaction(kind, ids)` (the NPCs not friendly only to the other faction, the objects whose faction template is not hostile to this toon's; not known: kept), `NpcFlagBits()` (contract 4), `NpcIDs()`, `Services(npcID)` (flags, subName), `ObjectsNamed(name)` (client language), `ItemIDs()`, `ItemSale(itemID)` (vendors, class, subClass, level), `PetFoodItems(names)` (contract 5), `HasBit(flags, b)`, `Status()` | QuestDB.lua |
| Where town services stand (Questie's townsfolk): innkeepers, flight masters, bankers, auctioneers, repairs, stable masters, battlemasters, spirit healers from QuestieDB's NPC flags; mailboxes, meeting stones, this toon's class trainers, profession trainers, weapon masters, riding trainers, (a Mage's) portal trainers and poison vendors by English name only; vendors of bags, reagents, trade goods, potions, and of the food, drink, pet food and ammo this toon's level can use, from QuestieDB's items (food and drink by the game's spell on the item); friendly NPCs only; the NPC and item lists are walked a part a frame once per QuestieDB | `HB.TownServices.Places(kind, whenReady)` (nil while walking; whenReady runs once done, and again when food or drink items load), `ItemLoaded(id)` (wired to `ItemInfoLoaded`) | TownServices.lua |
| A number for this login of the character that only grows, also across a same-second /reload (saved under its own key), to tell a toon's messages from two logins apart | `HB.LoginEpoch(key)` | Core.lua |
| The group as "party:"/"raid:" plus its sorted names, nil when not in a group or a name cannot be read: kept by whatever waits for a timer or a reply, which gives up when it differs | `HB.GroupKey()` | Core.lua |
| While this toon leads: its group key plus the handover epoch it holds, else nil; leader-side state waiting on a timer or replies gives up when it differs (also after leading passed away and back) | `HB.LeadingKey()` | Core.lua |
| The unlock element of a frame kept at a saved corner (posKey, defaultPoint), for a frame that is not a HaploBox window | `HB.Unlock.CornerElement(title, posKey, getFrame, extra)` (extra replaces `apply` or `preview`) | Unlock.lua, Flights.lua, Bags.lua, Auras.lua, QuestTracker.lua |
| Drag a frame by a handle outside unlock mode, saved as an unlock move: the frame's registered unlock element `id` gets `apply()` then `place(left, top, "drop")` (nothing saved after a layout change or a hide while held; refused while unlock mode is open) | `HB.Unlock.DragBy(handle, frame, id)` | Unlock.lua |
| A game window in the HaploBox look (our background and edge, its art faded, its title in our font), all or nothing, never moving it or writing on it; a protected window (or one that will not say) is left alone in combat and skinned when it ends; `spec.buttons` (panel buttons and red three-slice ones), `spec.dropdowns` (WowStyle1), `spec.sidetabs` (LargeSideTabButtonTemplate), `spec.righttabs` (RightSideTabTemplate: its one unnamed BORDER texture), `spec.searchboxes` (three-piece or nine-slice, lit on focus), `spec.globalart` and `spec.globalextra` (art that has only a global name, read from the global table only: required like `spec.art` and optional like `spec.extra`; a key path is never looked up globally), `spec.unnamed` (`{ path, layer }`: a backdrop without a key, the one texture in that layer of the frame at path whose GetName is nil and that is not an Icon or a state texture; with `beside = "GlobalName"` only one whose first anchor is that region, nothing when the region is missing or an anchor is secret; optional like `spec.extra`, and nothing is chosen when there are two or one will not say what it is; GetName does not see every XML parentKey, so a keyed texture in the same layer would be a second candidate), `spec.shadowed` (`{ path, layer, name }`: the same walk for the one texture of that name its global no longer reaches, a template texture a later one of the same key and name shadows; `""` is the window itself), `spec.bare` (our decoration without fill or edge, for a page that fills a frame which has ours), `spec.squares` (square icon buttons), `spec.close`, `spec.title` (a key path, else a global name followed by keys, like a control), `spec.maxmin` (MaximizeMinimizeButtonFrame), `spec.minitabs` (MinimalTabTemplate: three pieces, selection read from the game's IsSelected), `spec.tabs` (PanelTabButtonTemplate; a path to a list means each tab; selection read from the game's Left piece by an OnUpdate on our own frame, never a hook on shared code) and `spec.scrollbars` (MinimalScrollBar: track and thumb), each a key path from the window or a global name followed by keys, and `spec.pools` (`{ path, kind }`: frame pools whose active members are controls of that kind, read in one guarded walk; a member acquired while the window shows is painted within a quarter second by an OnUpdate on our window decoration), per kind in WindowSkin's KINDS table, are skinned or left whole each on its own and put back with the window (hover and selection read by an OnUpdate on our own decoration, no hook on the game's control), and a protected control in combat holds the whole window until combat ends; `spec.texts` (`{ title = { entries }, text = { entries } }`: font strings, a SimpleHTML through its "P", that sat on faded parchment, set in the game's light "Stone" title and text colours, every one required; an entry is a path, or `{ path, layer }` for the one unnamed font string in that layer; a colour the game set anew since keeps the game's on removal); `spec.changed()` (called once the window's look has changed, an Apply or Remove held for the end of combat included); `spec.allowed()` is asked before every paint, the after-combat one included; `Remove` puts the game's look back (a protected window after combat; the latest Apply or Remove of a window wins). Windows are listed by group in WindowLook.lua (GROUPS: switch, windows with spec and load-on-demand addon) | `HB.WindowSkin.Apply(frame, spec)`, `HB.WindowSkin.Remove(frame)`; `HB.WindowSkin.AnchorSafe(frame)` (no secret aspect: a frame of ours may anchor to it); `HB.WindowSkin.Skinned(frame)` (in our look now); `HB.WindowSkin.Named(path)` (a global name followed by keys) | WindowSkin.lua |
| Colours, fonts, borders | `HB.Style.Color`, `HB.Style.ClassText(classFile, text)` (text in a class colour, as it is when the colour is not known), `HB.Style.ClassHex(classFile)` (that colour as an "ffrrggbb" string, or nil), `HB.Style.SetFont`, `HB.Style.Text(parent, size, colour)` (an outlined text, white by default; colour is an RGB table or a colour name such as "gold") (and `HB.Style.UseFontObject` to go back to a shared font object; `HB.Style.FontObject(name)` is HaploBox's copy of a game font object, by the game's name), `HB.Style.Border` (one screen pixel; an optional thickness as on a 1440-line screen), `HB.Style.Shadow` (soft shadow round a frame, its rings as on a 1440-line screen, on/off), `HB.Style.Thick(frame, n)` (that line's width in the frame's units: it shrinks with the UI scale, never below one screen pixel; second value its strength, below 1 where that pixel is wider than the line should be), `HB.Style.Inset(region, frame)` (a region one pixel inside a frame's edge), `HB.Style.Unsnapped(texture)` (drawn off the pixel grid: thin lines between pixels, pictures that move smoothly); borders, shadows and insets are sized again when the window or UI scale changes, then `PixelsChanged` is sent for layouts sized in screen pixels (`HB.Style.Thick`); `HB.Style.Border`'s fifth argument is a guard asked before that re-size, `HB.Style.TextShadow` | Style.lua |
| Buttons, switches, questions (a question can hold its first button for some seconds: `delay`; a money question asks gold, silver and copper and passes the amount in copper to `accept`: `money`; a text question has a text box and passes its text to `accept`, Accept waiting for some: `input`, the most letters); menus (title, divider, tick, submenu and pick rows; any row can be disabled), dropdowns and sliders (a settings item of kind "slider": range, step, format) | `HB.UI.Button`, `HB.UI.Toggle`, `HB.UI.Ask`, `HB.UI.ShowMenu`, `HB.UI.Dropdown`, `HB.UI.Slider` | Widgets.lua |
| A scrolled tree of rows of one height whose headers fold; only the rows in view exist, reused as it scrolls | `HB.UI.TreeList(parent, opts)` (`list:SetNodes(nodes)`, `list:Toggle(key)`) | Widgets.lua |
| A tooltip while the mouse is over a widget: shown on enter, gone on leave or hide, a button's own hover paint kept; a reused row repainted under the mouse calls its tip again when `f.hover` | `HB.UI.Hover(f, tip)` | Widgets.lua |

Add a row when a new helper is shared by two or more files.

## Game rules

- Secure attributes change only out of combat (`HB.AfterCombat` for the rest).
- Values the game hides in combat (secrets) only reach StatusBar values,
  `SetFormattedText` and `SetText` (a hidden name shown as it is); no Lua
  compare, sort, sum or join on them.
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
  hook never runs; an engine function too, whose body the source does not show). A new
  `hooksecurefunc` on a game function lists it under `called`. A method is matched by its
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
  (`Kit.ParkBlizzard`, `Kit.HideBlizzard`, `HB.WindowSkin.Apply`; a new helper that takes
  a game frame goes into `HELPERS` in check.py); a game frame changed (`SetParent`,
  `SetPoint`, `Hide`, `HookScript` and the rest of `CHANGES` in check.py) or taken
  (assigned, returned, a field read); a game mixin; a game template (as a string, or `inherits` in XML); a game frame's name as a string.
  UIParent and GameTooltip used through their API are none.
- Not seen by the scan, so tagged by hand where the code uses them: frames reached
  through an API return or as a child of a frame (a frame's `.SpellBookFrame`,
  `GetMouseFocus()`), and what is done to them later.
- Not tagged: the game names the code only uses (frames, fonts, mixins, API functions,
  Enum tables, events, `.luacheckrc` read_globals). The patch check finds and pins them
  itself, also a name the new source dropped (MISSING, and `--update` refuses while the
  code still uses it).
- A new touch point: tag it with an existing contract or add one, then pin its symbols
  (`--update` below) in the same change.

Patch day, for a new client build:

1. Update the Forever UI source checkout to the new build.
2. Run `python tests/blizzard/check.py --ui <checkout>`. It lists, each with the lines of
   ours that depend on it: CHANGED (a diff against the pinned text), MISSING (the source no
   longer defines it), MOVED (another file), NEW (used since the last pin, nothing to
   compare), GONE globals (`.luacheckrc` read_globals the source no longer defines), CALLED
   (an `uncalled` path the source now calls, with the calling lines), NOT CALLED (a `called`
   hook target nothing calls any more), and the unchecked names to try in the game.
3. Fix our code at those lines, or confirm the change does not touch what we rely on; run
   `python tests/run.py`.
4. Re-pin with `python tests/blizzard/check.py --ui <checkout> --update` (pins.json,
   pinned.txt, names.txt) and commit the pins with the fixes; set `## Interface:` in
   HaploBox.toc to the new build.

## Before every review request

1. `python tests/run.py` passes: lint (luacheck, settings in `.luacheckrc`), syntax,
   bindings, test hooks, Blizzard touch points and behaviour tests. The lint checks globals: a game name read for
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
