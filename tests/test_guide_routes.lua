-- The guide worked out from HaploBox's shipped facts (GuideFacts.lua) and followed through one
-- zone band per test: each step is done as the game would see it, and the route is checked
-- against the facts: the place of every step is one the facts give that quest, a chain's
-- next quest is taken only after the one before is handed in, and no quest is offered that
-- the facts deny the toon's race. The numbers of each run are printed for the guide's notes.

local facts = HaploBox.GuideFacts()
local NEAR = 0.0005
local LOG_MOST = 20
local STEP_CAP = 600

local function pointsOf(kind, id)
	local e = facts[kind] and facts[kind][id]
	return e and e.points or {}
end

-- the places the facts give a quest for a step of this kind
local function support(kind, id)
	local q, out = facts.quests[id] or {}, {}
	local function add(list) for _, p in ipairs(list or {}) do out[#out + 1] = p end end
	local function from(who)
		for _, n in ipairs(who and who.npcs or {}) do add(pointsOf("npcs", n)) end
		for _, o in ipairs(who and who.objects or {}) do add(pointsOf("objects", o)) end
	end
	if kind == "accept" then from(q.starts)
	elseif kind == "turnin" then from(q.ends)
	else
		for _, list in pairs(q.places or {}) do add(list) end
		for _, o in ipairs(q.objectives or {}) do
			if o.type == "monster" then add(pointsOf("npcs", o.objectId))
			elseif o.type == "gameObject" then add(pointsOf("objects", o.objectId))
			elseif o.type == "item" then from(facts.items[o.objectId]) end
		end
	end
	return out
end

local function supported(kind, id, place)
	for _, p in ipairs(support(kind, id)) do
		if p[1] == place.map and math.abs(p[2] - place.x) <= NEAR and math.abs(p[3] - place.y) <= NEAR then return true end
	end
	return false
end

local function inLog(id)
	for i, q in ipairs(W.quests) do if q.id == id then return i end end
end

-- follows the guide on one zone; returns what happened; setup (optional) runs after login
local function follow(zone, faction, race, level, min, max, x, y, setup)
	W.faction, W.race = faction, race
	W.levels = { player = level }
	W.quests, W.questsDone = {}, {}
	W.map = { id = zone, x = x, y = y, w = 3000, h = 2000 }
	login({ questFacts = "haplobox", modules = { guides = true } }, standardTeam("Haplo"))
	if setup then setup() end
	HB.Guide.SetPick({ map = zone, min = min, max = max })
	advance(1)
	local run = { accepted = {}, turnedIn = {}, steps = 0, accepts = 0, turnins = 0, dos = 0, noPlace = 0, offPlace = {},
		denied = {}, heldBack = {} }
	local function onZone(t) return not t.place or t.place.map == zone end
	local n = 0
	while true do
		local list = HB.Guide.Steps()
		local s = list[1]
		if s and #W.quests >= LOG_MOST and s.kind == "accept" then   -- a full log: the first other step on the zone
			s = nil
			for _, t in ipairs(list) do
				if t.kind ~= "accept" and onZone(t) then s = t break end
			end
			if not s then
				for _, t in ipairs(list) do
					if t.kind == "accept" and onZone(t) then
						for _, id in ipairs(t.quests) do run.heldBack[id] = true end
					end
				end
				break
			end
		end
		if not s or (s.place and s.place.map ~= zone) then break end
		n = n + 1
		assert(n <= STEP_CAP, zone .. ": the step cap was reached at " .. s.id)
		run.steps = n
		for i, id in ipairs(s.quests) do
			local place = s.places and s.places[i] or (i == 1 and s.place) or nil
			if not place then run.noPlace = run.noPlace + 1
			elseif not supported(s.kind, id, place) then
				run.offPlace[#run.offPlace + 1] = s.kind .. ":" .. id .. " at " .. place.map .. " " .. place.x .. " " .. place.y
			end
			local races = (facts.quests[id] or {}).races
			if type(races) == "table" then
				local ok = false
				for _, r in ipairs(races) do ok = ok or r == race[3] end
				if not ok then run.denied[#run.denied + 1] = id end
			end
			local at = inLog(id)
			if s.kind == "accept" then
				assert(not at and not W.questsDone[id], zone .. ": " .. id .. " offered while taken or handed in")
				if #W.quests < LOG_MOST then
					W.quests[#W.quests + 1] = { title = "Quest " .. id, id = id }
					run.accepted[id] = n
					run.accepts = run.accepts + 1
					fire("QUEST_ACCEPTED", id)
				else
					run.heldBack[id] = true
				end
			elseif s.kind == "do" then
				assert(at and not W.quests[at].complete, zone .. ": do " .. id .. " not an open quest of the log")
				W.quests[at].complete = true
				run.dos = run.dos + 1
			else
				assert(at and W.quests[at].complete, zone .. ": hand-in of " .. id .. " not a complete quest of the log")
				table.remove(W.quests, at)
				W.questsDone[id] = true
				run.turnedIn[id] = n
				run.turnins = run.turnins + 1
				fire("QUEST_TURNED_IN", id, 0, 0)
			end
		end
		if s.place then W.map.x, W.map.y = s.place.x, s.place.y end
		fire("QUEST_LOG_UPDATE")
		advance(1)
	end
	for id in pairs(run.heldBack) do if run.accepted[id] then run.heldBack[id] = nil end end   -- taken once there was room
	return run
end

local links = 0

-- the quests whose stated next quest is each quest
local before = {}
for id, q in pairs(facts.quests) do
	if q.next then
		before[q.next] = before[q.next] or {}
		table.insert(before[q.next], id)
	end
end

-- the checks every zone run passes; the numbers printed
local function count(set)
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	return n
end

local function check(name, run)
	print(("routes %s: %d steps, %d accepts, %d done, %d turn-ins, %d without a known place, %d quests held back by a full log")
		:format(name, run.steps, run.accepts, run.dos, run.turnins, run.noPlace, count(run.heldBack)))
	eq(#run.offPlace, 0, name .. ": steps at places the facts do not give: " .. table.concat(run.offPlace, "; "))
	eq(#run.denied, 0, name .. ": quests the facts deny the race: " .. table.concat(run.denied, ","))
	assert(run.accepts > 0 and run.turnins > 0, name .. ": quests taken and handed in")
	for id, at in pairs(run.accepted) do
		for _, p in ipairs(before[id] or {}) do
			if run.accepted[p] or run.turnedIn[p] then
				local done = run.turnedIn[p]
				assert(done and done < at, name .. ": " .. id .. " taken at step " .. at .. " before " .. p .. " was handed in")
				links = links + 1
			end
		end
	end
end

local HUMAN, ORC = { "Human", "Human", 1 }, { "Orc", "Orc", 2 }

test("routes: Elwynn Forest for a Human, levels 1 to 12", function()
	check("Elwynn Forest", follow(1429, "Alliance", HUMAN, 12, 1, 12, 0.48, 0.42))
end)

test("routes: Westfall for a Human, levels 9 to 20", function()
	check("Westfall", follow(1436, "Alliance", HUMAN, 20, 9, 20, 0.56, 0.47))
end)

test("routes: Durotar for an Orc, levels 1 to 12", function()
	check("Durotar", follow(1411, "Horde", ORC, 12, 1, 12, 0.43, 0.68))
end)

test("routes: The Barrens for an Orc, levels 10 to 25", function()
	check("The Barrens", follow(1413, "Horde", ORC, 25, 10, 25, 0.52, 0.30))
	assert(links > 0, "a chain's next quest taken after the one before, in at least one zone")
end)

-- the guide worked out again (HB.Guide.SetPick) with the toon at 20 places over the zone, on a
-- fresh quest log, its beats run one by one: the mean time a working out takes and the longest
-- beat, in seconds; the toon is put back where it stood
local function rebuilds(zone, min, max)
	local most, sum, x, y, after, held = 0, 0, W.map.x, W.map.y, C_Timer.After, {}
	C_Timer.After = function(d, fn) if d == 0 then held[#held + 1] = fn else after(d, fn) end end
	local function timed(fn)
		local t = os.clock()
		fn()
		most, sum = math.max(most, os.clock() - t), sum + os.clock() - t
	end
	for i = 1, 20 do
		W.map.x, W.map.y = 0.1 + (i % 5) * 0.2, 0.1 + math.floor((i - 1) / 5) * 0.25
		timed(function() HB.Guide.SetPick({ map = zone, min = min, max = max }) end)
		while #held > 0 do timed(table.remove(held, 1)) end
	end
	C_Timer.After = after
	W.map.x, W.map.y = x, y
	return sum / 20, most
end

test("routes: Elwynn Forest on a walk graph over the whole zone with 40 flight masters, timed", function()
	local plainMean, plainMost
	local plain = follow(1429, "Alliance", HUMAN, 12, 1, 12, 0.48, 0.42, function() plainMean, plainMost = rebuilds(1429, 1, 12) end)
	local travelled, nodes, mean, most, perRebuild = 0, {}, nil, nil, nil
	local run = follow(1429, "Alliance", HUMAN, 12, 1, 12, 0.48, 0.42, function()
		local _, nx, wy = HB.MinimapMath.WorldPos(1429, 0, 0)
		local _, sx, ey = HB.MinimapMath.WorldPos(1429, 1, 1)
		local n, s = math.floor(nx / 20), math.floor(sx / 20)
		local w, e = math.floor(wy / 20), math.floor(ey / 20)
		local grid = {}
		for ax = math.min(n, s), math.max(n, s) do grid[#grid + 1] = cellRun({ ax, w }, { ax, e }) end
		for ay = math.min(w, e), math.max(w, e) do grid[#grid + 1] = cellRun({ n, ay }, { s, ay }) end
		walkedGround(grid)
		local legs = {}
		for i = 1, 40 do
			local name = "N" .. i
			nodes[i] = { name = name, x = nx + (sx - nx) * (i % 5) / 5, y = wy + (ey - wy) * math.floor(i / 5) / 8 }
			legs[name] = {}
			for j = 1, 40 do if j ~= i and math.abs(j - i) <= 3 then legs[name]["N" .. j] = math.abs(j - i) * 300 end end
		end
		HB.FlightData = { legs = { Alliance = legs }, times = { Alliance = {} } }
		HB.Flights.Known = function() return nodes end
		local travel, flights = HB.WalkGraph.Travel, HB.WalkGraph.Flights
		HB.WalkGraph.Travel = function(...)
			local t = os.clock()
			local out = travel(...)
			travelled = travelled + os.clock() - t
			return out
		end
		HB.WalkGraph.Flights = function(...)
			local t = os.clock()
			local out = flights(...)
			travelled = travelled + os.clock() - t
			return out
		end
		mean, most = rebuilds(1429, 1, 12)
		perRebuild = travelled / 20
	end)
	check("Elwynn Forest, walk graph", run)
	eq(run.steps .. " " .. run.accepts .. " " .. run.turnins, plain.steps .. " " .. plain.accepts .. " " .. plain.turnins,
		"the same steps, in an order by travel time")
	print(("routes: Elwynn Forest worked out in %.0f ms on average, the longest beat %.0f ms, travel costs %.0f of it; straight costs %.0f, %.0f (test runner, not the game)")
		:format(mean * 1000, most * 1000, perRebuild * 1000, plainMean * 1000, plainMost * 1000))
end)
