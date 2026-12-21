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

-- The player at world (-1000, -1500) on continent 0. Booty Bay's dock (map 1434) 300 yards
-- north of it; Ratchet's (map 1413) and the place (map 1431) on continent 1; Orgrimmar (map
-- 1454, where Teleport: Orgrimmar ends) on continent 1 too, nearer the place than Ratchet.
test("another continent: the arrow leads to the dock of a boat there, or names a teleport this toon knows", function()
	local worldOf = {
		[1431] = { 1, 0, 0, 0, -1000, -1000, 0 },
		[1434] = { 0, -700, -1500, 0, 0, 0, 0 },
		[1413] = { 1, 100, 0, 0, 0, 0, 0 },
	}
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = worldOf })
	-- the dock's zone is another than the player's and no crossing into it is known yet
	eq(a.where.text, "Booty Bay - boat to Ratchet (no known way)", "the dock and the boat")
	eq(HB.GuideArrow.NextMove(), "Booty Bay - boat to Ratchet (no known way)", "the guide window's next move")
	eq(a.distance.text, "300 yd", "the distance to the dock")
	assert(a.icon:IsShown() and near(a.icon.rotation, 0), "pointing at the dock, north")
	W.known = { [3567] = true }
	worldOf[1454] = { 1, 100, 100, 0, 0, 0, 0 }
	tick()
	eq(a.distance.text, HB.SpellName(3567) or "teleport", "a teleport that ends nearer beats the boat")
	eq(a.icon:IsShown(), false, "no direction for a teleport")
	eq(HB.GuideArrow.NextMove(), a.distance.text, "the guide window names it")
	W.known = nil
	worldOf[1431] = { 2, 0, 0, 0, -1000, -1000, 0 }   -- the place on a continent no ship reaches
	tick()
	eq(a.distance.text, "another continent", "no way there: as before")
end)

test("a team Mage's portals: sent in its stats when it learns one, offered by the arrow on another continent", function()
	local worldOf = { [1431] = { 1, 0, 0, 0, -1000, -1000, 0 }, [1454] = { 1, 100, 100, 0, 0, 0, 0 } }
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = worldOf })
	eq(a.distance.text, "another continent", "no way yet")
	party("Elya", "Nyra")
	W.known = { [11417] = true }   -- Portal: Orgrimmar, the sixth portal: bit 32
	fire("SPELLS_CHANGED")
	advance(2)
	local sent = sentMatching("^S|")
	assert(#sent > 0 and sent[#sent].msg:find("|32|%d*$"), "my portals in my stats: " .. tostring(sent[#sent] and sent[#sent].msg))
	W.known = nil
	addon("Elya", "S|" .. ("|"):rep(15) .. "32")
	tick()
	eq(a.distance.text, (HB.SpellName(11417) or "portal") .. " from Elya", "Elya's portal")
	addon("Elya", "S|" .. ("|"):rep(15) .. "64")
	tick()
	eq(a.distance.text, "another continent", "a bit beyond the portals names none")
end)

test("on this continent a teleport is named only when it beats walking straight", function()
	-- the place 1800 yards south (about 260 s on foot); Orgrimmar (map 1454) beside it
	local worldOf = { [1454] = { 0, -2800, -1500, 0, 0, 0, 0 } }
	local a = setup({ place = { map = 1429, x = 0.5, y = 0.95 }, worldOf = worldOf })
	W.map.h = 4000
	tick()
	eq(a.distance.text, "1800 yd", "walking: no teleport known")
	W.known = { [3567] = true }
	tick()
	eq(a.distance.text, HB.SpellName(3567) or "teleport", "the teleport beats the walk")
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = { map = 1429, x = 0.5, y = 0.55 } } } end
	worldOf[1454] = { 0, -2200, -1500, 0, 0, 0, 0 }   -- at the place: 10 s against 29 s on foot
	tick()
	eq(a.distance.text, "200 yd", "a short walk is kept unless the teleport saves more than half a minute")
	W.known = nil
end)

test("another continent: a ship of the other side is not taken", function()
	-- Menethil Harbor's dock (map 1437) 300 yards north; Theramore's (map 1445) on continent 1
	local worldOf = {
		[1431] = { 1, 0, 0, 0, -1000, -1000, 0 },
		[1437] = { 0, -700, -1500, 0, 0, 0, 0 },
		[1445] = { 1, 100, 0, 0, 0, 0, 0 },
	}
	W.faction = "Horde"
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = worldOf })
	eq(a.distance.text, "another continent", "the Alliance boat is left out")
	W.faction = "Alliance"
	tick()
	eq(a.where.text, "Menethil Harbor - boat to Theramore (no known way)", "taken by the Alliance")
