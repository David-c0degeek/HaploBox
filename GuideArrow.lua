-- The guide arrow (setting part "guidearrow"): HaploBox's own arrow to the place of the
-- guide's current step. It turns with the player's position and facing, says the distance
-- in yards and whom or where (the NPC or object, else the zone), and shows a check on
-- arrival. A place in another zone of the continent is reached through the zone crossings
-- the account's toons have walked (learned here, kept in HaploBoxDB.guideCrossings); with
-- none known the arrow points straight and says so. Inside a zone it follows a way walked
-- on foot before (HaploBoxDB.guidePaths): one continuous recorded walk, never two joined. While it is on, the guide leaves the
-- game's waypoint alone unless "Also use the game's waypoint" is on (Guide.lua point).
local HB = HaploBox

local M = HB.NewModule("guidearrow", {
	title = "Guide arrow",
	help = "A movable arrow to the guide's current step: direction, distance and a check when you are there. Needs the Guides part.",
	default = false,
	defaults = {
		guideArrowShown = true,
		guideArrowGameWaypoint = false,
		guideArrowPaths = true,
	},
	options = {
		quests = {
			{ "guideArrowShown", "toggle", "Show the guide arrow",
				help = "Hides or shows the arrow at once, without a reload. Also /hb guidearrow or a key binding you set." },
			{ "guideArrowPaths", "toggle", "Follow the ways my toons walk",
				help = "The arrow remembers where your toons walk on foot and leads along such a way inside a zone, around what a straight line would run into. Off: it records no walks and points straight inside a zone; the zone crossings it learns still lead it from zone to zone." },
			{ "guideArrowGameWaypoint", "toggle", "Also use the game's waypoint",
				help = "With the guide arrow on, the guide also sets the game's waypoint (its map pin and on-screen marker) at the current step, as it does without the arrow." },
		},
	},
})

