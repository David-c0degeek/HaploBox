-- Guide steps for one toon: what to do next, worked out from the picked quest facts through
-- the quest targets. Quests to take in a band around the toon's level become accept steps at
-- their givers, quests in the log a do step (objectives not finished) or a turn-in step. The
-- route: steps within RUN yards of each other on one map are one visit (turn-ins first,
-- then accepts, then do steps); the toon's map comes first, the visit quickest to reach next
-- from where it stands (travel seconds on walked ground or by a known flight, a straight-line
-- estimate where no way is known or the search budget is spent); then each other map of the
-- continent, entered at the visit quickest to reach from the last stop; then maps with no
-- world position (another continent) by lowest level; then steps without a place. A chain's next quest waits while the quest
-- before it is offered or taken. The player may pick another zone (its steps come first,
-- from its lowest-level visit while the toon is elsewhere) and another level band, per
-- character. Givers close together make one accept run, and quests turned in at the same
-- NPC one turn-in run. Worked out again when the quest
-- targets change (a quest taken, done, turned in or dropped, a level up), on a new zone,
-- a group or leader change, a team report, a Skip, /hb guide unskip and the guideTeam
-- switch. The current step is the first one; with the team mode on (setting guideTeam,
-- a leader with team toons in the group) it is the head of a queue that moves on only
-- when every toon has done the step or can never do it. When the current step changes
-- the guide points the game's arrow at it, unless the player picked another target since
-- the guide last set one, and never while Zygor is loaded. Nothing is accepted or turned
-- in here.
local HB = HaploBox

local M = HB.NewModule("guides", {
	title = "Guides",
	help = "Works out the next quest steps from the picked quest facts and points the game's arrow at the current one. Never accepts or turns in anything.",
	default = false,
	defaults = {
		guideTeam = true,   -- the leader's step waits for every team toon in the group
	},
	options = {
		quests = {
			{ "guideTeam", "toggle", "Guide waits for the team",
				help = "The leader's guide keeps its steps in a queue and moves on only when every team toon in the group has done the current one (or can never take it); the tracker names the toons it waits for. Every toon needs the Guides part on to answer." },
		},
	},
})

local G = {}
HB.Guide = G

local BELOW, ABOVE = 2, 3   -- the level band of quests to take
local RUN = 60               -- yards: givers this close make one run, steps this close one visit
local RUN_MOST = 8           -- quests in one run at most, so a team ask about it fits one message
local ZYGOR = "ZygorGuidesViewerForever"

local steps = {}

-- switched off on this character: no steps and no arrow, the part still loaded and still
-- answering the leader's asks about its quests
local function off() return HaploBoxCharDB.guideOff == true end

