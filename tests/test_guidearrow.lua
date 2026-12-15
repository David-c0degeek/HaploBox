-- The guide arrow: direction, distance and arrival to the guide's current step.

-- the player at 50, 50 on map 1429, 3000 yards across and 2000 down; world x runs north
local function setup(opts)
	opts = opts or {}
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.facing = opts.facing
	W.worldOf = opts.worldOf
	local steps = opts.steps or { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = opts.place or { map = 1429, x = 0.5, y = 0.4 } } }
	login({ modules = { guides = true, guidearrow = true } }, standardTeam("Haplo"))
	advance(1)
	HB.Guide.Steps = function() return steps end
	HB.Notify("GuideChanged")
	return (HB.Test.GuideArrow())
end

-- one beat of the arrow's timer
local function tick() select(2, HB.Test.GuideArrow()).fn() end

local function near(a, b) return math.abs(a - b) < 1e-6 end

test("the arrow turns to the place: ahead, to each side and behind, on a map with unequal sides", function()
	local a = setup()   -- north, facing north: 200 yards straight ahead
	assert(a:IsShown(), "shown")
	eq(a.distance.text, "200 yd", "0.1 of 2000 yards")
	assert(near(a.icon.rotation, 0), "straight up")
	eq(a.icon.vertex[1] .. "," .. a.icon.vertex[2], "0.3,0.9", "green ahead")
	local cases = {
		{ 0.6, 0.5, "300 yd", -math.pi / 2, "1,0.82" },   -- east: a quarter turn clockwise, yellow
		{ 0.4, 0.5, "300 yd", math.pi / 2, "1,0.82" },    -- west
		{ 0.5, 0.6, "200 yd", math.pi, "1,0.3" },         -- south: behind, red
	}
	for _, c in ipairs(cases) do
		HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = { map = 1429, x = c[1], y = c[2] } } } end
		tick()
		eq(a.distance.text, c[3], "distance")
		assert(near(math.abs(a.icon.rotation), math.abs(c[4])) and (c[4] == math.pi or near(a.icon.rotation, c[4])), "turn " .. tostring(a.icon.rotation))
		eq(a.icon.vertex[1] .. "," .. a.icon.vertex[2], c[5], "colour")
	end
end)

test("the facing turns the arrow; across north a small turn stays small and green", function()
	local a = setup({ facing = math.pi / 2, place = { map = 1429, x = 0.4, y = 0.5 } })   -- facing west, the place west
	assert(near(a.icon.rotation, 0), "straight ahead")
	W.facing = 2 * math.pi - 0.05   -- a little east of north; the place a little west of north
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = { map = 1429, x = 0.495, y = 0.4 } } } end
	tick()
	local want = math.atan2(15, 200) + 0.05
	assert(near(a.icon.rotation, want), "a small turn left: " .. a.icon.rotation)
	eq(a.icon.vertex[1], 0.3, "green")
end)

test("no facing: no direction, never the last one", function()
	local a = setup()
	assert(a.icon:IsShown(), "pointing")
	W.facing = 1.5
	W.secrets = { [1.5] = true }
	tick()
	eq(a.icon:IsShown(), false, "the arrow hides")
	eq(a.distance.text, "200 yd", "the distance stays")
end)

test("a place on another continent, and one the client cannot place", function()
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = { [1431] = { 1, 0, 0, 0, -1000, -1000, 0 } } })
	eq(a.icon:IsShown(), false, "no arrow")
	eq(a.distance.text, "another continent", "")
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = { map = 1500, x = 0.5, y = 0.5 } } } end
	tick()
	eq(a.distance.text, "?", "no position")
end)

test("there: a check within 10 yards", function()
	local a = setup({ place = { map = 1429, x = 0.502, y = 0.5 } })
	eq(a.distance.text, "6 yd", "")
	eq(a.icon.atlas, "common-icon-checkmark", "the check")
	eq(a.icon.rotation, 0, "upright")
end)

