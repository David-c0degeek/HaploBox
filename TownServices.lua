-- Town services as Questie's townsfolk: where innkeepers, flight masters, mailboxes and
-- the like stand, from the installed QuestieDB. Most come from QuestieDB's NPC flags;
-- the ones only a name tells (mailboxes, meeting stones, trainers, poison and general goods
-- vendors, quartermasters) only on
-- an English game client, where QuestieDB's names are English. Vendors of a kind of goods
-- (food, drink, pet food, ammo, reagents, trade goods, bags, potions) come from what
-- QuestieDB's items say about who sells them: their class and subclass, the level they
-- need and, to tell food from drink, the game's own spell on the item; no item list is
-- written down here. QuestieDB's whole NPC and item lists are walked, a part a frame,
-- once per QuestieDB; another QuestieDB (a reload of it) drops what was found, walks
-- under way included, and walks again.
local HB = HaploBox

local S = {}
HB.TownServices = S

-- the services QuestieDB's NPC flags name
local FLAG = { innkeeper = "INNKEEPER", flightMaster = "FLIGHT_MASTER", banker = "BANKER", auctioneer = "AUCTIONEER",
	repair = "REPAIR", stableMaster = "STABLEMASTER", battlemaster = "BATTLEMASTER", spiritHealer = "SPIRIT_HEALER" }
-- the objects found by their English name
local OBJECT = { mailbox = "Mailbox", meetingStone = "Meeting Stone" }
-- the professions and the titles their trainers go by, the whole title or its last words
-- ("Artisan Alchemist", "Superior Cook"); the client's titles are mostly the trade's
-- practitioner, not "<profession> Trainer"
local PROFESSIONS = {
	{ "Alchemy", { "Alchemist", "Alchemy Trainer", "Alchemist Trainer" } },
	{ "Blacksmithing", { "Blacksmith", "Blacksmithing Trainer", "Armorsmith", "Weaponsmith", "Armor Crafter", "Weapon Crafter" } },
	{ "Cooking", { "Cooking Trainer", "Cook", "Butcher" } },
	{ "Enchanting", { "Enchanter", "Enchanting Trainer" } },
	{ "Engineering", { "Engineer", "Engineering Trainer" } },
	{ "First Aid", { "First Aid Trainer", "Physician", "Trauma Surgeon" } },
	{ "Fishing", { "Fishing Trainer", "Fishing Trainer & Supplies", "Fisherman" } },
	{ "Herbalism", { "Herbalism Trainer", "Herbalist" } },
	{ "Leatherworking", { "Leatherworker", "Leathercrafter", "Leatherworking Trainer" } },
	{ "Mining", { "Mining Trainer", "Miner" } },
	{ "Skinning", { "Skinning Trainer", "Skinner" } },
	{ "Tailoring", { "Tailor", "Tailoring Trainer" } },
}
-- goods by QuestieDB's item class (and subclass): sold whatever the toon's level
local GOODS = { [1] = "bags", [5] = "reagents", [7] = "tradeGoods" }
local CONSUMABLE, POTION, FOOD_OR_DRINK, AMMO = 0, 3, 0, 6
local WINDOW = 20      -- food, drink, pet food and ammo: the level they need, at most this far under the toon's
local FOOD_SPELL, DRINK_SPELL = 433, 430   -- the game's own "Food" and "Drink" spells, for their names
local CHUNK = 2000     -- IDs looked at a frame

local source           -- HB.QuestDB.SourceKey() of the source what is below was read from
local sourceRevision   -- and its HB.QuestDB.Revision()
local found = {}       -- walk name -> what it found, once it is done
local walks = {}       -- walk name -> the walk under way
local waiting = {}     -- walk name -> what to run once it is done
local places = {}      -- kind (and, for the kinds by level, the level) -> its places
local itemWaiting = {} -- what to run when an item a kind waits on is loaded
local pendingItems = {} -- item -> true while a kind waits on its data

local function english()
	local ok, l = pcall(GetLocale)
	return ok and (l == "enUS" or l == "enGB")
end

