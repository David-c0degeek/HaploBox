-- HaploBox's own quest facts (setting questFacts): what they state, and what is left to the player.

local QUEST, BARRED, ESCORT, GIVER = 600, 601, 602, 9100

-- the tables GuideFacts.lua would build, small: QUEST anyone may see, BARRED for race 2
-- only, ESCORT a quest that starts for the group
local function facts(quests)
	ownFacts({
		quests = quests or {
			[QUEST] = { level = 12, minLevel = 10, starts = { npcs = { GIVER } }, ends = { npcs = { GIVER } }, flags = 0 },
			[BARRED] = { level = 12, minLevel = 10, races = { 2 }, starts = { npcs = { GIVER } } },
			[ESCORT] = { level = 12, minLevel = 10, flags = 2, starts = { npcs = { GIVER } } },
		},
		npcs = { [GIVER] = { name = "Recorded Giver", points = { { 1429, 0.5, 0.5 } } } },
		objects = {}, items = {},
	})
end

local function native(db, team)
	facts()
	db = db or {}
	db.questFacts = "haplobox"
	login(db, team or standardTeam("Haplo"))
end

local function listed()
	local out = {}
	for _, g in ipairs(HB.QuestTargets.Givers("all")) do out[#out + 1] = g.questID .. (g.uncertain and "?" or "") end
	table.sort(out)
	return table.concat(out, ",")
end

test("own facts: givers are listed with their doubt, a race the quest leaves out hides it", function()
	native()
	eq(listed(), "600?,602?", "both listed as not sure; 601 is for another race")
	eq(HB.QuestTargets.Eligible(QUEST), nil, "class limits unknown")
	eq(HB.QuestTargets.Eligible(BARRED), false, "race left out")
	eq(HB.QuestTargets.CannotTake(QUEST), nil, "not known")
	eq(HB.QuestTargets.CannotTake(BARRED), true, "race left out")
end)

test("own facts: no QuestieDB needed, and the source is its own cache key", function()
	native()
	eq(rawget(_G, "LibQuestieDB"), nil, "no QuestieDB")
	eq(HB.QuestDB.Status(), "ok", "own tables read")
	local key = HB.QuestDB.SourceKey()
	assert(type(key) == "table", "the tables are the key")
	HB.SetOption("questFacts", "questie")
	assert(HB.QuestDB.SourceKey() ~= key, "QuestieDB is another key")
	eq(HB.QuestTargets.Givers("all")[1], nil, "no QuestieDB: no givers")
	HB.SetOption("questFacts", "haplobox")
	eq(HB.QuestDB.SourceKey(), key, "back: the same tables, though their builder was released")
	eq(listed(), "600?,602?", "givers again")
end)

test("own facts: group flags are read only when whole; zero, absent or broken flags say nothing", function()
	facts({
		[1] = { flags = 2 }, [2] = { flags = 1 }, [3] = { flags = 0 }, [4] = {}, [5] = { flags = 2.5 },
		[6] = { flags = "2" }, [7] = { flags = 64 },
	})
	login({ questFacts = "haplobox" }, standardTeam("Haplo"))
	local Q = HB.QuestDB
	eq(Q.StartsForGroup(1), true, "party accept")
	eq(Q.StartsForGroup(2), true, "stay alive")
	for _, id in ipairs({ 3, 4, 5, 6, 7 }) do eq(Q.StartsForGroup(id), nil, "quest " .. id .. ": not known") end
	eq(Q.IsRaid(7), true, "raid")
	eq(Q.IsRaid(5), nil, "broken flags")
end)

test("own facts: an NPC's quest is left to the player, with why", function()
	native()
	W.questnpc, W.questFromNpc = "Marshal Dughan", true
	W.questID, W.printed, W.questAccepted = QUEST, {}, 0
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "not taken")
	assert(table.concat(W.printed, "\n"):find("quest facts do not say", 1, true), "told why")
	W.questID = nil
end)

test("own facts: a leader's shared quest is left to the player", function()
	W.me = "Elya"
	party("Haplo")
	native(nil, standardTeam("Haplo"))
	W.questnpc, W.questID, W.printed, W.questAccepted = "Haplo", QUEST, {}, 0
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "not taken")
	assert(table.concat(W.printed, "\n"):find("quest facts do not say", 1, true), "told why")
	W.questID = nil
end)

