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
