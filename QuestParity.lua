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
local REPEATABLE = 1   -- the specialFlags bit of a quest done again, in both sources
local SERVICES = { "QUEST_GIVER", "VENDOR", "FLIGHT_MASTER", "TRAINER", "SPIRIT_HEALER", "INNKEEPER", "BANKER",
	"BATTLEMASTER", "AUCTIONEER", "STABLEMASTER", "REPAIR" }
local TOWN_OBJECTS = { "Mailbox", "Meeting Stone" }
local GATE_IDS = { "availableStartingWith", "availableUntilCompleted", "disabledByQuest", "nextQuestInChain", "parentQuest",
	"breadcrumbForQuestId", "zoneOrSort" }
local GATE_LISTS = { "all", "any", "exclusiveTo" }
local NOT_COMPARED = "not compared: HasBit, IsID, Native, SourceKey, Revision, Key, Changed, Backend, Walks (helpers and the walk graph's data); RaceMask, NpcFlagBits (each source's own encoding)"
local CLASSES = { "same", "observed", "differ", "subset", "questie", "own", "neither", "emptyQuestie", "emptyOwn" }
local WORDS = { same = "same", observed = "same as far as observed", differ = "differ", subset = "own fewer",
	questie = "QuestieDB only", own = "own only", neither = "neither", emptyQuestie = "QuestieDB empty", emptyOwn = "own empty" }

local job   -- the report under way

local function add(r, class, n) r[class] = r[class] + (n or 1) end

-- one answer each, compared as values; nil is not known, false is an answer
local function scalar(r, a, b)
	if a == nil and b == nil then add(r, "neither")
	elseif b == nil then add(r, "questie")
	elseif a == nil then add(r, "own")
	elseif a == b then add(r, "same")
	else add(r, "differ") end
end

-- whether each side states a field at all, where the two encode it differently
local function stated(r, a, b) scalar(r, a ~= nil or nil, b ~= nil or nil) end

-- two lists compared with their repeats (a multiset): own fewer when each own member is
-- in QuestieDB's at least as often and own has fewer. partial: own's list is what was
-- observed, so the same members are "same as far as observed", never "same".
local function list(r, a, b, partial)
	if a and #a == 0 then add(r, "emptyQuestie") end
	if b and #b == 0 then add(r, "emptyOwn") end
	if a == nil and b == nil then return add(r, "neither") end
	if b == nil then return add(r, "questie") end
	if a == nil then return add(r, "own") end
	local n = {}
	for _, v in ipairs(a) do n[v] = (n[v] or 0) + 1 end
	local inside = true
	for _, v in ipairs(b) do
		n[v] = (n[v] or 0) - 1
		if n[v] < 0 then inside = false end
	end
	if not inside then add(r, "differ")
	elseif #b < #a then add(r, "subset")
	elseif partial then add(r, "observed")
	else add(r, "same") end
end

local function present(places) if places == nil then return nil end return #places > 0 end

