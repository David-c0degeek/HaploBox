-- Own windows: the hunter's pet stable as HaploBox's window, in place of the game's PetStableFrame
-- (Blizzard_StableUI's Camelot files, which Forever loads, with the happiness and diet indicator
-- of PetHappiness.lua). Opened from the game's stable events (the "event" kind of OwnWindows).
local HB = HaploBox
local OW = HB.OwnWindows

local W, H = 384, 470
local CURRENT, SLOTS = 1, 3   -- the current pet's slot, then two stabled (the game's three slot buttons)
local SLOT, ASK_BUY = 37, "ownStableBuy"
-- PetHappiness.lua's attitudes: happinessLevel 1 to 3
local ATTITUDE = { { "PET_HAPPINESS1", "UI-PetMad" }, { "PET_HAPPINESS2", "UI-PetNeutral" }, { "PET_HAPPINESS3", "UI-PetHappiness" } }

local win, scene, attitude, bar, heading, loyalty, buy, cost, costLabel, slotText, money
local slots = {}
local session = 0   -- counts openings and closings: a question belongs to the visit it was asked in
local state = {}    -- selected: the slot shown; swapped: a swap's destination, selected once it holds a pet

local function shown() return win ~= nil and win:IsShown() end

-- blizzard: own-stable
local function info(slot) return HB.Read("table", C_StableInfo.GetStablePetInfo, slot) end
-- blizzard: own-stable
local function stableSlots() return HB.Read("number", C_StableInfo.GetNumStableSlots) end
-- blizzard: own-stable
local function slotCost() return HB.Read("number", C_StableInfo.GetNextStableSlotCost) end

-- the slot of a pet held on the cursor, nil for anything else or one that cannot be read
local function cursorPet()
	local kind, slot = GetCursorInfo()
	if HB.Readable(kind, "string") == "pet" then return HB.Readable(slot, "number") end
end

-- as StableUtils.ClearPetCursor: only a pet is dropped
local function clearPetCursor()
	if HB.Readable((GetCursorInfo()), "string") == "pet" then ClearCursor() end
end

local function unlocked(id)
	local n = stableSlots()
	return id == CURRENT or (n ~= nil and id - 2 < n)
end

local paint

-- the destination is staged first: the game's update may come during the call
-- blizzard: own-stable
local function swap(from, to)
	local before = state.swapped
	state.swapped = to
	local ok, err = pcall(C_StableInfo.SetPetSlot, from, to)
	if not ok then
		state.swapped = before
		error(err, 0)
	end
end

-- a slot holding a pet becomes the one shown (StableFrameMixin:SelectPet)
local function select(id)
	local before = state.selected
	if info(id) then state.selected = id end
	if before ~= state.selected then paint() end
end

-- the pet's name, level and family (the name left out when it is the family's), and its loyalty
local function describe(pet)
	if not pet then
		heading:SetText("")
		loyalty:SetText("")
		return
	end
	local name, family = HB.ReadField(pet, "name", "string"), HB.ReadField(pet, "familyName", "string") or ""
	local level = UNIT_LEVEL_TEMPLATE:format(HB.ReadField(pet, "level", "number") or 0)
	heading:SetText(((name and name ~= family) and (name .. " ") or "") .. level .. " " .. family)
	loyalty:SetText(PET_LOYALTY_TEMPLATE:format(HB.ReadField(pet, "loyaltyName", "string") or "",
		HB.ReadField(pet, "loyaltyLevel", "number") or 0))
end

-- a held pet dropped on this slot swaps into it (PetStableSlotMixin:OnReceiveDrag); a slot not
-- bought, or one whose state cannot be read now, keeps the pet on the cursor
local function receive(s)
	local from = cursorPet()
	if not from or not unlocked(s.id) then return end
	swap(from, s.id)
	ClearCursor()
end

-- a click selects; with a pet on the cursor it drops it here (PetStableSlotMixin:OnClick)
local function click(s)
	if HB.Readable((GetCursorInfo()), "string") == "pet" then receive(s) return end
	if unlocked(s.id) then select(s.id) end
