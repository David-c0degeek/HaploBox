-- Quest facts from the installed QuestieDB, read at runtime and never copied (it is
-- GPL). QuestieDB is an optional dependency: missing, of a contract this file was not
-- written for, or without a record for the quest, every answer is nil ("not known").
local HB = HaploBox

local Q = {}
HB.QuestDB = Q

local CONTRACT = 1                      -- the read API this file uses (QuestieDB docs/api.md)
local STAY_ALIVE, PARTY_ACCEPT = 1, 2   -- questFlags bits (QuestieDB corrections/enum/quests.lua)

-- QuestieDB's quest reader, or nil while it cannot be used
local function quests()
	local lib = rawget(_G, "LibQuestieDB")
	if type(lib) ~= "table" or type(lib.RequireContract) ~= "function" then return nil end
	local ok, pass = pcall(lib.RequireContract, CONTRACT)
	local reader = lib.Quest
	if not (ok and pass == true and type(reader) == "table" and type(reader.Exists) == "function"
		and type(reader.Get) == "function") then return nil end
	return reader
end

local function hasBit(flags, b) return math.floor(flags / b) % 2 == 1 end

-- QuestieDB's reader when it has a record for the quest, else nil
local function record(questID)
	local reader = quests()
	if not reader or type(questID) ~= "number" or questID <= 0 then return nil end
	local ok, exists = pcall(reader.Exists, questID)
	if ok and exists == true then return reader end
end

-- a field holding quest IDs as a list: {} when absent, nil when it is anything else
local function idList(reader, questID, field)
	local ok, v = pcall(reader.Get, questID, field)
	if not ok then return nil end
	if v == nil then return {} end
	if type(v) ~= "table" then return nil end
	local out, count = {}, 0
	for _ in pairs(v) do count = count + 1 end
	for i = 1, count do
		local id = v[i]   -- a list with no gaps and nothing else in it
		if type(id) ~= "number" or id <= 0 or id >= 2 ^ 31 or id ~= math.floor(id) then return nil end
		out[i] = id
	end
	return out
end

-- true when the quest starts for the whole group (party-accept: escorts and group
-- events; stay-alive escorts are counted too, to be safe), false when QuestieDB's
-- record says it does not, nil when not known. A record reads 0 both for "no flags"
-- and for a missing field, so only a set flag mask (one value from the quest's data
-- row) is evidence; 0 is not known. Every automatic accept takes only false.
function Q.StartsForGroup(questID)
	local reader = record(questID)
	if not reader then return nil end
	local ok, flags = pcall(reader.Get, questID, "questFlags")
	if not ok or type(flags) ~= "number" or not (flags > 0 and flags < 2 ^ 31)
		or flags ~= math.floor(flags) then return nil end
	return hasBit(flags, PARTY_ACCEPT) or hasBit(flags, STAY_ALIVE)
end

-- The quests that must be turned in before this one: all = every one of them
-- (QuestieDB preQuestGroup), any = at least one of them (preQuestSingle); nil when not
-- known (no record, or a value of another shape).
function Q.Prerequisites(questID)
	local reader = record(questID)
	if not reader then return nil end
	local all, any = idList(reader, questID, "preQuestGroup"), idList(reader, questID, "preQuestSingle")
	if not (all and any) then return nil end
	return { all = all, any = any }
end