-- the IDs of both lists, sorted, and how many each side alone and both have
local function union(a, b)
	local seen, out = {}, {}
	for _, id in ipairs(a or {}) do if seen[id] == nil then seen[id], out[#out + 1] = 1, id end end
	for _, id in ipairs(b or {}) do
		if seen[id] == nil then seen[id], out[#out + 1] = 2, id elseif seen[id] == 1 then seen[id] = 3 end
	end
	local counts = { 0, 0, 0 }
	for _, v in pairs(seen) do counts[v] = counts[v] + 1 end
	table.sort(out)
	return out, counts
end

-- the character as each source's Eligible takes it (QuestTargets' me())
local function character(source)
	local raceID, classID = select(3, UnitRace("player")), select(3, UnitClass("player"))
	local level = HB.Read("number", UnitLevel, "player")
	local race = source.RaceMask(raceID)
	if not (level and race and type(classID) == "number") then return nil end
	return { level = level, race = race, class = 2 ^ (classID - 1), raceID = raceID, classID = classID }
end

local function build()
	local version, number = GetBuildInfo()
	return tostring(version) .. "." .. tostring(number)
end

-- what must stay the same while the report runs: both sources, the character, the client
local function context()
	return { lib = rawget(_G, "LibQuestieDB"), facts = HB.QuestFacts.Key(), level = HB.Read("number", UnitLevel, "player"),
		race = select(3, UnitRace("player")), class = select(3, UnitClass("player")), build = build() }
end
local CONTEXT = { "lib", "facts", "level", "race", "class", "build" }
local function sameContext(a, b)
	for _, k in ipairs(CONTEXT) do if a[k] ~= b[k] then return false end end
	return true
end

-- objectives as "kind:first ID" each (order differs between the sources); an entry of a
-- kind not read or without an ID is counted apart, and a list of only such entries is not known
local function entries(objectives, unknown)
	if not objectives then return nil end
	local out, skipped = {}, 0
	for _, e in ipairs(objectives) do
		local first = e.ids and e.ids[1]
		if e.kind == "unknown" or first == nil then skipped = skipped + 1
		else out[#out + 1] = e.kind .. ":" .. tostring(first) end
	end
	unknown.n = unknown.n + skipped
	if skipped > 0 and #out == 0 then return nil end
	return out
end

-- whether one of the NPCs or objects has places; givers only among those the source keeps
-- for this character's faction, as QuestTargets lists them (a quest's targets and turn-ins
-- are shown whatever their faction)
local function placedAny(source, kind, ids, giver)
	if giver then ids = source.ForMyFaction(kind, ids or {}) end
	for _, id in ipairs(ids or {}) do
		if present(source.Spawns(kind, id)) then return true end
	end
	return false
end

local function dropsAt(source, item)
	local from = item and source.ItemSources(item)
	return from ~= nil and (placedAny(source, "npc", from.npcs) or placedAny(source, "object", from.objects))
end

-- whether an objective has a place to show, as QuestTargets finds one: its own places,
-- its creatures' or objects' places, or where its item (or a spell's item) drops
local function placed(source, e)
	if present(e.spawns) then return true end
	if e.kind == "creature" or e.kind == "killcredit" then return placedAny(source, "npc", e.ids) end
	if e.kind == "object" then return placedAny(source, "object", e.ids) end
	if e.kind == "item" then return dropsAt(source, e.ids and e.ids[1]) end
	if e.kind == "spell" then return dropsAt(source, e.item) end
	return false
end

-- whether a quest's givers (or turn-ins) have a place: an NPC, an object, or where the
-- item that starts it drops
local function givenAt(source, by, giver)
	if not by then return nil end
	if placedAny(source, "npc", by.npcs, giver) or placedAny(source, "object", by.objects, giver) then return true end
	for _, item in ipairs(by.items or {}) do if dropsAt(source, item) then return true end end
	return false
end

local function goods(class, sub)
	if class == 1 then return "bags" elseif class == 5 then return "reagents" elseif class == 7 then return "trade goods"
	elseif class == 6 then return "ammo" elseif class == 0 and sub == 3 then return "potions"
	elseif class == 0 and sub == 0 then return "food and drink" end
end

local function quest(j, id)
	local q, o, r = j.q, j.o, j.row
	local raw = j.facts and j.facts.quests[id]
	local bq, bo = q.Basics(id), o.Basics(id)
	scalar(r("Basics.requiredLevel"), bq and bq.requiredLevel, bo and bo.requiredLevel)
	scalar(r("Basics.questLevel"), bq and bq.questLevel, bo and bo.questLevel)
	scalar(r("Basics.requiredMaxLevel", "0: none"), bq and bq.requiredMaxLevel, bo and bo.requiredMaxLevel)
	stated(r("Basics.requiredRaces", "stated: QuestieDB a mask, own a race list"), bq and bq.requiredRaces, raw and raw.races)
	stated(r("Basics.requiredClasses", "stated"), bq and bq.requiredClasses, nil)
	scalar(r("Level"), q.Level(id), o.Level(id))
	local gq, go = q.Gates(id), o.Gates(id)
	for _, f in ipairs(GATE_IDS) do scalar(r("Gates." .. f, "0: none"), gq and gq[f], go and go[f]) end
	for _, f in ipairs(GATE_LISTS) do list(r("Gates." .. f), gq and gq[f], go and go[f]) end
	scalar(r("Gates.unchecked"), gq and gq.unchecked == true, go and go.unchecked)
	local function again(flags) if flags ~= nil then return HB.QuestDB.HasBit(flags, REPEATABLE) end end
	scalar(r("Gates.repeatable", "own: only when seen done again"), gq and again(gq.specialFlags), go and again(go.specialFlags) or nil)
	scalar(r("Eligible (this character)"), j.cq and q.Eligible(id, j.cq), j.co and o.Eligible(id, j.co))
	local group = q.StartsForGroup(id)
	scalar(r("StartsForGroup"), group, o.StartsForGroup(id))
	scalar(r("IsRaid"), q.IsRaid(id), o.IsRaid(id))
	scalar(r("ProvidesItem"), q.ProvidesItem(id), o.ProvidesItem(id))
	stated(r("Prerequisites", "stated"), q.Prerequisites(id), o.Prerequisites(id))
	stated(r("Details", "stated"), q.Details(id), o.Details(id))
	scalar(r("Name.quest"), q.Name("quest", id), o.Name("quest", id))
	local givQ, givO, turnQ, turnO = q.Givers(id), o.Givers(id), q.TurnIns(id), o.TurnIns(id)
	for _, kind in ipairs({ "npcs", "objects" }) do
		-- own lists as the tables state them: a kind they leave out is not known, not empty
		list(r("Givers." .. kind, "own observed"), givQ and givQ[kind], raw and raw.starts and raw.starts[kind], true)
		list(r("TurnIns." .. kind, "own observed"), turnQ and turnQ[kind], raw and raw.ends and raw.ends[kind], true)
	end
	list(r("Givers.items", "own: not stated"), givQ and givQ.items, nil)
	local objQ, objO = q.Objectives(id), o.Objectives(id)
	local unknown, ignored = { n = 0 }, { n = 0 }
	scalar(r("Objectives.count"), objQ and #objQ, objO and #objO)
	local own = entries(objO, unknown)
	list(r("Objectives.entries", "kind and first ID, order ignored"), entries(objQ, ignored), own, unknown.n > 0)
	add(r("Objectives.unknownKind", "own entries of a kind not read: count"), "own", unknown.n)
	-- own items come from the objectives read: with some unread, an empty list is not known
	local itemsO = o.Items(id)
	if unknown.n > 0 and itemsO and #itemsO == 0 then itemsO = nil end
	list(r("Items", "own: objective items only, observed"), q.Items(id), itemsO, true)
	for _, by in ipairs({ givQ or false, givO or false, turnQ or false, turnO or false }) do
		for _, obj in ipairs(by and by.objects or {}) do j.objects[obj] = true end
	end
	for _, objectives in ipairs({ objQ or false, objO or false }) do
		for _, e in ipairs(objectives or {}) do
			if e.kind == "object" then for _, obj in ipairs(e.ids or {}) do j.objects[obj] = true end end
		end
	end
	-- features: how many quests each source lets the feature serve (same: both)
	local function feature(name, a, b) scalar(r("feature: " .. name, "capability, not observed play"), a or nil, b or nil) end
	feature("guide: a giver with places, of this faction", givenAt(q, givQ, true), givenAt(o, givO, true))
	feature("turn-in with places", givenAt(q, turnQ), givenAt(o, turnO))
	local function placedSome(source, objectives, all)
		if not objectives or #objectives == 0 then return nil end
		for _, e in ipairs(objectives) do
			local p = placed(source, e)
			if p and not all then return true end
			if not p and all then return false end
		end
		return all
	end
	feature("map pins: an objective with a place", placedSome(q, objQ), placedSome(o, objO))
	feature("map pins: every objective with a place", placedSome(q, objQ, true), placedSome(o, objO, true))
	feature("tracker and team quests: objectives known", objQ ~= nil, objO ~= nil)
	feature("auto pickup: known not for the group (own: never, by design)", group == false, false)
end

local function npc(j, id)
	local q, o, r = j.q, j.o, j.row
	scalar(r("Name.npc"), q.Name("npc", id), o.Name("npc", id))
	scalar(r("Spawns.npc", "has places"), present(q.Spawns("npc", id)), present(o.Spawns("npc", id)))
	local keptQ, keptO = q.ForMyFaction("npc", { id }), o.ForMyFaction("npc", { id })
	scalar(r("ForMyFaction.npc", "kept for this character; own keeps every NPC"), keptQ and #keptQ == 1, keptO and #keptO == 1)
	local fq, fo = q.Services(id), o.Services(id)
	local function has(flags, b) if flags and b then return HB.QuestDB.HasBit(flags, b) end end
	for _, name in ipairs(SERVICES) do
		local bo = j.bitsO and j.bitsO[name]
		local a = has(fq, j.bitsQ and j.bitsQ[name])   -- true, false, or nil when not known
		local b = has(fo, bo) or nil                    -- own: a service not recorded is not known
		scalar(r("Services." .. name, bo and "own: recorded only" or "own: never recorded"), a, b)
		scalar(r("capability: town " .. name, "NPCs that have it"), a or nil, b)
	end
end

local function item(j, id)
	local q, r = j.q, j.row
	local raw = j.facts and j.facts.items[id]
	scalar(r("Name.item"), q.Name("item", id), j.o.Name("item", id))
	local src = q.ItemSources(id)
	list(r("ItemSources.npcs", "own observed"), src and src.npcs, raw and raw.npcs, true)
	list(r("ItemSources.objects", "own observed"), src and src.objects, raw and raw.objects, true)
	for _, from in ipairs({ src and src.objects or {}, raw and raw.objects or {} }) do
		for _, obj in ipairs(from) do j.objects[obj] = true end
	end
	local sale = q.ItemSale(id)
	list(r("ItemSale.vendors", "own observed"), sale and sale.vendors, raw and raw.vendors, true)
	-- own class from the instant item info only: the report asks the game to load nothing
	local class, sub
	if raw and raw.vendors then class, sub = HB.ItemClass(id) end
	scalar(r("ItemSale.class"), sale and sale.class, class)
	scalar(r("ItemSale.subClass"), sale and sale.subClass, sub)
	scalar(r("ItemSale.level", "own: the game's, read by the caller"), sale and sale.level, nil)
	local kq, ko = sale and goods(sale.class, sale.subClass), class and goods(class, sub)
	if kq then scalar(r("capability: sold " .. kq, "items with a seller"), true, ko == kq or nil) end
	if ko and ko ~= kq then scalar(r("capability: sold " .. ko, "items with a seller"), nil, true) end
end

local function object(j, id)
	scalar(j.row("Name.object"), j.q.Name("object", id), j.o.Name("object", id))
	local keptQ, keptO = j.q.ForMyFaction("object", { id }), j.o.ForMyFaction("object", { id })
	scalar(j.row("ForMyFaction.object", "kept for this character; own keeps every object"), keptQ and #keptQ == 1, keptO and #keptO == 1)
	scalar(j.row("Spawns.object", "has places"), present(j.q.Spawns("object", id)), present(j.o.Spawns("object", id)))
end

local function line(name, r)
	local parts = {}
	for _, c in ipairs(CLASSES) do if r[c] > 0 then parts[#parts + 1] = WORDS[c] .. " " .. r[c] end end
	return name .. (r.note and (" (" .. r.note .. ")") or "") .. ": " .. table.concat(parts, ", ")
end

-- saves the counts with what was compared, as it was at the start; a stopped report is
-- saved as partial, and no source is read again
local function finish(j, why)
	job = nil
	local meta = j.meta
	HB.db.questFactsParity = { at = time(), build = meta.build, questie = meta.questie, own = meta.own, source = meta.source,
		character = meta.character, compared = meta.compare, result = why or "done", partial = why ~= nil,
		notCompared = NOT_COMPARED, rows = j.rows }
	HB.print("quest facts parity: " .. (why or "done") .. (meta.compare and "" or " (a source is not usable: no comparison)"))
	HB.print(NOT_COMPARED)
	for i, name in ipairs(j.order) do
		if i > CHAT_LINES - 3 then
			HB.print((#j.order - i + 1) .. " more rows in the saved report")
			break
		end
		HB.print(line(name, j.rows[name]))
	end
end

local function run(j)
	if job ~= j then return end   -- started over
	if not sameContext(j.context, context()) then return finish(j, "stopped: a source, the character or the client changed") end
	local s = j.steps[j.step]
	if not s then return finish(j) end
	if type(s[1]) == "function" then s[1] = s[1]() end
	local last = math.min(j.i + PER_FRAME - 1, #s[1])
	for k = j.i, last do s[2](j, s[1][k]) end
	j.i = last + 1
	if j.i > #s[1] then j.step, j.i = j.step + 1, 1 end
	C_Timer.After(0, function() run(j) end)
end

-- a source's calls; one it does not have answers nil (not known), as HB.QuestDB does
local function answers(source)
	return setmetatable({}, { __index = function(_, name) return source[name] or function() end end })
end

-- Starts the report (a running one starts over). A source whose state is not "ok" answers
-- nothing (its helpers' fallbacks would count as answers), so without a usable QuestieDB
-- the report counts HaploBox's own answers only.
function R.Start()
	local questie, haplobox = HB.QuestDB.Backend("questie"), HB.QuestDB.Backend("haplobox")
	local statusQ, statusO = questie.Status(), haplobox.Status()
	local q = answers(statusQ == "ok" and questie or {})
	local o = answers(statusO == "ok" and haplobox or {})
	local facts = o.Key()
	local now = context()
	local j = { rows = {}, order = {}, step = 1, i = 1, objects = {}, q = q, o = o, facts = facts, context = now,
		cq = character(q), co = character(o), bitsQ = q.NpcFlagBits(), bitsO = o.NpcFlagBits() }
	j.meta = { build = now.build, questie = statusQ, own = statusO, source = facts and facts.source, compare = statusQ == "ok" and statusO == "ok",
		character = { level = now.level, race = now.race, class = now.class } }
	function j.row(name, note)
		if not j.rows[name] then
			local r = { note = note }
			for _, c in ipairs(CLASSES) do r[c] = 0 end
			j.rows[name], j.order[#j.order + 1] = r, name
		end
		return j.rows[name]
	end
	local quests, npcs, items
	for _, p in ipairs({ { "quests", q.QuestIDs(), o.QuestIDs() }, { "NPCs", q.NpcIDs(), o.NpcIDs() }, { "items", q.ItemIDs(), o.ItemIDs() } }) do
		local ids, counts = union(p[2], p[3])
		local r = j.row("population: " .. p[1], "IDs each source lists; same: both")
		add(r, "questie", counts[1])
		add(r, "own", counts[2])
		add(r, "same", counts[3])
		if p[1] == "quests" then quests = ids elseif p[1] == "NPCs" then npcs = ids else items = ids end
	end
	local dq, dO = q.Dungeons(), o.Dungeons()
	scalar(j.row("Dungeons", "how many; own: not answered yet"), dq and #dq, dO and #dO)
	stated(j.row("PetFoodItems", "stated"), q.PetFoodItems({}), o.PetFoodItems({}))
	for _, name in ipairs(TOWN_OBJECTS) do
		local a, b = q.ObjectsNamed(name), o.ObjectsNamed(name)
		list(j.row("ObjectsNamed." .. name), a, b)
		for _, from in ipairs({ a or {}, b or {} }) do for _, obj in ipairs(from) do j.objects[obj] = true end end
	end
	j.steps = {
		{ quests, quest }, { npcs, npc }, { items, item },
		{ function()
			local ids = {}
			for id in pairs(j.objects) do ids[#ids + 1] = id end
			table.sort(ids)
			return ids
		end, object },
	}
	job = j
	HB.print("quest facts parity: started; the result comes in chat and is saved")
	C_Timer.After(0, function() run(j) end)
end
