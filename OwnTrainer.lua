-- Own windows: the trainer as HaploBox's window, in place of the game's ClassTrainerFrame
-- (Blizzard_TrainerUI as Camelot runs it). What the trainer teaches, as the game lists it: the
-- step entry on top, the categories (collapsible) or the plain list, each entry's icon, rank,
-- requirements and cost, the game's filters and Train with the game's rules. Opened by the
-- game's interaction (the "interaction" kind of OwnWindows).
local HB = HaploBox

local W, H = 460, 540
local ROW = 40
local TOP = -78   -- under the rank bar and the filter button
local ASK = "HaploBoxTrainerProfession"

local win, list, stepRow, train, trainAll, filters, header, money, rank, rankText
local services = {}   -- skill index -> the entry as last painted
local state = { selected = nil, collapsed = {}, resetScroll = false, fresh = false }
local paint

-- blizzard: own-trainer
local function isPet() return C_Trainer.GetTrainerType() == Enum.TrainerType.Pet end
-- the categories show for every trainer but a pet's, while the game's setting is on
-- (Camelot's TrainerUI_UseCategories with AreCategoriesEnabled)
-- blizzard: own-trainer
local function categories() return not isPet() and C_Trainer.GetCategorizeTrainerUI() end

-- one entry as the game's row shows it (ClassTrainerFrame_InitServiceButton)
-- blizzard: own-trainer
local function serviceOf(i, gold, points)
	local name, kind, icon, reqLevel, sub, category = GetTrainerServiceInfo(i)
	local s = { index = i, name = name or UNKNOWN, kind = kind, icon = icon, category = category or "", available = true }
	s.sub = (sub and sub ~= "") and PARENS_TEMPLATE:format(sub) or ""
	local parts = {}
	if reqLevel and reqLevel > 1 then
		parts[#parts + 1] = (UnitLevel(isPet() and "pet" or "player") >= reqLevel and TRAINER_REQ_LEVEL or TRAINER_REQ_LEVEL_RED):format(reqLevel)
	end
	local skill, skillRank, hasSkill = GetTrainerServiceSkillReq(i)
	if skill then parts[#parts + 1] = (hasSkill and TRAINER_REQ_SKILL_RANK or TRAINER_REQ_SKILL_RANK_RED):format(skill, skillRank) end
	for n = 1, GetTrainerServiceNumAbilityReq(i) or 0 do
		local ability, hasAbility = GetTrainerServiceAbilityReq(i, n)
		if ability then parts[#parts + 1] = (hasAbility and TRAINER_REQ_ABILITY or TRAINER_REQ_ABILITY_RED):format(ability) end
	end
	if kind == "used" then
		s.requires = ITEM_SPELL_KNOWN
	elseif #parts > 0 then
		s.requires = REQUIRES_LABEL .. " " .. table.concat(parts, PLAYER_LIST_DELIMITER)
	else
		s.requires = ""
	end
	local cost, isProfession = GetTrainerServiceCost(i)
	cost = cost or 0
	s.isProfession = isProfession
	if isPet() then
		if cost > 0 then
			s.cost = TRAINING_POINTS_ABBREV:format(tostring(cost))
			s.costRed = points < cost
		end
	elseif kind ~= "used" and cost > 0 then
		s.cost = HB.FormatMoney(cost)
		s.costRed = gold < cost
	end
	if s.costRed then s.available = false end
	-- both profession slots taken (GetProfessions' second one set): no new profession
	if isProfession and kind == "available" and select(2, GetProfessions()) ~= nil then
		s.available, s.noSlot = false, true
	end
	s.learnable = kind == "available" and s.available
	return s
end

-- the list's nodes in the game's order (EntrySortComparator: categories by name and first,
-- then entries by index); the step entry is not in it
-- blizzard: own-trainer
local function nodesOf(order)
	local roots, byName, cats = {}, {}, {}
	local step = GetTrainerServiceStepIndex()
	for i = 1, GetNumTrainerServices() or 0 do
		local s = services[i]
		if i ~= step and s then
			local node = { key = i, service = s }
			if categories() and s.category ~= "" then
				local c = byName[s.category]
				if not c then
					c = { key = "category:" .. s.category, name = s.category, children = {}, collapsible = true }
					byName[s.category] = c
					cats[#cats + 1] = c
				end
				c.children[#c.children + 1] = node
			else
				roots[#roots + 1] = node
			end
		end
	end
	table.sort(cats, function(a, b) return a.name < b.name end)
	local nodes = {}
	for _, c in ipairs(cats) do
		nodes[#nodes + 1] = c
		for _, n in ipairs(c.children) do order[#order + 1] = n end
	end
	for _, n in ipairs(roots) do
		nodes[#nodes + 1] = n
		order[#order + 1] = n
	end
	return nodes, step
end

-- the first learnable entry at or after the selection, in list order, or from the top when
-- the selection cannot be learned (ClassTrainer_SelectNearestLearnableSkill)
local function nearest(order, selected)
	local from = 1
	local cur = selected and services[selected]
	if cur and cur.kind ~= "unavailable" then
		for k, n in ipairs(order) do if n.key == selected then from = k end end
	end
	for k = from, #order do
		if order[k].service.kind == "available" then return order[k].key end
	end
end

-- blizzard: own-trainer
local function choose(i)
	state.selected = i
	SelectTrainerService(i or (GetNumTrainerServices() + 1))
	HB.UI.HideAsk(ASK)
	paint()
end

local function fillRow(row, node, depth)
	local s = node.service
	row.cat:SetShown(s == nil)
	row.entry:SetShown(s ~= nil)
	if not s then
		row.cat.text:SetText(node.name)
		row.cat.arrow:SetText(list.collapsed[node.key] and "+" or "-")
		return
	end
	row.entry:SetPoint("LEFT", depth * 10, 0)
	row.icon:SetTexture(s.icon)
	row.icon:SetDesaturated(s.kind == "unavailable")
	row.name:SetText(s.name .. (s.sub ~= "" and (" " .. s.sub) or ""))
	row.requires:SetText(s.requires)
	row.cost:SetText(s.cost or "")
	if s.costRed then row.cost:SetTextColor(RED_FONT_COLOR:GetRGB())
	elseif isPet() then row.cost:SetTextColor(DARKYELLOW_FONT_COLOR:GetRGB())
	else row.cost:SetTextColor(1, 1, 1) end
	row.selected:SetShown(state.selected == s.index)
	row:SetAlpha(s.kind == "unavailable" and 0.6 or 1)
end

-- blizzard: own-trainer
local function makeRow(row)
	row.cat = CreateFrame("Frame", nil, row)
	row.cat:SetAllPoints()
	row.cat.arrow = HB.Style.Text(row.cat, 13)
	row.cat.arrow:SetPoint("LEFT", 4, 0)
	row.cat.text = HB.Style.Text(row.cat, 13, "gold")
	row.cat.text:SetPoint("LEFT", 18, 0)
	row.entry = CreateFrame("Frame", nil, row)
	row.entry:SetPoint("TOP")
	row.entry:SetPoint("BOTTOM")
	row.entry:SetPoint("RIGHT")
	row.selected = row:CreateTexture(nil, "BACKGROUND")
	row.selected:SetAllPoints()
	row.selected:SetColorTexture(1, 1, 1, 0.12)
	row.icon = row.entry:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ROW - 6, ROW - 6)
	row.icon:SetPoint("LEFT", 2, 0)
	row.name = HB.Style.Text(row.entry, 13)
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, -2)
	row.requires = HB.Style.Text(row.entry, 11)
	row.requires:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 2)
	row.cost = HB.Style.Text(row.entry, 12)
	row.cost:SetPoint("TOPRIGHT", -6, -4)
	row:RegisterForClicks("LeftButtonUp")
	row:SetScript("OnClick", function(self)
		if self.node.service then choose(self.node.key) else list:Toggle(self.node.key) end
	end)
	row:SetScript("OnEnter", function(self)
		if not self.node.service then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetTrainerService(self.node.key)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Train (ClassTrainerTrainButton_OnClick): a profession asks first, as the game's
-- CONFIRM_PROFESSION; the answer buys only the entry it asked about, still selected, while the
-- trainer is open
-- blizzard: own-trainer
local function trainSelected()
	local s = state.selected and services[state.selected]
	if not (s and s.learnable) then return end
	if not (IsTradeskillTrainer() and s.isProfession) then
		BuyTrainerService(s.index)
		return
	end
	local known = GetProfessions()
	local line = GetTrainerServiceSkillLine(s.index)
	HB.UI.Ask({ id = ASK, data = { index = s.index, name = s.name, sub = s.sub, line = line },
		text = (known and PROFESSION_CONFIRMATION2 or PROFESSION_CONFIRMATION1):format(line),
		accept = function(asked)
			if not (win:IsShown() and GetTrainerSelectionIndex() == asked.index) then return end
			-- the entry as it is now: the same profession, still learnable
			local gold, points = GetMoney(), 0
			local now = serviceOf(asked.index, gold, points)
			if now.name == asked.name and now.sub == asked.sub and GetTrainerServiceSkillLine(asked.index) == asked.line
				and now.isProfession and now.learnable then
				BuyTrainerService(asked.index)
			end
		end })
end

-- the game's filter menu (ClassTrainerFrame_OnShow): the three kinds, and Categorize for
-- every trainer but a pet's
-- blizzard: own-trainer
local function filterMenu(owner)
	local function kind(text, filter)
		return { text = text, checked = function() return GetTrainerServiceTypeFilter(filter) and true or false end,
			toggle = function()
				state.resetScroll = true
				SetTrainerServiceTypeFilter(filter, not GetTrainerServiceTypeFilter(filter))
			end }
	end
	local kinds = { kind(AVAILABLE, "available"), kind(UNAVAILABLE, "unavailable"), kind(USED, "used") }
	local at = { point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT" }
	if isPet() then HB.UI.ShowMenu(owner, kinds, at) return end
	HB.UI.ShowMenu(owner, {
		{ text = FILTERS, submenu = kinds },
		{ text = CATEGORIZE, checked = function() return C_Trainer.GetCategorizeTrainerUI() and true or false end,
			toggle = function() C_Trainer.SetCategorizeTrainerUI(not C_Trainer.GetCategorizeTrainerUI()) paint() end },
	}, at)
end

-- blizzard: own-trainer
paint = function()
	if not win then return end
	local pet = isPet()
	local total, used = 0, 0
	if pet then total, used = C_PetInfo.GetPetTrainingPoints() end
	local points, gold = math.max((total or 0) - (used or 0), 0), GetMoney()
	header:SetText(UnitName(pet and "pet" or "npc") or "")
	money:SetText(pet and TRAINING_POINTS:format(points) or HB.FormatMoney(gold))
	wipe(services)
	for i = 1, GetNumTrainerServices() or 0 do services[i] = serviceOf(i, gold, points) end
	local order = {}
	local nodes, step = nodesOf(order)
	if state.fresh then
		state.fresh = false
		local pick = nearest(order, GetTrainerSelectionIndex())
		state.selected = pick
		SelectTrainerService(pick or (GetNumTrainerServices() + 1))
	end
	-- the selection's category opens
	for _, c in ipairs(nodes) do
		if c.children and list.collapsed[c.key] then
			for _, n in ipairs(c.children) do if n.key == state.selected then list.collapsed[c.key] = nil end end
		end
	end
	local r, maxRank, modifier = GetTrainerTradeskillRankValues()
	rank:SetShown((r or 0) > 0)
	if (r or 0) > 0 then
		rank:SetMinMaxValues(1, maxRank)
		rank:SetValue(r)
		rankText:SetText((modifier or 0) > 0 and TRADESKILL_RANK_WITH_MODIFIER:format(r, modifier, maxRank) or TRADESKILL_RANK:format(r, maxRank))
	end
	local top = TOP
	stepRow:SetShown(step ~= nil and services[step] ~= nil)
	if stepRow:IsShown() then
		stepRow:ClearAllPoints()
		stepRow:SetPoint("RIGHT", win, "RIGHT", -12, 0)
		stepRow:SetPoint("TOPLEFT", win, "TOPLEFT", 12, top)
		stepRow.node, stepRow.depth = { key = step, service = services[step] }, 0
		fillRow(stepRow, stepRow.node, 0)
		top = top - ROW - 4
	end
	list:ClearAllPoints()
	list:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 44)
	list:SetPoint("TOPLEFT", win, "TOPLEFT", 12, top)
	if state.resetScroll then
		state.resetScroll = false
		list:SetVerticalScroll(0)
	end
	list:SetNodes(nodes)
	filters:SetText(pet and FILTERS or SETTINGS)
	local s = state.selected and services[state.selected]
	train:SetEnabled(s ~= nil and s.learnable)
	train.why = s and s.noSlot and TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS or nil
	trainAll:SetShown(HB.Vendor.TrainAllOn())
end

local function build(w)
	win = w
	header = HB.Style.Text(w, 14, "gold")
	header:SetPoint("TOPLEFT", 14, -34)
	money = HB.Style.Text(w, 12)
	money:SetPoint("TOPRIGHT", -14, -34)
	rank = CreateFrame("StatusBar", nil, w)
	rank:SetSize(180, 14)
	rank:SetPoint("TOPLEFT", 14, -56)
	rank:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	rank:SetStatusBarColor(HB.Style.Color("accent"))
	HB.Style.Border(rank)
	rankText = HB.Style.Text(rank, 11)
	rankText:SetPoint("CENTER")
	filters = HB.UI.Button(w, FILTERS, 100, 20)
	filters:SetPoint("TOPRIGHT", -14, -52)
	filters:SetScript("OnClick", filterMenu)
	stepRow = CreateFrame("Button", nil, w)
	stepRow:SetHeight(ROW)
	makeRow(stepRow)
	list = HB.UI.TreeList(w, { rowHeight = ROW, make = makeRow, fill = fillRow, collapsed = state.collapsed })
	train = HB.UI.Button(w, TRAIN, 110, 22)
	train:SetPoint("BOTTOMRIGHT", -14, 12)
	train:SetMotionScriptsWhileDisabled(true)
	train:SetScript("OnClick", trainSelected)
	train:HookScript("OnEnter", function(self)
		if not self.why then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.why, RED_FONT_COLOR:GetRGB())
		GameTooltip:Show()
	end)
	train:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- the vendor part's Train all, while it is switched on (checked again at the click)
	trainAll = HB.UI.Button(w, "Train all", 90, 22)
	trainAll:SetPoint("RIGHT", train, "LEFT", -4, 0)
	trainAll:SetScript("OnClick", function(self)
		if HB.Vendor.TrainAllOn() then HB.Vendor.TrainAll() else self:Hide() end
	end)
end

local function start(part)
	local function shown() return win ~= nil and win:IsShown() end
	part:RegisterEvent("TRAINER_UPDATE", function() if shown() then paint() end end)
	part:RegisterEvent("TRAINER_DESCRIPTION_UPDATE", function()
		if not shown() then return end
		state.selected = GetTrainerSelectionIndex()
		paint()
	end)
	for _, e in ipairs({ "TRAINER_SERVICE_INFO_NAME_UPDATE", "UNIT_PET_TRAINING_POINTS", "PLAYER_MONEY" }) do
		part:RegisterEvent(e, function() if shown() then paint() end end)
	end
end

-- blizzard: own-trainer
HB.OwnWindows.Register({
	id = "trainer", kind = "interaction", settings = { "owTrainer" }, title = "Trainer", name = "Trainer",
	posKey = "owTrainerPos", size = { W, H },
	interaction = Enum.PlayerInteractionType.Trainer, showEvent = "TRAINER_SHOW", closeEvent = "TRAINER_CLOSED",
	unroute = function() GameEvent.UnregisterInternalEvent("TRAINER_SHOW") end,
	finish = function() CloseTrainer() end,
	opened = function(w)
		if not w:IsShown() then
			state.fresh, state.resetScroll = true, true
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		end
	end,
	ended = function()
		HB.UI.HideAsk(ASK)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Trainer()
	return { list = list, step = stepRow, train = train, trainAll = trainAll, filters = filters, header = header, money = money, rank = rank,
		rankText = rankText, services = services, state = state }
end
