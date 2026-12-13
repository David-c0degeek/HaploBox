-- Own windows: the trainer as HaploBox's window, opened by the game's interaction.

-- W.tr: the trainer. services[i] = { name, kind, icon, req, sub, cat, cost, prof, skill = { name, rank, met },
-- abilities = { { name, met } } }; step (the step entry's index), selection, filters, type, categorize,
-- tradeskill, rank = { rank, max, modifier }, points = { total, used }.
local function trainerGame(o)
	o = o or {}
	W.tr = {
		services = o.services or {
			{ name = "Fireball", kind = "available", icon = 1, req = 10, sub = "Rank 2", cat = "Fire", cost = 500 },
			{ name = "Frostbolt", kind = "unavailable", icon = 2, req = 70, sub = "Rank 3", cat = "Frost", cost = 900,
				skill = { "Frost", 50, false }, abilities = { { "Frostbolt (Rank 2)", true }, { "Ice Lance", false } } },
			{ name = "Arcane Intellect", kind = "used", icon = 3, req = 1, sub = "", cat = "", cost = 100 },
			{ name = "Blizzard", kind = "available", icon = 4, req = 20, sub = "", cat = "Frost", cost = 5000 },
			{ name = "Scorch", kind = "available", icon = 5, req = 1, sub = "", cat = "Fire", cost = 200 },
		},
		step = o.step, selection = 0, filters = { available = true, unavailable = true, used = false },
		type = o.type or Enum.TrainerType.General, categorize = o.categorize ~= false, tradeskill = o.tradeskill,
		rank = o.rank or { 0, 0, 0 }, points = o.points or { 0, 0 },
	}
	W.calls, W.interactions, W.money, W.levels = {}, {}, o.money or 1000, { player = 30, pet = 20 }
	local function svc(i) return W.tr.services[i] end
	GetNumTrainerServices = function() return #W.tr.services end
	GetTrainerServiceInfo = function(i) local s = svc(i) if s then return s.name, s.kind, s.icon, s.req, s.sub, s.cat end end
	GetTrainerServiceSkillReq = function(i) local k = svc(i).skill if k then return k[1], k[2], k[3] end end
	GetTrainerServiceNumAbilityReq = function(i) return #(svc(i).abilities or {}) end
	GetTrainerServiceAbilityReq = function(i, n) local a = svc(i).abilities[n] return a[1], a[2] end
	GetTrainerServiceCost = function(i) return svc(i).cost or 0, svc(i).prof end
	GetTrainerServiceStepIndex = function() return W.tr.step end
	SelectTrainerService = function(i) W.tr.selection = i end
	GetTrainerSelectionIndex = function() return W.tr.selection end
	BuyTrainerService = function(i) W.calls[#W.calls + 1] = "buy " .. i end
	IsTradeskillTrainer = function() return W.tr.tradeskill end
	GetTrainerServiceSkillLine = function() return "Mining" end
	GetProfessions = function() return (W.profs or {})[1], (W.profs or {})[2] end
	GetTrainerServiceTypeFilter = function(f) return W.tr.filters[f] end
	SetTrainerServiceTypeFilter = function(f, v) W.calls[#W.calls + 1] = "filter " .. f .. " " .. tostring(v) W.tr.filters[f] = v end
	GetTrainerTradeskillRankValues = function() return W.tr.rank[1], W.tr.rank[2], W.tr.rank[3] end
	C_Trainer = { GetTrainerType = function() return W.tr.type end, GetCategorizeTrainerUI = function() return W.tr.categorize end,
		SetCategorizeTrainerUI = function(v) W.tr.categorize = v end }
	C_PetInfo = C_PetInfo or {}
	C_PetInfo.GetPetTrainingPoints = function() return W.tr.points[1], W.tr.points[2] end
	UnitLevel = function(u) return W.levels[u] or 1 end
	local unitName = UnitName
	UnitName = function(u) if u == "npc" then return "Trainer Bob" elseif u == "pet" then return "Fluffy" end return unitName(u) end
	GetMoney = function() return W.money end
	CloseTrainer = function() W.calls[#W.calls + 1] = "close" end
	RegisterPlayerInteraction = function(t, info) W.calls[#W.calls + 1] = "register " .. t .. " " .. info.frame W.interactions[t] = info end
	GameEvent = { UnregisterInternalEvent = function(e) W.calls[#W.calls + 1] = "unroute " .. e end }
	GameTooltip.SetTrainerService = function(_, i) W.tipService = i end
	PlaySound = function(s) W.sound = s end
	UNKNOWN, PARENS_TEMPLATE, PLAYER_LIST_DELIMITER, REQUIRES_LABEL = "Unknown", "(%s)", ", ", "Requires"
	TRAINER_REQ_LEVEL, TRAINER_REQ_LEVEL_RED = "Level %d", "|cffff2020Level %d|r"
	TRAINER_REQ_SKILL_RANK, TRAINER_REQ_SKILL_RANK_RED = "%s (%d)", "|cffff2020%s (%d)|r"
	TRAINER_REQ_ABILITY, TRAINER_REQ_ABILITY_RED = "%s", "|cffff2020%s|r"
	ITEM_SPELL_KNOWN, TRAINING_POINTS_ABBREV, TRAINING_POINTS = "Already known", "%s TP", "Training Points: %d"
	AVAILABLE, UNAVAILABLE, USED, FILTERS, SETTINGS, CATEGORIZE = "Available", "Unavailable", "Used", "Filters", "Settings", "Categorize"
	TRAIN, TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS = "Train", "Two professions already"
	PROFESSION_CONFIRMATION1, PROFESSION_CONFIRMATION2 = "Learn %s?", "Learn %s as your second?"
	TRADESKILL_RANK, TRADESKILL_RANK_WITH_MODIFIER = "%d/%d", "%d (+%d)/%d"
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
	RED_FONT_COLOR, DARKYELLOW_FONT_COLOR, GREEN_FONT_COLOR = color(1, 0, 0), color(1, 0.8, 0), color(0, 1, 0)
end

local function start(o, db)
	trainerGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owTrainer == nil then db.owTrainer = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("trainer") end
local function ui() return HB.Test.Trainer() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
-- the list's height, which the stubs do not work out from its anchors: every row in view
local function managerShow()
	W.interactions[Enum.PlayerInteractionType.Trainer].showFunc()
	ui().list:SetHeight(1000)
	ui().list:SetNodes(ui().list.nodes)
end
local function managerHide() W.interactions[Enum.PlayerInteractionType.Trainer].hideFunc() end
-- the rows shown, top to bottom: a category's name, or an entry's index
local function rows()
	local out = {}
	for _, item in ipairs(ui().list.flat) do out[#out + 1] = item.node.service and tostring(item.node.key) or item.node.name end
	return table.concat(out, " ")
end
local function rowOf(i)
	for _, r in ipairs(ui().list.rows) do if shown(r) and r.node and r.node.key == i then return r end end
end

test("trainer: off (the default): the game's routes stay", function()
	trainerGame()
	login({ modules = { ownwindows = true } })
	eq(calls(), "", "nothing registered or unrouted")
	eq(ours(), nil, "ours never built")
end)

test("trainer: on at login: ours takes both of the game's routes", function()
	start()
	eq(calls(), "register 7 HaploBoxOwnTrainerWindow|unroute TRAINER_SHOW", "the manager's entry and the internal event")
	managerShow()
	eq(shown(ours()), true, "the manager's show opens ours")
	eq(W.sound, SOUNDKIT.IG_CHARACTER_INFO_OPEN, "with the game's sound")
	fire("TRAINER_SHOW")
	eq(shown(ours()), true, "the event as well: still one window")
	managerHide()
	eq(shown(ours()), false, "the manager's hide closes it")
	eq(calls():find("close", 1, true), nil, "the game ended the session: not ended again")
	fire("TRAINER_SHOW")
	eq(shown(ours()), true, "the event alone opens ours")
	fire("TRAINER_CLOSED")
	eq(shown(ours()), false, "TRAINER_CLOSED closes it")
end)

test("trainer: closing ours ends the game's session once", function()
	start()
	managerShow()
	W.calls = {}
	ours():Hide()
	eq(calls(), "close", "CloseTrainer")
	fire("TRAINER_CLOSED")
	managerHide()
	eq(calls(), "close", "a late close from the game: nothing more")
	eq(shown(ours()), false, "and no reopening")
end)

test("trainer: the switch applies after a reload, both ways", function()
	trainerGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	HB.SetOption("owTrainer", true)
	eq(calls(), "", "switched on mid-session: the game's live routes stay")
	fire("TRAINER_SHOW")
	eq(ours(), nil, "ours does not open")
end)

test("trainer: switched off mid-session, ours still serves until a reload", function()
	start()
	HB.SetOption("owTrainer", false)
	managerShow()
	eq(shown(ours()), true, "ours still opens")
end)

test("trainer: the list in the game's order, with categories", function()
	start()
	managerShow()
	eq(ui().header:GetText(), "Trainer Bob", "the trainer's name")
	eq(rows(), "Fire 1 5 Frost 2 4 3", "categories by name first, entries by index, the uncategorised last")
	local r = rowOf(2)
	eq(r.name:GetText(), "Frostbolt (Rank 3)", "name and rank")
	eq(r.requires:GetText(), "Requires |cffff2020Level 70|r, |cffff2020Frost (50)|r, Frostbolt (Rank 2), |cffff2020Ice Lance|r", "the game's requirement line")
	eq(r.icon.desaturated, true, "unavailable: grey icon")
	eq(rowOf(3).requires:GetText(), "Already known", "used")
	eq(rowOf(3).cost:GetText(), "", "no cost when known")
	eq(rowOf(4).cost.textColor and rowOf(4).cost.textColor[1], 1, "Blizzard costs more than the player has: red")
	eq(rowOf(4).cost.textColor[2], 0, "red")
	rowOf(1).scripts.OnEnter(rowOf(1))
	eq(W.tipService, 1, "the game's trainer tooltip")
	local cat = ui().list.rows[1]
	cat.scripts.OnClick(cat)
	eq(rows(), "Fire Frost 2 4 3", "a category collapses")
	W.tr.categorize = false
	fire("TRAINER_UPDATE")
	eq(rows(), "1 2 3 4 5", "no categories: by index")
end)

test("trainer: the nearest learnable entry is chosen on opening; Train buys it", function()
	start()
	managerShow()
	eq(W.tr.selection, 1, "Fireball, the first learnable in list order")
	eq(rowOf(1).selected.shown, true, "marked")
	eq(ui().train:IsEnabled(), true, "Train on")
	ui().train.scripts.OnClick(ui().train)
	eq(calls():match("buy %d+$"), "buy 1", "bought")
	rowOf(4).scripts.OnClick(rowOf(4))
	eq(W.tr.selection, 4, "a click selects")
	eq(ui().train:IsEnabled(), false, "too dear: Train off")
	eq(ui().train.why, nil, "and no reason shown (the game's has none)")
	rowOf(2).scripts.OnClick(rowOf(2))
	eq(ui().train:IsEnabled(), false, "unavailable: off")
end)

test("trainer: a profession asks first, and buys only what it asked about", function()
	start({ tradeskill = true, services = {
		{ name = "Mining", kind = "available", icon = 1, req = 1, sub = "", cat = "", cost = 10, prof = true },
		{ name = "Smelting", kind = "available", icon = 2, req = 1, sub = "", cat = "", cost = 10 },
	} })
	managerShow()
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	eq(calls():find("buy", 1, true), nil, "asked first")
	eq(HaploBoxQuestion and HaploBoxQuestion:IsShown(), true, "asked")
	eq(HaploBoxQuestion.text:GetText(), "Learn Mining?", "the game's question")
	HB.Test.Answer(true)
	eq(calls():match("buy %d+$"), "buy 1", "accepted: bought")
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	W.tr.selection = 2
	HB.Test.Answer(true)
	eq(select(2, calls():gsub("buy", "")), 1, "the selection moved: no second buy")
	W.tr.selection = 1
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	W.tr.services[1] = { name = "Mining", kind = "available", icon = 1, req = 1, sub = "Expert", cat = "", cost = 10, prof = true }
	HB.Test.Answer(true)
	eq(select(2, calls():gsub("buy", "")), 1, "another entry of the same name: no buy")
	W.tr.services[1].sub = ""
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	W.money = 5
	HB.Test.Answer(true)
	eq(select(2, calls():gsub("buy", "")), 1, "no longer affordable: no buy")
	W.money = 1000
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	W.profs = { 1, 2 }
	HB.Test.Answer(true)
	eq(select(2, calls():gsub("buy", "")), 1, "both professions taken meanwhile: no buy")
	fire("TRAINER_UPDATE")
	rowOf(1).scripts.OnClick(rowOf(1))
	eq(ui().train:IsEnabled(), false, "two professions: no third")
	eq(ui().train.why, "Two professions already", "the game's reason")
end)

test("trainer: the profession question goes when the session ends", function()
	start({ tradeskill = true, services = { { name = "Mining", kind = "available", icon = 1, req = 1, sub = "", cat = "", cost = 10, prof = true } } })
	managerShow()
	local hidden
	local hideAsk = HB.UI.HideAsk
	HB.UI.HideAsk = function(id) hidden = id hideAsk(id) end
	ui().train.scripts.OnClick(ui().train)
	advance(0.1)
	eq(HaploBoxQuestion:IsShown(), true, "asked")
	fire("TRAINER_CLOSED")
	eq(HaploBoxQuestion:IsShown(), false, "gone with the trainer")
	eq(hidden, "HaploBoxTrainerProfession", "its own question hidden")
	HB.Test.Answer(true)
	eq(calls():find("buy", 1, true), nil, "nothing bought")
end)

test("trainer: the game's filters and categories menu", function()
	start()
	managerShow()
	HB.UI.ShowMenu = function(_, items) W.menu = items end
	eq(ui().filters:GetText(), "Settings", "the game's label with categories")
	ui().filters.scripts.OnClick(ui().filters)
	eq(W.menu[1].text .. "|" .. W.menu[2].text, "Filters|Categorize", "filters and Categorize")
	local kinds = W.menu[1].submenu
	eq(kinds[3].checked(), false, "used is off")
	kinds[3].toggle()
	eq(calls():match("filter.*$"), "filter used true", "the game's filter")
	W.menu[2].toggle()
	eq(W.tr.categorize, false, "Categorize off")
end)

test("trainer: a pet trainer: training points, no categories", function()
	start({ type = Enum.TrainerType.Pet, points = { 300, 100 }, services = {
		{ name = "Bite", kind = "available", icon = 1, req = 25, sub = "Rank 4", cat = "Pet", cost = 250 },
		{ name = "Growl", kind = "available", icon = 2, req = 1, sub = "", cat = "Pet", cost = 50 },
	} })
	managerShow()
	eq(ui().header:GetText(), "Fluffy", "the pet's name")
	eq(ui().money:GetText(), "Training Points: 200", "points left")
	eq(rows(), "1 2", "no categories")
	eq(rowOf(1).cost:GetText(), "250 TP", "the cost in points")
	eq(rowOf(1).requires:GetText(), "Requires |cffff2020Level 25|r", "the pet's level")
	eq(rowOf(2).cost.textColor[2], 0.8, "affordable: dark yellow")
	eq(ui().filters:GetText(), "Filters", "the game's label")
	HB.UI.ShowMenu = function(_, items) W.menu = items end
	ui().filters.scripts.OnClick(ui().filters)
	eq(W.menu[1].text, "Available", "the kinds, flat")
end)

-- the list's top edge, from its last anchor (the stubs keep one)
local function topOf(f) return f.point[5] end

test("trainer: the list starts under the filter button and the rank bar", function()
	start()
	managerShow()
	local filtersBottom = ui().filters.point[3] - 20
	eq(topOf(ui().list) <= filtersBottom - 4, true, "under Filters without a rank bar")
	W.tr.step = 1
	W.tr.rank = { 10, 75, 0 }
	fire("TRAINER_UPDATE")
	eq(topOf(ui().step) <= filtersBottom - 4, true, "the step entry too")
	eq(topOf(ui().step) <= ui().rank.point[3] - 14 - 4, true, "under the rank bar")
	eq(topOf(ui().list) <= topOf(ui().step) - 40, true, "the list under the step entry")
end)

test("trainer: the step entry on top and the rank bar", function()
	start({ step = 1, rank = { 120, 150, 5 } })
	managerShow()
	eq(shown(ui().step), true, "the step entry")
	eq(ui().step.node.key, 1, "its own row")
	eq(rows():find("^Fire 5 "), 1, "not in the list")
	eq(ui().rankText:GetText(), "120 (+5)/150", "the rank with its modifier")
end)

test("trainer: the vendor part's Train all in our window", function()
	start(nil, { modules = { ownwindows = true, vendor = true }, trainAll = true })
	W.bought = {}
	BuyTrainerService = function(i) W.bought[#W.bought + 1] = i end
	managerShow()
	local all = ui().trainAll
	eq(shown(all), true, "shown with the vendor part and its switch on")
	all.scripts.OnClick(all)
	eq(table.concat(W.bought, " "), "1 5", "the available ones within the money, as the game's window's button")
	HB.SetOption("trainAll", false)
	all.scripts.OnClick(all)
	eq(table.concat(W.bought, " "), "1 5", "switched off while open: the click buys nothing")
	eq(shown(all), false, "and the button goes")
	fire("TRAINER_UPDATE")
	eq(shown(all), false, "hidden at the next paint too")
end)

test("trainer: no Train all without the vendor part", function()
	start(nil, { modules = { ownwindows = true }, trainAll = true })
	managerShow()
	eq(shown(ui().trainAll), false, "the vendor part off")
end)
