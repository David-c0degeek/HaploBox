-- Town services as Questie's townsfolk: from QuestieDB's NPC flags and, on an English
-- client, names; on the minimap and world map, each switched on its own.

local FLAGS = { QUEST_GIVER = 2, VENDOR = 4, FLIGHT_MASTER = 8, TRAINER = 16, SPIRIT_HEALER = 32, INNKEEPER = 128,
	BANKER = 256, BATTLEMASTER = 2048, AUCTIONEER = 4096, STABLEMASTER = 8192, REPAIR = 16384 }
local WOLVES, WOLF = 33, 299

local function at(x, y) return { [12] = { { x, y } } } end
local function npc(name, flags, sub, x, y, friendly)
	return { name = name, npcFlags = flags, subName = sub, spawns = at(x or 50, y or 50), friendlyToFaction = friendly }
end

-- every kind once (the player stands at 50,50 of map 1429), and NPCs that look like
-- services but are none for this Alliance Mage
local function town(extra)
	local n = {
		[1] = npc("Innkeeper Farley", FLAGS.INNKEEPER + FLAGS.VENDOR, nil, 51, 50, "A"),
		[2] = npc("Innkeeper Grosk", FLAGS.INNKEEPER, nil, 52, 50, "H"),
		[3] = npc("Thor", FLAGS.FLIGHT_MASTER, "Gryphon Master", 50, 51, "AH"),
		[4] = npc("Banker", FLAGS.BANKER), [5] = npc("Auctioneer", FLAGS.AUCTIONEER),
		[6] = npc("Smith", FLAGS.REPAIR + FLAGS.VENDOR), [7] = npc("Stable", FLAGS.STABLEMASTER),
		[8] = npc("Battle", FLAGS.BATTLEMASTER), [9] = npc("Spirit Healer", FLAGS.SPIRIT_HEALER),
		[10] = npc("Mage", FLAGS.TRAINER + FLAGS.QUEST_GIVER, "Mage Trainer"),
		[11] = npc("Warrior", FLAGS.TRAINER, "Warrior Trainer"),
		[12] = npc("Alchemist", FLAGS.TRAINER, "Master Alchemy Trainer"),
		[13] = npc("Miner", FLAGS.TRAINER + FLAGS.QUEST_GIVER, "Mining Trainer"),
		[2485] = npc("Larimaine Purdue", 17, "Portal Trainer"),
		[543] = npc("Nalesette Wildbringer", 19, "Pet Trainer"),
		[11867] = npc("Woo Ping", 17, "Weapon Master", 50, 50, "A"),
		[4732] = npc("Randal Hunter", 17, "Horse Riding Instructor", 50, 50, "A"),
		[7953] = npc("Xar'Ti", 17, "Raptor Riding Trainer", 50, 50, "H"),
		[WOLF] = { name = "Young Wolf", spawns = at(52, 50) },
	}
	for id, row in pairs(extra or {}) do n[id] = row end
	return n
end

