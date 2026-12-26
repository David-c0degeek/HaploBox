-- Quest facts from HaploBox's own tables (GuideFacts.lua), answering the calls of
-- QuestDB.lua (HB.QuestDB) when the player picks them over QuestieDB (setting questFacts).
-- What the tables do not state is not known: nil, never 0, false or an empty list. Class
-- limits and quest gates are never stated, so no quest is known to be takeable (Eligible
-- is never true) and automation leaves every quest to the player. Observations (the
-- quests players had done before, the sides that saw a quest) are not used as rules.
-- This account's own records (GuideRecorder.lua) come first: their givers, turn-ins,
-- places and services are added before the tables' own, also while the recorder is off.
-- Not answered (nil): dungeons, quest details and prerequisites, the item a quest
-- provides, NPC titles, repair and pet food.
local HB = HaploBox

local F = {}
HB.QuestFacts = F

local GROUP_BITS = { 1, 2 }   -- quest flags: stay-alive escort, party accept (escorts and group events)
local RAID_BIT = 64
local REPEATABLE = 1          -- the specialFlags bit QuestTargets reads for a quest done again
local OBJECTIVE_KINDS = { monster = "creature", item = "item", gameObject = "object" }
local OBSERVED = { monster = "monster", item = "item", gameObject = "object" }   -- the game's type for a stated one

-- The tables, built on first use and kept for the session; the builder is dropped so its
-- code is freed. They never change while the game runs, so the table is also the source's
-- identity for caches (SourceKey). nil when GuideFacts.lua did not load.
local facts
local function data()
	if facts == nil then
		local build = HaploBox.GuideFacts
		facts = type(build) == "function" and build() or false
		HaploBox.GuideFacts = nil
	end
	return facts or nil
end

local whole = function(n) return HB.QuestDB.IsID(n) end
local function quest(id) local d = data() return d and whole(id) and d.quests[id] or nil end

local hasBit = HB.QuestDB.HasBit

-- ---------------------------------------------------------------- this account's records
-- the record of a quest, NPC or object this account's toons saw, else nil
local function recorded(kind, id)
	local r = HB.GuideRecords.Saved()
	local rec = r and whole(id) and type(r[kind]) == "table" and r[kind][id]
	return type(rec) == "table" and rec or nil
end

local function field(rec, key) return rec and type(rec[key]) == "table" and rec[key] or nil end

