-- The quest facts' parity report (/hb questfacts parity): for each HB.QuestDB call and for
-- the features built on them, how many IDs each source answers, leaves unknown (nil) or
-- answers empty, and how many answers agree. Both sources are read side by side through
-- HB.QuestDB.Backend without switching the picked one; HaploBox's own lists are what
-- players were seen doing, so they are reported as observed (partial) even when they
-- match. Only counts are kept (questFactsParity, the same in every profile).
local HB = HaploBox
local R = {}
HB.QuestParity = R
HB.Profiles.AccountKey("questFactsParity")

local PER_FRAME = 300
local CHAT_LINES = 40
local SERVICES = { "QUEST_GIVER", "VENDOR", "FLIGHT_MASTER", "TRAINER", "SPIRIT_HEALER", "INNKEEPER", "BANKER",
	"BATTLEMASTER", "AUCTIONEER", "STABLEMASTER", "REPAIR" }
local TOWN_OBJECTS = { "Mailbox", "Meeting Stone" }
local CLASSES = { "same", "differ", "subset", "questie", "own", "neither", "emptyQuestie", "emptyOwn" }
local WORDS = { same = "same", differ = "differ", subset = "own fewer", questie = "QuestieDB only", own = "own only",
	neither = "neither", emptyQuestie = "QuestieDB empty", emptyOwn = "own empty" }

local job   -- the report under way: { rows, order, steps, step, i, context, q, o }

