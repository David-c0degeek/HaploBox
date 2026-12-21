-- The guide recorder: what the toons see, kept per account as evidence for the facts build.

local NPC, OBJECT = "Creature-0-1-2-3-9001-0000AA", "GameObject-0-1-2-3-177-0000BB"

-- the recorder on, the player at 40, 60 on map 1429; questnpc and npc give the GUIDs set in guids
local guids
local function setup(quests)
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	W.quests = quests
	guids = {}
	login({ modules = { guiderecorder = true } }, standardTeam("Haplo"))
	local plain = UnitGUID
	UnitGUID = function(u) if guids[u] ~= nil then return guids[u] end return plain(u) end
	advance(1)
	return HB.Test.GuideRecords()
end

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

test("recorder: a quest offered at an NPC or an object, the place met and who saw it", function()
	local r = setup()
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_DETAIL")
	local q = r.quests[42]
	assert(q.starts.npcs[9001], "the NPC offers it")
	local npc = r.npcs[9001]
	eq(npc.pts[1][1], 1429, "met on its map")
	near(npc.pts[1][2], 0.4, "x")
	near(npc.pts[1][3], 0.6, "y")
	assert(npc.services.QUEST_GIVER, "a quest giver")
	local seen = q.seen["offered:1:" .. tostring(select(3, UnitClass("player")))]
	eq(seen.race, 1, "the race ID only")
	eq(seen.faction, "Alliance", "the faction")
	eq(seen.level, 10, "the level")
	guids.questnpc, W.questID = OBJECT, 43
	fire("QUEST_DETAIL")
	assert(r.quests[43].starts.objects[177], "the object offers it")
	eq(r.objects[177].services, nil, "an object has no services")
	W.map.x = 0.405   -- met again, a few yards off: the same place, walked to
	fire("QUEST_DETAIL")
	eq(#r.objects[177].pts, 1, "one place")
	eq(r.objects[177].pts[1][4], 2, "seen twice")
	assert(not tostring(r.objects[177].pts[1][2]):find("Haplo"), "no names")
end)

test("recorder: a shared quest, a player, a secret or no GUID give no giver", function()
	local r = setup()
	W.questID = 42
	guids.questnpc, W.questFromNpc = "Player-0-1", false
	fire("QUEST_DETAIL")
	eq(r.quests[42].starts, nil, "a share names no giver")
	assert(r.quests[42].seen["shared:1:" .. tostring(select(3, UnitClass("player")))], "kept as a share")
	W.questFromNpc, W.questID = true, 44
	guids.questnpc = NPC
	W.secrets = { [NPC] = true }
	fire("QUEST_DETAIL")
	eq(r.quests[44], nil, "a secret GUID: nothing")
	W.secrets = nil
	guids.questnpc = false
	fire("QUEST_DETAIL")
	eq(r.quests[44], nil, "no GUID: nothing")
	eq(count(r.npcs), 0, "no NPC")
end)

test("recorder: a turn-in counts only when the game says the quest was taken there", function()
	local r = setup()
	guids.questnpc, W.questFromNpc, W.questID = NPC, true, 42
	fire("QUEST_COMPLETE")
	eq(r.quests[42], nil, "a reward window alone is no turn-in")
	fire("QUEST_TURNED_IN", 43, 0, 0)
	eq(r.quests[42], nil, "another quest taken")
	fire("QUEST_COMPLETE")
	fire("QUEST_TURNED_IN", 42, 0, 0)
	assert(r.quests[42].ends.npcs[9001], "taken at the NPC")
	assert(r.quests[42].seen["turnedin:1:" .. tostring(select(3, UnitClass("player")))], "who took it")
	fire("QUEST_TURNED_IN", 42, 0, 0)
	eq(count(r.quests[42].ends.npcs), 1, "once")
end)

test("recorder: an objective's place only when its count rises on the same objective", function()
	local r = setup({ { title = "Wolves", id = 7, objs = { { 1, 5 }, { 0, 2 } } } })
	eq(r.quests[7], nil, "the first read is the baseline")
	W.quests[1].objs[1][1] = 2
	fire("QUEST_LOG_UPDATE")
	fire("QUEST_LOG_UPDATE")
	advance(1)
	local goal = r.quests[7].places[1]
	eq(goal.type, "monster", "its type")
	eq(goal.need, 5, "its amount")
	eq(#goal.pts, 1, "one place")
	eq(r.quests[7].places[2], nil, "the other did not rise")
	W.quests[1].objs[1] = { 3, 6 }   -- another amount: another objective, a new baseline
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 1, "not counted")
	W.quests[1].objs[1] = { 1, 6 }   -- fewer: no place
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 1, "not counted")
	local quest = table.remove(W.quests, 1)   -- abandoned, then taken again further on
	fire("QUEST_REMOVED", 7)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	quest.objs[1] = { 4, 6 }
	W.quests[1] = quest
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 1, "taken again: a baseline")
	W.secrets = { [5] = true }
	quest.objs[1] = { 5, 6 }
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 1, "a secret count: skipped")
	W.secrets = nil
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 1, "read again after a secret: a baseline")
	quest.objs[1] = { 5, 7 }
	fire("QUEST_LOG_UPDATE")
	advance(1)
	quest.objs[1] = { 6, 7 }
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(r.quests[7].places[1].pts[1][4], 2, "a rise counts")
	W.map = nil   -- no position (an instance)
	quest.objs[1] = { 7, 7 }
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(goal.pts[1][4], 2, "no place without a position")
	eq(goal.need, 7, "the newest amount")
end)

test("recorder: an NPC's window says its service", function()
	local r = setup()
	guids.npc = NPC
	for event, service in pairs({ MERCHANT_SHOW = "VENDOR", TAXIMAP_OPENED = "FLIGHT_MASTER", TRAINER_SHOW = "TRAINER",
		BANKFRAME_OPENED = "BANKER", PET_STABLE_SHOW = "STABLEMASTER", CONFIRM_BINDER = "INNKEEPER" }) do
		fire(event)
		assert(r.npcs[9001].services[service], service)
	end
	guids.npc = OBJECT
	fire("GOSSIP_SHOW")
	eq(#r.objects[177].pts, 1, "an object's place")
	guids.npc = "Player-0-1"
	fire("MERCHANT_SHOW")
	eq(count(r.npcs), 1, "a player is no NPC")
end)

test("recorder: off by default, nothing kept", function()
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	login({}, standardTeam("Haplo"))
	W.questFromNpc, W.questID = true, 42
	fire("QUEST_DETAIL")
	eq(HaploBoxDB.guideRecords, nil, "nothing")
end)
