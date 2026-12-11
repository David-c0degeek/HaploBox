-- Town services as Questie's townsfolk: where innkeepers, flight masters, mailboxes and
-- the like stand, from the installed QuestieDB. Most come from QuestieDB's NPC flags;
-- the ones only a name tells (mailboxes, meeting stones, trainers) only on an English
-- game client, where QuestieDB's names are English. The NPCs are found by walking
-- QuestieDB's whole NPC list, a part a frame, once per QuestieDB; another QuestieDB
-- (a reload of it) drops what was found, a walk under way included, and walks again.
local HB = HaploBox

local S = {}
HB.TownServices = S

-- the services QuestieDB's NPC flags name
local FLAG = { innkeeper = "INNKEEPER", flightMaster = "FLIGHT_MASTER", banker = "BANKER", auctioneer = "AUCTIONEER",
	repair = "REPAIR", stableMaster = "STABLEMASTER", battlemaster = "BATTLEMASTER", spiritHealer = "SPIRIT_HEALER" }
-- the objects found by their English name
local OBJECT = { mailbox = "Mailbox", meetingStone = "Meeting Stone" }
-- the professions whose trainers count ("Master Alchemy Trainer" too); pet, portal,
-- riding and other trainers do not
local PROFESSIONS = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid", "Fishing",
	"Herbalism", "Inscription", "Jewelcrafting", "Leatherworking", "Mining", "Skinning", "Tailoring" }
local CHUNK = 2000   -- NPCs looked at a frame

local lib            -- the QuestieDB what is below was read from
local npcs           -- kind -> NPC IDs, once the walk is done
local walk           -- the walk under way
local places = {}    -- kind -> its places
local waiting = {}   -- what to run once the walk is done

local function english()
	local ok, l = pcall(GetLocale)
	return ok and (l == "enUS" or l == "enGB")
end

local function profession(what)
	for _, p in ipairs(PROFESSIONS) do
		if what == p or what:sub(-(#p + 1)) == " " .. p then return true end
	end
	return false
end

local function add(into, kind, id)
	local list = into[kind] or {}
	list[#list + 1] = id
	into[kind] = list
end

-- an NPC's kinds, added to into
local function sort(id, w, into)
	local Q = HB.QuestDB
	local flags, sub = Q.Services(id)
	if not flags then return end
	for kind, name in pairs(FLAG) do
		if w.bits[name] and Q.HasBit(flags, w.bits[name]) then add(into, kind, id) end
	end
	if w.english and sub and w.bits.TRAINER and Q.HasBit(flags, w.bits.TRAINER) then
		local what = sub:match("^(.-) Trainer$")
		if sub == w.classTrainer then add(into, "classTrainer", id)
		elseif sub == "Weapon Master" then add(into, "weaponMaster", id)
		elseif sub == "Portal Trainer" then
			if w.mage then add(into, "portalTrainer", id) end
		elseif sub:match(" Riding Instructor$") or sub:match(" Riding Trainer$") then add(into, "ridingTrainer", id)
		elseif what and profession(what) then add(into, "professionTrainer", id) end
	end
end

-- another QuestieDB than the one read: forget what was read from it
local function fresh()
	local now = rawget(_G, "LibQuestieDB")
	if now ~= lib then lib, npcs, walk, places = now, nil, nil, {} end
end

-- the walk is done (or there is nothing to walk): the lists, then whoever asked
local function done(found)
	walk, npcs = nil, found
	local run = waiting
	waiting = {}
	for _, fn in ipairs(run) do
		local ok, err = pcall(fn)
		if not ok then HB.debug("town services: " .. tostring(err)) end
	end
end

local startWalk
-- one part of walk w; a walk another QuestieDB dropped stops (the new one walks on its own)
local function step(w)
	fresh()
	if walk ~= w then
		if not walk and not npcs then startWalk() end
		return
	end
	local last = math.min(w.i + CHUNK - 1, #w.ids)
	for i = w.i, last do sort(w.ids[i], w, w.found) end
	w.i = last + 1
	if w.i <= #w.ids then C_Timer.After(0, function() step(w) end) return end
	done(w.found)
end

function startWalk()
	local Q = HB.QuestDB
	local bits, ids = Q.NpcFlagBits(), Q.NpcIDs()
	if not (bits and ids) then done({}) return end
	local ok, class, file = HB.PCall(UnitClass, "player")
	class = ok and HB.Readable(class, "string")
	local w = { ids = ids, i = 1, bits = bits, english = english(), classTrainer = class and class .. " Trainer",
		mage = ok and HB.Readable(file, "string") == "MAGE", found = {} }
	walk = w
	C_Timer.After(0, function() step(w) end)
end

-- Where a kind of service is: { map, x, y, kind ("npc" or "object"), id, name } each; nil
-- while QuestieDB's NPCs are still being looked through (whenReady then runs once they
-- are). Kinds: innkeeper, flightMaster, banker, auctioneer, repair, stableMaster,
-- battlemaster, spiritHealer (NPC flags; none before QuestieDB contract 4), mailbox,
-- meetingStone, classTrainer (this toon's class), professionTrainer, weaponMaster,
-- portalTrainer (a Mage only), ridingTrainer (by name: an English client only; else none). NPCs friendly only to the other faction, and objects of a faction hostile to this toon's, are left out.
function S.Places(kind, whenReady)
	fresh()
	if places[kind] then return places[kind] end
	local Q = HB.QuestDB
	local from, ids = "npc"
	if OBJECT[kind] then
		from, ids = "object", english() and Q.ForMyFaction("object", Q.ObjectsNamed(OBJECT[kind]) or {}) or {}
	else
		if not npcs and not walk then startWalk() end
		if not npcs then
			if whenReady then
				local known = false
				for _, fn in ipairs(waiting) do known = known or fn == whenReady end
				if not known then waiting[#waiting + 1] = whenReady end
			end
			return nil
		end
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
	places[kind] = out
	return out
end
