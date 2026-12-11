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

test("town services: trainers of my class and of professions; another class's, portal and pet trainers are neither", function()
	setUp()
	eq(ids("classTrainer"), "10", "the Mage trainer for a Mage")
	eq(ids("professionTrainer"), "12,13", "Master Alchemy and Mining trainers; Warrior, Portal and Pet trainers are not")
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
	eq(ids("mailbox") .. "|" .. ids("meetingStone") .. "|" .. ids("classTrainer") .. "|" .. ids("professionTrainer")
		.. "|" .. ids("weaponMaster") .. "|" .. ids("portalTrainer") .. "|" .. ids("ridingTrainer"),
		"||||||", "mailbox, meeting stone and trainers")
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
	for i = 1, 45 do boxes[1000 + i] = npc("Inn " .. i, FLAGS.INNKEEPER, nil, 50 + i * 0.01, 50) end
	setUp({ npcs = boxes })
	advance(1)
	local looks = shown()
	eq(#HB.Test.QuestPinsShown(), 40, "40 pins")
	eq(looks:find("slay", 1, true) ~= nil, true, "the wolf, farther than every innkeeper, is still shown")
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
	near(inn.point[4], Minimap:GetWidth() / 2, "on the east edge")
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