end)

test("an island: its boat is taken though walking straight looks shorter", function()
	-- Auberdine's dock for Rut'theran (map 1439) 300 yards north; the place on Teldrassil (map
	-- 1438) 200 yards off, across the water
	local worldOf = {
		[1439] = { 0, -700, -1500, 0, 0, 0, 0 },
		[1438] = { 0, -1000, -1300, 0, 0, 0, 0 },
	}
	W.faction = "Alliance"
	local a = setup({ place = { map = 1438, x = 0.5, y = 0.5 }, worldOf = worldOf })
	eq(a.where.text, "Auberdine - boat to Rut'theran Village (no known way)", "the boat to the island")
	eq(a.distance.text, "300 yd", "the distance to the dock")
	W.map.id = 1438
	tick()
	assert(a.distance.text ~= "300 yd" and not tostring(a.where.text):find("boat"), "on the island already: no boat")
	W.map.id = 1429
	W.known, worldOf[1450] = { [18960] = true }, { 0, -1000, -1350, 0, 0, 0, 0 }   -- Teleport: Moonglade, by the place
	tick()
	eq(a.where.text, "Auberdine - boat to Rut'theran Village (no known way)", "a teleport off the island does not reach it: the boat")
	W.known = nil
	W.faction = "Horde"
	tick()
	eq(a.distance.text, "200 yd", "no boat of this side: straight on")
end)

test("on a taxi the flight steers, though a teleport or boat would lead on", function()
	local worldOf = { [1431] = { 1, 0, 0, 0, -1000, -1000, 0 }, [1454] = { 1, 100, 100, 0, 0, 0, 0 } }
	W.known = { [3567] = true }
	local a = setup({ place = { map = 1431, x = 0.5, y = 0.5 }, worldOf = worldOf })
	eq(a.distance.text, HB.SpellName(3567) or "teleport", "on the ground: the teleport")
	W.onTaxi = true
	tick()
	eq(a.where.text, "flying", "the flight")
	eq(a.distance.text, "another continent", "the place on another continent")
	eq(HB.GuideArrow.NextMove(), nil, "no move named while flying")
	local left = HB.Flights.Left
	HB.Flights.Left = function() return 61 end
	tick()
	eq(a.distance.text, "another continent 1:01", "and the flight's known time left")
	HB.Flights.Left = left
	W.onTaxi, W.known = false, nil
end)

