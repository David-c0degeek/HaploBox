-- The QuestieDB reader: givers, turn-ins, objectives and where they stand.

local QUEST = 500
local ZONES = { base = "return { [12] = 1429, [40] = 1436, [99] = 9999 }", over = "return { [40] = 1437 }" }

local function db(fields, more)
	more = more or {}
	more.zones = more.zones or ZONES
	questieDB({ [QUEST] = 8 }, nil, { [QUEST] = fields or {} }, more)
	W.mapInfo = { [1429] = true, [1437] = true }
end

local Q = function() return HB.QuestDB end

test("givers, turn-ins and item sources come as ID lists", function()
	login({}, standardTeam("Haplo"))
	db({ startedBy = { { 100 }, nil, { 300 } }, finishedBy = { { 101 }, { 201 } } },
		{ Item = { [300] = { npcDrops = { 102, 103 } } } })
	local g = Q().Givers(QUEST)
	eq(table.concat(g.npcs, ","), "100", "NPC giver")
	eq(#g.objects, 0, "no object")
	eq(g.items[1], 300, "an item starts it")
	local t = Q().TurnIns(QUEST)
	eq(t.npcs[1], 101, "turned in at an NPC")
	eq(t.objects[1], 201, "or an object")
	local s = Q().ItemSources(300)
	eq(table.concat(s.npcs, ","), "102,103", "drops from")
	eq(#s.objects, 0, "no object drops")
	eq(Q().Givers(999), nil, "no record")
	db({ startedBy = { { 100, "x" } } })
	eq(Q().Givers(QUEST), nil, "malformed list: not known")
end)

test("every objective stays its own entry, in QuestieDB's order", function()
	login({}, standardTeam("Haplo"))
	db({
		objectives = {
			{ { 11, "Wolf slain" } },
			{ { 21 } },
			{ { 31, "Wolf Pelt" } },
			{ 72, 3000 },
			{ { { 41, 42, 43 }, 40, "Defias questioned", 0 } },
			{ { 61, "Use the totem", 0 } },
		},
		triggerEnd = { "Find the camp", { [12] = { { 50, 25 } } } },
		extraObjectives = { { { [12] = { { 10, 10 } } }, 3, "Burn the hay", 2, { { "item", 31 } } } },
	})
	local o = Q().Objectives(QUEST)
	local kinds = {}
	for i, e in ipairs(o) do kinds[i] = e.kind end
	eq(table.concat(kinds, ","), "creature,object,item,killcredit,spell,area,extra", "one entry each, no reputation")
	eq(o[1].ids[1], 11, "creature")
	eq(o[1].text, "Wolf slain", "its text")
	eq(o[2].text, nil, "no text")
	eq(table.concat(o[4].ids, ","), "41,42,43", "kill credit keeps all its NPCs")
	eq(o[4].group, 5, "where it came from")
	eq(o[5].item, nil, "a spell without an item")
	eq(o[6].spawns[1].map, 1429, "area resolved")
	eq(o[6].spawns[1].x, 0.5, "percent to 0-1")
	eq(o[7].index, 2, "the hidden objective's index")
	eq(o[7].refs[1].kind, "item", "its reference")
	db({ objectives = { { { 11 }, { "x" } } } })
	eq(Q().Objectives(QUEST), nil, "one bad row: not known")
	db({ objectives = {} })
	eq(#Q().Objectives(QUEST), 0, "no objectives")
end)

test("a quest's items: the one handed over, the ones needed, then the objectives', each once", function()
	login({}, standardTeam("Haplo"))
	db({
		sourceItemId = 5880,
		requiredSourceItems = { 5897, 5880 },
		objectives = { nil, nil, { { 5897, "Crate" }, { 4000, "Tuber" } }, nil, nil, { { 61, "Use it", 4100 } } },
		extraObjectives = { { { [12] = { { 10, 10 } } }, 3, "Burn the hay", 2, { { "item", 4200 }, { "monster", 9 } } } },
	}, { keys = { sourceItemId = 11, requiredSourceItems = 21, objectives = 10, extraObjectives = 40 } })
	eq(table.concat(Q().Items(QUEST), ","), "5880,5897,4000,4100,4200", "in order, no repeats, items only")
	db({ sourceItemId = 5880, objectives = { nil, nil, { { 4000 } } } }, { keys = { objectives = 10 } })
	eq(table.concat(Q().Items(QUEST), ","), "4000", "fields the schema lacks count as none")
	db({ objectives = {} }, { keys = { sourceItemId = 11, requiredSourceItems = 21, objectives = 10, extraObjectives = 40 } })
	eq(#Q().Items(QUEST), 0, "none")
	db({ requiredSourceItems = { "x" }, objectives = {} }, { keys = { sourceItemId = 11, requiredSourceItems = 21, objectives = 10, extraObjectives = 40 } })
	eq(Q().Items(QUEST), nil, "a malformed list: not known")
	eq(Q().Items(999), nil, "no record")
end)

test("spawns: the override map wins, maps the client lacks and in-instance points are left out", function()
	login({}, standardTeam("Haplo"))
	db({}, { Npc = { [100] = { spawns = { [12] = { { 0, 0 }, { -1, -1 }, { 50, 50, 1 } }, [40] = { { 10, 20 } }, [99] = { { 5, 5 } } } } } })
	local s = Q().Spawns("npc", 100)
	table.sort(s, function(a, b) return a.map * 1000 + a.x < b.map * 1000 + b.x end)
	eq(#s, 3, "the instance marker and the missing map are not drawn")
	eq(s[1].map, 1429, "base map")
	eq(s[1].x, 0, "0,0 is a real point")
	eq(s[2].x, 0.5, "scaled once")
	eq(s[3].map, 1437, "the override wins")
	eq(s[3].y, 0.2, "y scaled")
	eq(Q().Spawns("npc", 101), nil, "no record")
	eq(Q().Spawns("other", 100), nil, "no such kind")
end)

test("missing, a refused contract or unreadable zone tables: nothing, and the status says why", function()
	login({}, standardTeam("Haplo"))
	LibQuestieDB = nil
	eq(Q().Status(), "missing", "missing")
	eq(Q().Givers(QUEST), nil, "no answer")
	questieDB({ [QUEST] = 8 }, false)
	eq(Q().Status(), "contract", "refused")
	eq(Q().Givers(QUEST), nil, "no answer")
	db({}, { zones = { base = "return {", over = "return {}" }, Npc = { [100] = { spawns = { [12] = { { 1, 1 } } } } } })
	eq(Q().Status(), "maps", "a table that does not load")
	eq(Q().Spawns("npc", 100), nil, "no places")
	db({}, { zones = { base = "os.exit()", over = "return {}" } })
	eq(Q().Status(), "maps", "code with no globals cannot do anything")
	db({}, { zones = { base = "return { [1] = 'x' }", over = "return {}" } })
	eq(Q().Status(), "maps", "not numbers")
	db()
	LibQuestieDB.Npc = nil
	eq(Q().Status(), "shape", "no NPC reader")
	db()
	LibQuestieDB.Item.Get = "x"
	eq(Q().Status(), "shape", "an item reader without Get")
	db()
	eq(Q().Status(), "ok", "ok")
end)

test("QuestieDB appearing after HaploBox has loaded is read", function()
	LibQuestieDB = nil
	login({}, standardTeam("Haplo"))
	eq(Q().Givers(QUEST), nil, "not there yet")
	db({ startedBy = { { 100 } } })
	eq(Q().Givers(QUEST).npcs[1], 100, "read now")
end)

test("who can take a quest: numbers as 0 when the schema lacks them, unknown when a read is malformed", function()
	login({}, standardTeam("Haplo"))
	db({ requiredLevel = 5, questLevel = 7, requiredRaces = 0, requiredClasses = 0, requiredMaxLevel = 0,
		preQuestGroup = { 1 }, preQuestSingle = nil, exclusiveTo = nil, requiredSkill = nil },
		{ keys = { requiredLevel = 4, questLevel = 5, requiredRaces = 6, requiredClasses = 7, requiredMaxLevel = 32,
			preQuestGroup = 12, preQuestSingle = 13, exclusiveTo = 16, requiredSkill = 18 }, races = { [1] = 1 } })
	local b = Q().Basics(QUEST)
	eq(b.requiredLevel, 5, "a number read")
	local g = Q().Gates(QUEST)
	eq(g.availableStartingWith, 0, "a field this schema lacks counts as none")
	eq(table.concat(g.all, ","), "1", "prerequisites")
	eq(#g.any, 0, "none read as an empty list")
	eq(g.unchecked, nil, "no unchecked gate set")
	eq(Q().RaceMask(1), 1, "a race's bit")
	eq(Q().RaceMask(99), nil, "a race with no bit")
	db({ requiredLevel = "5" }, { keys = { requiredLevel = 4 } })
	eq(Q().Basics(QUEST), nil, "not a number: not known")
	db({ requiredLevel = math.huge }, { keys = { requiredLevel = 4 } })
	eq(Q().Basics(QUEST), nil, "not finite: not known")
	db({ preQuestGroup = { "x" } }, { keys = { preQuestGroup = 12 } })
	eq(Q().Gates(QUEST), nil, "a malformed list: not known")
	db({}, {})
	eq(Q().Basics(QUEST), nil, "no schema: not known")
end)

test("a quest's own level: QuestieDB's when above 0", function()
	login({}, standardTeam("Haplo"))
	local keys = { keys = { questLevel = 5 } }
	db({ questLevel = 12 }, keys)
	eq(Q().Level(QUEST), 12, "its level")
	db({ questLevel = 0 }, keys)
	eq(Q().Level(QUEST), nil, "none given")
	eq(Q().Level(999), nil, "no record")
end)

test("a quest's log index: there, not there, or not known", function()
	login({}, standardTeam("Haplo"))
	local index
	C_QuestLog.GetLogIndexForQuestID = function() return index end
	local T = HB.QuestTargets
	index = 4
	eq(T.LogIndex(QUEST), 4, "in the log")
	index = nil
	eq(T.LogIndex(QUEST), 0, "the game answers nothing: not in the log")
	index = 0
	eq(T.LogIndex(QUEST), 0, "0: not in the log")
	index = "4"
	eq(T.LogIndex(QUEST), nil, "another type: not known")
	index = 5
	W.secrets = { [5] = true }
	eq(T.LogIndex(QUEST), nil, "a secret: not known")
	W.secrets = nil
	C_QuestLog.GetLogIndexForQuestID = function() error("not now") end
	eq(T.LogIndex(QUEST), nil, "an error: not known")
end)

test("quest facts are read once while the same QuestieDB stays loaded", function()
	login({}, standardTeam("Haplo"))
	db({ questLevel = 9, startedBy = { { 100 } } }, { keys = { questLevel = 5 }, Item = { [300] = { npcDrops = { 102 } } } })
	local reads = 0
	local get = LibQuestieDB.Quest.Get
	LibQuestieDB.Quest.Get = function(...) reads = reads + 1 return get(...) end
	local itemGet = LibQuestieDB.Item.Get
	LibQuestieDB.Item.Get = function(...) reads = reads + 1 return itemGet(...) end
	local b, g = Q().Basics(QUEST), Q().Gates(QUEST)
	Q().Givers(QUEST)
	Q().ItemSources(300)
	eq(b ~= nil and g ~= nil and reads > 0, true, "read the first time")
	local first = reads
	eq(Q().Basics(QUEST), b, "basics kept")
	eq(Q().Gates(QUEST), g, "gates kept")
	Q().Givers(QUEST)
	Q().ItemSources(300)
	eq(reads, first, "no QuestieDB read the second time")
	eq(Q().Basics(999), nil, "no record")
	eq(Q().Basics(nil), nil, "no ID")
	eq(Q().Gates(0 / 0), nil, "not a number")
	db({ questLevel = 12 }, { keys = { questLevel = 5 } })
	eq(Q().Basics(QUEST).questLevel, 12, "another QuestieDB: read again")
end)

test("unreadable zone tables are read once per QuestieDB", function()
	login({}, standardTeam("Haplo"))
	db({}, { zones = { base = "return {", over = "return {}" } })
	local get, reads = LibQuestieDB.Support.Get, 0
	LibQuestieDB.Support.Get = function(...) reads = reads + 1 return get(...) end
	eq(Q().Status(), "maps", "unreadable")
	local first = reads
	eq(Q().Status(), "maps", "still unreadable")
	eq(Q().Dungeons(), nil, "no dungeons")
	eq(reads, first, "not read again")
	db()
	eq(Q().Status(), "ok", "another QuestieDB is read")
end)
