-- Quest facts, from the installed QuestieDB (read at runtime and never copied: it is
-- GPL) or, when the player picks them (setting questFacts), from HaploBox's own tables
-- (QuestFacts.lua). HB.QuestDB answers every call from the picked source; the functions
-- below are QuestieDB's side. QuestieDB is an optional dependency: missing, of a contract
-- this file was not written for, or without a record for the quest, every answer is nil
-- ("not known").
-- It is looked up on every read, never kept from file load: with QuestieDB enabled it
-- loads first (OptionalDeps), and a nil is never taken for good. The quest facts a scan
-- of every quest reads (basics, gates, givers, item sources) are kept per ID while the
-- same QuestieDB table stays loaded: they are static data, and reading them again for
-- thousands of quests on every turn-in stalls the game.
local HB = HaploBox

local Q = {}

local CONTRACT = 1                      -- the read API this file uses (QuestieDB docs/api.md)
local STAY_ALIVE, PARTY_ACCEPT, RAID = 1, 2, 64   -- questFlags bits (QuestieDB corrections/enum/quests.lua)

-- QuestieDB when this file can use it (contract v, else CONTRACT), else nil and why:
-- "missing", "contract"
local function library(v)
	local lib = rawget(_G, "LibQuestieDB")
	if type(lib) ~= "table" or type(lib.RequireContract) ~= "function" then return nil, "missing" end
	local ok, pass = pcall(lib.RequireContract, v or CONTRACT)
	if not (ok and pass == true) then return nil, "contract" end
	return lib
end

-- QuestieDB's reader of one kind (Quest, Npc, Object, Item), or nil while it cannot be used
local function entity(name)
	local lib = library()
	local reader = lib and lib[name]
	if not (type(reader) == "table" and type(reader.Exists) == "function" and type(reader.Get) == "function") then return nil end
	return reader
end

local function hasBit(flags, b) return math.floor(flags / b) % 2 == 1 end
Q.HasBit = hasBit   -- whether a flag set (a whole number) has the bit b

local function whole(n) return type(n) == "number" and n > 0 and n < 2 ^ 31 and n == math.floor(n) end
Q.IsID = whole   -- a whole positive ID, as the game and QuestieDB use

-- t holds exactly 1..n and nothing else: n, else nil
local function dense(t)
	if type(t) ~= "table" then return nil end
	local count = 0
	for _ in pairs(t) do count = count + 1 end
	for i = 1, count do if t[i] == nil then return nil end end
	return count
end

-- a list of whole positive IDs: a copy, {} for nil, nil when it is anything else
local function ids(v)
	if v == nil then return {} end
	local n = dense(v)
	if not n then return nil end
	local out = {}
	for i = 1, n do
		if not whole(v[i]) then return nil end
		out[i] = v[i]
	end
	return out
end

-- read(id) with each known (non-nil) answer kept until another QuestieDB table loads;
-- callers treat the answers as read-only
local kept, keptOf = {}, nil
local function memo(read)
	local name = {}
	return function(id)
		if not whole(id) then return nil end
		local lib = rawget(_G, "LibQuestieDB")
		if lib ~= keptOf then kept, keptOf = {}, lib end
		local store = kept[name]
		if not store then store = {} kept[name] = store end
		local v = store[id]
		if v == nil then
			v = read(id)
			if v ~= nil then store[id] = v end
		end
		return v
	end
end

-- the reader of that kind when it has a record for the ID, else nil
local function record(questID, kind)
	local reader = entity(kind or "Quest")
	if not reader or not whole(questID) then return nil end
	local ok, exists = pcall(reader.Exists, questID)
	if ok and exists == true then return reader end
end

-- one field of a record, or nil when the read fails; ok false when it failed
local function field(reader, id, key)
	local ok, v = pcall(reader.Get, id, key)
	return ok, v
end

-- a field holding quest IDs as a list: {} when absent, nil when it is anything else
local function idList(reader, questID, key)
	local ok, v = field(reader, questID, key)
	if not ok then return nil end
	return ids(v)
end

-- the quest's QuestieDB flag mask, nil when not known (see StartsForGroup)
local function flagsOf(questID)
	local reader = record(questID)
	if not reader then return nil end
	local ok, flags = field(reader, questID, "questFlags")
	if not ok or type(flags) ~= "number" or not (flags > 0 and flags < 2 ^ 31)
		or flags ~= math.floor(flags) then return nil end
	return flags
end

