-- What the quests in the log need and where, for the quest tooltips and pins. Static
-- facts (objectives, the NPCs, objects and items they name, item drop sources, every
-- place and the turn-ins) are read from the installed QuestieDB once per quest and kept
-- while the quest stays in the log; a read that fails keeps nothing, so a QuestieDB
-- that loads later is read on the next change. A quest log change reads only the game:
-- which quests are in the log and which are complete. The facts belong to the QuestieDB
-- they were read from: another one (a reload of it) reads again. Nothing runs until a
-- part uses it.
local HB = HaploBox

local T = {}
HB.QuestTargets = T

-- the game's objective type for each kind of QuestieDB objective
local GAME_TYPE = { creature = "monster", killcredit = "monster", object = "object", item = "item", spell = "item" }

local cache = {}     -- questID -> { questID, records, turnIns, to, ready }, read from cacheLib
local cacheLib
local quests = {}    -- the log now: { questID, complete, records, turnIns }
local users = {}
local frame

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
end

local spawns = {}   -- "npc:12" -> places, kept once read; a failed read is tried again

local function placesOf(kind, id)
	local key = kind .. ":" .. id
	local list = spawns[key]
	if list == nil then
		list = HB.QuestDB.Spawns(kind, id)
		spawns[key] = list
	end
	return list
end

