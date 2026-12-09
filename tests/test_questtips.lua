-- Quest objectives on tooltips: mobs, objects and items a quest in the log needs.

local WOLVES, CAMP = 33, 34
local WOLF, BEAR, CHEST, PELT = 299, 300, 500, 750

local function start(db)
	W.quests = { { title = "Wolves", id = WOLVES }, { title = "The Camp", id = CAMP } }
	questieDB({ [WOLVES] = 8, [CAMP] = 8 }, nil, {
		[WOLVES] = { objectives = { { { WOLF } }, nil, { { PELT } } } },
		[CAMP] = { objectives = { nil, { { CHEST } } } },
	}, {
		Npc = { [WOLF] = { name = "Young Wolf" }, [BEAR] = { name = "Bear" } },
		Object = { [CHEST] = { name = "Supply Crate", spawns = { [12] = { { 40, 40 } } } } },
		Item = { [PELT] = { name = "Wolf Pelt", npcDrops = { BEAR } } },
		zones = { base = "return { [12] = 1429 }", over = "return {}" },
	})
	W.map = { id = 1429, x = 0.4, y = 0.4 }
	local objectives = C_QuestLog.GetQuestObjectives
	W.restoreObjectives = objectives
	C_QuestLog.GetQuestObjectives = function(id)
		if id == WOLVES then
			return { { text = "Young Wolf slain: 3/10", type = "monster", finished = false },
				{ text = "Wolf Pelt: 8/8", type = "item", finished = W.peltsDone ~= false } }
		end
		if id == CAMP then return { { text = "Supply Crate: 0/1", type = "object", finished = false } } end
		return {}
	end
	login(db or {}, standardTeam("Haplo"))
	advance(1)
end

local function finish() C_QuestLog.GetQuestObjectives = W.restoreObjectives end

local function tip(kind, data)
	GameTooltip.lines = {}
	GameTooltip.GetPrimaryTooltipData = function() return W.primary end
	for _, fn in ipairs(W.tipPostCalls[Enum.TooltipDataType[kind]] or {}) do fn(GameTooltip, data) end
	return GameTooltip.lines
end

local function guid(kind, id) return kind .. "-0-1-2-3-" .. id .. "-0000ABCD" end

