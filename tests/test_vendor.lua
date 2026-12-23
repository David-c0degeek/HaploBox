-- Vendor, summon and trainer.

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	W.money = opts.money or 1000000
	W.slots = opts.slots or {}
	W.used, W.repaired, W.summoned, W.bought = {}, {}, 0, {}
	-- W.quest["0:1"]: the slot's quest answer; W.sets["0:1"]: in an equipment set;
	-- W.classes[id]: an item's class (false: not readable)
	W.quest, W.sets, W.classes = {}, {}, {}
	C_Container = {
		GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
		GetContainerItemInfo = function(bag, slot) return W.slots[bag .. ":" .. slot] end,
		GetContainerItemQuestInfo = function(bag, slot)
			local q = W.quest[bag .. ":" .. slot]
			if q == nil then return { isQuestItem = false, isActive = false } end
			return q
		end,
		GetContainerItemEquipmentSetInfo = function(bag, slot) return W.sets[bag .. ":" .. slot] == true, "" end,
		UseContainerItem = function(bag, slot)
			table.insert(W.used, bag .. ":" .. slot)
			if not W.refuse then W.slots[bag .. ":" .. slot] = nil end   -- the vendor takes it
		end,
	}
	Enum.BagIndex = { Backpack = 0 }
	C_Item = C_Item or {}
	C_Item.GetItemInfo = function(id)
		local class = W.classes[id]
		if class == nil then class = 15 end
		return "item" .. id, nil, 0, 1, 1, nil, nil, 1, nil, 1, 25 * id, class or nil
	end
	CanMerchantRepair = function() return opts.repairs ~= false end
	W.cost = opts.cost or 500   -- what a repair costs now; a test lowers it as the game would
	GetRepairAllCost = function() return W.cost, W.cost > 0 end
	RepairAllItems = function(guild) table.insert(W.repaired, guild and "guild" or "own") end
	CanGuildBankRepair = function() return opts.guild == true end
	GetGuildBankWithdrawMoney = function() return opts.withdraw or -1 end
	GetGuildBankMoney = function() return opts.bank or 100000 end
	IsShiftKeyDown = function() return W.shift == true end
	db = db or {}
	if db.modules == nil then db.modules = { vendor = true } end
	login(db, standardTeam("Haplo"))
end

local function grey(id, extra)
	local t = { itemID = id, quality = 0, stackCount = 1 }
	for k, v in pairs(extra or {}) do t[k] = v end
	return t
end