test("the time to get there: at the speed moving, else the speed it would run at; none when the client hides it", function()
	local speeds = { 0, 7 }
	GetUnitSpeed = function(u) if u == "player" then return speeds[1], speeds[2] end end
	local a = setup()   -- 200 yards ahead
	eq(a.distance.text, "200 yd 0:29", "standing: at running speed, whole seconds rounded up")
	speeds = { 14, 7 }
	tick()
	eq(a.distance.text, "200 yd 0:15", "moving: at the current speed")
	speeds = { 0, 1 }
	tick()
	eq(a.distance.text, "200 yd 3:20", "minutes")
	speeds = { 7, 7 }
	local map = W.map
	W.map = nil
	tick()
	eq(a.distance.text, "?", "no position: no distance and no time")
	W.map = map
	speeds = { 0, 1 }
	W.secrets = { [1] = true }
	tick()
	eq(a.distance.text, "200 yd", "a speed the client keeps secret: no time")
	W.secrets = nil
	GetUnitSpeed = function() error("refused") end
	tick()
	eq(a.distance.text, "200 yd", "a refused read: no time")
	GetUnitSpeed = nil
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
	eq(a.where.text, "Map 1429 (no known way)", "no name known: the zone")
	HB.QuestDB.Name = function(kind, id) return kind == "npc" and id == 7 and "Marshal Dughan" or nil end
	tick()
	eq(a.where.text, "Marshal Dughan (no known way)", "the NPC")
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
	local speed = W.speed
	W.speed = speed or 20   -- yards a second while sampled: the test steps are up to 20 yards
	advance(1)
	select(3, HB.Test.GuideArrow()).fn()
	W.speed = speed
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
	HB.db.guideArrowPaths = false   -- the crossings and flights alone; the walked ways have their own tests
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

test("a crossing only where the player's own speed allows the step: no ride, drift or hidden speed", function()
	crossingsSetup()
	local speed = 0
	GetUnitSpeed = function(u) if u == "player" then return speed, 7 end end
	cross(0.5)
	eq(#known(), 0, "own speed 0 while moving 20 yards")
	advance(4)
	walk(1429, 0.999, 0.5)
	walk(1431, 0.001, 0.5)
	eq(#known(), 0, "standing with own speed 0, 2 yards of drift over the border")
	speed = 14
	W.secrets = { [14] = true }
	cross(0.5)
	eq(#known(), 0, "a hidden speed")
	W.secrets = nil
	cross(0.5)
	eq(#known(), 1, "at 14 yards a second 20 yards is a step")
	advance(4)
	walk(1429, 0.99, 0.6)
	fire("LOADING_SCREEN_DISABLED")
	walk(1431, 0.01, 0.6)
	eq(#known(), 1, "a loading screen between")
	GetUnitSpeed = nil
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
	W.speed = 40   -- a 50-yard step in a second
	walk(1429, 0.96, 0.5)   -- 40 yards before the border
	walk(1431, 0.01, 0.5)   -- 10 yards after
	W.speed = nil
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

test("a far flight master: its flight is taken whenever it is quicker, however far the walk to it", function()
	local a = flightsSetup({ map = 1432, x = 0.85, y = 0.5 }, {
		{ name = "Auberdine, Darkshore", position = { x = 0.2625, y = 0.5 }, faction = 2, isUndiscovered = false },
		{ name = "Astranaar, Ashenvale", position = { x = 0.95, y = 0.5 }, faction = 2, isUndiscovered = false },
	})
	-- wider zones: 1429 is 2000 yards across from 0 east, 1432 from 6000 east, the continent 8000
	W.worldOf = { [1429] = { 0, 0, 0, 0, -2000, -1000, 0 }, [1432] = { 0, 0, -6000, 0, -2000, -1000, 0 },
		[1414] = { 0, 0, 0, 0, -8000, -1000, 0 } }
	stand(1429, 0, 0.5)   -- 2100 yards from Auberdine, 7700 from the place
	HB.Notify("GuideChanged")
	eq(a.where.text, "Auberdine - fly to Astranaar", "300 s to the master, 178 s flying, 30 s taking it: quicker than 1100 s on foot")
	eq(a.distance.text, "2100 yd", "the distance to the flight master")
end)

test("flying over the place: no arrival check, the flight steers", function()
	local a = flightsSetup()
	W.onTaxi = true
	stand(1432, 0.7, 0.5)
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "flying", "")
	eq(a.distance.text, "0 yd", "no flight time known: the distance only")
	eq(a.icon:IsShown(), false, "no check while flying")
	local left = HB.Flights.Left
	HB.Flights.Left = function() return 61.2 end
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.distance.text, "0 yd 1:02", "the flight's own time left, not the distance at a speed")
	HB.Flights.Left = left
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

-- ---------------------------------------------------------------- walked ways inside a zone

-- one zone, 1429, 1000 yards across; the place in it at 0.5, 0.9 (900 yards south of the top);
-- the player starts in the far south-west corner, so the first stand elsewhere works the way out
local function pathsSetup(place)
	W.worldOf = WORLDS
	stand(1429, 0.0, 0.99)
	login({ modules = { guides = true, guidearrow = true } }, standardTeam("Haplo"))
	advance(4)
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Wolves" }, quests = { 1 }, place = place or { map = 1429, x = 0.5, y = 0.9 } } } end
	HB.Notify("GuideChanged")
	return (HB.Test.GuideArrow())
end
local function zonePoints() local z = (HaploBoxDB.guidePaths or {})[1429] return z and z.pts or {} end
-- a walk through the given map positions in 1429, a sample a second
local function walkThrough(list)
	for _, p in ipairs(list) do walk(1429, p[1], p[2]) end
end
-- a walk from a to b in steps of 'step' (map units, 0.01 = 10 yards)
local function line(ax, ay, bx, by, step)
	local out, n = {}, math.max(1, math.floor(math.max(math.abs(bx - ax), math.abs(by - ay)) / step + 0.5))
	for i = 0, n do out[#out + 1] = { ax + (bx - ax) * i / n, ay + (by - ay) * i / n } end
	return out
end
local function beat() select(2, HB.Test.GuideArrow()).fn() end

test("ways: points on foot only, 10 yards apart, a break starts a new walk", function()
	pathsSetup()
	walkThrough({ { 0.1, 0.1 }, { 0.103, 0.1 }, { 0.11, 0.1 }, { 0.12, 0.1 } })
	eq(#zonePoints(), 9, "3 yards on: no point; 10 yards on: points")
	W.swimming = true
	walk(1429, 0.13, 0.1)
	W.swimming = false
	eq(#zonePoints(), 9, "swimming: nothing")
	local function lastWalk() local pts = zonePoints() return pts[#pts] end
	local first = lastWalk()
	walk(1429, 0.14, 0.1)
	eq(lastWalk(), first, "the first sample after the swim: no walk yet")
	walk(1429, 0.15, 0.1)
	local afterSwim = lastWalk()
	eq(afterSwim ~= first, true, "after the swim: a new walk")
	walk(1429, 0.21, 0.1)   -- 60 yards in a second: a new walk again, from the next step
	walk(1429, 0.22, 0.1)
	local afterJump = lastWalk()
	eq(afterJump ~= afterSwim, true, "a jump: a new walk")
	advance(5)
	walk(1429, 0.23, 0.1)
	walk(1429, 0.24, 0.1)
	eq(lastWalk() ~= afterJump, true, "after a pause: a new walk")
end)

test("ways: standing still drifting no walk; a stop inside a walk keeps it", function()
	pathsSetup()
	W.speed = 0
	for i = 0, 8 do walk(1429, 0.4 + i * 0.002, 0.5) end   -- 2 yards a second with own speed 0: a ride
	eq(#zonePoints(), 0, "no walk from drift")
	W.speed = nil
	walkThrough({ { 0.5, 0.5 }, { 0.51, 0.5 } })
	local before = #zonePoints()
	W.speed = 0
	walk(1429, 0.51, 0.5)   -- a stop on the spot
	walk(1429, 0.51, 0.5)
	W.speed = nil
	walk(1429, 0.52, 0.5)
	local pts = zonePoints()
	eq(#pts, before + 3, "on along the same walk")
	eq(pts[#pts], pts[3], "one walk")
	fire("PLAYER_DEAD")
	walk(1429, 0.53, 0.5)
	walk(1429, 0.54, 0.5)
	eq(zonePoints()[#zonePoints()] ~= pts[3], true, "a death between: a new walk")
end)

test("ways: at most 800 points a zone, the oldest go", function()
	pathsSetup()
	for i = 0, 809 do walk(1429, (i % 90) / 100, 0.1 + math.floor(i / 90) / 50) end
	local pts = zonePoints()
	eq(#pts, 2400, "capped")
	eq(pts[1] ~= 0, true, "the first points are gone")
end)

test("ways: around a wall along the walked way, even when much longer than straight", function()
	local a = pathsSetup({ map = 1429, x = 0.5, y = 0.6 })
	-- walked from 0.5,0.1 east round the wall to 0.5,0.6: 300 east, 500 south, 300 west
	walkThrough(line(0.5, 0.1, 0.8, 0.1, 0.01))
	walkThrough(line(0.8, 0.11, 0.8, 0.6, 0.01))
	walkThrough(line(0.79, 0.6, 0.5, 0.6, 0.01))
	beat()   -- at the place
	stand(1429, 0.5, 0.1)   -- back at the start: 500 yards on, the way is worked out again
	W.facing = 3 * math.pi / 2   -- east
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429", "a known way: no mark")
	eq(a.distance.text, "500 yd", "the distance is to the place")
	assert(math.abs(a.icon.rotation) < 0.2, "along the way east, not straight south: " .. a.icon.rotation)
	stand(1429, 0.8, 0.3)   -- on the way south
	W.facing = math.pi   -- south
	beat()
	assert(math.abs(a.icon.rotation) < 0.2, "on along the way: " .. a.icon.rotation)
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Back" }, quests = { 2 }, place = { map = 1429, x = 0.5, y = 0.1 } } } end
	stand(1429, 0.5, 0.6)
	W.facing = 3 * math.pi / 2   -- east
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429", "the same walk backwards")
	assert(math.abs(a.icon.rotation) < 0.2, "east along it: " .. a.icon.rotation)
end)

test("ways: walks are never joined: beside a wall or crossing on another level", function()
	local a = pathsSetup({ map = 1429, x = 0.5, y = 0.6 })
	walkThrough(line(0.1, 0.1, 0.5, 0.1, 0.01))   -- north of the wall, to 0.5,0.1
	advance(5)
	walkThrough(line(0.5, 0.108, 0.5, 0.6, 0.01))   -- 8 yards south of it, another walk to the place
	advance(5)
	walkThrough(line(0.3, 0.0, 0.3, 0.3, 0.01))   -- a bridge over the first walk
	stand(1429, 0.1, 0.1)
	W.facing = 3 * math.pi / 2
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429 (no known way)", "no one walk links them: straight, marked")
	stand(1429, 0.3, 0.0)
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429 (no known way)", "not over the bridge either")
end)

test("ways: no arrival at a point of the way; nothing walked yet is said; the switch", function()
	local a = pathsSetup({ map = 1429, x = 0.5, y = 0.3 })
	stand(1429, 0.5, 0.1)
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429 (no known way)", "nothing walked yet: straight, and it says so")
	walkThrough(line(0.5, 0.1, 0.5, 0.3, 0.01))
	stand(1429, 0.5, 0.1)
	HB.Notify("GuideChanged")
	eq(a.icon.atlas, "Navigation-Tracked-Arrow", "at a point of the way: no check")
	HB.db.guideArrowPaths = false
	advance(4)
	walkThrough(line(0.6, 0.1, 0.6, 0.3, 0.01))
	local count = #zonePoints()
	walk(1429, 0.7, 0.3)
	eq(#zonePoints(), count, "off: nothing recorded")
	SlashCmdList.HAPLOBOX("guidearrow forget")
	eq(HaploBoxDB.guidePaths, nil, "forgotten")
end)

test("ways belong to the account: a profile reset keeps them", function()
	pathsSetup()
	walkThrough(line(0.1, 0.1, 0.2, 0.1, 0.01))
	local n = #zonePoints()
	HB.Profiles.Reset("Default")
	advance(1)
	eq(#zonePoints(), n, "kept")
end)

test("ways: a hairpin: on along the way, not across to its other side, also when worked out again", function()
	local a = pathsSetup({ map = 1429, x = 0.512, y = 0.0 })
	-- from 0.45,0.1 east 50 yards, south 300, 12 east, north 400 to the place
	walkThrough(line(0.45, 0.1, 0.5, 0.1, 0.01))
	walkThrough(line(0.5, 0.11, 0.5, 0.4, 0.01))
	walkThrough({ { 0.512, 0.4 } })
	walkThrough(line(0.512, 0.39, 0.512, 0.0, 0.01))
	stand(1429, 0.45, 0.1)
	W.facing = 3 * math.pi / 2   -- east
	HB.Notify("GuideChanged")
	assert(math.abs(a.icon.rotation) < 0.2, "east along the way: " .. a.icon.rotation)
	for i = 1, 5 do stand(1429, 0.45 + i / 100, 0.1) beat() end
	W.facing = math.pi   -- south
	beat()
	assert(math.abs(a.icon.rotation) < 0.2, "south along the way: " .. a.icon.rotation)
	for i = 1, 17 do stand(1429, 0.5, 0.1 + i / 100) beat() end   -- 170 yards on
	assert(math.abs(a.icon.rotation) < 0.2, "still south, the other side 12 yards off: " .. a.icon.rotation)
	for i = 18, 22 do stand(1429, 0.5, 0.1 + i / 100) beat() end   -- past 200 yards: worked out again
	assert(math.abs(a.icon.rotation) < 0.2, "south on the same walk: " .. a.icon.rotation)
	eq(a.icon.atlas, "Navigation-Tracked-Arrow", "")
end)

test("ways: no check near the place while the way still leads on", function()
	local a = pathsSetup({ map = 1429, x = 0.6, y = 0.0 })
	walkThrough(line(0.5, 0.0, 0.5, 0.3, 0.01))
	walkThrough(line(0.51, 0.3, 0.6, 0.3, 0.01))
	walkThrough(line(0.6, 0.29, 0.6, 0.0, 0.01))
	stand(1429, 0.5, 0.0)
	HB.Notify("GuideChanged")
	stand(1429, 0.592, 0.0)   -- 8 yards from the place across the wall, the way not walked
	beat()
	eq(a.distance.text, "8 yd", "")
	eq(a.icon.atlas, "Navigation-Tracked-Arrow", "no check: the way leads on")
end)

test("forget between two steps over a border learns no crossing from before it", function()
	crossingsSetup()
	advance(4)
	walk(1429, 0.99, 0.5)
	SlashCmdList.HAPLOBOX("guidearrow forget")
	walk(1431, 0.01, 0.5)
	eq(#known(), 0, "nothing learned")
end)

test("ways: a way walked just now is followed at once, also within the distance that works the way out again", function()
	local a = pathsSetup({ map = 1429, x = 0.5, y = 0.2 })
	stand(1429, 0.5, 0.1)
	W.facing = 3 * math.pi / 2   -- east
	HB.Notify("GuideChanged")
	eq(a.where.text, "Map 1429 (no known way)", "nothing walked: straight south")
	-- a U from the start: 40 east, 100 south, 40 west to the place, all within 200 yards
	walkThrough(line(0.5, 0.1, 0.54, 0.1, 0.01))
	walkThrough(line(0.54, 0.11, 0.54, 0.2, 0.01))
	walkThrough(line(0.53, 0.2, 0.5, 0.2, 0.01))
	stand(1429, 0.5, 0.1)
	beat()
	assert(math.abs(a.icon.rotation) < 0.2, "east along the new way: " .. a.icon.rotation)
end)

test("hide and show without a reload: the toggle, /hb guidearrow, the switch and a profile switch", function()
	local a = setup()
	assert(a:IsShown() and select(2, HB.Test.GuideArrow()), "shown and ticking")
	HB.GuideArrow.Toggle()
	eq(a:IsShown(), false, "hidden at once")
	eq(select(2, HB.Test.GuideArrow()), nil, "no timer while hidden")
	eq(HB.db.guideArrowShown, false, "kept")
	eq(printedMatching("guide arrow hidden"), 1, "said so")
	HB.Notify("GuideChanged")
	eq(a:IsShown(), false, "a new step keeps it hidden")
	SlashCmdList.HAPLOBOX("guidearrow")
	assert(a:IsShown() and select(2, HB.Test.GuideArrow()), "/hb guidearrow shows it again")
	HB.SetOption("guideArrowShown", false)
	eq(a:IsShown(), false, "the switch hides it")
	local first = HB.Profiles.Active()
	HB.Profiles.New("Shown", first)
	HB.Profiles.Pick("Shown")
	HB.SetOption("guideArrowShown", true)
	eq(a:IsShown(), true, "shown in the new profile")
	HB.Profiles.Pick(first)
	eq(a:IsShown(), false, "a profile where it is hidden")
	HB.Profiles.Pick("Shown")
	eq(a:IsShown(), true, "a profile where it is shown")
end)

test("the toggle needs the Guides part", function()
	login({ modules = { guides = false, guidearrow = true } }, standardTeam("Haplo"))
	HB.GuideArrow.Toggle()
	eq(printedMatching("needs the Guides and Guide arrow parts"), 1, "told")
	eq(HB.db.guideArrowShown, true, "nothing changed")
end)

test("a sample on foot keeps one table for the last sample", function()
	setup()
	local sampler = select(3, HB.Test.GuideArrow())
	HB.db.guideArrowPaths = false   -- no walk recorded: the sample alone
	local onFoot = allocatedKB(sampler.fn, 500)
	local flying = IsFlying
	IsFlying = function() return true end
	local off = allocatedKB(sampler.fn, 500)
	IsFlying = flying
	eq(onFoot - off < 1, true, "on foot: " .. onFoot .. " KB against " .. off)
end)

-- ---------------------------------------------------------------- the walk graph

-- setup()'s player at world (-1000, -1500), cell -50:-75; the place 200 yards north at
-- (-800, -1500), cell -40:-75. The walked way: 5 cells west, 10 north, 5 back east.
local DAY = math.floor(time() / 86400)
local L_WAY = { cellRun({ -50, -75 }, { -50, -70 }), cellRun({ -50, -70 }, { -40, -70 }), cellRun({ -40, -70 }, { -40, -75 }) }
local function walkedRecords(walks)
	local cells = {}
	for key, mask in pairs(walkedCells(walks)) do cells[key] = mask + 256 + 65536 * DAY end
	HaploBoxDB.guideRecords = { v = 1, builds = { "1.60.1.71542" }, quests = {}, npcs = {}, objects = {}, cells = { [0] = cells } }
end
local CORNER = HB.MinimapMath.TurnTo(-1000, -1500, -990, -1390, 0)   -- the first corner's cell centre, facing north
local function graphSetup(walks)
	local a = setup()
	walkedRecords(walks or L_WAY)
	tick()
	return a
end

test("graph: the arrow leads along the walked way, corner by corner, not straight", function()
	local a = graphSetup()
	assert(near(a.icon.rotation, CORNER), "west first, to the corner: " .. a.icon.rotation)
	eq(a.distance.text, "200 yd", "the distance is still to the place")
	eq(HB.GuideArrow.NextMove(), nil, "on walked ground: no remark")
	W.map.x = 1400 / 3000   -- at the first corner
	tick()
	assert(near(a.icon.rotation, HB.MinimapMath.TurnTo(-1000, -1400, -790, -1390, 0)), "then north, to the next corner: " .. a.icon.rotation)
end)

test("graph: ground no toon walked between the player and the way is named", function()
	local a = setup()
	W.map.x = 1525 / 3000   -- 25 yards east of the start: 36 yards from the way's first cell
	walkedRecords(L_WAY)
	tick()
	eq(HB.GuideArrow.NextMove(), "straight (off walked ground)", "to the walked way")
	assert(a.where.text:find("(off walked ground)", 1, true), a.where.text)
	W.map.x = 0.5
	tick()
	eq(HB.GuideArrow.NextMove(), nil, "on it now")
end)

test("graph: the switch off leads straight; records replaced or pruned drop the way at once", function()
	local a = graphSetup()
	assert(near(a.icon.rotation, CORNER), "along the way")
	HB.SetOption("guideArrowPaths", false)
	tick()
	assert(near(a.icon.rotation, 0), "switched off: straight")
	HB.SetOption("guideArrowPaths", true)
	tick()
	assert(near(a.icon.rotation, CORNER), "on again: the way")
	HaploBoxDB.guideRecords = nil   -- replaced (a forget, another version)
	tick()
	assert(near(a.icon.rotation, 0), "no records: straight")
	walkedRecords(L_WAY)
	tick()
	local walked = HB.GuideRecords.Walked
	HB.GuideRecords.Walked = function() return 5, 1 end   -- a prune
	HaploBoxDB.guideRecords.cells[0]["-50:-73"] = nil
	tick()
	assert(near(a.icon.rotation, 0), "the pruned way is dropped: no way left, straight")
	HB.GuideRecords.Walked = walked
end)

-- a 141 x 141 solid grid of walked cells around the player: the way across it is a long search
local function bigGrid()
	local grid = {}
	for ax = -120, 20 do grid[#grid + 1] = cellRun({ ax, -75 }, { ax, 65 }) end
	grid[#grid + 1] = cellRun({ -120, -75 }, { 20, -75 })
	grid[#grid + 1] = cellRun({ 20, -75 }, { -120, -75 })
	return grid
end

test("graph: a long search runs a slice a beat; the arrow points straight until it ends, then the same way", function()
	local a = setup({ place = { map = 1429, x = 0.5 - 2800 / 3000, y = 0.5 - 400 / 2000 } })   -- 2800 west, 400 north
	local t = 0
	W.clock = function() t = t + 1 return t end   -- each reading a millisecond on: three readings a beat
	walkedRecords(bigGrid())
	local beats = 0
	repeat
		tick()
		beats = beats + 1
	until HB.GuideArrow.NextMove() ~= nil or beats > 2000 or not near(a.icon.rotation, math.atan2(2800, 400))
	assert(beats > 3, "it took several beats: " .. beats)
	W.clock = nil
	local whole = HB.WalkGraph.Travel(0, -1000, -1500, -600, 1300, {})
	local p = whole.legs[1].way.points[2]
	assert(near(a.icon.rotation, HB.MinimapMath.TurnTo(-1000, -1500, p.x, p.y, 0)), "the way an unsliced search finds")
end)

test("graph: steady recording lets a long search end; its way is used", function()
	local a = setup({ place = { map = 1429, x = 0.5 - 2800 / 3000, y = 0.5 - 400 / 2000 } })
	local t = 0
	W.clock = function() t = t + 1 return t end
	walkedRecords(bigGrid())
	local walked, n = HB.GuideRecords.Walked, 0
	HB.GuideRecords.Walked = function() return n, 0 end
	local beats = 0
	repeat
		n = n + 1   -- a new cell every beat
		tick()
		beats = beats + 1
	until not near(a.icon.rotation, math.atan2(2800, 400)) or beats > 2000
	assert(beats > 3 and beats <= 2000, "ended in " .. beats .. " beats")
	HB.GuideRecords.Walked, W.clock = walked, nil
end)

test("graph: a beat's slice of a long search, timed", function()
	setup({ place = { map = 1429, x = 0.5 - 2800 / 3000, y = 0.5 - 400 / 2000 } })
	walkedRecords(bigGrid())
	local most, beats = 0, 0
	repeat
		local t0 = debugprofilestop()
		tick()
		most = math.max(most, debugprofilestop() - t0)
		beats = beats + 1
	until beats > 500 or not near(select(1, HB.Test.GuideArrow()).icon.rotation, math.atan2(2800, 400))
	print(("guide arrow: the 20,000-cell way in %d beats, at most %.1f ms a beat (test runner, not the game)"):format(beats, most))
end)

test("graph: a way walked while standing still is taken up at once", function()
	local a = graphSetup({})
	eq(HB.GuideArrow.NextMove(), "straight (no known way)", "no walked ground: straight, and it says so")
	local walked = HB.GuideRecords.Walked
	HB.GuideRecords.Walked = function() return 1, 0 end
	for key, v in pairs(walkedCells(L_WAY)) do HaploBoxDB.guideRecords.cells[0][key] = v + 256 + 65536 * DAY end
	tick()
	assert(near(a.icon.rotation, CORNER), "the new way: " .. a.icon.rotation)
	HB.GuideRecords.Walked = walked
end)

test("graph: cells walked during a long search are taken up by the next one", function()
	-- the place 3,200 yards west and 400 north: past the grid's west edge, so no way at first
	local a = setup({ place = { map = 1429, x = 0.5 - 3200 / 3000, y = 0.5 - 400 / 2000 } })
	local t = 0
	W.clock = function() t = t + 1 return t end
	walkedRecords(bigGrid())
	local walked, n = HB.GuideRecords.Walked, 1
	HB.GuideRecords.Walked = function() return n, 0 end
	tick()
	tick()
	for key, v in pairs(walkedCells({ cellRun({ -30, 65 }, { -30, 85 }) })) do   -- on west to the place
		local cells = HaploBoxDB.guideRecords.cells[0]
		cells[key] = (cells[key] or (256 + 65536 * DAY)) - (cells[key] or 0) % 256 + v
	end
	n = 2
	local beats = 0
	repeat
		tick()
		beats = beats + 1
	until HB.GuideArrow.NextMove() == "straight (no known way)" or beats > 2000
	eq(HB.GuideArrow.NextMove(), "straight (no known way)", "the search begun before them ends without them")
	repeat
		tick()
		beats = beats + 1
	until HB.GuideArrow.NextMove() ~= "straight (no known way)" or beats > 4000
	assert(beats <= 4000, "the next search")
	assert(not near(a.icon.rotation, HB.MinimapMath.TurnTo(-1000, -1500, -600, 1700, 0)), "along the new cells, not straight")
	HB.GuideRecords.Walked, W.clock = walked, nil
end)

test("graph: a search past its cap says there is no known way; standing at the place, nothing to say", function()
	local grid = {}
	for ax = -120, 30 do grid[#grid + 1] = cellRun({ ax, -75 }, { ax, 75 }) end   -- 151 x 151: past 20,000 cells
	grid[#grid + 1] = cellRun({ -120, -75 }, { 30, -75 })
	grid[#grid + 1] = { { 100, 100 } }   -- an island where the place is
	setup({ place = { map = 1429, x = 0.5 - 3510 / 3000, y = 0.5 - 3010 / 2000 } })
	walkedRecords(grid)
	local beats = 0
	repeat
		tick()
		beats = beats + 1
	until HB.GuideArrow.NextMove() ~= nil or beats > 500
	eq(HB.GuideArrow.NextMove(), "straight (no known way)", "limit")
	local a = setup({ place = { map = 1429, x = 0.5, y = 0.5 } })
	eq(HB.GuideArrow.NextMove(), nil, "there")
	eq(a.icon.atlas, "common-icon-checkmark", "the check")
end)
