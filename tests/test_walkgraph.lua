-- The walk graph: ways over the cells the toons walked, on continent 0 (world yards; a cell
-- is 20 yards, cell ax:ay spans ax * 20 to ax * 20 + 20 in world x and the same in y).

local DAY = math.floor(time() / 86400)

-- records with these walks: each walk a list of cells { ax, ay } stepped through in order
local function cellsOf(walks)
	local cells = {}
	for _, walk in ipairs(walks) do
		for i, a in ipairs(walk) do
			local key = a[1] .. ":" .. a[2]
			cells[key] = cells[key] or 0
			local b = walk[i + 1]
			if b then
				local bit = HB.WalkGraph.DIRS[(b[1] - a[1]) .. ":" .. (b[2] - a[2])]
				if not HB.QuestDB.HasBit(cells[key], bit) then cells[key] = cells[key] + bit end
			end
		end
	end
	return cells
end

-- a straight run of cells from a to b (one row, column or diagonal)
local function run(a, b)
	local out, dx, dy = {}, b[1] - a[1], b[2] - a[2]
	local n = math.max(math.abs(dx), math.abs(dy))
	for i = 0, n do out[#out + 1] = { a[1] + (n > 0 and math.floor(dx / n * i) or 0), a[2] + (n > 0 and math.floor(dy / n * i) or 0) } end
	return out
end

-- logs in with own walks (saved records, as the recorder writes them) and shipped ones
local function start(own, shipped)
	local cells = {}
	for key, mask in pairs(cellsOf(own or {})) do cells[key] = mask + 256 + 65536 * DAY end
	ownFacts({ quests = {}, npcs = {}, objects = {}, items = {}, walks = shipped and { [0] = cellsOf(shipped) } or {} })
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
	start({ run({ 0, 0 }, { 0, 20 }), loopA, loopB })
	local w = way({ 0, 0 }, { 0, 20 })
	eq(points(w), "0:0 0:20", "straight along the road: no turn")
	near(w.yards, 400, "twenty cells")
	eq(w.entry.yards, 0, "the start at its cell's centre")
	eq(w.exit.yards, 0, "and the goal")
end)

test("walk graph: a way turns where the walk turned; the legs to the cells are not walked", function()
	start({ run({ 0, 0 }, { 0, 5 }), run({ 0, 5 }, { 5, 5 }) })
	local w = HB.WalkGraph.Way(0, 3, 4, 111, 111)   -- 7 and 6 yards off the first cell's centre; the goal 1.4 off the last
	eq(points(w), "0:0 0:5 5:5", "the corner kept")
	near(w.yards, 200, "only the recorded cells")
	near(w.entry.yards, math.sqrt(49 + 36), "from the start to its cell")
	near(w.exit.yards, math.sqrt(2), "from the last cell to the goal")
	eq(w.entry.x .. ":" .. w.entry.y, "10:10", "the first cell's centre")
end)

test("walk graph: a step is walkable one way only; cells only both walked in are apart", function()
	start({ run({ 0, 0 }, { 0, 5 }), { { 3, 0 } }, { { 3, 1 } } })
	assert(way({ 0, 0 }, { 0, 5 }), "the way it was walked")
	eq(select(2, way({ 0, 5 }, { 0, 0 })), "apart", "never back by inference")
	eq(select(2, way({ 3, 0 }, { 3, 1 })), "apart", "neighbours both walked in, no step between")
end)

test("walk graph: a place off walked ground is unknown", function()
	start({ run({ 0, 0 }, { 0, 5 }) })
	eq(select(2, HB.WalkGraph.Way(0, 10, 10, 10, 200)), "unknown", "the goal 80 yards past the last cell")
	eq(select(2, HB.WalkGraph.Way(0, -60, 10, 10, 110)), "unknown", "the start too far from any")
	assert(HB.WalkGraph.Way(0, -25, 10, 10, 110), "within 40 yards of a cell's centre: joined there")
	eq(select(2, HB.WalkGraph.Way(1, 10, 10, 10, 110)), "unknown", "another continent's ground")
end)

test("walk graph: the team's shipped cells and the account's own join", function()
	start({ run({ 0, 0 }, { 0, 3 }) }, { run({ 0, 3 }, { 0, 6 }) })
	local w = way({ 0, 0 }, { 0, 6 })
	near(w.yards, 120, "own, then shipped")
end)

test("walk graph: a step into a cell no longer kept is no way", function()
	start({ run({ 0, 0 }, { 0, 3 }) })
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
	start({ run({ 0, 0 }, { 2, 0 }), { { 524287, 0 }, { 524288, 0 } } })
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
	for ax = 0, 150 do grid[#grid + 1] = run({ ax, 0 }, { ax, 150 }) end   -- east-west rows
	grid[#grid + 1] = run({ 0, 0 }, { 150, 0 })                             -- and one north-south column
	grid[#grid + 1] = { { 0, 199 } }                                         -- an island
	start(grid, nil)
	eq(select(2, HB.WalkGraph.Way(0, 10, 10, 10, 3990)), "limit", "an island past 22,000 walked cells")
	start({ run({ 0, 0 }, { 0, 5 }), { { 0, 200 } } })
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
	for ax = 0, 140 do grid[#grid + 1] = run({ ax, 0 }, { ax, 140 }) end
	grid[#grid + 1] = run({ 0, 0 }, { 140, 0 })
	start(grid, nil)
	local t = os.clock()
	local w = way({ 0, 0 }, { 140, 140 })   -- down the one column, then along the last row
	print(("walk graph: %d yards found in %.1f ms (test runner, not the game)"):format(w.yards, (os.clock() - t) * 1000))
	near(w.yards, 140 * 20 + 140 * 20, "down the column and along the row")
end)