test("no step or no place: hidden, and no timer runs while hidden", function()
	setup()
	local _, ticker = HB.Test.GuideArrow()
	assert(ticker, "ticks while shown")
	local a
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 } } } end
	HB.Notify("GuideChanged")
	a, ticker = HB.Test.GuideArrow()
	eq(a:IsShown(), false, "hidden")
	eq(ticker, nil, "no timer")
end)

test("the arrow is off by default", function()
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	login({ modules = { guides = true } }, standardTeam("Haplo"))
	eq(HB.GetModule("guidearrow").enabled, false, "off")
	eq(HB.Test.GuideArrow(), nil, "not built")
	eq(select(3, HB.Test.GuideArrow()), nil, "no crossing sampler")
end)

test("the arrow drags to a saved place", function()
	local a = setup()
	a.GetLeft = function() return 100 end
	a.GetBottom = function() return 200 end
	a.GetHeight = function() return 74 end
	a.scripts.OnDragStart(a)
	a.scripts.OnDragStop(a)
	eq(HB.layout.guideArrowPos[1] .. "," .. HB.layout.guideArrowPos[2], "100,274", "top-left corner saved")
end)

test("the place line: the NPC or object when its name is known, else the zone", function()
	local a = setup({ place = { map = 1429, x = 0.5, y = 0.4, kind = "npc", id = 7 } })
	eq(a.where.text, "Map 1429", "no name known: the zone")
	HB.QuestDB.Name = function(kind, id) return kind == "npc" and id == 7 and "Marshal Dughan" or nil end
	tick()
	eq(a.where.text, "Marshal Dughan", "the NPC")
end)

test("a position or facing the client gives as not a number: unknown, never a broken figure", function()
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = { [1431] = { 0, 0 / 0, 0, 0, 0, 0, 0 } } })
	eq(a.distance.text, "?", "a NaN position")
	eq(a.icon:IsShown(), false, "no arrow")
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = { map = 1429, x = 0.5, y = 0.4 } } } end
	W.facing = math.huge
	tick()
	eq(a.distance.text, "200 yd", "")
	eq(a.icon:IsShown(), false, "an infinite facing: no direction")
end)

-- ---------------------------------------------------------------- zone crossings

-- three zones side by side, 1000 yards each, west to east: 1429, 1431, 1432 (one continent)
local WORLDS = { [1429] = { 0, 0, 0, 0, -1000, -1000, 0 }, [1431] = { 0, 0, -1000, 0, -1000, -1000, 0 },
	[1432] = { 0, 0, -2000, 0, -1000, -1000, 0 } }
local function stand(map, x, y) W.map = { id = map, x = x, y = y, w = 1000, h = 1000 } end
local function walk(map, x, y)
	stand(map, x, y)
	advance(1)
	select(3, HB.Test.GuideArrow()).fn()
end
-- over the border from one zone into the next, at height y
local function cross(y, a, b)
	advance(4)   -- a pause first: the step before was elsewhere
	walk(a or 1429, 0.99, y)
	walk(b or 1431, 0.01, y)
end
local function known(key) return (HaploBoxDB.guideCrossings and HaploBoxDB.guideCrossings[0] or {})[key or "1429:1431"] or {} end
local function crossingsSetup(place, modules)
	W.worldOf = W.worldOf or WORLDS
	stand(1429, 0.5, 0.5)
	login({ modules = modules or { guides = true, guidearrow = true } }, standardTeam("Haplo"))
	advance(1)
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = place or { map = 1431, x = 0.5, y = 0.5 } } } end
	HB.Notify("GuideChanged")
	return (HB.Test.GuideArrow())
end