-- the profession a trainer's title names, or nil
local function profession(sub)
	for _, p in ipairs(PROFESSIONS) do
		for _, title in ipairs(p[2]) do
			if sub == title or sub:sub(-(#title + 1)) == " " .. title then return p[1] end
		end
	end
end

-- The professions whose trainers are a kind of their own ("trainer:<profession>"), in order
function S.Professions()
	local out = {}
	for i, p in ipairs(PROFESSIONS) do out[i] = p[1] end
	return out
end

-- a general goods vendor's title: "General Goods", "General Goods Merchant", "General
-- Supplies", "Engineering & General Goods Supplier", "General & Trade Supplies"; the
-- trade goods vendors ("General Trade Goods Vendor") are not
local function generalGoods(sub)
	return sub:find("General Goods", 1, true) ~= nil or sub:find("General Supplies", 1, true) ~= nil
		or sub == "General & Trade Supplies"
end

-- Quartermasters by title ("Accessories Quartermaster") or, where the title is their
-- faction's, by name ("Argent Quartermaster Hasana"); a battleground faction's is its
-- "Supply Officer"
local function quartermaster(name, sub)
	return (name and name:find("Quartermaster", 1, true) or sub and (sub:find("Quartermaster", 1, true)
		or sub:find("Supply Officer", 1, true))) ~= nil
end

-- fn added to list once
local function remember(list, fn)
	for _, known in ipairs(list) do
		if known == fn then return end
	end
	list[#list + 1] = fn
end

local function add(into, kind, id)
	local list = into[kind] or {}
	list[#list + 1] = id
	into[kind] = list
end

-- an NPC's kinds, added to into
local function sortNpc(id, w, into)
	local Q = HB.QuestDB
	local flags, sub = Q.Services(id)
	if not flags then return end
	for kind, name in pairs(FLAG) do
		if w.bits[name] and Q.HasBit(flags, w.bits[name]) then add(into, kind, id) end
	end
	-- without any flag it is a mob
	if w.english and flags ~= 0 and quartermaster(Q.Name("npc", id), sub) then add(into, "quartermaster", id) end
	if w.english and sub and w.bits.VENDOR and Q.HasBit(flags, w.bits.VENDOR) then
		if sub:find("Poison", 1, true) then add(into, "poisons", id) end
		if generalGoods(sub) then add(into, "generalGoods", id) end
	end
	if w.english and sub and w.bits.TRAINER and Q.HasBit(flags, w.bits.TRAINER) then
		local trade = profession(sub)
		if sub == w.classTrainer then add(into, "classTrainer", id)
		elseif sub == "Weapon Master" then add(into, "weaponMaster", id)
		elseif sub == "Portal Trainer" then
			if w.mage then add(into, "portalTrainer", id) end
		elseif sub:match(" Riding Instructor$") or sub:match(" Riding Trainer$") then add(into, "ridingTrainer", id)
		elseif trade then add(into, "trainer:" .. trade, id) end
	end
end

-- an item someone sells: its vendors under the goods kind, or, for the kinds by level,
-- the item with the level it needs
local function sortItem(id, w, into)
	local sale = HB.QuestDB.ItemSale(id)
	if not sale then return end
	if sale.class == nil then   -- own facts: the game is loading what kind of item it is
		if HB.ItemLoading(id) then into.unsure[id], pendingItems[id] = true, true end
		return
	end
	local goods = GOODS[sale.class] or (sale.class == CONSUMABLE and sale.subClass == POTION and "potions")
	if goods then
		into.goods[goods] = into.goods[goods] or {}
		for _, v in ipairs(sale.vendors) do into.goods[goods][v] = true end
	end
	if sale.class == AMMO or (sale.class == CONSUMABLE and sale.subClass == FOOD_OR_DRINK) or w.petFood[id] then
		into.sold[#into.sold + 1] = { item = id, level = sale.level, vendors = sale.vendors,
			ammo = sale.class == AMMO, eaten = sale.class == CONSUMABLE }
	end
end

local WALKS
-- another source than the one read (another QuestieDB, the other picked source, or new
-- records in HaploBox's own): forget what was read from it
local function fresh()
	local now, revision = HB.QuestDB.SourceKey(), HB.QuestDB.Revision()
	if now ~= source or revision ~= sourceRevision then
		source, sourceRevision, found, walks, places, pendingItems, itemWaiting = now, revision, {}, {}, {}, {}, {}
	end
end

-- a walk is done (or there is nothing to walk): its lists, then whoever asked
local function done(name, result)
	walks[name], found[name] = nil, result
	local run = waiting[name] or {}
	waiting[name] = {}
	for _, fn in ipairs(run) do
		local ok, err = pcall(fn)
		if not ok then HB.ReportError("town services", err) end
	end
end

local startWalk
-- one part of walk w; a walk another source dropped stops (the new one walks on its own)
local function step(name, w)
	fresh()
	if walks[name] ~= w then
		if not walks[name] and not found[name] then startWalk(name) end
		return
	end
	local last = math.min(w.i + CHUNK - 1, #w.ids)
	for i = w.i, last do WALKS[name].sort(w.ids[i], w, w.found) end
	w.i = last + 1
	if w.i <= #w.ids then C_Timer.After(0, function() step(name, w) end) return end
	done(name, w.found)
end

function startWalk(name)
	local w = WALKS[name].start()
	if not w then done(name, WALKS[name].none()) return end
	w.i = 1
	walks[name] = w
	C_Timer.After(0, function() step(name, w) end)
end

WALKS = {
	npc = { sort = sortNpc, none = function() return {} end, start = function()
		local Q = HB.QuestDB
		local bits, ids = Q.NpcFlagBits(), Q.NpcIDs()
		if not (bits and ids) then return nil end
		local ok, class, file = HB.PCall(UnitClass, "player")
		class = ok and HB.Readable(class, "string")
		return { ids = ids, bits = bits, english = english(), classTrainer = class and class .. " Trainer",
			mage = ok and HB.Readable(file, "string") == "MAGE", found = {} }
	end },
	item = { sort = sortItem, none = function() return { goods = {}, sold = {}, unsure = {} } end, start = function()
		local Q = HB.QuestDB
		local ids = Q.ItemIDs()
		if not ids then return nil end
		local w = { ids = ids, petFood = Q.PetFoodItems() or {} }
		w.found = WALKS.item.none()
		return w
	end },
}

-- what walk name found, or nil while it is under way (whenReady then runs once it is done)
local function ready(name, whenReady)
	if not found[name] and not walks[name] then startWalk(name) end
	if found[name] then return found[name] end
	if whenReady then
		waiting[name] = waiting[name] or {}
		remember(waiting[name], whenReady)
	end
	return nil
end

local function myLevel() return HB.Read("number", UnitLevel, "player") or 0 end

-- the food types the toon's pet eats, as the game names them; {} without a pet
local function petFoodNames()
	local get = C_PetInfo and C_PetInfo.GetPetFoodTypes
	local ok, names = HB.PCall(get)
	if ok and type(names) == "table" then return names end
	return {}
end

-- the NPCs of a set or list that are vendors (QuestieDB's VENDOR flag), as a sorted list;
-- HaploBox's own facts take an item's sellers from recorded sales, which prove it
local function vendors(set)
	local Q = HB.QuestDB
	local own = Q.Native()
	local bits = not own and Q.NpcFlagBits()
	local bit = bits and bits.VENDOR
	local out = {}
	for id in pairs(set) do
		local flags = bit and Q.Services(id)
		if own or (flags and Q.HasBit(flags, bit)) then out[#out + 1] = id end
	end
	table.sort(out)
	return out
end

-- food or drink by the game's spell on the item: "food", "drink", false (neither, or
-- the game has answered without a spell), or nil while its data is loading
local foodNames
local function eatenAs(item)
	foodNames = foodNames or {}
	if not foodNames.food then
		local get = C_Spell and C_Spell.GetSpellName
		local okF, food = HB.PCall(get, FOOD_SPELL)
		local okD, drink = HB.PCall(get, DRINK_SPELL)
		foodNames.food = okF and HB.Readable(food, "string") or nil
		foodNames.drink = okD and HB.Readable(drink, "string") or nil
	end
	local spell = HB.ItemSpell(item)
	if spell then
		return spell == foodNames.food and "food" or spell == foodNames.drink and "drink" or false
	end
	if HB.ItemLoading(item) then return nil end
	return false
end

-- the vendors of a kind by level: food, drink, petFood or ammo, for an item the toon
-- can use now (needing at most its level, at most WINDOW levels under it)
local function soldByLevel(kind, sold, level, whenReady)
	local Q = HB.QuestDB
	local set = {}
	local eats = kind == "petFood" and {} or nil
	if eats then
		local wanted = {}
		for _, name in ipairs(petFoodNames()) do wanted[name] = true end
		eats = Q.PetFoodItems(wanted) or {}
	end
	local waitingOnItems = false
	for _, s in ipairs(sold) do
		-- a level the source does not state is the game's, once it has loaded the item
		local need = s.level or select(7, HB.ItemInfo(s.item))
		if need == nil and HB.ItemLoading(s.item) then pendingItems[s.item], waitingOnItems = true, true end
		local usable = need ~= nil and need <= level and need >= level - WINDOW
		local match
		if not usable then match = false
		elseif kind == "ammo" then match = s.ammo
		elseif kind == "petFood" then match = eats[s.item] == true
		elseif s.eaten then
			local as = eatenAs(s.item)
			if as == nil then
				pendingItems[s.item], waitingOnItems = true, true
			end
			match = as == kind
		end
		if match then
			for _, v in ipairs(s.vendors) do set[v] = true end
		end
	end
	if waitingOnItems and whenReady then remember(itemWaiting, whenReady) end
	return Q.ForMyFaction("npc", vendors(set)), waitingOnItems
end

local BY_LEVEL = { food = true, drink = true, petFood = true, ammo = true }

-- Where a kind of service is: { map, x, y, kind ("npc" or "object"), id, name } each; nil
-- while QuestieDB's NPCs or items are still being looked through (whenReady then runs
-- once they are). Kinds: innkeeper, flightMaster, banker, auctioneer, repair, stableMaster,
-- battlemaster, spiritHealer (NPC flags; none before QuestieDB contract 4), mailbox,
-- meetingStone, classTrainer (this toon's class), "trainer:<profession>" (S.Professions),
-- weaponMaster, portalTrainer (a Mage only), ridingTrainer, poisons, generalGoods and quartermaster (by
-- name: an English client only; else none), and the vendors of bags, reagents (any reagent, not only this toon's
-- class's), tradeGoods, potions, food, drink, petFood (what this toon's pet eats) and ammo
-- (the last four for what the toon's level can use; food and drink fill in as the game
-- loads the items, and whenReady runs again then). NPCs friendly only to the other
-- faction, and objects of a faction hostile to this toon's, are left out.
function S.Places(kind, whenReady)
	fresh()
	local key = BY_LEVEL[kind] and (kind .. ":" .. myLevel()) or kind
	if kind == "petFood" then key = key .. ":" .. table.concat(petFoodNames(), ",") end
	if places[key] then return places[key] end
	local Q = HB.QuestDB
	local from, ids, partial = "npc"
	if OBJECT[kind] then
		from, ids = "object", english() and Q.ForMyFaction("object", Q.ObjectsNamed(OBJECT[kind]) or {}) or {}
	elseif BY_LEVEL[kind] or kind == "bags" or kind == "reagents" or kind == "tradeGoods" or kind == "potions" then
		local items = ready("item", whenReady)
		if not items then return nil end
		if next(items.unsure) then   -- sorted again as the game loads them
			partial = true
			if whenReady then remember(itemWaiting, whenReady) end
		end
		if BY_LEVEL[kind] then
			local waitingOnItems
			ids, waitingOnItems = soldByLevel(kind, items.sold, myLevel(), whenReady)
			partial = partial or waitingOnItems
		else
			ids = Q.ForMyFaction("npc", vendors(items.goods[kind] or {}))
		end
	else
		local npcs = ready("npc", whenReady)
		if not npcs then return nil end
		ids = Q.ForMyFaction("npc", npcs[kind] or {})
	end
	local out = {}
	for _, id in ipairs(ids) do
		local name = Q.Name(from, id)
		for _, p in ipairs(Q.Spawns(from, id) or {}) do
			p.kind, p.id, p.name = from, id, name
			out[#out + 1] = p
		end
	end
	if not partial then places[key] = out end
	return out
end

-- The game loaded an item (Core's ItemInfoLoaded), or refused to: when a kind waited on it,
-- the item is sorted again, the kinds are worked out again and whoever asked is told.
function S.ItemLoaded(item)
	fresh()
	if not pendingItems[item] then return end
	pendingItems[item] = nil
	local w = walks.item   -- an answer can come while the walk is still under way
	local items = found.item or (w and w.found)
	if items and items.unsure[item] then
		items.unsure[item] = nil
		sortItem(item, w or { petFood = HB.QuestDB.PetFoodItems() or {} }, items)
		places = {}
	end
	local run = itemWaiting
	itemWaiting = {}
	for _, fn in ipairs(run) do
		local ok, err = pcall(fn)
		if not ok then HB.ReportError("town services", err) end
	end
end
