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

local function native(db, team, quests)
	facts(quests)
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

-- ---------------------------------------------------------------- a delivery from the bags

local CRATE, MIXED, NO_AMOUNT, ELSEWHERE, TALK, CRATE_ITEM, RECEIVER, STARTER = 710, 711, 712, 713, 714, 5100, 9400, 9401

-- One login for a test (a second one would load the shipped facts again). With the own
-- facts picked the pickup switch is off, so a pick can only be the delivery's; with
-- QuestieDB picked (questie: its quest flags, { [id] = flags }) pickup is on.
local function deliveries(questie)
	local item = { type = "item", objectId = CRATE_ITEM, amount = 2 }
	local both = { npcs = { RECEIVER, STARTER } }
	local quests = {
		[CRATE] = { level = 60, minLevel = 1, starts = both, ends = { npcs = { RECEIVER } }, objectives = { item } },
		[MIXED] = { level = 60, minLevel = 1, starts = both, ends = both,
			objectives = { item, { type = "monster", objectId = 60, amount = 1 } } },
		[NO_AMOUNT] = { level = 60, minLevel = 1, starts = both, ends = both,
			objectives = { { type = "item", objectId = CRATE_ITEM } } },
		[ELSEWHERE] = { level = 60, minLevel = 1, starts = both, ends = { npcs = { 9999 } }, objectives = { item } },
		[TALK] = { level = 60, minLevel = 1, starts = both, ends = both, objectives = {} },
	}
	if not questie then return native({ turnInQuests = true, pickupQuests = false }, nil, quests) end
	facts(quests)
	questieDB(questie)
	login({ questFacts = "questie", turnInQuests = true, pickupQuests = true }, standardTeam("Haplo"))
end

