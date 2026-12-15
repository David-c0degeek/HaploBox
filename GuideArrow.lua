-- The guide arrow (setting part "guidearrow"): HaploBox's own arrow to the place of the
-- guide's current step. It turns with the player's position and facing, says the distance
-- in yards and whom or where (the NPC or object, else the zone), and shows a check on
-- arrival. A place in another zone of the continent is reached through the zone crossings
-- the account's toons have walked (learned here, kept in HaploBoxDB.guideCrossings); with
-- none known the arrow points straight and says so. While it is on, the guide leaves the
-- game's waypoint alone unless "Also use the game's waypoint" is on (Guide.lua point).
local HB = HaploBox

local M = HB.NewModule("guidearrow", {
	title = "Guide arrow",
	help = "A movable arrow to the guide's current step: direction, distance and a check when you are there. Needs the Guides part.",
	default = false,
	defaults = {
		guideArrowGameWaypoint = false,
	},
	options = {
		quests = {
			{ "guideArrowGameWaypoint", "toggle", "Also use the game's waypoint",
				help = "With the guide arrow on, the guide also sets the game's waypoint (its map pin and on-screen marker) at the current step, as it does without the arrow." },
		},
	},
})

local SIZE, ARRIVED = 40, 10          -- the arrow's size; yards that count as there
local GREEN, YELLOW, RED, GREY = { 0.3, 0.9, 0.3 }, { 1, 0.82, 0 }, { 1, 0.3, 0.25 }, { 0.6, 0.6, 0.6 }
-- Crossings: a sample each SAMPLE seconds on foot; two samples in different zones at most
-- CROSS_GAP seconds and CROSS_REACH yards apart give a crossing at their midpoint. Points of
-- one zone pair within MERGE yards are one crossing; PER_PAIR at most per pair.
local SAMPLE, CROSS_GAP, CROSS_REACH, MERGE, PER_PAIR = 1, 3, 60, 40, 4
-- Flights: a known flight master within FLY_REACH yards may start one; a flight is taken
-- only when walking there, flying and walking on is FLY_MARGIN seconds quicker than
-- walking straight at RUN yards a second. The choice is made again after REPLAN yards on foot,
-- since a flight master can come within reach while walking in one zone.
local RUN, FLY_REACH, FLY_MARGIN, REPLAN = 7, 1500, 30, 200
local arrow, ticker, sampler
local foot    -- the last on-foot sample: { zone, continent, x, y, at }
local route   -- the way to the current place: { key, points = { { x, y, into } }, none, fly = { from, to } }
local move    -- the next move the arrow shows ("to <zone>", "<node> - fly to <node>"), nil at the place

