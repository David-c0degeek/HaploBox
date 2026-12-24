-- Training data: the class spell tables and the profession trainers a toon has seen.

-- a trainer window: W.trainer = { type, npc, services = { { name, kind, cost, level, sub, skill, rank } }, off = { filter = true } }
local function trainerAPI()
	HaploBoxCharDB = {}
	local unitGUID = UnitGUID
	UnitGUID = function(u)
		if u == "npc" then return W.trainer and W.trainer.npc end
		return unitGUID(u)
	end
	local unitName = UnitName
	UnitName = function(u)
		if u == "npc" then return W.trainer and W.trainer.name end
		return unitName(u)
	end
	C_Trainer = { GetTrainerType = function() return W.trainer and W.trainer.type end }
	GetNumTrainerServices = function() return #W.trainer.services end
	GetTrainerServiceInfo = function(i)
		local s = W.trainer.services[i]
		return s.name, s.kind, nil, s.level, s.sub
	end
	GetTrainerServiceCost = function(i) return W.trainer.services[i].cost end
	GetTrainerServiceSkillReq = function(i)
		local s = W.trainer.services[i]
		if s.reqFails then error("no requirement") end
		return s.skill, s.rank, true
	end
	GetTrainerServiceTypeFilter = function(f) return not (W.trainer.off or {})[f] end
	return function() UnitGUID, UnitName = unitGUID, unitName end
end

local ALCHEMIST = "Creature-0-1-2-3-1215-0000ABCD"
local function alchemist(services, off)
	W.trainer = { type = Enum.TrainerType.Tradeskills, npc = ALCHEMIST, name = "Alchemist Mallory", services = services, off = off }
end
local FULL = {
	{ name = "Minor Healing Potion", kind = "used", cost = 0, skill = "Alchemy", rank = 1 },
	{ name = "Elixir of Lion's Strength", kind = "available", cost = 100, level = 5, skill = "Alchemy", rank = 15 },
	{ name = "Swiftness Potion", kind = "unavailable", cost = 1500, skill = "Alchemy", rank = 60 },
}

local function visit()
	fire("TRAINER_SHOW")
	advance(1)
end

test("every class registers its trainer spells; the mage's are filtered by faction and race", function()
	login({}, standardTeam("Haplo"))
	for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
		assert(HB.Training.Spells(class, "Alliance", 1), class .. " has a table")
	end
	eq(HB.Training.Spells("DEATHKNIGHT", "Alliance", 1), nil, "no table")
	local function ids(t)
		local out = {}
		for _, s in ipairs(t[20]) do out[s.id] = true end
		return out
	end
	local alliance, horde = ids(HB.Training.Spells("MAGE", "Alliance", 1)), ids(HB.Training.Spells("MAGE", "Horde", 2))
	eq(alliance[3561], true, "Teleport: Stormwind for the Alliance")
	eq(alliance[3563], nil, "not Undercity")
	eq(horde[3563], true, "Teleport: Undercity for the Horde")
	eq(horde[10], true, "Blizzard for both")
	local mage = HB.Training.Spells("MAGE", "Alliance", 1)
	eq(mage[1][1].cost, 10, "cost kept")
	mage[1][1].cost = 999
	mage[6][4].requiredIds[1] = 0
	local again = HB.Training.Spells("MAGE", "Alliance", 1)
	eq(again[1][1].cost, 10, "a caller's change does not reach the table")
	eq(again[6][4].requiredIds[1], 133, "nor its lists")
end)

