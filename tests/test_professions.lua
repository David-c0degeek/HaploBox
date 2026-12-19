-- Professions: a profession window's recipes and skill kept per character, added to on each
-- read and never removed; /hb profdump sums them up.

-- the profession window: { prof = { id, name, skill, max }, ids = {}, recipes = { [id] = info } }
local function window(t)
	local saved = C_TradeSkillUI
	W.tradeskill = t
	C_TradeSkillUI = {
		GetBaseProfessionInfo = function()
			local p = W.tradeskill.prof
			return { professionID = p.id, professionName = p.name, skillLevel = p.skill, maxSkillLevel = p.max }
		end,
		GetFilteredRecipeIDs = function() return W.tradeskill.ids end,
		GetRecipeInfo = function(id) return W.tradeskill.recipes[id] end,
		IsNPCCrafting = function() return W.tradeskill.npc == true end,
	}
	return function() C_TradeSkillUI, W.tradeskill = saved, nil end
end

local ALCHEMY = { id = 171, name = "Alchemy", skill = 87, max = 150 }
local function R(name, d, grey, learned) return { name = name, relativeDifficulty = d, maxTrivialLevel = grey, learned = learned, numSkillUps = 1 } end
local RECIPES = {
	[2329] = R("Elixir of Lion's Strength", 3, 55, true),
	[2331] = R("Minor Mana Potion", 1, 95, true),
	[3170] = R("Elixir of Minor Defense", 0, 90, true),
	[7836] = R("Blackmouth Oil", 2, 120, false),
	[3171] = R("Elixir of Wisdom", nil, 130, false),
}

local function start(on)
	login({ modules = { professions = on ~= false } }, standardTeam("Haplo"))
end

local function open()
	fire("TRADE_SKILL_SHOW")
	advance(1)
end

local function kept() return HB.Test.ProfRecords()[171] end

test("a profession window is kept: the skill, each recipe's colour, grey level and whether it is learned", function()
	local restore = window({ prof = ALCHEMY, ids = { 2329, 2331, 3170, 7836, 3171 }, recipes = RECIPES })
	start()
	open()
	local r = kept()
	eq(r.name .. " " .. r.skill .. "/" .. r.max, "Alchemy 87/150", "")
	eq(r.recipes[2331].d, 1, "yellow")
	eq(r.recipes[2331].grey, 95, "its grey level")
	eq(r.recipes[7836].learned, false, "not learned")
	eq(r.recipes[3171].d, nil, "a colour the game does not give stays unknown")
	eq(r.recipes[2329].skill, 87, "seen at this skill")
	W.printed = {}
	SlashCmdList.HAPLOBOX("profdump")
	eq(printedMatching("Alchemy 87/150 %(seen today%): 3 learned: 1 orange, 1 yellow, 1 grey; 2 not learned, 1 of them with a colour; colours as last seen"), 1, "the summary")
	restore()
end)

test("a search or filter, an empty or unreadable list, or a closed window takes nothing away", function()
	local restore = window({ prof = ALCHEMY, ids = { 2329, 2331, 3170 }, recipes = RECIPES })
	start()
	open()
	W.tradeskill.ids = { 2331 }
	W.tradeskill.prof.skill = 95
	W.tradeskill.recipes[2331] = R("Minor Mana Potion", 3, 95, true)
	fire("TRADE_SKILL_LIST_UPDATE")
	advance(1)
	local r = kept()
	eq(r.recipes[2329] ~= nil and r.recipes[3170] ~= nil, true, "the filtered-out recipes stay")
	eq(r.recipes[2331].d .. " " .. r.recipes[2331].skill, "3 95", "the one shown is seen again at the new skill")
	eq(r.recipes[2329].skill, 87, "the others keep the skill they were seen at")
	W.tradeskill.ids = nil
	fire("TRADE_SKILL_LIST_UPDATE")
	advance(1)
	eq(kept().recipes[2329] ~= nil, true, "an unreadable list adds nothing and removes nothing")
	W.tradeskill.ids = {}
	fire("TRADE_SKILL_LIST_UPDATE")
	advance(1)
	eq(kept().recipes[2329] ~= nil, true, "an empty list removes nothing")
	W.tradeskill.ids = { 7836 }
	fire("TRADE_SKILL_LIST_UPDATE")
	fire("TRADE_SKILL_CLOSE")
	advance(1)
	eq(kept().recipes[7836], nil, "closed before the read: nothing")
	RECIPES[2331] = R("Minor Mana Potion", 1, 95, true)
	ALCHEMY.skill = 87
	restore()
end)

test("another profession by the time of the read, an NPC's crafting, combat or the part off record nothing", function()
	local restore = window({ prof = ALCHEMY, ids = { 2329 }, recipes = RECIPES })
	start()
	fire("TRADE_SKILL_SHOW")
	W.tradeskill.prof = { id = 164, name = "Blacksmithing", skill = 10, max = 75 }
	advance(1)
	eq(kept(), nil, "not filed under alchemy")
	eq(HB.Test.ProfRecords()[164], nil, "nor the new one from the old read")
	W.tradeskill.prof = ALCHEMY
	W.tradeskill.npc = true
	open()
	eq(kept(), nil, "an NPC's crafting")
	W.tradeskill.npc = nil
	W.combat = true
	open()
	eq(kept(), nil, "in combat")
	W.combat = false
	restore()
	restore = window({ prof = ALCHEMY, ids = { 2329 }, recipes = RECIPES })
	start(false)
	reloadUI(1)
	open()
	eq((HaploBoxCharDB.profRecords or {})[171], nil, "the part off")
	W.printed = {}
	SlashCmdList.HAPLOBOX("profdump")
	eq(printedMatching("profdump: no profession"), 0, "no command with the part off")
	restore()
end)

test("a hidden learned answer is not counted as not learned; a missing highest skill shows ?", function()
	local restore = window({ prof = { id = 171, name = "Alchemy", skill = 87 }, ids = { 2329, 7836 }, recipes = {
		[2329] = R("Elixir of Lion's Strength", 3, 55, nil), [7836] = R("Blackmouth Oil", 2, 120, false) } })
	start()
	open()
	W.printed = {}
	SlashCmdList.HAPLOBOX("profdump")
	eq(printedMatching("Alchemy 87/%? %(seen today%): 0 learned; 1 not learned, 1 of them with a colour; 1 not known whether learned"), 1, "")
	restore()
end)

test("a change to another profession before the read is read for that profession", function()
	local restore = window({ prof = ALCHEMY, ids = { 2329 }, recipes = RECIPES })
	start()
	fire("TRADE_SKILL_SHOW")
	W.tradeskill.prof = { id = 185, name = "Cooking", skill = 1, max = 75 }
	W.tradeskill.recipes = { [2538] = R("Charred Wolf Meat", 0, 45, true) }
	W.tradeskill.ids = { 2538 }
	fire("TRADE_SKILL_LIST_UPDATE")
	advance(1)
	eq(kept(), nil, "nothing under alchemy")
	eq(HB.Test.ProfRecords()[185].recipes[2538].name, "Charred Wolf Meat", "cooking read")
	restore()
end)

test("profdump with nothing seen says to open each window; damaged saved records are skipped", function()
	start()
	HaploBoxCharDB.profRecords = { [171] = "bad", [164] = { name = "Blacksmithing" },
		[185] = { name = "Cooking", skill = 10, max = "bad", at = 1, recipes = {} },
		[186] = { name = "Mining", skill = 0 / 0, at = 1, recipes = {} } }
	W.printed = {}
	SlashCmdList.HAPLOBOX("profdump")
	eq(printedMatching("no profession window seen yet"), 1, "")
end)
