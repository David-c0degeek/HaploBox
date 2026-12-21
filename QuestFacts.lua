-- Quest facts from HaploBox's own tables (GuideFacts.lua), answering the calls of
-- QuestDB.lua (HB.QuestDB) when the player picks them over QuestieDB (setting questFacts).
-- What the tables do not state is not known: nil, never 0, false or an empty list. Class
-- limits and quest gates are never stated, so no quest is known to be takeable (Eligible
-- is never true) and automation leaves every quest to the player. Observations (the
-- quests players had done before, the sides that saw a quest) are not used as rules.
-- Not answered (nil): dungeons, quest details and prerequisites, the item a quest
-- provides, NPC titles, repair and pet food.
local HB = HaploBox

local F = {}
HB.QuestFacts = F

local GROUP_BITS = { 1, 2 }   -- quest flags: stay-alive escort, party accept (escorts and group events)
local RAID_BIT = 64
local REPEATABLE = 1          -- the specialFlags bit QuestTargets reads for a quest done again
local OBJECTIVE_KINDS = { monster = "creature", item = "item", gameObject = "object" }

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

local function hasBit(flags, b) return math.floor(flags / b) % 2 == 1 end

function F.Key() return data() end

function F.Status() return data() and "ok" or "missing" end

local questIDs
function F.QuestIDs()
	local d = data()
	if not d then return nil end
	if not questIDs then
		questIDs = {}
		for id in pairs(d.quests) do questIDs[#questIDs + 1] = id end
		table.sort(questIDs)
	end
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
	if not by then return nil end
	return { npcs = by.npcs or {}, objects = by.objects or {}, items = {} }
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

-- recorded points { map, x, y } as places on maps the client has
local function placesOf(points)
	local out = {}
	for _, p in ipairs(points or {}) do
		if clientMap(p[1]) then out[#out + 1] = { map = p[1], x = p[2], y = p[3] } end
	end
	return out
end

function F.Spawns(kind, id)
	local d = data()
	local rec = d and whole(id) and (kind == "npc" and d.npcs[id] or kind == "object" and d.objects[id])
	if not (rec and rec.points) then return nil end
	return placesOf(rec.points)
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
-- went up come with that index only.
function F.Objectives(questID)
	local q = quest(questID)
	if not (q and q.objectives) then return nil end
	local out = {}
	for _, o in ipairs(q.objectives) do
		local kind = OBJECTIVE_KINDS[o.type] or "unknown"
		local index = whole(o.index) and o.index or nil
		local e = { kind = kind, ids = (kind ~= "unknown" and whole(o.objectId)) and { o.objectId } or {}, index = index }
		local seen = index and q.places and q.places[index]
		if seen then e.spawns = placesOf(seen) end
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
	if not (rec and rec.services) then return nil end
	local flags, seen = 0, {}
	for _, name in ipairs(rec.services) do
		local key = SERVICES[name]
		if key and not seen[key] then
			seen[key] = true
			flags = flags + BITS[key]
		end
	end
	return flags, nil
end

local function sortedKeys(t)
	local out = {}
	for id in pairs(t) do out[#out + 1] = id end
	table.sort(out)
	return out
end
local npcIDs, itemIDs
function F.NpcIDs()
	local d = data()
	if d and not npcIDs then npcIDs = sortedKeys(d.npcs) end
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