test("a profession trainer's full list is recorded with cost and skill", function()
	local restore = trainerAPI()
	login({}, standardTeam("Haplo"))
	alchemist(FULL)
	visit()
	local t = (HaploBoxCharDB.trainers or {})[1215]
	eq(t.name, "Alchemist Mallory", "name")
	eq(#t.full.services, 3, "every service")
	eq(t.full.services[2].cost, 100, "cost")
	eq(t.full.services[2].kind, "available", "kind")
	eq(t.full.services[3].rank, 60, "skill rank")
	eq(t.latest, nil, "no partial one")
	restore()
end)

test("a filtered or partial look keeps the full list; a later full one replaces it", function()
	local restore = trainerAPI()
	login({}, standardTeam("Haplo"))
	alchemist(FULL)
	visit()
	alchemist({ FULL[2] }, { used = true, unavailable = true })
	fire("TRAINER_UPDATE")
	advance(1)
	local t = (HaploBoxCharDB.trainers or {})[1215]
	eq(#t.full.services, 3, "the full list stays")
	eq(t.latest.partial, true, "the filtered look is kept as partial")
	eq(#t.latest.services, 1, "with what it saw")
	alchemist({ FULL[1], FULL[2], { name = 77, kind = "available", cost = 5 } })
	W.secrets = { [77] = true }
	fire("TRAINER_UPDATE")
	advance(1)
	eq(#t.full.services, 3, "a hidden service: still partial")
	eq(#t.latest.services, 2, "the readable ones")
	W.secrets = nil
	alchemist({ FULL[1], FULL[2], { name = "Elixir", kind = "available", cost = 5, reqFails = true } })
	fire("TRAINER_UPDATE")
	advance(1)
	eq(#t.full.services, 3, "a requirement that cannot be read: still partial")
	eq(t.full.services[2].rank, 15, "the saved rank stays")
	alchemist({ FULL[1], FULL[2], { name = "Elixir", kind = "available", cost = 5, rank = 81 } })
	W.secrets = { [81] = true }
	fire("TRAINER_UPDATE")
	advance(1)
	eq(#t.full.services, 3, "a hidden rank: still partial")
	W.secrets = nil
	alchemist({})
	fire("TRAINER_UPDATE")
	advance(1)
	eq(#t.full.services, 3, "an empty list is not complete")
	alchemist({ FULL[1], FULL[2] })
	visit()
	eq(#t.full.services, 2, "a new complete list replaces it")
	eq(t.latest, nil, "and clears the partial one")
	restore()
end)

test("a trainer closed before the read, a class trainer, or the part off records nothing", function()
	local restore = trainerAPI()
	login({}, standardTeam("Haplo"))
	alchemist(FULL)
	fire("TRAINER_SHOW")
	fire("TRAINER_CLOSED")
	advance(1)
	eq((HaploBoxCharDB.trainers or {})[1215], nil, "closed first")
	alchemist(FULL)
	fire("TRAINER_SHOW")
	fire("TRAINER_CLOSED")
	W.trainer.npc = "Creature-0-1-2-3-1216-0000ABCD"
	fire("TRAINER_SHOW")
	advance(1)
	eq((HaploBoxCharDB.trainers or {})[1215], nil, "the first trainer's read is dropped")
	eq(#(HaploBoxCharDB.trainers or {})[1216].full.services, 3, "the new one is read for itself")
	HaploBoxCharDB.trainers = nil
	alchemist(FULL)
	fire("TRAINER_SHOW")
	W.trainer.npc = "Creature-0-1-2-3-1217-0000ABCD"
	advance(1)
	eq((HaploBoxCharDB.trainers or {})[1217], nil, "another NPC by the time of the read: nothing")
	eq((HaploBoxCharDB.trainers or {})[1215], nil, "and not under the first ID")
	alchemist(FULL)
	visit()
	alchemist({ FULL[1] })
	fire("TRAINER_UPDATE")
	W.trainer.npc = "Creature-0-1-2-3-1215-0000EEEE"
	advance(1)
	eq(#(HaploBoxCharDB.trainers or {})[1215].full.services, 3, "another trainer of the same kind by then: the read is dropped")
	eq((HaploBoxCharDB.trainers or {})[1215].latest, nil, "nothing partial either")
	W.trainer = { type = Enum.TrainerType.General, npc = "Creature-0-1-2-3-198-0000ABCD", services = FULL }
	visit()
	eq((HaploBoxCharDB.trainers or {})[198], nil, "class trainer")
	restore()
	restore = trainerAPI()
	login({ modules = { training = false } }, standardTeam("Haplo"))
	reloadUI(1)   -- a part switched off takes effect after a reload
	alchemist(FULL)
	visit()
	eq((HaploBoxCharDB.trainers or {})[1215], nil, "part off")
	restore()
end)

-- ---------------------------------------------------------------- this toon
local MAGE_KNOWN = { 1459, 5504, 116, 587, 2136, 133, 143, 5143, 205, 118, 1296017 }
local function known(ids)
	W.known = {}
	for _, id in ipairs(ids) do W.known[id] = true end
end
local function ids(list)
	local out = {}
	for _, s in ipairs(list or {}) do out[s.id] = true end
	return out
end

test("class spells: the next rank once the earlier one is known, the next levels, talents", function()
	HaploBoxCharDB = {}
	login({}, standardTeam("Haplo"))
	known(MAGE_KNOWN)
	local m = HB.Training.Mine()
	local now = ids(m.now.spells)
	eq(now[5505], true, "Conjure Water rank 2: rank 1 known")
	eq(now[122], true, "Frost Nova")
	eq(now[1459], nil, "known already")
	eq(ids(m.missing)[7300], true, "Frost Armor rank 2 without rank 1")
	eq(m.now.cost, 600, "cost of what can be learned now")
	eq(ids(m.soon[12])[604], true, "level 12 is coming")
	eq(m.soon[11], nil, "nothing at 11")
	eq(m.soon[14], nil, "only the next two levels")
	eq(ids(HB.Training.Mine(24).talent)[12505], true, "a talent spell waits for its talent")
	local at22 = HB.Training.Mine(22)
	eq(ids(at22.soon[24])[12505], nil, "not listed as coming without its talent")
	eq(ids(at22.talent)[12505], true, "but as needing it")
	eq(ids(at22.soon[24])[5145], true, "an ordinary spell at 24 still comes")
	W.known = nil
end)

test("a later rank known counts the earlier one as known; faction and race come from the character", function()
	HaploBoxCharDB = {}
	W.class = "WARRIOR"
	login({}, standardTeam("Haplo"))
	known({ 5242 })   -- Battle Shout rank 2
	eq(ids(HB.Training.Mine(1).now.spells)[6673], nil, "rank 1 is not offered")
	W.class, W.faction = "MAGE", "Horde"
	known(MAGE_KNOWN)
	local now = ids(HB.Training.Mine(20).now.spells)
	eq(now[3563], true, "Teleport: Undercity")
	eq(now[3561], nil, "not Stormwind")
	W.class, W.faction, W.known = nil, nil, nil
end)

test("recipes: what a trainer last listed as available; newest sighting wins, used over available", function()
	HaploBoxCharDB = { trainers = {
		[1215] = { name = "Mallory", full = { at = 100, services = {
			{ name = "Elixir", kind = "available", cost = 100, skill = "Alchemy" },
			{ name = "Swiftness Potion", kind = "unavailable", cost = 1500, level = 5, skill = "Alchemy", rank = 1 },
			{ name = "Minor Healing Potion", kind = "available", cost = 50, skill = "Alchemy" },
			{ name = "Rage Potion", kind = "available", cost = 70, skill = "Alchemy" },
		} } },
		[1216] = { name = "Kray", full = { at = 200, services = {
			{ name = "Minor Healing Potion", kind = "used", cost = 50, skill = "Alchemy" },
			{ name = "Elixir", kind = "available", cost = 100, skill = "Alchemy" },
		} }, latest = { at = 50, partial = true, services = {
			{ name = "Rage Potion", kind = "used", cost = 70, skill = "Alchemy" },
		} } },
	} }
	login({}, standardTeam("Haplo"))
	local r = HB.Training.Recipes()
	eq(#r.now, 2, "Elixir once and Rage Potion")
	eq(r.now[1].name, "Elixir", "Elixir")
	eq(r.now[1].trainer, "Kray", "seen last at Kray")
	eq(r.now[2].name, "Rage Potion", "Rage Potion")
	eq(#r.later, 1, "an unavailable one stays later even when level and rank are met")
	eq(r.cost, 170, "cost")
	HaploBoxCharDB.trainers[1216].latest.at = 100
	eq(#HB.Training.Recipes().now, 1, "used and available at the same second: used wins")
	HaploBoxCharDB.trainers = { [1217] = { name = "Ott", latest = { at = 10, partial = true, services = {
		{ name = "Elixir", kind = "available", cost = 100, skill = "Alchemy" } } } } }
	eq(#HB.Training.Recipes().now, 1, "a trainer seen only partly still counts")
	eq(HB.Training.Recipes().cost, 100, "with its cost")
end)

test("/hb training lists it; a level up says how many spells and their cost", function()
	HaploBoxCharDB = {}
	login({}, standardTeam("Haplo"))
	known(MAGE_KNOWN)
	local cost = HB.FormatMoney(600):gsub("%p", "%%%0")
	SlashCmdList.HAPLOBOX("training")
	eq(printedMatching("class spells now %(" .. cost .. "%)"), 1, "now with cost")
	eq(printedMatching("at level 12:"), 1, "next levels")
	eq(printedMatching("more need an earlier rank first"), 1, "missing ranks")
	fire("PLAYER_LEVEL_UP", 10)
	eq(printedMatching("Training: 2 class spells to learn now %(" .. cost .. "%)"), 1, "level-up line")
	W.printed = {}
	HB.db.trainingNotice = false
	fire("PLAYER_LEVEL_UP", 10)
	eq(printedMatching("Training:"), 0, "notice off")
	W.known = nil
end)

-- ---------------------------------------------------------------- the team
local function S(spells, recipes, cost)
	return "S|10|5|20|0|100|8|16||||||" .. (spells or "") .. "|" .. (recipes or "") .. "|" .. (cost or "")
end

local function asLeader()
	HaploBoxCharDB = {}
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
end

local function tooltipLine(name, unit)
	local lines = {}
	local tip = GameTooltip
	tip.GetUnit = function() return name, unit end
	tip.lines = {}
	for _, fn in ipairs(W.tipPostCalls and W.tipPostCalls[Enum.TooltipDataType.Unit] or {}) do fn(tip) end
	for _, l in ipairs(tip.lines) do if l:find("^Training: ") then lines[#lines + 1] = l end end
	return lines[1]
end

test("the leader lists each toon's spells, recipes and cost, also on its tooltip", function()
	asLeader()
	addon("Elya", S(3, 2, 12000))
	addon("Nyra", S())
	SlashCmdList.HAPLOBOX("training")
	eq(printedMatching("Elya: 3 spells, 2 recipes, " .. HB.FormatMoney(12000):gsub("%p", "%%%0")), 1, "Elya")
	eq(printedMatching("Nyra: unknown"), 1, "Nyra sent none")
	eq(tooltipLine("Elya", "party1"), "Training: 3 spells, 2 recipes, " .. HB.FormatMoney(12000), "tooltip")
	eq(tooltipLine("Nyra", "party2"), nil, "no line when unknown")
	W.secrets = { [83] = true }
	eq(tooltipLine("Elya", 83), nil, "a hidden unit token")
	W.secrets = nil
	addon("Elya", S(1.5, 2, -1))
	eq(HB.stats.elya.tspells, nil, "a fraction refused")
	eq(HB.stats.elya.tcost, nil, "a negative cost refused")
end)

test("a toon that leaves and rejoins is unknown until it reports again", function()
	asLeader()
	addon("Elya", S(3, 2, 12000))
	party("Nyra")
	fire("GROUP_ROSTER_UPDATE")
	W.printed = {}
	SlashCmdList.HAPLOBOX("training")
	eq(printedMatching("Elya:"), 0, "gone: not listed")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	W.printed = {}
	SlashCmdList.HAPLOBOX("training")
	eq(printedMatching("Elya: unknown"), 1, "back without a report: unknown")
	eq(HB.stats.elya.lvl, 10, "its other stats stay")
	addon("Elya", S(1, 0, 100))
	W.printed = {}
	SlashCmdList.HAPLOBOX("training")
	eq(printedMatching("Elya: 1 spell, 0 recipes"), 1, "a fresh report")
end)

test("a follower sees no team training line", function()
	HaploBoxCharDB = {}
	W.me = "Nyra"
	party("Haplo", "Elya")
	login({}, standardTeam("Haplo"))
	addon("Elya", S(3, 2, 12000))
	eq(tooltipLine("Elya", "party2"), nil, "not the leader")
	W.me = nil
end)

local function sentCounts()
	local s = sentMatching("^S|")
	local msg = s[#s] and s[#s].msg or ""
	return msg:match("^S|" .. ("[^|]*|"):rep(12) .. "([^|]*)|([^|]*)|([^|]*)|[^|]*|[^|]*|[^|]*$")
end

test("a toon's stats carry its counts; bag changes do not work them out again", function()
	HaploBoxCharDB = {}
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({}, standardTeam("Haplo"))
	known(MAGE_KNOWN)
	fire("SPELLS_CHANGED")
	advance(2)
	W.sent = {}
	addon("Haplo", "F|?")
	advance(1.5)
	local spells, recipes, cost = sentCounts()
	eq(spells, "2", "two spells now, sent")
	eq(recipes, "0", "no recipes")
	eq(cost, "600", "their cost")
	local reads = 0
	local original = HB.Training.Spells
	HB.Training.Spells = function(...) reads = reads + 1 return original(...) end
	fire("BAG_UPDATE", 0)
	advance(2)
	eq(reads, 0, "a bag change reads no spell table")
	HB.Training.Spells = spells
	W.known, W.me = nil, nil
end)

test("with the part off the counts go out empty", function()
	HaploBoxCharDB = {}
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { training = false } }, standardTeam("Haplo"))
	reloadUI(1)
	W.sent = {}
	addon("Haplo", "F|?")
	advance(1.5)
	local spells, recipes, cost = sentCounts()
	eq(spells, "", "unknown")
	eq(recipes, "", "unknown")
	eq(cost, "", "unknown")
	W.me = nil
end)
