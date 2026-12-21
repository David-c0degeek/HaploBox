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
W.RUN = 7     -- yards a second on foot
local TAKE = 30   -- seconds a flight costs beyond its own time: reaching the master, the map, the take-off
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
-- recorder changed any walked cell (HB.GuideRecords.Walked) or the records were replaced. pause
-- (optional) is called between parts of the work; the account's cells are copied before the
-- first, since the recorder may change them while a search waits.
local cache = {}   -- { r, walked, [c] = graph }
local function graph(c, pause)
	local r, walked = HB.GuideRecords.Saved(), HB.GuideRecords.Walked()
	if cache.r ~= r or cache.walked ~= walked then cache = { r = r, walked = walked } end
	if cache[c] then return cache[c] end
	local made, own = cache, {}
	local saved = r and type(r.cells) == "table" and r.cells[c]
	for key, v in pairs(type(saved) == "table" and saved or {}) do
		own[#own + 1], own[#own + 2] = key, v
	end
	local g, n = {}, 0
	-- bits(v): the directions a saved value holds, nil when it is damaged
	local function add(key, v, bits)
		n = n + 1
		if pause and n % 100 == 0 then pause() end
		local ax, ay
		if type(key) == "string" then ax, ay = key:match("^(-?%d+):(-?%d+)$") end
		ax, ay = tonumber(ax), tonumber(ay)
		local b = ax and math.abs(ax) < FAR and math.abs(ay) < FAR and type(v) == "number" and v == math.floor(v) and bits(v)
		if b then
			local k = node(ax, ay)
			g[k] = joined(g[k] or 0, b)
		end
	end
	-- the recorder's value: the directions + 256 x a stamp of one of the account's builds
	local function recorded(v) return v >= 0 and HB.GuideRecords.Stamped(r, math.floor(v / 256)) and v % 256 end
	for i = 1, #own, 2 do add(own[i], own[i + 1], recorded) end
	local shipped = HB.QuestFacts.Walks()
	for key, v in pairs(type(shipped) == "table" and type(shipped[c]) == "table" and shipped[c] or {}) do
		add(key, v, function(x) return x >= 0 and x <= 255 and x end)
	end
	made[c] = g   -- kept with the records it was made from: dropped with them if they changed meanwhile
	return g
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
local function search(g, x, y, tx, ty, pause, budget)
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
			if budget then
				if budget.left <= 0 then return nil, "limit" end
				budget.left = budget.left - 1
			end
			if pause and expanded % 100 == 0 then pause() end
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
		cells[#cells + 1] = k
		k = from[k]
	end
	for i = 1, math.floor(#cells / 2) do cells[i], cells[#cells + 1 - i] = cells[#cells + 1 - i], cells[i] end
	local points = {}
	for i, cell in ipairs(cells) do
		if pause and i % 500 == 0 then pause() end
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
function W.Way(c, x, y, tx, ty) return search(graph(c), x, y, tx, ty) end

local function yardsBetween(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- a call's result when it gave a finite number above 0, else nil
local function positive(ok, v)
	v = ok and HB.Finite(v)
	return v and v > 0 and v or nil
end

-- the walk from x, y to tx, ty on graph g (nil: walked ground not used) and its seconds: along
-- the graph's way and its two unwalked legs, else (why: the graph has no way, "off" without one)
-- the straight line; from a point to itself no walk at all (neither way nor why)
local function walkLeg(g, x, y, tx, ty, pause, budget)
	if x == tx and y == ty then return { kind = "walk", from = { x = x, y = y }, to = { x = tx, y = ty } }, 0 end
	local way, why
	if not g then why = "off"
	elseif budget and budget.left <= 0 then why = "limit"
	else way, why = search(g, x, y, tx, ty, pause, budget) end
	local yards = way and way.yards + way.entry.yards + way.exit.yards or yardsBetween(x, y, tx, ty)
	return { kind = "walk", from = { x = x, y = y }, to = { x = tx, y = ty }, way = way, why = why }, yards / W.RUN
end

-- from node a, the stops the game is taken to fly to each other node by: the fewest leg
-- seconds (legs[i][j]: the leg's seconds, nil for none; n nodes); { [b] = { node indexes in order } }
local function flightStops(legs, n, a, pause)
	local cost, prev, done = { [a] = 0 }, {}, {}
	while true do
		if pause then pause() end
		local i
		for j in pairs(cost) do   -- the cheapest not done, the lowest index on a tie
			if not done[j] and (not i or cost[j] < cost[i] or cost[j] == cost[i] and j < i) then i = j end
		end
		if not i then break end
		done[i] = true
		for j = 1, n do
			local sec = not done[j] and legs[i][j]
			if sec and (not cost[j] or cost[i] + sec < cost[j]) then cost[j], prev[j] = cost[i] + sec, i end
		end
	end
	local out = {}
	for b in pairs(prev) do
		local stops, at = {}, b
		while at do
			table.insert(stops, 1, at)
			at = prev[at]
		end
		out[b] = stops
	end
	return out
end

-- The flights between two of nodes (the toon's known flight masters on a continent:
-- { { name, x, y } }) the game is taken to fly, each timed: { { a, b (indexes into nodes), stops,
-- fly (seconds: HB.Flights.RouteSeconds times the toon's speed factor, plus TAKE) } }, in a, then
-- b order. A pair with no usable time is left out. pause as in W.Travel.
function W.Flights(nodes, pause)
	local okF, factor = pcall(HB.Flights.Factor)
	factor = positive(okF, factor) or 1
	local legs = {}
	for i, A in ipairs(nodes) do
		if pause then pause() end
		legs[i] = {}
		for j, B in ipairs(nodes) do
			if i ~= j then legs[i][j] = HB.Flights.LegSeconds(A.name, B.name) end
		end
	end
	local out = {}
	for a in ipairs(nodes) do
		local stops = flightStops(legs, #nodes, a, pause)
		for b in ipairs(nodes) do
			if stops[b] then
				if pause then pause() end
				local names = {}
				for k, i in ipairs(stops[b]) do names[k] = nodes[i].name end
				local okR, seconds = pcall(HB.Flights.RouteSeconds, names)
				seconds = positive(okR, seconds)
				if seconds then out[#out + 1] = { a = a, b = b, stops = names, fly = seconds * factor + TAKE } end
			end
		end
	end
	return out
end

-- The quickest way on continent c from world x, y to tx, ty, on foot or by a flight between
-- two of nodes (the toon's known flight masters on c: { { name, x, y } }): { seconds, legs,
-- straight }. legs: { kind = "walk", from, to, way (W.Way's) or why (its reason for none);
-- neither for a walk from a point to itself, which takes 0 s } and
-- { kind = "fly", from, to (nodes), stops, seconds }. A walk with no graph way costs the straight
-- line and sets straight. A flight between two nodes is the route the game is taken to fly (see
-- flightStops), timed by HB.Flights.RouteSeconds and the toon's speed factor, plus TAKE: the
-- quickest is among those routes, not among every sequence of stops.
-- opts (optional): ground = false walks no graph (every walk straight, why "off"); pause, a
-- function called between parts of the work (a caller running this in a coroutine may yield
-- there; without it the search runs to its end at once); flights, W.Flights(nodes) made once
-- for many calls; budget, { left = cells }, shared by many calls: each search counts its
-- cells against it and, once it runs out, ends with "limit" (that walk then costs the
-- straight line), so a caller's whole working out stays bounded.
function W.Travel(c, x, y, tx, ty, nodes, opts)
	opts = opts or {}
	local pause, budget = opts.pause, opts.budget
	local g = opts.ground ~= false and graph(c, pause) or nil
	local flights = opts.flights or W.Flights(nodes, pause)
	local toA, fromB = {}, {}
	for i, n in ipairs(nodes) do
		toA[i], fromB[i] = yardsBetween(x, y, n.x, n.y) / W.RUN, yardsBetween(n.x, n.y, tx, ty) / W.RUN
	end
	-- each way's least seconds (straight lines on foot); 0 is the walk, i the flight flights[i]
	local bounds = { [0] = yardsBetween(x, y, tx, ty) / W.RUN }
	for i, f in ipairs(flights) do bounds[i] = toA[f.a] + f.fly + fromB[f.b] end
	local walks = {}
	local function walk(key, ax, ay, bx, by)
		if not walks[key] then walks[key] = { walkLeg(g, ax, ay, bx, by, pause, budget) } end
		return walks[key][1], walks[key][2]
	end
	-- ways are costed least bound first (the lowest index on a tie), until none left can beat the
	-- best; few are costed, so the least is looked up again each time rather than all sorted
	local tried, best = {}, nil
	while true do
		local o
		for i = 0, #flights do
			if not tried[i] and (not o or bounds[i] < bounds[o]) then o = i end
		end
		if not o or best and bounds[o] >= best.seconds then break end
		tried[o] = true
		local legs, seconds
		local f = flights[o]
		if f then
			if pause then pause() end   -- memoised walks pause nowhere else
			local A, B = nodes[f.a], nodes[f.b]
			local toLeg, s1 = walk("to" .. f.a, x, y, A.x, A.y)
			local fromLeg, s2 = walk("from" .. f.b, B.x, B.y, tx, ty)
			legs, seconds = { toLeg, { kind = "fly", from = A, to = B, stops = f.stops, seconds = f.fly }, fromLeg }, s1 + f.fly + s2
		else
			local leg, s = walk("", x, y, tx, ty)
			legs, seconds = { leg }, s
		end
		if not best or seconds < best.seconds then best = { seconds = seconds, legs = legs } end
	end
	for _, leg in ipairs(best.legs) do
		if leg.why then best.straight = true end
	end
	return best
end
