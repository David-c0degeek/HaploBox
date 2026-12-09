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
	local t = HB.Training.Trainers()[1215]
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
	local t = HB.Training.Trainers()[1215]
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
	eq(HB.Training.Trainers()[1215], nil, "closed first")
	alchemist(FULL)
	fire("TRAINER_SHOW")
	fire("TRAINER_CLOSED")
	W.trainer.npc = "Creature-0-1-2-3-1216-0000ABCD"
	fire("TRAINER_SHOW")
	advance(1)
	eq(HB.Training.Trainers()[1215], nil, "the first trainer's read is dropped")
	eq(#HB.Training.Trainers()[1216].full.services, 3, "the new one is read for itself")
	HaploBoxCharDB.trainers = nil
	alchemist(FULL)
	fire("TRAINER_SHOW")
	W.trainer.npc = "Creature-0-1-2-3-1217-0000ABCD"
	advance(1)
	eq(HB.Training.Trainers()[1217], nil, "another NPC by the time of the read: nothing")
	eq(HB.Training.Trainers()[1215], nil, "and not under the first ID")
	alchemist(FULL)
	visit()
	alchemist({ FULL[1] })
	fire("TRAINER_UPDATE")
	W.trainer.npc = "Creature-0-1-2-3-1215-0000EEEE"
	advance(1)
	eq(#HB.Training.Trainers()[1215].full.services, 3, "another trainer of the same kind by then: the read is dropped")
	eq(HB.Training.Trainers()[1215].latest, nil, "nothing partial either")
	W.trainer = { type = Enum.TrainerType.General, npc = "Creature-0-1-2-3-198-0000ABCD", services = FULL }
	visit()
	eq(HB.Training.Trainers()[198], nil, "class trainer")
	restore()
	restore = trainerAPI()
	login({ modules = { training = false } }, standardTeam("Haplo"))
	reloadUI(1)   -- a part switched off takes effect after a reload
	alchemist(FULL)
	visit()
	eq(HB.Training.Trainers()[1215], nil, "part off")
	restore()
end)