test("own facts: the leader's escort asks no one", function()
	W.me = "Haplo"
	party("Elya", "Nyra")
	native({ escortYes = true, autoShareQuests = "off" })
	eq(HB.QuestDB.StartsForGroup(ESCORT), true, "an escort by its flags")
	fire("QUEST_ACCEPTED", ESCORT)
	eq(#sentMatching("^C|"), 0, "no escort ask")
end)

test("own facts: a follower does not confirm the leader's escort prompt", function()
	W.me = "Elya"
	party("Haplo")
	native({ escortYes = true })
	fire("QUEST_ACCEPT_CONFIRM", "Haplo", "Escort", ESCORT)
	W.popup = "QUEST_ACCEPT"
	addon("Haplo", "C|" .. ESCORT .. "|" .. GetServerTime())
	advance(1)
	eq(W.confirms or 0, 0, "no Yes: the prompt stays for the player")
	HB.SetOption("questFacts", "questie")
	addon("Haplo", "C|" .. ESCORT .. "|" .. GetServerTime())
	eq(W.confirms, 1, "with QuestieDB's rules the same ask says Yes")
end)

test("own facts: the choice survives a reload; /hb questfacts takes only known sources", function()
	native()
	reloadUI(1)
	eq(HB.db.questFacts, "haplobox", "kept")
	assert(HB.QuestDB.Native(), "still own facts")
	W.printed = {}
	SlashCmdList.HAPLOBOX("questfacts wrong")
	local said = table.concat(W.printed, "\n")
	assert(said:find("questie, haplobox or parity", 1, true), "told the choices")
	eq(HB.db.questFacts, "haplobox", "unchanged")
	SlashCmdList.HAPLOBOX("questfacts questie")
	eq(HB.db.questFacts, "questie", "switched")
	assert(not HB.QuestDB.Native(), "QuestieDB again")
end)

test("own facts: greeting and gossip quests are not opened, and an item's offer is not taken", function()
	native()
	W.greeting = { QUEST, ESCORT }
	fire("QUEST_GREETING")
	eq(#(W.greetPicks or {}), 0, "greeting: none opened")
	local picked = {}
	C_GossipInfo = {
		GetAvailableQuests = function() return { { questID = QUEST }, { questID = ESCORT } } end,
		SelectAvailableQuest = function(id) picked[#picked + 1] = id end,
	}
	fire("GOSSIP_SHOW")
	eq(#picked, 0, "gossip: none opened")
	W.questnpc, W.questFromNpc, W.questID, W.questAccepted = "Supply Crate", true, QUEST, 0
	fire("QUEST_DETAIL", 5000)   -- started by an item
	eq(W.questAccepted, 0, "an item's offer: not taken")
	W.questID = nil
	questieDB({ [QUEST] = 8 })
	HB.SetOption("questFacts", "questie")
	W.greeting = { QUEST }
	fire("QUEST_GREETING")
	eq(#(W.greetPicks or {}), 1, "with QuestieDB's rules the same quest is opened")
end)

test("own facts: objectives as stated; places only on the objective the build matched to the game's row", function()
	ownFacts({
		quests = { [700] = { level = 10, minLevel = 8, ends = { npcs = { GIVER } }, startItem = 5000,
			objectives = { { type = "item", objectId = 50, amount = 5, storageIndex = 2, index = 1 },
				{ type = "monster", objectId = 60, amount = 8, storageIndex = 0 },
				{ type = "criteriaTree", objectId = 70 } },
			places = { [1] = { { 1429, 0.4, 0.4 } } } } },
		npcs = { [GIVER] = { name = "Recorded Giver", points = { { 1429, 0.5, 0.5 } } } }, objects = {}, items = {},
	})
	W.quests = { { title = "Seven Hundred", id = 700 } }
	login({ questFacts = "haplobox" }, standardTeam("Haplo"))
	local o = HB.QuestDB.Objectives(700)
	eq(#o, 3, "three objectives")
	eq(o[1].kind, "item", "an item")
	eq(o[1].index, 1, "its row: the build matched it, not its storage index")
	eq(o[1].spawns and #o[1].spawns, 1, "where players' counts went up")
	eq(o[2].kind, "creature", "a creature")
	eq(o[2].index, nil, "row not known: matched by type and name")
	eq(o[2].spawns, nil, "no places")
	eq(o[3].kind, "unknown", "a kind not read")
	eq(#o[3].ids, 0, "no IDs")
	eq(table.concat(HB.QuestDB.Items(700), ","), "50", "its items: the objective's, not the item it starts from")
	local q = HB.QuestTargets.Quests()[1]
	eq(q and q.questID, 700, "the logged quest")
	eq(#q.turnIns, 1, "turned in at the recorded giver")
end)