-- true when the quest starts for the whole group (party-accept: escorts and group
-- events; stay-alive escorts are counted too, to be safe), false when QuestieDB's
-- record says it does not, nil when not known. A record reads 0 both for "no flags"
-- and for a missing field, so only a set flag mask (one value from the quest's data
-- row) is evidence; 0 is not known. Callers decide what nil allows.
function Q.StartsForGroup(questID)
	local flags = flagsOf(questID)
	if not flags then return nil end
	return hasBit(flags, PARTY_ACCEPT) or hasBit(flags, STAY_ALIVE)
end

-- true when QuestieDB flags the quest a raid quest, false when its flags say not, nil
-- when not known (as StartsForGroup)
function Q.IsRaid(questID)
	local flags = flagsOf(questID)
	if not flags then return nil end
	return hasBit(flags, RAID)
end

-- true when the quest starter hands an item over with the quest (QuestieDB sourceItemId),
-- false when the record says none, nil when not known
function Q.ProvidesItem(questID)
	local reader = record(questID)
	if not reader then return nil end
	local ok, v = field(reader, questID, "sourceItemId")
	if not ok then return nil end
	if v == 0 then return false end
	if whole(v) then return true end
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

-- ---------------------------------------------------------------- places on maps
local areaMaps, areaMapsOf   -- AreaID -> UiMapID, and the QuestieDB it was read from

-- QuestieDB hands its zone tables as Lua source (its documented contract): each runs
-- with no globals at all, and must give a table of numbers to numbers.
local function decode(source)
	if type(source) ~= "string" then return nil end
	local chunk = loadstring(source)
	if not chunk then return nil end
	setfenv(chunk, {})
	local ok, t = pcall(chunk)
	if not ok or type(t) ~= "table" then return nil end
	for k, v in pairs(t) do
		if type(k) ~= "number" or type(v) ~= "number" then return nil end
	end
	return t
end

local function maps()
	local lib = library()
	if lib and areaMapsOf == lib then return areaMaps or nil end
	areaMaps, areaMapsOf = false, lib   -- a failure is not read again for this QuestieDB
	local support = lib and type(lib.Support) == "table" and lib.Support
	if not (support and type(support.Get) == "function") then return nil end
	local ok, zones = pcall(support.Get, "ZoneDB")
	local private = ok and type(zones) == "table" and type(zones.private) == "table" and zones.private
	if not private then return nil end
	local base, over = decode(private.areaIdToUiMapId), decode(private.areaIdToUiMapIdOverride)
	if not (base and over) then return nil end
	for area, map in pairs(over) do base[area] = map end
	areaMaps = base
	return areaMaps
end

-- Whether QuestieDB can answer now: "ok", "missing" (not installed or not enabled),
-- "contract" (a release this file was not written for), "shape" (a quest, NPC, object or
-- item reader is not there as expected) or "maps" (its zone tables could not be read).
-- For a part's one line to the player.
function Q.Status()
	local lib, why = library()
	if not lib then return why end
	for _, kind in ipairs({ "Quest", "Npc", "Object", "Item" }) do
		if not entity(kind) then return "shape" end
	end
	return maps() and "ok" or "maps"
end

-- a map the client has (QuestieDB keeps some compatibility maps Forever lacks)
local function clientMap(map)
	if not whole(map) then return false end
	local ok, info = pcall(C_Map.GetMapInfo, map)
	return ok and type(info) == "table"
end

-- The 5-player dungeons of WoW Forever, by their QuestieDB area: its dungeon table also
-- holds raids, battlegrounds and the Deeprun Tram, and its rows do not say which is which.
-- A dungeon's other areas, name and entrances come from that table. The second line holds
-- the dungeons Forever added (City of Dalaran, The Drowned City, Blackmaw Hold, Ruins of
-- Lordaeron, Alcaz Prison, The Shaper's Terrace, Excavation Site: Wetlands, Krol'dok
-- Stronghold, The Hall of Thanes).
local DUNGEONS = { 209, 491, 717, 718, 719, 721, 722, 796, 1176, 1337, 1477, 1581, 1583, 1584, 2017, 2057, 2100,
	2437, 2557,
	16544, 16550, 16554, 16611, 16620, 16667, 16732, 16842, 16919 }
local dungeonList, dungeonsOf