-- Talking to npcID (nil: an identity that cannot be read) with these offered quests and this
-- many crates in the bags; returns what was picked from the list, and a function that puts
-- the stubs back.
local function atList(npcID, offered, crates, shift)
	W.units.npc, W.gossipFromNpc = "Marcy", true
	local guidWas, countWas = UnitGUID, C_Item.GetItemCount
	UnitGUID = function(u)
		if u == "npc" then return npcID and ("Creature-0-1-2-3-" .. npcID .. "-0000000001") or nil end
		return guidWas(u)
	end
	C_Item.GetItemCount = function() return crates end   -- of whatever is asked: a creature's ID too
	local picked = {}
	local list = {}
	for _, id in ipairs(offered) do list[#list + 1] = { questID = id } end
	C_GossipInfo = {
		GetActiveQuests = function() return W.gossipActive or {} end,
		SelectActiveQuest = function(id) picked[#picked + 1] = "held " .. id end,
		GetAvailableQuests = function() return list end,
		SelectAvailableQuest = function(id) picked[#picked + 1] = id end,
	}
	fire("QUEST_FINISHED")   -- a new visit: nothing of an earlier case counts as tried
	W.shift = shift
	fire("GOSSIP_SHOW")
	return picked, function() UnitGUID, C_Item.GetItemCount, C_GossipInfo, W.gossipActive, W.shift = guidWas, countWas, nil, nil, nil end
end

test("a delivery the bags hold is picked from the list where it is handed in; anything not stated or not readable is not", function()
	deliveries()
	eq(HB.QuestDB.Objectives(CRATE)[1].amount, 2, "the facts state the amount")
	local picked, done = atList(RECEIVER, { CRATE }, 2)
	eq(table.concat(picked, ","), tostring(CRATE), "every item held, at its turn-in: picked")
	fire("GOSSIP_SHOW")
	eq(#picked, 1, "once a visit")
	fire("QUEST_FINISHED")
	fire("GOSSIP_SHOW")
	eq(#picked, 2, "the quest window closed: the next one is picked")
	done()
	local cases = {
		{ RECEIVER, { CRATE }, 1, "one crate short" },
		{ STARTER, { CRATE }, 2, "an NPC that gives it but does not take it" },
		{ nil, { CRATE }, 2, "an NPC whose identity cannot be read" },
		{ RECEIVER, { MIXED }, 2, "an objective that is not an item" },
		{ RECEIVER, { NO_AMOUNT }, 2, "an amount the facts do not state" },
		{ RECEIVER, { ELSEWHERE }, 2, "handed in elsewhere" },
		{ RECEIVER, { TALK }, 2, "no objective stated" },
		{ RECEIVER, { 799 }, 2, "a quest the facts do not know" },
	}
	for _, c in ipairs(cases) do
		picked, done = atList(c[1], c[2], c[3])
		eq(#picked, 0, c[4] .. ": not picked")
		done()
	end
	HB.SetOption("turnInQuests", false)
	picked, done = atList(RECEIVER, { CRATE }, 2)
	eq(#picked, 0, "the hand-in switch off: not picked")
	done()
	HB.SetOption("turnInQuests", true)
	picked, done = atList(RECEIVER, { CRATE }, 2, true)
	eq(#picked, 0, "Shift held: not picked")
	done()
	picked, done = atList(RECEIVER, { MIXED, CRATE }, 2)
	eq(table.concat(picked, ","), tostring(CRATE), "the delivery among others: the delivery")
	done()
	W.gossipActive = { { questID = 600, isComplete = true } }
	picked, done = atList(RECEIVER, { CRATE }, 2)
	eq(table.concat(picked, ","), "held 600", "a finished quest held goes first")
	done()
	picked, done = atList(RECEIVER, { CRATE }, 2)
	C_Item.GetItemCount = function() error("no") end
	fire("QUEST_FINISHED")
	fire("GOSSIP_SHOW")
	eq(#picked, 1, "a count that cannot be read: not picked again")
	done()
	W.units.npc, W.gossipFromNpc = nil, nil
end)

test("the delivery pick reads HaploBox's own facts with QuestieDB picked too; taking the quest stays with QuestieDB's rules", function()
	deliveries({})
	eq(HB.QuestDB.Objectives(CRATE), nil, "QuestieDB does not know the quest")
	local picked, done = atList(RECEIVER, { 799, CRATE }, 2)
	eq(table.concat(picked, ","), tostring(CRATE), "the delivery is opened; a quest neither source knows is not")
	W.questnpc, W.questFromNpc, W.questID, W.questAccepted = "Marcy", true, CRATE, 0
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "its offer is not accepted: QuestieDB says nothing about it")
	W.questID = nil
	done()
	W.units.npc, W.gossipFromNpc = nil, nil
end)

test("a delivery opened once is not opened again by the pickup in the same visit", function()
	deliveries({ [CRATE] = 8 })   -- QuestieDB calls it safe to take, so pickup would open it too
	local picked, done = atList(RECEIVER, { CRATE }, 2)
	eq(#picked, 1, "opened as a delivery")
	fire("GOSSIP_SHOW")
	eq(#picked, 1, "the list again in the same visit: left alone")
	fire("QUEST_FINISHED")
	fire("GOSSIP_SHOW")
	eq(#picked, 2, "the next visit: opened again")
	done()
	W.units.npc, W.gossipFromNpc = nil, nil
end)

-- ---------------------------------------------------------------- this account's records

local NEW_GIVER, PLACE_NPC = 9200, 9300

-- this account's records (as GuideRecorder.lua saves them), stamped today in build 1
local function records(r)
	local s = math.floor(time() / 86400) * 256 + 1
	r = r or {}
	r.v, r.builds = 1, { "1.60.1.71542" }
	local function stamped(t)
		for k, v in pairs(t or {}) do if v == true then t[k] = s elseif type(v) == "table" then stamped(v) end end
		return t
	end
	stamped(r)
	for _, kind in ipairs({ "quests", "npcs", "objects", "cells" }) do r[kind] = r[kind] or {} end
	HaploBoxDB.guideRecords = r
	HB.QuestFacts.Changed()
	advance(0.1)
end
local function at(x, y) return ("1429 %.3f %.3f 1 %d"):format(x, y, math.floor(time() / 86400) * 256 + 1) end

test("own facts: this account's givers, turn-ins, places and services come first, also with the recorder off", function()
	native()
	records({
		quests = { [QUEST] = { starts = { npcs = { [NEW_GIVER] = true, [GIVER] = true, [12345] = false, [12346] = 9 } },
			ends = { objects = { [77] = true, [78] = "bad" } } },
			[800] = { starts = { npcs = { [NEW_GIVER] = true } } } },
		npcs = { [GIVER] = { pts = { at(0.2, 0.3), "1429 7 0.3 1 1", at(0.9, 0.9) .. " x" }, services = { VENDOR = true, NOPE = true, INNKEEPER = "bad", BANKER = 9 } },
			[NEW_GIVER] = { pts = { at(0.1, 0.1) } } },
	})
	eq(HB.IsModuleOn("guiderecorder"), false, "the recorder is off")
	local g = HB.QuestDB.Givers(QUEST)
	eq(table.concat(g.npcs, ","), GIVER .. "," .. NEW_GIVER, "recorded first, each once")
	eq(table.concat(HB.QuestDB.TurnIns(QUEST).objects, ","), "77", "a recorded turn-in object")
	eq(table.concat(HB.QuestDB.TurnIns(QUEST).npcs, ","), tostring(GIVER), "and the tables' own")
	eq(table.concat(HB.QuestDB.Givers(800).npcs, ","), tostring(NEW_GIVER), "a quest only this account saw")
	eq(HB.QuestDB.TurnIns(800), nil, "its turn-ins not known")
	local s = HB.QuestDB.Spawns("npc", GIVER)
	eq(#s, 2, "the recorded place, then the tables' own; damaged ones skipped")
	near(s[1].x, 0.2, "recorded first")
	near(s[2].x, 0.5, "then the tables'")
	eq(#HB.QuestDB.Spawns("npc", NEW_GIVER), 1, "an NPC only this account met")
	eq(HB.QuestDB.Spawns("object", 77), nil, "no place known")
	local bits = HB.QuestDB.NpcFlagBits()
	eq(HB.QuestDB.HasBit(HB.QuestDB.Services(GIVER), bits.VENDOR), true, "a recorded service")
	eq(HB.QuestDB.HasBit(HB.QuestDB.Services(GIVER), bits.INNKEEPER), false, "one without a sound stamp is not read")
	eq(HB.QuestDB.HasBit(HB.QuestDB.Services(GIVER), bits.BANKER), false, "nor one of a build not listed")
	eq(HB.QuestDB.Services(NEW_GIVER), nil, "none recorded, none stated")
	local quests = table.concat(HB.QuestDB.QuestIDs(), ",")
	eq(quests, QUEST .. "," .. BARRED .. "," .. ESCORT .. ",800", "the recorded quest listed")
	assert(table.concat(HB.QuestDB.NpcIDs(), ","):find(tostring(NEW_GIVER)), "the recorded NPC listed")
	eq(HB.QuestDB.Eligible(800, { raceID = 1 }), nil, "nothing recorded makes a quest takeable")
	HaploBoxDB.guideRecords = { v = 2, quests = { [QUEST] = { starts = { npcs = { [NEW_GIVER] = 1 } } } } }
	eq(table.concat(HB.QuestDB.Givers(QUEST).npcs, ","), tostring(GIVER), "records of another version are not read")
end)

test("own facts: a recorded objective's places only where its place in the list, type and amount match", function()
	native(nil, nil, { [700] = { objectives = {
		{ type = "monster", objectId = 5, amount = 5 },
		{ type = "monster", objectId = 6, amount = 5 },
		{ type = "item", objectId = 50, amount = 3, index = 3 },
		{ type = "monster", objectId = 7, amount = 8 },
	}, places = { [3] = { { 1429, 0.5, 0.5 } } } } })
	records({ quests = { [700] = { goals = {
		["1:monster:5"] = { at(0.1, 0.1) }, ["2:monster:5"] = { "junk", "1429 0.2 0.2 1 9" }, ["3:item:3"] = { at(0.3, 0.3) },
		["4:monster:9"] = { at(0.4, 0.4) },
	} } } })
	local o = HB.QuestDB.Objectives(700)
	eq(o[1].index, 1, "the first: its row from the recording")
	near(o[1].spawns[1].x, 0.1, "and its place")
	eq(o[2].index, nil, "its row recorded with damaged places only: not claimed")
	eq(o[2].spawns, nil, "no places")
	eq(#o[3].spawns, 2, "a stated row: the recorded place and the tables' own")
	near(o[3].spawns[1].x, 0.3, "recorded first")
	eq(o[4].index, nil, "another amount: not this objective")
	eq(o[4].spawns, nil, "no places")
end)

test("own facts: a new recorded fact refreshes the targets once a frame; a place seen again does not", function()
	W.map = { id = 1429, x = 0.4, y = 0.6, w = 3000, h = 2000 }
	native({ modules = { guiderecorder = true } })
	records()
	local key, runs = HB.QuestDB.SourceKey(), 0
	HB.QuestTargets.Use(function() runs = runs + 1 end)
	advance(1)
	local before, revision = runs, HB.QuestDB.Revision()
	local plain = UnitGUID
	UnitGUID = function(u)
		if u == "npc" or u == "questnpc" then return "Creature-0-1-2-3-" .. PLACE_NPC .. "-0000AA" end
		return plain(u)
	end
	fire("MERCHANT_SHOW")
	fire("GOSSIP_SHOW")
	advance(0.1)
	eq(HB.QuestDB.Revision(), revision + 1, "new place and service: one rise")
	assert(runs > before, "the targets' users ran")
	eq(#HB.QuestDB.Spawns("npc", PLACE_NPC), 1, "the new place answered")
	eq(HB.QuestDB.SourceKey(), key, "the same source: the guide queue stays")
	fire("MERCHANT_SHOW")
	advance(0.1)
	eq(HB.QuestDB.Revision(), revision + 1, "the same place and service again: no rise")
	local places = HaploBoxDB.guideRecords.npcs[PLACE_NPC].pts
	local s = math.floor(time() / 86400) * 256 + 1
	for i = 1, 3 do places[i] = ("1429 0.%d00 0.100 5 %d"):format(i, s) end
	W.map.x, W.map.y = 0.9, 0.9
	fire("MERCHANT_SHOW")
	advance(0.1)
	eq(HB.QuestDB.Revision(), revision + 1, "a fourth place, seen less than the three kept, is not kept: no rise")
	HaploBoxDB.guideRecords.npcs[PLACE_NPC].services.VENDOR = false
	eq(HB.QuestDB.Services(PLACE_NPC), nil, "a damaged stamp: not read")
	W.map.x, W.map.y = 0.1, 0.1
	fire("MERCHANT_SHOW")
	advance(0.1)
	eq(HB.QuestDB.Revision(), revision + 2, "seen again over a damaged stamp: a rise")
	eq(HB.QuestDB.HasBit(HB.QuestDB.Services(PLACE_NPC), HB.QuestDB.NpcFlagBits().VENDOR), true, "read again")
	revision = revision + 1
	eq(#HB.QuestDB.QuestIDs(), 3, "the quests listed")
	fire("QUEST_ACCEPTED", 900)
	advance(0.1)
	eq(HB.QuestDB.Revision(), revision + 2, "a quest record made")
	eq(HB.QuestDB.QuestIDs()[4], 900, "and listed")
	HaploBoxDB.guideRecords.quests[900].starts = { npcs = { [PLACE_NPC] = false } }
	eq(HB.QuestDB.Givers(900), nil, "a giver with a damaged stamp: not read")
	local risen = HB.QuestDB.Revision()
	W.questFromNpc, W.questID = true, 900
	fire("QUEST_DETAIL")
	advance(0.1)
	eq(HB.QuestDB.Revision(), risen + 1, "offered there again: a rise")
	eq(HB.QuestDB.Givers(900).npcs[1], PLACE_NPC, "read again")
	HB.SetOption("questFacts", "questie")
	eq(HB.QuestDB.Revision(), 0, "QuestieDB has none")
end)

-- a logged quest, then a turn-in recorded in the same frame as a log update, before or after it
local function recordedTurnIn(logFirst)
	W.quests = { { title = "Seven Hundred", id = 700 } }
	native(nil, nil, { [700] = { level = 10, minLevel = 8, ends = { npcs = { GIVER } },
		objectives = { { type = "item", objectId = 50, amount = 5 } } } })
	HB.QuestTargets.Use(function() end)
	advance(1)
	eq(#HB.QuestTargets.Quests()[1].turnIns, 1, "the tables' turn-in")
	if logFirst then fire("QUEST_LOG_UPDATE") end
	HaploBoxDB.guideRecords = { v = 1, builds = { "1.60.1.71542" }, npcs = { [NEW_GIVER] = { pts = { at(0.1, 0.1) } } },
		quests = { [700] = { ends = { npcs = { [NEW_GIVER] = math.floor(time() / 86400) * 256 + 1 } } } } }
	HB.QuestFacts.Changed()
	if not logFirst then fire("QUEST_LOG_UPDATE") end
	advance(0.1)
	eq(#HB.QuestTargets.Quests()[1].turnIns, 2, "the recorded turn-in too")
end

test("own facts: a log update, then new records in the same frame: the logged quests take them", function()
	recordedTurnIn(true)
end)

test("own facts: new records, then a log update in the same frame: the logged quests take them", function()
	recordedTurnIn(false)
end)
