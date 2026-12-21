-- The walk graph: ways over the cells the toons walked, on continent 0 (world yards; a cell
-- is 20 yards, cell ax:ay spans ax * 20 to ax * 20 + 20 in world x and the same in y).

local DAY = math.floor(time() / 86400)

-- logs in with own walks (saved records, as the recorder writes them) and shipped ones
local function start(own, shipped)
	local cells = {}
	for key, mask in pairs(walkedCells(own or {})) do cells[key] = mask + 256 + 65536 * DAY end
	ownFacts({ quests = {}, npcs = {}, objects = {}, items = {}, walks = shipped and { [0] = walkedCells(shipped) } or {} })
	login({ guideRecords = { v = 1, builds = { "1.60.1.71542" }, quests = {}, npcs = {}, objects = {}, cells = { [0] = cells } } },
		standardTeam("Haplo"))
end

local function mid(ax, ay) return ax * 20 + 10, ay * 20 + 10 end
local function way(a, b)
	local x, y = mid(a[1], a[2])
	local tx, ty = mid(b[1], b[2])
	return HB.WalkGraph.Way(0, x, y, tx, ty)
end
local function points(w)
	local out = {}
	for _, p in ipairs(w.points) do out[#out + 1] = (p.x - 10) / 20 .. ":" .. (p.y - 10) / 20 end
	return table.concat(out, " ")
end

test("walk graph: the way takes the walk through, not the farming loops beside it", function()
	local loopA = { { 0, 3 }, { 1, 3 }, { 2, 4 }, { 2, 5 }, { 1, 6 }, { 0, 6 } }   -- off the road and back
	local loopB = { { 0, 12 }, { -1, 12 }, { -2, 13 }, { -2, 14 }, { -2, 15 }, { -1, 16 }, { 0, 16 }, { 1, 15 }, { 1, 14 }, { 1, 13 }, { 0, 12 } }
	start({ cellRun({ 0, 0 }, { 0, 20 }), loopA, loopB })
	local w = way({ 0, 0 }, { 0, 20 })
	eq(points(w), "0:0 0:20", "straight along the road: no turn")
	near(w.yards, 400, "twenty cells")
	eq(w.entry.yards, 0, "the start at its cell's centre")
	eq(w.exit.yards, 0, "and the goal")
end)

test("walk graph: a way turns where the walk turned; the legs to the cells are not walked", function()
	start({ cellRun({ 0, 0 }, { 0, 5 }), cellRun({ 0, 5 }, { 5, 5 }) })
	local w = HB.WalkGraph.Way(0, 3, 4, 111, 111)   -- 7 and 6 yards off the first cell's centre; the goal 1.4 off the last
	eq(points(w), "0:0 0:5 5:5", "the corner kept")
	near(w.yards, 200, "only the recorded cells")
	near(w.entry.yards, math.sqrt(49 + 36), "from the start to its cell")
	near(w.exit.yards, math.sqrt(2), "from the last cell to the goal")
	eq(w.entry.x .. ":" .. w.entry.y, "10:10", "the first cell's centre")
end)

test("walk graph: a step is walkable one way only; cells only both walked in are apart", function()
	start({ cellRun({ 0, 0 }, { 0, 5 }), { { 3, 0 } }, { { 3, 1 } } })
	assert(way({ 0, 0 }, { 0, 5 }), "the way it was walked")
	eq(select(2, way({ 0, 5 }, { 0, 0 })), "apart", "never back by inference")
	eq(select(2, way({ 3, 0 }, { 3, 1 })), "apart", "neighbours both walked in, no step between")
end)

test("walk graph: a place off walked ground is unknown", function()
	start({ cellRun({ 0, 0 }, { 0, 5 }) })
	eq(select(2, HB.WalkGraph.Way(0, 10, 10, 10, 200)), "unknown", "the goal 80 yards past the last cell")
	eq(select(2, HB.WalkGraph.Way(0, -60, 10, 10, 110)), "unknown", "the start too far from any")
	assert(HB.WalkGraph.Way(0, -25, 10, 10, 110), "within 40 yards of a cell's centre: joined there")
	eq(select(2, HB.WalkGraph.Way(1, 10, 10, 10, 110)), "unknown", "another continent's ground")
end)

test("walk graph: the team's shipped cells and the account's own join", function()
	start({ cellRun({ 0, 0 }, { 0, 3 }) }, { cellRun({ 0, 3 }, { 0, 6 }) })
	local w = way({ 0, 0 }, { 0, 6 })
	near(w.yards, 120, "own, then shipped")
end)

test("walk graph: a step into a cell no longer kept is no way", function()
	start({ cellRun({ 0, 0 }, { 0, 3 }) })
	HaploBoxDB.guideRecords.cells[0]["0:2"] = nil   -- gone before the graph is made
	eq(select(2, way({ 0, 0 }, { 0, 3 })), "apart", "the step into it leads nowhere")
end)

test("walk graph: damaged saved cells are no ground", function()
	start({ { { 1, 0 } } })
	local cells = HaploBoxDB.guideRecords.cells[0]
	cells["0:0"] = 4 + 256 * 9 + 65536 * DAY        -- north into 1:0, stamped with a build the account does not list
	cells["0:1"] = 4.5 + 256 + 65536 * DAY          -- not a whole number
	cells["-1:0"] = "4"
	eq(points(assert(way({ 0, 0 }, { 1, 0 }))), "1:0", "the damaged cell is no node: the start joins 1:0 straight")
	near(way({ 0, 0 }, { 1, 0 }).entry.yards, 20, "unwalked")
end)

test("walk graph: a cell number never stands for another cell", function()
	start({ cellRun({ 0, 0 }, { 2, 0 }), { { 524287, 0 }, { 524288, 0 } } })
	local cells = HaploBoxDB.guideRecords.cells[0]
	cells["2:0"] = cells["2:0"] + 4                 -- north, into 3:0, which nobody walked
	cells["2:2097152"] = 256 + 65536 * DAY          -- out of range: would pack as 3:0
	eq(way({ 0, 0 }, { 3, 0 }).exit.yards, 20, "no cell 3:0: the way ends at 2:0")
	assert(way({ 524287, 0 }, { 524287, 0 }), "the last cell in range kept")
	eq(select(2, way({ 524287, 0 }, { 524288, 0 })), "unknown", "a place past the range is on no ground")
	eq(select(2, HB.WalkGraph.Way(0, 0 / 0, 10, 10, 10)), "unknown", "a position that is no number")
end)

test("walk graph: the recorder's cap pruning drops a way's cells at the next search", function()
	ownFacts({ quests = {}, npcs = {}, objects = {}, items = {}, walks = {} })
	local old = {}
	for ay = 0, 8 do old[ay .. ":0"] = (ay < 8 and 16 or 0) + 256 + 65536 * (20 - ay) end   -- west along continent 1; 8:0 walked longest ago
	local fixed = {}
	for k, v in pairs(old) do fixed[k:gsub("^(%d+):0$", "0:%1")] = v end
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 1000, h = 1000 }
	W.speed = 7
	GetUnitSpeed = function(u) if u == "player" then return W.speed, 7 end end
	login({ modules = { guiderecorder = true },
		guideRecords = { v = 1, builds = { "1.60.1.71542" }, quests = {}, npcs = {}, objects = {}, cells = { [1] = fixed } } },
		standardTeam("Haplo"))
	HB.Test.GuideRecorderCaps.cells = 10
	advance(1)
	local w = assert(HB.WalkGraph.Way(1, 10, 10, 10, 170), "the way along continent 1, cached")
	eq(w.exit.yards, 0, "to the last cell")
	HB.Test.GuideRecorderSample()
	W.map.x = 0.51   -- a step on continent 0: two new cells, eleven in all; the two walked longest ago go
	advance(1)
	HB.Test.GuideRecorderSample()
	eq(HaploBoxDB.guideRecords.cells[1]["0:8"], nil, "pruned")
	w = HB.WalkGraph.Way(1, 10, 10, 10, 170)
	near(w.exit.yards, 40, "the old last cell is gone: the way ends two cells short")
end)