test("switched off (the default): nothing sold or repaired", function()
	start({ modules = {} }, { slots = { ["0:1"] = grey(11) } })
	eq(HB.GetModule("vendor").enabled, false, "off by default")
	fire("MERCHANT_SHOW")
	advance(2)
	eq(#W.used, 0, "nothing sold")
	eq(#W.repaired, 0, "nothing repaired")
end)

test("at a vendor: grey items sold one by one, kept ones and worthless ones stay; repaired", function()
	start({ vendorKeep = "12, 99" }, { slots = {
		["0:1"] = grey(11), ["0:2"] = grey(12), ["0:3"] = grey(13, { hasNoValue = true }),
		["0:4"] = { itemID = 14, quality = 2, stackCount = 1 }, ["0:5"] = grey(15, { stackCount = 2 }) } })
	fire("MERCHANT_SHOW")
	eq(W.repaired[1], "own", "repaired with own money")
	eq(#W.used, 1, "one item at a time")
	advance(1)
	eq(table.concat(W.used, " "), "0:1 0:5", "the grey ones with a price, not the kept or worthless or green ones")
	assert(W.printed[#W.printed]:find("sold 2 grey items"), W.printed[#W.printed])
end)

test("Shift held: nothing sold or repaired", function()
	start(nil, { slots = { ["0:1"] = grey(11) } })
	W.shift = true
	fire("MERCHANT_SHOW")
	advance(1)
	eq(#W.used, 0, "nothing sold")
	eq(#W.repaired, 0, "nothing repaired")
end)

test("closing the vendor or an error stops selling", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12), ["0:3"] = grey(13) } })
	fire("MERCHANT_SHOW")
	fire("MERCHANT_CLOSED")
	advance(1)
	eq(#W.used, 1, "stopped when closed")
	fire("MERCHANT_SHOW")
	fire("UI_ERROR_MESSAGE", 1, "error")
	advance(1)
	eq(#W.used, 2, "stopped on an error")
end)

test("repair: guild funds first when allowed and enough, else own money, else a message", function()
	start(nil, { guild = true, withdraw = 1000 })
	fire("MERCHANT_SHOW")
	eq(W.repaired[1], "guild", "guild funds")
	start(nil, { guild = true, withdraw = 0 })
	fire("MERCHANT_SHOW")
	eq(W.repaired[1], "own", "nothing allowed: own money")
	start(nil, { guild = true, bank = 0 })
	fire("MERCHANT_SHOW")
	eq(W.repaired[1], "own", "an empty guild bank: own money")
	start(nil, { guild = true, withdraw = 300, money = 100 })
	fire("MERCHANT_SHOW")
	eq(#W.repaired, 0, "own money short of the difference: nothing, as without a guild")
	assert(W.printed[#W.printed]:find("not enough money"), W.printed[#W.printed])
	start({ vendorGuildRepair = false }, { guild = true })
	fire("MERCHANT_SHOW")
	eq(W.repaired[1], "own", "guild switched off")
	start(nil, { money = 10 })
	fire("MERCHANT_SHOW")
	eq(#W.repaired, 0, "too poor")
	assert(W.printed[#W.printed]:find("not enough money"), W.printed[#W.printed])
	start(nil, { repairs = false })
	fire("MERCHANT_SHOW")
	eq(#W.repaired, 0, "a vendor that does not repair")
end)

local function summonGame(can)
	W.canTeleport = can
	C_SummonInfo = { GetSummonConfirmTimeLeft = function() return W.summonLeft or 60 end,
		ConfirmSummon = function() W.summoned = W.summoned + 1 end }
	PlayerCanTeleport = function() return W.canTeleport end
	UnitAffectingCombat = function() return W.combat == true end
end

test("summon: off by default", function()
	start()
	summonGame(true)
	fire("CONFIRM_SUMMON")
	eq(W.summoned, 0, "not accepted")
end)

test("summon: accepted out of combat; in combat it waits until combat ends", function()
	start({ autoSummon = true })
	summonGame(true)
	fire("CONFIRM_SUMMON")
	eq(W.summoned, 1, "accepted")
	start({ autoSummon = true }, { combat = true })
	summonGame(true)
	fire("CONFIRM_SUMMON")
	eq(W.summoned, 0, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.summoned, 1, "after combat")
end)

test("summon: unable to teleport, it is asked again until able", function()
	start({ autoSummon = true })
	summonGame(false)
	fire("CONFIRM_SUMMON")
	eq(W.summoned, 0, "unable to teleport")
	advance(3)
	eq(W.summoned, 0, "still unable")
	W.canTeleport = true
	advance(1)
	eq(W.summoned, 1, "accepted once able")
end)

test("summon: one that ran out is not accepted later", function()
	start({ autoSummon = true })
	summonGame(false)
	fire("CONFIRM_SUMMON")
	W.summonLeft = 0
	W.canTeleport = true
	advance(5)
	eq(W.summoned, 0, "nothing")
end)

test("train all: every available skill you can afford", function()
	start(nil, { money = 250 })
	local services = { { "a", "available", 100 }, { "b", "used", 10 }, { "c", "unavailable", 10 }, { "d", "available", 100 }, { "e", "available", 100 } }
	GetNumTrainerServices = function() return #services end
	GetTrainerServiceInfo = function(i) return services[i][1], services[i][2] end
	GetTrainerServiceCost = function(i) return services[i][3] end
	BuyTrainerService = function(i) table.insert(W.bought, i) end
	ClassTrainerFrame = CreateFrame("Frame", "ClassTrainerFrame")
	ClassTrainerTrainButton = CreateFrame("Button", "ClassTrainerTrainButton")
	fire("TRAINER_SHOW")
	local found = HB.Test.TrainButton()
	assert(found, "a Train all button")
	found.scripts.OnClick(found)
	eq(table.concat(W.bought, " "), "1 4", "the available ones within the money")
	HB.SetOption("trainAll", false)
	fire("TRAINER_SHOW")
	eq(found:IsShown(), false, "switched off: hidden")
end)

local function trainer(services, kind)
	GetNumTrainerServices = function() return #services end
	GetTrainerServiceInfo = function(i) return services[i][1], services[i][2] end
	GetTrainerServiceCost = function(i) return services[i][3], services[i][4] end
	BuyTrainerService = function(i) table.insert(W.bought, i) end
	Enum.TrainerType = { General = 0, Tradeskills = 2, Pet = 3 }
	C_Trainer = { GetTrainerType = function() return kind or 0 end }
	ClassTrainerFrame = CreateFrame("Frame", "ClassTrainerFrame")
	ClassTrainerTrainButton = CreateFrame("Button", "ClassTrainerTrainButton")
	fire("TRAINER_SHOW")
	return HB.Test.TrainButton()
end
local function printed(text)
	for _, l in ipairs(W.printed) do if l:find(text, 1, true) then return true end end
end

test("train all leaves a new profession to the game's own button, which asks first", function()
	start(nil, { money = 1000 })
	local b = trainer({ { "Mining", "available", 10, true }, { "Smelt Copper", "available", 10, false }, { "Smelt Tin", "available", 10 } }, 2)
	b.scripts.OnClick(b)
	eq(table.concat(W.bought, " "), "2 3", "the profession itself is not bought; its recipes are")
	assert(printed("learned 2 skills for"), "what was learned")
	assert(printed("1 left to the Train button"), "what was left, and why it is safe to press")
end)

test("train all leaves a line whose cost or profession mark cannot be read", function()
	start(nil, { money = 1000 })
	local hidden = {}
	W.secrets = { [hidden] = true }
	local b = trainer({ { "a", "available", nil }, { "b", "available", hidden }, { "c", "available", 10, hidden }, { "d", "available", 10 } })
	b.scripts.OnClick(b)
	eq(table.concat(W.bought, " "), "4", "only the line that reads whole")
	assert(printed("3 left to the Train button"), "the rest are counted")
end)

test("train all does nothing at a pet trainer, where lines cost no money, and its button is hidden", function()
	start(nil, { money = 1000 })
	local b = trainer({ { "Growl 2", "available", 0 } }, 3)
	eq(b:IsShown(), false, "no button at a pet trainer")
	b.scripts.OnClick(b)
	eq(#W.bought, 0, "nothing bought")
	trainer({ { "x", "available", 5 } }, 0)
	eq(b:IsShown(), true, "back at another trainer")
end)

test("a slot that changed before its turn is left alone", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12) } })
	fire("MERCHANT_SHOW")
	W.slots["0:2"] = grey(77)   -- another grey item moved into the slot
	advance(1)
	eq(table.concat(W.used, " "), "0:1", "only the first one sold")
end)

test("a queued item that is no longer grey is left alone", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12) } })
	fire("MERCHANT_SHOW")
	W.slots["0:2"] = { itemID = 12, quality = 4, stackCount = 1 }   -- the same id, no longer grey
	advance(1)
	eq(table.concat(W.used, " "), "0:1", "not grey any more: left alone")
	assert(W.printed[#W.printed]:find("sold 1 grey item for"), W.printed[#W.printed])
end)

test("closing and opening the vendor again quickly sells each item once", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12), ["0:3"] = grey(13), ["0:4"] = grey(14) } })
	fire("MERCHANT_SHOW")
	fire("MERCHANT_CLOSED")
	fire("MERCHANT_SHOW")
	eq(table.concat(W.used, " "), "0:1 0:2", "one sale each time it opened")
	advance(0.2)
	eq(table.concat(W.used, " "), "0:1 0:2 0:3", "one more at the first tick, not two")
end)

test("a sale the vendor does not take is not counted", function()
	start(nil, { slots = { ["0:1"] = grey(11) } })
	W.refuse = true
	fire("MERCHANT_SHOW")
	advance(1)
	eq(#W.used, 1, "asked once")
	for _, line in ipairs(W.printed) do assert(not line:find("sold"), line) end
end)

test("after a sale the vendor does not take, the next item is not asked", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12) } })
	W.refuse = true
	fire("MERCHANT_SHOW")
	advance(1)
	eq(table.concat(W.used, " "), "0:1", "the next one is not asked after a refusal")
end)

