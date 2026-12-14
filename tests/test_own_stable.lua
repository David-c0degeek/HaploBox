-- Own windows: the hunter's pet stable and its event takeover of the game's PetStableFrame.

local EVENTS = { "PET_STABLE_SHOW", "PET_STABLE_CLOSED" }

-- the game's stable: W.pets[slot] = pet info, W.slots the stable slots bought, W.cost the next
-- slot's price; the game's calls logged in W.calls
local function stableGame(o)
	o = o or {}
	W.calls, W.gameEvents, W.sceneLog = {}, {}, {}
	W.pets = o.pets or {
		[1] = { name = "Rex", familyName = "Wolf", level = 20, loyaltyName = "Loyal", loyaltyLevel = 3, icon = 101,
			displayID = 501, uiModelSceneID = 718, happinessLevel = 2, experience = 40, experienceNeeded = 100 },
	}
	W.slots, W.cost, W.money = o.slots or 1, o.cost or 500, o.money or 1000
	W.cursor, W.cursorSlot = nil, nil
	local function log(s) W.calls[#W.calls + 1] = s end
	PetStableFrame = CreateFrame("Frame", "PetStableFrame")
	for _, e in ipairs(EVENTS) do PetStableFrame:RegisterEvent(e) end
	PetStableFrame:SetScript("OnEvent", function(_, e) W.gameEvents[#W.gameEvents + 1] = e end)
	PetStableFrame:Hide()
	Constants = Constants or {}
	Constants.PetConsts = { MAX_STABLE_SLOTS = 2, NUM_PET_SLOTS_HUNTER = 3 }
	C_StableInfo = {
		GetStablePetInfo = function(slot) return W.pets[slot] end,
		GetNumStableSlots = function() if W.slotsSecret then return nil end return W.slots end,
		GetNextStableSlotCost = function() return W.cost end,
		GetStablePetFoodTypes = function() return W.diet or { "Meat", "Fish" } end,
		SetPetSlot = function(a, b)
			log("swap " .. a .. ">" .. b)
			if W.syncSwap then   -- the client moves the pets and tells at once
				W.pets[a], W.pets[b] = W.pets[b], W.pets[a]
				fire("PET_STABLE_UPDATE")
			end
		end,
		PickupStablePet = function(slot) log("pickup " .. slot) end,
		BuyStableSlot = function() log("buy") end,
		ClosePetStables = function() log("close") end,
	}
	GetCursorInfo = function() return W.cursor, W.cursorSlot end
	ClearCursor = function() log("clearCursor") W.cursor, W.cursorSlot = nil, nil end
	GetMaxPlayerLevel = function() return 60 end
	GetMoney = function() return W.money end
	local base = CreateFrame
	CreateFrame = function(kind, ...)
		local f = base(kind, ...)
		if kind == "ModelScene" then
			f.actors = {}
			function f:ClearScene() W.sceneLog[#W.sceneLog + 1] = "clear" end
			function f:TransitionToModelSceneID(id) W.sceneLog[#W.sceneLog + 1] = "scene " .. id end
			function f:GetActorByTag(tag)
				local a = f.actors[tag] or CreateFrame("Frame")
				f.actors[tag] = a
				a.SetOnModelLoadedCallback = function(_, fn) a.loaded = fn end
				a.SetModelByCreatureDisplayID = function(_, id) W.sceneLog[#W.sceneLog + 1] = "display " .. id end
				return a
			end
		end
		return f
	end
	CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
	RED_FONT_COLOR = CreateColor(1, 0.1, 0.1)
	function GameTooltip_SetTitle(_, text) W.tipTitle = text end
	function GameTooltip_AddNormalLine(_, text) W.tipLine = text end
	STABLES, CURRENT_PET, STABLED_PETS, EMPTY_STABLE_SLOT = "Stables", "Current Pet", "Stabled Pets", "Empty Stable Slot"
	UNIT_LEVEL_TEMPLATE, PET_LOYALTY_TEMPLATE = "Level %d", "Loyalty: %s (%d)"
	STABLE_SLOT_TEXT, COSTS_LABEL, PURCHASE, CONFIRM_BUY_STABLE_SLOT = "Stable slots", "Cost:", "Purchase", "Buy a slot?"
	PET_HAPPINESS1, PET_HAPPINESS2, PET_HAPPINESS3 = "Unhappy", "Content", "Happy"
	PET_DIET_TEMPLATE, PET_FOOD_DELIMIT, NONE, YES, NO = "Diet: %s", ", ", "None", "Yes", "No"
end

local function start(o, db)
	stableGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owStable == nil then db.owStable = true end
	login(db)
	advance(0.1)
end

local function ours() return HB.Test.OwnWindow("stable") end
local function ui() return HB.Test.Stable() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function slot(i) return ui().slots[i] end
local function open() fire("PET_STABLE_SHOW") end
-- Buy clicked, and the question it asks shown (the question frame's first hide waits a frame)
local function askBuy()
	ui().buy.scripts.OnClick(ui().buy)
	advance(0.1)
end

test("stable: off (the default): the game's stable keeps its events", function()
	stableGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	open()
	eq(table.concat(W.gameEvents, "|"), "PET_STABLE_SHOW", "the game's window")
	eq(shown(ours()), false, "not ours")
end)

test("stable: on, ours opens on the current pet: its name, level, family, loyalty, model and experience", function()
	start()
	open()
	eq(table.concat(W.gameEvents, "|"), "", "the game's window hears nothing")
	eq(shown(ours()), true, "ours shows")
	eq(ours().title:GetText(), "Stables", "the game's title")
	eq(ui().heading:GetText(), "Rex Level 20 Wolf", "name, level and family")
	eq(ui().loyalty:GetText(), "Loyalty: Loyal (3)", "loyalty")
	eq(table.concat(W.sceneLog, "|"), "scene 718|display 501", "the pet's scene and model")
	eq(shown(ui().bar), true, "experience below the top level")
	eq(ui().bar.text:GetText(), "40 / 100", "its experience")
	W.pets[1].level = 60
	fire("PET_STABLE_UPDATE")
	eq(shown(ui().bar), false, "no bar at the top level")
	W.pets[1].name = "Wolf"
	fire("PET_STABLE_UPDATE")
	eq(ui().heading:GetText(), "Level 60 Wolf", "a pet named as its family: no name twice")
	eq(table.concat(W.sceneLog, "|"), "scene 718|display 501", "the same model is not loaded again")
end)

test("stable: happiness with its diet; a pet without a readable model clears the scene", function()
	start()
	open()
	eq(shown(ui().attitude), true, "the attitude icon")
	ui().attitude.scripts.OnEnter(ui().attitude)
	eq(W.tipTitle, "Content", "the happiness level's text")
	eq(W.tipLine, "Diet: Meat, Fish", "the diet")
	W.diet = {}
	ui().attitude.scripts.OnEnter(ui().attitude)
	eq(W.tipLine, "Diet: None", "no diet")
	W.pets[2] = { name = "Kit", familyName = "Cat", level = 10, icon = 102 }
	W.slots = 2
	slot(2).scripts.OnClick(slot(2))
	eq(ui().heading:GetText(), "Kit Level 10 Cat", "the picked pet shows")
	eq(W.sceneLog[#W.sceneLog], "clear", "no model id: the old model goes")
end)

test("stable: slots: the current pet, an empty stable slot and a locked one", function()
	start()
	open()
	slot(1).scripts.OnEnter(slot(1))
	eq(GameTooltip.text, "Rex", "the pet's name")
	eq(slot(1).sub, "Level 20 Wolf", "its level and family")
	eq(slot(1).lock:IsShown(), false, "the current pet's slot is never locked")
	eq(slot(2).tip, "Empty Stable Slot", "a bought slot, empty")
	eq(slot(2).lock:IsShown(), false, "unlocked")
	eq(slot(3).lock:IsShown(), true, "not bought: locked")
	eq(slot(3).tip, "", "no tooltip")
	W.slotsSecret = true
	fire("PET_STABLE_UPDATE")
	eq(slot(2).lock:IsShown(), true, "a slot count that cannot be read: locked")
end)

test("stable: a pet on the cursor swaps into the slot clicked or dropped on, and the swap's slot shows once it holds the pet", function()
	start()
	open()
	slot(1).scripts.OnDragStart(slot(1))
	eq(calls(), "pickup 1", "a drag picks the pet up")
	W.cursor, W.cursorSlot = "pet", 1
	slot(2).scripts.OnReceiveDrag(slot(2))
	eq(calls(), "pickup 1|swap 1>2|clearCursor", "dropped: swapped and the cursor cleared")
	W.pets[2], W.pets[1] = W.pets[1], nil
	fire("PET_STABLE_UPDATE")
	eq(ui().state.selected, 2, "the destination shows once it holds the pet")
	W.calls = {}
	W.cursor, W.cursorSlot = "pet", 2
	slot(1).scripts.OnClick(slot(1))
	eq(calls(), "swap 2>1|clearCursor", "a click with a pet on the cursor swaps")
	W.calls = {}
	W.cursor, W.cursorSlot = "pet", nil
	slot(1).scripts.OnClick(slot(1))
	slot(1).scripts.OnReceiveDrag(slot(1))
	eq(calls(), "", "a pet whose slot cannot be read: nothing")
	W.cursor = "item"
	slot(1).scripts.OnReceiveDrag(slot(1))
	eq(calls(), "", "an item dropped: nothing")
end)

test("stable: a held pet is not dropped on a slot not bought, nor while the slots cannot be read; the current pet's slot always takes it", function()
	start({ slots = 1 })
	open()
	W.cursor, W.cursorSlot = "pet", 1
	slot(3).scripts.OnReceiveDrag(slot(3))
	slot(3).scripts.OnClick(slot(3))
	eq(calls(), "", "slot 3 not bought: no swap, the pet stays on the cursor")
	W.slotsSecret = true
	slot(2).scripts.OnClick(slot(2))
	slot(2).scripts.OnReceiveDrag(slot(2))
	eq(calls(), "", "the count cannot be read now: no swap")
	W.cursorSlot = 2
	slot(1).scripts.OnReceiveDrag(slot(1))
	eq(calls(), "swap 2>1|clearCursor", "the current pet's slot takes it")
end)

test("stable: a swap the client reports during the call still shows its destination", function()
	start({ slots = 1 })
	open()
	W.syncSwap = true
	W.cursor, W.cursorSlot = "pet", 1
	slot(2).scripts.OnReceiveDrag(slot(2))
	eq(ui().state.selected, 2, "the pet's new slot shows")
	eq(ui().heading:GetText(), "Rex Level 20 Wolf", "the moved pet")
end)

test("stable: a current pet whose record arrives after the opening is shown with its heading", function()
	start()
	local rex = W.pets[1]
	W.pets[1] = nil
	open()
	eq(ui().heading:GetText(), "", "nothing to show yet")
	W.pets[1] = rex
	fire("PET_STABLE_UPDATE")
	eq(ui().state.selected, 1, "the current pet is picked")
	eq(ui().heading:GetText(), "Rex Level 20 Wolf", "with its heading")
end)

test("stable: a hovered empty slot that locks loses its tooltip", function()
	start({ slots = 1 })
	open()
	slot(2).scripts.OnEnter(slot(2))
	eq(GameTooltip:GetOwner(), slot(2), "the empty slot's tooltip")
	W.slotsSecret = true
	fire("PET_STABLE_UPDATE")
	eq(GameTooltip:IsShown() and GameTooltip:GetOwner() == slot(2), false, "locked now: no tooltip")
end)

test("stable: buying a slot asks first, and buys only for the visit, count and price asked with the money", function()
	start({ slots = 1, cost = 500, money = 1000 })
	open()
	eq(shown(ui().buy), true, "a slot to buy")
	eq(ui().buy:IsEnabled(), true, "affordable")
	askBuy()
	HB.Test.Answer(true)
	eq(calls(), "buy", "bought")
	W.calls = {}
	askBuy()
	W.cost = 600
	HB.Test.Answer(true)
	eq(calls(), "", "the price changed: not bought")
	askBuy()
	W.slots = 2
	HB.Test.Answer(true)
	eq(calls(), "", "the count changed: not bought")
	W.slots = 1
	askBuy()
	W.money = 100
	HB.Test.Answer(true)
	eq(calls(), "", "the money went: not bought")
	W.money = 1000
	askBuy()
	fire("PET_STABLE_CLOSED")
	eq(HB.Test.UIAsking(), nil, "the stable closed: the question goes")
	open()
	HB.Test.Answer(true)
	eq(calls(), "", "nothing bought in the next visit")
end)

test("stable: the buy button is red and off when short, hidden at the most slots or when unreadable", function()
	start({ slots = 1, cost = 500, money = 100 })
	open()
	eq(ui().buy:IsEnabled(), false, "short of money")
	eq(ui().cost:GetText(), HB.FormatMoney(500), "the price")
	local _, g = ui().cost:GetTextColor()
	eq(g < 0.5, true, "in red")
	W.slots = 2
	fire("PET_STABLE_UPDATE")
	eq(shown(ui().buy), false, "every slot bought")
	W.slots, W.cost = 1, nil
	fire("PLAYER_MONEY")
	eq(shown(ui().buy), false, "a price that cannot be read")
end)

test("stable: closing ours closes the stable once; the game's close closes ours without closing again", function()
	start()
	open()
	W.cursor, W.cursorSlot = "pet", 1
	ours():Hide()
	eq(calls(), "close|clearCursor", "closing ours closes the stable and drops a held pet")
	W.calls = {}
	fire("PET_STABLE_CLOSED")
	eq(calls(), "", "the game's close after it: nothing more")
	open()
	W.calls = {}
	fire("PET_STABLE_CLOSED")
	eq(shown(ours()), false, "the game closed it: ours closes")
	eq(calls(), "", "without closing the stable again")
end)

test("stable: switched off while closed, the game's stable gets its events back", function()
	start()
	HB.SetOption("owStable", false)
	open()
	eq(table.concat(W.gameEvents, "|"), "PET_STABLE_SHOW", "the game's window")
	eq(shown(ours()), false, "not ours")
end)