local function setUp(opts)
	opts = opts or {}
	W.quests = { { title = "Wolves", id = WOLVES } }
	questieDB({ [WOLVES] = 8 }, nil, { [WOLVES] = { objectives = { { { WOLF } } }, finishedBy = { {} } } }, {
		Npc = town(opts.npcs),
		Object = opts.objects or { [100] = { name = "Mailbox", spawns = at(49, 50) }, [101] = { name = "Meeting Stone", spawns = at(48, 50) },
			[102] = { name = "Briefkasten", spawns = at(47, 50) } },
		factionTemplate = opts.factionTemplate,
		Item = opts.items,
		petFood = opts.petFood,
		zones = { base = "return { [12] = 1429, [40] = 1432 }", over = "return {}" },
		npcFlags = opts.noFlags == nil and FLAGS or nil,
		contract = opts.contract,
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.restoreObjectives = C_QuestLog.GetQuestObjectives
	C_QuestLog.GetQuestObjectives = function(id)
		if id == WOLVES then return { { text = "Young Wolf slain: 3/10", type = "monster", finished = false } } end
		return {}
	end
	login(opts.db or {}, standardTeam("Haplo"))
	advance(1)
end

local function finish() C_QuestLog.GetQuestObjectives = W.restoreObjectives end

-- one frame: the timers due now, not the ones they set
local function frame()
	local due = W.timers
	W.timers = {}
	for _, t in ipairs(due) do t.fn() end
end

local function ids(kind)
	local out = {}
	for _, p in ipairs(HB.TownServices.Places(kind) or {}) do out[#out + 1] = p.id end
	table.sort(out)
	return table.concat(out, ",")
end

local function shown()
	local out = {}
	for _, p in ipairs(HB.Test.QuestPinsShown()) do out[#out + 1] = p.questPoint.look end
	table.sort(out)
	return table.concat(out, ",")
end

test("town services: each kind from QuestieDB's NPC flags, friendly ones only", function()
	setUp()
	eq(ids("innkeeper"), "1", "the Horde innkeeper is left out for an Alliance toon")
	eq(ids("flightMaster"), "3", "flight master")
	eq(ids("banker") .. "|" .. ids("auctioneer") .. "|" .. ids("repair"), "4|5|6", "banker, auctioneer, repairs")
	eq(ids("stableMaster") .. "|" .. ids("battlemaster") .. "|" .. ids("spiritHealer"), "7|8|9", "stable, battle, spirit healer")
	eq(ids("mailbox") .. "|" .. ids("meetingStone"), "100|101", "objects by their English name")
	local p = HB.TownServices.Places("innkeeper")[1]
	eq(p.map .. " " .. p.x .. " " .. p.name .. " " .. p.kind, "1429 0.51 Innkeeper Farley npc", "a place")
	finish()
end)

test("town services: a mailbox of the other faction is left out; neutral, unknown and friendly ones stay", function()
	setUp({
		objects = {
			[100] = { name = "Mailbox", spawns = at(49, 50), factionID = 29 },   -- Horde town: hostile to Alliance
			[103] = { name = "Mailbox", spawns = at(49, 51), factionID = 55 },   -- Alliance town: hostile to Horde
			[104] = { name = "Mailbox", spawns = at(49, 52), factionID = 0 },
			[105] = { name = "Mailbox", spawns = at(49, 53), factionID = 999 },  -- a template not in the table
			[106] = { name = "Mailbox", spawns = at(49, 54) },
			[107] = { name = "Mailbox", spawns = at(49, 55), factionID = 7 },    -- hostile to no one
		},
		factionTemplate = { [29] = 2, [55] = 4, [7] = 0 },
	})
	eq(ids("mailbox"), "103,104,105,106,107", "the Horde mailbox is gone for an Alliance toon")
	finish()
end)

test("town services: without QuestieDB's faction templates every mailbox stays", function()
	setUp({ objects = { [100] = { name = "Mailbox", spawns = at(49, 50), factionID = 29 } } })
	eq(ids("mailbox"), "100", "kept: not known")
	finish()
end)

test("town services: trainers of my class and of each profession by its title; another class's, portal and pet trainers are neither", function()
	setUp({ npcs = {
		[14] = npc("Ghak", FLAGS.TRAINER, "Artisan Alchemist"),
		[15] = npc("Slagg", FLAGS.TRAINER, "Superior Butcher"),
		[16] = npc("Brikk", FLAGS.TRAINER, "Special Weapon Crafter"),
		[17] = npc("Stew", FLAGS.VENDOR, "Cook"),   -- a vendor, no trainer
		[18] = npc("Doc", FLAGS.TRAINER, "Trauma Surgeon"),
	} })
	eq(ids("classTrainer"), "10", "the Mage trainer for a Mage")
	eq(ids("trainer:Alchemy"), "12,14", "Master Alchemy Trainer and Artisan Alchemist")
	eq(ids("trainer:Mining"), "13", "Mining Trainer")
	eq(ids("trainer:Cooking"), "15", "a butcher teaches cooking; a cook who only sells does not")
	eq(ids("trainer:Blacksmithing"), "16", "a weapon crafter teaches blacksmithing")
	eq(ids("trainer:First Aid"), "18", "a trauma surgeon teaches first aid")
	eq(table.concat(HB.TownServices.Professions(), ","), "Alchemy,Blacksmithing,Cooking,Enchanting,Engineering,First Aid,Fishing,Herbalism,Leatherworking,Mining,Skinning,Tailoring", "the professions")
	finish()
end)

test("town services: general goods vendors by their title; trade goods vendors and non-vendors are not", function()
	setUp({ npcs = {
		[20] = npc("Trak'gen", FLAGS.VENDOR, "General Goods Merchant"),
		[21] = npc("Brog", FLAGS.VENDOR, "General Supplies"),
		[22] = npc("Tharynn", FLAGS.VENDOR, "General Trade Goods Vendor"),
		[23] = npc("Idle", 0, "General Goods"),
		[24] = npc("Eastvale", FLAGS.VENDOR, "General & Trade Supplies"),
		[25] = npc("Menethil", FLAGS.VENDOR, "Engineering & General Goods Supplier"),
	} })
	eq(ids("generalGoods"), "20,21,24,25", "General Goods, General Supplies and the mixed ones")
	finish()
end)

test("town services: quartermasters by title or name, battleground supply officers, cloth ones without a shop; no hostile mob, none of the other faction", function()
	setUp({ npcs = {
		[30] = npc("Officer Areyn", FLAGS.VENDOR, "Accessories Quartermaster", 50, 50, "A"),
		[31] = npc("Argent Quartermaster Hasana", FLAGS.VENDOR, "The Argent Dawn", 50, 51, "AH"),
		[32] = npc("Samuel Hawke", FLAGS.VENDOR, "League of Arathor Supply Officer", 50, 52, "A"),
		[33] = npc("Clavicus Knavingham", 2, "Alliance Cloth Quartermaster", 50, 53, "A"),
		[34] = npc("Quartermaster Zigris", 0, "Bloodaxe Legion", 50, 54),
		[35] = npc("Raider Bork", FLAGS.VENDOR, "Mount Quartermaster", 50, 55, "H"),
		[36] = npc("Stormpike Quartermaster", 2, nil, 50, 56, "A"),
		[37] = npc("Brog", FLAGS.VENDOR, "General Supplies", 50, 57, "A"),
	} })
	eq(ids("quartermaster"), "30,31,32,33,36", "the friendly ones")
	eq(HB.db.questPinQuartermaster, false, "off by default")
	HB.SetOption("questPinQuartermaster", true)
	advance(1)
	assert(shown():find("quartermaster"), "a pin on the minimap")
	finish()
end)

test("town services: the settings: town services and each profession's trainers under their own headings", function()
	setUp()
	local _, townSection = HB.Test.FindSetting("questPinInnkeeper")
	eq(townSection.title, "Town services", "the town services' heading")
	local _, trainers = HB.Test.FindSetting("questPinTrainerAlchemy")
	eq(trainers.title, "Profession trainers", "the profession trainers' heading")
	eq(select(2, HB.Test.FindSetting("questPinGeneralGoods")).title, "Town services", "general goods with the town services")
	eq(HB.db.questPinTrainerAlchemy, false, "off by default")
	HB.SetOption("questPinTrainerMining", true)
	advance(1)
	local looks = {}
	for _, p in ipairs(HB.Test.QuestPinsShown()) do looks[p.questPoint.look] = true end
	eq(looks["trainer:Mining"] == true and looks["trainer:Alchemy"] == nil, true, "only the trainers switched on show")
	finish()
end)

test("town services: weapon masters, riding trainers (friendly ones) and, for a Mage, portal trainers", function()
	setUp()
	eq(ids("weaponMaster"), "11867", "the weapon master")
	eq(ids("ridingTrainer"), "4732", "the horse riding instructor; the Horde raptor trainer left out")
	eq(ids("portalTrainer"), "2485", "a Mage's portal trainer")
	finish()
end)

test("town services: a Warrior has no portal trainers", function()
	W.class = "WARRIOR"
	setUp()
	eq(ids("portalTrainer"), "", "none")
	eq(ids("weaponMaster") .. "|" .. ids("ridingTrainer"), "11867|4732", "weapon masters and riding trainers for every class")
	W.class = nil
	finish()
end)

test("town services: on a German client the kinds only a name tells are empty", function()
	W.locale = "deDE"
	setUp()
	eq(ids("mailbox") .. "|" .. ids("meetingStone") .. "|" .. ids("classTrainer") .. "|" .. ids("trainer:Alchemy")
		.. "|" .. ids("weaponMaster") .. "|" .. ids("portalTrainer") .. "|" .. ids("ridingTrainer") .. "|" .. ids("generalGoods") .. "|" .. ids("quartermaster"),
		"||||||||", "mailbox, meeting stone, trainers, general goods and quartermasters")
	eq(ids("innkeeper"), "1", "flag kinds still show")
	W.locale = nil
	finish()
end)

test("town services: a QuestieDB before contract 4 has no NPC kinds; objects still show", function()
	setUp({ contract = 3 })
	eq(ids("innkeeper") .. "|" .. ids("flightMaster"), "|", "no NPC flag kinds")
	eq(ids("mailbox"), "100", "mailboxes")
	finish()
end)

test("town services: the NPC walk takes a part a frame and tells who asked when it is done", function()
	local many = {}
	for id = 20000, 24499 do many[id] = { name = "Nobody" } end
	many[24400] = npc("Late Innkeeper", FLAGS.INNKEEPER)
	setUp({ npcs = many })
	-- login's pins asked; a fresh QuestieDB copy makes the walk start again on the next ask
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	local calls = 0
	local told = function() calls = calls + 1 end
	eq(HB.TownServices.Places("innkeeper", told), nil, "not known yet")
	eq(HB.TownServices.Places("innkeeper", told), nil, "asked twice")
	frame()
	eq(HB.TownServices.Places("innkeeper"), nil, "one part done, more to come")
	frame() frame()
	eq(calls, 1, "told once")
	eq(ids("innkeeper"), "1,24400", "all found")
	finish()
end)

test("town services: another QuestieDB in the middle of the walk drops the old one's NPCs", function()
	local many = {}
	for id = 20000, 24499 do many[id] = { name = "Nobody" } end
	setUp({ npcs = many })
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	HB.TownServices.Places("innkeeper")
	frame()
	local others = town(many)
	others[1] = nil
	others[30] = npc("New Innkeeper", FLAGS.INNKEEPER)
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = others, npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	for _ = 1, 6 do frame() end
	eq(ids("innkeeper"), "30", "only the new QuestieDB's innkeeper")
	finish()
end)

test("town services: a swap noticed by an ask between frames: the old walk's callback stops, one part a frame", function()
	local many = {}
	for id = 20000, 29999 do many[id] = { name = "Nobody" } end
	setUp({ npcs = many })
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	HB.TownServices.Places("innkeeper")
	frame()
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	local get, reads = LibQuestieDB.Npc.Get, 0
	LibQuestieDB.Npc.Get = function(id, key)
		if key == "npcFlags" then reads = reads + 1 end
		return get(id, key)
	end
	eq(HB.TownServices.Places("innkeeper"), nil, "the ask sees the new QuestieDB and walks it")
	frame()
	eq(reads, 2000, "one part in the frame, though the old walk's callback ran too")
	finish()
end)

test("town services: whoever waits is told when the new QuestieDB has no NPC flags", function()
	local many = {}
	for id = 20000, 24499 do many[id] = { name = "Nobody" } end
	setUp({ npcs = many })
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), npcFlags = FLAGS,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	local calls = 0
	HB.TownServices.Places("innkeeper", function() calls = calls + 1 end)
	frame()
	questieDB({ [WOLVES] = 8 }, nil, nil, { Npc = town(many), contract = 3,
		zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	frame()
	eq(calls, 1, "told")
	eq(ids("innkeeper"), "", "none")
	finish()
end)

-- the goods vendors: Vendor (11000) and Hawker (11001) for an Alliance toon of level 10;
-- Grunt (11002) sells to the Horde; Crate (11003) has no VENDOR flag
local function market(extra)
	local n = {
		[11000] = npc("Vendor", FLAGS.VENDOR, nil, 50, 52, "A"),
		[11001] = npc("Hawker", FLAGS.VENDOR, nil, 50, 53, "AH"),
		[11002] = npc("Grunt", FLAGS.VENDOR, nil, 50, 54, "H"),
		[11003] = npc("Crate", 0, nil, 50, 55, "A"),
		[11004] = npc("Gerald Crawley", FLAGS.VENDOR, "Poison Supplier", 50, 56, "A"),
		[11005] = npc("Quartermaster", FLAGS.VENDOR, "Trade Supplies", 50, 57, "A"),
	}
	for id, row in pairs(extra or {}) do n[id] = row end
	return n
end
local function sold(class, sub, level, ...) return { vendors = { ... }, class = class, subClass = sub, requiredLevel = level } end
local ITEMS = {
	[4496] = sold(1, 0, 0, 11000, 11002, 11003),     -- a bag
	[5140] = sold(5, 0, 0, 11001),                    -- a reagent
	[2320] = sold(7, 0, 0, 11000),                    -- trade goods
	[118] = sold(0, 3, 1, 11001),                     -- a potion
	[2512] = sold(6, 2, 1, 11000),                    -- arrows for level 1
	[11284] = sold(6, 3, 40, 11001),                  -- slugs for level 40: too high
	[117] = sold(0, 0, 1, 11000),                     -- jerky
	[159] = sold(0, 0, 1, 11001),                     -- water
	[4605] = sold(0, 0, 5, 11005),                    -- mushrooms, still loading
	[2681] = sold(7, 0, 0, 11005),                    -- raw meat for pets
}


local function walkAll()
	for _ = 1, 5 do frame() end
end

test("vendors: bags, reagents, trade goods and potions by what QuestieDB says they sell; vendors friendly to me only", function()
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("bags")
	walkAll()
	eq(ids("bags"), "11000", "the Horde grunt and a crate with no VENDOR flag are left out")
	eq(ids("reagents"), "11001", "reagents")
	eq(ids("tradeGoods"), "11000,11005", "trade goods")
	eq(ids("potions"), "11001", "potions")
	finish()
end)

test("vendors: ammo, food and drink for what my level can use; food and drink told apart by the game's item spell", function()
	W.itemSpell = { [117] = "Food", [159] = "Drink" }
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("ammo")
	walkAll()
	eq(ids("ammo"), "11000", "arrows for level 1 at level 10; level 40 slugs are not")
	eq(ids("food"), "11000", "jerky")
	eq(ids("drink"), "11001", "water")
	W.levels = { player = 31 }
	eq(ids("food"), "", "more than 20 levels over the food: left out")
	W.levels, W.itemSpell = nil, nil
	finish()
end)

test("vendors: food still loading fills in when the game answers, and whoever asked is told", function()
	W.itemSpell = { [117] = "Food", [159] = "Drink" }
	W.itemRequests = {}
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("food")
	walkAll()
	local told = 0
	eq(ids("food"), "11000", "the mushrooms are not known yet")
	HB.TownServices.Places("food", function() told = told + 1 end)
	local asked = false
	for _, id in ipairs(W.itemRequests) do asked = asked or id == 4605 end
	eq(asked, true, "the game was asked for the mushrooms")
	W.itemSpell[4605] = "Food"
	fire("ITEM_DATA_LOAD_RESULT", 4605, true)
	eq(told, 1, "told once")
	eq(ids("food"), "11000,11005", "the mushroom seller added")
	W.itemSpell = nil
	finish()
end)

test("vendors: an item the game answered without a spell is neither food nor drink, and is not asked again", function()
	W.itemSpell = { [117] = "Food", [159] = "Drink" }
	W.itemRequests = {}
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("food")
	walkAll()
	ids("food")
	fire("ITEM_DATA_LOAD_RESULT", 4605, true)
	eq(ids("food") .. "|" .. ids("drink"), "11000|11001", "the mushrooms count as neither")
	local n = 0
	for _, id in ipairs(W.itemRequests) do if id == 4605 then n = n + 1 end end
	eq(n, 1, "asked once")
	W.itemSpell = nil
	finish()
end)

test("vendors: poison vendors by their title on an English client, none on a German one", function()
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("poisons")
	walkAll()
	eq(ids("poisons"), "11004", "the poison supplier")
	finish()
	W.locale = "deDE"
	setUp({ npcs = market(), items = ITEMS })
	HB.TownServices.Places("poisons")
	walkAll()
	eq(ids("poisons"), "", "a German client: none")
	W.locale = nil
	finish()
end)

test("vendors: pet food for what my pet eats, none without a pet", function()
	local petFood = { itemIdsByFoodType = { [1] = { 117, 2681 }, [2] = { 159 } }, foodTypesByName = { Meat = 1, Fish = 2 } }
	setUp({ npcs = market(), items = ITEMS, petFood = petFood })
	HB.TownServices.Places("petFood")
	walkAll()
	eq(ids("petFood"), "", "no pet")
	W.petFood = { "Meat" }
	eq(ids("petFood"), "11000,11005", "jerky and raw meat for a meat eater")
	W.petFood = { "Fish" }
	eq(ids("petFood"), "11001", "another pet")
	W.petFood = nil
	finish()
end)

test("vendors: without a usable QuestieDB every vendor kind has no places and nothing breaks", function()
	setUp({ npcs = market(), items = ITEMS })
	LibQuestieDB = nil
	HB.TownServices.Places("bags")
	walkAll()
	eq(ids("bags") .. "|" .. ids("food") .. "|" .. ids("petFood"), "||", "none")
	finish()
end)

test("vendor pins: each kind on its own switch, off by default, with its own picture", function()
	W.itemSpell = { [117] = "Food", [159] = "Drink" }
	setUp({ npcs = market(), items = ITEMS, db = { questPinInnkeeper = false, questPinFlightMaster = false,
		questPinMailbox = false, questPinMeetingStone = false } })
	walkAll()
	advance(1)
	eq(shown(), "slay", "no vendor pins by default")
	HB.SetOption("questPinBags", true)
	HB.SetOption("questPinDrink", true)
	walkAll()
	advance(1)
	eq(shown(), "bags,drink,slay", "bags and drink on")
	W.itemSpell = nil
	finish()
end)

test("town pins: the four Questie shows by default, the rest each on its own switch", function()
	setUp()
	advance(1)
	eq(shown(), "flightMaster,innkeeper,mailbox,meetingStone,slay", "innkeeper, flight master, mailbox, meeting stone and the wolf")
	HB.SetOption("questPinBanker", true)
	HB.SetOption("questPinMailbox", false)
	advance(1)
	eq(shown(), "banker,flightMaster,innkeeper,meetingStone,slay", "banker on, mailbox off")
	HB.SetOption("questPinMinimapTownScale", 0.5)
	advance(1)
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		eq(p.width, p.questPoint.kind == "town" and 6 or 12, "the minimap town scale on town pins only: " .. p.questPoint.look)
	end
	HB.SetOption("questPinWeaponMaster", true)
	HB.SetOption("questPinPortalTrainer", true)
	HB.SetOption("questPinRidingTrainer", true)
	advance(1)
	eq(shown(), "banker,flightMaster,innkeeper,meetingStone,portalTrainer,ridingTrainer,slay,weaponMaster",
		"weapon master, portal and riding trainers each on their switch")
	finish()
end)

test("town pins: a crowded minimap keeps the quest pins first", function()
	local boxes = {}
	for i = 1, 105 do boxes[1000 + i] = npc("Inn " .. i, FLAGS.INNKEEPER, nil, 50 + i * 0.001, 50) end
	setUp({ npcs = boxes })
	advance(1)
	local looks = shown()
	eq(#HB.Test.QuestPinsShown(), 100, "100 pins")
	eq(looks:find("slay", 1, true) ~= nil, true, "the wolf, farther than every innkeeper, is still shown")
	finish()
end)

test("town pins: quest pins floating on the edge never push out a town pin beside the player", function()
	local spawns = {}
	for _, y in ipairs({ 10, 14, 90 }) do
		for x = 0, 100, 2 do spawns[#spawns + 1] = { x, y } end   -- 153 places 800 yards and more off
	end
	setUp({ npcs = { [WOLF] = { name = "Young Wolf", spawns = { [12] = spawns } } },
		db = { questPinFadeFar = false, questPinEdge = true } })
	advance(1)
	local inn, wolves = false, 0
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		if p.questPoint.title == "Innkeeper Farley" then inn = true end
		if p.questPoint.look == "slay" then wolves = wolves + 1 end
	end
	eq(#HB.Test.QuestPinsShown(), 100, "the cap")
	eq(inn, true, "the innkeeper 30 yards off is shown")
	eq(wolves > 90, true, "the wolves on the edge fill the rest")
	finish()
end)

test("town pins: services standing together share one tooltip", function()
	setUp({ npcs = { [40] = npc("Gryph", FLAGS.FLIGHT_MASTER, nil, 51, 50.1) } })
	advance(1)
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		if p.questPoint.title == "Innkeeper Farley" then
			p:GetScript("OnEnter")(p)
			eq(GameTooltip.text .. ";" .. table.concat(GameTooltip.lines, ";"), "Innkeeper Farley;  Innkeeper;Gryph;  Flight master",
				"the innkeeper and the flight master beside him")
		end
	end
	finish()
end)

test("town pins: the tooltip names the NPC and its service", function()
	setUp()
	advance(1)
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		if p.questPoint.look == "innkeeper" then
			GameTooltip.lines = {}
			p:GetScript("OnEnter")(p)
			eq(GameTooltip.text, "Innkeeper Farley", "the name")
			eq(GameTooltip.lines[1], "  Innkeeper", "the service")
		end
	end
	finish()
end)

test("town pins: between redraws a minimap pin moves with the player every frame", function()
	setUp({ db = { questPinFadeFar = false, questPinEdge = false } })
	local u = HB.Test.QuestPinsUpdater()
	u.scripts.OnUpdate(u, 1)
	local function farley()
		for _, p in ipairs(HB.Test.QuestPinsShown()) do
			if p.questPoint.title == "Innkeeper Farley" then return p end
		end
	end
	local inn = farley()
	eq(tostring(inn.icon.snap) .. ":" .. tostring(inn.icon.snapBias), "false:0", "drawn off the pixel grid, so it does not step a pixel at a time")
	local x0 = inn.point[4]
	W.map.x = 0.505   -- 15 yards east: the inn is 15 yards nearer
	u.scripts.OnUpdate(u, 0.01)
	near(inn.point[4], x0 / 2, "moved half way in one frame, before the next redraw")
	GameTooltip:SetOwner(inn, "ANCHOR_RIGHT")
	GameTooltip:Show()
	W.map.x = 0.4     -- the inn 330 yards east, past the minimap's edge
	u.scripts.OnUpdate(u, 0.01)
	eq(inn:IsShown(), false, "off the map with no edge pins: hidden until the next redraw")
	eq(GameTooltip:IsShown(), false, "its tooltip with it")
	finish()
end)

test("town pins: with edge pins on, one leaving the minimap between redraws sits on its edge", function()
	setUp({ db = { questPinFadeFar = false, questPinEdge = true } })
	local u = HB.Test.QuestPinsUpdater()
	u.scripts.OnUpdate(u, 1)
	local inn
	for _, p in ipairs(HB.Test.QuestPinsShown()) do
		if p.questPoint.title == "Innkeeper Farley" then inn = p end
	end
	W.map.x = 0.4
	u.scripts.OnUpdate(u, 0.01)
	eq(inn:IsShown(), true, "still shown")
	near(inn.point[4], Minimap:GetWidth() / 2 - 6 * math.sqrt(2), "on the east edge, wholly inside the round minimap")
	finish()
end)

test("town pins: another map's near the border show on the minimap, past 500 yards not, whichever way it turns", function()
	-- 1432 lies east of 1429 (the player's map, 3000 by 2000 yards) on the same continent
	W.worldOf = { [1432] = { 0, 0, -3000, 0, -3000, -2000, 0 } }
	local function inn(name, x, y)
		return { name = name, npcFlags = FLAGS.INNKEEPER, spawns = { [40] = { { x, y } } }, friendlyToFaction = "A" }
	end
	-- near: 180 yards east; far: 330 east and 200 south, 530 together (386 straight)
	setUp({ npcs = { [60] = inn("Near Inn", 5, 50), [61] = inn("Far Inn", 10, 60) }, db = { questPinFadeFar = false } })
	W.map = { id = 1429, x = 0.99, y = 0.5, w = 3000, h = 2000 }
	-- a redraw as the minimap's own timer makes it
	local function inns()
		local u = HB.Test.QuestPinsUpdater()
		u.scripts.OnUpdate(u, 1)
		local out = {}
		for _, p in ipairs(HB.Test.QuestPinsShown()) do
			if p.questPoint.look == "innkeeper" then out[#out + 1] = p.questPoint.title end
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	advance(1)
	eq(inns(), "Innkeeper Farley,Near Inn", "the inn across the border; the far one is out of reach (the own map's keeps today's rule)")
	W.rotate, W.facing = true, 0
	advance(1)
	local north = inns()
	W.facing = math.pi / 4
	advance(1)
	eq(inns(), north, "turning the minimap keeps the same pins")
	eq(north, "Innkeeper Farley,Near Inn", "and the same as fixed")
	W.worldOf, W.rotate, W.facing = nil, nil, nil
	finish()
end)

test("a walk under way stops when the quest facts' source changes, and the new source is walked", function()
	setUp()
	ownFacts({ quests = {}, npcs = {}, objects = {}, items = {} })
	eq(#HB.TownServices.Places("repair"), 1, "the smith, from QuestieDB")
	HB.SetOption("questFacts", "haplobox")
	eq(HB.TownServices.Places("repair"), nil, "own facts walked")
	advance(1)
	eq(#HB.TownServices.Places("repair"), 0, "own facts record no repair")
	HB.SetOption("questFacts", "questie")
	eq(HB.TownServices.Places("repair"), nil, "QuestieDB walked again")
	HB.SetOption("questFacts", "haplobox")
	advance(1)
	eq(#HB.TownServices.Places("repair"), 0, "the dropped walk left nothing behind")
	HB.SetOption("questFacts", "questie")
	advance(1)
	eq(#HB.TownServices.Places("repair"), 1, "the smith again")
end)

test("own facts: town services from the recorded services, sellers from recorded sales, food by the game's level once loaded", function()
	setUp()
	ownFacts({
		quests = {},
		npcs = {
			[1] = { name = "Innkeeper", services = { "Binder", "Gossip" }, points = { { 1429, 0.51, 0.5 } } },
			[2] = { name = "Smith", services = { "Merchant" }, points = { { 1429, 0.52, 0.5 } } },
			[3] = { name = "Baker", points = { { 1429, 0.53, 0.5 } } },   -- sales recorded, no interactions
		},
		objects = { [100] = { name = "Mailbox", points = { { 1429, 0.49, 0.5 } } } },
		items = { [4540] = { vendors = { 3 } }, [9999] = { vendors = { 2 } } },
	})
	W.itemClass = { [4540] = { 0, 0 } }   -- food or drink
	HB.SetOption("questFacts", "haplobox")
	advance(1)
	eq(ids("innkeeper"), "1", "the recorded innkeeper")
	eq(ids("repair"), "", "repair is never recorded")
	eq(ids("mailbox"), "100", "an object by its name")
	W.itemSpell = { [4540] = "Food" }
	eq(HB.TownServices.Places("food"), nil, "the bread's level is loading")
	W.itemInfo = { [4540] = { "Tough Hunk of Bread", 1, 1, 8 } }
	fire("ITEM_DATA_LOAD_RESULT", 4540, true)
	advance(1)
	eq(ids("food"), "3", "a seller without recorded interactions still sells it")
end)

test("own facts: an item the game is still loading is sorted once it loads; a refused load stays unknown", function()
	setUp()
	ownFacts({
		quests = {},
		npcs = { [1] = { name = "Trader", points = { { 1429, 0.51, 0.5 } } }, [2] = { name = "Peddler", points = { { 1429, 0.52, 0.5 } } } },
		objects = {}, items = { [123] = { vendors = { 1 } }, [124] = { vendors = { 2 } } },
	})
	W.itemClass, W.itemRequests = {}, {}
	HB.SetOption("questFacts", "haplobox")
	HB.TownServices.Places("bags")
	advance(1)
	local told = 0
	eq(#HB.TownServices.Places("bags", function() told = told + 1 end), 0, "not known yet")
	W.itemClass = { [123] = { 1, 0 } }   -- a bag
	fire("ITEM_DATA_LOAD_RESULT", 123, true)
	eq(told, 1, "whoever asked is told")
	eq(ids("bags"), "1", "the trader sells a bag")
	fire("ITEM_DATA_LOAD_RESULT", 124, false)
	eq(ids("bags"), "1", "a refused item stays unknown")
	local asked = 0
	for _, id in ipairs(W.itemRequests) do if id == 124 then asked = asked + 1 end end
	eq(asked, 1, "and is not asked for again")
end)

test("own facts: an item load answered after a switch of source changes nothing", function()
	setUp()
	ownFacts({ quests = {}, npcs = { [1] = { name = "Trader", points = { { 1429, 0.51, 0.5 } } } }, objects = {},
		items = { [123] = { vendors = { 1 } } } })
	W.itemClass = {}
	HB.SetOption("questFacts", "haplobox")
	HB.TownServices.Places("bags")
	advance(1)
	HB.SetOption("questFacts", "questie")
	W.itemClass = { [123] = { 1, 0 } }
	fire("ITEM_DATA_LOAD_RESULT", 123, true)
	advance(1)
	eq(#HB.TownServices.Places("repair"), 1, "QuestieDB's smith; nothing of the old source")
end)

test("own facts: an item answered while the walk over the items is still under way is sorted too", function()
	setUp()
	local items = { [123] = { vendors = { 1 } }, [124] = { vendors = { 1 } } }
	for id = 1000, 3100 do items[id] = {} end   -- more than one frame's share
	ownFacts({ quests = {}, npcs = { [1] = { name = "Trader", points = { { 1429, 0.51, 0.5 } } } }, objects = {}, items = items })
	W.itemClass = {}
	HB.SetOption("questFacts", "haplobox")
	eq(HB.TownServices.Places("bags"), nil, "the walk starts")
	frame()
	assert(HB.ItemLoading(123) and HB.ItemLoading(124), "both asked for while the walk goes on")
	W.itemClass = { [123] = { 1, 0 } }
	fire("ITEM_DATA_LOAD_RESULT", 123, true)
	fire("ITEM_DATA_LOAD_RESULT", 124, false)
	advance(1)
	eq(ids("bags"), "1", "the bag, sorted while the walk went on; the refused item left unknown")
end)

test("own facts: a service this account recorded counts once the facts take it", function()
	setUp()
	ownFacts({ quests = {}, npcs = { [2] = { name = "Smith", points = { { 1429, 0.52, 0.5 } } } }, objects = {}, items = {} })
	HB.SetOption("questFacts", "haplobox")
	advance(1)
	eq(ids("innkeeper"), "", "none stated")
	local day = math.floor(time() / 86400) * 256 + 1
	HaploBoxDB.guideRecords = { v = 1, builds = { "1.60.1.71542" }, quests = {}, objects = {}, cells = {},
		npcs = { [2] = { services = { INNKEEPER = day } }, [7] = { pts = { "1429 0.510 0.500 1 " .. day }, services = { INNKEEPER = day } } } }
	HB.QuestFacts.Changed()
	advance(1)
	eq(ids("innkeeper"), "2,7", "the recorded innkeepers, one met only by this account")
end)