test("walk graph: a search that runs out of room says so, not apart", function()
	local grid = {}
	for ax = 0, 150 do grid[#grid + 1] = cellRun({ ax, 0 }, { ax, 150 }) end   -- east-west rows
	grid[#grid + 1] = cellRun({ 0, 0 }, { 150, 0 })                             -- and one north-south column
	grid[#grid + 1] = { { 0, 199 } }                                         -- an island
	start(grid, nil)
	eq(select(2, HB.WalkGraph.Way(0, 10, 10, 10, 3990)), "limit", "an island past 22,000 walked cells")
	start({ cellRun({ 0, 0 }, { 0, 5 }), { { 0, 200 } } })
	eq(select(2, way({ 0, 0 }, { 0, 200 })), "apart", "a small ground searched to its end")
end)

test("walk graph: a newly walked cell is in the next search", function()
	ownFacts({ quests = {}, npcs = {}, objects = {}, items = {}, walks = {} })
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 1000, h = 1000 }   -- world (-500, -500): cell -25:-25
	W.speed = 7
	GetUnitSpeed = function(u) if u == "player" then return W.speed, 7 end end
	login({ modules = { guiderecorder = true } }, standardTeam("Haplo"))
	advance(1)
	HB.Test.GuideRecorderSample()
	eq(select(2, HB.WalkGraph.Way(0, -490, -490, -490, -510)), "unknown", "nothing walked yet")
	W.map.x = 0.51   -- 10 yards east: into -25:-26
	advance(1)
	HB.Test.GuideRecorderSample()
	local w = HB.WalkGraph.Way(0, -490, -490, -490, -510)
	near(w.yards, 20, "the step just walked")
end)

test("walk graph: search time on 20,000 walked cells", function()
	local grid = {}
	for ax = 0, 140 do grid[#grid + 1] = cellRun({ ax, 0 }, { ax, 140 }) end
	grid[#grid + 1] = cellRun({ 0, 0 }, { 140, 0 })
	start(grid, nil)
	local t = os.clock()
	local w = way({ 0, 0 }, { 140, 140 })   -- down the one column, then along the last row
	print(("walk graph: %d yards found in %.1f ms (test runner, not the game)"):format(w.yards, (os.clock() - t) * 1000))
	near(w.yards, 140 * 20 + 140 * 20, "down the column and along the row")
end)

-- ---------------------------------------------------------------- travel with flights

-- flight masters A, B, C on continent 0 (Alliance legs in yards; measured whole routes in times)
local function flights(legs, times)
	HB.FlightData = { legs = { Alliance = legs }, times = { Alliance = {} } }
	HaploBoxDB.flightBase = times or {}
end
local NODES = { { name = "A", x = 10, y = 10 }, { name = "B", x = 3000, y = 10 }, { name = "C", x = 6000, y = 10 } }
local function kinds(t) local out = {} for _, leg in ipairs(t.legs) do out[#out + 1] = leg.kind end return table.concat(out, " ") end

test("travel: on foot when walking beats the flight", function()
	start({ cellRun({ 0, 0 }, { 0, 20 }) })
	flights({ A = { C = 6000 } })
	local t = HB.WalkGraph.Travel(0, 10, 10, 10, 410, NODES)
	eq(kinds(t), "walk", "400 yards on foot")
	near(t.seconds, 400 / 7, "at a run")
	eq(t.straight, nil, "along walked ground")
	assert(t.legs[1].way, "the graph's way")
end)

test("travel: a long way flies, by the stops the game takes, and says where it walks straight", function()
	start({})
	flights({ A = { B = 3000 }, B = { C = 3000 } })   -- no leg from A to C: through B
	local t = HB.WalkGraph.Travel(0, 0, 10, 6050, 10, NODES)
	eq(kinds(t), "walk fly walk", "walk, fly, walk")
	eq(table.concat(t.legs[2].stops, " > "), "A > B > C", "through B")
	near(t.legs[2].seconds, 2 * (100 + 2) + 30, "the legs, and taking the flight")
	near(t.seconds, 10 / 7 + t.legs[2].seconds + 50 / 7, "and the walks to and from the masters")
	eq(t.straight, true, "no walked ground: straight")
	eq(t.legs[1].why, "unknown", "the reason on the leg")
end)

test("travel: a flight's time is that of the route the game flies, a faster measured route aside", function()
	start({})
	flights({ A = { B = 900, C = 1800 }, B = { C = 1050 } }, { ["A > B > C"] = 10 })
	local t = HB.WalkGraph.Travel(0, 0, 10, 6050, 10, NODES)
	eq(table.concat(t.legs[2].stops, " > "), "A > C", "the game flies straight to C")
	near(t.legs[2].seconds, 60 + 2 + 30, "by its legs: the faster A > B > C is not this flight")
	HaploBoxDB.flightBase["A > C"] = 40
	near(HB.WalkGraph.Travel(0, 0, 10, 6050, 10, NODES).legs[2].seconds, 40 + 30, "its own measured time")
end)

test("travel: a flight with no usable time is no way; an unreadable speed factor is none", function()
	start({})
	flights({ A = { C = 3000 } }, { ["A > C"] = 0 })
	HB.Flights.Factor = function() error("no traits") end
	local t = HB.WalkGraph.Travel(0, 0, 10, 6050, 10, NODES)
	near(t.legs[2].seconds, 100 + 2 + 30, "a time of 0 is not used: the legs; factor 1")
	HB.Flights.RouteSeconds = function() return 0 end
	eq(kinds(HB.WalkGraph.Travel(0, 0, 10, 6050, 10, NODES)), "walk", "no flight time at all: on foot")
end)

test("travel: a short straight line that the walked ground goes far around loses to a flight", function()
	-- start and goal 400 yards apart; the ground between them walked only by a 5,000-yard detour
	local detour = { cellRun({ 0, 0 }, { 0, 125 }), cellRun({ 0, 125 }, { 20, 125 }), cellRun({ 20, 125 }, { 20, 0 }) }
	start(detour)
	flights({ A = { B = 1500 } })   -- 82 s with taking it: more than the straight walk's 57 s, costed first
	local nodes = { { name = "A", x = 10, y = 10 }, { name = "B", x = 410, y = 10 } }
	local t = HB.WalkGraph.Travel(0, 10, 10, 410, 10, nodes)
	eq(kinds(t), "walk fly walk", "the flight, though walking straight would be quicker")
	near(t.seconds, 50 + 2 + 30, "the flight alone: both masters where the walks start and end")
	start(detour)
	flights({})
	t = HB.WalkGraph.Travel(0, 10, 10, 410, 10, nodes)
	near(t.seconds, (125 * 20 * 2 + 20 * 20) / 7, "no flight: the walked detour, not the straight line")
end)

test("travel: a point to itself takes nothing, on walked ground or off it", function()
	start({ cellRun({ 0, 0 }, { 0, 3 }) })
	flights({ A = { C = 3000 } })
	local t = HB.WalkGraph.Travel(0, 3, 4, 3, 4, {})
	eq(t.seconds, 0, "on a walked cell, off its centre")
	eq(t.legs[1].way, nil, "no way")
	eq(t.legs[1].why, nil, "and no reason for none")
	eq(t.straight, nil, "nothing walked straight")
	eq(HB.WalkGraph.Travel(0, 900, 900, 900, 900, {}).seconds, 0, "off walked ground")
	local nodes = { { name = "A", x = 0, y = 10 }, { name = "C", x = 6050, y = 10 } }
	t = HB.WalkGraph.Travel(0, 0, 10, 6050, 10, nodes)   -- standing at A, the goal at C
	eq(kinds(t), "walk fly walk", "the flight")
	near(t.seconds, 100 + 2 + 30, "the flight alone: no walk to or from the masters")
end)

test("travel: the quickest of every master pair, costed in full, is the one found", function()
	-- one walked road 6,000 yards long, both ways; masters a few yards off it
	local road = { cellRun({ 0, 0 }, { 0, 300 }), cellRun({ 0, 300 }, { 0, 0 }) }
	start(road)
	local legs = { A = { B = 600, C = 3000 }, B = { C = 900, D = 100 }, D = { C = 200 } }
	-- the stops the game takes between each pair, by fewest leg seconds
	local routes = { { "A", "B" }, { "A", "B", "D" }, { "A", "B", "D", "C" }, { "B", "D" }, { "B", "D", "C" }, { "D", "C" } }
	local nodes = { { name = "A", x = 13, y = 1003 }, { name = "B", x = 4, y = 2507 }, { name = "C", x = 17, y = 5509 },
		{ name = "D", x = 9, y = 3205 } }
	local at = {}
	for _, n in ipairs(nodes) do at[n.name] = n end
	for _, measured in ipairs({ {}, { ["B > D > C"] = 1, ["A > B"] = 200 } }) do
		for _, goal in ipairs({ 600, 2600, 3300, 4000, 5900 }) do
			flights(legs, measured)
			local best, bestStops = HB.WalkGraph.Travel(0, 10, 10, 10, goal, {}).seconds, nil
			for _, stops in ipairs(routes) do
				local A, B = at[stops[1]], at[stops[#stops]]
				local s = HB.WalkGraph.Travel(0, 10, 10, A.x, A.y, {}).seconds + HB.Flights.RouteSeconds(stops) + 30
					+ HB.WalkGraph.Travel(0, B.x, B.y, 10, goal, {}).seconds
				if s < best then best, bestStops = s, table.concat(stops, " > ") end
			end
			local t = HB.WalkGraph.Travel(0, 10, 10, 10, goal, nodes)
			near(t.seconds, best, "to " .. goal)
			eq(t.legs[2] and table.concat(t.legs[2].stops, " > "), bestStops, "the same way to " .. goal)
		end
	end
end)

test("travel: the longest stretch between two pauses with many flight masters, timed", function()
	start({ cellRun({ 0, 0 }, { 0, 300 }) })
	local legs, nodes = {}, {}
	for i = 1, 40 do
		local name = "N" .. i
		nodes[i] = { name = name, x = 10 + (i % 3) * 7, y = i * 150 }
		legs[name] = {}
		for j = 1, 40 do if j ~= i and math.abs(j - i) <= 3 then legs[name]["N" .. j] = math.abs(j - i) * 150 end end
	end
	flights(legs)
	local last, most, pauses = os.clock(), 0, 0
	local t = HB.WalkGraph.Travel(0, 10, 10, 10, 6000, nodes, { pause = function()
		local now = os.clock()
		most, last, pauses = math.max(most, now - last), now, pauses + 1
	end })
	assert(t.seconds > 0, "a way")
	print(("walk graph: 40 masters, %d pauses, at most %.1f ms between two (test runner, not the game)"):format(pauses, most * 1000))
end)

test("travel: one search budget shared by many calls; spent, the walks are straight estimates", function()
	start({ cellRun({ 0, 0 }, { 0, 20 }) })
	local budget = { left = 25 }
	local t = HB.WalkGraph.Travel(0, 10, 10, 10, 410, {}, { budget = budget })
	assert(t.legs[1].way, "the first way within the budget")
	t = HB.WalkGraph.Travel(0, 10, 10, 10, 410, {}, { budget = budget })
	eq(t.legs[1].why, "limit", "the budget spent: no search")
	eq(budget.left, 0, "no cell counted past it")
	eq(t.straight, true, "a straight estimate")
	near(t.seconds, 400 / 7, "the straight line")
end)
