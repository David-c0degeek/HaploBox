-- Quest pins on the minimap: objectives and turn-ins of the quests in the log.

local WOLVES, CAMP = 33, 34
local WOLF, BEAR, CHEST, PELT, GUARD = 299, 300, 500, 750, 301

-- the minimap is 140 px across (466.67 yards at zoom 0) on a 3000 x 2000 yard map
local function start(db, opts)
	opts = opts or {}
	W.quests = { { title = "Wolves", id = WOLVES }, { title = "The Camp", id = CAMP } }
	questieDB({ [WOLVES] = 8, [CAMP] = 8 }, nil, {
		[WOLVES] = { objectives = { { { WOLF } }, nil, { { PELT } } }, finishedBy = { { GUARD } }, extraObjectives = opts.extra },
		[CAMP] = { objectives = { nil, { { CHEST } } }, finishedBy = { {} } },
	}, {
		Npc = { [WOLF] = { name = "Young Wolf", spawns = { [12] = { { 52, 50 } }, [13] = opts.far and { { 30, 40 } } or nil } },
			[BEAR] = { name = "Bear", spawns = { [12] = { { 50, 53 } } } },
			[GUARD] = { name = "Guard", spawns = { [12] = { { 48, 50 } } } } },
		Object = { [CHEST] = { name = "Supply Crate", spawns = { [12] = { { 57.22, 39.17 }, { 60, 50 } } } } },
		Item = { [PELT] = { name = "Wolf Pelt", npcDrops = { BEAR } } },
		zones = { base = "return { [12] = 1429, [13] = 1431 }", over = "return {}" },
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.restoreObjectives = C_QuestLog.GetQuestObjectives
	W.wolves = { text = "Young Wolf slain: 3/10", type = "monster", finished = false }
	W.pelts = { text = "Wolf Pelt: 2/8", type = "item", finished = false }
	C_QuestLog.GetQuestObjectives = function(id)
		if id == WOLVES then return { W.wolves, W.pelts } end
		if id == CAMP then return { { text = "Supply Crate: 0/1", type = "object", finished = false } } end
		return {}
	end
	if opts.before then opts.before() end
	party("Elya", "Nyra")
	login(db or {}, standardTeam(opts.leader or "Haplo"))
	if db and db.modules then reloadUI(1) end
	advance(1)
end

local function startGivers(rows, opts)
	opts = opts or {}
	start(opts.db, { before = function()
		W.quests = opts.log or {}
		giverDB(rows, opts)
	end })
end

-- the quest IDs with a giver pin on the minimap, in order
local function offered()
	local out = {}
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		local q = p.questPoint
		if q and q.kind == "available" then out[#out + 1] = q.questID end
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- the minimap redraw that runs every few frames while there are pins to place
local function tick()
	local u = HB.Test.QuestPinsUpdater()
	if u and u:IsShown() then u.scripts.OnUpdate(u, 1) end
end

local function finish()
	C_QuestLog.GetQuestObjectives = W.restoreObjectives
	GetMinimapShape = nil
	W.rotate, W.facing = nil, nil
end

-- a pin's picture: its atlas, or its texture file's name
local function picture(icon)
	return icon.atlas or (icon.texture and icon.texture:match("([^\\]+)$"))
end

local function shown()
	local out = {}
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		out[#out + 1] = { x = math.floor(p.point[4] + 0.5), y = math.floor(p.point[5] + 0.5), atlas = picture(p.icon), label = p.questPoint and p.questPoint.label, pin = p }
	end
	table.sort(out, function(a, b) return a.x == b.x and a.y < b.y or a.x < b.x end)
	return out
end

local function changed()
	fire("QUEST_LOG_UPDATE")
	advance(1)
end

test("givers of quests this toon can take show; level, race, class, seasonal events and unchecked gates leave others out", function()
	startGivers({
		{ id = 1, name = "Lost Pages", questLevel = 8, requiredLevel = 6 },
		{ id = 2, requiredLevel = 12 },                       -- too low a level
		{ id = 3, questLevel = 4 },                           -- grey: under 10 - 5
		{ id = 4, requiredRaces = 8 },                        -- another race
		{ id = 5, requiredRaces = 1 + 8, requiredClasses = 128 },   -- Human Mage: yes
		{ id = 6, requiredClasses = 1 },                      -- warriors only
		{ id = 7, requiredSkill = { 197, 50 } },              -- a profession: not checked here
		{ id = 8, specialFlags = 2 },                         -- QuestieDB's flag 2 alone: no event
		{ id = 9, requiredMaxLevel = 9 },                     -- too high a level now
		{ id = 10, requiredRanks = { 1, 2 } },                -- profession ranks: not checked
		{ id = 11, zoneOrSort = -22 },                        -- the game's Seasonal category, a quest of no known holiday
		{ id = 12, zoneOrSort = -364 },                       -- Darkmoon Faire
		{ id = 13, zoneOrSort = 12 },                         -- an area: a normal quest
		{ id = 14, zoneOrSort = -284 },                       -- the game's Special category: no event
		{ id = 171, zoneOrSort = -284 },                      -- Children's Week, filed under Special
		{ id = 6961, zoneOrSort = -22 },                      -- Winter Veil
	})
	eq(offered(), "1,5,8,13,14", "only what this toon can take; seasonal events off")
	local s = HB.Test.QuestPinsShown()
	local pin
	for _, p in ipairs(s) do if p.questPoint and p.questPoint.questID == 1 then pin = p end end
	eq(pin.icon.atlas, "QuestNormal", "the game's available-quest icon")
	GameTooltip.lines = {}
	pin.scripts.OnEnter(pin)
	eq(GameTooltip.lines[1], "Giver 1 | (Hold Shift)", "who gives it, and Questie's hint")
	eq(GameTooltip.lines[2], "[8] Lost Pages | (Available)", "the quest's level and name from QuestieDB, and its kind")
	finish()
end)

-- a calendar time on the 18th of December 2026
local function calendarAt(hour, day)
	return { year = 2026, month = 12, monthDay = day or 18, weekday = 6, hour = hour, minute = 0 }
end
local function holiday(title, from, to) return { title = title, calendarType = "HOLIDAY", startTime = from, endTime = to } end

test("a seasonal event's quests show while the game's calendar has it on, or a setting does", function()
	W.calendar = { now = calendarAt(12), events = {
		holiday("Feast of Winter Veil", calendarAt(10, 15), calendarAt(10, 31)),
		holiday("Love is in the Air", calendarAt(14), calendarAt(14, 20)),   -- starts later today
		holiday("Hallow's End", calendarAt(10, 1), calendarAt(13)),          -- ends later today
		holiday("Harvest Festival", { year = 2026, month = 12 }, calendarAt(10, 20)),   -- a start that cannot be read
	} }
	startGivers({
		{ id = 6961, zoneOrSort = -22 },   -- Winter Veil
		{ id = 8897, zoneOrSort = -22 },   -- Love is in the Air
		{ id = 99, zoneOrSort = -22 },     -- Seasonal, no known holiday
		{ id = 7905, zoneOrSort = 1537 },  -- Darkmoon Faire, filed under a city
		{ id = 171, zoneOrSort = -284 },   -- Children's Week
		{ id = 1657, zoneOrSort = -22 },   -- Hallow's End
		{ id = 8149, zoneOrSort = -22 },   -- Harvest Festival
	}, { db = { modules = { holidays = true } } })
	eq(W.calendarOpened, true, "the calendar is asked for its events")
	fire("CALENDAR_UPDATE_EVENT_LIST")
	advance(1)
	tick()
	eq(offered(), "1657,6961", "Winter Veil and Hallow's End run; the others wait, are not known or cannot be read")
	HB.SetOption("holidayChildren", "on")
	advance(1)
	tick()
	eq(offered(), "171,1657,6961", "Children's Week switched on by hand, with no quest event")
	W.calendar.now = calendarAt(14)
	local function hourly()
		for _, t in ipairs(W.tickers) do if t.every == 3600 then t.fn() end end
		advance(1)
		tick()
	end
	hourly()
	eq(offered(), "171,6961,8897", "the hourly look: Love is in the Air begun, Hallow's End over")
	W.calendar.shown = { month = 3, year = 2027 }   -- a player browsing the calendar months away
	W.calendar.now = calendarAt(14, 20)
	hourly()
	eq(offered(), "171,6961", "Love is in the Air ends on time though the calendar cannot be read")
	W.calendar.shown = nil
	W.calendar.events = {}
	HB.SetOption("holidayChildren", "auto")
	fire("CALENDAR_UPDATE_EVENT_LIST")
	advance(1)
	tick()
	eq(offered(), "", "the calendar lists no event any more")
	HB.SetOption("holidayWinterVeil", "on")
	advance(1)
	tick()
	eq(offered(), "6961", "Winter Veil switched on by hand")
	W.calendar = nil
	finish()
end)

test("quest chains: done prerequisites, exclusive quests and a quest that needs another started", function()
	W.questsDone = { [20] = true, [21] = true }
	startGivers({
		{ id = 1, preQuestGroup = { 20, 21 } },               -- both done: yes
		{ id = 2, preQuestGroup = { 20, 22 } },               -- one missing
		{ id = 3, preQuestSingle = { 22, 21 } },              -- one of them done: yes
		{ id = 4, preQuestSingle = { 22 } },
		{ id = 5, exclusiveTo = { 20 } },                     -- its rival is done
		{ id = 6, availableUntilCompleted = 21 },
		{ id = 7, nextQuestInChain = 20 },                    -- the next step is done
		{ id = 8, breadcrumbForQuestId = 21 },
		{ id = 9, availableStartingWith = 30 },               -- 1148's shape: needs 30 started
		{ id = 10, parentQuest = 30 },                        -- needs 30 in the log
		{ id = 11, disabledByQuest = 31 },
	})
	eq(offered(), "1,3,11", "before 30 is taken")
	W.quests = { { title = "Started", id = 30 }, { title = "Blocker", id = 31 } }
	fire("QUEST_ACCEPTED", 30)
	advance(1)
	tick()
	eq(offered(), "1,3,9,10", "30 and 31 in the log: 9 and 10 open, 11 closes")
	W.questsDone = nil
	finish()
end)

test("a quest the game cannot say is done keeps closed what it would close, and is not offered itself", function()
	W.questsUnknown = { [40] = true, [5] = true }
	startGivers({
		{ id = 1, availableUntilCompleted = 40 },
		{ id = 2, exclusiveTo = { 40 } },
		{ id = 3, preQuestGroup = { 40 } },
		{ id = 4 },
		{ id = 5 },
	})
	eq(offered(), "4", "only what does not hang on 40; 5 itself is not known")
	W.questsUnknown = nil
	finish()
end)

test("a quest in the log counts as started even when the game cannot say if it is complete", function()
	startGivers({ { id = 6 }, { id = 7, disabledByQuest = 6 } }, { log = { { title = "Quest 6", id = 6, completeUnknown = true } } })
	eq(offered(), "", "6 is not offered again and 7 stays closed")
	finish()
end)

test("a QuestieDB that loads late, or another one, gives the givers again", function()
	start(nil, { before = function() W.quests = {} LibQuestieDB = nil end })
	eq(offered(), "", "no QuestieDB at login")
	giverDB({ { id = 1 } })
	fire("QUEST_LOG_UPDATE")
	advance(1)
	tick()
	eq(offered(), "1", "it loaded: read on the next change")
	giverDB({ { id = 2 } })
	fire("QUEST_LOG_UPDATE")
	advance(1)
	tick()
	eq(offered(), "2", "another QuestieDB: read again")
	finish()
end)

test("a quest taken or turned in drops its giver; a level up adds what it opens", function()
	startGivers({ { id = 1 }, { id = 2 }, { id = 3, requiredLevel = 11 } })
	eq(offered(), "1,2", "level 10")
	W.quests = { { title = "Quest 1", id = 1 } }
	fire("QUEST_ACCEPTED", 1)
	advance(1)
	tick()
	eq(offered(), "2", "taken")
	fire("QUEST_TURNED_IN", 2)
	advance(1)
	tick()
	eq(offered(), "", "turned in, before the game flags it done")
	W.levels = { player = 11 }
	fire("PLAYER_LEVEL_UP", 11)
	advance(1)
	tick()
	eq(offered(), "3", "level 11")
	W.levels = nil
	finish()
end)

test("the givers switch off on their own; an older QuestieDB keeps the quest log's pins", function()
	startGivers({ { id = 1 } })
	eq(offered(), "1", "on")
	HB.SetOption("questPinGivers", false)
	tick()
	eq(offered(), "", "off")
	finish()
	startGivers({ { id = 1 } }, { contract = 2, log = { { title = "Wolves", id = WOLVES } } })
	eq(offered(), "", "no race table before contract 3: nothing offered")
	eq(HB.QuestDB.Status(), "ok", "the reader itself still works")
	eq(HB.QuestDB.Givers(1) ~= nil, true, "and answers for the quest log")
	finish()
end)

test("objectives show where their mobs, item drops and objects are, nearest the player", function()
	start()
	local s = shown()
	eq(#s, 2, "the wolf and the bear in range; the crate's corner and far spawn are not, on a round minimap")
	eq(s[1].x, 0, "the bear: straight south")
	eq(s[1].y, -18, "60 yards south is 18 px")
	eq(s[2].x, 18, "the wolf: 60 yards east")
	eq(s[1].atlas, "LootAll", "the bear drops the pelt: loot")
	eq(s[2].atlas, "UI-TargetingFrame-Skull", "the wolf: kill")
	finish()
end)

test("a square minimap shows the corner too; out of range stays hidden", function()
	start({ questPinFadeFar = false, questPinEdge = false })
	GetMinimapShape = function() return "SQUARE" end
	tick()
	local s = shown()
	eq(#s, 3, "the crate in the corner is added, its far spawn is not")
	eq(s[3].x, 65, "65 px east")
	eq(s[3].y, 65, "65 px north")
	finish()
end)

test("a rotated minimap turns the pins", function()
	start()
	W.rotate, W.facing = true, math.pi   -- up on the minimap is south
	tick()
	local s = shown()
	eq(s[1].x, -18, "the wolf, east, is on the left")
	eq(s[2].y, 18, "the bear, south, is up")
	finish()
end)

test("a finished objective's pins go; the others stay; nothing is read from QuestieDB", function()
	start()
	local reads = 0
	for _, kind in ipairs({ "Quest", "Npc", "Object", "Item" }) do
		local r = LibQuestieDB[kind]
		local get, exists = r.Get, r.Exists
		r.Get = function(...) reads = reads + 1 return get(...) end
		r.Exists = function(...) reads = reads + 1 return exists(...) end
	end
	W.pelts.finished = true
	changed()
	local s = shown()
	eq(#s, 1, "only the wolf")
	eq(s[1].x, 18, "the wolf")
	tick()
	eq(reads, 0, "no QuestieDB read on progress or while drawing")
	finish()
end)

test("a complete quest shows where it is turned in, not its objectives", function()
	start()
	W.quests[1].complete = true
	changed()
	local s = shown()
	eq(#s, 1, "the turn-in only")
	eq(s[1].x, -18, "the guard, 60 yards west")
	eq(s[1].atlas, "QuestTurnin", "turn-in icon")
	finish()
end)

test("each kind and the part have their own switch", function()
	start({ questPinObjectives = false })
	eq(#shown(), 0, "objectives off")
	W.quests[1].complete = true
	changed()
	eq(#shown(), 1, "turn-ins still on")
	finish()
	start({ modules = { questpins = false } })
	eq(#shown(), 0, "the part off")
	finish()
end)

test("another map, or no QuestieDB, shows nothing; a QuestieDB that comes later is read", function()
	start()
	W.map = { id = 1430, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	tick()
	eq(#shown(), 0, "another map")
	W.map.id = 1429
	tick()
	eq(#shown(), 2, "back on the map: drawn again")
	local lib = LibQuestieDB
	LibQuestieDB = nil
	changed()
	eq(#shown(), 0, "no QuestieDB")
	LibQuestieDB = lib
	changed()
	eq(#shown(), 2, "read once it is there")
	finish()
end)

test("hovering a pin names the quest and the objective; leaving hides only its own tooltip", function()
	start()
	local pin = shown()[2].pin
	pin.scripts.OnEnter(pin)
	GameTooltip:SetOwner(UIParent)
	GameTooltip:Show()
	pin.scripts.OnLeave(pin)
	eq(GameTooltip:IsShown(), true, "another frame's tooltip stays")
	pin.scripts.OnEnter(pin)
	pin.scripts.OnLeave(pin)
	eq(GameTooltip:IsShown(), false, "its own: hidden")
	pin.scripts.OnEnter(pin)
	eq(plain(GameTooltip.lines)[1], "Wolves | (Hold Shift)", "the quest")
	eq(plain(GameTooltip.lines)[#GameTooltip.lines], "Young Wolf slain: 3/10", "the objective")
	finish()
end)

test("a hidden objective's pin goes when the game's row it names is done", function()
	start(nil, { extra = { { { [12] = { { 50, 47 } } }, nil, "Light the signal", 2 } } })
	eq(#shown(), 3, "the wolf, the bear and the signal (60 yards north)")
	W.pelts.finished = true
	changed()
	local s = shown()
	eq(#s, 1, "the pelts row is done: the bear and the signal go")
	eq(s[1].x, 18, "the wolf stays")
	finish()
end)

test("a place QuestieDB failed to read is read again on the next change", function()
	start(nil, { before = function()
		local get = LibQuestieDB.Npc.Get
		LibQuestieDB.Npc.Get = function(id, key)
			if W.failWolf and id == WOLF and key == "spawns" then error("not loaded") end
			return get(id, key)
		end
		W.failWolf = true
	end })
	eq(#shown(), 1, "only the bear")
	W.failWolf = nil
	changed()
	eq(#shown(), 2, "the wolf too")
	finish()
end)

local function report(from, seq, body)
	addon(from, "U|5|" .. seq .. "|" .. GetServerTime() .. "|1|1|" .. body, "WHISPER")
	advance(1)
end

-- tooltip lines without colour codes
function plain(lines)
	local out = {}
	for i, l in ipairs(lines) do out[i] = (l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")) end
	return out
end

local function hover(x)
	for _, s in ipairs(shown()) do
		if s.x == x then
			GameTooltip.lines = {}
			s.pin.scripts.OnEnter(s.pin)
			return plain(GameTooltip.lines), s.pin
		end
	end
end

test("the leader's pin lists the toons that still need its objective", function()
	start()
	report("Elya", 1, "#33:0:5/10,2/8#")
	report("Nyra", 1, "#33:0:10/10,8/8#")
	local lines, pin = hover(18)
	eq(lines[#lines], "Elya 5/10", "Elya still needs wolves; Nyra is done")
	eq(pin.alpha, 1, "mine too: full")
	finish()
end)

test("an objective the leader finished stays dimmed while a toon still needs it", function()
	start()
	report("Elya", 1, "#33:0:5/10,2/8#")
	W.wolves.finished = true
	changed()
	local lines, pin = hover(18)
	eq(pin.alpha, 0.5, "dimmed")
	eq(lines[#lines], "Elya 5/10", "for Elya")
	report("Elya", 2, "#33:0:10/10,2/8#")
	eq(hover(18), nil, "gone once Elya is done")
	finish()
end)

test("a quest complete for the leader shows its turn-in and the objectives a toon still needs", function()
	start()
	W.quests[1].complete = true
	report("Elya", 1, "#33:0:3/10,8/8#")
	changed()
	local s = shown()
	eq(#s, 2, "the turn-in and the wolf")
	eq(hover(-18) ~= nil, true, "turn-in")
	local lines, pin = hover(18)
	eq(pin.alpha, 0.5, "the wolf, dimmed")
	eq(lines[#lines], "Elya 3/10", "for Elya")
	report("Elya", 2, "#33:1:10/10,8/8#")
	eq(#shown(), 1, "Elya complete: the turn-in only")
	finish()
end)

test("progress that cannot be known shows as ?; a toon without the quest or a report is not listed", function()
	start()
	W.wolves.finished = true
	changed()
	report("Elya", 1, "#33:0:0/0,2/8#")
	report("Nyra", 1, "p##")
	local lines = hover(18)
	eq(lines[#lines - 1], "Elya ?", "0/0 proves nothing")
	eq(lines[#lines], "Nyra ?", "a partial report without the quest")
	report("Nyra", 2, "##")
	lines = hover(18)
	eq(lines[#lines], "Elya ?", "a whole report without it: not listed")
	report("Elya", 2, "##33")
	eq(hover(18), nil, "turned in lately: done")
	finish()
end)

test("no team lines with the switch off, on a follower, or from QuestieDB", function()
	start({ questPinTeam = false })
	report("Elya", 1, "#33:0:5/10,2/8#")
	local lines = hover(18)
	eq(lines[#lines], "Young Wolf slain: 3/10", "switch off: no team lines")
	finish()
	start(nil, { leader = "Elya" })
	local l2 = hover(18)
	eq(l2[#l2], "Young Wolf slain: 3/10", "a follower: none")
	finish()
	start()
	local reads = 0
	for _, kind in ipairs({ "Quest", "Npc", "Object", "Item" }) do
		local r = LibQuestieDB[kind]
		local get, exists = r.Get, r.Exists
		r.Get = function(...) reads = reads + 1 return get(...) end
		r.Exists = function(...) reads = reads + 1 return exists(...) end
	end
	report("Elya", 1, "#33:0:5/10,2/8#")
	eq(reads, 0, "a team report reads nothing from QuestieDB")
	finish()
end)

test("a tooltip open on a pin follows a new report, and closes with the pin; names are class coloured", function()
	start()
	report("Elya", 1, "#33:0:5/10,2/8#")
	local _, pin = hover(18)
	assert(GameTooltip.lines[#GameTooltip.lines]:find("^%s*|c%x%x%x%x%x%x%x%xElya|r 5/10$"), GameTooltip.lines[#GameTooltip.lines])
	GameTooltip.shown = true
	report("Elya", 2, "#33:0:7/10,2/8#")
	eq(plain(GameTooltip.lines)[#GameTooltip.lines], "Elya 7/10", "redrawn while open")
	W.wolves.finished = true
	report("Elya", 3, "#33:0:10/10,2/8#")
	eq(GameTooltip:GetOwner() == pin and GameTooltip.shown, false, "closed: the pin is gone")
	finish()
end)

test("a tooltip on one of two objectives at the same spot closes when that one is done", function()
	start(nil, { before = function()
		local get = LibQuestieDB.Npc.Get
		LibQuestieDB.Npc.Get = function(id, key)
			if id == BEAR and key == "spawns" then return get(WOLF, key) end
			return get(id, key)
		end
	end })
	report("Elya", 1, "#33:0:5/10,2/8#")
	local wolf
	for _, s in ipairs(shown()) do
		if s.label == "Young Wolf slain: 3/10" then wolf = s.pin end
	end
	wolf.scripts.OnEnter(wolf)
	GameTooltip.shown = true
	report("Elya", 2, "#33:0:6/10,2/8#")
	eq(table.concat(plain(GameTooltip.lines), ";"), "Wolves | (Hold Shift);Young Wolf slain: 3/10;Elya 6/10;Wolf Pelt: 2/8;Elya 2/8",
		"the same objective: redrawn, with the pelts at the same spot, as Questie groups them")
	eq(plain(GameTooltip.lines)[1], "Wolves | (Hold Shift)", "still the wolves")
	W.wolves.finished = true
	report("Elya", 3, "#33:0:10/10,2/8#")
	eq(GameTooltip.shown, false, "the wolf objective is done: closed, not swapped for the pelts")
	finish()
end)

-- ---------------------------------------------------------------- quests to take, as Questie
local function looksOf(id)
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		if p.questPoint and p.questPoint.questID == id then return p.questPoint.look end
	end
end

test("quests to take by level: the game's grey, all lower ones, some levels under, a range; grey quests marked", function()
	startGivers({
		{ id = 1, questLevel = 10, requiredLevel = 8 },
		{ id = 2, questLevel = 4 },                       -- under the green range (10 - 5)
		{ id = 3, questLevel = 13, requiredLevel = 12 },  -- not yet
		{ id = 4, questLevel = 7 },                       -- required level 0: its own level
	})
	eq(offered(), "1,4", "default: the game's grey is the floor")
	HB.SetOption("questPinLowLevel", "all")
	eq(offered(), "1,2,4", "all lower ones too")
	eq(looksOf(2), "grey", "a grey quest has the grey mark")
	eq(looksOf(1), "available", "a normal one the normal mark")
	HB.SetOption("questPinLowLevel", "offset")
	eq(offered(), "1,2,4", "7 levels under mine by default: down to 3")
	HB.SetOption("questPinLevelOffset", "3")
	eq(offered(), "1,4", "3 under: down to 7")
	HB.SetOption("questPinLowLevel", "range")
	HB.SetOption("questPinMinLevel", "1")
	HB.SetOption("questPinMaxLevel", "15")
	eq(offered(), "1,2,3,4", "a range up to 15 shows the one not yet takeable")
	eq(looksOf(3), "grey", "in grey")
	HB.SetOption("questPinMinLevel", "5")
	HB.SetOption("questPinMaxLevel", "9")
	eq(offered(), "4", "5 to 9: a quest of level 10 is above it, one of 4 below")
	finish()
end)

test("quests to take by level: the game's green range from the client's trivial range, inclusive; the other choices do not use it", function()
	W.levels = { player = 30 }
	W.trivialRange = 8
	startGivers({
		{ id = 1, questLevel = 21 },   -- under 30 - 8
		{ id = 2, questLevel = 22 },   -- at the edge: still green
		{ id = 3, questLevel = 28 },
	})
	eq(offered(), "2,3", "the floor is 30 - 8, kept inclusive")
	eq(looksOf(2), "available", "the edge is not grey")
	HB.SetOption("questPinLowLevel", "all")
	eq(offered(), "1,2,3", "all lower ones")
	eq(looksOf(1), "grey", "under the range: grey")
	W.trivialRange = 1
	HB.SetOption("questPinLowLevel", "offset")
	HB.SetOption("questPinLevelOffset", "9")
	eq(offered(), "1,2,3", "9 under: down to 21, whatever the range")
	HB.SetOption("questPinLowLevel", "range")
	HB.SetOption("questPinMinLevel", "21")
	HB.SetOption("questPinMaxLevel", "22")
	eq(offered(), "1,2", "a set range")
	W.levels, W.trivialRange = nil, nil
	finish()
end)

-- ---------------------------------------------------------------- minimap edge and fade, as Questie
-- a giver at yards east and south of the player (map 3000 by 2000 yards; the minimap 140
-- pixels across shows 466.67 yards at zoom 0: 3.33 yards a pixel, radius 233 yards)
local function giverAt(east, south) return { [12] = { { 50 + east / 30, 50 + south / 20 } } } end
local function onlyPin()
	local s = HB.Test.QuestPinsShown()
	if #s ~= 1 then return #s end
	local p = s[1]
	return string.format("%.1f,%.1f a%.2f", p.point[4], p.point[5], p.alpha)
end

test("minimap edge: a pin beyond the minimap floats on its edge, fading from 200 yards to nothing at 300", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(250, 0) } } } })
	-- a 12-pixel pin: its centre half its diagonal (8.5) inside the 70-pixel circle
	eq(onlyPin(), "61.5,0.0 a0.50", "250 yards east: on the round edge, wholly inside, half faded")
	HB.SetOption("questPinEdge", false)
	tick()
	eq(onlyPin(), 0, "edge off: not shown")
	finish()
	startGivers({ { id = 1, givers = { { spawns = giverAt(310, 0) } } } })
	eq(onlyPin(), 0, "310 yards: faded to nothing, not drawn")
	HB.SetOption("questPinFadeFar", false)
	tick()
	eq(onlyPin(), "61.5,0.0 a1.00", "far fade off: on the edge, whole")
	finish()
end)

test("minimap edge: a pin on the round edge's diagonal stays wholly inside the circle", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(250, 250) } } } }, { db = { questPinFadeFar = false } })
	eq(onlyPin(), "43.5,-43.5 a1.00", "its centre 61.5 pixels out on the 45 degree line, its corner on the circle")
	finish()
end)

test("minimap edge: a square minimap's edge is its frame; the fade follows the real distance", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(250, -100) } } } })
	GetMinimapShape = function() return "SQUARE" end
	tick()
	-- 75,30 pixels out: onto the frame less half the 12-pixel pin, x 64; 269 yards away
	eq(onlyPin(), "64.0,25.6 a0.31", "on the square frame, wholly inside, faded for 269 yards")
	finish()
end)

test("minimap fade over the player: within 50 yards toward half at the player, with its switch", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(25, 0) } } } })
	eq(onlyPin(), "7.5,0.0 a0.75", "25 yards: three quarters")
	HB.SetOption("questPinFadeNear", false)
	tick()
	eq(onlyPin(), "7.5,0.0 a1.00", "switched off: whole")
	finish()
end)

test("minimap fade sliders: where the far fade starts, how near and how deep the fade over you goes", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(250, 0) } } } })
	HB.SetOption("questPinFadeFrom", 300)
	tick()
	eq(onlyPin(), "61.5,0.0 a1.00", "fading from 300 yards: whole at 250")
	HB.SetOption("questPinFadeFrom", 220)
	tick()
	eq(onlyPin(), "61.5,0.0 a0.70", "from 220: 30 yards into the fade")
	finish()
end)

test("minimap fade sliders: how near and how deep the fade over you goes; the far fade first where both reach", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(25, 0) } } } })
	HB.SetOption("questPinFadeNearLevel", 0.2)
	tick()
	eq(onlyPin(), "7.5,0.0 a0.60", "down to a fifth: 25 of 50 yards in")
	HB.SetOption("questPinFadeNearYards", 0)
	tick()
	eq(onlyPin(), "7.5,0.0 a1.00", "no distance: no fade over you")
	finish()
end)

test("minimap fade sliders: where both fades reach a pin, the far one counts, as Questie", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(150, 0) } } } })
	HB.SetOption("questPinFadeNearYards", 200)
	HB.SetOption("questPinFadeFrom", 100)
	tick()
	eq(onlyPin():sub(-5), "a0.50", "150 yards: 50 into the far fade (the near one would give 0.88)")
	finish()
end)

test("the fade sliders in the settings: a drag sets the setting at its step, a refresh only shows it", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(250, 0) } } } })
	HB.OpenOptions("questpins")
	local s = HB.Test.SettingControls.questPinFadeFrom[1]
	eq(s:GetValue(), 200, "shows the setting")
	s.scripts.OnValueChanged(s, 303, true)
	eq(HB.db.questPinFadeFrom, 300, "the player's drag, on the 10-yard step")
	tick()
	eq(onlyPin(), "61.5,0.0 a1.00", "the minimap follows")
	s.scripts.OnValueChanged(s, 150, false)
	eq(HB.db.questPinFadeFrom, 300, "a change not made by the player sets nothing")
	local level = HB.Test.SettingControls.questPinFadeNearLevel[1]
	level.scripts.OnValueChanged(level, 0.33, true)
	eq(HB.db.questPinFadeNearLevel, 0.3, "the level on its tenth")
	eq(HB.CheckOption("questPinFadeNearLevel", 0.25), 0.3, "half a step rounds up")
	eq(HB.CheckOption("questPinFadeNearYards", 500), 200, "clamped")
	eq(HB.CheckOption("questPinFadeNearYards", "x"), nil, "not a number")
	eq(HB.CheckOption("questPinFadeNearYards", 0 / 0), nil, "NaN")
	finish()
end)

test("pin sizes: quest and town pins on the minimap and the world map each have their own scale", function()
	startGivers({ { id = 1, givers = { { spawns = giverAt(25, 0) } } } })
	eq(HB.Test.QuestPinsShown()[1].width, 12, "the default minimap size")
	HB.SetOption("questPinMinimapScale", 1.5)
	tick()
	eq(HB.Test.QuestPinsShown()[1].width, 18, "half again")
	HB.SetOption("questPinMinimapTownScale", 0.5)
	tick()
	eq(HB.Test.QuestPinsShown()[1].width, 18, "the town scale leaves a quest pin")
	finish()
end)

test("minimap fade: an objective the leader finished is dimmed on top of the fade", function()
	start(nil, { before = function()
		local get = LibQuestieDB.Npc.Get
		LibQuestieDB.Npc.Get = function(id, key)
			if id == WOLF and key == "spawns" then return { [12] = { { 50 + 25 / 30, 50 } } } end
			return get(id, key)
		end
	end })
	report("Elya", 1, "#33:0:5/10,2/8#")
	W.wolves.finished = true
	changed()
	local wolf
	for _, p in ipairs(HB.Test.QuestPinsShown()) do if p.questPoint.look == "slay" then wolf = p end end
	eq(string.format("%.3f", wolf.alpha), "0.375", "half of the 25 yards' three quarters")
	finish()
end)

test("minimap edge: at the cap, pins on the map come before nearer ones on the edge (square corners)", function()
	local rows = {}
	for i = 1, 100 do rows[i] = { id = i, givers = { { spawns = giverAt(210, -210) } } } end
	rows[101] = { id = 101, givers = { { spawns = giverAt(235.7, 0) } } }
	startGivers(rows)
	GetMinimapShape = function() return "SQUARE" end
	tick()
	local edge = false
	for _, p in ipairs(HB.Test.QuestPinsShown()) do edge = edge or p.questPoint.questID == 101 end
	eq(#HB.Test.QuestPinsShown(), 100, "the cap")
	eq(edge, false, "the 100 in the corners, 297 yards off, before the one 236 yards off past the edge")
	finish()
end)

test("a giver pin's tooltip, as Questie: the givers near it by name, each with its quests by level and kind", function()
	local function at(x, y) return { [12] = { { x, y } } } end
	startGivers({
		{ id = 1, name = "Cats", questLevel = 7, givers = { { name = "Brother Paxton", spawns = at(50.5, 50) } } },
		{ id = 2, name = "Dogs", questLevel = 5, givers = { { name = "Brother Paxton", spawns = at(50.5, 50.1) } } },
		{ id = 3, name = "Rats", questLevel = 6, specialFlags = 1, givers = { { name = "Abbot", spawns = at(50.6, 50) } } },
		{ id = 4, name = "Far", questLevel = 6, givers = { { name = "Zed", spawns = at(52, 50) } } },
	})
	local function hoverQuest(id)
		for _, p in ipairs(HB.Test.QuestPinsShown()) do
			if p.questPoint.questID == id then
				p.scripts.OnEnter(p)
				return table.concat(GameTooltip.lines, ";")
			end
		end
	end
	eq(hoverQuest(1), "Abbot | (Hold Shift);[6] Rats | (Repeatable);Brother Paxton;[5] Dogs | (Available);[7] Cats | (Available)",
		"names sorted, quests by level; Zed, 1.5 hundredths away, is not near")
	W.zoom = 5
	tick()
	eq(table.concat(GameTooltip.lines, ";"), "Brother Paxton | (Hold Shift);[7] Cats | (Available)",
		"zoomed in under the same hover: redrawn with only what is under the pin")
	W.zoom = nil
	finish()
end)

test("quests to take by level: a scaling quest is the toon's level, or its required level when higher", function()
	startGivers({ { id = 1, questLevel = -1, requiredLevel = 12 }, { id = 2, questLevel = -1, requiredLevel = 3 } })
	eq(offered(), "2", "at level 10: the one needing 12 waits; the other is level 10")
	HB.SetOption("questPinLowLevel", "range")
	HB.SetOption("questPinMinLevel", "11")
	HB.SetOption("questPinMaxLevel", "15")
	eq(offered(), "1", "a range 11 to 15 shows the one of level 12")
	eq(looksOf(1), "grey", "grey: not yet takeable")
	local pin
	for _, p in ipairs(HB.Test.QuestPinsShown()) do if p.questPoint.questID == 1 then pin = p end end
	eq(pin.questPoint.label, "Level 12", "labelled with its level")
	finish()
end)

test("quests to take by level: a quest whose parent is in the log shows whatever its level", function()
	startGivers({ { id = 1, questLevel = 2, parentQuest = 50 }, { id = 2, questLevel = 2 } },
		{ log = { { title = "Parent", id = 50 } } })
	eq(offered(), "1", "the child of a logged quest; the other grey one not")
	finish()
end)

test("switches for repeatable, PvP, dungeon and raid quests leave out only a known kind, without working the list out again", function()
	W.questTags = { [3] = 41, [4] = 81, [5] = 62, [7] = "secret" }
	startGivers({ { id = 1 }, { id = 2, specialFlags = 1 }, { id = 3 }, { id = 4 }, { id = 5 }, { id = 6 }, { id = 7 } })
	eq(offered(), "1,2,3,4,5,6,7", "all on: all")
	eq(W.tagReads and W.tagReads[3], nil, "tags not read while every switch is on")
	local basics = 0
	local read = HB.QuestDB.Basics
	HB.QuestDB.Basics = function(...) basics = basics + 1 return read(...) end
	for _, case in ipairs({ { "questPinRepeatable", "1,3,4,5,6,7" }, { "questPinPvP", "1,2,4,5,6,7" },
		{ "questPinDungeon", "1,2,3,5,6,7" }, { "questPinRaid", "1,2,3,4,6,7" } }) do
		HB.SetOption(case[1], false)
		eq(offered(), case[2], case[1] .. " off")
		HB.SetOption(case[1], true)
		eq(offered(), "1,2,3,4,5,6,7", case[1] .. " on again")
	end
	eq(basics, 0, "the givers were not worked out again")
	HB.SetOption("questPinDungeon", false)
	local before = W.tagReads[4]
	W.questTags[6] = 81
	changed()
	eq(offered(), "1,2,3,5,7", "an untagged quest read again: now known as a dungeon quest; the secret one stays")
	eq(W.tagReads[4], before, "a known tag is not read again")
	HB.QuestDB.Basics = read
	finish()
end)

test("givers: only those friendly to this toon's faction; an item's dropper gives its quest; places thinned and capped", function()
	startGivers({
		{ id = 1, givers = { { friendly = "H" } } },                  -- Horde only: not for an Alliance toon
		{ id = 2, givers = { { friendly = "AH" } } },
		{ id = 3, givers = { {} } },                                  -- hostile to both / not known: kept
		{ id = 4, drop = true },
		{ id = 5, givers = { { spawns = { [12] = { { 50, 50 }, { 55, 50 } } } } } },    -- 7.5 apart: one
		{ id = 6, givers = { { spawns = { [12] = { { 50, 50 }, { 70, 50 } } } } } },    -- 30 apart: both
	})
	local places = {}
	for _, g in ipairs(HB.QuestTargets.Givers({ kind = "game" })) do places[g.questID] = g.places end
	eq(places[1], nil, "the Horde giver is left out")
	eq(#places[2], 1, "a giver friendly to both stays")
	eq(#places[3], 1, "one with no faction stays")
	eq(places[4][1].id, 9504, "the starting item's dropper")
	eq(#places[5], 1, "two spawns close together: one place")
	eq(#places[6], 2, "far enough apart: both")
	finish()
end)

test("givers: at most 30 places for one quest", function()
	local many = {}
	for k = 1, 35 do many[k] = { spawns = { [12] = { { 50, 50 } } } } end
	startGivers({ { id = 1, givers = many } })
	eq(#HB.QuestTargets.Givers({ kind = "game" })[1].places, 30, "capped")
	finish()
end)

-- ---------------------------------------------------------------- pictures
local function find(predicate)
	for _, p in ipairs(HB.Test.QuestPinsShown()) do if predicate(p.questPoint) then return p end end
end
local function blue(icon) return icon.desaturated == true and icon.vertex[1] == 0.45 and icon.vertex[3] == 1 end
local function plainColour(icon) return icon.desaturated == false and icon.vertex[1] == 1 and icon.vertex[2] == 1 end

test("pictures: a quest that can be done again has a blue giver; one that cannot, the normal one", function()
	startGivers({ { id = 1 }, { id = 2, specialFlags = 1 } })
	eq(offered(), "1,2", "both offered")
	local normal, again = find(function(q) return q.questID == 1 end), find(function(q) return q.questID == 2 end)
	eq(normal.icon.atlas, "QuestNormal", "normal")
	eq(plainColour(normal.icon), true, "in its own colours")
	eq(again.icon.atlas, "QuestNormal", "the same mark")
	eq(blue(again.icon), true, "blue: it can be done again")
	finish()
end)

test("pictures: a hidden objective shows QuestieDB's picture; a reused pin is repainted whole; a turn-in is blue only when known repeatable", function()
	start(nil, { extra = { { { [12] = { { 50, 47 } } }, 5, "Talk to the hermit", 1 } } })
	local talk = find(function(q) return q.look == "talk" end)
	assert(talk, "the hermit's pin")
	eq(talk.icon.texture, "Interface\\Cursor\\Speak", "QuestieDB's talk picture")
	eq(talk.icon.atlas, nil, "no atlas left on it")
	W.repeatable = { [WOLVES] = true }
	W.wolves.finished, W.pelts.finished = true, true
	W.quests[1].complete = true
	changed()
	local turnin = find(function(q) return q.kind == "turnin" end)
	eq(turnin.icon.atlas, "QuestTurnin", "the turn-in mark")
	eq(turnin.icon.texture, nil, "the pin's earlier texture is gone")
	eq(blue(turnin.icon), true, "blue: it can be done again")
	W.repeatable[WOLVES] = "secret"
	changed()
	turnin = find(function(q) return q.kind == "turnin" end)
	eq(plainColour(turnin.icon), true, "not known: the normal turn-in, colours put back")
	finish()
end)

-- ---------------------------------------------------------------- world map
local canvas = mapCanvas

local function providers(map) local n = 0 for _ in pairs(map.providers) do n = n + 1 end return n end
local function mapPins(map)
	local out = {}
	for _, p in ipairs(map.pins) do out[#out + 1] = picture(p.icon) .. "@" .. math.floor(p.x * 100 + 0.5) .. "," .. math.floor(p.y * 100 + 0.5) end
	table.sort(out)
	return table.concat(out, " ")
end

test("the world map: off by default; switched on, the pins of the shown map, and off again leaves the others' pins", function()
	start(nil, { before = function() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	eq(providers(map), 0, "off by default: no provider")
	local other = map:AcquirePin("SomeoneElsesPin")
	other.icon:SetAtlas("x")
	other:SetPosition(0.1, 0.1)
	HB.SetOption("questPinWorldMap", true)
	eq(providers(map), 1, "on: the provider")
	eq(mapPins(map), "Interact@57,39 Interact@60,50 LootAll@50,53 UI-TargetingFrame-Skull@52,50 x@10,10",
		"wolf, crate twice and the pelt's bear, beside another addon's pin")
	map:Refresh()
	eq(#map.pins, 5, "a redraw keeps one of each")
	HB.SetOption("questPinMapScale", 1.25)
	map:Refresh()
	for _, p in ipairs(map.pins) do
		if p.template ~= "SomeoneElsesPin" then eq(p.width, 14 * 1.25, "the world map scale on every redrawn pin") end
	end
	HB.SetOption("questPinMapScale", 1)
	map:Refresh()
	for _, p in ipairs(map.pins) do
		if p.template ~= "SomeoneElsesPin" then
			eq(p.levelType, "PIN_FRAME_LEVEL_AREA_POI", "above the zone's explored-area art and fog")
		end
	end
	HB.SetOption("questPinWorldMap", false)
	eq(providers(map), 0, "off: the provider went")
	eq(mapPins(map), "x@10,10", "only HaploBox's pins went")
	finish()
end)

test("the world map: another map has none; a finished objective and a complete quest change them; a pin names its quest", function()
	start({ questPinWorldMap = true }, { before = function() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	W.wolves.finished = true
	changed()
	eq(mapPins(map), "Interact@57,39 Interact@60,50 LootAll@50,53", "the wolves' pin went at once")
	map.mapID = 1430
	map:Refresh()
	eq(#map.pins, 0, "another map: none")
	map.mapID = 1429
	map:Refresh()
	W.pelts.finished = true
	W.quests[1].complete = true
	map.shown = false
	changed()
	eq(#map.pins, 3, "a closed map is not redrawn")
	map.shown = true
	map:Refresh()
	eq(mapPins(map), "Interact@57,39 Interact@60,50 QuestTurnin@48,50", "turn-in at the guard")
	local turnin
	for _, p in ipairs(map.pins) do if p.icon.atlas == "QuestTurnin" then turnin = p end end
	turnin.scripts.OnEnter(turnin)
	eq(GameTooltip.lines[1], "Guard | (Hold Shift)", "who takes it")
	eq(GameTooltip.lines[#GameTooltip.lines], "[?] Wolves | (Complete)", "the quest, complete")
	eq(GameTooltip:IsShown(), true, "shown on hover")
	turnin.scripts.OnLeave(turnin)
	eq(GameTooltip:IsShown(), false, "hidden on leave")
	finish()
end)

test("the world map on the leader: a pin the leader finished stays dimmed and lists the toons that still need it", function()
	start({ questPinWorldMap = true }, { before = function() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	report("Elya", 1, "#33:0:5/10,2/8#")
	W.wolves.finished = true
	changed()
	local wolf
	for _, p in ipairs(map.pins) do if math.floor(p.x * 100 + 0.5) == 52 then wolf = p end end
	assert(wolf, "the wolves' pin stays: Elya needs it")
	eq(wolf.alpha, 0.5, "dimmed")
	eq(wolf.icon.vertex[1] == 1 and wolf.icon.desaturated == false, true, "dimmed by its alpha, in its own colours")
	wolf.scripts.OnEnter(wolf)
	local lines = plain(GameTooltip.lines)
	eq(lines[#lines], "Elya 5/10", "Elya still needs the wolves")
	finish()
end)

test("the world map in combat: no pin is made until combat ends, then the shown map is drawn", function()
	start({ questPinWorldMap = true }, { before = function() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	eq(#map.pins, 4, "out of combat: drawn")
	W.combat = true
	map.mapID = 1430
	map:Refresh()
	map.mapID = 1429
	map:Refresh()
	changed()
	eq(#map.pins, 0, "in combat: the old pins go, no new one")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(#map.pins, 4, "drawn when combat ends")
	finish()
end)

-- Maps around the quests' zone 1429 (all points there: wolf 52,50, bear 50,53, crate
-- 57.22,39.17 and 60,50): a neighbour 1430 on the same continent, whose world transform
-- is turned (both cross terms) against 1429's; 1431 on another continent; the continent
-- 1415 and the world map 947 above 1429 through the game's rectangles.
local function aroundMaps()
	W.mapInfo = { [1429] = { parentMapID = 1415, mapType = 3 }, [1430] = { parentMapID = 1415, mapType = 3 },
		[1431] = { parentMapID = 1414, mapType = 3 }, [1415] = { parentMapID = 947, mapType = 2 },
		[1414] = { parentMapID = 947, mapType = 2 }, [947] = { parentMapID = 0, mapType = 1 } }
	-- 1429: world = (1000, 2000) + x * (0, -3000) + y * (-2000, 0), as the game's axes
	-- 1430: world = (o) + x * (1200, -1600) + y * (-1600, -1200): a 2000-wide map turned, so
	-- that 1429's point (0.55, 0.5) is 1430's (0, 0); its corners lie outside 1430
	local ox, oy = 1000 + 0.5 * -2000, 2000 + 0.55 * -3000
	W.worldOf = { [1429] = { 0, 1000, 2000, 0, -3000, -2000, 0 }, [1430] = { 0, ox, oy, 1200, -1600, -1600, -1200 },
		[1431] = { 1, 1000, 2000, 0, -3000, -2000, 0 } }
	W.mapRects = { ["1429>1415"] = { 0.4, 0.6, 0.2, 0.4 }, ["1429>947"] = { 0.1, 0.2, 0.5, 0.6 },
		["1431>947"] = { 0.7, 0.8, 0.1, 0.2 } }
end

test("the world map: a zone's pins also on the maps beside and above it, smaller on wide ones, with their own switch", function()
	start({ questPinWorldMap = true }, { far = true, before = function() aroundMaps() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	eq(#map.pins, 4, "the zone's own map")
	for _, p in ipairs(map.pins) do eq(p.width, 14, "full size") end
	map.mapID = 1430
	map:Refresh()
	-- 1429's (x, y) in 1430: d = world - o; turned back by 1430's transform
	local function on1430(x, y)
		local dx, dy = (x - 0.55) * 0 + (y - 0.5) * -2000, (x - 0.55) * -3000 + (y - 0.5) * 0
		local det = 1200 * -1200 - -1600 * -1600
		return (dx * -1200 - dy * -1600) / det, (dy * 1200 - dx * -1600) / det
	end
	local cx, cy = on1430(0.6, 0.5)
	assert(cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1, "the crate at 60,50 lies inside 1430")
	eq(mapPins(map), "Interact@" .. math.floor(cx * 100 + 0.5) .. "," .. math.floor(cy * 100 + 0.5),
		"the neighbour shows only the point that lies on it, though no corner of 1429 does")
	map.mapID = 1431
	map:Refresh()
	eq(mapPins(map), "UI-TargetingFrame-Skull@30,40", "a map on another continent: only its own wolf")
	map.mapID = 1415
	map:Refresh()
	eq(mapPins(map), "Interact@51,28 Interact@52,30 LootAll@50,31 UI-TargetingFrame-Skull@50,30",
		"the continent: through the rectangle")
	for _, p in ipairs(map.pins) do eq(p.width, 14 * 0.9, "smaller on the continent") end
	map.mapID = 947
	map:Refresh()
	eq(#map.pins, 5, "the world map: both continents' zones, each through its own rectangle")
	assert(mapPins(map):find("UI-TargetingFrame-Skull@73,14", 1, true), "the wolf on the other continent")
	for _, p in ipairs(map.pins) do eq(p.width, 14 * 0.85, "smaller still") end
	HB.SetOption("questPinWideMaps", false)
	map:Refresh()
	eq(#map.pins, 0, "switched off: none on the wide maps")
	map.mapID = 1429
	map:Refresh()
	eq(#map.pins, 4, "the zone's own map keeps them")
	finish()
end)

-- ---------------------------------------------------------------- the world map button
local function mapWithButtons(n, secret)
	local map = canvas()
	map.container = CreateFrame("Frame")
	map.container.HasAnySecretAspect = function() return secret == true end
	map.HasAnySecretAspect = function() return false end
	function map:GetCanvasContainer() return self.container end
	if n >= 1 then map.WorldMapTrackingOptionsButton = CreateFrame("Button") end
	if n >= 2 then map.WorldMapTrackingPinButton = CreateFrame("Button") end
	return map
end

-- the menu as rows: "Town services > Innkeeper" for a submenu's; on: its tick shown;
-- set and click: a click on the row. The submenus share one frame, so a submenu's row
-- is looked up again, with its submenu opened, each time it is used.
local function openMenu(button)
	button.HasAnySecretAspect = function() return false end   -- as every game frame
	button.scripts.OnClick(button, "RightButton")
	local menu = HB.UI.OpenMenu()
	local rows, byText = {}, {}
	local function add(m, prefix, parent)
		for _, r in ipairs(m.rows) do
			if r:IsShown() and r.item.text then
				local text = r.item.text
				local function row()
					if not parent then return r end
					parent.scripts.OnEnter(parent)
					for _, s in ipairs(menu.sub.rows) do
						if s:IsShown() and s.item.text == text then return s end
					end
				end
				local e = { text = prefix .. text, row = r, on = function() return row().box.tick:IsShown() end,
					set = function() local x = row() x.scripts.OnClick(x) end }
				e.click = e.set
				rows[#rows + 1] = e
				byText[e.text] = e
				if r.item.submenu then
					r.scripts.OnEnter(r)
					add(menu.sub, prefix .. text .. " > ", r)
				end
			end
		end
	end
	add(menu, "")
	return rows, byText, menu
end

-- hides f as the game does: its OnHide script and hooks run
local function hideFrame(f)
	f:Hide()
	if f.scripts and f.scripts.OnHide then f.scripts.OnHide(f) end
	for _, fn in ipairs(f.hooks and f.hooks.OnHide or {}) do fn(f) end
end

test("the world map button: under the game's top-right buttons; left click, the world map pins on and off", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(2) end })
	local b = HB.Test.QuestPinsButton()
	eq(b ~= nil and b:IsShown(), true, "made and shown")
	eq(b.point[5], -69, "under the game's two buttons")
	eq(HB.db.questPinWorldMap, false, "the pins are off")
	b.scripts.OnClick(b, "LeftButton")
	eq(HB.db.questPinWorldMap, true, "left click: on")
	eq(providers(WorldMapFrame), 1, "and on the map")
	HB.SetOption("questPinMapButton", false)
	eq(b:IsShown(), false, "its switch hides it")
	finish()
end)

test("the world map button: with no game buttons, at the top", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(0) end })
	eq(HB.Test.QuestPinsButton().point[5], -5, "at the top")
	finish()
end)

test("the world map button's menu: Questie's quick switches, town services in a submenu, the minimap master switch", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(1) end })
	local b = HB.Test.QuestPinsButton()
	local rows, menu = openMenu(b)
	local names = {}
	for _, r in ipairs(rows) do if not r.text:find(" > ", 1, true) then names[#names + 1] = r.text end end
	eq(table.concat(names, ","), "World map pins (off),Minimap pins (on),Objectives,Turn-ins,Quests to take,Low-level quests,Repeatable quests,Town services,Profession trainers,Settings", "the rows")
	eq(menu["Objectives"].on(), true, "ticked as the setting")
	menu["Objectives"].set()
	eq(HB.db.questPinObjectives, false, "unticked: off")
	eq(menu["Low-level quests"].on(), false, "the game's grey")
	menu["Low-level quests"].set()
	eq(HB.db.questPinLowLevel, "all", "ticked: all lower ones")
	menu["Low-level quests"].set()
	eq(HB.db.questPinLowLevel, "game", "unticked: the game's grey")
	eq(menu["Town services > Banker"].on(), false, "a town kind")
	menu["Town services > Banker"].set()
	eq(HB.db.questPinBanker, true, "switched on from the submenu")
	menu["Town services > Riding trainer"].set()
	eq(HB.db.questPinRidingTrainer, true, "every town kind is in it, riding trainers too")
	eq(menu["Town services > Alchemy"], nil, "no profession under the town services")
	menu["Profession trainers > First Aid"].set()
	eq(HB.db.questPinTrainerFirstAid, true, "each profession in its own submenu")
	HB.SetOption("questPinObjectives", true)
	eq(#shown() > 0, true, "pins on the minimap")
	menu["Minimap pins (on)"].set()
	tick()
	eq(#shown(), 0, "the minimap master switch off: none")
	menu["Minimap pins (on)"].set()
	tick()
	eq(#shown() > 0, true, "on again")
	menu["Settings"].click()
	eq(HB.Test.SettingsWindow():IsShown(), true, "the settings window opens")
	eq(HB.Test.SettingsPage(), "questpins", "at the quest pins' own page")
	finish()
end)

test("the world map button and its menu are HaploBox's: a kit button, the menu left of it, the submenu further left", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(2) end })
	local b = HB.Test.QuestPinsButton()
	eq(b.hbBorder ~= nil, true, "the kit's one-pixel edge")
	b.scripts.OnEnter(b)
	for _, fn in ipairs(b.hooks and b.hooks.OnEnter or {}) do fn(b) end
	eq(b.hover, true, "the hover paint")
	eq(GameTooltip:GetOwner(), b, "and its tooltip")
	local _, rows, menu = openMenu(b)
	eq(menu:GetName(), "HaploBoxMenu", "HaploBox's menu")
	eq(menu.point[1] .. ">" .. menu.point[3], "TOPRIGHT>TOPLEFT", "left of the button")
	eq(menu.point[2], b)
	rows["Town services"].row.scripts.OnEnter(rows["Town services"].row)
	eq(menu.sub.point[1] .. ">" .. menu.sub.point[3], "TOPRIGHT>TOPLEFT", "the submenu opens to the left")
	eq(menu.sub.point[2], rows["Town services"].row)
	eq(menu.rows[1].item.title, "Quest pins", "a title row")
	eq(menu.rows[1]:IsEnabled(), false, "that takes no click")
	finish()
end)

test("the world map button's menu closes with the map, with the button's switch, and not for another owner", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(2) end })
	local b = HB.Test.QuestPinsButton()
	local _, _, menu = openMenu(b)
	eq(menu.sub:IsShown(), true, "the submenu is open")
	hideFrame(b)   -- the map closes: its child button hides
	eq(HB.UI.OpenMenu(), nil, "the menu closes")
	eq(menu.sub:IsShown(), false, "and its submenu")
	b:Show()
	openMenu(b)
	HB.SetOption("questPinMapButton", false)
	hideFrame(b)
	eq(HB.UI.OpenMenu(), nil, "the switch off closes it")
	HB.SetOption("questPinMapButton", true)
	b:Show()
	openMenu(b)
	local other = HB.UI.Button(UIParent, "x")
	HB.UI.ShowMenu(other, { { text = "a", pick = function() end } })
	hideFrame(b)
	eq(HB.UI.OpenMenu() ~= nil and HB.UI.OpenMenu().owner, other, "another owner's menu stays")
	HB.UI.CloseMenus()
	finish()
end)

test("the world map button: an anchor turned unsafe leaves its edge and opens no menu; safe again, both work", function()
	start(nil, { before = function() W.screenH = 1440 WorldMapFrame = mapWithButtons(2) end })
	local map, b = WorldMapFrame, HB.Test.QuestPinsButton()
	b.HasAnySecretAspect = function() return false end   -- as every game frame
	local before = b.hbBorder.top.height
	map.container.HasAnySecretAspect = function() return true end
	W.screenH = 720
	fire("DISPLAY_SIZE_CHANGED")
	eq(b.hbBorder.top.height, before, "the edge is not sized again")
	b.scripts.OnClick(b, "RightButton")
	eq(HB.UI.OpenMenu(), nil, "no menu on an unsafe map")
	map.container.HasAnySecretAspect = function() return false end
	fire("UI_SCALE_CHANGED")
	eq(b.hbBorder.top.height ~= before, true, "safe again: sized")
	b.scripts.OnClick(b, "RightButton")
	eq(HB.UI.OpenMenu() and HB.UI.OpenMenu().owner, b, "and the menu opens")
	HB.UI.CloseMenus()
	W.screenH = nil
	finish()
end)

test("the world map button: none on a map a frame of ours may not anchor to, the pins left off; made after combat", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(2, true) end })
	eq(HB.Test.QuestPinsButton(), nil, "no button")
	eq(providers(WorldMapFrame), 0, "the pins stay off")
	finish()
end)

test("the world map button: switched off at login, none is made until it is switched on", function()
	start({ questPinMapButton = false }, { before = function() WorldMapFrame = mapWithButtons(2) end })
	eq(HB.Test.QuestPinsButton(), nil, "none")
	HB.SetOption("questPinMapButton", true)
	eq(HB.Test.QuestPinsButton():IsShown(), true, "made when switched on")
	finish()
end)

test("the world map button: an anchor that turns unsafe hides it, one that turns safe shows it after combat; the pins stay as they were", function()
	start(nil, { before = function() WorldMapFrame = mapWithButtons(2, true) end })
	local map = WorldMapFrame
	eq(HB.Test.QuestPinsButton(), nil, "unsafe at load: none")
	map.container.HasAnySecretAspect = function() return false end
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	local b = HB.Test.QuestPinsButton()
	eq(b ~= nil and b:IsShown(), true, "safe at the next end of combat: made")
	map.container.HasAnySecretAspect = function() return true end
	HB.SetOption("questPinBanker", true)
	eq(b:IsShown(), false, "unsafe at the next placing: hidden")
	eq(providers(map), 0, "the pins stay off")
	map.container.HasAnySecretAspect = function() return false end
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(b:IsShown(), true, "safe again: shown")
	eq(providers(map), 0, "still no pins on the map")
	finish()
end)

test("the world map button: a map loaded in combat gets its button once combat ends", function()
	start(nil, { before = function() W.combat = true WorldMapFrame = mapWithButtons(2) end })
	eq(HB.Test.QuestPinsButton(), nil, "none in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(HB.Test.QuestPinsButton() ~= nil and HB.Test.QuestPinsButton():IsShown(), true, "made after combat")
	finish()
end)

test("a world map pin's tooltip: near on a continent map, not on the zone's", function()
	start({ questPinWorldMap = true }, { before = function() aroundMaps() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	local function hoverWolf()
		for _, p in ipairs(map.pins) do
			if p.questPoint.look == "slay" then
				p.scripts.OnEnter(p)
				return table.concat(GameTooltip.lines, ";")
			end
		end
	end
	eq((hoverWolf():gsub("^[^;]*;", "")), "  Young Wolf slain: 3/10", "the zone map: the bear's pelts, 3 hundredths away, are not near")
	map.mapID = 1415
	map:Refresh()
	eq((hoverWolf():gsub("^[^;]*;", "")), "  Young Wolf slain: 3/10;  Wolf Pelt: 2/8", "the continent: within 4 hundredths")
	finish()
end)

test("a world map pin's tooltip closes when its pins are redrawn or the map pins switched off; another tooltip stays", function()
	start({ questPinWorldMap = true }, { before = function() WorldMapFrame = canvas() end })
	local map = WorldMapFrame
	local function hoverLook(look)
		for _, p in ipairs(map.pins) do
			if p.questPoint.look == look then p.scripts.OnEnter(p) return p end
		end
	end
	hoverLook("slay")
	eq(GameTooltip:IsShown(), true, "shown")
	W.wolves.finished = true
	changed()
	eq(GameTooltip:IsShown(), false, "redrawn with other points: closed")
	hoverLook("object")
	eq(GameTooltip:IsShown(), true, "shown again")
	HB.SetOption("questPinWorldMap", false)
	eq(GameTooltip:IsShown(), false, "the pins switched off: closed")
	HB.SetOption("questPinWorldMap", true)
	GameTooltip:SetOwner(UIParent)
	GameTooltip:Show()
	map:Refresh()
	eq(GameTooltip:IsShown() and GameTooltip:GetOwner() == UIParent, true, "another frame's tooltip stays")
	local pin = hoverLook("object")
	GameTooltip:SetOwner(UIParent)
	GameTooltip:Show()
	pin.scripts.OnLeave(pin)
	eq(GameTooltip:IsShown(), true, "a late leave of a world pin leaves another frame's tooltip")
	finish()
end)

test("the world map: under the cap, quest points from other maps come before the shown map's town services", function()
	start({ questPinWorldMap = true }, { before = function()
		aroundMaps()
		WorldMapFrame = canvas(1430)
		-- 1500 innkeepers on 1430 (area 14)
		local base, support = LibQuestieDB.Npc, LibQuestieDB.Support
		local inns = {}
		for i = 1, 1500 do inns[90000 + i] = { name = "Inn", npcFlags = 128, spawns = { [14] = { { 10 + i % 50, 10 + math.floor(i / 50) } } } } end
		LibQuestieDB.Npc = {
			Exists = function(id) return inns[id] ~= nil or base.Exists(id) end,
			Get = function(id, key) if inns[id] then return inns[id][key] end return base.Get(id, key) end,
			GetAllIds = function()
				local ids = {}
				for id in pairs(inns) do ids[#ids + 1] = id end
				table.sort(ids)
				return ids
			end,
		}
		LibQuestieDB.Enum = { npcFlags = { INNKEEPER = 128 } }
		LibQuestieDB.Support = { Get = function(name)
			local s = support.Get(name)
			if name == "ZoneDB" then s.private.areaIdToUiMapId = "return { [12] = 1429, [13] = 1431, [14] = 1430 }" end
			return s
		end }
	end })
	local map = WorldMapFrame
	map:Refresh()
	eq(#map.pins, 1500, "the cap")
	local crate = false
	for _, p in ipairs(map.pins) do crate = crate or p.questPoint.look == "object" end
	eq(crate, true, "the crate from 1429 is drawn; an innkeeper is left out instead")
	HB.SetOption("questPinMapTownScale", 0.75)
	map:Refresh()
	local sizes = {}
	for _, p in ipairs(map.pins) do sizes[p.questPoint.kind] = p.width end
	eq(sizes.town .. " " .. sizes.objective, (14 * 0.75) .. " 14", "the town scale on town pins only")
	finish()
end)

test("the world map: a map whose world samples have no extent places nothing on its neighbours", function()
	start({ questPinWorldMap = true }, { before = function()
		aroundMaps()
		W.worldOf[1429] = { 0, 100, 100, 0, 0, 0, 0 }
		W.worldOf[1430] = { 0, 0, 0, 200, 0, 0, 200 }
		WorldMapFrame = canvas()
	end })
	local map = WorldMapFrame
	eq(#map.pins, 4, "its own map still shows them")
	map.mapID = 1430
	map:Refresh()
	eq(#map.pins, 0, "none on the neighbour")
	finish()
end)

test("the world map: with no map data the zone's own map still shows its pins", function()
	start({ questPinWorldMap = true }, { before = function() W.mapInfo = { [1429] = true } WorldMapFrame = canvas() end })
	eq(#WorldMapFrame.pins, 4, "no parent, no type, no world position: still drawn")
	finish()
end)

test("objective places as Questie: close spawns of one objective show once, the one nearer its map's centre; each map on its own", function()
	start({ questPinWorldMap = true }, { before = function()
		WorldMapFrame = canvas()
		-- the wolf also at 51,50 (1.5 from 52,50) and 54,50, and on another map at the same spots
		local npc = LibQuestieDB.Npc.Get(WOLF, "spawns")
		npc[12] = { { 52, 50 }, { 51, 50 }, { 54, 50 } }
		npc[13] = { { 52, 50 }, { 51, 50 } }
	end })
	local map = WorldMapFrame
	local wolves = {}
	for _, p in ipairs(map.pins) do if p.questPoint.look == "slay" then wolves[#wolves + 1] = math.floor(p.x * 100 + 0.5) end end
	table.sort(wolves)
	eq(table.concat(wolves, ","), "51,54", "51 is nearer the centre than 52, which is 1.5 from it; 54 is 3 away")
	map.mapID = 1431
	map:Refresh()
	eq(#map.pins, 1, "the other map thins its own two to one")
	finish()
end)

test("the world map loads after the part: the provider is added once it is there", function()
	start({ questPinWorldMap = true }, { before = function() WorldMapFrame = nil end })
	WorldMapFrame = canvas()
	fire("ADDON_LOADED", "Blizzard_WorldMap")
	fire("ADDON_LOADED", "Blizzard_WorldMap")
	eq(providers(WorldMapFrame), 1, "added once")
	eq(#WorldMapFrame.pins, 4, "drawn")
	finish()
end)

-- ---------------------------------------------------------------- Shift details
test("Shift details: objective text, reputation, the next quests in the chain and breadcrumbs this toon may take", function()
	C_Reputation = C_Reputation or {}
	local savedFaction = C_Reputation.GetFactionDataByID
	C_Reputation.GetFactionDataByID = function(id) if id == 72 then return { name = "Stormwind" } end end
	startGivers({
		{ id = 1, name = "Lost Pages", questLevel = 8, nextQuestInChain = 2, breadcrumbs = { 5, 6 },
			objectivesText = { "Find the pages in the tower." }, reputationReward = { 17, true, { 72, 250 }, { "x", 5 }, { 999, -25 } } },
		{ id = 2, name = "More Pages", questLevel = 9, requiredLevel = 99, nextQuestInChain = 3 },
		{ id = 3, name = "Orc Pages", questLevel = 10, requiredLevel = 99, requiredRaces = 2, nextQuestInChain = 4 },
		{ id = 4, name = "Never", questLevel = 11, requiredLevel = 99 },
		{ id = 5, name = "Go See", questLevel = 7, requiredLevel = 99 },
		{ id = 6, name = "Orc Crumb", questLevel = 7, requiredRaces = 2, requiredLevel = 99 },
	})
	local pin
	for _, p in ipairs(HB.Test.QuestPinsShown()) do if p.questPoint.questID == 1 then pin = p end end
	W.shift = true
	pin.scripts.OnEnter(pin)
	local lines = plain(GameTooltip.lines)
	eq(GameTooltip.text .. ";" .. table.concat(lines, ";"), "Giver 1;[8] Lost Pages | (Available);Find the pages in the tower.;+250 Stormwind;-25 faction 999;"
		.. "Next in chain:;[9] More Pages;Breadcrumbs:;[7] Go See",
		"malformed reward rows skipped; the chain stops at the quest another race takes (and never reaches the one after); only my race's breadcrumb")
	W.shift = nil
	C_Reputation.GetFactionDataByID = savedFaction
	finish()
end)

test("Shift details: a chain that loops ends; a dungeon quest names its instance, another quest does not", function()
	local savedTag, savedArea = C_QuestLog.GetQuestTagInfo, C_Map.GetAreaInfo
	C_QuestLog.GetQuestTagInfo = function(id) if id == 1 then return { tagID = 81 } end end
	C_Map.GetAreaInfo = function(id) if id == 1581 then return "The Deadmines" end end
	startGivers({
		{ id = 1, name = "Deep", questLevel = 10, zoneOrSort = 1581, nextQuestInChain = 2 },
		{ id = 2, name = "Back", questLevel = 18, requiredLevel = 99, nextQuestInChain = 1 },
		{ id = 3, name = "Plain", questLevel = 9, zoneOrSort = 12, givers = { { name = "Far", spawns = { [12] = { { 50, 55 } } } } } },
	})
	local function details(id)
		for _, p in ipairs(HB.Test.QuestPinsShown()) do
			if p.questPoint.questID == id then
				W.shift = true
				p.scripts.OnEnter(p)
				W.shift = nil
				local out = {}
				for _, l in ipairs(plain(GameTooltip.lines)) do
					if not (l:find("^%[") or l == "Giver 1" or l == "Far") then out[#out + 1] = l end
				end
				return table.concat(out, ";")
			end
		end
	end
	eq(details(1):match("Instance: [^;]+"), "Instance: The Deadmines", "the dungeon quest's instance")
	assert(details(1):find("Next in chain:", 1, true), "its chain")
	eq(details(3), "", "a quest the game does not tag: no instance line")
	C_QuestLog.GetQuestTagInfo, C_Map.GetAreaInfo = savedTag, savedArea
	finish()
end)

-- the game's reward answers for quests in the log (W.rewards[id] = { xp, money })
local function rewardsStub()
	local saved = { GetQuestLogRewardXP, GetQuestLogRewardMoney, GetMoneyString, GameRulesUtil }
	GetQuestLogRewardXP = function(id) return (W.rewards and W.rewards[id] or {})[1] or 0, 0 end
	GetQuestLogRewardMoney = function(id) return (W.rewards and W.rewards[id] or {})[2] or 0 end
	GetMoneyString = function(m) return math.floor(m / 100) .. "s " .. (m % 100) .. "c" end
	GameRulesUtil = { IsPlayerAtEffectiveMaxLevel = function() return W.atCap == true end }
	return function()
		GetQuestLogRewardXP, GetQuestLogRewardMoney, GetMoneyString, GameRulesUtil = unpack(saved)
		W.rewards, W.atCap = nil, nil
	end
end

test("Shift on an objective pin: the game's experience and money for the quest; let go, they go", function()
	local restore = rewardsStub()
	start()
	W.rewards = { [WOLVES] = { 450, 120 } }
	local pin = shown()[2].pin
	pin.scripts.OnEnter(pin)
	local lines = plain(GameTooltip.lines)
	eq(lines[1], "Wolves | (Hold Shift)", "the hint on an objective-only tooltip")
	eq(table.concat(lines, ";"):find("xp", 1, true), nil, "no rewards without Shift")
	W.shift = true
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	lines = plain(GameTooltip.lines)
	eq(GameTooltip.text, "Wolves", "the quest")
	eq(lines[1], "450 xp, 1s 20c", "experience and money under the quest")
	W.atCap = true
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	eq(plain(GameTooltip.lines)[1], "1s 20c", "at the level cap: money only")
	W.rewards[WOLVES] = { 0, 0 }
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	eq(plain(GameTooltip.lines)[1], "Young Wolf slain: 3/10", "nothing to reward: no line")
	W.shift = nil
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
	eq(plain(GameTooltip.lines)[1], "Wolves | (Hold Shift)", "let go: the hint again")
	restore()
	finish()
end)

test("Shift on a turn-in shows the quest's rewards", function()
	local restore = rewardsStub()
	start()
	W.quests[1].complete = true
	changed()
	W.rewards = { [WOLVES] = { 450, 120 } }
	W.shift = true
	local turnin = find(function(q) return q.kind == "turnin" end)
	turnin.scripts.OnEnter(turnin)
	assert(table.concat(plain(GameTooltip.lines), ";"):find("[?] Wolves | (Complete);450 xp, 1s 20c", 1, true),
		table.concat(plain(GameTooltip.lines), ";"))
	W.shift = nil
	restore()
	finish()
end)

test("Shift on a giver of a quest not in the log shows no rewards", function()
	local restore = rewardsStub()
	startGivers({ { id = 1, name = "Lost Pages", questLevel = 8 } })
	W.rewards = { [1] = { 300, 50 } }
	W.shift = true
	local giver = find(function(q) return q.kind == "available" end)
	giver.scripts.OnEnter(giver)
	eq(table.concat(plain(GameTooltip.lines), ";"):find("xp", 1, true), nil, "not in the log: the game does not answer")
	W.shift = nil
	restore()
	finish()
end)

test("a quest the game tags shows the tag after its title", function()
	W.questTags = { [1] = 81 }
	startGivers({ { id = 1, name = "Deep", questLevel = 10 }, { id = 2, name = "Plain", questLevel = 9 } })
	local giver = HB.Test.QuestPinsShown()[1]
	giver.scripts.OnEnter(giver)
	local all = (GameTooltip.text or "") .. ";" .. table.concat(plain(GameTooltip.lines), ";")
	assert(all:find("[10] Deep (tag 81) | (Available)", 1, true), all)
	assert(all:find("[9] Plain | (Available)", 1, true), all)
	W.questTags = nil
	finish()
end)

test("a tag whose name the game cannot give yet shows once it can; its kind is known meanwhile", function()
	W.questTags, W.secretTagName = { [1] = 81 }, { [1] = true }
	startGivers({ { id = 1, name = "Deep", questLevel = 10 } })
	local giver = HB.Test.QuestPinsShown()[1]
	giver.scripts.OnEnter(giver)
	eq(plain(GameTooltip.lines)[2], "[10] Deep | (Available)", "no name yet")
	HB.SetOption("questPinDungeon", false)
	eq(offered(), "", "known as a dungeon quest all the same")
	HB.SetOption("questPinDungeon", true)
	W.secretTagName = nil
	giver = HB.Test.QuestPinsShown()[1]
	giver.scripts.OnEnter(giver)
	eq(plain(GameTooltip.lines)[2], "[10] Deep (tag 81) | (Available)", "the name once readable")
	W.questTags = nil
	finish()
end)

test("Shift pressed or let go redraws an open pin tooltip; another owner's tooltip is left alone", function()
	startGivers({ { id = 1, name = "Lost Pages", questLevel = 8, objectivesText = { "Find them." } } })
	local pin = HB.Test.QuestPinsShown()[1]
	pin.scripts.OnEnter(pin)
	eq(plain(GameTooltip.lines)[1], "Giver 1 | (Hold Shift)", "the hint")
	W.shift = true
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	eq(GameTooltip.text .. ";" .. plain(GameTooltip.lines)[2], "Giver 1;Find them.", "the details, the hint gone")
	W.shift = nil
	fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
	eq(#GameTooltip.lines, 2, "back to the short one")
	GameTooltip:SetOwner(UIParent)
	GameTooltip:AddLine("someone else's")
	W.shift = true
	fire("MODIFIER_STATE_CHANGED", "RSHIFT", 1)
	eq(GameTooltip.lines[1], "someone else's", "not ours: untouched")
	W.shift = nil
	finish()
end)

test("trainer filters and map visibility are independent", function()
	start({ questPinWorldMap = false }, { before = function()
		WorldMapFrame = mapWithButtons(1)
	end })
	HB.TownServices.Places = function(kind)
		if kind == "trainer:Alchemy" then return { { map = 1429, x = 0.51, y = 0.51, name = "Alchemist" } } end
	end
	HB.SetOption("questPinTrainerAlchemy", true)
	local function trainer(list)
		for _, f in ipairs(list) do if f.questPoint.title == "Alchemist" then return true end end
		return false
	end
	tick()
	eq(trainer(HB.Test.QuestPinsShown()), true, "visible on minimap")
	eq(trainer(WorldMapFrame.pins), false, "hidden on map")
	local b = HB.Test.QuestPinsButton()
	eq(b.icon.desaturated, true, "map button shows off")
	local _, menu = openMenu(b)
	local mapSwitch = menu["World map pins (off)"]
	mapSwitch.set()
	eq(mapSwitch.row.label.text, "World map pins (on)", "label refreshed")
	eq(b.icon.desaturated, false, "active icon")
	eq(trainer(WorldMapFrame.pins), true, "world map draws immediately")
	mapSwitch.set()
	eq(trainer(WorldMapFrame.pins), false, "hidden again")
	tick()
	eq(trainer(HB.Test.QuestPinsShown()), true, "minimap unaffected")
	finish()
end)

test("a redraw keeps each minimap pin's place table; the redraws stop while the minimap pins are off", function()
	start()
	tick()
	local p = HB.Test.QuestPinsShown()[1]
	assert(p, "a pin")
	local at = p.mapPos
	tick()
	eq(p.mapPos == at, true, "the same place table, filled again")
	local u = HB.Test.QuestPinsUpdater()
	eq(u:IsShown(), true, "redraws while there are pins")
	HB.SetOption("questPinMinimap", false)
	eq(u:IsShown(), false, "minimap pins off: no redraws")
	eq(#HB.Test.QuestPinsShown(), 0, "and no pins")
	HB.SetOption("questPinMinimap", true)
	eq(u:IsShown() and #HB.Test.QuestPinsShown() > 0, true, "back on: redraws and pins")
	finish()
end)

test("a point the minimap drew is not kept once the points are made again", function()
	start()
	tick()
	local kept = setmetatable({}, { __mode = "v" })
	kept[1] = HB.Test.QuestPinsShown()[1].questPoint
	assert(kept[1], "a drawn point")
	HB.SetOption("questPinMinimap", false)
	collectgarbage("collect")
	eq(kept[1], nil, "gone with the old points")
	HB.SetOption("questPinMinimap", true)
	finish()
end)

test("HaploBox's own quest facts: a giver's quest is marked not sure in its tooltip", function()
	start(nil, { before = function() W.quests = {} end })
	ownFacts({ quests = { [600] = { level = 8, minLevel = 6, starts = { npcs = { 9100 } } } },
		npcs = { [9100] = { name = "Recorded Giver", points = { { 1429, 0.51, 0.5 } } } }, objects = {}, items = {} })
	HB.SetOption("questFacts", "haplobox")
	advance(1)
	eq(offered(), "600", "listed, though not known to be takeable")
	local pin
	for _, p in ipairs(HB.Test.QuestPinsShown()) do if p.questPoint and p.questPoint.questID == 600 then pin = p end end
	GameTooltip.lines = {}
	pin.scripts.OnEnter(pin)
	eq(GameTooltip.lines[1], "Recorded Giver | (Hold Shift)", "who gives it")
	eq(GameTooltip.lines[3], "  not sure this character can take it", "the doubt under the quest")
	finish()
end)
