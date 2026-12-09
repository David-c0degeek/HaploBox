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

-- true when the quest starts for the whole group (party-accept: escorts and group
-- events; stay-alive escorts are counted too, to be safe), false when QuestieDB's
-- record says it does not, nil when not known. A record reads 0 both for "no flags"
-- and for a missing field, so only a set flag mask (one value from the quest's data
-- row) is evidence; 0 is not known. Every automatic accept takes only false.
function Q.StartsForGroup(questID)
	local reader = quests()
	if not reader or type(questID) ~= "number" or questID <= 0 then return nil end
	local okExists, exists = pcall(reader.Exists, questID)
	if not (okExists and exists == true) then return nil end
	local ok, flags = pcall(reader.Get, questID, "questFlags")
	if not ok or type(flags) ~= "number" or not (flags > 0 and flags < 2 ^ 31)
		or flags ~= math.floor(flags) then return nil end
	return hasBit(flags, PARTY_ACCEPT) or hasBit(flags, STAY_ALIVE)
end