end

-- the slot's tooltip: the pet's name and level, or the empty slot; none for a locked slot
local function slotTip(s)
	if not s.tip or s.tip == "" then
		if GameTooltip:GetOwner() == s then GameTooltip:Hide() end
		return
	end
	GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
	GameTooltip:SetText(s.tip)
	if s.sub and s.sub ~= "" then GameTooltip:AddLine(s.sub, 1, 1, 1) end
	GameTooltip:Show()
end

-- blizzard: own-stable
local function paintSlot(s)
	local pet = info(s.id)
	local open = unlocked(s.id)
	if pet then
		s.icon:SetTexture(HB.ReadField(pet, "icon", "number") or HB.ReadField(pet, "icon", "string"))
	else
		s.icon:SetTexture(nil)
	end
	if pet and open then
		s.tip = HB.ReadField(pet, "name", "string") or ""
		s.sub = UNIT_LEVEL_TEMPLATE:format(HB.ReadField(pet, "level", "number") or 0) .. " "
			.. (HB.ReadField(pet, "familyName", "string") or "")
	else
		s.tip, s.sub = open and EMPTY_STABLE_SLOT or "", ""
	end
	s.lock:SetShown(not open)
	HB.Style.Border(s, "bg", s.id == state.selected and "accent" or "border")
	if s.hover then slotTip(s) end
end

-- the pet's model in its own scene (StablePetModelSceneMixin:SetPet); none without a readable one
-- blizzard: own-stable
local function model(pet)
	local sceneID, display = HB.ReadField(pet, "uiModelSceneID", "number"), HB.ReadField(pet, "displayID", "number")
	if not (sceneID and display) then
		state.model = nil
		scene:ClearScene()
		return
	end
	local key = sceneID .. ":" .. display
	if state.model == key then return end
	state.model = key
	scene:TransitionToModelSceneID(sceneID, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true)
	local actor = scene:GetActorByTag("pet")
	if actor then
		actor:Hide()
		actor:SetOnModelLoadedCallback(function() actor:Show() end)
		actor:SetModelByCreatureDisplayID(display)
	end
end

