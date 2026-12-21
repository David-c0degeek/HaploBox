-- The walk graph: the ground this account's toons walked on foot (the guide recorder's cells)
-- and the team's cells merged by the facts build (GuideFacts.lua's walks), per continent, as
-- directed CELL-yard cells in world yards. An edge goes only where a toon was seen to step
-- from a cell into its neighbour: never back by inference, never between cells only both
-- walked in. Ways are searched on it; ground no toon walked is never taken as walkable, and
-- the legs between a place and its nearest walked cell are reported as unverified.
local HB = HaploBox
local W = {}
HB.WalkGraph = W

W.CELL = 20   -- yards a side
-- a cell's step into its neighbour as "dx:dy" in cells (world x north, world y west) -> its bit
W.DIRS = { ["1:0"] = 4, ["1:-1"] = 2, ["0:-1"] = 1, ["-1:-1"] = 128, ["-1:0"] = 64, ["-1:1"] = 32, ["0:1"] = 16, ["1:1"] = 8 }

local CELL = W.CELL
local DIAG = CELL * math.sqrt(2)
local REACH = 40      -- a place this near a walked cell's centre joins the graph there
local LIMIT = 20000   -- cells a search expands before it gives up ("limit")
local STEPS = {}      -- { bit, dx, dy }, in one order so equal ways always come out the same
for key, bit in pairs(W.DIRS) do
	local dx, dy = key:match("^(-?%d+):(-?%d+)$")
	STEPS[#STEPS + 1] = { bit, tonumber(dx), tonumber(dy) }
end
table.sort(STEPS, function(a, b) return a[1] < b[1] end)
-- the steps each set of direction bits allows, worked out once: [bits] = { { dx, dy, yards } }
local MOVES = {}
for bits = 0, 255 do
	local list = {}
	for _, s in ipairs(STEPS) do
		if math.floor(bits / s[1]) % 2 == 1 then list[#list + 1] = { s[2], s[3], (s[2] ~= 0 and s[3] ~= 0) and DIAG or CELL } end
	end
	MOVES[bits] = list
end

local OFF, SPAN = 2 ^ 20, 2 ^ 21   -- a cell as one number: (ax + OFF) * SPAN + ay + OFF
local FAR = 2 ^ 19   -- a cell this many cells from the origin or farther is damaged (the world is far smaller); below it a neighbour never wraps into another cell's number
local function node(ax, ay) return (ax + OFF) * SPAN + ay + OFF end
local function cellOf(k) local ax = math.floor(k / SPAN) return ax - OFF, k - ax * SPAN - OFF end
local function centre(k) local ax, ay = cellOf(k) return (ax + 0.5) * CELL, (ay + 0.5) * CELL end

local function joined(a, b)
	local out = 0
	for _, s in ipairs(STEPS) do
		if math.floor(a / s[1]) % 2 == 1 or math.floor(b / s[1]) % 2 == 1 then out = out + s[1] end
	end
	return out
end

-- the graph of continent c: cell -> direction bits; made on first use and again after the
-- recorder changed any walked cell (HB.GuideRecords.Walked) or the records were replaced
local graphs, madeFrom = {}, {}
local function graph(c)
	local r, walked = HB.GuideRecords.Saved(), HB.GuideRecords.Walked()
	if madeFrom.r ~= r or madeFrom.walked ~= walked then graphs, madeFrom = {}, { r = r, walked = walked } end
	if not graphs[c] then
		local g = {}
		-- bits(v): the directions a saved value holds, nil when it is damaged
		local function add(list, bits)
			for key, v in pairs(type(list) == "table" and list or {}) do
				local ax, ay
				if type(key) == "string" then ax, ay = key:match("^(-?%d+):(-?%d+)$") end
				ax, ay = tonumber(ax), tonumber(ay)
				local b = ax and math.abs(ax) < FAR and math.abs(ay) < FAR and type(v) == "number" and v == math.floor(v) and bits(v)
				if b then
					local k = node(ax, ay)
					g[k] = joined(g[k] or 0, b)
				end
			end
		end
		-- the recorder's value: the directions + 256 x a stamp of one of the account's builds
		add(r and type(r.cells) == "table" and r.cells[c], function(v)
			return v >= 0 and HB.GuideRecords.Stamped(r, math.floor(v / 256)) and v % 256
		end)
		local shipped = HB.QuestFacts.Walks()
		add(shipped and shipped[c], function(v) return v >= 0 and v <= 255 and v end)
		graphs[c] = g
	end
	return graphs[c]
end

-- the walked cell whose centre is nearest x, y within REACH, else nil
local function near(g, x, y)
	local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
	if not (math.abs(cx) < FAR and math.abs(cy) < FAR) then return nil end   -- also not a number
	local reach = math.ceil(REACH / CELL)
	local best, bestD
	for ax = cx - reach, cx + reach do
		for ay = cy - reach, cy + reach do
			local k = node(ax, ay)
			if g[k] then
				local mx, my = centre(k)
				local d = math.sqrt((mx - x) ^ 2 + (my - y) ^ 2)
				if d <= REACH and (not bestD or d < bestD) then best, bestD = k, d end
			end
		end
	end
	return best, bestD
end

-- a binary heap of { priority, order, cell }; order keeps equal priorities first in, first out
local function push(h, item)
	h[#h + 1] = item
	local i = #h
	while i > 1 do
		local p = math.floor(i / 2)
		local a, b = h[i], h[p]
		if b[1] < a[1] or (b[1] == a[1] and b[2] < a[2]) then break end
		h[i], h[p], i = b, a, p
	end
end
local function pop(h)
	local top, last = h[1], table.remove(h)
	if #h == 0 then return top end
	h[1] = last
	local i = 1
	while true do
		local l, m = 2 * i, i
		for c = l, l + 1 do
			if h[c] and (h[c][1] < h[m][1] or (h[c][1] == h[m][1] and h[c][2] < h[m][2])) then m = c end
		end
		if m == i then return top end
		h[i], h[m], i = h[m], h[i], m
	end
end

-- yards between two cells walking straight and diagonally: never more than a way between them
local function guess(k, t)
	local ax, ay = cellOf(k)
	local bx, by = cellOf(t)
	local dx, dy = math.abs(ax - bx), math.abs(ay - by)
	return CELL * math.abs(dx - dy) + DIAG * math.min(dx, dy)
end

-- The shortest walked way on continent c from world x, y to tx, ty: { points (the way's
-- world points from the start's cell to the goal's: its first cell, each cell where it turns,
-- its last), yards (along those points), entry and exit ({ x, y, yards }: the straight legs
-- from the start to its cell's centre and from the goal's cell's centre to the goal, not
-- walked by any toon and not in yards) }. nil and why otherwise: "unknown" (no walked cell
-- within REACH of the start or the goal), "apart" (no recorded steps join them), "limit"
-- (the search stopped at LIMIT cells: not known).
function W.Way(c, x, y, tx, ty)
	local g = graph(c)
	local s, sd = near(g, x, y)
	local t, td = near(g, tx, ty)
	if not (s and t) then return nil, "unknown" end
	local cost, from, done, open, n, expanded = { [s] = 0 }, {}, {}, {}, 0, 0
	push(open, { guess(s, t), 0, s })
	while open[1] and not done[t] do
		local k = pop(open)[3]
		if not done[k] then
			done[k] = true
			expanded = expanded + 1
			if k ~= t and expanded > LIMIT then return nil, "limit" end
			local ax, ay = cellOf(k)
			for _, step in ipairs(MOVES[g[k]]) do
				local m = node(ax + step[1], ay + step[2])
				if g[m] and not done[m] then   -- a step into a cell no longer kept is no edge
					local d = cost[k] + step[3]
					if not cost[m] or d < cost[m] then
						cost[m], from[m], n = d, k, n + 1
						push(open, { d + guess(m, t), n, m })
					end
				end
			end
		end
	end
	if not done[t] then return nil, "apart" end
	local cells, k = {}, t
	while k do
		table.insert(cells, 1, k)
		k = from[k]
	end
	local points = {}
	for i, cell in ipairs(cells) do
		local turns = i == 1 or i == #cells
		if not turns then
			local ax, ay = cellOf(cells[i - 1])
			local bx, by = cellOf(cell)
			local cx, cy = cellOf(cells[i + 1])
			turns = bx - ax ~= cx - bx or by - ay ~= cy - by
		end
		if turns then
			local px, py = centre(cell)
			points[#points + 1] = { x = px, y = py }
		end
	end
	local sx, sy = centre(s)
	local gx, gy = centre(t)
	return { points = points, yards = cost[t], entry = { x = sx, y = sy, yards = sd }, exit = { x = gx, y = gy, yards = td } }
end
