-- Quest objectives on tooltips: a mob, an object or an item that a quest in the log
-- needs shows that quest and the objective with its progress. Read from the installed
-- QuestieDB into an index when the quest log changes, never while a tooltip builds.
-- Lines go in through TooltipDataProcessor post-calls; nothing secret is read, and a
-- quest the game's own tooltip lines already name is not repeated.
local HB = HaploBox

local M = HB.NewModule("questtips", {
	title = "Quest objectives on tooltips",
	help = "Mobs, objects and items your quests need show the quest and your progress in their tooltip.",
})

local MAX_LINES = 6
-- the game's objective type for each kind of QuestieDB objective
local GAME_TYPE = { creature = "monster", killcredit = "monster", object = "object", item = "item", spell = "item" }
local index = { npc = {}, object = {}, item = {}, names = {}, maps = {} }

local function public(v)
	local isTable = rawget(_G, "issecrettable")
	return not HB.secret(v) and not (type(v) == "table" and isTable and isTable(v))
end

-- a readable value of that Lua type, else nil
local function readable(v, kind)
	if public(v) and type(v) == kind then return v end
end

-- a field of a readable table, itself readable and of that type, else nil
local function readField(t, key, kind)
	t = readable(t, "table")
	return t and readable(t[key], kind)
end

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
end