local function addOnce(list, id)
	for _, v in ipairs(list) do if v == id then return end end
	list[#list + 1] = id
end

-- the places of these NPCs and objects; ok false when one could not be read (yet)
local function placesFor(npcs, objects, out)
	local ok = true
	for _, group in ipairs({ { "npc", npcs }, { "object", objects } }) do
		for _, id in ipairs(group[2]) do
			local list = placesOf(group[1], id)
			if list then
				for _, p in ipairs(list) do out[#out + 1] = { map = p.map, x = p.x, y = p.y, kind = group[1], id = id } end
			else
				ok = false
			end
		end
	end
	return out, ok
end

-- Fills what a record still lacks (an item's drop sources, places); ready once every
-- read answered, so what failed is tried again on the next change and what answered is
-- not read again.
local function complete(rec)
	local Q = HB.QuestDB
	local ok = true
	if rec.item and not rec.sourced then
		local from = Q.ItemSources(rec.item)
		if from then
			rec.sourced = true
			for _, id in ipairs(from.npcs or {}) do addOnce(rec.npcs, id) end
			for _, id in ipairs(from.objects or {}) do addOnce(rec.objects, id) end
		else
			ok = false
		end
	end
	for _, id in ipairs(rec.objects) do rec.names[id] = rec.names[id] or Q.Name("object", id) end
	local places, found = placesFor(rec.npcs, rec.objects, {})
	for _, p in ipairs(rec.entry.spawns or {}) do places[#places + 1] = { map = p.map, x = p.x, y = p.y, kind = "area" } end
	rec.places, rec.ready = places, ok and found
end

local function completeTurnIns(quest)
	if not quest.to then quest.to = HB.QuestDB.TurnIns(quest.questID) end
	local to = quest.to
	local places, found = placesFor(to and to.npcs or {}, to and to.objects or {}, {})
	quest.turnIns, quest.ready = places, to ~= nil and found
end

-- One quest's objectives, or nil when QuestieDB cannot answer for it now.
local function read(questID)
	local Q = HB.QuestDB
	if Q.Status() ~= "ok" then return nil end
	local entries = Q.Objectives(questID)
	if not entries then return nil end
	local records = {}
	for _, e in ipairs(entries) do
		local item = e.kind == "item" and e.ids[1] or e.kind == "spell" and e.item or nil
		local rec = { questID = questID, entry = e, item = item, npcs = {}, objects = {}, items = {}, names = {}, places = {} }
		if e.kind == "creature" or e.kind == "killcredit" then
			for _, id in ipairs(e.ids) do addOnce(rec.npcs, id) end
		elseif e.kind == "object" then
			addOnce(rec.objects, e.ids[1])
		end
		if item then addOnce(rec.items, item) end
		local nameKind = (e.kind == "creature" or e.kind == "killcredit") and "npc" or e.kind == "object" and "object" or item and "item"
		rec.name = e.text or (nameKind and Q.Name(nameKind, item or e.ids[1]))
		records[#records + 1] = rec
	end
	return { questID = questID, records = records, turnIns = {} }
end

local function update()
	local lib = rawget(_G, "LibQuestieDB")
	if lib ~= cacheLib then
		cache, spawns, cacheLib = {}, {}, lib
	end
	local now, seen = {}, {}
	local n = safe(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, type(n) == "number" and n or 0 do
		local info = HB.Readable(safe(C_QuestLog.GetInfo, i), "table")
		local header = info and info.isHeader
		local id = info and not HB.secret(header) and not header and HB.ReadField(info, "questID", "number")
		local done = id and HB.Readable(safe(C_QuestLog.IsComplete, id), "boolean")
		if id and id > 0 and done ~= nil and not seen[id] then
			seen[id] = true
			local quest = cache[id] or read(id)
			cache[id] = quest
			if quest then
				for _, rec in ipairs(quest.records) do if not rec.ready then complete(rec) end end
				if not quest.ready then completeTurnIns(quest) end
				now[#now + 1] = { questID = id, complete = done, records = quest.records, turnIns = quest.turnIns }
			end
		end
	end
	for id in pairs(cache) do if not seen[id] then cache[id] = nil end end
	quests = now
	for _, fn in ipairs(users) do
		local ok, err = pcall(fn)
		if not ok then HB.debug("quest targets: " .. tostring(err)) end
	end
end

local pending = false
local function changed()
	if pending then return end
	pending = true
	C_Timer.After(0, function()
		pending = false
		update()
	end)
end

-- A part that uses the targets: fn runs after every change. The first user starts it.
function T.Use(fn)
	for _, f in ipairs(users) do if f == fn then return end end
	users[#users + 1] = fn
	if frame then return end
	frame = CreateFrame("Frame")
	for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do frame:RegisterEvent(e) end
	frame:SetScript("OnEvent", changed)
	changed()
end

-- The quests in the log that QuestieDB knows: { questID, complete, records, turnIns }.
-- A record: { questID, entry, name, npcs, objects, items, names (object ID -> name),
-- places ({ map, x, y, kind, id }) }; turnIns: places.
function T.Quests() return quests end

-- the row's text names it: the name alone, "name: count" or "name slain: count" (the
-- game's forms); a longer name that starts the same ("Young Wolfhound") never fits
local function names(text, name)
	if text == name then return true end
	if text:sub(1, #name) ~= name then return false end
	local rest = text:sub(#name + 1)
	return rest:sub(1, 1) == ":" or rest:sub(1, 7) == " slain:"
end

local function rowAt(row)
	local text, finished = HB.ReadField(row, "text", "string"), HB.ReadField(row, "finished", "boolean")
	if text and finished ~= nil then return { text = text, finished = finished } end
end

-- The game's objective row for a record, as { text, finished }: the row QuestieDB names
-- by its index (hidden objectives), else of its type and naming it; with no name, the
-- only row of its type. Anything unreadable, two fitting rows or none: nil (never taken
-- for done).
function T.ObjectiveRow(rec)
	local rows = HB.Readable(safe(C_QuestLog.GetQuestObjectives, rec.questID), "table")
	if rec.entry.index then return rows and rowAt(rows[rec.entry.index]) end
	local want = GAME_TYPE[rec.entry.kind]
	local found
	for _, row in ipairs(rows or {}) do
		local kind, text = HB.ReadField(row, "type", "string"), HB.ReadField(row, "text", "string")
		if kind == want and text and (not rec.name or names(text, rec.name)) then
			if found then return nil end
			local finished = HB.ReadField(row, "finished", "boolean")
			if finished == nil then return nil end
			found = { text = text, finished = finished }
		end
	end
	return found
end

-- the quest's title, or "quest <id>"
function T.Title(questID)
	return HB.Readable(safe(C_QuestLog.GetTitleForQuestID, questID), "string") or ("quest " .. questID)
end
