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
	login(db or {}, standardTeam("Haplo"))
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