-- Crossings: a sample each SAMPLE seconds on foot; a walked move (HB.MinimapMath.Walked)
-- between two zones of at most CROSS_REACH yards gives a crossing at its midpoint. Points of
-- one zone pair within MERGE yards are one crossing; PER_PAIR at most per pair.
local SAMPLE, CROSS_REACH, MERGE, PER_PAIR = 1, 60, 40, 4
-- Flights: a known flight master within FLY_REACH yards may start one; a flight is taken
-- only when walking there, flying and walking on is FLY_MARGIN seconds quicker than
-- walking straight at RUN yards a second. The choice is made again after REPLAN yards on foot,
-- since a flight master can come within reach while walking in one zone.
local RUN, FLY_REACH, FLY_MARGIN, REPLAN = HB.WalkGraph.RUN, 1500, 30, 200
-- Ways by ship or teleport, to another continent or across this one: a boat or zeppelin between two docks (name, UiMapID, x, y), for
-- one side only or (side nil) for anyone, taking SHIP_SECONDS with the wait; a ship to an
-- island (the island's zone) is taken whenever the player or the place is on it and the other
-- is not, since no walk leads there; and the teleports
-- a toon may know (spell ID -> the UiMapID it ends on), taking CAST_SECONDS. A dock is where its
-- ship lands; the dock places are set by hand and may be some yards off.
local SHIPS = {
	{ kind = "boat", { "Ratchet", 1413, 0.637, 0.386 }, { "Booty Bay", 1434, 0.259, 0.731 } },
	{ kind = "boat", side = "Alliance", { "Theramore", 1445, 0.716, 0.564 }, { "Menethil Harbor", 1437, 0.050, 0.634 } },
	{ kind = "boat", side = "Alliance", { "Auberdine", 1439, 0.325, 0.438 }, { "Menethil Harbor", 1437, 0.046, 0.572 } },
	{ kind = "boat", side = "Alliance", island = 1438, { "Auberdine", 1439, 0.332, 0.401 }, { "Rut'theran Village", 1438, 0.555, 0.945 } },
	{ kind = "zeppelin", side = "Horde", { "Orgrimmar", 1411, 0.508, 0.135 }, { "Undercity", 1420, 0.607, 0.589 } },
	{ kind = "zeppelin", side = "Horde", { "Orgrimmar", 1411, 0.507, 0.129 }, { "Grom'gol", 1434, 0.315, 0.294 } },
	{ kind = "zeppelin", side = "Horde", { "Undercity", 1420, 0.618, 0.592 }, { "Grom'gol", 1434, 0.315, 0.294 } },
}
local TELEPORTS = { [18960] = 1450 }   -- Teleport: Moonglade; the Mage city teleports from HB.Portals
for _, p in ipairs(HB.Portals) do TELEPORTS[p.teleport] = p.map end
local SHIP_SECONDS, CAST_SECONDS = 120, 10
-- Paths: a point each SPACING yards on foot; samples at most CHAIN_GAP seconds and CHAIN_REACH
-- yards apart in one zone continue a walk (a chain), anything else starts a new one; CAP
-- points per zone, the oldest out. A way links the player and its goal to points of one
-- chain within REACH yards; points within PASSED yards of the player are behind it.
local SPACING, CHAIN_GAP, CHAIN_REACH, CAP, REACH, PASSED = 10, 3, 40, 800, 30, 15
local arrow, ticker, sampler
local foot    -- the last on-foot sample: { zone, c (continent), x, y, at, speed }
local trail   -- the walk being recorded: { zone, chain, x, y, at, lx, ly } (last sample, last point)
local recorded = 0   -- counts the points recorded, so a route with no way looks again after one
local route   -- the way to the current place: { key, x, y, points = { { x, y, into } }, none, fly = { from, to },
              -- gx, gy (this zone's goal), walk = { { x, y } } (the recorded way to it), straight }
local move    -- the next move the arrow shows ("to <zone>", "<node> - fly to <node>", "straight"), with
              -- " (no known way)" when no known way leads on; nil when it leads to the place on a known way
local hop     -- the way to another continent the arrow takes now (see crossing); nil on the place's continent

local function yardsBetween(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- the zone a map lies in (a city or cave map gives its zone), else the map itself
local function zoneOf(map)
	local types = HB.ReadField(Enum, "UIMapType", "table")
	local parentOf = HB.ReadField(MapUtil, "GetMapParentInfo", "function")
	local zoneType = types and HB.Readable(types.Zone, "number")
	if not (parentOf and zoneType) then return map end
	local ok, info = pcall(parentOf, map, zoneType)
	return ok and HB.ReadField(info, "mapID", "number") or map
end

-- the player: continent, world x and y, zone; nil when not known
local function here()
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	if not map then return nil end
	local c, wx, wy = HB.MinimapMath.WorldPos(map, x, y)
	if not c then return nil end
	return c, wx, wy, zoneOf(map)
end

HB.Profiles.AccountKey("guideCrossings")   -- the account's walking, not a profile setting
local function crossings()
	if type(HaploBoxDB.guideCrossings) ~= "table" then HaploBoxDB.guideCrossings = {} end
	return HaploBoxDB.guideCrossings
end

-- A crossing keeps a point on each side: { ax, ay } in the lower-numbered zone a, { bx, by }
-- in zone b (the samples taken there), so a way into either zone aims at a point already
-- inside it, never one short of the border.
local function middle(p) return (p.ax + p.bx) / 2, (p.ay + p.by) / 2 end

local function learn(continent, from, fromX, fromY, to, toX, toY)
	local all = crossings()
	all[continent] = type(all[continent]) == "table" and all[continent] or {}
	local a, b = math.min(from, to), math.max(from, to)
	local ax, ay, bx, by = fromX, fromY, toX, toY
	if from ~= a then ax, ay, bx, by = toX, toY, fromX, fromY end
	local key = a .. ":" .. b
	local list = type(all[continent][key]) == "table" and all[continent][key] or {}
	all[continent][key] = list
	route = nil
	local mx, my = (ax + bx) / 2, (ay + by) / 2
	for _, p in ipairs(list) do
		local px, py = middle(p)
		if yardsBetween(px, py, mx, my) <= MERGE then
			p.n = p.n + 1
			p.ax, p.ay = p.ax + (ax - p.ax) / p.n, p.ay + (ay - p.ay) / p.n
			p.bx, p.by = p.bx + (bx - p.bx) / p.n, p.by + (by - p.by) / p.n
			return
		end
	end
	if #list >= PER_PAIR then
		table.sort(list, function(p, q) return p.n > q.n end)
		list[#list] = nil   -- the least walked goes
	end
	list[#list + 1] = { ax = ax, ay = ay, bx = bx, by = by, n = 1 }
end

HB.Profiles.AccountKey("guidePaths")
local function paths()
	if type(HaploBoxDB.guidePaths) ~= "table" then HaploBoxDB.guidePaths = {} end
	return HaploBoxDB.guidePaths
end

-- A zone's walks: { chain = the last chain number, pts = { x1, y1, chain1, x2, y2, chain2, ... } }
local function record(zone, x, y, now)
	if not HB.db.guideArrowPaths then trail = nil return end
	local all = paths()
	local z = type(all[zone]) == "table" and type(all[zone].pts) == "table" and all[zone] or { chain = 0, pts = {} }
	all[zone] = z
	if trail and trail.zone == zone and now - trail.at <= CHAIN_GAP and yardsBetween(x, y, trail.x, trail.y) <= CHAIN_REACH then
		trail.x, trail.y, trail.at = x, y, now
		if yardsBetween(x, y, trail.lx, trail.ly) < SPACING then return end
	else
		z.chain = (tonumber(z.chain) or 0) + 1
		trail = { zone = zone, chain = z.chain, x = x, y = y, at = now }
	end
	local pts = z.pts
	pts[#pts + 1], pts[#pts + 2], pts[#pts + 3] = math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10, trail.chain
	trail.lx, trail.ly = x, y
	recorded = recorded + 1
	while #pts > CAP * 3 do
		for _ = 1, 3 do table.remove(pts, 1) end
	end
end

-- The way from the player to a goal in its zone along one recorded walk: the points in walking
-- order, or nil; also whether the zone has any recorded points. Each chain is tried, entered
-- and left at points within REACH yards; the cost is those two reaches and the walked length
-- between, so a long walked way beats a short straight gap.
local function pathIn(zone, px, py, gx, gy)
	local z = paths()[zone]
	local pts = type(z) == "table" and type(z.pts) == "table" and z.pts or {}
	local chains, cur, last = {}, nil, nil
	for i = 1, #pts - 2, 3 do
		local x, y, id = HB.Finite(pts[i]), HB.Finite(pts[i + 1]), pts[i + 2]
		if x and y then
			if id ~= last or not cur then
				cur = {}
				chains[#chains + 1] = cur
				last = id
			end
			local prev = cur[#cur]
			cur[#cur + 1] = { x = x, y = y, s = prev and prev.s + yardsBetween(prev.x, prev.y, x, y) or 0 }
		end
	end
	local best, bestCost, bi, bj
	for _, chain in ipairs(chains) do
		for i, p in ipairs(chain) do
			local enter = yardsBetween(px, py, p.x, p.y)
			if enter <= REACH then
				for j, q in ipairs(chain) do
					local leave = yardsBetween(q.x, q.y, gx, gy)
					if leave <= REACH then
						local cost = enter + math.abs(q.s - p.s) + leave
						if not bestCost or cost < bestCost then best, bestCost, bi, bj = chain, cost, i, j end
					end
				end
			end
		end
	end
	if not best then return nil, #chains > 0 end
	local way, step = {}, bj >= bi and 1 or -1
	for k = bi, bj, step do way[#way + 1] = { x = best[k].x, y = best[k].y } end
	return way, true
end

-- A sample on foot. Only a move the player's own speed allows (not a ride on a moving
-- transport, a teleport, a pause or a move while the speed is not known) is walked: it adds to
-- the walk, which only a move starts, and, moving at all, may cross a zone border; anything
-- else ends the walk there.
local function sample()
	local c, x, y, zone = here()
	if not (c and HB.MinimapMath.OnFoot()) then foot, trail = nil, nil return end
	local now = GetTime()
	local fits, speedNow = HB.MinimapMath.Walked(foot, c, x, y, now)
	if fits and (trail or speedNow > 0) then   -- a walk starts only with a move
		if not trail and foot.zone == zone then record(zone, foot.x, foot.y, foot.at) end   -- the walk starts where the move did
		record(zone, x, y, now)
		if speedNow > 0 and foot.zone ~= zone and yardsBetween(x, y, foot.x, foot.y) <= CROSS_REACH then
			learn(c, foot.zone, foot.x, foot.y, zone, x, y)
		end
	else
		trail = nil
	end
	foot = foot or {}   -- one table, filled again each sample
	foot.zone, foot.c, foot.x, foot.y, foot.at, foot.speed = zone, c, x, y, now, speedNow
end

-- the shortest way from the player (zone from) to a place (zone to) through the known
-- crossings of the continent: { { x, y, into } }, the zone each one leads into; nil when no
-- way is known. A state is a crossing and the zone it was taken into, so a way never turns
-- back through the zone it just left.
local function findRoute(continent, from, px, py, to, tx, ty)
	local list = {}
	for key, points in pairs(type(crossings()[continent]) == "table" and crossings()[continent] or {}) do
		local a, b = tostring(key):match("^(%d+):(%d+)$")
		a, b = tonumber(a), tonumber(b)
		if a and b and type(points) == "table" then
			for _, p in ipairs(points) do
				local ax, ay = type(p) == "table" and HB.Finite(p.ax), type(p) == "table" and HB.Finite(p.ay)
				local bx, by = type(p) == "table" and HB.Finite(p.bx), type(p) == "table" and HB.Finite(p.by)
				if ax and ay and bx and by then
					list[#list + 1] = { x = bx, y = by, into = b, other = a }
					list[#list + 1] = { x = ax, y = ay, into = a, other = b }
				end
			end
		end
	end
	local cost, prev, done = {}, {}, {}
	for i, s in ipairs(list) do
		if s.other == from then cost[i] = yardsBetween(px, py, s.x, s.y) end
	end
	local best, bestCost
	while true do
		local i
		for j in pairs(cost) do
			if not done[j] and (not i or cost[j] < cost[i]) then i = j end
		end
		if not i or (bestCost and cost[i] >= bestCost) then break end
		done[i] = true
		local s = list[i]
		if s.into == to then
			local total = cost[i] + yardsBetween(s.x, s.y, tx, ty)
			if not bestCost or total < bestCost then best, bestCost = i, total end
		end
		for j, t in ipairs(list) do
			if not done[j] and t.other == s.into and t.into ~= s.other then
				local c = cost[i] + yardsBetween(s.x, s.y, t.x, t.y)
				if not cost[j] or c < cost[j] then cost[j], prev[j] = c, i end
			end
		end
	end
	if not best then return nil end
	local out, i = {}, best
	while i do
		table.insert(out, 1, { x = list[i].x, y = list[i].y, into = list[i].into })
		i = prev[i]
	end
	return out
end

-- The quickest way by ship, teleport or portal from zone to a place in zone tzone on
-- continent tc (this one or another): a dock on this continent ({ map, x, y, text }), a
-- teleport this toon knows or a portal a team Mage in the group has ({ teleport = true, text }),
-- and its seconds; nil when none leads there. When the place is across an island's shore
-- only a way landing on the place's side counts, however long; otherwise on this continent
-- only a way that beats walking straight.
-- a dock's continent and world position, worked out once (the docks do not move); a dock the
-- client cannot place yet is asked again next time
local function dockAt(d)
	if not d.c then d.c, d.x, d.y = HB.MinimapMath.WorldPos(d[2], d[3], d[4]) end
	return d.c, d.x, d.y
end

local shipWays, teleportWays = {}, {}   -- the hops crossing() offers, made once: [ship][1 or 2], [text]

local function crossing(c, px, py, zone, tc, tx, ty, tzone)
	local side = HB.Str(HB.Call(UnitFactionGroup, "player"))
	local shore   -- the island whose shore lies between the player and the place
	for _, s in ipairs(SHIPS) do
		if s.island and (not s.side or s.side == side) and (zone == s.island) ~= (tzone == s.island) then shore = s.island end
	end
	local walk = c == tc and yardsBetween(px, py, tx, ty) / RUN
	local best, bestCost
	local function try(way, cost, lands)
		if shore then
			if (zoneOf(lands) == shore) ~= (tzone == shore) then return end
		elseif walk and cost + FLY_MARGIN >= walk then
			return
		end
		if not bestCost or cost < bestCost then best, bestCost = way, cost end
	end
	for _, s in ipairs(SHIPS) do
		if not s.side or s.side == side then
			for i = 1, 2 do
				local a, b = s[i], s[3 - i]
				local ac, ax, ay = dockAt(a)
				local bc, bx, by = dockAt(b)
				if ac == c and bc == tc then
					local ways = shipWays[s] or {}
					shipWays[s] = ways
					ways[i] = ways[i] or { map = a[2], x = a[3], y = a[4], text = a[1] .. " - " .. s.kind .. " to " .. b[1] }
					try(ways[i], (yardsBetween(px, py, ax, ay) + yardsBetween(bx, by, tx, ty)) / RUN + SHIP_SECONDS, b[2])
				end
			end
		end
	end
	local function teleport(map, text)
		local dc, dx, dy = HB.MinimapMath.WorldPos(map, 0.5, 0.5)
		if dc == tc then
			teleportWays[text] = teleportWays[text] or { teleport = true, text = text }
			try(teleportWays[text], CAST_SECONDS + yardsBetween(dx, dy, tx, ty) / RUN, map)
		end
	end
	for id, map in pairs(TELEPORTS) do
		if HB.SpellKnown(id) then teleport(map, HB.SpellName(id) or "teleport") end
	end
	-- the portals a team Mage in the group has (its stats' portals bits)
	for _, name in ipairs(HB.TeamMembersInGroup("any")) do
		local bits = HB.ReadField(HB.stats[HB.Norm(name)], "portals", "number")
		for i, p in ipairs(bits and HB.Portals or {}) do
			if math.floor(bits / 2 ^ (i - 1)) % 2 == 1 then
				teleport(p.map, (HB.SpellName(p.spell) or "portal") .. " from " .. HB.ShortName(name))
			end
		end
	end
	return best, bestCost
end

-- the flight masters this toon knows on the continent of map: { name, c, x, y }, those of its
-- side or neutral that the flight data has legs for
-- blizzard: guide-arrow-frame
local function knownNodes(map)
	local types = HB.ReadField(Enum, "UIMapType", "table")
	local parentOf = HB.ReadField(MapUtil, "GetMapParentInfo", "function")
	local get = HB.ReadField(C_TaxiMap, "GetTaxiNodesForMap", "function")
	local factions = HB.ReadField(Enum, "FlightPathFaction", "table")
	local side = HB.Str(HB.Call(UnitFactionGroup, "player"))
	local legs = side and HB.FlightData.legs[side]
	local continentType = types and HB.Readable(types.Continent, "number")
	if not (parentOf and get and factions and legs and continentType) then return {} end
	local okC, info = pcall(parentOf, map, continentType)
	local continentMap = okC and HB.ReadField(info, "mapID", "number")
	if not continentMap then return {} end
	local ok, nodes = pcall(get, continentMap)
	local out = {}
	for _, n in ipairs(ok and HB.Readable(nodes, "table") or {}) do
		local name, faction = HB.ReadField(n, "name", "string"), HB.ReadField(n, "faction", "number")
		local pos = HB.ReadField(n, "position", "table")
		local x, y = HB.Finite(HB.ReadField(pos, "x", "number"), 0, 1), HB.Finite(HB.ReadField(pos, "y", "number"), 0, 1)
		if name and legs[name] and x and y and HB.ReadField(n, "isUndiscovered", "boolean") == false
			and (faction == factions.Neutral or faction == factions[side]) then
			local c, wx, wy = HB.MinimapMath.WorldPos(continentMap, x, y)
			if c then out[#out + 1] = { name = name, c = c, x = wx, y = wy } end
		end
	end
	return out
end

-- the ways by flight legs from node s: { [node] = the node before it on the quickest legs }
local function legsFrom(nodes, s)
	local cost, prev, done = { [s] = 0 }, {}, {}
	while true do
		local i
		for j in pairs(cost) do
			if not done[j] and (not i or cost[j] < cost[i]) then i = j end
		end
		if not i then return prev end
		done[i] = true
		for j, n in ipairs(nodes) do
			local sec = not done[j] and HB.Flights.LegSeconds(nodes[i].name, n.name)
			if sec and (not cost[j] or cost[i] + sec < cost[j]) then cost[j], prev[j] = cost[i] + sec, i end
		end
	end
end

-- The quickest flight toward the place, when it beats walking straight: { from, to } nodes;
-- nil otherwise. Each flight master within reach is tried as the start, and each way found
-- by the legs is timed as a route (a measured time can beat a shorter estimate).
local function flightPlan(map, c, px, py, tx, ty)
	local nodes = knownNodes(map)
	if #nodes < 2 then return nil end
	local okF, factor = pcall(HB.Flights.Factor)
	factor = okF and HB.Finite(factor) or 1
	local best, bestTotal
	for s, start in ipairs(nodes) do
		local reach = start.c == c and yardsBetween(px, py, start.x, start.y)
		if reach and reach <= FLY_REACH then
			local prev = legsFrom(nodes, s)
			for i in pairs(prev) do
				local stops, at = {}, i
				while at do
					table.insert(stops, 1, nodes[at].name)
					at = prev[at]
				end
				local okR, seconds = pcall(HB.Flights.RouteSeconds, stops)
				seconds = okR and HB.Finite(seconds)
				if seconds then
					local total = reach / RUN + seconds * factor + yardsBetween(nodes[i].x, nodes[i].y, tx, ty) / RUN
					if not bestTotal or total < bestTotal then best, bestTotal = { from = start, to = nodes[i] }, total end
				end
			end
		end
	end
	if not best or bestTotal + FLY_MARGIN >= yardsBetween(px, py, tx, ty) / RUN then return nil end
	return best
end

-- Where the arrow leads now: the continent ("far" with no way to the place's continent,
-- "teleport" when a teleport is the way); this zone's goal (the place, the next crossing's
-- point, the flight master, or the dock of a ship that beats walking), which the distance is
-- to; the point the arrow turns to (the next point of the recorded way, else the goal); the
-- zone that crossing leads into; true when no known way leads on; true on a taxi; true when the goal is the place and
-- no point of the way is left before it.
-- A route holds only while the player stays in the zone it was worked out from and on the
-- ground: a flight's landing, even in the same zone, works the way out afresh.
local function aim(place, c, x, y, zone)
	local tc, tx, ty = HB.MinimapMath.WorldPos(place.map, place.x, place.y)
	hop = nil
	if not (c and tc) then route = nil return nil end
	-- on a taxi the flight steers, whatever way the ground would take
	if HB.Read("boolean", UnitOnTaxi, "player") then
		route = nil
		if c ~= tc then return "far", nil, nil, nil, nil, nil, nil, true end
		return c, tx, ty, tx, ty, nil, nil, true, true
	end
	local way = crossing(c, x, y, zone, tc, tx, ty, zoneOf(place.map))
	if c ~= tc and not way then route = nil return "far" end
	if way then
		hop = way
		if hop.teleport then route = nil return "teleport" end
		place, tx, ty = hop, select(2, HB.MinimapMath.WorldPos(hop.map, hop.x, hop.y))
	end
	local to = zoneOf(place.map)
	local walking = HB.db.guideArrowPaths == true
	local key = zone .. "|" .. place.map .. ":" .. place.x .. ":" .. place.y .. "|" .. tostring(walking)
	if not (route and route.key == key and yardsBetween(route.x, route.y, x, y) < REPLAN) then
		local old = route and route.key == key and route
		local fly = to ~= zone and flightPlan(place.map, c, x, y, tx, ty) or nil
		local points = to ~= zone and not fly and findRoute(c, zone, x, y, to, tx, ty) or nil
		route = { key = key, x = x, y = y, points = points, fly = fly, none = to ~= zone and not (fly or points) }
		local goal = fly and fly.from or points and points[1]
		route.gx, route.gy = goal and goal.x or tx, goal and goal.y or ty
		if walking and old and old.walk and old.walk[1] and old.gx == route.gx and old.gy == route.gy
			and yardsBetween(x, y, old.walk[1].x, old.walk[1].y) <= REACH then
			route.walk = old.walk   -- on along the walk under way: a nearby later stretch is no shortcut
		end
	end
	-- the recorded way: looked up with the route, and again after a new point while none is under way
	if walking and not (route.walk and route.walk[1]) and route.recorded ~= recorded then
		local known
		route.recorded = recorded
		route.walk, known = pathIn(zone, x, y, route.gx, route.gy)
		route.straight = not route.walk and known and yardsBetween(x, y, route.gx, route.gy) > REACH
	end
	-- on along the way in order: the next point, or the one after it, reached
	local walk = route.walk
	while walk and walk[1] and (yardsBetween(x, y, walk[1].x, walk[1].y) <= PASSED
		or walk[2] and yardsBetween(x, y, walk[2].x, walk[2].y) <= PASSED) do
		table.remove(walk, 1)
	end
	local next = walk and walk[1]
	local into = route.points and route.points[1].into
	return c, route.gx, route.gy, next and next.x or route.gx, next and next.y or route.gy, into,
		route.none or route.straight, false, not (route.fly or route.points or next)
end

-- the direction from the player at px, py to tx, ty in radians counter-clockwise from where
-- the player faces; nil while the facing is not known
local function turnTo(px, py, tx, ty)
	local facing = HB.MinimapMath.Facing()
	if not facing then return nil end
	return HB.MinimapMath.TurnTo(px, py, tx, ty, facing)
end

-- the player's speed in yards a second: the current one while moving, else the one it
-- would run at now (a mount counts); nil when the client does not give it
-- blizzard: guide-arrow
local function speed()
	local ok, now, run = HB.PCall(GetUnitSpeed, "player")
	if not ok then return nil end
	now, run = HB.Readable(now, "number"), HB.Readable(run, "number")
	if now and now > 0 then return now end
	return run
end

-- blizzard: guide-arrow-frame
local function update()
	local s = HB.Guide.Steps()[1]
	local place = s and s.place
	if not place then return end
	if place.kind == "dungeon" and HB.Read("boolean", IsInInstance) == true then   -- in the dungeon: no arrow
		move, route = nil, nil
		arrow.where:SetText("Inside " .. (HB.QuestDB.Name("dungeon", place.id) or HB.Guide.MapName(place.map)))
		arrow.icon:Hide()
		arrow.distance:SetText("")
		return
	end
	local pc, px, py, zone = here()   -- one reading of the player per beat
	local c, gx, gy, ax, ay, into, noWay, flying, atPlace = aim(place, pc, px, py, zone)
	local name = place.id and HB.QuestDB.Name(place.kind, place.id) or HB.Guide.MapName(place.map)
	if c == "teleport" then
		move = hop.text
		arrow.where:SetText(name)
		HB.UI.PaintArrow(arrow, hop.text)
		return
	end
	local fly = c and c ~= "far" and not flying and route and route.fly
	move = nil
	if fly then
		move = HB.Flights.Short(fly.from.name) .. " - fly to " .. HB.Flights.Short(fly.to.name)
	elseif into then
		move = "to " .. HB.Guide.MapName(into)
	elseif hop then
		move = hop.text
	end
	if flying then
		name, move = "flying", nil
	elseif noWay then
		name, move = (move or name) .. " (no known way)", (move or "straight") .. " (no known way)"
	elseif move then
		name = move
	end
	arrow.where:SetText(name)
	local yards, turn
	if c == "far" then
		yards = "far"
	elseif c then
		yards = yardsBetween(px, py, gx, gy)
		turn = turnTo(px, py, ax, ay)
	end
	if flying then   -- the flight steers: no direction; the flight's own time left
		HB.UI.PaintArrow(arrow, yards == "far" and "another continent" or yards, nil, nil, HB.Flights.Left())
		return
	end
	if yards == "far" then
		HB.UI.PaintArrow(arrow, "another continent")
		return
	end
	local v = yards and speed()
	HB.UI.PaintArrow(arrow, yards, turn, atPlace, v and v > 0 and yards / v or nil)
end

local function stopTicker()
	if ticker then ticker:Cancel() end
	ticker, move = nil, nil
end

-- shown while the part is on, the arrow is not hidden and the current step has a place;
-- ticks only while shown
local function refresh()
	if not arrow then return end
	local s = M.enabled and HB.db.guideArrowShown and HB.Guide.Steps()[1]
	if not (s and s.place) then
		arrow:Hide()
		stopTicker()
		return
	end
	if not arrow:IsShown() then
		arrow:Show()
		HB.Unlock.PlaceWindow(arrow)
	end
	if not ticker then ticker = C_Timer.NewTicker(0.1, update) end
	update()
end

local function build()
	arrow = HB.UI.Arrow("HaploBoxGuideArrow", "guideArrowPos", -120, "guidearrow", "Guide arrow")
	arrow:HookScript("OnHide", stopTicker)
end

function HB.Test.GuideArrow() return arrow, ticker, sampler end

-- the arrow's next move for the guide window (see move); nil while the arrow is hidden or
-- leads to the place on a known way
HB.GuideArrow = { NextMove = function() return arrow and arrow:IsShown() and move or nil end }

-- Hides or shows the arrow (the saved guideArrowShown), at once
function HB.GuideArrow.Toggle()
	if not (M.enabled and HB.IsModuleOn("guides")) then
		HB.print("the guide arrow needs the Guides and Guide arrow parts")
		return
	end
	local shown = not HB.db.guideArrowShown
	HB.SetOption("guideArrowShown", shown)
	HB.print("guide arrow " .. (shown and "shown" or "hidden"))
end

function M:OnEnable()
	if not HB.IsModuleOn("guides") then
		HB.print("the guide arrow needs the Guides part")
		return
	end
	if not arrow then build() end
	sampler = sampler or C_Timer.NewTicker(SAMPLE, sample)
	self:RegisterSlash("guidearrow", function(rest)
		if rest == "" then HB.GuideArrow.Toggle() return end
		if rest ~= "forget" then
			HB.print("|cffffff00/hb guidearrow|r hides or shows the arrow; |cffffff00/hb guidearrow forget|r forgets the zone crossings and ways your toons have walked")
			return
		end
		HaploBoxDB.guideCrossings, HaploBoxDB.guidePaths = nil, nil
		route, trail, foot = nil, nil, nil
		HB.print("guide arrow: the zone crossings and walked ways are forgotten")
	end, "hide or show the arrow; forget - forget the zone crossings and ways your toons have walked")
	local function loaded() foot, trail = nil, nil end   -- a hearthstone, portal or instance jump
	self:RegisterEvent("LOADING_SCREEN_DISABLED", loaded)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", loaded)
	self:RegisterEvent("PLAYER_DEAD", loaded)
	self:RegisterCallback("GuideChanged", refresh)
	self:RegisterCallback("ProfileChanged", function()
		if arrow and arrow:IsShown() then HB.Unlock.PlaceWindow(arrow) end
		refresh()
	end)
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key == "guideArrowShown" and not switching then refresh() end
	end)
	refresh()
end
