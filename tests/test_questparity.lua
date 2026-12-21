-- The quest facts' parity report: both sources read side by side, counts only.

local function report()
	SlashCmdList.HAPLOBOX("questfacts parity")
	advance(1)
	return HB.db.questFactsParity
end

local function own()
	ownFacts({
		quests = {
			[1] = { level = 8, minLevel = 6, starts = { npcs = { 9001 } }, objectives = { { type = "monster", objectId = 299, amount = 3 } } },
			[2] = { level = 9, minLevel = 7, starts = { npcs = { 9002, 9500 } }, flags = 2 },
			[3] = { level = 5, minLevel = 1, objectives = { { type = "criteriaTree", objectId = 1 } } },
			[4] = { level = 7, minLevel = 1, starts = { npcs = { 20401 } },
				objectives = { { type = "monster", objectId = 299, amount = 1 }, { type = "monster", objectId = 299, amount = 1 } } },
			[50] = { level = 10, minLevel = 8 },
		},
		npcs = { [9001] = { name = "Giver 1", services = { "QuestGiver", "Merchant" }, points = { { 1429, 0.5, 0.5 } } },
			[9500] = { name = "Elsewhere" } },
		objects = {}, items = { [70] = { vendors = { 9001 } } },
		source = { eglink = "e", fqdb = "f", races = "r" },
	})
end

test("parity: per call, same, differ, own fewer, one side only and neither; own lists marked observed", function()
	login({}, standardTeam("Haplo"))
	giverDB({ { id = 1, questLevel = 8, requiredLevel = 6, objectives = { { { 299 } } } },
		{ id = 2, questLevel = 9, requiredLevel = 5, flags = 8 }, { id = 3, questLevel = 4, requiredLevel = 1 },
		{ id = 4, questLevel = 7, requiredLevel = 1, givers = { {}, {} }, objectives = { { { 299 } } } } })
	own()
	local saved = report()
	eq(saved.result, "done", "finished")
	local rows = saved.rows
	local lvl = rows["Basics.questLevel"]
	eq(lvl.same, 3, "levels 8, 9 and 7 agree")
	eq(lvl.differ, 1, "quest 3: 4 against 5")
	eq(lvl.own, 1, "quest 50: own only")
	eq(rows["Basics.requiredLevel"].differ, 1, "quest 2: 5 against 7")
	local giv = rows["Givers.npcs"]
	eq(giv.note, "own observed", "own lists are observations")
	eq(giv.observed, 1, "quest 1: the same giver, as far as observed")
	eq(giv.same, 0, "an observed list is never the same as a stated one")
	eq(giv.differ, 1, "quest 2: own saw another one too")
	eq(giv.questie, 1, "quest 3: own states no giver")
	eq(giv.subset, 1, "quest 4: own saw one of its two givers")
	eq(rows["Objectives.entries"].same, 1, "quest 1: the same objective")
	eq(rows["Objectives.entries"].differ, 1, "quest 4: own states the wolf twice, QuestieDB once")
	eq(rows["StartsForGroup"].differ, 1, "quest 2: QuestieDB false, own true")
	eq(rows["Objectives.unknownKind"].own, 1, "quest 3's criteria objective")
	eq(rows["Gates.parentQuest"].questie, 4, "QuestieDB states it (0: none); own leaves it unknown")
	eq(rows["Gates.parentQuest"].differ, 0, "an unknown is no difference")
	eq(rows["Gates.unchecked"].questie, 4, "QuestieDB's false is an answer")
	eq(saved.source.eglink, "e", "which facts were compared")
	for k in pairs(saved) do assert(k ~= "ids" and k ~= "names", "counts only") end
end)

test("parity: without QuestieDB it counts own answers only and says so; a profile switch keeps the report", function()
	login({}, standardTeam("Haplo"))
	own()
	W.printed = {}
	local saved = report()
	assert(table.concat(W.printed, "\n"):find("a source is not usable", 1, true), "said")
	eq(saved.questie, "missing", "QuestieDB's state")
	eq(saved.rows["Level"].own, 5, "own answers")
	eq(saved.rows["Level"].differ, 0, "no differences without a baseline")
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	advance(1)
	eq(HB.Profiles.Active(), "Other", "another profile")
	eq(HB.db.questFactsParity, saved, "the same report in every profile")
end)

test("parity: a second start starts over, and a source change stops it", function()
	login({}, standardTeam("Haplo"))
	own()
	W.printed = {}
	SlashCmdList.HAPLOBOX("questfacts parity")
	SlashCmdList.HAPLOBOX("questfacts parity")
	advance(1)
	local done = 0
	for _, l in ipairs(W.printed) do if l:find("parity: done", 1, true) then done = done + 1 end end
	eq(done, 1, "one report")
	SlashCmdList.HAPLOBOX("questfacts parity")
	giverDB({ { id = 1 } })   -- QuestieDB loads meanwhile
	advance(1)
	eq(HB.db.questFactsParity.result, "stopped: a source, the character or the client changed", "stopped")
end)

