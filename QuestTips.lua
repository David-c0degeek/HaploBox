-- Quest objectives on tooltips: a mob, an object or an item that a quest in the log
-- needs shows that quest and the objective with its progress. Indexed from the quest
-- targets (HB.QuestTargets) when the quest log changes, never while a tooltip builds.
-- Lines go in through TooltipDataProcessor post-calls; nothing secret is read, and a
-- quest the game's own tooltip lines already name is not repeated.
local HB = HaploBox

local M = HB.NewModule("questtips", {
	title = "Quest objectives on tooltips",
	help = "Mobs, objects and items your quests need show the quest and your progress in their tooltip.",
})

local MAX_LINES = 6
local T = HB.QuestTargets
local readable, readField = HB.Readable, HB.ReadField
local index = { npc = {}, object = {}, item = {}, names = {}, maps = {} }

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
end

-- ---------------------------------------------------------------- index
-- built from the open quests' targets after each change, never in a tooltip
local function build()
	local new = { npc = {}, object = {}, item = {}, names = {}, maps = {} }
	local function add(key, id, rec)
		local list = new[key][id] or {}
		for _, r in ipairs(list) do if r == rec then return end end
		list[#list + 1] = rec
		new[key][id] = list
	end
	for _, quest in ipairs(T.Quests()) do
		if not quest.complete then
			for _, rec in ipairs(quest.records) do
				for _, id in ipairs(rec.npcs) do add("npc", id, rec) end
				for _, id in ipairs(rec.items) do add("item", id, rec) end
				for _, id in ipairs(rec.objects) do
					add("object", id, rec)
					local name = rec.names[id]
					if name and not new.maps[id] then
						new.names[name] = new.names[name] or {}
						table.insert(new.names[name], id)
					end
					new.maps[id] = new.maps[id] or {}
				end
				for _, p in ipairs(rec.places) do
					if p.kind == "object" then new.maps[p.id][p.map] = true end
				end
			end
		end
	end
	index = new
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
			local row = T.ObjectiveRow(rec)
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
		out[#out + 1] = { "|cffffd100" .. T.Title(questID) .. "|r" }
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
	if HB.secret(guid) then return false end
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
	T.Use(build)
	local types = Enum and Enum.TooltipDataType
	if not (types and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
	if types.Unit then TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnit) end
	if types.Object then TooltipDataProcessor.AddTooltipPostCall(types.Object, onObject) end
	if types.Item then TooltipDataProcessor.AddTooltipPostCall(types.Item, onItem) end
end