test("selling switched off while selling stops before the next item", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12) } })
	fire("MERCHANT_SHOW")
	HB.SetOption("vendorSell", false)
	advance(1)
	eq(table.concat(W.used, " "), "0:1", "stopped")
end)

test("a grey that is a quest item, starts a quest or is in an equipment set is never sold", function()
	local slots = {}
	for i = 1, 9 do slots["0:" .. i] = grey(10 + i) end
	start(nil, { slots = slots })
	W.quest["0:1"] = { isQuestItem = true, isActive = false }
	W.quest["0:2"] = { isQuestItem = false, isActive = false, questID = 77 }
	W.sets["0:3"] = true
	W.classes[14] = 12                                   -- the quest class, its flags clean
	W.classes[15] = false                                -- its class cannot be read
	W.quest["0:6"] = W.secret()                          -- the answer is hidden
	W.quest["0:7"] = { isQuestItem = W.secret(), isActive = false }
	W.quest["0:8"] = { isQuestItem = false, isActive = false, questID = W.secret() }
	fire("MERCHANT_SHOW")
	advance(3)
	eq(table.concat(W.used, " "), "0:9", "only the plain grey one")
	eq(#W.reported, 0, "nothing hidden was read")
	assert(W.printed[#W.printed]:find("sold 1 grey item for"), W.printed[#W.printed])
	W.secrets = nil
end)

test("a grey whose quest or set answer the game does not give is not sold", function()
	start(nil, { slots = { ["0:1"] = grey(11) } })
	C_Container.GetContainerItemEquipmentSetInfo = nil
	fire("MERCHANT_SHOW")
	advance(1)
	eq(#W.used, 0, "no set answer: left alone")
	start(nil, { slots = { ["0:1"] = grey(11) } })
	C_Container.GetContainerItemQuestInfo = function() error("no answer") end
	fire("MERCHANT_SHOW")
	advance(1)
	eq(#W.used, 0, "no quest answer: left alone")
end)

test("a queued grey that joins an equipment set before its turn is left alone", function()
	start(nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12), ["0:3"] = grey(13) } })
	fire("MERCHANT_SHOW")
	W.sets["0:2"] = true
	advance(1)
	eq(table.concat(W.used, " "), "0:1 0:3", "the one now in a set stays, the next still sells")
end)

-- a vendor where the guild may pay 300 of a 500 repair; left: what the repair costs after
-- the guild call
local function partRepair(left, db, opts)
	opts = opts or {}
	opts.guild, opts.withdraw = true, 300
	start(db, opts)
	fire("MERCHANT_SHOW")
	eq(table.concat(W.repaired, " "), "guild", "the guild's part first")
	assert(printedMatching("repair: guild funds first") > 0, "said, without claiming who paid what")
	W.cost = left
end

test("guild funds that cover part: the guild first, then one look that pays the rest from own money", function()
	partRepair(200)
	advance(0.4)
	eq(#W.repaired, 1, "not before the look")
	advance(0.2)
	eq(table.concat(W.repaired, " "), "guild own", "the rest from own money")
	assert(W.printed[#W.printed]:find("the rest, .+, from your own money"), W.printed[#W.printed])
	W.cost = 100
	advance(5)
	eq(#W.repaired, 2, "one look only")
end)

test("the look after a part repair pays nothing when nothing is left, the cost is unchanged or more than the own share", function()
	partRepair(0)
	advance(1)
	eq(#W.repaired, 1, "nothing left: the game settled it")
	partRepair(500)
	advance(1)
	eq(#W.repaired, 1, "unchanged cost: no payment")
	assert(W.printed[#W.printed]:find("still to repair"), W.printed[#W.printed])
	partRepair(250)
	advance(1)
	eq(#W.repaired, 1, "lower, but more than the 200 accepted: no payment")
	assert(W.printed[#W.printed]:find("still to repair"), W.printed[#W.printed])
	partRepair(200)
	W.money = 50
	advance(1)
	eq(#W.repaired, 1, "own money gone meanwhile: no payment")
	assert(W.printed[#W.printed]:find("not enough money"), W.printed[#W.printed])
end)

test("the look after a part repair belongs to its vendor visit and to the Repair switch", function()
	partRepair(200)
	fire("MERCHANT_CLOSED")
	W.shift = true
	fire("MERCHANT_SHOW")   -- the next vendor, Shift held: nothing is to be paid there
	advance(1)
	eq(#W.repaired, 1, "closed and opened again: the look is dropped")
	W.shift = nil
	partRepair(200)
	HB.SetOption("vendorRepair", false)
	advance(1)
	eq(#W.repaired, 1, "Repair switched off before the look: nothing")
	partRepair(200)
	CanMerchantRepair = function() return false end
	advance(1)
	eq(#W.repaired, 1, "no vendor that repairs any more: nothing")
end)

test("selling greys at the same vendor does not drop the look", function()
	partRepair(200, nil, { slots = { ["0:1"] = grey(11), ["0:2"] = grey(12) } })
	advance(1)
	eq(table.concat(W.repaired, " "), "guild own", "the rest still paid")
	eq(table.concat(W.used, " "), "0:1 0:2", "and the greys sold")
end)