-- The wings some of these dungeons are played as, by the dungeon's area: each wing's name
-- and the NPCs that stand in it (bosses, rares and quest NPCs only; one may stand in more
-- than one wing). Kept by hand: the facts file every quest, NPC and object of these
-- dungeons under the whole dungeon. door: the area of the dungeon row whose entrances are
-- the wing's own; without one the wing uses the whole dungeon's.
local WINGS = {
	[796] = {   -- Scarlet Monastery
		{ name = "Scarlet Monastery Graveyard", npcs = { 3981, 3983, 4543, 6488, 6489, 6490 } },
		{ name = "Scarlet Monastery Library", npcs = { 3974, 6487 } },
		{ name = "Scarlet Monastery Armory", npcs = { 3975 } },
		{ name = "Scarlet Monastery Cathedral", npcs = { 3976, 3977, 4542 } },
	},
	[2557] = {   -- Dire Maul
		{ name = "Dire Maul East", door = 10026, npcs = { 11490, 11491, 11492, 13280, 14327, 14354 } },
		{ name = "Dire Maul West", door = 10023,
			npcs = { 11467, 11486, 11487, 11488, 11489, 11496, 14358, 14368, 14371, 14381, 14382, 14383 } },
		{ name = "Dire Maul North", door = 10022, npcs = { 11501, 14321, 14322, 14323, 14324, 14325, 14326, 14338 } },
	},
	[2017] = {   -- Stratholme
		{ name = "Stratholme Living", npcs = { 10393, 10516, 10558, 10811, 10812, 10917, 10997, 11032, 11082 } },
		{ name = "Stratholme Undead", npcs = { 10435, 10436, 10437, 10438, 10440 } },
	},
	[1583] = {   -- Blackrock Spire
		{ name = "Lower Blackrock Spire",
			npcs = { 9196, 9217, 9218, 9219, 9236, 9237, 9568, 9596, 9718, 9736, 10220, 10376, 10596 } },
		{ name = "Upper Blackrock Spire", npcs = { 9816, 10363, 10430, 10509, 10899 } },
	},
}

local function set(list)
	local out = {}
	for _, id in ipairs(list) do out[id] = true end
	return out
end

