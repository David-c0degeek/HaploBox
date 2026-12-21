-- The guide recorder: what the toons see, kept per account as evidence for the facts build.

local NPC, OBJECT = "Creature-0-1-2-3-9001-0000AA", "GameObject-0-1-2-3-177-0000BB"

-- the recorder on, the player at 40, 60 on map 1429; questnpc and npc give the GUIDs set in guids
local guids
local function setup(quests)
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	W.quests = quests
	guids = {}
	login({ modules = { guiderecorder = true } }, standardTeam("Haplo"))
	local plain = UnitGUID
	UnitGUID = function(u) if guids[u] ~= nil then return guids[u] end return plain(u) end
	advance(1)
	return HB.Test.GuideRecords()
end

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

test("recorder: a quest offered at an NPC or an object, the place met and who saw it", function()
	local r = setup()
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_DETAIL")
	local q = r.quests[42]
	assert(q.starts.npcs[9001], "the NPC offers it")
	local npc = r.npcs[9001]
	eq(npc.pts[1][1], 1429, "met on its map")
	near(npc.pts[1][2], 0.4, "x")
	near(npc.pts[1][3], 0.6, "y")
	assert(npc.services.QUEST_GIVER, "a quest giver")
	local seen = q.seen["offered:1:" .. tostring(select(3, UnitClass("player")))]
	eq(seen.race, 1, "the race ID only")
	eq(seen.faction, "Alliance", "the faction")
	eq(seen.level, 10, "the level")
	guids.questnpc, W.questID = OBJECT, 43
	fire("QUEST_DETAIL")
	assert(r.quests[43].starts.objects[177], "the object offers it")
	eq(r.objects[177].services, nil, "an object has no services")
	W.map.x = 0.405   -- met again, a few yards off: the same place, walked to
	fire("QUEST_DETAIL")
	eq(#r.objects[177].pts, 1, "one place")
	eq(r.objects[177].pts[1][4], 2, "seen twice")
	assert(not tostring(r.objects[177].pts[1][2]):find("Haplo"), "no names")
end)

test("recorder: a shared quest, a player, a secret or no GUID give no giver", function()
	local r = setup()
	W.questID = 42
	guids.questnpc, W.questFromNpc = "Player-0-1", false
	fire("QUEST_DETAIL")
	eq(r.quests[42].starts, nil, "a share names no giver")
	assert(r.quests[42].seen["shared:1:" .. tostring(select(3, UnitClass("player")))], "kept as a share")
	W.questFromNpc, W.questID = true, 44
	guids.questnpc = NPC
	W.secrets = { [NPC] = true }
	fire("QUEST_DETAIL")
	eq(r.quests[44], nil, "a secret GUID: nothing")
	W.secrets = nil
	guids.questnpc = false
	fire("QUEST_DETAIL")
	eq(r.quests[44], nil, "no GUID: nothing")
	eq(count(r.npcs), 0, "no NPC")
end)

test("recorder: a turn-in counts only when the game says the quest was taken there", function()
	local r = setup()
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_COMPLETE")
	eq(r.quests[42], nil, "a reward window alone is no turn-in")
	fire("QUEST_TURNED_IN", 43, 0, 0)
	eq(r.quests[42], nil, "another quest taken")
	fire("QUEST_COMPLETE")
	fire("QUEST_TURNED_IN", 42, 0, 0)
	assert(r.quests[42].ends.npcs[9001], "taken at the NPC")
	assert(r.quests[42].seen["turnedin:1:" .. tostring(select(3, UnitClass("player")))], "who took it")
	fire("QUEST_TURNED_IN", 42, 0, 0)
	eq(count(r.quests[42].ends.npcs), 1, "once")
	local function lost(between)
		guids.questnpc, W.questID = OBJECT, 50
		fire("QUEST_COMPLETE")
		between()
		fire("QUEST_TURNED_IN", 50, 0, 0)
		return r.quests[50] and r.quests[50].ends
	end
	eq(lost(function() fire("QUEST_REMOVED", 50, false) fire("QUEST_ACCEPTED", 50) end), nil, "abandoned and taken again")
	assert(lost(function() fire("QUEST_REMOVED", 50, false) end).objects[177], "removed by the hand-in itself: still taken there")
	r.quests[50].ends = nil
	eq(lost(function() W.questID = 51 fire("QUEST_DETAIL") end), nil, "another quest offered")
	assert(r.quests[50].seen["turnedin:1:" .. tostring(select(3, UnitClass("player")))], "still who took it")
	fire("QUEST_TURNED_IN", 52, 0, 0)
	eq(r.quests[52].ends, nil, "no window: no turn-in place")
	assert(r.quests[52].seen, "who took it")
	W.secrets = { [53] = true }
	fire("QUEST_TURNED_IN", 53, 0, 0)
	eq(r.quests[53], nil, "a secret quest ID: nothing")
end)

test("recorder: an objective's place only when its count rises, kept under that objective's identity", function()
	local r = setup({ { title = "Wolves", id = 7, objs = { { 1, 5 }, { 0, 2 } } } })
	eq(r.quests[7], nil, "the first read is the baseline")
	local function read(objs, x)
		W.quests[1].objs[1] = objs
		if x then W.map.x = x end
		fire("QUEST_LOG_UPDATE")
		fire("QUEST_LOG_UPDATE")
		advance(1)
	end
	read({ 2, 5 })
	local goal = r.quests[7].goals["1:monster:5"]
	eq(goal.index .. goal.type .. goal.need, "1monster5", "its identity")
	eq(#goal.pts, 1, "one place")
	near(goal.pts[1][2], 0.4, "where")
	eq(goal.pts[1][6], 1, "the build it was seen in")
	eq(HB.Test.GuideRecords().builds[1], "1.60.1.71542", "named once")
	eq(r.quests[7].goals["2:monster:2"], nil, "the other did not rise")
	read({ 3, 7 }, 0.8)   -- another amount: another objective, a new baseline
	read({ 4, 7 })
	eq(#goal.pts, 1, "the first objective keeps only its own place")
	near(goal.pts[1][2], 0.4, "unchanged")
	local other = r.quests[7].goals["1:monster:7"]
	near(other.pts[1][2], 0.8, "the changed objective's own place")
	read({ 1, 7 })
	eq(other.pts[1][4], 1, "fewer: no place")
	local quest = table.remove(W.quests, 1)   -- abandoned, then taken again further on
	fire("QUEST_REMOVED", 7, false)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	quest.objs[1] = { 4, 7 }
	W.quests[1] = quest
	fire("QUEST_ACCEPTED", 7)
	read({ 4, 7 })
	eq(other.pts[1][4], 1, "taken again: a baseline")
	W.secrets = { [5] = true }
	read({ 5, 7 })
	eq(other.pts[1][4], 1, "a secret count: skipped")
	W.secrets = nil
	read({ 5, 7 })
	eq(other.pts[1][4], 1, "read again after a secret: a baseline")
	read({ 6, 7 })
	eq(other.pts[1][4], 2, "a rise counts")
	assert(r.quests[7].seen["accepted:1:" .. tostring(select(3, UnitClass("player")))], "who took it")
	W.map = nil   -- no position (an instance)
	read({ 3, 9 })
	read({ 4, 9 })
	eq(r.quests[7].goals["1:monster:9"], nil, "no place without a position")
end)

test("recorder: an NPC's window says its service", function()
	local r = setup()
	guids.npc = NPC
	for event, service in pairs({ MERCHANT_SHOW = "VENDOR", TAXIMAP_OPENED = "FLIGHT_MASTER", TRAINER_SHOW = "TRAINER",
		BANKFRAME_OPENED = "BANKER", PET_STABLE_SHOW = "STABLEMASTER", CONFIRM_BINDER = "INNKEEPER" }) do
		fire(event)
		assert(r.npcs[9001].services[service], service)
	end
	guids.npc = OBJECT
	fire("GOSSIP_SHOW")
	eq(#r.objects[177].pts, 1, "an object's place")
	guids.npc = "Player-0-1"
	fire("MERCHANT_SHOW")
	eq(count(r.npcs), 1, "a player is no NPC")
	guids.npc = "Creature-0-1-2-3-0-0000AA"
	fire("MERCHANT_SHOW")
	eq(r.npcs[0], nil, "no NPC 0")
	guids.npc = NPC
	r.npcs[9001].pts = { { 1429, 0.4, 0.6, -1, 1, 1 }, { 1429, 1.5, 0.6, 2, 1, 1 }, { 1429, 0.4, 0.6, 2, 1, 9 } }
	fire("GOSSIP_SHOW")
	eq(#r.npcs[9001].pts, 1, "damaged places dropped")
	eq(r.npcs[9001].pts[1][4], 1, "a new place")
	local builds = HB.Test.GuideRecords().builds
	W.build = "1.61.0"
	fire("GOSSIP_SHOW")
	eq(#r.npcs[9001].pts, 2, "another build: its own place")
	eq(builds[r.npcs[9001].pts[2][6]], "1.61.0.71542", "named")
end)

-- ---------------------------------------------------------------- walked ground

-- the player at world (-500, -500) on continent 0 (map 1429, 1000 yards a side): cell -25:-25
local function walker()
	local r = setup()
	W.map.x, W.map.y, W.map.w, W.map.h = 0.5, 0.5, 1000, 1000
	W.speed = 7
	GetUnitSpeed = function(u) if u == "player" then return W.speed, 7 end end
	return r
end
-- one sample a second later at map x, y (0.01 is 10 yards; map x east, map y south)
local function at(x, y)
	W.map.x, W.map.y = x, y
	advance(1)
	HB.Test.GuideRecorderSample()
end
local function mask(r, key) local v = (r.cells[0] or {})[key] return v and v % 256 end
local function east(r) return HB.QuestDB.HasBit(mask(r, "-25:-25") or 0, 1) end

test("recorder: a step on foot into the next cell keeps that direction, one way only", function()
	local r = walker()
	at(0.5, 0.5)
	at(0.51, 0.5)   -- 10 yards east: from -25:-25 into -25:-26
	eq(mask(r, "-25:-25"), 1, "east")
	eq(math.floor(r.cells[0]["-25:-25"] / 65536), math.floor(time() / 86400), "the day")
	eq(HB.Test.GuideRecords().builds[math.floor(r.cells[0]["-25:-25"] / 256) % 256], "1.60.1.71542", "the build")
	eq(mask(r, "-25:-26"), 0, "walked into, nothing back yet")
	at(0.5, 0.5)
	eq(mask(r, "-25:-26"), 16, "west, its own way")
	eq(mask(r, "-25:-25"), 1, "unchanged")
	at(0.5, 0.51)   -- south: world x falls
	eq(mask(r, "-25:-25"), 1 + 64, "and south")
	W.speed = 14
	at(0.51, 0.525)   -- south-east: from -26:-25 into -27:-26
	eq(mask(r, "-26:-25"), 128, "south-east")
	at(0.511, 0.525)   -- inside one cell: nothing
	eq(mask(r, "-27:-26"), 0, "walked into, no step out")
end)

test("recorder: rides, jumps, skipped cells, another continent and unknown states are no steps", function()
	local r = walker()
	local function none(what, setupStep, x, y)
		at(0.5, 0.5)
		setupStep()
		at(x or 0.51, y or 0.5)
		eq(east(r), false, what)
		W.speed, W.flying, W.worldOf = 7, nil, nil
		GetUnitSpeed = function(u) if u == "player" then return W.speed, 7 end end
	end
	none("own speed 0 while the ground moves (a boat)", function() W.speed = 0 end)
	none("standing still with own speed 0 at a border", function() W.speed = 0 end, 0.502, 0.5)
	none("farther than the speed allows (a moving deck)", function() end, 0.53, 0.5)
	none("a loading screen between", function() fire("LOADING_SCREEN_DISABLED") end)
	none("entering the world between", function() fire("PLAYER_ENTERING_WORLD") end)
	none("a missed sample: 4 seconds between", function() advance(3) end)
	none("in a vehicle", function() W.vehicle = true end)
	none("dying between", function() fire("PLAYER_DEAD") end)
	W.vehicle = nil
	none("a negative speed", function() W.speed = -7 end)
	none("two cells in one sample", function() W.speed = 40 end, 0.54, 0.5)
	none("flying", function() W.flying = true end)
	none("the speed not known", function() GetUnitSpeed = nil end)
	none("another continent", function() W.worldOf = { [1429] = { 1, 0, 0, 0, -1000, -1000, 0 } } end)
	W.secrets = { [7] = true }
	none("a hidden speed", function() end)
	W.secrets = nil
	at(0.5, 0.5)
	at(0.51, 0.5)
	eq(east(r), true, "then a plain step counts")
end)

test("recorder: the probe prints the quest events with the unit's kind, rides and loading screens", function()
	walker()
	SlashCmdList.HAPLOBOX("recorder probe")
	W.printed = {}
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_DETAIL")
	fire("QUEST_COMPLETE")
	fire("QUEST_REMOVED", 42, false)
	fire("QUEST_TURNED_IN", 42, 0, 0)
	at(0.5, 0.5)
	W.speed = 0
	at(0.52, 0.5)
	fire("LOADING_SCREEN_DISABLED")
	at(0.6, 0.5)
	local said = table.concat(W.printed, "\n")
	for _, want in ipairs({ "QUEST_DETAIL quest 42, questnpc Creature", "QUEST_COMPLETE quest 42", "QUEST_REMOVED quest 42",
		"QUEST_TURNED_IN quest 42, window of quest 42", "moved 20.0 yd in 1.0 s, own speed 0", "loading screen",
		"after the loading screen: 80 yd from before" }) do
		assert(said:find(want, 1, true), want .. " in " .. said)
	end
	assert(not said:find("9001", 1, true), "no GUID")
	W.printed = {}
	W.secrets = { [NPC] = true, [43] = true }
	W.questID = 43
	fire("QUEST_DETAIL")
	fire("QUEST_TURNED_IN", 43, 0, 0)
	W.secrets = nil
	said = table.concat(W.printed, "\n")
	assert(said:find("QUEST_DETAIL quest hidden or none, questnpc secret", 1, true), said)
	assert(said:find("QUEST_TURNED_IN quest hidden or none", 1, true), said)
	assert(not said:find("43", 1, true), "no hidden value")
	SlashCmdList.HAPLOBOX("recorder probe")
	W.printed = {}
	fire("QUEST_DETAIL")
	assert(not table.concat(W.printed, "|"):find("probe:", 1, true), "off")
end)

test("recorder: saved records of another version are left as they are", function()
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	login({ modules = { guiderecorder = true } }, standardTeam("Haplo"))
	HaploBoxDB.guideRecords = { v = 99, keep = true }
	reloadUI()
	W.questFromNpc, W.questID = true, 42
	fire("QUEST_DETAIL")
	eq(HaploBoxDB.guideRecords.keep, true, "kept")
	eq(HaploBoxDB.guideRecords.quests, nil, "nothing added")
	SlashCmdList.HAPLOBOX("recorder")
	assert(table.concat(W.printed, "\n"):find("another version", 1, true), "said")
end)

test("recorder: export names the saved file and the build command", function()
	setup()
	W.printed = {}
	SlashCmdList.HAPLOBOX("recorder export")
	local said = table.concat(W.printed, "\n")
	assert(said:find("SavedVariables\\HaploBox.lua", 1, true), said)
	assert(said:find("--records", 1, true), said)
	assert(said:find("0 quests", 1, true), said)
end)

test("recorder: off by default, nothing kept", function()
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	login({}, standardTeam("Haplo"))
	W.questFromNpc, W.questID = true, 42
	fire("QUEST_DETAIL")
	eq(HaploBoxDB.guideRecords, nil, "nothing")
end)