-- the attitude icon and its tooltip with the pet's diet (PetHappinessIndicatorMixin, stabled pet)
-- blizzard: own-stable
local function attitudeTip()
	local a = ATTITUDE[attitude.level]
	if not a then return end
	GameTooltip:SetOwner(attitude, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, _G[a[1]] or NONE)
	local diet = attitude.slot and HB.Read("table", C_StableInfo.GetStablePetFoodTypes, attitude.slot) or {}
	GameTooltip_AddNormalLine(GameTooltip, PET_DIET_TEMPLATE:format(#diet > 0 and table.concat(diet, PET_FOOD_DELIMIT) or NONE))
	GameTooltip:Show()
end

-- buying a slot, asked first (CONFIRM_BUY_STABLE_SLOT); bought only in this visit, for the slot
-- count and price asked, with the money for it
-- blizzard: own-stable
local function askBuy()
	local asked = { session = session, slots = stableSlots(), cost = slotCost() }
	if not (asked.slots and asked.cost) then return end
	HB.UI.Ask({ id = ASK_BUY, text = CONFIRM_BUY_STABLE_SLOT .. "\n" .. HB.FormatMoney(asked.cost), acceptText = YES, declineText = NO,
		accept = function()
			if asked.session ~= session or not shown() or stableSlots() ~= asked.slots or slotCost() ~= asked.cost
				or asked.slots >= Constants.PetConsts.MAX_STABLE_SLOTS or GetMoney() < asked.cost then return end
			C_StableInfo.BuyStableSlot()
		end })
end

-- the buy button, its cost and the slot text (PetStablePurchaseButtonMixin:Update); hidden at the
-- most slots, and while the count or the cost cannot be read
-- blizzard: own-stable
local function paintBuy()
	local n, c = stableSlots(), slotCost()
	local can = n ~= nil and c ~= nil and n < Constants.PetConsts.MAX_STABLE_SLOTS
	for _, f in ipairs({ buy, cost, costLabel, slotText }) do f:SetShown(can) end
	if not can then return end
	local enough = GetMoney() >= c
	buy:SetEnabled(enough)
	cost:SetText(HB.FormatMoney(c))
	if enough then cost:SetTextColor(1, 1, 1) else cost:SetTextColor(RED_FONT_COLOR:GetRGB()) end
end

-- StableFrameMixin:Update
-- blizzard: own-stable
function paint()
	if not win then return end
	paintBuy()
	money:SetText(HB.FormatMoney(GetMoney()))
	if state.swapped and info(state.swapped) then
		state.selected, state.swapped = state.swapped, nil
	end
	if not state.selected and info(CURRENT) then state.selected = CURRENT end   -- its record came after the opening
	for _, s in ipairs(slots) do paintSlot(s) end
	local slot = state.selected or CURRENT
	local pet = info(slot)
	describe(state.selected and pet)
	model(pet)
	local level = HB.ReadField(pet, "level", "number")
	local maxLevel = HB.Read("number", GetMaxPlayerLevel)
	bar:SetShown(level ~= nil and maxLevel ~= nil and level < maxLevel)
	if bar:IsShown() then
		local xp, need = HB.ReadField(pet, "experience", "number") or 0, HB.ReadField(pet, "experienceNeeded", "number") or 0
		bar:SetMinMaxValues(0, math.max(need, 1))
		bar:SetValue(xp)
		bar.text:SetText(xp .. " / " .. need)
	end
	attitude.slot = pet and slot or nil
	attitude.level = pet and (HB.ReadField(pet, "happinessLevel", "number") or 3) or nil
	local a = ATTITUDE[attitude.level]
	attitude:SetShown(a ~= nil)
	if a then attitude.icon:SetAtlas(a[2]) end
	if attitude.hover then attitudeTip() end
end

local function makeSlot(w, id)
	local s = CreateFrame("Button", nil, w)
	s:SetSize(SLOT, SLOT)
	s.id = id
	s.icon = s:CreateTexture(nil, "ARTWORK")
	s.icon:SetPoint("TOPLEFT", 2, -2)
	s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	s.lock = s:CreateTexture(nil, "OVERLAY")
	s.lock:SetAtlas("AdventureMapIcon-Lock")
	s.lock:SetSize(20, 24)
	s.lock:SetPoint("CENTER")
	s:RegisterForClicks("LeftButtonUp")
	s:RegisterForDrag("LeftButton")
	s:SetScript("OnClick", function() click(s) end)
	-- blizzard: own-stable
	s:SetScript("OnDragStart", function() if unlocked(s.id) then C_StableInfo.PickupStablePet(s.id) end end)
	s:SetScript("OnReceiveDrag", function() receive(s) end)
	HB.UI.Hover(s, slotTip)
	return s
end

local function build(w)
	win = w
	heading = HB.Style.Text(w, 14, "accent")
	heading:SetPoint("TOP", 0, -32)
	loyalty = HB.Style.Text(w, 12)
	loyalty:SetPoint("TOP", heading, "BOTTOM", 0, -3)
	-- blizzard: own-stable
	scene = CreateFrame("ModelScene", nil, w, "PanningModelSceneMixinTemplate")
	scene:SetPoint("TOPLEFT", 8, -72)
	scene:SetPoint("BOTTOMRIGHT", -8, 170)
	HB.Style.Border(scene)
	scene:HookScript("OnMouseDown", function(_, button) if button == "RightButton" then clearPetCursor() end end)
	attitude = CreateFrame("Frame", nil, w)
	attitude:SetSize(24, 24)
	attitude:SetPoint("TOPLEFT", scene, "TOPLEFT", 8, -8)
	attitude:SetFrameLevel(scene:GetFrameLevel() + 5)
	attitude:EnableMouse(true)
	attitude.icon = attitude:CreateTexture(nil, "ARTWORK")
	attitude.icon:SetAllPoints()
	HB.UI.Hover(attitude, attitudeTip)
	bar = CreateFrame("StatusBar", nil, w)
	bar:SetSize(257, 14)
	bar:SetPoint("BOTTOM", scene, "BOTTOM", 0, 10)
	bar:SetFrameLevel(scene:GetFrameLevel() + 5)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetStatusBarColor(HB.Style.Color("accent"))
	HB.Style.Border(bar)
	bar.text = HB.Style.Text(bar, 11)
	bar.text:SetPoint("CENTER")
	for id = 1, SLOTS do slots[id] = makeSlot(w, id) end
	slots[1]:SetPoint("TOP", scene, "BOTTOM", -69, -34)
	slots[2]:SetPoint("LEFT", slots[1], "RIGHT", 53, 0)
	slots[3]:SetPoint("LEFT", slots[2], "RIGHT", 15, 0)
	local current = HB.Style.Text(w, 11)
	current:SetPoint("BOTTOM", slots[1], "TOP", 0, 6)
	current:SetText(CURRENT_PET)
	local stabled = HB.Style.Text(w, 11)
	stabled:SetPoint("BOTTOM", slots[2], "TOP", 24, 6)
	stabled:SetText(STABLED_PETS)
	slotText = HB.Style.Text(w, 11, "textDim")
	slotText:SetPoint("BOTTOM", 0, 60)
	slotText:SetText(STABLE_SLOT_TEXT)
	costLabel = HB.Style.Text(w, 12)
	costLabel:SetPoint("BOTTOMLEFT", 16, 36)
	costLabel:SetText(COSTS_LABEL)
	cost = HB.Style.Text(w, 12)
	cost:SetPoint("LEFT", costLabel, "RIGHT", 4, 0)
	buy = HB.UI.Button(w, PURCHASE, 105, 22)
	buy:SetPoint("BOTTOMRIGHT", -12, 31)
	buy:SetScript("OnClick", askBuy)
	money = HB.Style.Text(w, 12)
	money:SetPoint("BOTTOMRIGHT", -12, 10)
end

-- the game's stable events, as StableFrameMixin:OnEvent answers them
-- blizzard: own-stable
local function start(part)
	part:RegisterEvent("PET_STABLE_SHOW", function()
		if OW.Owns("stable") then OW.OpenSession("stable") end
	end)
	part:RegisterEvent("PET_STABLE_CLOSED", function() OW.EndSession("stable") end)
	for _, e in ipairs({ "PET_STABLE_UPDATE", "SPELLS_CHANGED", "PLAYER_MONEY" }) do
		part:RegisterEvent(e, function() if shown() then paint() end end)
	end
	part:RegisterEvent("UNIT_PET", function(unit) if unit == "player" and shown() then paint() end end)
	part:RegisterEvent("UNIT_HAPPINESS", function() if shown() then paint() end end)
end

-- blizzard: own-stable
OW.Register({
	id = "stable", kind = "event", settings = { "owStable" }, title = "", name = "Stable",
	posKey = "owStablePos", size = { W, H },
	routes = { { frame = "PetStableFrame", events = { "PET_STABLE_SHOW", "PET_STABLE_CLOSED" } } },
	busy = function() return PetStableFrame:IsShown() end,
	ends = { "PET_STABLE_CLOSED" },
	finish = function() C_StableInfo.ClosePetStables() end,
	opened = function(w)
		session = session + 1
		state.selected, state.swapped = nil, nil
		w.title:SetText(STABLES)
		select(CURRENT)
	end,
	ended = function()
		session = session + 1
		state.selected, state.swapped = nil, nil
		clearPetCursor()
		HB.UI.HideAsk(ASK_BUY)
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Stable()
	return { slots = slots, scene = scene, attitude = attitude, bar = bar, heading = heading, loyalty = loyalty,
		buy = buy, cost = cost, money = money, state = state }
end