-- a dungeon row's entrances ({ areaID, x, y } in percent) as { map, x, y }; nil when malformed
local function entrances(list, areaMap)
	if not dense(list) then return nil end
	local out = {}
	for _, e in ipairs(list) do
		if dense(e) ~= 3 then return nil end
		local area, x, y = e[1], e[2], e[3]
		if not (whole(area) and type(x) == "number" and type(y) == "number") then return nil end
		local map = areaMap[area]
		if clientMap(map) and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
			out[#out + 1] = { map = map, x = x / 100, y = y / 100 }
		end
	end
	return out
end

-- The dungeons: { { id, area, name, areas = { [areaID] = true } (its own and its other
-- areas), entrances = { { map, x, y } } } } by name; the name is the client's, else
-- QuestieDB's, else "area <id>". A dungeon played in wings is one entry per wing instead,
-- with the wing's name, its id area * 100 + its place in the list, npcs (a set: those that
-- stand in it) and wingNpcs (a set: those of all its wings); any other has its area as id.
-- nil when QuestieDB's dungeon table is missing or one of these rows is not as expected
-- (it is QuestieDB's private data, no contract); a dungeon it lacks is left out.
function Q.Dungeons()
	local lib = library()
	if lib and dungeonsOf == lib then return dungeonList or nil end
	dungeonList, dungeonsOf = false, lib   -- a failure is not read again for this QuestieDB
	local support = lib and type(lib.Support) == "table" and lib.Support
	local areaMap = maps()
	if not (support and type(support.Get) == "function" and areaMap) then return nil end
	local ok, zones = pcall(support.Get, "ZoneDB")
	local rows = ok and type(zones) == "table" and type(zones.private) == "table" and zones.private.dungeons
	if type(rows) ~= "table" then return nil end
	local out = {}
	for _, area in ipairs(DUNGEONS) do
		local row = rows[area]
		if row ~= nil then
			if type(row) ~= "table" or type(row[1]) ~= "string" then return nil end
			local others = row[2] == nil and {} or ids(row[2])
			local doors = entrances(row[4], areaMap)
			if not (others and doors) then return nil end
			local name = HB.Str(HB.Read("string", C_Map.GetAreaInfo, area)) or HB.Str(row[1]) or ("area " .. area)
			local d = { id = area, area = area, name = name, areas = { [area] = true }, entrances = doors }
			for _, other in ipairs(others) do d.areas[other] = true end
			local wings = WINGS[area]
			if wings then
				local all = {}
				for _, w in ipairs(wings) do
					for _, id in ipairs(w.npcs) do all[id] = true end
				end
				for i, w in ipairs(wings) do
					local own = w.door and rows[w.door]
					local wingDoors = own and type(own) == "table" and entrances(own[4], areaMap)
					if own and not wingDoors then return nil end
					out[#out + 1] = { id = area * 100 + i, area = area, name = w.name, areas = d.areas,
						entrances = wingDoors or doors, npcs = set(w.npcs), wingNpcs = all }
				end
			else
				out[#out + 1] = d
			end
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	dungeonList = out
	return out
end

-- QuestieDB's {[areaID] = {{x, y, phase?}, ...}} as { { map = uiMapID, x, y }, ... } with
-- x and y from 0 to 1. Forever's points are already Forever's: only the percentage is
-- divided. -1,-1 (inside an instance) and points on a map the client lacks are left out;
-- 0,0 is a real point. nil when the list is not of that shape.
local function places(spawns)
	if spawns == nil then return {} end
	if type(spawns) ~= "table" then return nil end
	local zones = maps()
	if not zones then return nil end
	local out = {}
	for area, points in pairs(spawns) do
		local n = dense(points)
		if not (whole(area) and n) then return nil end
		local map = zones[area]
		local drawable = clientMap(map)
		for i = 1, n do
			local p = points[i]
			if type(p) ~= "table" or type(p[1]) ~= "number" or type(p[2]) ~= "number" then return nil end
			local x, y = p[1], p[2]
			if drawable and not (x == -1 and y == -1) and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
				out[#out + 1] = { map = map, x = x / 100, y = y / 100 }
			end
		end
	end
	return out
end

local ENTITY = { npc = "Npc", object = "Object", item = "Item", quest = "Quest" }

-- The name QuestieDB gives an NPC, object or item (kind "npc", "object", "item"), or a
-- dungeon's (kind "dungeon", by its id; as Dungeons names it); nil when not known.
function Q.Name(kind, id)
	if kind == "dungeon" then
		for _, d in ipairs(Q.Dungeons() or {}) do
			if d.id == id then return d.name end
		end
		return nil
	end
	local reader = ENTITY[kind] and record(id, ENTITY[kind])
	if not reader then return nil end
	local ok, name = field(reader, id, "name")
	if ok and type(name) == "string" and name ~= "" then return name end
end

-- Where an NPC (kind "npc") or object ("object") stands: a list of { map, x, y }; nil when
-- not known.
function Q.Spawns(kind, id)
	local reader = (kind == "npc" or kind == "object") and record(id, ENTITY[kind])
	if not reader then return nil end
	local ok, spawns = field(reader, id, "spawns")
	if not ok then return nil end
	return places(spawns)
end

-- The player factions an NPC is friendly to: "A", "H" or "AH"; nil when neither or not
-- known.
local function friendly(npcID)
	local reader = record(npcID, ENTITY.npc)
	if not reader then return nil end
	local ok, v = field(reader, npcID, "friendlyToFaction")
	if ok and (v == "A" or v == "H" or v == "AH") then return v end
end

local templates, templatesOf   -- FactionTemplate id -> the player groups hostile to it, and the QuestieDB it came from

-- QuestieDB's faction templates: id -> a mask of the groups hostile to it (2 Alliance,
-- 4 Horde, 8 monsters); nil when not known
local function hostileGroups()
	local lib = library()
	if lib and templatesOf == lib then return templates or nil end
	templates, templatesOf = false, lib   -- a failure is not read again for this QuestieDB
	local support = lib and type(lib.Support) == "table" and lib.Support
	if not (support and type(support.Get) == "function") then return nil end
	local ok, mod = pcall(support.Get, "QuestieDB")
	local t = ok and type(mod) == "table" and mod.factionTemplate
	if type(t) ~= "table" then return nil end
	for k, v in pairs(t) do
		if not (whole(k) and (v == 0 or whole(v))) then return nil end
	end
	templates = t
	return t
end

-- whether an object's faction is hostile to the player group bit given; false when not known
local function objectHostile(objectID, bit)
	local reader = record(objectID, ENTITY.object)
	if not reader then return false end
	local ok, faction = field(reader, objectID, "factionID")
	local groups = ok and whole(faction) and faction ~= 0 and hostileGroups()
	local mask = groups and groups[faction]
	return type(mask) == "number" and hasBit(mask, bit)
end

-- The NPCs (kind "npc") or objects ("object") of a list this toon's faction can use, as a
-- new list: an NPC not friendly only to the other faction (Questie's rule), an object
-- whose faction is not hostile to this toon's (its faction template); not known: kept.
function Q.ForMyFaction(kind, list)
	local ok, mine = pcall(UnitFactionGroup, "player")
	mine = ok and HB.Readable(mine, "string")
	local other = mine == "Alliance" and "H" or mine == "Horde" and "A" or nil
	local bit = mine == "Alliance" and 2 or mine == "Horde" and 4 or nil
	local out = {}
	for _, id in ipairs(list) do
		local keep
		if kind == "object" then keep = not bit or not objectHostile(id, bit)
		else keep = not other or friendly(id) ~= other end
		if keep then out[#out + 1] = id end
	end
	return out
end

-- givers as { npcs, objects, items } (startedBy), or turn-ins as { npcs, objects }
-- (finishedBy); nil when not known
local function people(questID, key, slots)
	local reader = record(questID)
	if not reader then return nil end
	local ok, v = field(reader, questID, key)
	if not ok or type(v) ~= "table" then return nil end
	local out = {}
	for i, name in ipairs(slots) do
		out[name] = ids(v[i])
		if not out[name] then return nil end
	end
	return out
end
Q.Givers = memo(function(questID) return people(questID, "startedBy", { "npcs", "objects", "items" }) end)
function Q.TurnIns(questID) return people(questID, "finishedBy", { "npcs", "objects" }) end

-- ---------------------------------------------------------------- town services
-- QuestieDB's NPC flag bits by name (INNKEEPER, TRAINER, ...) for its game version; nil
-- when not known (they came with contract 4)
function Q.NpcFlagBits()
	local lib = library(4)
	local bits = lib and type(lib.Enum) == "table" and lib.Enum.npcFlags
	if type(bits) == "table" then return bits end
end

-- Every NPC ID QuestieDB knows (its shared list: read it, never change it); nil when not
-- known.
function Q.NpcIDs()
	local reader = entity("Npc")
	if not (reader and type(reader.GetAllIds) == "function") then return nil end
	local ok, list = pcall(reader.GetAllIds)
	if ok and type(list) == "table" then return list end
end

-- An NPC's services: its flags and the title under its name (in the client's language,
-- nil when none); nil when not known.
function Q.Services(npcID)
	local reader = record(npcID, ENTITY.npc)
	if not reader then return nil end
	local ok, flags = field(reader, npcID, "npcFlags")
	if not (ok and whole(flags)) then return nil end
	local okSub, sub = field(reader, npcID, "subName")
	return flags, okSub and type(sub) == "string" and sub or nil
end

-- Every item ID QuestieDB knows (its shared list: read it, never change it); nil when not
-- known.
function Q.ItemIDs()
	local reader = entity("Item")
	if not (reader and type(reader.GetAllIds) == "function") then return nil end
	local ok, list = pcall(reader.GetAllIds)
	if ok and type(list) == "table" then return list end
end

-- Who sells an item and what it is: { vendors = NPC IDs, class, subClass, level (the
-- level it needs, 0 for none) }; nil when nobody sells it or a field is not of its shape.
function Q.ItemSale(itemID)
	local reader = record(itemID, ENTITY.item)
	if not reader then return nil end
	local sellers = idList(reader, itemID, "vendors")
	if not (sellers and #sellers > 0) then return nil end
	local okC, class = field(reader, itemID, "class")
	local okS, sub = field(reader, itemID, "subClass")
	local okL, level = field(reader, itemID, "requiredLevel")
	if not (okC and okS and okL) then return nil end
	if type(class) ~= "number" or type(sub) ~= "number" then return nil end
	level = level == nil and 0 or level
	if type(level) ~= "number" or level < 0 then return nil end
	return { vendors = sellers, class = class, subClass = sub, level = level }
end

-- The items a hunter's pet can eat, as a set: of the food types named (the game's names,
-- any language: names[name] = true), or of every food type when names is nil; nil when
-- QuestieDB cannot say (before contract 5, or a client with no pet food).
function Q.PetFoodItems(names)
	local lib = library(5)
	local support = lib and type(lib.Support) == "table" and lib.Support
	if not (support and type(support.Get) == "function") then return nil end
	local ok, food = pcall(support.Get, "PetFood")
	if not (ok and type(food) == "table" and type(food.itemIdsByFoodType) == "table") then return nil end
	local byName = type(food.foodTypesByName) == "table" and food.foodTypesByName or {}
	local wanted
	if names then
		wanted = {}
		for name in pairs(names) do
			local t = byName[name]
			if t then wanted[t] = true end
		end
	end
	local out = {}
	for t, items in pairs(food.itemIdsByFoodType) do
		if (not wanted or wanted[t]) and type(items) == "table" then
			for _, id in ipairs(items) do
				if whole(id) then out[id] = true end
			end
		end
	end
	return out
end

-- The objects of a name in the client's language; nil when none or not known.
function Q.ObjectsNamed(name)
	local reader = entity("Object")
	if not (reader and type(reader.IdsByName) == "function") then return nil end
	local ok, list = pcall(reader.IdsByName, name)
	if ok and type(list) == "table" then return list end
end

-- ---------------------------------------------------------------- who can take a quest
-- Every quest ID QuestieDB knows (its shared list: read it, never change it); nil when
-- not known.
function Q.QuestIDs()
	local reader = entity("Quest")
	if not (reader and type(reader.GetAllIds) == "function") then return nil end
	local ok, list = pcall(reader.GetAllIds)
	if ok and type(list) == "table" then return list end
end

-- QuestieDB's quest schema: field name -> slot; nil when not known
local function questKeys()
	local lib = library()
	local meta = lib and type(lib.Meta) == "table" and lib.Meta.QuestMeta
	local keys = type(meta) == "table" and meta.questKeys
	if type(keys) == "table" then return keys end
end

-- whole-number fields of a quest: 0 for none (QuestieDB reads a missing number as 0, and a
-- field its schema lacks counts as none); nil when one is not known
local function numbers(questID, names)
	local reader, keys = record(questID), questKeys()
	if not (reader and keys) then return nil end
	local out = {}
	for _, key in ipairs(names) do
		local v = 0
		if keys[key] ~= nil then
			local ok
			ok, v = field(reader, questID, key)
			if not ok or type(v) ~= "number" or v ~= math.floor(v) or math.abs(v) >= 2 ^ 53 then return nil end
		end
		out[key] = v
	end
	return out
end

-- Who may take a quest at all, the cheap first look: { requiredLevel, questLevel,
-- requiredMaxLevel, requiredRaces, requiredClasses } (0: none); nil when not known.
Q.Basics = memo(function(questID)
	return numbers(questID, { "requiredLevel", "questLevel", "requiredMaxLevel", "requiredRaces", "requiredClasses" })
end)

-- Whether the character may take the quest by race and class: c is QuestTargets' me()
-- (race: its RaceMask bit, class: its class bit); nil when the quest is not known.
function Q.Eligible(questID, c)
	local b = Q.Basics(questID)
	if not (b and c) then return nil end
	if b.requiredRaces ~= 0 and not hasBit(b.requiredRaces, c.race) then return false end
	if b.requiredClasses ~= 0 and not hasBit(b.requiredClasses, c.class) then return false end
	return true
end

-- the quest's own level, nil when QuestieDB does not give one above 0
function Q.Level(questID)
	local b = Q.Basics(questID)
	local level = b and b.questLevel
	return type(level) == "number" and level > 0 and level or nil
end

-- gates that ask for something this file does not check (professions, reputation,
-- items, spells): set on a quest, the quest's availability is not known
local UNCHECKED = { "requiredSkill", "requiredRanks", "requiredMinRep", "requiredMaxRep", "requiredSourceItems",
	"requiredSpell", "requiredSpecialization" }

-- The quest gates (QuestieDB's quest schema): availableStartingWith,
-- availableUntilCompleted, disabledByQuest, nextQuestInChain, parentQuest,
-- breadcrumbForQuestId, specialFlags (0: none), zoneOrSort (an area above 0, a quest
-- category below), all / any (preQuestGroup /
-- preQuestSingle), exclusiveTo, and unchecked = true when a gate from UNCHECKED is set;
-- nil when not known.
Q.Gates = memo(function(questID)
	local out = numbers(questID, { "availableStartingWith", "availableUntilCompleted", "disabledByQuest",
		"nextQuestInChain", "parentQuest", "breadcrumbForQuestId", "specialFlags", "zoneOrSort" })
	if not out then return nil end
	local reader, keys = record(questID), questKeys()
	for _, key in ipairs(UNCHECKED) do
		if keys[key] ~= nil then
			local ok, v = field(reader, questID, key)
			if not ok then return nil end
			if v ~= nil and v ~= 0 then out.unchecked = true end
		end
	end
	local pre = Q.Prerequisites(questID)
	out.exclusiveTo = idList(reader, questID, "exclusiveTo")
	if not (pre and out.exclusiveTo) then return nil end
	out.all, out.any = pre.all, pre.any
	return out
end)

-- What a quest's tooltip shows with Shift (Questie's map tooltip): { text = the objective
-- text lines (objectivesText), reputation = { { faction, value } } (reputationReward),
-- breadcrumbs = quest IDs, zone = zoneOrSort (an area above 0) }; a field the schema
-- lacks counts as none, a malformed text line or reward is left out; nil when not known.
function Q.Details(questID)
	local reader, keys = record(questID), questKeys()
	local nums = numbers(questID, { "zoneOrSort" })
	if not (reader and keys and nums) then return nil end
	local crumbs = keys.breadcrumbs == nil and {} or idList(reader, questID, "breadcrumbs")
	if not crumbs then return nil end
	local out = { text = {}, reputation = {}, breadcrumbs = crumbs, zone = nums.zoneOrSort }
	local okT, text = field(reader, questID, "objectivesText")
	if okT and type(text) == "table" then
		for _, l in ipairs(text) do if type(l) == "string" and l ~= "" then out.text[#out.text + 1] = l end end
	end
	local okR, rep = field(reader, questID, "reputationReward")
	if okR and type(rep) == "table" then
		for _, r in ipairs(rep) do
			local faction, value = type(r) == "table" and r[1], type(r) == "table" and r[2]
			if whole(faction) and type(value) == "number" and value == math.floor(value) and math.abs(value) < 1e6 then
				out.reputation[#out.reputation + 1] = { faction = faction, value = value }
			end
		end
	end
	return out
end

-- The items a quest names, each once: the one its giver hands over (sourceItemId), the
-- ones it needs (requiredSourceItems), then its objectives' (item rows, a spell's item,
-- the hidden objectives' item references); a field the schema lacks counts as none; nil
-- when not known.
function Q.Items(questID)
	local reader, keys, objectives = record(questID), questKeys(), Q.Objectives(questID)
	if not (reader and keys and objectives) then return nil end
	local out, seen = {}, {}
	local function add(id)
		if whole(id) and not seen[id] then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	if keys.sourceItemId ~= nil then
		local ok, id = field(reader, questID, "sourceItemId")
		if not ok then return nil end
		add(id)
	end
	local needed = keys.requiredSourceItems == nil and {} or idList(reader, questID, "requiredSourceItems")
	if not needed then return nil end
	for _, id in ipairs(needed) do add(id) end
	for _, o in ipairs(objectives) do
		if o.kind == "item" then add(o.ids[1]) end
		add(o.item)
		for _, ref in ipairs(o.refs or {}) do if ref.kind == "item" then add(ref.id) end end
	end
	return out
end

-- The requiredRaces bit of a race (the race ID UnitRace gives), from QuestieDB's own
-- table (contract 3; an older QuestieDB answers nil, so no quest is taken for available)
function Q.RaceMask(raceID)
	local lib = library(3)
	if not lib then return nil end
	local masks = type(lib.Enum) == "table" and lib.Enum.raceMaskById
	local v = type(masks) == "table" and masks[raceID]
	if type(v) == "number" and v > 0 and v < 2 ^ 53 and v == math.floor(v) then return v end
end

-- The NPCs and objects an item drops from: { npcs, objects }; nil when not known.
Q.ItemSources = memo(function(itemID)
	local reader = record(itemID, "Item")
	if not reader then return nil end
	local okN, npcs = field(reader, itemID, "npcDrops")
	local okO, objects = field(reader, itemID, "objectDrops")
	npcs, objects = okN and ids(npcs), okO and ids(objects)
	if not (npcs and objects) then return nil end
	return { npcs = npcs, objects = objects }
end)

local KINDS = { [1] = "creature", [2] = "object", [3] = "item" }
local REFERENCES = { monster = "npc", item = "item", object = "object" }

-- text of a row: a string, or nil when none
local function rowText(t)
	if t == nil then return nil end
	if type(t) ~= "string" then return false end
	return t ~= "" and t or nil
end

-- The quest's objectives, one entry each in QuestieDB's order: creature, object and
-- item rows, kill credit (all its NPCs), spell (with the item it needs, if any), the
-- area to reach (triggerEnd) and the hidden ones (extraObjectives). Each entry:
-- { kind, ids, text, group, row, index (extraObjectives' objective index), item (a
-- spell's item), refs (extra: { kind, id } list), spawns (area and extra: places), icon
-- (extra: the picture QuestieDB names, in Questie's numbering) }.
-- The order is QuestieDB's, not the quest log's: matching an entry to the game's
-- objective is the caller's. nil when not known, also when one row is malformed.
function Q.Objectives(questID)
	local reader = record(questID)
	if not reader then return nil end
	local ok, groups = field(reader, questID, "objectives")
	if not ok or type(groups) ~= "table" then return nil end
	local out = {}
	for g = 1, 3 do
		local rows = groups[g]
		local n = rows == nil and 0 or dense(rows)
		if not n then return nil end
		for r = 1, n do
			local row = rows[r]
			local text = type(row) == "table" and rowText(row[2])
			if not (type(row) == "table" and whole(row[1]) and text ~= false) then return nil end
			out[#out + 1] = { kind = KINDS[g], ids = { row[1] }, text = text, group = g, row = r }
		end
	end
	local credits = groups[5]
	local n = credits == nil and 0 or dense(credits)
	if not n then return nil end
	for r = 1, n do
		local row = credits[r]
		local list = type(row) == "table" and ids(row[1])
		local text = type(row) == "table" and rowText(row[3])
		if not (list and #list > 0 and text ~= false) then return nil end
		out[#out + 1] = { kind = "killcredit", ids = list, text = text, group = 5, row = r }
	end
	local spells = groups[6]
	n = spells == nil and 0 or dense(spells)
	if not n then return nil end
	for r = 1, n do
		local row = spells[r]
		local text = type(row) == "table" and rowText(row[2])
		local item = type(row) == "table" and row[3]
		if not (type(row) == "table" and whole(row[1]) and text ~= false and type(item) == "number") then return nil end
		out[#out + 1] = { kind = "spell", ids = { row[1] }, text = text, item = whole(item) and item or nil, group = 6, row = r }
	end
	local okT, trigger = field(reader, questID, "triggerEnd")
	if not okT then return nil end
	if trigger ~= nil then
		local text = type(trigger) == "table" and rowText(trigger[1])
		local spawns = type(trigger) == "table" and places(trigger[2])
		if not (spawns and text ~= false) then return nil end
		out[#out + 1] = { kind = "area", ids = {}, text = text, spawns = spawns }
	end
	local okE, extras = field(reader, questID, "extraObjectives")
	if not okE then return nil end
	n = extras == nil and 0 or dense(extras)
	if not n then return nil end
	for r = 1, n do
		local row = extras[r]
		if type(row) ~= "table" then return nil end
		local spawns, text, index = places(row[1]), rowText(row[3]), row[4]
		local refs, count = {}, row[5] == nil and 0 or dense(row[5])
		if not (spawns and text ~= false and type(index) == "number" and count) then return nil end
		for i = 1, count do
			local ref = row[5][i]
			local kind = type(ref) == "table" and REFERENCES[ref[1]]
			if not (kind and whole(ref[2])) then return nil end
			refs[i] = { kind = kind, id = ref[2] }
		end
		out[#out + 1] = { kind = "extra", ids = {}, text = text, refs = refs, spawns = spawns,
			index = whole(index) and index or nil, icon = whole(row[2]) and row[2] or nil, group = "extra", row = r }
	end
	return out
end

-- ---------------------------------------------------------------- the picked source
-- HB.QuestDB: each call answered by the source picked now (QuestieDB's above, else
-- HB.QuestFacts); a call a source cannot answer gives nil ("not known").
local function native() return HB.db ~= nil and HB.db.questFacts == "haplobox" end
local D = { HasBit = hasBit, IsID = whole, Native = native }
for name in pairs(Q) do
	D[name] = D[name] or function(...)
		local fn = (native() and HB.QuestFacts or Q)[name]
		if fn then return fn(...) end
	end
end
-- What the answers now come from, for caches to compare (~=): the QuestieDB table loaded
-- (nil while none), or HaploBox's tables (one table for the whole session).
function D.SourceKey()
	if native() then return HB.QuestFacts.Key() end
	return rawget(_G, "LibQuestieDB")
end
-- Rises when HaploBox's facts gain what this account's toons recorded (0 for QuestieDB):
-- caches compare it with SourceKey, the team's guide queue only SourceKey.
function D.Revision() return native() and HB.QuestFacts.Revision() or 0 end
-- One source's own calls ("questie" or "haplobox"), whichever is picked; only the parity
-- report (QuestParity.lua) reads both side by side.
function D.Backend(name) return name == "haplobox" and HB.QuestFacts or Q end
HB.QuestDB = D