-- recorded IDs with a sound stamp (sorted) and then the tables' own, each once
local function ids(own, stated)
	local out, seen = {}, {}
	local mine, r = {}, HB.GuideRecords.Saved()
	for id, s in pairs(r and own or {}) do if whole(id) and HB.GuideRecords.Stamped(r, s) then mine[#mine + 1] = id end end
	table.sort(mine)
	for _, list in ipairs({ mine, stated or {} }) do
		for _, id in ipairs(list) do
			if not seen[id] then
				seen[id] = true
				out[#out + 1] = id
			end
		end
	end
	return out
end

-- the revision of the facts: it rises (once a frame at most) when the records gain a
-- giver, turn-in, service, place or objective; the lists below are worked out again and,
-- while these facts are the picked source, the quest targets are read again at once
local revision, questIDs, npcIDs = 0, nil, nil
local bump = HB.NextFrame(function()
	revision = revision + 1
	questIDs, npcIDs = nil, nil
	if HB.QuestDB.Native() then HB.QuestTargets.SourceChanged() end
end)
function F.Changed() bump() end
-- the team's walked cells the facts build merged: { [continent] = { ["x:y"] = direction bits } }; nil when none
function F.Walks() local d = data() return d and d.walks or nil end
function F.Revision() return revision end

function F.Key() return data() end

function F.Status() return data() and "ok" or "missing" end

local function sortedKeys(...)
	local out, seen = {}, {}
	for _, t in ipairs({ ... }) do
		for id in pairs(t) do
			if whole(id) and not seen[id] then
				seen[id] = true
				out[#out + 1] = id
			end
		end
	end
	table.sort(out)
	return out
end

function F.QuestIDs()
	local d = data()
	if not d then return nil end
	if not questIDs then questIDs = sortedKeys(d.quests, field(HB.GuideRecords.Saved(), "quests") or {}) end
	return questIDs
end

-- { requiredLevel, questLevel } when both are stated; requiredMaxLevel, requiredRaces and
-- requiredClasses are not known (nil).
function F.Basics(questID)
	local q = quest(questID)
	if not (q and type(q.level) == "number" and type(q.minLevel) == "number") then return nil end
	return { requiredLevel = q.minLevel, questLevel = q.level }
end

function F.Level(questID)
	local q = quest(questID)
	return q and type(q.level) == "number" and q.level > 0 and q.level or nil
end

-- The character as QuestTargets' me() keeps it: the race ID itself (races are listed by ID)
function F.RaceMask(raceID) return data() and whole(raceID) and raceID or nil end

-- false when the quest's races leave the character's out; else nil: its class limits are
-- not known.
function F.Eligible(questID, c)
	local q = quest(questID)
	if not (q and c) then return nil end
	if type(q.races) == "table" then
		local found = false
		for _, r in ipairs(q.races) do if r == c.raceID then found = true break end end
		if not found then return false end
	end
	return nil
end

-- The gates the tables state (the next quest of a chain, the zone or category, repeatable)
-- with unknown = true: every other gate is not known.
function F.Gates(questID)
	local q = quest(questID)
	if not q then return nil end
	local repeatable = type(q.repeatable) == "table" and (q.repeatable["true"] or 0) > 0
	return { nextQuestInChain = q.next, zoneOrSort = q.zone, specialFlags = repeatable and REPEATABLE or nil,
		unknown = true }
end

-- true when the stated flags mark a quest that starts for the whole group; nil otherwise
function F.StartsForGroup(questID)
	local q = quest(questID)
	if not (q and whole(q.flags)) then return nil end
	for _, b in ipairs(GROUP_BITS) do if hasBit(q.flags, b) then return true end end
	return nil
end

function F.IsRaid(questID)
	local q = quest(questID)
	if q and whole(q.flags) and hasBit(q.flags, RAID_BIT) then return true end
	return nil
end

local function people(questID, key)
	local q = quest(questID)
	local by = q and q[key]
	local own = data() and field(recorded("quests", questID), key)
	local npcs, objects = ids(field(own, "npcs"), by and by.npcs), ids(field(own, "objects"), by and by.objects)
	if not (by or #npcs + #objects > 0) then return nil end
	return { npcs = npcs, objects = objects, items = {} }
end
function F.Givers(questID) return people(questID, "starts") end
function F.TurnIns(questID)
	local by = people(questID, "ends")
	if by then by.items = nil end
	return by
end

-- Every NPC and object is kept: a side seen once is not hostility to the other.
function F.ForMyFaction(_, list)
	local out = {}
	for i, id in ipairs(list) do out[i] = id end
	return out
end

local function clientMap(map)
	local ok, info = pcall(C_Map.GetMapInfo, map)
	return ok and type(info) == "table"
end

-- this account's recorded places (texts) that are sound, as { map, x, y }
local function recordedPlaces(own)
	local out, r = {}, HB.GuideRecords.Saved()
	for _, text in ipairs(r and own or {}) do
		local p = HB.GuideRecords.Place(r, text)
		if p then out[#out + 1] = p end
	end
	return out
end

-- the places on maps the client has: recorded ones ({ map, x, y } lists), then the tables'
-- points; nil when neither has any
local function placesOf(own, points)
	if not (#own > 0 or points) then return nil end
	local out = {}
	for _, list in ipairs({ own, points or {} }) do
		for _, p in ipairs(list) do
			if clientMap(p[1]) then out[#out + 1] = { map = p[1], x = p[2], y = p[3] } end
		end
	end
	return out
end

function F.Spawns(kind, id)
	local d = data()
	if not (d and (kind == "npc" or kind == "object")) then return nil end
	local rec = whole(id) and d[kind .. "s"][id]
	return placesOf(recordedPlaces(field(recorded(kind .. "s", id), "pts")), rec and rec.points)
end

function F.Name(kind, id)
	local d = data()
	if not (d and whole(id)) then return nil end
	if kind == "npc" or kind == "object" then
		local rec = (kind == "npc" and d.npcs or d.objects)[id]
		return rec and rec.name
	end
	if kind == "quest" then return HB.Str(HB.Read("string", C_QuestLog.GetTitleForQuestID, id)) end
	if kind == "item" then return HB.Str(HB.Read("string", C_Item.GetItemNameByID, id)) end
end

function F.ItemSources(itemID)
	local d = data()
	local rec = d and whole(itemID) and d.items[itemID]
	if not (rec and (rec.npcs or rec.objects)) then return nil end
	return { npcs = rec.npcs or {}, objects = rec.objects or {} }
end

-- The objectives as stated, in order: monster, item and gameObject ones as QuestieDB's
-- creature, item and object entries; any other as kind "unknown". index is the objective's
-- place in the game's list only where the build matched it to what players saw there (nil
-- otherwise: QuestTargets then matches by type and name); the places where players' counts
-- went up come with that index only. amount is how many the objective asks, when stated.
function F.Objectives(questID)
	local q = quest(questID)
	if not (q and q.objectives) then return nil end
	local goals = field(recorded("quests", questID), "goals")
	local out = {}
	for i, o in ipairs(q.objectives) do
		local kind = OBJECTIVE_KINDS[o.type] or "unknown"
		-- where this account's toons saw the objective at this place of the list with this type and amount
		local mine = recordedPlaces(goals and OBSERVED[o.type] and whole(o.amount)
			and field(goals, i .. ":" .. OBSERVED[o.type] .. ":" .. o.amount))
		local index = whole(o.index) and o.index or #mine > 0 and i or nil
		local e = { kind = kind, ids = (kind ~= "unknown" and whole(o.objectId)) and { o.objectId } or {}, index = index,
			amount = whole(o.amount) and o.amount or nil }
		e.spawns = placesOf(mine, index and q.places and q.places[index] or nil)
		out[#out + 1] = e
	end
	return out
end

-- The items the quest's objectives name, each once. The item a quest starts from is left
-- out: it is not known to be needed or usable.
function F.Items(questID)
	local objectives = F.Objectives(questID)
	if not objectives then return nil end
	local out, seen = {}, {}
	for _, o in ipairs(objectives) do
		local id = o.kind == "item" and o.ids[1]
		if id and not seen[id] then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	return out
end

-- ---------------------------------------------------------------- town services
-- The services the recordings name, as flag bits of HaploBox's own (callers read them by
-- name). A service not recorded is not known to be missing; repair is never recorded.
local SERVICES = { QuestGiver = "QUEST_GIVER", Merchant = "VENDOR", TaxiNode = "FLIGHT_MASTER", Trainer = "TRAINER",
	SpiritHealer = "SPIRIT_HEALER", Binder = "INNKEEPER", Banker = "BANKER", CharacterBanker = "BANKER",
	BattleMaster = "BATTLEMASTER", Auctioneer = "AUCTIONEER", StableMaster = "STABLEMASTER" }
local BITS = { QUEST_GIVER = 1, VENDOR = 2, FLIGHT_MASTER = 4, TRAINER = 8, SPIRIT_HEALER = 16, INNKEEPER = 32,
	BANKER = 64, BATTLEMASTER = 128, AUCTIONEER = 256, STABLEMASTER = 512 }

function F.NpcFlagBits() return data() and BITS or nil end

-- the recorded services as those bits, and no title under the name (not recorded)
function F.Services(npcID)
	local d = data()
	local rec = d and whole(npcID) and d.npcs[npcID]
	local own = {}
	local r = d and HB.GuideRecords.Saved()
	for key, s in pairs(r and field(recorded("npcs", npcID), "services") or {}) do
		if BITS[key] and HB.GuideRecords.Stamped(r, s) then own[#own + 1] = key end
	end
	if not ((rec and rec.services) or #own > 0) then return nil end
	local flags, seen = 0, {}
	local function add(key)
		if BITS[key] and not seen[key] then
			seen[key] = true
			flags = flags + BITS[key]
		end
	end
	for _, key in ipairs(own) do add(key) end
	for _, name in ipairs(rec and rec.services or {}) do add(SERVICES[name]) end
	return flags, nil
end

local itemIDs
function F.NpcIDs()
	local d = data()
	if d and not npcIDs then npcIDs = sortedKeys(d.npcs, field(HB.GuideRecords.Saved(), "npcs") or {}) end
	return npcIDs
end
function F.ItemIDs()
	local d = data()
	if d and not itemIDs then itemIDs = sortedKeys(d.items) end
	return itemIDs
end

-- the objects of this exact name (the recorded names are English)
function F.ObjectsNamed(name)
	local d = data()
	if not (d and type(name) == "string") then return nil end
	local out = {}
	for id, rec in pairs(d.objects) do if rec.name == name then out[#out + 1] = id end end
	table.sort(out)
	return out
end

-- An item's recorded sellers, with its class and subclass from the game's instant item
-- info; while that gives none, class and subClass are nil and the game is asked to load
-- the item (HB.ItemLoading). level is nil: not recorded, the game's minimum level is read
-- by the caller that needs it.
function F.ItemSale(itemID)
	local d = data()
	local rec = d and whole(itemID) and d.items[itemID]
	if not (rec and rec.vendors and #rec.vendors > 0) then return nil end
	local class, sub = HB.ItemClass(itemID)
	if not (class and sub) then
		HB.ItemInfo(itemID)   -- asks the game to load it; the answer may come during the call
		class, sub = HB.ItemClass(itemID)
	end
	if not (class and sub) then class, sub = nil, nil end
	return { vendors = rec.vendors, class = class, subClass = sub }
end