test("parity: objects met anywhere, objective places as the map finds them, kinds not read are not known", function()
	login({}, standardTeam("Haplo"))
	ownFacts({
		quests = {
			[1] = { level = 5, minLevel = 1, starts = { objects = { 99 } }, objectives = { { type = "monster", objectId = 299, amount = 2 } } },
			[2] = { level = 5, minLevel = 1, objectives = { { type = "criteriaTree", objectId = 1 } } },
			[3] = { level = 5, minLevel = 1, objectives = { { type = "monster", objectId = 299, amount = 1 }, { type = "monster", objectId = 299, amount = 1 } } },
		},
		npcs = { [299] = { name = "Wolf", points = { { 1429, 0.5, 0.5 } } } },
		objects = { [99] = { name = "Wanted Poster", points = { { 1429, 0.4, 0.4 } } } }, items = {},
	})
	local rows = report().rows
	eq(rows["Name.object"].own, 1, "the poster, met as a giver")
	eq(rows["feature: guide: a giver with places, of this faction"].own, 1, "quest 1 can be picked up at the poster")
	eq(rows["ForMyFaction.object"].own, 1, "own keeps the poster")
	eq(rows["feature: map pins: an objective with a place"].own, 2, "quests 1 and 3: the wolf's places")
	eq(rows["Objectives.entries"].own, 2, "quests 1 and 3 read")
	eq(rows["Objectives.entries"].neither, 1, "quest 2: only a kind not read, so not known")
	eq(rows["Objectives.unknownKind"].own, 1, "counted apart")
end)

test("parity: a stopped report keeps what it was started on and reads no source again", function()
	login({}, standardTeam("Haplo"))
	ownFacts({ quests = { [1] = { level = 5, minLevel = 1 } }, npcs = {}, objects = {}, items = {} })
	SlashCmdList.HAPLOBOX("questfacts parity")
	giverDB({ { id = 1 } })   -- QuestieDB loads before the first frame
	advance(1)
	local saved = HB.db.questFactsParity
	eq(saved.partial, true, "partial")
	eq(saved.questie, "missing", "QuestieDB as it was at the start")
	eq(saved.compared, false, "no comparison was made")
end)

test("parity: a QuestieDB that is not usable answers nothing, NPC helpers included", function()
	login({}, standardTeam("Haplo"))
	giverDB({ { id = 1, questLevel = 10, requiredLevel = 8 } })
	LibQuestieDB.Item = nil   -- not the shape HaploBox reads
	ownFacts({ quests = { [1] = { level = 8, minLevel = 6 } }, npcs = { [9001] = { name = "Giver 1" } }, objects = {}, items = {} })
	local saved = report()
	eq(saved.questie, "shape", "its state")
	eq(saved.compared, false, "no comparison")
	eq(saved.rows["Level"].differ, 0, "nothing compared")
	eq(saved.rows["Level"].own, 1, "own answers only")
	eq(saved.rows["ForMyFaction.npc"].same, 0, "no helper fallback counted as QuestieDB's answer")
	eq(saved.character.level, 10, "the character it was run on")
end)

test("parity: places of a spell's item and of a quest's starting item count; no objectives read gives no known items", function()
	login({}, standardTeam("Haplo"))
	giverDB({ { id = 1, questLevel = 8, requiredLevel = 6 } })
	ownFacts({ quests = { [5] = { level = 5, minLevel = 1, objectives = { { type = "criteriaTree", objectId = 1 } } } },
		npcs = {}, objects = {}, items = {} })
	local Q = HB.QuestDB.Backend("questie")
	local objectives, givers, sources, spawns = Q.Objectives, Q.Givers, Q.ItemSources, Q.Spawns
	Q.Objectives = function(id) if id == 1 then return { { kind = "spell", ids = { 7 }, item = 70 } } end return objectives(id) end
	Q.Givers = function(id) if id == 1 then return { npcs = {}, objects = {}, items = { 71 } } end return givers(id) end
	Q.ItemSources = function(id) if id == 70 or id == 71 then return { npcs = { 500 }, objects = {} } end return sources(id) end
	Q.Spawns = function(kind, id) if kind == "npc" and id == 500 then return { { map = 1429, x = 0.5, y = 0.5 } } end return spawns(kind, id) end
	local rows = report().rows
	Q.Objectives, Q.Givers, Q.ItemSources, Q.Spawns = objectives, givers, sources, spawns
	eq(rows["feature: map pins: an objective with a place"].questie, 1, "the spell's item drops at a placed NPC")
	eq(rows["feature: guide: a giver with places, of this faction"].questie, 1, "the starting item drops at a placed NPC")
	eq(rows["Items"].emptyOwn, 0, "quest 5: no objective read, so its items are not known")
end)
