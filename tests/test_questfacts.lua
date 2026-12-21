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
	assert(said:find("questie or haplobox", 1, true), "told the choices")
	eq(HB.db.questFacts, "haplobox", "unchanged")
	SlashCmdList.HAPLOBOX("questfacts questie")
	eq(HB.db.questFacts, "questie", "switched")
	assert(not HB.QuestDB.Native(), "QuestieDB again")
end)

