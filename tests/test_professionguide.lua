-- Profession guide: the way from a toon's skill to 300, and its steps in the guide.

local TAILORING, SKINNING, MINING, HERBALISM, FISHING, COOKING = 197, 393, 186, 182, 356, 185

-- a small table of its own, so that a refresh of the data changes no path here
local RECIPES = {
	ranks = {
		{ skill = 50, cap = 150, level = 10, cost = 500 },
		{ skill = 125, cap = 225, level = 20, item = 160, vendors = { Alliance = { 70 } } },
		{ skill = 200, cap = 300, level = 35, quests = { Alliance = { 900 }, Horde = { 901 } } },
	},
	trainer = { 11, 1, 10, 12, 10, 50, 13, 40, 100, 14, 90, 300 },
	vendor = { { 21, 130, Alliance = { 71 } }, { 22, 170, Horde = { 72 } } },
	other = { 31, 60 },
}

-- opts: profs ({ line, name, skill, max } rows), known (spells), pick, records, level, team, modules, arrow
local function start(opts)
	opts = opts or {}
	W.known = {}
	for _, id in ipairs(opts.known or { 11 }) do W.known[id] = true end
	W.levels = { player = opts.level or 60 }
	W.profs = opts.profs or { { TAILORING, "Tailoring", 1, 75 } }
	GetProfessions = function() return unpack({ 1, 2, 3, 4, 5, 6, 7 }, 1, #W.profs) end
	GetProfessionInfo = function(i)
		local p = W.profs[i]
		return p[2], 1, p[3], p[4], 1, 0, p[1], 0
	end
	giverDB({ { id = 1, questLevel = 60, givers = { { spawns = { [12] = { { 52, 50 } } } } } } }, {
		npcs = { [70] = { name = "Book Seller", spawns = { [12] = { { 60, 50 } } } }, [71] = { name = "Pattern Seller", spawns = { [12] = { { 70, 50 }, { 55, 50 } } } } },
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.clock = function() return 0 end
	if opts.team then party("Elya", "Nyra") end
	login({ modules = opts.modules or { guides = true, professionguide = true, guidewindow = true, questtracker = true, questlog = true, guidearrow = opts.arrow } },
		standardTeam("Haplo"))
	HB.PROFESSIONS[TAILORING] = RECIPES
	HaploBoxCharDB.profRecords = opts.records and { [TAILORING] = { id = TAILORING, recipes = opts.records } } or nil
	HB.TownServices.Places = function(kind)
		W.trainerAsked = kind
		return { { map = 1429, x = 0.4, y = 0.5, kind = "npc", id = 71 } }
	end
	HB.Guide.SetPick({ profession = opts.pick or TAILORING })
	advance(1)
end

local function ids()
	local out = {}
	for _, s in ipairs(HB.Guide.Steps()) do out[#out + 1] = s.id:gsub(":197:", ":") end
	return table.concat(out, " ")
end
local function step(id)
	for _, s in ipairs(HB.Guide.Steps()) do if s.id == id then return s end end
	error("no step " .. id .. " in " .. ids())
end

test("the whole way: recipes worth a visit, ranks where they open, the book's vendor and the quest", function()
	start()
	eq(ids(), "craft:11:40 train:13 craft:13:50 train:rank150 craft:13:90 train:14 craft:14:125 buy:rank225 craft:14:130 buy:21 craft:21:200 train:rank300 craft:21:300", "the way")
	eq(step("craft:197:11:40").title, "Make recipe 11 to 40 (about 39)", "the count is said to be about")
	local silver = HB.FormatMoney(500, nil, 2)
	assert(silver ~= HB.FormatMoney(500), "the test's premise: a whole-silver cost has a zero copper part")
	eq(step("train:197:rank150").title, "Learn Tailoring up to 150 (" .. silver .. ")", "a cost without its zero parts")
	eq(step("train:197:rank150").why, "At 50 of 75 Tailoring: this lifts the limit to 150", "why the trip, at the skill the way has then")
	eq(step("buy:197:rank225").why, "At 125 of 150 Tailoring: this lifts the limit to 225", "also for a book")
	eq(step("buy:197:21").vendors[1], 71, "its seller")
	eq(step("buy:197:rank225").title, "Buy and read item 160 for Tailoring up to 225", "the book")
	local info = HB.ItemInfo
	HB.ItemInfo = function(id) if id == 160 then return "Expert Tailoring" end return info(id) end
	HB.Notify("ItemInfoLoaded", 160)
	advance(1)
	eq(step("buy:197:rank225").title, "Buy and read Expert Tailoring for Tailoring up to 225", "its name once loaded")
	eq(step("train:197:rank300").quest, 900, "this faction's quest")
	assert(step("train:197:rank300").title:find("^Do the quest .*900.* for Tailoring up to 300$"), step("train:197:rank300").title)
end)

test("progress never passes the most the toon's rank gives: too low a level stops the way there", function()
	start({ level = 15 })
	assert(ids():find("craft:21:150 wait:rank225$"), "to the cap, then the level it needs: " .. ids())
	eq(step("wait:197:rank225").title, "Reach level 20 to learn Tailoring up to 225", "why")
	eq(step("wait:197:rank225").why, nil, "a step that only waits has no trip to explain")
	eq(HB.Guide.CanSkip(step("wait:197:rank225")), false, "nothing to skip to")
end)

test("a recipe that asks for more than skill is made once known and never sent for", function()
	start()
	assert(not ids():find(":31", 1, true) and not ids():find(":22", 1, true), "neither the gated nor the other faction's: " .. ids())
	start({ known = { 11, 31 }, profs = { { TAILORING, "Tailoring", 60, 150 } } })
	eq(HB.Guide.Steps()[1].id, "craft:197:31:90", "the known one, up to the next worth a visit")
end)

test("whether a recipe is known comes from the game now, not from an old record; unreadable: no steps", function()
	start({ profs = { { TAILORING, "Tailoring", 60, 150 } }, records = { [31] = { d = 0, learned = true, skill = 60 } } })
	assert(not ids():find(":31", 1, true), "learned once, not known now: " .. ids())
	start({ known = { 11, 31 }, profs = { { TAILORING, "Tailoring", 60, 150 } }, records = { [31] = { d = 0, learned = false, skill = 60 } } })
	eq(HB.Guide.Steps()[1].id, "craft:197:31:90", "known now")
	local read = C_SpellBook.IsSpellKnown
	C_SpellBook.IsSpellKnown = function() return nil end
	HB.Notify("ProfessionPathChanged")
	advance(1)
	eq(#HB.Guide.Steps(), 0, "no answer: no steps")
	C_SpellBook.IsSpellKnown = read
end)

test("a known recipe is taken up when the skill reaches it", function()
	start({ known = { 11, 13 }, profs = { { TAILORING, "Tailoring", 30, 75 } } })
	assert(ids():find("^craft:11:40 craft:13:50 "), "no trainer between them: " .. ids())
end)

test("records: a grey recipe is left out, a grey level ends its use, points a craft count", function()
	start({ profs = { { TAILORING, "Tailoring", 20, 75 } }, records = { [11] = { name = "A", d = 3, grey = 20, learned = true, skill = 20 } } })
	eq(HB.Guide.Steps()[1].id, "train:197:12", "grey: another one is learned at once")
	start({ profs = { { TAILORING, "Tailoring", 20, 75 } }, records = { [11] = { name = "A", d = 1, grey = 30, learned = true, skill = 20, ups = 5 } } })
	eq(HB.Guide.Steps()[1].title, "Make recipe 11 to 30 (about 2)", "to its grey level, five points a craft")
	start({ records = { [11] = { d = "x", grey = "y", ups = 0, skill = 0 / 0 } } })
	eq(HB.Guide.Steps()[1].id, "craft:197:11:40", "a damaged record says nothing")
end)

test("no usable recipe is said, never invented", function()
	start({ known = {}, profs = { { TAILORING, "Tailoring", 30, 75 } } })
	eq(HB.Guide.Steps()[1].id, "train:197:12", "one to learn")
	start({ known = {} })
	HB.PROFESSIONS[TAILORING] = { ranks = RECIPES.ranks, trainer = {}, vendor = {}, other = {} }
	HB.Notify("ProfessionPathChanged")
	advance(1)
	eq(ids(), "wait:none1", "no recipe")
end)

test("a profession that cannot be read gives no steps, never skill 0", function()
	start({ profs = { { TAILORING, "Tailoring", 777, 75 } } })
	W.secrets = { [777] = true }
	HB.Notify("ProfessionPathChanged")
	advance(1)
	eq(#HB.Guide.Steps(), 0, "none")
	start({ profs = { { SKINNING, "Skinning", 1, 75 } } })
	eq(#HB.Guide.Steps(), 0, "a profession the toon has not")
end)

test("skipping a recipe takes the next best, undo brings it back", function()
	start()
	local s = step("train:197:13")
	HB.Guide.Skip(s)
	advance(1)
	assert(not ids():find("train:13", 1, true) and not ids():find("craft:13:", 1, true), "left out: " .. ids())
	HB.Guide.UndoSkip()
	advance(1)
	assert(ids():find("train:13", 1, true), "back: " .. ids())
end)

test("a skill change or a read profession window works the way out again", function()
	start()
	W.profs[1][3] = 45
	fire("SKILL_LINES_CHANGED")
	advance(1)
	eq(HB.Guide.Steps()[1].id, "train:197:13", "at 45")
	W.known[13] = true
	HaploBoxCharDB.profRecords = { [TAILORING] = { recipes = { [13] = { d = 3, learned = true, skill = 45 } } } }
	HB.Notify("ProfessionRecordsChanged")
	advance(1)
	eq(HB.Guide.Steps()[1].id, "craft:197:11:50", "13 known and grey")
end)

test("gathering: the nodes that give points, up to the next kind of node; ranks between", function()
	start({ profs = { { MINING, "Mining", 1, 75 } }, pick = MINING })
	eq(HB.Guide.Steps()[1].kind, "gather", "")
	assert(HB.Guide.Steps()[1].title:find("^Gather Copper Vein, .* to 50$"), HB.Guide.Steps()[1].title)
	for _, line in ipairs({ MINING, HERBALISM, SKINNING, FISHING }) do
		for skill = 1, 299 do
			local max = skill < 75 and 75 or skill < 150 and 150 or skill < 225 and 225 or 300
			W.profs = { { line, "It", skill, max } }
			local last
			for _, s in ipairs(HB.ProfessionGuide.Steps(line, {}, function() end)) do
				if s.nodes then assert(#s.nodes > 0, line .. " at " .. skill .. ": no node named") end
				last = s
			end
			assert(last and last.title:find("to 300"), line .. " at " .. skill .. " does not reach 300")
		end
	end
end)

test("the tables: every crafting profession has a way to 300 for both factions at 60", function()
	start()
	reloadUI(1)   -- the shipped tables again
	local own = HB.PROFESSIONS
	for _, side in ipairs({ "Alliance", "Horde" }) do
		W.faction = side
		for _, line in ipairs({ 129, 164, 165, 171, COOKING, TAILORING, 202, 333 }) do
			W.known = {}
			for i = 1, #own[line].other, 2 do if own[line].other[i + 1] == 1 then W.known[own[line].other[i]] = true end end
			W.profs = { { line, "It", 1, 75 } }
			local list = HB.ProfessionGuide.Steps(line, {}, function() end)
			local s = list[#list]
			assert(s and s.kind == "craft" and s.title:find("to 300"), side .. " " .. line .. " ends on " .. tostring(s and s.title))
		end
	end
end)

test("my professions: the current step of each, the lowest skill first", function()
	start({ pick = 0, profs = { { TAILORING, "Tailoring", 60, 75 }, { SKINNING, "Skinning", 5, 75 } } })
	eq(#HB.Guide.Steps(), 2, "one each")
	eq(HB.Guide.Steps()[1].line .. "," .. HB.Guide.Steps()[2].line, "393,197", "Skinning first")
	start({ pick = 0, level = 15, profs = { { TAILORING, "Tailoring", 150, 150 }, { SKINNING, "Skinning", 200, 225 } } })
	eq(HB.Guide.Steps()[1].line .. "," .. HB.Guide.Steps()[2].kind, "393,wait", "one that cannot go on comes last")
	start({ pick = 0, level = 15, profs = { { TAILORING, "Tailoring", 150, 150 } } })
	eq(HB.Guide.Steps()[1].kind, "wait", "alone it still says why")
end)

test("a follower's profession pick hides the leader's step, one that comes meanwhile too; the quest guide shows it again", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	start({ profs = { { TAILORING, "Tailoring", 45, 75 } } })
	HB.Guide.SetPick(nil)
	advance(1)
	addon("Haplo", "O|60|1|do|7|1429|0.3000|0.4000|area|-")
	advance(1)
	eq(HB.Guide.Steps()[1].leader, true, "the leader's step first in the quest guide")
	HB.Guide.SetPick({ profession = TAILORING })
	advance(1)
	eq(HB.Guide.Steps()[1].id, "train:197:13", "its own way")
	eq(W.waypoint.position.x, 0.4, "the pin at its trainer")
	addon("Haplo", "O|60|2|do|8|1429|0.7000|0.4000|area|-")
	advance(1)
	for _, s in ipairs(HB.Guide.Steps()) do eq(s.leader, nil, "none of the leader's") end
	eq(W.waypoint.position.x, 0.4, "the pin stays")
	HB.Guide.SetPick(nil)
	advance(1)
	eq(HB.Guide.Steps()[1].id, "do:8", "the leader's latest step again")
	eq(W.waypoint.position.x, 0.7, "and the pin")
end)

test("a profession picked: no team queue, no leader's step, the followers are sent none", function()
	start({ team = true })
	eq(HB.Guide.WaitingText(), nil, "nobody is waited for")
	local sent = sentMatching("^O|%d+|%d+|")
	assert(#sent > 0 and sent[#sent].msg:find("|none"), "the last word is none: " .. tostring(sent[#sent] and sent[#sent].msg))
end)

test("a trainer step points at the nearest place by the game's waypoint; the arrow part takes it", function()
	start({ profs = { { TAILORING, "Tailoring", 45, 75 } } })
	eq(W.trainerAsked, "trainer:Tailoring", "the kind the pins use")
	eq(W.waypoint and W.waypoint.position.x, 0.4, "the pin")
	start({ arrow = true, profs = { { TAILORING, "Tailoring", 45, 75 } } })
	advance(1)
	assert(HaploBoxGuideArrow and HaploBoxGuideArrow:IsShown(), "the arrow shows")
	start({ known = { 11, 13, 14 }, profs = { { TAILORING, "Tailoring", 130, 225 } } })
	eq(HB.Guide.Steps()[1].id, "buy:197:21", "a vendor's recipe")
	eq(HB.Guide.Steps()[1].place.x, 0.55, "the nearer of its two places")
end)

test("the window and the tracker take every kind of step", function()
	local cases = {
		craft = { "Tailoring: Make recipe 11 to 40", {} },
		train = { "Tailoring: Learn recipe 13", { profs = { { TAILORING, "Tailoring", 45, 75 } } } },
		buy = { "Tailoring: Buy the recipe recipe 21", { known = { 11, 13, 14 }, profs = { { TAILORING, "Tailoring", 130, 225 } } } },
		wait = { "Tailoring: Reach level 20", { level = 15, profs = { { TAILORING, "Tailoring", 150, 150 } } } },
		gather = { "Skinning: Skin beasts to 50", { pick = SKINNING, profs = { { SKINNING, "Skinning", 1, 75 } } } },
	}
	for kind, c in pairs(cases) do
		start(c[2])
		eq(HB.Guide.Steps()[1].kind, kind, "the case")
		SlashCmdList.HAPLOBOX("guide window")
		local win = HB.Test.GuideWindow()
		if not win:IsShown() then SlashCmdList.HAPLOBOX("guide window") end
		win.scripts.OnShow(win)
		local text = { (win.nav.text:match("^%a+") or "") .. ": " .. win.head.text }
		for _, fs in ipairs(win.lines) do if fs:IsShown() then text[#text + 1] = fs.text end end
		assert(table.concat(text, "|"):find(c[1], 1, true), kind .. " in the window: " .. table.concat(text, "|"))
		HB.Test.UpdateQuestTracker()
		advance(1)
		assert(HaploBoxQuestTracker:IsShown(), kind .. ": the tracker shows it")
	end
end)

test("a recipe's reagents: have and need for the crafts, left out when the game gives none", function()
	start()
	C_TradeSkillUI = { GetRecipeSchematic = function(id, recraft)
		eq(recraft, false, "")
		if id ~= 11 then return nil end
		return { reagentSlotSchematics = { { reagents = { { itemID = 2589 } }, quantityRequired = 2, required = true },
			{ reagents = { { itemID = 99 } }, quantityRequired = 1, required = false } } }
	end }
	local count = C_Item.GetItemCount
	C_Item.GetItemCount = function() return 7 end
	local lines = HB.ProfessionGuide.Lines(step("craft:197:11:40"))
	assert(lines[1]:find(" 7/78", 1, true), "39 crafts of 2: " .. lines[1])
	eq(#lines, 2, "the optional reagent left out; then the estimate note")
	eq(#HB.ProfessionGuide.Lines(step("craft:197:13:50")), 1, "no reagents known: the note alone")
	C_Item.GetItemCount, C_TradeSkillUI = count, nil
end)

test("off by default; a stored profession pick then means the quest guide", function()
	start({ modules = { guides = true } })
	eq(HB.GetModule("professionguide").enabled, false, "off")
	eq(HB.Guide.Pick(), nil, "no pick")
end)

-- trainers of the profession at places west of the player (at 50, 50), by title
local function trainers(rows)
	local titles, places = {}, {}
	for i, r in ipairs(rows) do
		titles[i] = r[2]
		places[i] = { map = 1429, x = r[1], y = 0.5, kind = "npc", id = i }
	end
	HB.TownServices.Places = function() return places end
	HB.QuestDB.Services = function(id) return 1, titles[id] end
	HB.Notify("ProfessionPathChanged")
	advance(1)
	return places
end

test("a trainer step goes to a trainer whose title reaches it, not to the nearest of the trade", function()
	-- at 50 of 75: the rank to 150 is the current step
	start({ known = { 11, 13 }, profs = { { TAILORING, "Tailoring", 50, 75 } } })
	local listed = trainers({ { 0.49, "Apprentice Tailor" }, { 0.45, "Journeyman Tailor" }, { 0.40, "Master Tailor" } })
	local s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. s.place.id, "train:197:rank150 2", "the nearest that reaches 150, past the nearer Apprentice")
	eq(#listed, 3, "the list the places came in is not changed")
	assert(HB.ProfessionGuide.Lines(s)[1]:find("^Picked by the trainer's title"), "the note says how it was picked")
	-- the rank to 300 by a trainer: only a Master's title reaches it
	HB.PROFESSIONS[TAILORING] = { ranks = { { skill = 50, cap = 150, level = 10, cost = 500 }, { skill = 125, cap = 225, level = 20, cost = 5000 },
		{ skill = 200, cap = 300, level = 35, cost = 50000 } }, trainer = { 11, 1, 10 }, vendor = {}, other = {} }
	W.profs = { { TAILORING, "Tailoring", 200, 225 } }
	trainers({ { 0.49, "Expert Tailor" }, { 0.45, "Artisan Tailor" }, { 0.10, "Master Tailor" }, { 0.48, "Tailoring Trainer" } })
	s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. s.place.id, "train:197:rank300 3", "the far Master, not the nearer Expert, Artisan or untitled trainer")
	-- no title reaches it: the untitled ones, nearest first, and the note says so; a title known to be too low never
	trainers({ { 0.49, "Expert Tailor" }, { 0.30, "Tailoring Trainer" }, { 0.45, "Master Shadoweave Tailor" } })
	s = HB.Guide.Steps()[1]
	eq(s.place.id, 3, "a title of more words has no grade: it counts as untitled")
	eq(HB.ProfessionGuide.Lines(s)[1], "The nearest trainer: it may not teach this, then try another", "the note for a guess")
	trainers({ { 0.49, "Expert Tailor" } })
	eq(HB.Guide.Steps()[1].place, nil, "only trainers known to be too low: no place")
	HB.PROFESSIONS[TAILORING] = RECIPES
end)

test("a recipe to learn goes to a trainer whose title is past the recipe's skill", function()
	-- recipe 14 is learned at 90: a Journeyman's 150 is past it, an Apprentice's 75 is not
	start({ known = { 11, 13 }, profs = { { TAILORING, "Tailoring", 90, 150 } } })
	trainers({ { 0.49, "Apprentice Tailor" }, { 0.40, "Journeyman Tailor" } })
	local s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. s.place.id, "train:197:14 2", "past the nearer Apprentice")
end)
