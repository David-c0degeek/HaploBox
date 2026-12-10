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
		Npc = { [WOLF] = { name = "Young Wolf", spawns = { [12] = { { 52, 50 } } } },
			[BEAR] = { name = "Bear", spawns = { [12] = { { 50, 53 } } } },
			[GUARD] = { name = "Guard", spawns = { [12] = { { 48, 50 } } } } },
		Object = { [CHEST] = { name = "Supply Crate", spawns = { [12] = { { 57.22, 39.17 }, { 60, 50 } } } } },
		Item = { [PELT] = { name = "Wolf Pelt", npcDrops = { BEAR } } },
		zones = { base = "return { [12] = 1429 }", over = "return {}" },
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

local function shown()
	local out = {}
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		out[#out + 1] = { x = math.floor(p.point[4] + 0.5), y = math.floor(p.point[5] + 0.5), atlas = p.icon.atlas, label = p.questPoint and p.questPoint.label, pin = p }
	end
	table.sort(out, function(a, b) return a.x == b.x and a.y < b.y or a.x < b.x end)
	return out
end

local function changed()
	fire("QUEST_LOG_UPDATE")
	advance(1)
end

test("objectives show where their mobs, item drops and objects are, nearest the player", function()
	start()
	local s = shown()
	eq(#s, 2, "the wolf and the bear in range; the crate's corner and far spawn are not, on a round minimap")
	eq(s[1].x, 0, "the bear: straight south")
	eq(s[1].y, -18, "60 yards south is 18 px")
	eq(s[2].x, 18, "the wolf: 60 yards east")
	eq(s[2].atlas, "QuestObjective", "objective icon")
	finish()
end)

test("a square minimap shows the corner too; out of range stays hidden", function()
	start()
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

test("hovering a pin names the quest and the objective", function()
	start()
	local pin = shown()[2].pin
	pin.scripts.OnEnter(pin)
	eq(GameTooltip.text, "Wolves", "the quest")
	eq(GameTooltip.lines[#GameTooltip.lines], "Young Wolf slain: 3/10", "the objective")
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
	for i, l in ipairs(lines) do out[i] = (l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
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
	assert(GameTooltip.lines[#GameTooltip.lines]:find("^|c%x%x%x%x%x%x%x%xElya|r 5/10$"), GameTooltip.lines[#GameTooltip.lines])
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
	eq(plain(GameTooltip.lines)[#GameTooltip.lines], "Elya 6/10", "the same objective: redrawn")
	eq(GameTooltip.text, "Wolves", "still the wolves")
	W.wolves.finished = true
	report("Elya", 3, "#33:0:10/10,2/8#")
	eq(GameTooltip.shown, false, "the wolf objective is done: closed, not swapped for the pelts")
	finish()
end)

-- ---------------------------------------------------------------- world map
-- a world map canvas that behaves as Forever's: adding calls OnAdded only, removing
-- calls RemoveAllData then OnRemoved; pins kept per template
local function canvas(mapID)
	local map = { providers = {}, pins = {}, shown = true, mapID = mapID or 1429 }
	function map:AddDataProvider(p) self.providers[p] = true p:OnAdded(self) end
	function map:RemoveDataProvider(p) p:RemoveAllData() self.providers[p] = nil p:OnRemoved(self) end
	function map:GetMapID() return self.mapID end
	function map:IsShown() return self.shown end
	function map:AcquirePin(template)
		-- the template: the pin mixins and motion on; the canvas wires a new pin's
		-- OnEnter and OnLeave to the mixin's OnMouseEnter and OnMouseLeave
		local pin = Mixin(CreateFrame("Frame"), HaploBoxQuestMapPinMixin)
		pin.template, pin.motion = template, true
		pin.icon = pin:CreateTexture()
		if pin.motion then
			pin:SetScript("OnEnter", pin.OnMouseEnter)
			pin:SetScript("OnLeave", pin.OnMouseLeave)
		end
		function pin:SetPosition(x, y) self.x, self.y = x, y end
		self.pins[#self.pins + 1] = pin
		return pin
	end
	function map:RemoveAllPinsByTemplate(template)
		for i = #self.pins, 1, -1 do if self.pins[i].template == template then table.remove(self.pins, i) end end
	end
	function map:Refresh() for p in pairs(self.providers) do p:RefreshAllData() end end
	return map
end

local function providers(map) local n = 0 for _ in pairs(map.providers) do n = n + 1 end return n end
local function mapPins(map)
	local out = {}
	for _, p in ipairs(map.pins) do out[#out + 1] = p.icon.atlas .. "@" .. math.floor(p.x * 100 + 0.5) .. "," .. math.floor(p.y * 100 + 0.5) end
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
	eq(mapPins(map), "QuestObjective@50,53 QuestObjective@52,50 QuestObjective@57,39 QuestObjective@60,50 x@10,10",
		"wolf, crate twice and the pelt's bear, beside another addon's pin")
	map:Refresh()
	eq(#map.pins, 5, "a redraw keeps one of each")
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
	eq(mapPins(map), "QuestObjective@50,53 QuestObjective@57,39 QuestObjective@60,50", "the wolves' pin went at once")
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
	eq(mapPins(map), "QuestObjective@57,39 QuestObjective@60,50 QuestTurnin@48,50", "turn-in at the guard")
	local turnin
	for _, p in ipairs(map.pins) do if p.icon.atlas == "QuestTurnin" then turnin = p end end
	turnin.scripts.OnEnter(turnin)
	eq(GameTooltip.text, "Wolves", "the quest")
	eq(GameTooltip.lines[#GameTooltip.lines], "Turn in", "and what to do")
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
	wolf.scripts.OnEnter(wolf)
	local lines = plain(GameTooltip.lines)
	eq(lines[#lines], "Elya 5/10", "Elya still needs the wolves")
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