-- ---------------------------------------------------------------- index
-- the quests in the log not yet complete
local function activeQuests()
	local out = {}
	local n = safe(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, type(n) == "number" and n or 0 do
		local info = readable(safe(C_QuestLog.GetInfo, i), "table")
		local header = info and info.isHeader
		local id = info and public(header) and not header and readField(info, "questID", "number")
		if id and id > 0 and readable(safe(C_QuestLog.IsComplete, id), "boolean") == false then out[#out + 1] = id end
	end
	return out
end

local function build()
	local Q = HB.QuestDB
	local new = { npc = {}, object = {}, item = {}, names = {}, maps = {} }
	local function add(key, id, rec)
		local list = new[key][id] or {}
		for _, r in ipairs(list) do if r == rec then return end end
		list[#list + 1] = rec
		new[key][id] = list
		if key == "object" and not new.maps[id] then
			local name = Q.Name("object", id)
			if name then
				new.names[name] = new.names[name] or {}
				table.insert(new.names[name], id)
			end
			local maps = {}
			for _, p in ipairs(Q.Spawns("object", id) or {}) do maps[p.map] = true end
			new.maps[id] = maps
		end
	end
	for _, questID in ipairs(activeQuests()) do
		for _, e in ipairs(Q.Objectives(questID) or {}) do
			local item = e.kind == "item" and e.ids[1] or e.kind == "spell" and e.item or nil
			local nameKind = (e.kind == "creature" or e.kind == "killcredit") and "npc" or e.kind == "object" and "object" or item and "item"
			local rec = { questID = questID, entry = e,
				name = e.text or (nameKind and Q.Name(nameKind, item or e.ids[1])) }
			if e.kind == "creature" or e.kind == "killcredit" then
				for _, id in ipairs(e.ids) do add("npc", id, rec) end
			elseif e.kind == "object" then
				add("object", e.ids[1], rec)
			end
			if item then
				add("item", item, rec)
				local from = Q.ItemSources(item)
				for _, id in ipairs(from and from.npcs or {}) do add("npc", id, rec) end
				for _, id in ipairs(from and from.objects or {}) do add("object", id, rec) end
			end
		end
	end
	index = new
end

local pending = false
local function rebuild()
	if pending then return end
	pending = true
	C_Timer.After(0, function()
		pending = false
		build()
	end)
end

-- ---------------------------------------------------------------- lines
-- the row's text names it: the name alone, "name: count" or "name slain: count" (the
-- game's forms); a longer name that starts the same ("Young Wolfhound") never fits
local function names(text, name)
	if text == name then return true end
	if text:sub(1, #name) ~= name then return false end
	local rest = text:sub(#name + 1)
	return rest:sub(1, 1) == ":" or rest:sub(1, 7) == " slain:"
end

-- The game's objective row for an entry, as { text, finished }: of its type and naming
-- it; with no name, the only row of its type. Anything unreadable, two fitting rows or
-- none: nil (never taken for done).
local function gameRow(rec)
	local rows = readable(safe(C_QuestLog.GetQuestObjectives, rec.questID), "table")
	local want = GAME_TYPE[rec.entry.kind]
	local found
	for _, row in ipairs(rows or {}) do
		local kind, text = readField(row, "type", "string"), readField(row, "text", "string")
		if kind == want and text and (not rec.name or names(text, rec.name)) then
			if found then return nil end
			local finished = readField(row, "finished", "boolean")
			if finished == nil then return nil end
			found = { text = text, finished = finished }
		end
	end
	return found
end

-- the quests the tooltip's own lines already name
local function namedByGame(data)
	local named = {}
	local lines = readField(data, "lines", "table")
	local types = Enum and Enum.TooltipDataLineType
	if not (types and types.QuestTitle and lines) then return named end
	for _, line in ipairs(lines) do
		local id = readField(line, "type", "number") == types.QuestTitle and readField(line, "id", "number")
		if id then named[id] = true end
	end
	return named
end

local function addLines(tip, recs, skip)
	local byQuest, order = {}, {}
	for _, rec in ipairs(recs or {}) do
		if not skip[rec.questID] then
			local row = gameRow(rec)
			if not (row and row.finished) then
				if not byQuest[rec.questID] then
					byQuest[rec.questID] = {}
					order[#order + 1] = rec.questID
				end
				table.insert(byQuest[rec.questID], row and row.text or rec.name or "?")
			end
		end
	end
	local out = {}
	for _, questID in ipairs(order) do
		local title = readable(safe(C_QuestLog.GetTitleForQuestID, questID), "string") or ("quest " .. questID)
		out[#out + 1] = { "|cffffd100" .. title .. "|r" }
		for _, text in ipairs(byQuest[questID]) do out[#out + 1] = { "  - " .. text, 1, 1, 1 } end
	end
	for i, l in ipairs(out) do
		if i > MAX_LINES then
			tip:AddLine("+" .. (#out - MAX_LINES) .. " more", 0.6, 0.6, 0.6)
			break
		end
		tip:AddLine(l[1], l[2], l[3], l[4])
	end
end

-- the NPC or object ID in a GUID of that kind (already readable), or nil
local function idFromGUID(guid, kinds)
	local kind, _, _, _, _, id = strsplit("-", guid)
	return kinds[kind] and tonumber(id) or nil
end

local NPC_GUIDS, OBJECT_GUIDS = { Creature = true, Vehicle = true }, { GameObject = true }

-- the GUID the tooltip data carries: the string, false when it carries one that cannot
-- be read (nothing else is tried then), nil when it carries none
local function dataGUID(data)
	local guid = data.guid
	if not public(guid) then return false end
	if guid == nil then return nil end
	return type(guid) == "string" and guid or false
end

local function onUnit(tip, data)
	if not (M.enabled and tip == GameTooltip) then return end
	data = readable(data, "table")
	if not data then return end
	local guid = dataGUID(data)
	if guid == nil and tip.GetUnit then
		local ok, _, unit = pcall(tip.GetUnit, tip)
		unit = ok and readable(unit, "string")
		guid = unit and readable(safe(UnitGUID, unit), "string") or false
	end
	local id = guid and idFromGUID(guid, NPC_GUIDS)
	if id then addLines(tip, index.npc[id], namedByGame(data)) end
end

-- an object tooltip without a GUID: its title, when exactly one quest object of that
-- name stands on the player's map
local function objectByName(data)
	local first = readField(data, "lines", "table")
	local title = first and readField(first[1], "leftText", "string")
	if not title or title == "" then return nil end
	local map = readable(safe(C_Map.GetBestMapForUnit, "player"), "number")
	local found
	for _, id in ipairs(index.names[title] or {}) do
		if map and index.maps[id] and index.maps[id][map] then
			if found then return nil end
			found = id
		end
	end
	return found
end

-- only the hovered object itself (the tooltip's primary data), never an appended block
local function onObject(tip, data)
	if not (M.enabled and tip == GameTooltip) then return end
	data = readable(data, "table")
	local primary = readable(safe(tip.GetPrimaryTooltipData, tip), "table")
	if not (data and primary and data == primary) then return end
	local guid = dataGUID(data)
	if guid == false then return end
	local id
	if guid then id = idFromGUID(guid, OBJECT_GUIDS) else id = objectByName(data) end
	if id then addLines(tip, index.object[id], namedByGame(data)) end
end

local ITEM_TIPS = { GameTooltip = true, ItemRefTooltip = true }
local function onItem(tip, data)
	local name = tip and tip.GetName and tip:GetName()
	if not (M.enabled and name and ITEM_TIPS[name]) then return end
	local id = readField(data, "id", "number")
	if id then addLines(tip, index.item[id], namedByGame(data)) end
end

function M:OnEnable()
	for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do self:RegisterEvent(e, rebuild) end
	rebuild()
	local types = Enum and Enum.TooltipDataType
	if not (types and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
	if types.Unit then TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnit) end
	if types.Object then TooltipDataProcessor.AddTooltipPostCall(types.Object, onObject) end
	if types.Item then TooltipDataProcessor.AddTooltipPostCall(types.Item, onItem) end
end