test("walking over a zone border on foot learns a crossing there", function()
	crossingsSetup()
	cross(0.5)
	local k = known()
	eq(#k, 1, "one crossing")
	eq(k[1].ax .. "," .. k[1].ay .. "," .. k[1].bx .. "," .. k[1].by .. "," .. k[1].n, "-500,-990,-500,-1010,1",
		"the step on each side of the border")
	cross(0.51)
	eq(#known(), 1, "10 yards away: the same crossing")
	eq(known()[1].n, 2, "walked twice")
end)

test("no crossing while flying, swimming, falling, on a taxi, dead, after a jump or a pause", function()
	crossingsSetup()
	for _, flag in ipairs({ "flying", "swimming", "falling", "onTaxi", "dead" }) do
		advance(4)
		walk(1429, 0.99, 0.5)
		W[flag] = true
		walk(1431, 0.01, 0.5)
		W[flag] = nil
		eq(#known(), 0, flag)
	end
	advance(4)
	walk(1429, 0.9, 0.5)
	walk(1431, 0.01, 0.5)
	eq(#known(), 0, "110 yards in one step: not a walk")
	advance(4)
	walk(1429, 0.99, 0.5)
	advance(3)
	walk(1431, 0.01, 0.5)
	eq(#known(), 0, "4 s between the steps")
end)

test("at most four crossings per pair of zones; the least walked goes", function()
	crossingsSetup()
	cross(0.1)
	cross(0.1)
	for _, y in ipairs({ 0.3, 0.5, 0.7, 0.9 }) do cross(y) end
	local k = known()
	eq(#k, 4, "four kept")
	local twice = false
	for _, p in ipairs(k) do if p.n == 2 then twice = true end end
	eq(twice, true, "the one walked twice stays")
end)

test("a place in another zone: the arrow leads to the nearest known crossing, then on", function()
	local a = crossingsSetup({ map = 1432, x = 0.5, y = 0.5 })
	cross(0.9)
	cross(0.2)
	cross(0.5, 1431, 1432)
	stand(1429, 0.5, 0.3)
	HB.Notify("GuideChanged")
	eq(a.where.text, "to Map 1431", "first into the next zone")
	eq(a.distance.text, "520 yd", "to the crossing at height 0.2 (its step in 1431: 510 east, 100 north), not 0.9")
	stand(1431, 0.05, 0.2)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "to Map 1432", "over the border: the next crossing")
	stand(1432, 0.2, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1432", "in the place's zone: the place itself")
	eq(a.distance.text, "300 yd", "")
end)

test("no known way: straight at the place, and it says so; forget clears the crossings", function()
	local a = crossingsSetup()
	eq(a.where.text, "Map 1431 (no known way)", "")
	eq(a.distance.text, "1000 yd", "straight")
	cross(0.5)
	stand(1429, 0.5, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "to Map 1431", "a way now")
	SlashCmdList.HAPLOBOX("guidearrow forget")
	select(2, HB.Test.GuideArrow()).fn()
	eq(next(HaploBoxDB.guideCrossings or {}), nil, "forgotten")
	eq(a.where.text, "Map 1431 (no known way)", "")
end)

test("an unreadable or missing movement state counts as not walking", function()
	crossingsSetup()
	local swim = IsSwimming
	IsSwimming = nil
	cross(0.5)
	IsSwimming = swim
	eq(#known(), 0, "no swim state: nothing learned")
	W.secrets = { [false] = true }
	cross(0.5)
	W.secrets = nil
	eq(#known(), 0, "secret states: nothing learned")
end)

test("the crossings belong to the account: a profile reset keeps them", function()
	crossingsSetup()
	cross(0.5)
	HB.Profiles.Reset("Default")
	advance(1)
	eq(#known(), 1, "kept")
end)

test("uneven steps over the border: the arrow aims inside the next zone, and back the other way", function()
	local a = crossingsSetup()
	advance(4)
	walk(1429, 0.96, 0.5)   -- 40 yards before the border
	walk(1431, 0.01, 0.5)   -- 10 yards after
	stand(1429, 0.99, 0.5)   -- 10 yards before the border, facing east
	W.facing = 3 * math.pi / 2
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "to Map 1431", "")
	eq(a.distance.text, "20 yd", "to the point 10 yards into the next zone")
	assert(math.abs(a.icon.rotation) < 0.01, "straight ahead, not back: " .. a.icon.rotation)
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Back" }, quests = { 2 }, place = { map = 1429, x = 0.5, y = 0.5 } } } end
	stand(1431, 0.02, 0.5)   -- the other way: 20 yards into 1431, facing west
	W.facing = math.pi / 2
	HB.Notify("GuideChanged")
	eq(a.where.text, "to Map 1429", "the same crossing the other way")
	eq(a.distance.text, "60 yd", "to the point 40 yards inside 1429")
	assert(math.abs(a.icon.rotation) < 0.01, "straight ahead: " .. a.icon.rotation)
end)

test("leaving the place's zone again works the way out afresh from where the player is", function()
	local a = crossingsSetup()
	cross(0.1)
	cross(0.9)
	stand(1429, 0.95, 0.15)
	HB.Notify("GuideChanged")
	eq(a.distance.text, "78 yd", "the crossing at 0.1")
	stand(1431, 0.5, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1431", "in the place's zone")
	stand(1429, 0.95, 0.85)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.distance.text, "78 yd", "back in the first zone near 0.9: the crossing at 0.9")
end)

-- ---------------------------------------------------------------- flights

-- the three zones on continent map 1414 (3000 yards across); flight masters at its 0.1 (in
-- 1429, 0.3 across) and 0.9 (in 1432, 0.7 across), one leg of 5270 yards (about 178 s)
local function flightsSetup(place, nodes, modules)
	W.mapInfo = { [1429] = { mapType = 3, parentMapID = 1414 }, [1431] = { mapType = 3, parentMapID = 1414 },
		[1432] = { mapType = 3, parentMapID = 1414 }, [1414] = { mapType = 2 } }
	W.taxiMap = { [1414] = nodes or {
		{ name = "Auberdine, Darkshore", position = { x = 0.1, y = 0.5 }, faction = 2, isUndiscovered = false },
		{ name = "Astranaar, Ashenvale", position = { x = 0.9, y = 0.5 }, faction = 2, isUndiscovered = false },
	} }
	W.worldOf = { [1414] = { 0, 0, 0, 0, -3000, -1000, 0 } }
	for k, v in pairs(WORLDS) do W.worldOf[k] = v end
	local a = crossingsSetup(place or { map = 1432, x = 0.7, y = 0.5 }, modules)
	stand(1429, 0.3, 0.5)
	HB.Notify("GuideChanged")
	return a
end

test("a far place: walk to a known flight master and fly when that is quicker", function()
	local a = flightsSetup()
	eq(a.where.text, "Auberdine - fly to Astranaar", "the flight")
	eq(a.distance.text, "0 yd", "at the flight master")
	eq(a.icon.atlas, "Navigation-Tracked-Arrow", "no arrival check at the flight master")
	W.onTaxi = true
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "flying", "")
	eq(a.icon:IsShown(), false, "the flight steers")
	W.onTaxi = false
	stand(1429, 0.95, 0.5)   -- the flight stopped early, back on the ground in the same zone
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1432 (no known way)", "worked out afresh from here: walking is quicker now")
end)

test("no flight for a short way, an unknown or other side's flight master, or no leg between", function()
	local a = flightsSetup({ map = 1431, x = 0.05, y = 0.5 })
	stand(1429, 0.95, 0.5)
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1431 (no known way)", "100 yards: walk")
	local cases = {
		{ "undiscovered", function(n) n[1].isUndiscovered = true end },
		{ "the other side", function(n) n[1].faction = 1 end },
		{ "no leg", function(n) n[1].name = "Aerie Peak, The Hinterlands" end },
	}
	for _, c in ipairs(cases) do
		local nodes = {
			{ name = "Auberdine, Darkshore", position = { x = 0.1, y = 0.5 }, faction = 2, isUndiscovered = false },
			{ name = "Astranaar, Ashenvale", position = { x = 0.9, y = 0.5 }, faction = 0, isUndiscovered = false },
		}
		c[2](nodes)
		a = flightsSetup(nil, nodes)
		eq(a.where.text, "Map 1432 (no known way)", c[1])
	end
end)

test("the guide window names the arrow's next move", function()
	flightsSetup(nil, nil, { guides = true, guidearrow = true, guidewindow = true })
	select(2, HB.Test.GuideArrow()).fn()
	SlashCmdList.HAPLOBOX("guide window")
	local win = HB.Test.GuideWindow()
	win.scripts.OnShow(win)
	advance(1)
	local lines = {}
	for _, fs in ipairs(win.lines) do if fs:IsShown() then lines[#lines + 1] = fs.text end end
	eq(lines[2], "Next: Auberdine - fly to Astranaar", "under the place line")
end)

test("a flight's measured time decides: a slow measured route is walked", function()
	local a = flightsSetup()
	eq(a.where.text, "Auberdine - fly to Astranaar", "by InFlight's 176 s")
	HaploBoxDB.flightBase = { ["Auberdine, Darkshore > Astranaar, Ashenvale"] = 500 }
	stand(1429, 0.3, 0.75)   -- 250 yards on: the choice is made again
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1432 (no known way)", "500 s measured on the account: walking is quicker")
end)

test("a flight master that comes within reach while walking in one zone", function()
	local a = flightsSetup({ map = 1432, x = 0.85, y = 0.5 }, {
		{ name = "Auberdine, Darkshore", position = { x = 0.2625, y = 0.5 }, faction = 2, isUndiscovered = false },
		{ name = "Astranaar, Ashenvale", position = { x = 0.95, y = 0.5 }, faction = 2, isUndiscovered = false },
	})
	-- wider zones: 1429 is 2000 yards across from 0 east, 1432 from 6000 east, the continent 8000
	W.worldOf = { [1429] = { 0, 0, 0, 0, -2000, -1000, 0 }, [1432] = { 0, 0, -6000, 0, -2000, -1000, 0 },
		[1414] = { 0, 0, 0, 0, -8000, -1000, 0 } }
	stand(1429, 0, 0.5)   -- 2100 yards from Auberdine: out of reach
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1432 (no known way)", "out of reach: walk")
	stand(1429, 0.05, 0.5)   -- 100 yards on: the same choice
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1432 (no known way)", "")
	stand(1429, 0.5, 0.5)   -- 1100 yards from Auberdine
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Auberdine - fly to Astranaar", "within reach now")
end)

test("flying over the place: no arrival check, the flight steers", function()
	local a = flightsSetup()
	W.onTaxi = true
	stand(1432, 0.7, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "flying", "")
	eq(a.distance.text, "0 yd", "")
	eq(a.icon:IsShown(), false, "no check while flying")
	W.onTaxi = false
end)

test("two flight masters within reach into one destination: the quicker measured route wins", function()
	local nodes = {
		{ name = "Auberdine, Darkshore", position = { x = 0.1, y = 0.5 }, faction = 2, isUndiscovered = false },
		{ name = "Stonetalon Peak, Stonetalon Mountains", position = { x = 0.12, y = 0.5 }, faction = 2, isUndiscovered = false },
		{ name = "Astranaar, Ashenvale", position = { x = 0.9, y = 0.5 }, faction = 2, isUndiscovered = false },
	}
	local a = flightsSetup(nil, nodes)
	eq(a.where.text, "Stonetalon Peak - fly to Astranaar", "the shorter legs and InFlight's times")
	-- the start with the shorter legs measured slow, the other fast
	HaploBoxDB.flightBase = { ["Stonetalon Peak, Stonetalon Mountains > Astranaar, Ashenvale"] = 500,
		["Auberdine, Darkshore > Astranaar, Ashenvale"] = 30 }
	stand(1429, 0.3, 0.75)   -- 250 yards on: the choice is made again
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Auberdine - fly to Astranaar", "the 30 s route from the other start")
	HaploBoxDB.flightBase["Auberdine, Darkshore > Astranaar, Ashenvale"] = 600
	stand(1429, 0.3, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Map 1432 (no known way)", "both slow: walk")
end)