-- Travel costs for one working out, each nil when either place is not known (another
-- continent, a map without world positions): yards(a, b), straight-line yards between two
-- places on one continent (each place's world position read once); seconds(a, b), the quickest
-- way between them on walked ground or by one of this toon's known flights
-- (HB.WalkGraph.Travel), once per pair; least(a, b), what seconds can never be below (walking
-- straight, or straight to the master nearest a, the quickest flight and straight on from the
-- master nearest b). All searches of one working out share BUDGET cells;
-- once they are spent the rest of its ways are straight-line estimates, so a big walk graph
-- gives an estimated order rather than a slow one. pause is called at each cost asked and
-- between parts of the searches (HB.WalkGraph.Travel).
local BUDGET = 2000
local function costs(pause)
	local world, flights, memo, budget = {}, {}, {}, { left = BUDGET }
	local function at(p)
		if world[p] == nil then
			local c, wx, wy = HB.MinimapMath.WorldPos(p.map, p.x, p.y)
			world[p] = c and { c, wx, wy } or false
		end
		return world[p]
	end
	local function yards(a, b)
		pause()
		local u, v = at(a), at(b)
		if not (u and v and u[1] == v[1]) then return nil end
		return math.sqrt((u[2] - v[2]) ^ 2 + (u[3] - v[3]) ^ 2)
	end
	-- this toon's known flight masters on continent c and their timed flights, made once
	local function flightsOn(c, map)
		if not flights[c] then
			local nodes = HB.Flights.Known(map)
			local list, least = HB.WalkGraph.Flights(nodes, pause), math.huge
			for _, f in ipairs(list) do least = math.min(least, f.fly) end
			flights[c] = { nodes = nodes, list = list, least = least }
		end
		return flights[c]
	end
	-- seconds at a run from p straight to the nearest of the masters f.nodes, once per place
	local master = {}
	local function toMaster(p, u, f)
		if master[p] == nil then
			local best = math.huge
			for _, n in ipairs(f.nodes) do best = math.min(best, math.sqrt((u[2] - n.x) ^ 2 + (u[3] - n.y) ^ 2)) end
			master[p] = best / HB.WalkGraph.RUN
		end
		return master[p]
	end
	local function seconds(a, b)
		pause()
		local u, v = at(a), at(b)
		if not (u and v and u[1] == v[1]) then return nil end
		memo[a] = memo[a] or {}
		if memo[a][b] == nil then
			local f = flightsOn(u[1], a.map)
			memo[a][b] = HB.WalkGraph.Travel(u[1], u[2], u[3], v[2], v[3], f.nodes, { flights = f.list, budget = budget, pause = pause }).seconds
		end
		return memo[a][b]
	end
	local function least(a, b)
		local d = yards(a, b)   -- pauses
		if not d then return nil end
		local u = at(a)
		local f = flightsOn(u[1], a.map)
		return math.min(d / HB.WalkGraph.RUN, toMaster(a, u, f) + f.least + toMaster(b, at(b), f))
	end
	return { yards = yards, seconds = seconds, least = least }
end

-- Of the places placeOf(i) gives for i = 1..n, the index of the one quickest to reach from
-- from (cost.seconds), the lowest index on a tie; ways are costed in order of cost.least and
-- only while one can still beat the best. nil when no cost is known.
local function quickest(n, placeOf, from, cost)
	local list = {}
	for i = 1, n do
		local least = cost.least(from, placeOf(i))
		if least then list[#list + 1] = { i = i, least = least } end
	end
	table.sort(list, function(p, q) return p.least < q.least or p.least == q.least and p.i < q.i end)
	local bestI, bestS
	for _, c in ipairs(list) do
		if bestS and c.least > bestS then break end
		local s = cost.seconds(from, placeOf(c.i))
		if s and (not bestS or s < bestS or s == bestS and c.i < bestI) then bestI, bestS = c.i, s end
	end
	return bestI
end

-- the place on map nearest to from (a place, nil when the toon is elsewhere), else the first
-- one on map, else the first one; nil for none
local function nearest(places, map, from, yards)
	local best, bestD
	for _, p in ipairs(places) do
		if p.map == map then
			local d = from and yards(from, p)
			if d and (not bestD or d < bestD) then best, bestD = p, d end
			best = best or p
		end
	end
	return best or places[1]
end

local function questLevel(id, fallback) return HB.QuestDB.Level(id) or fallback end

-- a step's ID: its kind and its quest IDs in order ("accept:1,2")
local function stepId(kind, quests)
	local ids = {}
	for i, id in ipairs(quests) do ids[i] = id end
	table.sort(ids)
	return kind .. ":" .. table.concat(ids, ",")
end

-- steps of one kind whose places pass same(a, b) join the first of them: one run
local function runs(list, same)
	local out = {}
	for _, s in ipairs(list) do
		local into
		for _, r in ipairs(out) do
			if #r.quests < RUN_MOST and r.place and s.place and r.place.map == s.place.map and same(r.place, s.place) then
				into = r
				break
			end
		end
		if into then
			into.quests[#into.quests + 1] = s.quests[1]
			into.titles[#into.titles + 1] = s.titles[1]
			into.places[#into.places + 1] = s.place
			into.escort = into.escort or s.escort
			for id in pairs(s.wingUnknown or {}) do
				into.wingUnknown = into.wingUnknown or {}
				into.wingUnknown[id] = true
			end
			into.level = math.min(into.level, s.level)
		else
			out[#out + 1] = s
		end
	end
	for _, s in ipairs(out) do s.id = stepId(s.kind, s.quests) end
	return out
end

-- With the team mode on, in a run the quests the leader's automatic share takes come first,
-- then those each toon takes at the giver itself (HB.Quests.NotShared), so the followers are
-- there by then; the run points at its first quest's giver.
local function sharedFirst(s)
	local list = {}
	for i, id in ipairs(s.quests) do
		list[i] = { id = id, title = s.titles[i], place = s.places[i], rank = HB.Quests.NotShared(id) and 2 or 1, at = i }
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.at < b.at
	end)
	for i, q in ipairs(list) do s.quests[i], s.titles[i], s.places[i] = q.id, q.title, q.place end
	s.questID, s.title, s.place = s.quests[1], s.titles[1], s.places[1]
end

local function byLevel(a, b)
	if a.level ~= b.level then return a.level < b.level end
	return a.id < b.id
end

local KIND_RANK = { turnin = 1, accept = 2, ["do"] = 3 }   -- inside a visit: a turn-in may open the next quest there

-- Visits: a step joins the first visit on its map whose anchor is within RUN yards (anchors
-- taken in map, level and step order, so the grouping never depends on the input order);
-- inside a visit turn-ins come first, then accepts, then do steps.
local function visits(list, yards)
	table.sort(list, function(a, b)
		if a.place.map ~= b.place.map then return a.place.map < b.place.map end
		return byLevel(a, b)
	end)
	local out = {}
	for _, s in ipairs(list) do
		local into
		for _, v in ipairs(out) do
			local d = v.place.map == s.place.map and yards(v.place, s.place)
			if d and d <= RUN then
				into = v
				break
			end
		end
		if into then
			into[#into + 1] = s
			into.level = math.min(into.level, s.level)
		else
			out[#out + 1] = { s, place = s.place, level = s.level, id = s.id }
		end
	end
	for _, v in ipairs(out) do
		table.sort(v, function(a, b)
			if a.kind ~= b.kind then return KIND_RANK[a.kind] < KIND_RANK[b.kind] end
			return byLevel(a, b)
		end)
	end
	return out
end

-- the visits' steps into out, quickest next (to its anchor) from from, then from each visit's
-- last step (a place; nil: the lowest-level visit first); a visit with no known cost from
-- there comes in level order
local function tour(list, from, cost, out)
	table.sort(list, byLevel)
	while #list > 0 do
		local bestI = from and quickest(#list, function(i) return list[i].place end, from, cost)
		local v = table.remove(list, bestI or 1)
		for _, s in ipairs(v) do out[#out + 1] = s end
		from = v[#v].place   -- the visit's last stop
	end
end

-- The route: map's visits first, quickest next from from (where the toon stands; nil when it
-- is elsewhere); then each other map, entered at the visit quickest to reach from the last
-- stop, the map with the quickest such visit next; maps with no known cost (another continent)
-- by their lowest level, then map ID; last the steps without a place, in level order.
local function order(list, map, from, cost)
	local byMap, nowhere = {}, {}
	for _, s in ipairs(list) do
		if s.place then
			byMap[s.place.map] = byMap[s.place.map] or {}
			table.insert(byMap[s.place.map], s)
		else
			nowhere[#nowhere + 1] = s
		end
	end
	local out = {}
	if map then
		tour(visits(byMap[map] or {}, cost.yards), from, cost, out)
		byMap[map] = nil
	end
	local maps = {}
	for m, list2 in pairs(byMap) do
		local v = visits(list2, cost.yards)
		local level = v[1].level
		for _, one in ipairs(v) do level = math.min(level, one.level) end
		maps[#maps + 1] = { map = m, visits = v, level = level }
	end
	table.sort(maps, function(a, b)
		if a.level ~= b.level then return a.level < b.level end
		return a.map < b.map
	end)
	local last = out[#out] and out[#out].place or from
	while #maps > 0 do
		local flat = {}   -- every map's visits in turn, so the quickest one names its map
		for i, m in ipairs(maps) do
			for _, v in ipairs(m.visits) do flat[#flat + 1] = { i, v.place } end
		end
		local best = last and quickest(#flat, function(k) return flat[k][2] end, last, cost)
		tour(table.remove(maps, best and flat[best][1] or 1).visits, last, cost, out)
		last = out[#out].place
	end
	table.sort(nowhere, byLevel)
	for _, s in ipairs(nowhere) do out[#out + 1] = s end
	return out
end

local function step(kind, id, title, level, place)
	return { kind = kind, quests = { id }, titles = { title }, places = { place }, questID = id, title = title, level = level,
		place = place }
end

-- skips are kept per character, per quest and kind ("accept:47"): a run's ID changes with
-- its members, a quest's skip does not
local function skips()
	HaploBoxCharDB.guideSkips = HaploBoxCharDB.guideSkips or {}
	return HaploBoxCharDB.guideSkips
end
local function skipped(kind, id) return skips()[kind .. ":" .. id] == true end

-- ---------------------------------------------------------------- the pick
-- The player's choice of zone or dungeon and level range, per character: { map, min, max,
-- any (true: every quest the toon can take, no min or max), dungeon (the id of a dungeon or
-- wing the quest facts list; then no map), profession (a skill line, or 0 for all of the
-- toon's professions; then nothing else), route (the key of a levelling route, RouteGuide.lua;
-- then nothing else) }, each nil for the default (the toon's map; two levels under to three over). A stored value the
-- client does not take is left out.
local whole = HB.QuestDB.IsID   -- a whole positive number

local function clientMap(map)
	if not whole(map) then return nil end
	local ok, info = pcall(C_Map.GetMapInfo, map)
	return ok and type(info) == "table" and map or nil
end

-- a dungeon the quest facts still list, by its id (as Dungeons gives it), else nil
local function knownDungeon(id)
	if not whole(id) then return nil end
	for _, d in ipairs(HB.QuestDB.Dungeons() or {}) do
		if d.id == id then return d end
	end
end

local function cleanPick(p)
	if type(p) ~= "table" then return nil end
	-- a route that cannot be read now (HaploLeveling missing, or not answering yet): the default
	if p.route ~= nil then return HB.RouteGuide.Valid(p.route) and { route = p.route } or nil end
	if p.profession ~= nil and HB.ProfessionGuide.Valid(p.profession) then return { profession = p.profession } end
	local known = knownDungeon(p.dungeon)
	local dungeon = known and known.id
	local map, min, max = not dungeon and clientMap(p.map) or nil, whole(p.min) and p.min, whole(p.max) and p.max
	local any = p.any == true or nil
	if any or not (min and max and min <= max) then min, max = nil, nil end
	if not (map or min or any or dungeon) then return nil end
	return { map = map, min = min, max = max, any = any, dungeon = dungeon }
end

-- the pick, nil for the default
function G.Pick() return cleanPick(HaploBoxCharDB.guidePick) end

-- a map's name as the client gives it, else "map <id>"
local function mapName(map)
	local ok, info = pcall(C_Map.GetMapInfo, map)
	return (ok and HB.ReadField(info, "name", "string")) or ("map " .. map)
end
G.MapName = mapName

-- The zones the picker offers, by name: { { map, name } }: the zones of the toon's
-- continent as the client lists them, and the saved pick also when it lies elsewhere.
-- blizzard: guide-zones
function G.Zones()
	local out, seen = {}, {}
	local here = HB.Read("number", C_Map.GetBestMapForUnit, "player")
	local types = HB.ReadField(Enum, "UIMapType", "table")
	local parentOf = HB.ReadField(MapUtil, "GetMapParentInfo", "function")
	local ok, continent = false, nil
	if here and types and parentOf then ok, continent = pcall(parentOf, here, types.Continent) end
	local id = ok and HB.ReadField(continent, "mapID", "number")
	local listed, zones = false, nil
	if id then listed, zones = HB.PCall(C_Map.GetMapChildrenInfo, id, types.Zone, true) end
	for _, z in ipairs(listed and HB.Readable(zones, "table") or {}) do
		local map, name = HB.ReadField(z, "mapID", "number"), HB.ReadField(z, "name", "string")
		if whole(map) and name and not seen[map] then
			seen[map] = true
			out[#out + 1] = { map = map, name = name }
		end
	end
	local pick = G.Pick()
	if pick and pick.map and not seen[pick.map] then out[#out + 1] = { map = pick.map, name = mapName(pick.map) } end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

local function areaOf(questID)
	local g = HB.QuestDB.Gates(questID)
	return g and g.zoneOrSort
end

-- the NPCs a quest touches (a set): its givers and turn-in NPCs, the creatures of its
-- objectives (hidden ones included), and those that drop the items its objectives need or
-- the item that starts it; not the item its giver hands over
local function questNpcs(questID)
	local Q, out = HB.QuestDB, {}
	local function add(list)
		for _, id in ipairs(list or {}) do out[id] = true end
	end
	local function droppers(items)
		for _, item in ipairs(items or {}) do
			local from = Q.ItemSources(item)
			add(from and from.npcs)
		end
	end
	local givers, ends = Q.Givers(questID), Q.TurnIns(questID)
	add(givers and givers.npcs)
	droppers(givers and givers.items)
	add(ends and ends.npcs)
	for _, o in ipairs(Q.Objectives(questID) or {}) do
		if o.kind == "creature" or o.kind == "killcredit" then add(o.ids) end
		if o.kind == "item" then droppers(o.ids) end
		droppers({ o.item })
		for _, ref in ipairs(o.refs or {}) do
			if ref.kind == "npc" then add({ ref.id }) elseif ref.kind == "item" then droppers({ ref.id }) end
		end
	end
	return out
end

-- Whether a quest is one of a dungeon's (by its area; the facts' raid quests are not). In a
-- wing also by the NPCs it touches: one touching an NPC of that wing is in it; one touching
-- none of the dungeon's wing NPCs is in every wing, and the second value is true: its wing
-- is not known (the step's wingUnknown).
local function ofDungeon(d, questID, area)
	if not (area ~= nil and d.areas[area] == true and HB.QuestDB.IsRaid(questID) ~= true) then return false end
	if not d.npcs then return true end
	local other = false
	for id in pairs(questNpcs(questID)) do
		if d.npcs[id] then return true end
		other = other or d.wingNpcs[id] == true
	end
	return not other, not other
end

-- a quest to take the guide offers a step for: not one to do again, the toon at its level, not skipped
local function takeable(q, level)
	return not q.repeatable and q.requiredLevel <= level and not skipped("accept", q.questID)
end

-- the level band of the guide's quests: every level, the pick's, else two levels under the
-- toon's to three over
local function band(pick, level)
	if pick.any then return { kind = "all" } end
	return { kind = "range", min = pick.min or level - BELOW, max = pick.max or level + ABOVE }
end

-- The quests a chain's earlier quest holds back: one whose predecessor (a quest whose
-- nextQuestInChain names it, as the source states it) is among the guide's own quests,
-- offered or taken, waits until that one is turned in. A predecessor the toon cannot take
-- holds nothing (breadcrumbs, other races' starts); links that come back round (damaged
-- data) hold nothing either.
local function chainHeld(accepts, logged)
	local present, after = {}, {}
	for _, s in ipairs(accepts) do present[s.questID] = true end
	for _, q in ipairs(logged) do present[q.questID] = true end
	for id in pairs(present) do
		local g = HB.QuestDB.Gates(id)
		local n = g and g.nextQuestInChain
		if whole(n) and n ~= id and present[n] then after[id] = n end
	end
	local function reaches(id, target)
		local seen = {}
		while id and not seen[id] do
			if id == target then return true end
			seen[id] = true
			id = after[id]
		end
		return false
	end
	local out = {}
	for id, n in pairs(after) do
		if not reaches(n, id) then out[n] = true end
	end
	return out
end

local function workOut(team, pause)
	local T = HB.QuestTargets
	local level = HB.Read("number", UnitLevel, "player")
	if not level then return {} end
	local pick = G.Pick() or {}
	if pick.route then return HB.RouteGuide.Steps(pick.route, pause) end
	if pick.profession then return HB.ProfessionGuide.Steps(pick.profession, skips(), pause) end
	local here, x, y = HB.MinimapMath.PlayerMapPosition()
	local map = pick.map or here
	local from = map == here and x and { map = here, x = x, y = y } or nil   -- where the toon stands, when on map
	local cost = costs(pause)
	local dungeon = pick.dungeon and knownDungeon(pick.dungeon)   -- else the zone guide
	local function wanted(questID, area)
		if not dungeon then return true end
		return ofDungeon(dungeon, questID, area)
	end
	-- a dungeon's quests are done inside: the place is its entrance nearest the player
	local door = dungeon and nearest(dungeon.entrances, map, from, cost.yards)
	local inside = door and { map = door.map, x = door.x, y = door.y, kind = "dungeon", id = dungeon.id }
	local accepts, dos, turnIns = {}, {}, {}
	for _, q in ipairs(T.Givers(band(pick, level))) do
		pause()
		local mine, unknown = wanted(q.questID, q.zone)
		if takeable(q, level) and mine then
			local s = step("accept", q.questID, q.title or T.Title(q.questID), q.level, nearest(q.places, map, from, cost.yards))
			s.escort = HB.QuestDB.StartsForGroup(q.questID) == true   -- the escort check runs at the NPC
			s.wingUnknown = unknown and { [q.questID] = true } or nil
			accepts[#accepts + 1] = s
		end
	end
	for _, q in ipairs(T.Quests()) do
		pause()
		local id = q.questID
		local kind = q.complete and "turnin" or "do"
		local mine, unknown = wanted(id, dungeon and areaOf(id))
		mine = mine and not skipped(kind, id)
		local wingUnknown = unknown and { [id] = true } or nil
		if mine and kind == "turnin" then
			local s = step("turnin", id, T.Title(id), questLevel(id, level), nearest(q.turnIns, map, from, cost.yards))
			s.wingUnknown = wingUnknown
			turnIns[#turnIns + 1] = s
		elseif mine then
			local places = {}
			for _, rec in ipairs(q.records) do
				for _, p in ipairs(rec.places) do places[#places + 1] = p end
			end
			local place = inside   -- in the dungeon: its entrance, or no place when none is known
			if not dungeon then place = nearest(places, map, from, cost.yards) end
			local s = step("do", id, T.Title(id), questLevel(id, level), place)
			s.id, s.dungeon, s.wingUnknown = stepId("do", { id }), dungeon and dungeon.id, wingUnknown
			dos[#dos + 1] = s
		end
	end
	local wait = chainHeld(accepts, T.Quests())
	for i = #accepts, 1, -1 do if wait[accepts[i].questID] then table.remove(accepts, i) end end
	accepts = runs(accepts, function(a, b)
		local d = cost.yards(a, b)
		return d ~= nil and d <= RUN
	end)
	for _, s in ipairs(team and accepts or {}) do sharedFirst(s) end   -- before the route, at its real first giver
	turnIns = runs(turnIns, function(a, b) return a.kind == b.kind and a.id == b.id end)
	if dungeon then   -- take them all, then each one inside, then hand them in
		table.sort(dos, byLevel)
		local all = order(accepts, map, from, cost)
		for _, s in ipairs(dos) do all[#all + 1] = s end
		for _, s in ipairs(order(turnIns, map, from, cost)) do all[#all + 1] = s end
		return all
	end
	local all = {}
	for _, list in ipairs({ accepts, dos, turnIns }) do
		for _, s in ipairs(list) do all[#all + 1] = s end
	end
	return order(all, map, from, cost)
end

-- ---------------------------------------------------------------- the arrow

-- blizzard: guide-arrow
local REPOINT = {}   -- as lastStep: no key equals it, so the arrow is worked out again
local lastStep = REPOINT   -- the key (pointKey) the arrow was last worked out for; at start: point once, also with no step
local lastQuests = {}                -- the quests of that step: the game picks one itself once accepted
local toldZygor = false

-- where the guide put the user waypoint last ({ map, x, y }) and the quest it pointed the
-- arrow at last, kept per character so a reload still knows its own.
-- On a route nothing of a step is saved (RouteGuide.lua), so there both are kept for the
-- session only. At the session's start the guide takes what it would have set for the saved
-- step, read again from the route, to be its own: the step's quest when the arrow points at
-- a quest in the log, else its place; nothing when the game's arrow is not the guide's to set.
local onRoute   -- { point, quest } while a route is the pick
local function routeArrow()
	local pick = G.Pick()
	if not (pick and pick.route) then
		onRoute = nil
		return nil
	end
	if not onRoute then
		local s, ready = HB.RouteGuide.Current(pick.route)
		if not ready then return {} end
		onRoute = {}
		local arrowPart = HB.GetModule("guidearrow")
		if s and not (arrowPart and arrowPart.enabled and not HB.db.guideArrowGameWaypoint) then
			local p = s.place
			if s.questID and s.kind ~= "accept" and HB.QuestTargets.InLog(s.questID) then
				onRoute.quest = s.questID
			elseif p then
				onRoute.point = { map = p.map, x = p.x, y = p.y }
			end
		end
	end
	return onRoute
end
local function pinned()
	local r = routeArrow()
	if r then return r.point end
	return HaploBoxCharDB.guidePoint
end
local function pin(p)
	local r = routeArrow()
	if r then r.point = p else HaploBoxCharDB.guidePoint = p end
end
local function tracked()
	local r = routeArrow()
	if r then return r.quest end
	return HaploBoxCharDB.guideQuest
end
local function track(id)
	local r = routeArrow()
	if r then r.quest = id else HaploBoxCharDB.guideQuest = id end
end

-- the user waypoint on the map: "none", "ours" (where the guide put it last) or "other";
-- one the game cannot tell is someone else's
local function waypoint()
	local ok, point = HB.PCall(C_Map.GetUserWaypoint)
	if not ok then return "other" end
	if point == nil then return "none" end
	point = HB.Readable(point, "table")
	local map = point and HB.ReadField(point, "uiMapID", "number")
	local pos = point and HB.ReadField(point, "position", "table")
	local x, y = pos and HB.ReadField(pos, "x", "number"), pos and HB.ReadField(pos, "y", "number")
	local mine = pinned()
	if mine and map == mine.map and x and y and math.abs(x - mine.x) < 1e-4 and math.abs(y - mine.y) < 1e-4 then
		return "ours"
	end
	return "other"
end

-- a quest the arrow points at that is the guide's: the one it set, or one of its last
-- step's quests (the game points at a quest it just accepted by itself)
local function questOurs(quest) return quest ~= 0 and (quest == tracked() or lastQuests[quest] == true) end

-- the arrow is free for the guide: it points at nothing, or still at what the guide set
local function free()
	local quest = HB.Read("number", C_SuperTrack.GetSuperTrackedQuestID)
	local onPoint = HB.Read("boolean", C_SuperTrack.IsSuperTrackingUserWaypoint)
	if quest == nil or onPoint == nil then return false end
	if onPoint then return waypoint() == "ours" end
	return quest == 0 or questOurs(quest)
end

-- blizzard: guide-arrow
local function inInstance() return HB.Read("boolean", IsInInstance) == true end

-- a step with no place: the guide's own arrow and pin go, so they do not point at an old step
local function clear()
	local quest = HB.Read("number", C_SuperTrack.GetSuperTrackedQuestID)
	if quest and questOurs(quest) then HB.Call(C_SuperTrack.SetSuperTrackedQuestID, 0) end
	if waypoint() == "ours" then HB.Call(C_Map.ClearUserWaypoint) end
	track(nil)
	pin(nil)
end

-- With HaploBox's guide arrow on: the guide lets go of what it set itself (the quest it
-- super-tracked, the waypoint it put), never a quest or waypoint the player chose
local function release()
	local quest = HB.Read("number", C_SuperTrack.GetSuperTrackedQuestID)
	if quest and quest ~= 0 and quest == tracked() then HB.Call(C_SuperTrack.SetSuperTrackedQuestID, 0) end
	if waypoint() == "ours" then HB.Call(C_Map.ClearUserWaypoint) end
	track(nil)
	pin(nil)
end

-- point the arrow at step s; nil: no step
local function point(s)
	-- the guide arrow part starts after this one: read at the call
	local arrowPart = HB.GetModule("guidearrow")
	if arrowPart and arrowPart.enabled and not HB.db.guideArrowGameWaypoint then release() return end
	if C_AddOns.IsAddOnLoaded(ZYGOR) then
		if not toldZygor then
			toldZygor = true
			HB.print("the guide's arrow is off while Zygor is loaded")
		end
		return
	end
	local p = s and s.place
	-- inside the dungeon: no point; only the guide's own goes, also while the player tracks another
	if p and p.kind == "dungeon" and inInstance() then clear() return end
	if not free() then return end
	if not p then clear() return end
	if s.questID and s.kind ~= "accept" and p.kind ~= "dungeon" and HB.QuestTargets.InLog(s.questID) then
		HB.Call(C_SuperTrack.SetSuperTrackedQuestID, s.questID)
		track(s.questID)
		return
	end
	if waypoint() == "other" or not HB.Call(C_Map.CanSetUserWaypointOnMap, p.map) then return end
	HB.Call(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(p.map, p.x, p.y))
	HB.Call(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
	track(nil)
	pin({ map = p.map, x = p.x, y = p.y })
end

-- ---------------------------------------------------------------- the team

-- where this toon stands on one quest of a step: done (ahead counts as done), cannot (it
-- can never take it), behind, or unknown
local function questState(kind, id)
	local index = HB.QuestTargets.LogIndex(id)
	if not index then return "unknown" end
	local turned = HB.QuestTargets.TurnedIn(id)   -- also one turned in a moment ago
	if turned then return "done" end
	if index > 0 then
		if kind == "accept" then return "done" end
		if kind == "turnin" then return "behind" end
		local complete = HB.Read("boolean", C_QuestLog.IsComplete, id)
		if complete == nil then return "unknown" end
		return complete and "done" or "behind"
	end
	if turned == nil then return "unknown" end
	local cannot = HB.QuestTargets.CannotTake(id)
	if cannot == nil then return "unknown" end
	return cannot and "cannot" or "behind"
end

-- a step's state for this toon: behind if any quest is, else unknown if any is, else
-- cannot when it can take none of them, else done
local ANSWERS = { done = true, cannot = true, behind = true, unknown = true }
local function stepState(kind, ids)
	local unknown, done = false, false
	for _, id in ipairs(ids) do
		local s = questState(kind, id)
		if s == "behind" then return "behind" end
		if s == "unknown" then unknown = true end
		if s == "done" then done = true end
	end
	return unknown and "unknown" or done and "done" or "cannot"
end
local function cleared(state) return state == "done" or state == "cannot" end

local KINDS = { accept = true, ["do"] = true, turnin = true }

-- "<id>,<id>" from another toon: the quest IDs, at most RUN_MOST; nil when malformed or empty
local function questList(list)
	local ids = {}
	for id in list:gmatch("[^,]+") do
		id = HB.WireNumber(id)
		if not id or id < 1 or #ids >= RUN_MOST then return nil end
		ids[#ids + 1] = id
	end
	return #ids > 0 and ids or nil
end
local queue = {}     -- the leader's team queue of steps; its head is the current step
local waiting        -- the names the head waits for, or nil while the team is being asked
local waitingGroup   -- the group (HB.LeadingKey) those names were for
local rebuild, askTeam, job

-- a profession or a route picked: each toon follows its own, with no team queue and no leader's step
local function alone()
	local pick = G.Pick()
	return pick ~= nil and (pick.profession ~= nil or pick.route ~= nil)
end

local function teamMode()
	return HB.db.guideTeam and not off() and not alone() and HB.IAmLeader() and #HB.TeamMembersInGroup("any") > 0
end

local asker = HB.TeamAsk("V", {
	epochKey = "guideEpoch", window = 3, name = "guide",
	-- "<kind>|<id>,<id>": how this toon stands on that step
	answer = function(_, payload)
		local kind, list = payload:match("^(%a+)|([%d,]+)$")
		local ids = KINDS[kind] and questList(list)
		return ids and stepState(kind, ids) or nil
	end,
	read = function(_, reply) return ANSWERS[reply] and reply or nil end,
	done = function(c)
		local head = queue[1]
		if job or not (head and head.id == c.data and teamMode()) then return end   -- answers about the old steps
		if c.stale then askTeam() return end   -- something changed while it was asked: ask again
		local names = { states = {} }
		if not cleared(stepState(head.kind, head.quests)) then names[#names + 1] = HB.ShortName(HB.UnitIdent("player")) end
		for _, name in ipairs(HB.TeamMembersInGroup("any")) do
			local said = c.answers[HB.Norm(name)]
			if not cleared(said) then names[#names + 1] = HB.ShortName(name) end
			names.states[#names.states + 1] = { name = name, state = said }
		end
		if #names > 0 then
			waiting, waitingGroup = names, c.group
			HB.Notify("GuideChanged")
			return
		end
		table.remove(queue, 1)   -- the whole team is past it
		rebuild()
	end,
})

-- what a toon's quest report (TeamQuests) says about a step's quests, as text to compare
local function reported(name, s)
	local parts = {}
	for _, id in ipairs(s.quests) do
		local kind, q, turned = HB.TeamQuests.State(name, id)
		if not kind then return "" end
		local objs = {}
		for _, o in ipairs(q and q.objectives or {}) do objs[#objs + 1] = o.have .. "/" .. o.need end
		parts[#parts + 1] = id .. ":" .. (q and tostring(q.complete) or "-") .. ":" .. table.concat(objs, ",")
			.. (turned and ":t" or "")
	end
	return table.concat(parts, ";")
end

-- Ask the team about the head. An ask about it already out stays, unless what it asks
-- about changed since (the leader's own state, or a toon's quest report): then it is
-- stale, and asked again when it ends. An ask about another step is dropped.
function askTeam()
	local head = queue[1]
	if not (head and teamMode()) then
		asker.Drop()
		return
	end
	local c = asker.Current()
	if c and c.data == head.id then
		if c.mine ~= stepState(head.kind, head.quests) then c.stale = true end
		for name, said in pairs(c.reports) do
			if reported(name, head) ~= said then c.stale = true end
		end
		return
	end
	asker.Drop()
	if waiting and waiting.states then   -- the answers were for the last ask: not shown while a new one runs
		waiting.states = nil
		HB.Notify("GuideChanged")
	end
	c = asker.Ask(head.kind .. "|" .. table.concat(head.quests, ","), head.id)
	if c then
		c.mine, c.reports = stepState(head.kind, head.quests), {}
		for _, name in ipairs(HB.TeamMembersInGroup("any")) do c.reports[name] = reported(name, head) end
	end
end

-- step s without the quests already queued for its kind (a run taken a quest at a time
-- leaves the rest of it in the new order as another step); nil when none is left
local function unqueued(s, queued)
	local quests, titles, places = {}, {}, {}
	for i, id in ipairs(s.quests) do
		if not queued[s.kind .. ":" .. id] then
			local n = #quests + 1
			quests[n], titles[n], places[n] = id, s.titles[i], s.places and s.places[i]
		end
	end
	if #quests == 0 then return nil end
	if #quests == #s.quests then return s end
	local out = {}
	for k, v in pairs(s) do out[k] = v end
	out.quests, out.titles, out.questID, out.title = quests, titles, quests[1], titles[1]
	if s.places then out.places, out.place = places, places[1] end
	out.id = stepId(s.kind, quests)
	return out
end

-- the keys an undone skip brought back: with the team mode, their steps go to the queue's
-- head at the next enqueue
local restored

-- the leader's new order into the queue: restored steps first, then queued steps stay (with
-- their new data while the order still has them), new ones join at the end; skipped ones go
local function enqueue(mine)
	local byId, kept, queued, out = {}, {}, {}, {}
	for _, s in ipairs(mine) do byId[s.id] = s end
	local function add(s)
		out[#out + 1] = s
		for _, id in ipairs(s.quests) do queued[s.kind .. ":" .. id] = true end
	end
	for _, s in ipairs(restored and mine or {}) do
		local back = false
		for _, id in ipairs(s.quests) do if restored[s.kind .. ":" .. id] then back = true end end
		local rest = back and unqueued(s, queued)
		if rest then
			add(rest)
			kept[s.id] = true
		end
	end
	restored = nil
	for _, s in ipairs(queue) do
		local fresh = byId[s.id] or s
		local live = false
		for _, id in ipairs(fresh.quests) do if not skipped(fresh.kind, id) then live = true end end
		local rest = live and unqueued(fresh, queued)   -- less what a restored step took
		if rest then
			add(rest)
			kept[s.id] = true
		end
	end
	for _, s in ipairs(mine) do
		local rest = not kept[s.id] and unqueued(s, queued)
		if rest then add(rest) end
	end
	queue = out
end

-- ---------------------------------------------------------------- the leader's step on a follower
-- O|<epoch>|<seq>|<kind>|<id,id>|<map>|<x>|<y>|<placeKind>|<placeId>[|<id,id>], or O|<epoch>|<seq>|none;
-- a step in a dungeon whose entrance is not known has "-" for map, x and y and the dungeon's place kind and id;
-- the last list, when there is one, names the step's quests whose dungeon wing is not known
-- (leader -> group): the team's current step; O|? (follower -> group): asks for it. The
-- epoch (HB.LoginEpoch) grows across a reload and the sequence within one, so a follower
-- takes only a newer step. A follower holds it while it comes from the stored leader in
-- its group and is not older than STEP_EXPIRES; the leader sends it again every
-- STEP_RESEND, so one lost message or a leader gone silent cannot keep an old step.
local STEP_RESEND, STEP_EXPIRES, STEP_ANSWER_GAP, STEP_ASK_GAP = 30, 90, 1, 5
local PLACE_KINDS = { npc = true, object = true, area = true, dungeon = true }
local stepEpoch, stepSeq, lastSent, stepTicker = nil, 0, nil, nil
local lastAnswer, lastRequest = -math.huge, -math.huge
local held   -- the leader's last message while it holds: { sender, step (nil: none), at }
local versions = {}   -- per sender: the last epoch and sequence taken, kept past expiry

local function stepPayload(s)
	if not s then return "none" end
	local p = s.place
	local place = p and string.format("%d|%.4f|%.4f|%s|%s", p.map, p.x, p.y, PLACE_KINDS[p.kind] and p.kind or "-", p.id or "-")
		or s.dungeon and ("-|-|-|dungeon|" .. s.dungeon)   -- in a dungeon whose entrance is not known
		or "-|-|-|-|-"
	local unknown = {}
	for _, id in ipairs(s.quests) do
		if s.wingUnknown and s.wingUnknown[id] then unknown[#unknown + 1] = id end
	end
	local wings = #unknown > 0 and ("|" .. table.concat(unknown, ",")) or ""
	return s.kind .. "|" .. table.concat(s.quests, ",") .. "|" .. place .. wings
end

-- the leader: send the team's step when it changed since the last send (force: also when not)
local function sendStep(force)
	local payload = teamMode() and stepPayload(queue[1]) or "none"
	if not force and (payload == lastSent or (payload == "none" and lastSent == nil)) then return end
	stepEpoch = stepEpoch or HB.LoginEpoch("guideStepEpoch")
	stepSeq = stepSeq + 1
	lastSent = payload
	HB.SendGroup("O|" .. stepEpoch .. "|" .. stepSeq .. "|" .. payload)
end

local function resendStep()
	if job then job.resend = true return end
	if teamMode() and GetTime() - lastAnswer >= STEP_ANSWER_GAP then
		lastAnswer = GetTime()
		sendStep(true)
	end
end

-- the leader's 30 s resend runs only while the team mode does
local function keepSending()
	if teamMode() then
		stepTicker = stepTicker or C_Timer.NewTicker(STEP_RESEND, function() if teamMode() and not job then sendStep(true) end end)
	elseif stepTicker then
		stepTicker:Cancel()
		stepTicker = nil
	end
end

local function parseStep(rest)
	local kind, list, map, x, y, pkind, pid, unknownList =
		rest:match("^(%a+)|([%d,]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|?([%d,]*)$")
	local quests = KINDS[kind] and questList(list)
	if not quests then return nil end
	local wingUnknown
	for _, id in ipairs(unknownList ~= "" and questList(unknownList) or {}) do
		for _, q in ipairs(quests) do
			if q == id then
				wingUnknown = wingUnknown or {}
				wingUnknown[id] = true
			end
		end
	end
	local titles = {}
	for i, id in ipairs(quests) do titles[i] = HB.QuestTargets.Title(id) end
	local place
	map, x, y = HB.WireNumber(map), HB.Finite(tonumber(x), 0, 1), HB.Finite(tonumber(y), 0, 1)
	if map and map > 0 and x and y then
		place = { map = map, x = x, y = y, kind = PLACE_KINDS[pkind] and pkind or nil, id = HB.WireNumber(pid) }
	end
	return { id = stepId(kind, quests), kind = kind, quests = quests, titles = titles, questID = quests[1], title = titles[1],
		place = place, dungeon = pkind == "dungeon" and HB.WireNumber(pid) or nil, wingUnknown = wingUnknown, leader = true }
end

-- the follower: the leader's step while it holds; nil otherwise (and a held one goes)
local function leaderStep()
	if held and (GetTime() - held.at >= STEP_EXPIRES or HB.IAmLeader()
		or not (HB.IsLeaderName(held.sender) and HB.InGroup(held.sender))) then
		held = nil
	end
	return held and held.step
end

local function requestStep()
	if held or HB.IAmLeader() or #HB.TeamMembersInGroup("any") == 0 or GetTime() - lastRequest < STEP_ASK_GAP then return end
	lastRequest = GetTime()
	HB.SendGroup("O|?")
end

local function onStep(sender, msg, channel)
	if msg == "O|?" then
		if HB.TeamMemberHere(sender) then resendStep() end
		return
	end
	if not HB.LeaderAsks(sender, channel) then return end
	local e, s, rest = msg:match("^O|(%d+)|(%d+)|(.+)$")
	e, s = HB.WireNumber(e), HB.WireNumber(s)
	if not (e and s) then return end
	local from = HB.Norm(sender)
	local v = versions[from]
	if v and (e < v.epoch or (e == v.epoch and s <= v.seq)) then return end
	local got = rest ~= "none" and parseStep(rest) or nil
	if rest ~= "none" and not got then return end
	versions[from] = { epoch = e, seq = s }
	held = { sender = sender, step = got, at = GetTime() }
	C_Timer.After(STEP_EXPIRES, function() if held and GetTime() - held.at >= STEP_EXPIRES then rebuild() end end)
	rebuild()
end

-- the follower's steps: the leader's step first, then its own without that step
local function withLeader(list)
	local s = leaderStep()
	if not s then
		requestStep()
		return list
	end
	local out = { s }
	for _, o in ipairs(list) do if o.id ~= s.id then out[#out + 1] = o end end
	return out
end

-- what the arrow was worked out for: the step and its place, so a step that keeps its ID
-- but moves (an objective done elsewhere) is pointed at again
local function pointKey(s)
	if not s then return nil end
	local p = s.place
	local key = s.id .. (p and ("@" .. p.map .. ":" .. p.x .. ":" .. p.y) or "")
	if p and p.kind == "dungeon" then key = key .. (inInstance() and "#in" or "#out") end   -- in or out: point again
	return key
end

local OFF = {}   -- lastStep while switched off: switching on points again
local source     -- HB.QuestDB.SourceKey() the queue was worked out from

-- the steps worked out (list, from workOut; nil while switched off) become the current ones
local function publish(list)
	leaderStep()   -- drops a held step that no longer holds, also while this toon leads
	if HB.QuestDB.SourceKey() ~= source then   -- the other source's steps: the team's queue starts again
		source = HB.QuestDB.SourceKey()
		queue, waiting, lastStep = {}, nil, REPOINT
	end
	if off() then
		queue, waiting, restored, steps = {}, nil, nil, {}
		sendStep()
		keepSending()
		if lastStep ~= OFF then release() end
		lastStep, lastQuests = OFF, {}
		return
	end
	if teamMode() then
		enqueue(list)
		steps = queue
	else
		queue, waiting, restored = {}, nil, nil
		steps = alone() and list or withLeader(list)
	end
	sendStep()
	keepSending()
	local head = steps[1]
	local key = pointKey(head)
	if key == lastStep then return end
	waiting = nil
	point(head)   -- no steps left: the guide's own arrow and pin go, as for a step with no place
	lastStep, lastQuests = key, {}
	for _, q in ipairs(head and head.quests or {}) do lastQuests[q] = true end
end

-- A rebuild works the steps out in a job that runs at most SLICE ms a beat; the steps stay
-- as they were until it ends, then all of it applies at once. A newer rebuild drops a job
-- under way, so only steps worked out from the latest state apply; a quest log update that
-- changes nothing the targets give (HB.QuestTargets.Changes) leaves it running, so the log's
-- frequent updates cannot keep a long job from ending. While a job runs the old step is not
-- sent, asked about or moved on; a request to send it waits for the new steps.
local SLICE = 3
-- job (declared above): { co, deadline, changes (HB.QuestTargets.Changes at its start), resend,
-- list (once worked out), updates (the quest targets' updates when it began to wait for one) }

local function apply(list, resend)
	local seq = stepSeq
	publish(list)
	askTeam()
	if resend and stepSeq == seq then resendStep() end   -- the new step not sent already
	HB.Notify("GuideChanged")
end

-- a finished job applies once the quest targets' update waiting when it finished has run
-- (it may drop the job): every event seen until then is in what the job is checked against
local function land(j)
	if job ~= j then return end
	local pending, updates = HB.QuestTargets.Pending()
	if pending and updates == (j.updates or updates) then
		j.updates = updates
		C_Timer.After(0, function() land(j) end)
		return
	end
	job = nil
	apply(j.list, j.resend)
end

local function run(j)
	if job ~= j then return end   -- dropped for a newer one
	j.deadline = debugprofilestop() + SLICE
	local ok, list = coroutine.resume(j.co)
	if not ok then job = nil error(list, 0) end
	if coroutine.status(j.co) ~= "dead" then C_Timer.After(0, function() run(j) end) return end
	j.list = list
	land(j)
end

function rebuild()
	local pick = G.Pick()
	HB.RouteGuide.StandBy(not off() and pick ~= nil and pick.route ~= nil)
	if off() then
		job = nil
		apply(nil)
		return
	end
	local j = { resend = job and job.resend, changes = HB.QuestTargets.Changes() }
	local function pause() if debugprofilestop() > j.deadline then coroutine.yield() end end
	j.co = coroutine.create(function() return workOut(teamMode(), pause) end)
	job = j
	run(j)
end

local function questsChanged()
	if job and HB.QuestTargets.Changes() == job.changes then return end
	rebuild()
end

-- The steps, in order: { id ("accept:47,60", "do:12", "turnin:12,13"), kind, quests,
-- titles (one per quest), places (one per quest, on this toon's own steps), questID, title
-- and place (the first's; place { map, x, y } in 0-1 units, nil: none), level, escort (a quest that starts for the whole group), dungeon (on a
-- step done in a dungeon: its id, as Dungeons gives it), wingUnknown (in a dungeon's wing: a set of the quests
-- whose wing is not known) }. A profession's step (ProfessionGuide.lua) has no quests and no
-- questID; its kind is train, buy, craft, gather or wait, and it carries profession (the
-- name) and skip (the key that skips it, nil when it cannot be skipped). Callback
-- "GuideChanged" after they are worked out.
function G.Steps() return steps end

-- With the team mode on: the names the current step waits for ({} when none), or
-- "asking" while the team has not answered yet; nil otherwise.
function G.Waiting()
	if not (queue[1] and teamMode()) then return nil end
	if waiting and waitingGroup ~= HB.LeadingKey() then return "asking" end   -- another group since
	return waiting or "asking"
end

local STEP_TEXT = { accept = "Take", ["do"] = "Do", turnin = "Hand in" }

-- the title of a step's i-th quest, marked when its dungeon wing is not known
function G.QuestTitle(s, i)
	return s.titles[i] .. (s.wingUnknown and s.wingUnknown[s.quests[i]] and " (wing not known)" or "")
end

-- a step as one line: "Take: A, B (escort)"
function G.Text(s)
	if s.profession then return s.profession .. ": " .. s.title end
	if not STEP_TEXT[s.kind] then return s.title end   -- a route's step that is not a quest's
	local titles = {}
	for i in ipairs(s.titles) do titles[i] = G.QuestTitle(s, i) end
	return STEP_TEXT[s.kind] .. ": " .. table.concat(titles, ", ") .. (s.escort and " (escort)" or "")
end

-- With the team mode on and the answers of the last ask in: each team toon in the group
-- with its answer about the current step ({ name, state }; state done, cannot, behind,
-- unknown, or nil when it did not answer); nil otherwise, also while a newer ask runs.
function G.TeamStates()
	local names = G.Waiting()
	return type(names) == "table" and names.states or nil
end

-- the line under the current step naming who it waits for; nil when it waits for nobody
function G.WaitingText()
	local names = G.Waiting()
	if names == "asking" then return "Asking the team" end
	if names and #names > 0 then return "Waiting for: " .. table.concat(names, ", ") end
end

-- this session's skips, newest last: the keys each one added (a key skipped already is not
-- its own, so undoing it cannot bring back an earlier skip); a route's skip is { route, step }:
-- the position it moved on from
local undo = {}

-- Saves the pick (nil: the default) and works the steps out from it; a new pick starts the
-- team's queue again, and the guide's arrow moves to the new current step unless the player
-- picked another target.
function G.SetPick(p)
	local was, new = G.Pick(), cleanPick(p)
	if (was and was.route) ~= (new and new.route) then
		release()   -- a route keeps what the guide set apart: let go of it under the pick that set it
		for i = #undo, 1, -1 do
			if undo[i].route then table.remove(undo, i) end
		end
	end
	HaploBoxCharDB.guidePick = new
	queue, waiting, lastStep = {}, nil, REPOINT
	rebuild()
end

function G.Off() return off() end

-- Switches the guide off or on for this character (saved); off lets go of only the quest and
-- waypoint the guide set itself.
function G.SetOff(v)
	HaploBoxCharDB.guideOff = v and true or nil
	rebuild()
end

-- whether this toon can skip a step: not the leader's (only the leader moves it on), nor a
-- profession's step nothing can take the place of
function G.CanSkip(s) return not s.leader and (s.profession == nil or s.skip ~= nil) end

-- skip a step for this character: each of its quests, for this kind of step; a profession's
-- recipe is left out from then on
function G.Skip(s)
	if not G.CanSkip(s) then return end
	if s.route then   -- a route has no skip keys: its position moves on
		local before = HB.RouteGuide.Skip(s)
		if before then undo[#undo + 1] = { route = s.route, step = before } end
		rebuild()
		return
	end
	local added, keys = {}, { s.skip }   -- a profession's step has one key, or none when it cannot be skipped
	for _, id in ipairs(s.quests) do keys[#keys + 1] = s.kind .. ":" .. id end
	for _, key in ipairs(keys) do
		if not skips()[key] then
			skips()[key] = true
			added[#added + 1] = key
		end
	end
	if #added > 0 then undo[#undo + 1] = added end
	rebuild()
end

-- whether this session has a skip to undo
function G.CanUndo() return #undo > 0 end

-- brings back the steps of this session's last skip
function G.UndoSkip()
	local keys = table.remove(undo)
	if not keys then return end
	if keys.route then
		HB.RouteGuide.GoTo(keys.route, keys.step)
		rebuild()
		return
	end
	restored = {}
	for _, key in ipairs(keys) do
		skips()[key] = nil
		restored[key] = true
	end
	rebuild()
end

function M:OnEnable()
	asker.Enable(self)
	self:RegisterEvent("ZONE_CHANGED_NEW_AREA", rebuild)
	local function groupChanged()
		rebuild()
		resendStep()
	end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", groupChanged)
	self:RegisterEvent("PARTY_LEADER_CHANGED", groupChanged)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", groupChanged)   -- the group is known by then: a follower asks for the step
	self:RegisterCallback("TeamChanged", groupChanged)   -- a HaploBox handover comes without a game event
	self:RegisterComm("O", onStep)
	self:RegisterCallback("TeamQuestsChanged", function() if not job then askTeam() end end)
	self:RegisterCallback("ProfessionPathChanged", function() if alone() then rebuild() end end)
	self:RegisterCallback("RoutesChanged", function()   -- a saved route may be readable only now
		local saved = HaploBoxCharDB.guidePick
		if type(saved) == "table" and saved.route ~= nil then rebuild() end
	end)
	self:RegisterCallback("SettingChanged", function(key)
		if key == "guideTeam" then rebuild() end
		if key == "guideArrowGameWaypoint" then   -- the game's waypoint on or off: point again
			lastStep = REPOINT
			rebuild()
		end
	end)
	self:RegisterSlash("guide", function(rest)
		if rest == "window" then HB.GuideWindow.Toggle() return end
		if rest == "off" or rest == "on" then
			G.SetOff(rest == "off")
			HB.print(rest == "off" and "guide: off on this character (|cffffff00/hb guide on|r switches it on)" or "guide: on")
			return
		end
		if rest ~= "unskip" then
			HB.print("|cffffff00/hb guide window|r opens the guide window; |cffffff00/hb guide off|r and |cffffff00on|r switch it for this character; |cffffff00/hb guide unskip|r brings back every step you skipped")
			return
		end
		for _, u in ipairs(undo) do   -- a route: back to where this session's first skip on it was
			if u.route then
				HB.RouteGuide.GoTo(u.route, u.step)
				break
			end
		end
		HaploBoxCharDB.guideSkips = nil
		undo = {}
		rebuild()
		HB.print("guide: every skipped step is back")
	end, "window | off | on | unskip - open the guide window; switch the guide off or on for this character; bring back the guide steps you skipped (on a levelling route: those skipped since the last reload)")
	HB.QuestTargets.Use(questsChanged)
end