test("a mob for a kill objective shows the quest and the game's progress", function()
	start()
	local l = tip("Unit", { guid = guid("Creature", WOLF) })
	eq(l[1], "|cffffd100Wolves|r", "the quest")
	eq(l[2], "  - Young Wolf slain: 3/10", "progress")
	eq(#l, 2, "nothing else")
	finish()
end)

test("a mob dropping a quest item shows the item objective until it is done", function()
	start()
	eq(#tip("Unit", { guid = guid("Creature", BEAR) }), 0, "pelts done: nothing")
	W.peltsDone = false
	local l = tip("Unit", { guid = guid("Creature", BEAR) })
	eq(l[2], "  - Wolf Pelt: 8/8", "the item objective")
	local i = tip("Item", { id = PELT })
	eq(i[1], "|cffffd100Wolves|r", "the item's own tooltip")
	W.peltsDone = nil
	finish()
end)

test("an object by GUID, or by name alone on the player's map", function()
	start()
	local byGUID = { guid = guid("GameObject", CHEST) }
	W.primary = byGUID
	eq(tip("Object", byGUID)[2], "  - Supply Crate: 0/1", "by GUID")
	eq(#tip("Object", { guid = guid("GameObject", CHEST) }), 0, "an appended block with a GUID: nothing")
	local secretGUID = { guid = guid("GameObject", CHEST), lines = { { leftText = "Supply Crate" } } }
	W.primary = secretGUID
	W.secrets = { [secretGUID.guid] = true }
	eq(#tip("Object", secretGUID), 0, "a secret GUID: no guess by name")
	W.secrets = nil
	local data = { lines = { { leftText = "Supply Crate" } } }
	W.primary = data
	eq(tip("Object", data)[1], "|cffffd100The Camp|r", "by name")
	eq(#tip("Object", { lines = { { leftText = "Supply Crate" } } }), 0, "appended data: nothing")
	W.primary = { lines = { { leftText = "Goldshire" } } }
	eq(#tip("Object", W.primary), 0, "a place caption: nothing")
	W.map = { id = 1430, x = 0.4, y = 0.4 }
	W.primary = data
	eq(#tip("Object", data), 0, "another map: nothing")
	W.primary = nil
	finish()
end)

test("two quest objects of one name are not guessed", function()
	start()
	LibQuestieDB.Object.Get = function(id, key)
		if key == "name" then return "Supply Crate" end
		if key == "spawns" then return { [12] = { { 40, 40 } } } end
	end
	LibQuestieDB.Object.Exists = function(id) return id == CHEST or id == 501 end
	local get = LibQuestieDB.Quest.Get
	LibQuestieDB.Quest.Get = function(id, key)
		if id == CAMP and key == "objectives" then return { nil, { { CHEST }, { 501 } } } end
		return get(id, key)
	end
	fire("QUEST_LOG_UPDATE")
	advance(1)
	local data = { lines = { { leftText = "Supply Crate" } } }
	W.primary = data
	eq(#tip("Object", data), 0, "ambiguous: nothing")
	W.primary = nil
	finish()
end)

test("no quest, another mob, a secret GUID, a quest the game already names: nothing added", function()
	start()
	eq(#tip("Unit", { guid = guid("Creature", 12345) }), 0, "another mob")
	eq(#tip("Unit", { guid = guid("Player", WOLF) }), 0, "not a creature")
	W.secrets = { [guid("Creature", WOLF)] = true }
	eq(#tip("Unit", { guid = guid("Creature", WOLF) }), 0, "secret")
	W.secrets = nil
	eq(#tip("Unit", { guid = guid("Creature", WOLF), lines = { { type = 17, id = WOLVES } } }), 0, "named by the game")
	W.quests = {}
	fire("QUEST_LOG_UPDATE")
	advance(1)
	eq(#tip("Unit", { guid = guid("Creature", WOLF) }), 0, "quest gone")
	finish()
end)

test("an objective that cannot be matched shows its name, never progress", function()
	start()
	C_QuestLog.GetQuestObjectives = function() return {} end
	local l = tip("Unit", { guid = guid("Creature", WOLF) })
	eq(l[2], "  - Young Wolf", "the name")
	C_QuestLog.GetQuestObjectives = function() return { { text = "Young Wolfhound healed: 2/8", type = "monster", finished = true } } end
	eq(tip("Unit", { guid = guid("Creature", WOLF) })[2], "  - Young Wolf", "a longer name is not this one")
	C_QuestLog.GetQuestObjectives = function()
		return { { text = "Young Wolf slain: 3/10", type = "monster", finished = false }, { text = "Young Wolf: 1/2", type = "monster", finished = false } }
	end
	eq(tip("Unit", { guid = guid("Creature", WOLF) })[2], "  - Young Wolf", "two rows fit: not guessed")
	C_QuestLog.GetQuestObjectives = function() return { { text = "Young Wolf slain: 3/10", type = "monster", finished = 77 } } end
	W.secrets = { [77] = true }
	eq(tip("Unit", { guid = guid("Creature", WOLF) })[2], "  - Young Wolf", "a secret done flag: not read")
	C_QuestLog.GetQuestObjectives = function() return { { text = 79, type = "monster", finished = false } } end
	W.secrets = { [79] = true }
	eq(tip("Unit", { guid = guid("Creature", WOLF) })[2], "  - Young Wolf", "secret text: not read")
	W.secrets = nil
	finish()
end)

test("a unit token or GUID the game keeps secret adds nothing", function()
	start()
	local getUnit = GameTooltip.GetUnit
	GameTooltip.GetUnit = function() return "Young Wolf", 81 end
	W.secrets = { [81] = true }
	eq(#tip("Unit", {}), 0, "secret unit token")
	W.secrets = nil
	GameTooltip.GetUnit = getUnit
	finish()
end)

test("the index is read when the quest log changes, not per tooltip", function()
	start()
	local reads = 0
	local get = LibQuestieDB.Quest.Get
	LibQuestieDB.Quest.Get = function(...) reads = reads + 1 return get(...) end
	tip("Unit", { guid = guid("Creature", WOLF) })
	tip("Unit", { guid = guid("Creature", WOLF) })
	eq(reads, 0, "no QuestieDB read in a tooltip")
	fire("QUEST_LOG_UPDATE")
	advance(1)
	assert(reads > 0, "read again on a change")
	finish()
end)

test("the part off: nothing", function()
	start({ modules = { questtips = false } })
	eq(#tip("Unit", { guid = guid("Creature", WOLF) }), 0, "nothing")
	finish()
end)
