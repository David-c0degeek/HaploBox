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
-- a saved place "map x y n stamp" as { map, x, y, n, stamp }
local function P(s) local out = {} for v in tostring(s):gmatch("%S+") do out[#out + 1] = tonumber(v) end return out end
-- the label a quest observation by this test's character has
local function seenAs(kind) return kind .. ":1:" .. tostring(select(3, UnitClass("player"))) .. ":Alliance:10" end

-- the saved file as the game writes it: tabs, one line per value, positional values with a comment
local function saved(v, indent, out)
	if type(v) ~= "table" then
		out[#out + 1] = type(v) == "string" and ("%q"):format(v) or tostring(v)
		return
	end
	out[#out + 1] = "{\n"
	local n = #v
	for k, x in pairs(v) do
		out[#out + 1] = indent .. "\t"
		if not (type(k) == "number" and k <= n) then out[#out + 1] = (type(k) == "string" and ("[%q]"):format(k) or ("[" .. k .. "]")) .. " = " end
		saved(x, indent .. "\t", out)
		out[#out + 1] = (type(k) == "number" and k <= n) and (", -- [" .. k .. "]\n") or ",\n"
	end
	out[#out + 1] = indent .. "}"
end


test("recorder: a quest offered at an NPC or an object, the place met and who saw it", function()
	local r = setup()
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_DETAIL")
	local q = r.quests[42]
	assert(q.starts.npcs[9001], "the NPC offers it")
	local npc = r.npcs[9001]
	eq(P(npc.pts[1])[1], 1429, "met on its map")
	near(P(npc.pts[1])[2], 0.4, "x")
	near(P(npc.pts[1])[3], 0.6, "y")
	assert(npc.services.QUEST_GIVER, "a quest giver")
	local seen = q.seen[seenAs("offered")]
	eq(seen % 256, 1, "race, class, faction and level as seen; stamped with the build")
	eq(math.floor(seen / 256), math.floor(time() / 86400), "and the day")
	guids.questnpc, W.questID = OBJECT, 43
	fire("QUEST_DETAIL")
	assert(r.quests[43].starts.objects[177], "the object offers it")
	eq(r.objects[177].services, nil, "an object has no services")
	W.map.x = 0.405   -- met again, a few yards off: the same place, walked to
	fire("QUEST_DETAIL")
	eq(#r.objects[177].pts, 1, "one place")
	eq(P(r.objects[177].pts[1])[4], 2, "seen twice")
	assert(not tostring(P(r.objects[177].pts[1])[2]):find("Haplo"), "no names")
end)

test("recorder: a shared quest, a player, a secret or no GUID give no giver", function()
	local r = setup()
	W.questID = 42
	guids.questnpc, W.questFromNpc = "Player-0-1", false
	fire("QUEST_DETAIL")
	eq(r.quests[42].starts, nil, "a share names no giver")
	assert(r.quests[42].seen[seenAs("shared")], "kept as a share")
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
	assert(r.quests[42].seen[seenAs("turnedin")], "who took it")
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
	assert(r.quests[50].seen[seenAs("turnedin")], "still who took it")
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
	eq(#goal, 1, "one place")
	near(P(goal[1])[2], 0.4, "where")
	eq((P(goal[1])[5] % 256), 1, "the build it was seen in")
	eq(HB.Test.GuideRecords().builds[1], "1.60.1.71542", "named once")
	eq(r.quests[7].goals["2:monster:2"], nil, "the other did not rise")
	read({ 3, 7 }, 0.8)   -- another amount: another objective, a new baseline
	read({ 4, 7 })
	eq(#goal, 1, "the first objective keeps only its own place")
	near(P(goal[1])[2], 0.4, "unchanged")
	local other = r.quests[7].goals["1:monster:7"]
	near(P(other[1])[2], 0.8, "the changed objective's own place")
	read({ 1, 7 })
	eq(P(other[1])[4], 1, "fewer: no place")
	local quest = table.remove(W.quests, 1)   -- abandoned, then taken again further on
	fire("QUEST_REMOVED", 7, false)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	quest.objs[1] = { 4, 7 }
	W.quests[1] = quest
	fire("QUEST_ACCEPTED", 7)
	read({ 4, 7 })
	eq(P(other[1])[4], 1, "taken again: a baseline")
	W.secrets = { [5] = true }
	read({ 5, 7 })
	eq(P(other[1])[4], 1, "a secret count: skipped")
	W.secrets = nil
	read({ 5, 7 })
	eq(P(other[1])[4], 1, "read again after a secret: a baseline")
	read({ 6, 7 })
	eq(P(other[1])[4], 2, "a rise counts")
	assert(r.quests[7].seen[seenAs("accepted")], "who took it")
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
	local s = math.floor(time() / 86400) * 256
	r.npcs[9001].pts = { "1429 0.400 0.600 0 " .. (s + 1), "1429 1.500 0.600 2 " .. (s + 1), "1429 0.400 0.600 2 " .. (s + 9), 5 }
	fire("GOSSIP_SHOW")
	eq(#r.npcs[9001].pts, 1, "damaged places dropped")
	eq(P(r.npcs[9001].pts[1])[4], 1, "a new place")
	local builds = HB.Test.GuideRecords().builds
	W.build = "1.61.0"
	fire("GOSSIP_SHOW")
	eq(#r.npcs[9001].pts, 2, "another build: its own place")
	eq(builds[(P(r.npcs[9001].pts[2])[5] % 256)], "1.61.0.71542", "named")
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

-- every cap full, each value as long as the recorder writes it: IDs and maps of 10 digits,
-- 255 builds, counts at their most
local function full(caps, now)
	local day, big = math.floor(now / 86400), 2147483000
	local s = day * 256 + 255
	local function pts() local out = {} for i = 1, caps.places do out[i] = ("%d %.3f 0.987 999 %d"):format(big + i, i / 100 + 0.001, s) end return out end
	local function ids(base) local out = {} for i = 1, caps.givers do out[big - base - i] = s end return out end
	local r = { v = 1, builds = {}, quests = {}, npcs = {}, objects = {}, cells = {} }
	for b = 1, 255 do r.builds[b] = "11.100.10." .. (100000 + b) end
	for q = 1, caps.quests do
		local seen, goals = {}, {}
		for i = 1, caps.seen do seen[("turnedin:10:11:Alliance:%d"):format(50 + i)] = s end
		for i = 1, caps.goals do goals[i .. ":reputation:42000"] = pts() end
		r.quests[big - q] = { last = day, seen = seen, goals = goals,
			starts = { npcs = ids(10), objects = ids(20) }, ends = { npcs = ids(30), objects = ids(40) } }
	end
	local services = {}
	for _, name in ipairs({ "QUEST_GIVER", "VENDOR", "FLIGHT_MASTER", "TRAINER", "BANKER", "INNKEEPER", "STABLEMASTER", "AUCTIONEER", "BATTLEMASTER" }) do
		services[name] = s
	end
	for n = 1, caps.npcs do r.npcs[big - n] = { last = day, pts = pts(), services = services } end
	for o = 1, caps.objects do r.objects[big - o] = { last = day, pts = pts() } end
	for c = 1, caps.cells do r.cells[big - c % 4] = r.cells[big - c % 4] or {} r.cells[big - c % 4][("-%d:-%d"):format(10000 + c % 300, 10000 + c)] = 255 + 256 * 255 + 65536 * day end
	return r
end

test("recorder: the saved records at every cap", function()
	local r = full(HB.Test.GuideRecorderCaps, 1766300000)
	local out = {}
	saved(r, "", out)
	local text = "HaploBoxDB = { guideRecords = " .. table.concat(out) .. " }"
	local start = os.clock()
	assert(loadstring(text))()
	print(("SIZES %d KB, read in %.0f ms"):format(#text / 1024, (os.clock() - start) * 1000))
	assert(#text < 1024 * 1024, "under 1 MB at every cap")
end)

test("recorder: past a cap the least recently seen tenth goes", function()
	local r = setup()
	HB.Test.GuideRecorderCaps.npcs = 10
	for n = 1, 10 do r.npcs[n] = { last = n } end
	guids.npc = NPC
	fire("MERCHANT_SHOW")
	eq(count(r.npcs), 9, "the two seen longest ago made room")
	eq(r.npcs[1], nil, "seen first: gone")
	eq(r.npcs[2], nil, "seen second: gone")
	assert(r.npcs[3] and r.npcs[9001], "the rest and the new one kept")
	eq(r.npcs[9001].last, math.floor(time() / 86400), "the day it was seen")
	r.npcs[9001].pts = { "1429 0.400 0.600 999 " .. (math.floor(time() / 86400) * 256 + 1) }
	fire("MERCHANT_SHOW")
	eq(count(r.npcs), 9, "seen again: nothing more made")
	eq(P(r.npcs[9001].pts[1])[4], 999, "a place's count stops at 999")
end)

test("recorder: per quest, past a cap the oldest observation, giver and objective go", function()
	local r = setup({ { title = "Wolves", id = 42, objs = { { 1, 5 } } } })
	r.quests[42] = { seen = { a = 1, b = 2, c = 3 }, starts = { npcs = { [1] = 1, [2] = 2 } },
		goals = { ["2:monster:1"] = { "1429 0.1 0.1 1 1" }, ["3:monster:1"] = { "1429 0.1 0.1 1 2" },
			["4:monster:1"] = { "1429 0.1 0.1 1 3" }, ["5:monster:1"] = { "1429 0.1 0.1 1 4" } } }
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_DETAIL")
	eq(count(r.quests[42].seen), 3, "three observations")
	eq(r.quests[42].seen.a, nil, "the oldest went")
	assert(r.quests[42].seen[seenAs("offered")], "the new one stays")
	eq(count(r.quests[42].starts.npcs), 2, "two givers")
	eq(r.quests[42].starts.npcs[1], nil, "the oldest went")
	assert(r.quests[42].starts.npcs[9001], "the new one stays")
	W.quests[1].objs[1] = { 2, 5 }
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(count(r.quests[42].goals), 4, "four objectives")
	eq(r.quests[42].goals["2:monster:1"], nil, "the one seen longest ago went")
	assert(r.quests[42].goals["1:monster:5"], "the new one stays")
end)

test("recorder: past the cell cap the cells walked longest ago go, on every continent", function()
	local r = walker()
	HB.Test.GuideRecorderCaps.cells = 10
	r.cells[0], r.cells[1] = {}, {}
	for d = 1, 10 do r.cells[d % 2][d .. ":0"] = 256 + 65536 * d end
	at(0.5, 0.5)
	at(0.51, 0.5)
	eq(r.cells[1]["1:0"], nil, "walked first: gone")
	eq(r.cells[0]["2:0"], nil, "walked second: gone")
	assert(r.cells[1]["3:0"], "the rest kept")
	eq(mask(r, "-25:-25"), 1, "the new step kept")
	assert(r.cells[0]["-25:-26"], "and the cell walked into")
end)

test("recorder: a build past the build list's size records nothing", function()
	local r = setup()
	for i = 1, 255 do r.builds[i] = "1.0." .. i end
	reloadUI()
	guids.npc = NPC
	fire("MERCHANT_SHOW")
	eq(count(HaploBoxDB.guideRecords.npcs), 0, "nothing recorded")
	eq(#HaploBoxDB.guideRecords.builds, 255, "no build added")
	SlashCmdList.HAPLOBOX("recorder")
	assert(table.concat(W.printed, "\n"):find("255 game builds", 1, true), "said")
end)