local function yardsBetween(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- blizzard: guide-arrow-frame
-- walking: not flying, swimming, falling, on a taxi, dead or in an instance; a state the
-- client does not give counts as not walking
local function no(fn, ...) return HB.Read("boolean", fn, ...) == false end
local function onFoot()
	return no(IsFlying) and no(IsSwimming) and no(IsFalling) and no(IsInInstance)
		and no(UnitOnTaxi, "player") and no(UnitIsDeadOrGhost, "player")
end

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
	local map, x, y = HB.Kit.PlayerMapPosition()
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

local function sample()
	local c, x, y, zone = here()
	if not (c and onFoot()) then foot = nil return end
	local last, now = foot, GetTime()
	foot = { zone = zone, continent = c, x = x, y = y, at = now }
	if not last or last.zone == zone or last.continent ~= c or now - last.at > CROSS_GAP
		or yardsBetween(x, y, last.x, last.y) > CROSS_REACH then return end
	learn(c, last.zone, last.x, last.y, zone, x, y)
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

-- where the arrow points now: the next crossing on the way, or the place itself; also the
-- zone that crossing leads into, and true when the place is in another zone with no known way
-- A route holds only while the player stays in the zone it was worked out from and on the
-- ground: a flight's landing, even in the same zone, works the way out afresh.
local function aim(place, c, x, y, zone)
	local tc, tx, ty = HB.MinimapMath.WorldPos(place.map, place.x, place.y)
	if not (c and tc) then route = nil return nil end
	if c ~= tc then route = nil return "far" end
	if HB.Read("boolean", UnitOnTaxi, "player") then route = nil return c, tx, ty, nil, nil, true end
	local to = zoneOf(place.map)
	if to == zone then route = nil return c, tx, ty end
	local key = zone .. "|" .. place.map .. ":" .. place.x .. ":" .. place.y
	if not (route and route.key == key and yardsBetween(route.x, route.y, x, y) < REPLAN) then
		local fly = flightPlan(place.map, c, x, y, tx, ty)
		local points = not fly and findRoute(c, zone, x, y, to, tx, ty)
		route = { key = key, x = x, y = y, points = points or nil, none = not (fly or points), fly = fly }
	end
	if route.fly then return c, route.fly.from.x, route.fly.from.y end
	local p = route.points and route.points[1]
	if p then return c, p.x, p.y, p.into end
	return c, tx, ty, nil, route.none
end

-- the aim from the player at px, py: yards, then the direction in radians
-- counter-clockwise from where the player faces (nil while the facing is not known)
local function toward(px, py, tx, ty)
	local north, west = tx - px, ty - py
	local yards = math.sqrt(north * north + west * west)
	local facing = HB.Finite(HB.Call(GetPlayerFacing))
	if not facing then return yards end
	local turn = (math.atan2(west, north) - facing) % (2 * math.pi)   -- the shortest turn, -pi..pi
	if turn > math.pi then turn = turn - 2 * math.pi end
	return yards, turn
end

-- green straight ahead, yellow to the side, red behind
local function colourOf(turn)
	local a = math.abs(turn)
	if a <= math.rad(30) then return GREEN end
	if a <= math.rad(90) then return YELLOW end
	return RED
end

-- blizzard: guide-arrow-frame
local function update()
	local s = HB.Guide.Steps()[1]
	local place = s and s.place
	if not place then return end
	local pc, px, py, zone = here()   -- one reading of the player per beat
	local c, tx, ty, into, noWay, flying = aim(place, pc, px, py, zone)
	local name = place.id and HB.QuestDB.Name(place.kind, place.id) or HB.Guide.MapName(place.map)
	local fly = c and c ~= "far" and not flying and route and route.fly
	move = nil
	if fly then
		move = HB.Flights.Short(fly.from.name) .. " - fly to " .. HB.Flights.Short(fly.to.name)
	elseif into then
		move = "to " .. HB.Guide.MapName(into)
	end
	if flying then name = "flying" elseif move then name = move elseif noWay then name = name .. " (no known way)" end
	arrow.where:SetText(name)
	local yards, turn
	if c == "far" then yards = "far" elseif c then yards, turn = toward(px, py, tx, ty) end
	local icon = arrow.icon
	if flying then   -- the flight steers: the distance only
		icon:Hide()
		arrow.distance:SetText(math.floor(yards + 0.5) .. " yd")
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	if yards == "far" then
		icon:Hide()
		arrow.distance:SetText("another continent")
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	if not yards then
		icon:Hide()
		arrow.distance:SetText("?")
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	arrow.distance:SetText(math.floor(yards + 0.5) .. " yd")
	if yards <= ARRIVED and not (into or fly) then
		icon:SetAtlas("common-icon-checkmark")
		icon:SetRotation(0)
		icon:SetVertexColor(unpack(GREEN))
		icon:Show()
		arrow.distance:SetTextColor(unpack(GREEN))
		return
	end
	if not turn then   -- no facing: no direction rather than an old one
		icon:Hide()
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	local colour = colourOf(turn)
	icon:SetAtlas("Navigation-Tracked-Arrow")
	icon:SetRotation(turn)
	icon:SetVertexColor(unpack(colour))
	icon:Show()
	arrow.distance:SetTextColor(unpack(colour))
end

local function stopTicker()
	if ticker then ticker:Cancel() end
	ticker, move = nil, nil
end

-- shown while the part is on and the current step has a place; ticks only while shown
local function refresh()
	if not arrow then return end
	local s = M.enabled and HB.Guide.Steps()[1]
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
	arrow = CreateFrame("Frame", "HaploBoxGuideArrow", UIParent)
	arrow:SetSize(110, SIZE + 34)
	arrow:SetFrameStrata("MEDIUM")
	arrow:SetClampedToScreen(true)
	arrow:EnableMouse(true)
	arrow.posKey, arrow.defaultPoint = "guideArrowPos", { "TOP", 0, -120 }
	arrow.icon = arrow:CreateTexture(nil, "ARTWORK")
	arrow.icon:SetSize(SIZE, SIZE)
	arrow.icon:SetPoint("TOP", 0, 0)
	arrow.distance = HB.Style.Text(arrow, 12)
	arrow.distance:SetPoint("TOP", arrow.icon, "BOTTOM", 0, -2)
	arrow.where = HB.Style.Text(arrow, 10)
	arrow.where:SetPoint("TOP", arrow.distance, "BOTTOM", 0, -2)
	arrow.where:SetTextColor(unpack(GREY))
	arrow:Hide()
	arrow:HookScript("OnHide", stopTicker)
	HB.Unlock.Register("guidearrow", HB.Unlock.CornerElement("Guide arrow", arrow.posKey, function() return arrow end))
	HB.Unlock.DragBy(arrow, arrow, "guidearrow")
end

function HB.Test.GuideArrow() return arrow, ticker, sampler end

-- the arrow's next move for the guide window: "to <zone>" or "<node> - fly to <node>";
-- nil while the arrow is hidden or points at the place itself
HB.GuideArrow = { NextMove = function() return arrow and arrow:IsShown() and move or nil end }

function M:OnEnable()
	if not HB.IsModuleOn("guides") then
		HB.print("the guide arrow needs the Guides part")
		return
	end
	if not arrow then build() end
	sampler = sampler or C_Timer.NewTicker(SAMPLE, sample)
	self:RegisterSlash("guidearrow", function(rest)
		if rest ~= "forget" then
			HB.print("|cffffff00/hb guidearrow forget|r forgets the zone crossings your toons have walked")
			return
		end
		HaploBoxDB.guideCrossings = nil
		route = nil
		HB.print("guide arrow: the zone crossings are forgotten")
	end, "forget - forget the zone crossings your toons have walked")
	self:RegisterCallback("GuideChanged", refresh)
	self:RegisterCallback("ProfileChanged", function() if arrow and arrow:IsShown() then HB.Unlock.PlaceWindow(arrow) end end)
	refresh()
end