local function row(rows, order, name, note)
	if not rows[name] then
		local r = { note = note }
		for _, c in ipairs(CLASSES) do r[c] = 0 end
		rows[name], order[#order + 1] = r, name
	end
	return rows[name]
end
local function add(r, class) r[class] = r[class] + 1 end

-- one answer each, compared as values; nil is not known
local function scalar(r, a, b)
	if a == nil and b == nil then add(r, "neither")
	elseif b == nil then add(r, "questie")
	elseif a == nil then add(r, "own")
	elseif a == b then add(r, "same")
	else add(r, "differ") end
end

-- two ID lists compared as sets: subset when every own member is in QuestieDB's and own has fewer
local function set(r, a, b)
	if a and #a == 0 then add(r, "emptyQuestie") end
	if b and #b == 0 then add(r, "emptyOwn") end
	if a == nil and b == nil then return add(r, "neither") end
	if b == nil then return add(r, "questie") end
	if a == nil then return add(r, "own") end
	local inA, na, nb, inside = {}, 0, 0, true
	for _, v in ipairs(a) do if not inA[v] then inA[v], na = true, na + 1 end end
	local inB = {}
	for _, v in ipairs(b) do
		if not inB[v] then
			inB[v], nb = true, nb + 1
			if not inA[v] then inside = false end
		end
	end
	if inside and na == nb then add(r, "same") elseif inside then add(r, "subset") else add(r, "differ") end
end

local function present(list) if list == nil then return nil end return #list > 0 end

local function union(a, b)
	local seen, out = {}, {}
	for _, list in ipairs({ a or {}, b or {} }) do
		for _, id in ipairs(list) do if not seen[id] then seen[id], out[#out + 1] = true, id end end
	end
	table.sort(out)
	return out
end

-- the character as each source's Eligible takes it (QuestTargets' me())
local function character(source)
	local raceID, classID = select(3, UnitRace("player")), select(3, UnitClass("player"))
	local level = HB.Read("number", UnitLevel, "player")
	local race = source.RaceMask(raceID)
	if not (level and race and type(classID) == "number") then return nil end
	return { level = level, race = race, class = 2 ^ (classID - 1), raceID = raceID, classID = classID }
end

-- what must stay the same while the report runs: both sources, the character, the client
local function context()
	return table.concat({ tostring(rawget(_G, "LibQuestieDB")), tostring(HB.QuestFacts.Key()),
		tostring(HB.Read("number", UnitLevel, "player")), tostring(select(3, UnitRace("player"))),
		tostring(select(3, UnitClass("player"))), tostring((GetBuildInfo())) }, "|")
end

-- the objectives as a set of "kind:first ID" (order differs between the sources); own
-- entries of an unknown kind are counted apart
local function entries(list, unknown)
	if not list then return nil end
	local out = {}
	for _, e in ipairs(list) do
		if e.kind == "unknown" then unknown.n = unknown.n + 1
		else out[#out + 1] = e.kind .. ":" .. tostring(e.ids and e.ids[1]) end
	end
	return out
end

local function anyPlaces(source, by)
	for _, kind in ipairs({ "npc", "object" }) do
		for _, id in ipairs(by and by[kind .. "s"] or {}) do
			if present(source.Spawns(kind, id)) then return true end
		end
	end
	return false
end

-- each quest: the per-call rows, then what the features can do with it
local function quest(j, id)
	local q, o, rows, order = j.q, j.o, j.rows, j.order
	local raw = j.facts and j.facts.quests[id]
	local function r(name, note) return row(rows, order, name, note) end
	local bq, bo = q.Basics(id), o.Basics(id)
	scalar(r("Basics.requiredLevel"), bq and bq.requiredLevel, bo and bo.requiredLevel)
	scalar(r("Basics.questLevel"), bq and bq.questLevel, bo and bo.questLevel)
	scalar(r("Level"), q.Level(id), o.Level(id))
	local gq, go = q.Gates(id), o.Gates(id)
	local next = gq and gq.nextQuestInChain
	scalar(r("Gates.nextQuestInChain", "QuestieDB 0 is none; own nil is not known"), next ~= 0 and next or nil, go and go.nextQuestInChain)
	scalar(r("Gates.zoneOrSort"), gq and gq.zoneOrSort ~= 0 and gq.zoneOrSort or nil, go and go.zoneOrSort)
	scalar(r("Gates.other", "own: not stated"), gq and (gq.unchecked or #(gq.all or {}) + #(gq.any or {}) + #(gq.exclusiveTo or {}) > 0) or nil, nil)
	scalar(r("Eligible (this character)"), j.cq and q.Eligible(id, j.cq), j.co and o.Eligible(id, j.co))
	scalar(r("StartsForGroup"), q.StartsForGroup(id), o.StartsForGroup(id))
	scalar(r("IsRaid"), q.IsRaid(id), o.IsRaid(id))
	scalar(r("ProvidesItem"), q.ProvidesItem(id), o.ProvidesItem(id))
	scalar(r("Prerequisites", "known or not"), q.Prerequisites(id) ~= nil or nil, nil)
	scalar(r("Details", "known or not"), q.Details(id) ~= nil or nil, nil)
	scalar(r("Name.quest"), q.Name("quest", id), o.Name("quest", id))
	local givQ, givO = q.Givers(id), o.Givers(id)
	local turnQ, turnO = q.TurnIns(id), o.TurnIns(id)
	for _, kind in ipairs({ "npcs", "objects" }) do
		-- own lists: only what the tables state (a missing kind is not known, not empty)
		set(r("Givers." .. kind, "own observed"), givQ and givQ[kind], raw and raw.starts and raw.starts[kind])
		set(r("TurnIns." .. kind, "own observed"), turnQ and turnQ[kind], raw and raw.ends and raw.ends[kind])
	end
	set(r("Givers.items", "own: not stated"), givQ and givQ.items, nil)
	local unknown = { n = 0 }
	local objQ, objO = q.Objectives(id), o.Objectives(id)
	scalar(r("Objectives.count"), objQ and #objQ, objO and #objO)
	set(r("Objectives.entries", "kind and first ID, order ignored"), entries(objQ, unknown), entries(objO, unknown))
	local u = r("Objectives.unknownKind", "own entries of a kind not read")
	u.own = u.own + unknown.n
	set(r("Items", "own: objective items only"), q.Items(id), o.Items(id))
	-- features, as capability counts
	-- a feature row counts the quests each source can serve (same: both can)
	local function feature(name, a, b) scalar(r("feature: " .. name, "capability, not observed play"), a or nil, b or nil) end
	feature("guide: a giver with places", givQ and anyPlaces(q, givQ), givO and anyPlaces(o, givO))
	feature("turn-in with places", turnQ and anyPlaces(q, turnQ), turnO and anyPlaces(o, turnO))
	local function objectivePlaces(list)
		for _, e in ipairs(list or {}) do if present(e.spawns) then return true end end
		return list and false
	end
	feature("objective places", objectivePlaces(objQ), objectivePlaces(objO))
	feature("tracker and team: objectives known", objQ ~= nil, objO ~= nil)
	feature("auto pickup: known not for the group", q.StartsForGroup(id) == false, false)
	for _, by in ipairs({ givQ, givO, turnQ, turnO }) do
		for _, obj in ipairs(by and by.objects or {}) do j.objects[obj] = true end
	end
end

local function npc(j, id)
	local q, o = j.q, j.o
	local function r(name, note) return row(j.rows, j.order, name, note) end
	scalar(r("Name.npc"), q.Name("npc", id), o.Name("npc", id))
	local sq, so = q.Spawns("npc", id), o.Spawns("npc", id)
	scalar(r("Spawns.npc", "has places"), present(sq), present(so))
	local fq, fo = q.Services(id), o.Services(id)
	local function has(flags, b) if flags and b then return HB.QuestDB.HasBit(flags, b) end end
	for _, name in ipairs(SERVICES) do
		local bo = j.bitsO and j.bitsO[name]
		local a = has(fq, j.bitsQ and j.bitsQ[name])   -- true, false, or nil when not known
		local b = has(fo, bo) or nil                    -- own: a service not recorded is not known
		local s = r("Services." .. name, bo and "own recorded only" or "own: not recorded")
		if a and b then add(s, "same") elseif a then add(s, "questie") elseif b and a == false then add(s, "differ")
		elseif b then add(s, "own") else add(s, "neither") end
	end
end

local function object(j, id)
	local function r(name, note) return row(j.rows, j.order, name, note) end
	scalar(r("Name.object"), j.q.Name("object", id), j.o.Name("object", id))
	scalar(r("Spawns.object", "has places"), present(j.q.Spawns("object", id)), present(j.o.Spawns("object", id)))
end

local function item(j, id)
	local q = j.q
	local raw = j.facts and j.facts.items[id]
	local function r(name, note) return row(j.rows, j.order, name, note) end
	scalar(r("Name.item"), q.Name("item", id), j.o.Name("item", id))
	local src = q.ItemSources(id)
	set(r("ItemSources.npcs", "own observed"), src and src.npcs, raw and raw.npcs)
	set(r("ItemSources.objects", "own observed"), src and src.objects, raw and raw.objects)
	local sale = q.ItemSale(id)
	set(r("ItemSale.vendors", "own observed"), sale and sale.vendors, raw and raw.vendors)
	-- own class from the instant info only: the report asks the game to load nothing
	local class = raw and raw.vendors and HB.ItemClass(id)
	scalar(r("ItemSale.class"), sale and sale.class, class)
	scalar(r("ItemSale.level", "own: read by the caller from the game"), sale and sale.level, nil)
end

-- the steps: each a list of IDs and what to do with one
local function steps(j)
	local q, o = j.q, j.o
	return {
		{ "quests", union(q.QuestIDs(), o.QuestIDs()), quest },
		{ "NPCs", union(q.NpcIDs(), o.NpcIDs()), npc },
		{ "objects", function()
			local list = {}
			for id in pairs(j.objects) do list[#list + 1] = id end
			for _, name in ipairs(TOWN_OBJECTS) do list = union(list, union(q.ObjectsNamed(name), o.ObjectsNamed(name))) end
			table.sort(list)
			return list
		end, object },
		{ "items", union(q.ItemIDs(), o.ItemIDs()), item },
	}
end

local function line(name, r)
	local parts = {}
	for _, c in ipairs(CLASSES) do if r[c] > 0 then parts[#parts + 1] = WORDS[c] .. " " .. r[c] end end
	return name .. (r.note and (" (" .. r.note .. ")") or "") .. ": " .. table.concat(parts, ", ")
end

local function finish(j, why)
	job = nil
	local q, o = j.q, j.o
	local function r(name, note) return row(j.rows, j.order, name, note) end
	local dq, do_ = q.Dungeons(), o.Dungeons()
	scalar(r("Dungeons", "count; own: not answered yet"), dq and #dq, do_ and #do_)
	for _, name in ipairs(TOWN_OBJECTS) do set(r("ObjectsNamed." .. name), q.ObjectsNamed(name), o.ObjectsNamed(name)) end
	local facts = j.facts
	HB.db.questFactsParity = { at = time(), build = (GetBuildInfo()), result = why or "done",
		questie = q.Status(), own = o.Status(), source = facts and facts.source, rows = j.rows }
	HB.print("quest facts parity: " .. (why or "done") .. (j.compare and "" or " (QuestieDB not loaded: own answers only, no comparison)"))
	for i, name in ipairs(j.order) do
		if i > CHAT_LINES then
			HB.print((#j.order - CHAT_LINES) .. " more rows in the saved report")
			break
		end
		HB.print(line(name, j.rows[name]))
	end
end

local function run(j)
	if job ~= j then return end   -- restarted or ended
	if context() ~= j.context then return finish(j, "stopped: a source, the character or the client changed") end
	local s = j.steps[j.step]
	if not s then return finish(j) end
	if type(s[2]) == "function" then s[2] = s[2]() end
	local last = math.min(j.i + PER_FRAME - 1, #s[2])
	for k = j.i, last do s[3](j, s[2][k]) end
	j.i = last + 1
	if j.i > #s[2] then j.step, j.i = j.step + 1, 1 end
	C_Timer.After(0, function() run(j) end)
end

-- a source's calls; one it does not have answers nil (not known), as HB.QuestDB does
local function answers(source)
	return setmetatable({}, { __index = function(_, name) return source[name] or function() end end })
end

-- Starts the report (a running one starts over). Without QuestieDB loaded, it counts
-- HaploBox's own answers only.
function R.Start()
	local q, o = answers(HB.QuestDB.Backend("questie")), answers(HB.QuestDB.Backend("haplobox"))
	local j = { rows = {}, order = {}, step = 1, i = 1, objects = {}, q = q, o = o, context = context(),
		facts = o.Key(), compare = rawget(_G, "LibQuestieDB") ~= nil }
	j.cq, j.co = character(q), character(o)
	j.bitsQ, j.bitsO = q.NpcFlagBits(), o.NpcFlagBits()
	j.steps = steps(j)
	job = j
	HB.print("quest facts parity: started; the result comes in chat and is saved")
	C_Timer.After(0, function() run(j) end)
end
