-- Bag window: the game's own item buttons for live slots, plain ones offline, and the
-- game's open and close state followed both ways.

local made = {}
local realCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
	local f = realCreate(kind, name, parent, template)
	f.template = template
	if template == "ContainerFrameItemButtonTemplate" then
		f.SetBagID = function(self, b) self.bagAttr = b end
		f.GetBagID = function(self) return self.bagAttr end
		f.SetID = function(self, i) self.slot = i end
		f.GetID = function(self) return self.slot end
		f.UpdateExtended = function(self) self.drawn = (self.drawn or 0) + 1 end
	elseif template == "CamelotBankItemButtonTemplate" then
		f.Init = function(self, t, tab, slot) self.init = { t, tab, slot } end
		f.Refresh = function(self) self.refreshed = (self.refreshed or 0) + 1 end
	elseif template == "BankPanelPurchaseButtonScriptTemplate" then
		f.scripts = f.scripts or {}
		f.scripts.OnClick = function(self) W.bankAsked = self:GetAttribute("overrideBankType") end
	end
	made[#made + 1] = f
	return f
end

-- the game's bag frames and functions: W.open = bags open
local function blizzard()
	W.open = false
	for i = 1, 3 do _G["ContainerFrame" .. i] = realCreate("Frame", "ContainerFrame" .. i, UIParent) end
	NUM_CONTAINER_FRAMES = 3
	IsBagOpen = function() return W.open end
	ToggleAllBags = function() W.open = not W.open ContainerFrame1:SetShown(W.open) end
	-- as the game: the window that opened the bags is remembered, and a close by another
	-- window closes nothing
	CloseAllBags = function(frame)
		if frame and frame:GetName() ~= W.opener then return false end
		W.open, W.opener = false, nil
		ContainerFrame1:Hide()
	end
	OpenAllBags = function(frame)
		if W.open then return end
		W.opener = frame and frame:GetName()
		W.open = true
		ContainerFrame1:Show()
	end
	TradeFrame = realCreate("Frame", "TradeFrame", UIParent)
	MerchantFrame = realCreate("Frame", "MerchantFrame", UIParent)
	BankFrame = realCreate("Frame", "BankFrame", UIParent)
	BagsBar = realCreate("Frame", "BagsBar", UIParent)
	C_Bank = {
		CanViewBank = function(t) return t == Enum.BankType.Account and W.accountBank end,
		CloseBankFrame = function() W.bankClosedBy = "addon" end,
	}
end

local function forever(db)
	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 }
	for i = 1, 9 do
		Enum.BagIndex["CharacterBankTab_" .. i] = 5 + i
		Enum.BagIndex["AccountBankTab_" .. i] = 14 + i
	end
	Enum.BankType = { Character = 0, Account = 2 }
	W.sizes = W.sizes or { [0] = 4 }
	C_Container = C_Container or {}
	C_Container.GetContainerNumSlots = function(bag) return W.sizes[bag] or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot) return W.items and W.items[bag .. ":" .. slot] end
	C_Container.GetContainerNumFreeSlots = function() return 0 end
	blizzard()
	db = db or {}
	db.modules = db.modules or { bags = true }
	login(db, standardTeam("Haplo"))
	-- the stub frames do not run show and hide scripts; the windows here do
	for _, w in pairs(HB.Test.BagWindows()) do
		w.Show = function(self)
			if self.shown == false then
				self.shown = true
				if self.scripts and self.scripts.OnShow then self.scripts.OnShow(self) end
				for _, fn in ipairs(self.hooks and self.hooks.OnShow or {}) do fn(self) end
			end
		end
		w.Hide = function(self)
			if self.shown ~= false then
				self.shown = false
				for _, fn in ipairs(self.hooks and self.hooks.OnHide or {}) do fn(self) end
			end
		end
	end
end

local function bagButtons()
	local out = {}
	for _, f in ipairs(made) do if f.template == "ContainerFrameItemButtonTemplate" and f.bagAttr then out[#out + 1] = f end end
	return out
end

test("off by default: the game's bags are left alone", function()
	blizzard()
	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Backpack = 0 }
	login({}, standardTeam("Haplo"))
	eq(ContainerFrame1:GetParent(), UIParent, "not moved")
	eq(next(HB.Test.BagWindows()), nil, "no window")
end)

test("opening the bags shows the window with the game's own item buttons", function()
	W.sizes = { [0] = 4, [1] = 2 }
	forever()
	assert(ContainerFrame1:GetParent() ~= UIParent, "Blizzard's bag frame moved under a hidden frame")
	eq(HB.Kit.IsParked(ContainerFrame1), true, "parked, as every game frame HaploBox covers")
	ToggleAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	eq(w:IsShown(), true, "shown")
	local b = bagButtons()
	eq(#b, 6, "one button per slot")
	eq(b[1].bagAttr, 0, "the bag through the template's SetBagID")
	eq(b[4].slot, 4, "the slot through SetID")
	eq(b[5].bagAttr, 1, "the next bag")
	assert(b[1].drawn and b[1].drawn > 0, "drawn the game's way")
	ToggleAllBags()
	advance(0)
	eq(w:IsShown(), false, "closed with the game's toggle")
end)

-- counts the calls of the game's bag functions, wrapped before HaploBox hooks them
local function countBagCalls()
	local n = { calls = 0 }
	local make = blizzard
	blizzard = function()
		make()
		for _, fn in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags" }) do
			local orig = _G[fn]
			_G[fn] = function(...) n.calls = n.calls + 1 return orig(...) end
		end
	end
	forever()
	blizzard = make
	return n
end

test("the game's bag functions are never called: not by the close button, the trade window or the bag bar", function()
	local n = countBagCalls()
	local w = HB.Test.BagWindows().Bags
	OpenAllBags()
	advance(0)
	w.close.scripts.OnClick(w.close)
	advance(0)
	eq(w:IsShown(), false, "closed by its X")
	for _, k in ipairs({ "OnShow", "OnHide" }) do
		for _, fn in ipairs(TradeFrame.hooks[k]) do fn(TradeFrame) end
		advance(0)
		eq(w:IsShown(), k == "OnShow", "follows the trade window")
	end
	HaploBoxBagBar.pack.scripts.OnClick(HaploBoxBagBar.pack)
	advance(0)
	eq(w:IsShown(), true, "opened by the bag bar")
	HaploBoxBagBar.pack.scripts.OnClick(HaploBoxBagBar.pack)
	advance(0)
	eq(w:IsShown(), false, "and closed by it")
	eq(n.calls, 1, "only the game's own opening")
end)

test("after its X the next bags key opens the window, though the game still counts its bags as open", function()
	forever()
	local w = HB.Test.BagWindows().Bags
	ToggleAllBags()
	advance(0)
	w.close.scripts.OnClick(w.close)
	eq(W.open, true, "the game's hidden bags stay open")
	ToggleAllBags()
	advance(0)
	eq(w:IsShown(), true, "open again")
	ToggleAllBags()
	advance(0)
	eq(w:IsShown(), false, "closed again")
end)

test("a vendor opens and closes the window also after its X left the game's bags open", function()
	forever()
	local w = HB.Test.BagWindows().Bags
	OpenAllBags()
	advance(0)
	w.close.scripts.OnClick(w.close)
	OpenAllBags(MerchantFrame, true)
	advance(0)
	eq(w:IsShown(), true, "open at the vendor")
	CloseAllBags(MerchantFrame, true)
	advance(0)
	eq(w:IsShown(), false, "closed with it")
end)

test("one window closing the bags as another opens them, in the same frame: they close with the second", function()
	forever()
	local w = HB.Test.BagWindows().Bags
	OpenAllBags(MerchantFrame)
	advance(0)
	CloseAllBags(MerchantFrame)
	OpenAllBags(BankFrame)
	advance(0)
	eq(w:IsShown(), true, "still open")
	CloseAllBags(BankFrame)
	advance(0)
	eq(w:IsShown(), false, "closed with the second")
end)

test("a toggle that runs the game's other bag functions inside it counts once", function()
	ToggleBackpack = function() if W.open then CloseAllBags() else OpenAllBags() end end
	forever()
	local w = HB.Test.BagWindows().Bags
	for _, want in ipairs({ true, false, true }) do
		ToggleBackpack()
		advance(0)
		eq(w:IsShown(), want, "toggled")
	end
	ToggleBackpack = nil
end)

-- the game's opening for an item to pick: only fitting bags it counts as closed, and
-- its close only when it opened one
local function itemContext(fits)
	OpenBag = function() W.open = true end
	ItemButtonUtil = {
		ItemContextMatchResult = { Match = 1, Mismatch = 2 },
		GetItemContextMatchResultForContainer = function(bag) return bag == fits and 1 or 2 end,
		CloseFilteredBags = function() end,
	}
	OpenAllBagsMatchingContext = function()
		if not fits or W.open then return 0 end
		OpenBag(fits)
		return 1
	end
end

test("bags opened for an item to pick close with the window that asked, also after the X left them open", function()
	itemContext(0)
	forever()
	local w = HB.Test.BagWindows().Bags
	for _, when in ipairs({ "first", "after the X" }) do
		OpenAllBagsMatchingContext(MerchantFrame)
		advance(0)
		eq(w:IsShown(), true, "open, " .. when)
		ItemButtonUtil.CloseFilteredBags(MerchantFrame)
		advance(0)
		eq(w:IsShown(), false, "closed with it, " .. when)
		eq(W.open, true, "the game's bags still open")
	end
	ToggleAllBags()
	advance(0)
	OpenAllBagsMatchingContext(MerchantFrame)
	ItemButtonUtil.CloseFilteredBags(MerchantFrame)
	advance(0)
	eq(w:IsShown(), true, "bags open before stay open")
	OpenBag, OpenAllBagsMatchingContext, ItemButtonUtil = nil, nil, nil
end)

test("no bag holds a fitting item: nothing opens", function()
	itemContext(nil)
	forever()
	OpenAllBagsMatchingContext(MerchantFrame)
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), false, "closed")
	OpenBag, OpenAllBagsMatchingContext, ItemButtonUtil = nil, nil, nil
end)

test("the gamepad's direct toggle opens and closes the window, also inside the other toggles", function()
	ToggleBackpack_Combined = function() W.open = not W.open end
	ToggleBackpack = function() ToggleBackpack_Combined() end
	forever()
	local w = HB.Test.BagWindows().Bags
	for _, fn in ipairs({ "ToggleBackpack_Combined", "ToggleBackpack" }) do
		for _, want in ipairs({ true, false }) do
			_G[fn]()
			advance(0)
			eq(w:IsShown(), want, fn)
		end
	end
	ToggleBackpack_Combined, ToggleBackpack = nil, nil
end)

test("two clicks on the bag bar in one frame cancel out", function()
	forever()
	HB.ToggleBags()
	HB.ToggleBags()
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), false, "closed as before")
end)

test("where the game refuses to open bags, the window stays closed", function()
	forever()
	ContainerFrame_AllowedToOpenBags = function() return false end
	ToggleAllBags()
	OpenAllBags(MerchantFrame)
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), false, "closed")
	ContainerFrame_AllowedToOpenBags = nil
end)

test("a new bag slot in combat gets its button once combat ends", function()
	W.sizes = { [0] = 2 }
	forever()
	OpenAllBags()
	advance(0)
	eq(#bagButtons(), 2, "two slots")
	W.combat = true
	W.sizes[1] = 2
	fire("BAG_UPDATE_DELAYED")
	advance(0)
	eq(#bagButtons(), 2, "nothing made in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(0)
	eq(#bagButtons(), 4, "made after combat")
end)

test("the bank window uses the game's bank buttons; Blizzard's bank stays shown underneath", function()
	W.sizes = { [0] = 1, [6] = 2, [15] = 1 }
	forever()
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	eq(w:IsShown(), true, "bank window shown")
	assert(BankFrame:GetParent() ~= UIParent, "Blizzard's bank moved under a tiny frame")
	eq(BankFrame:IsShown(), true, "and still shown, for the deposit click")
	local bank = {}
	for _, f in ipairs(made) do if f.template == "CamelotBankItemButtonTemplate" and f.init then bank[#bank + 1] = f end end
	eq(#bank, 2, "the character's tab only (account bank not viewable)")
	eq(table.concat(bank[2].init, ","), "0,6,2", "Init(Character, tab, slot)")
	assert(bank[1].refreshed, "refreshed the game's way")
	fire("BANKFRAME_CLOSED")
	advance(0)
	eq(w:IsShown(), false, "closed with the bank")
	eq(BankFrame:GetParent(), UIParent, "Blizzard's bank back")
	W.accountBank = true
	fire("BANKFRAME_OPENED")
	advance(0)
	local account
	for _, f in ipairs(made) do if f.init and f.init[2] == 15 then account = f end end
	assert(account and account:IsShown(), "the account bank tab shown")
	for _, f in ipairs(made) do if f.init and f.init[2] == 6 then eq(f:IsShown(), true, "with the character's tab") end end
	eq(account.init[1], 2, "as the account bank")
	eq(account.point[4], 2 * (37 + 4), "right after the character's two slots, same row")
	w.close.scripts.OnClick(w.close)
	eq(W.bankClosedBy, "addon", "closing the window ends the bank visit")
end)

-- the bank's bag slots: 9 in all, slot 1 is the bank itself; bought ones hold a bag
local function bankSlotsGame(bought, cost, afford)
	Enum.BagIndex.Characterbanktab = -2
	C_Bank.FetchMaxNumBankTabs = function() return 9 end
	C_Bank.FetchPurchasedBankTabData = function()
		local out = {}
		for i = 1, bought do out[i] = { ID = 5 + i } end
		return out
	end
	C_Bank.FetchNextPurchasableBankTabData = function()
		if bought >= 9 then return nil end
		return { tabCost = cost, canAfford = afford }
	end
	C_Bank.BankBagTypeAndIDToInvSlot = function(_, slot) return 60 + slot end
	GetInventoryItemTexture = function(_, inv) return "bag" .. inv end
	C_Container.PickupContainerItem = function(bag, slot) W.picked = bag .. ":" .. slot end
	W.picked, W.bankAsked = nil, nil
	StaticPopup_Show = function() error("a question opened by addon code can not buy the slot") end
end

test("the bank window shows the bank's bag slots; a bought one picks its bag up, a locked one does nothing", function()
	W.sizes = { [0] = 1, [6] = 1, [7] = 1 }
	forever()
	bankSlotsGame(2, 10000, true)
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	eq(w.strip:IsShown(), true, "the slot row at the bank")
	local b = w.strip.buttons
	eq(#b, 8, "slots 2 to 9 (slot 1 is the bank)")
	eq(b[1].icon.texture, "bag63", "the bag in slot 2, from its inventory slot")
	eq(b[1].lock:IsShown(), false, "bought")
	eq(b[2].lock:IsShown(), true, "slot 3 locked")
	eq(b[2].icon.texture, nil, "no bag in a locked slot")
	b[1].scripts.OnClick(b[1])
	eq(W.picked, "-2:2", "picks slot 2's bag up the game's way")
	W.picked = nil
	b[2].scripts.OnClick(b[2])
	eq(W.picked, nil, "a locked slot picks nothing up")
	b[1].scripts.OnEnter(b[1])
	eq(w.hoverBag, 7, "hovering dims the other tabs")
	b[1].scripts.OnLeave(b[1])
	HB.Test.BagView("Bank", "Elya-Forever")
	eq(w.strip:IsShown(), false, "no slot row for another character")
end)

test("the next bank bag slot is bought by the game's own button", function()
	W.sizes = { [0] = 1, [6] = 1 }
	forever()
	bankSlotsGame(1, 10000, false)
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	eq(w.buySlot:IsShown(), true, "a slot to buy")
	assert(w.info:GetText():find("bag slot"), "its cost in the footer")
	eq(w.info.textColor[2], 0.3, "red when it can not be paid")
	w.buySlot.scripts.OnClick(w.buySlot)
	eq(W.bankAsked, Enum.BankType.Character, "the game's click asks, for the character's bank")
	fire("BANKFRAME_CLOSED")
	bankSlotsGame(9, 10000, true)
	fire("BANKFRAME_OPENED")
	advance(0)
	eq(w.buySlot:IsShown(), false, "every slot bought: nothing to buy")
	eq(w.info:GetText(), "", "and no cost")
end)

test("the Blizzard bank button gives the default bank back for the visit", function()
	W.sizes = { [0] = 1, [6] = 1 }
	forever()
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	w.blizzardBank.scripts.OnClick(w.blizzardBank)
	eq(BankFrame:GetParent(), UIParent, "default bank visible")
	eq(w:IsShown(), false, "window hidden")
	eq(W.bankClosedBy, nil, "the bank visit goes on")
end)

-- the Skins part on too: the bank skinned at login stays so while Bags parks it and gives it back
test("the Blizzard bank button gives back the bank in the Skins look", function()
	W.sizes = { [0] = 1, [6] = 1 }
	local ours, art = {}, nil
	local create, signIn = CreateFrame, login
	CreateFrame = function(kind, name, parent, ...)
		local f = create(kind, name, parent, ...)
		if parent then ours[parent] = f end
		return f
	end
	login = function(...)
		BankFrame.HasAnySecretAspect = function() return false end   -- the game's frames answer it; the stub's do not
		art = BankFrame:CreateTexture()
		return signIn(...)
	end
	forever({ modules = { bags = true, skins = true } })
	CreateFrame, login = create, signIn
	local backdrop = ours[BankFrame]
	eq(art.alpha, 0, "skinned at login")
	fire("BANKFRAME_OPENED")
	advance(0)
	eq(BankFrame:GetParent() ~= UIParent, true, "parked by the bag window")
	local w = HB.Test.BagWindows().Bank
	w.blizzardBank.scripts.OnClick(w.blizzardBank)
	eq(BankFrame:GetParent(), UIParent, "given back")
	eq(art.alpha, 0, "its art still faded")
	eq(backdrop ~= nil and backdrop:GetParent() == BankFrame, true, "our backdrop on it")
end)

test("another character's bags show as plain buttons that do nothing on a click", function()
	W.sizes = { [0] = 2 }
	HaploBoxItems = { format = 1, chars = { ["Elya-Forever"] = { bags = { [0] = { [1] = "6948", [3] = "2589;20" } }, scanned = { bags = 1 } } } }
	C_Item = C_Item or {}
	C_Item.GetItemIconByID = function(id) return "icon" .. id end
	forever()
	OpenAllBags()
	advance(0)
	HB.Test.BagView("Bags", "Elya-Forever")
	for _, b in ipairs(bagButtons()) do eq(b:IsShown(), false, "live buttons hidden") end
	local w = HB.Test.BagWindows().Bags
	local plain = w.plain
	eq(#plain, 3, "slots up to the last one seen")
	eq(plain[1].template, nil, "not the item template")
	eq(plain[1].link, "item:6948", "tooltip link")
	eq(plain[3].count:GetText(), 20, "count")
	eq(plain[1].scripts.OnClick, nil, "no click")
	HB.Test.BagView("Bags", "Haplo")
	eq(plain[1]:IsShown(), false, "back to live")
end)

test("an offline bank never shows the bags when the bank was never seen", function()
	W.sizes = { [0] = 2 }
	HaploBoxItems = { format = 1, chars = { ["Elya-Forever"] = { bags = { [0] = { [1] = "6948" } }, scanned = { bags = 1 } } } }
	forever()
	local w = HB.Test.BagWindows().Bank
	w:Show()
	HB.Test.BagView("Bank", "Elya-Forever")
	for _, b in ipairs(w.plain) do eq(b:IsShown(), false, "nothing from the bags") end
end)

test("without the game's bank button Blizzard's bank stays", function()
	W.sizes = { [0] = 1, [6] = 1 }
	forever()
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		if template == "CamelotBankItemButtonTemplate" then error("unknown template") end
		return create(kind, name, parent, template)
	end
	fire("BANKFRAME_OPENED")
	advance(0)
	CreateFrame = create
	eq(BankFrame:GetParent(), UIParent, "default bank left in place")
	eq(HB.Test.BagWindows().Bank:IsShown(), false, "no bank window")
end)

test("a bank tab taller than the screen scrolls inside a window that fits", function()
	W.sizes = { [0] = 1, [6] = 98 }
	forever()
	UIParent.height = 360
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	assert(w.height <= 320, "window fits the screen: " .. tostring(w.height))
	assert(w.content.height > w.height, "the grid is taller and scrolls")
	eq(w.content:GetParent(), w.scroll, "inside the scroll area")
end)

test("an error while the bank window builds gives the game's bank back", function()
	W.sizes = { [0] = 1, [6] = 1 }
	forever()
	local w = HB.Test.BagWindows().Bank
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		if template == "CamelotBankItemButtonTemplate" and name then error("broken") end
		return create(kind, name, parent, template)
	end
	fire("BANKFRAME_OPENED")
	advance(0)
	CreateFrame = create
	eq(BankFrame:GetParent(), UIParent, "default bank back")
	eq(w:IsShown(), false, "window closed")
	eq(W.bankClosedBy, nil, "the visit goes on")
end)

test("every bank tab shows at once; each button keeps its own tab and slot", function()
	W.sizes = { [0] = 1 }
	for bag = 6, 23 do W.sizes[bag] = 3 end
	W.accountBank = true
	forever({ bagColumns = "8" })
	fire("BANKFRAME_OPENED")
	advance(0)
	local shown, seen = 0, {}
	for _, f in ipairs(made) do
		if f.init and f:IsShown() then
			shown = shown + 1
			local id = f.init[2] .. ":" .. f.init[3]
			assert(not seen[id], "one button per tab and slot: " .. id)
			seen[id] = true
			eq(f.init[1], f.init[2] >= 15 and 2 or 0, "bank type of tab " .. f.init[2])
		end
	end
	eq(shown, 18 * 3, "every slot of every tab")
end)

-- a slot's grid cell from its TOPLEFT offset
local function cellOf(b) return math.floor(-b.point[5] / 41 + 0.5), math.floor(b.point[4] / 41 + 0.5) end

test("one grid by default: the next bag goes on in the same row; split starts a new row", function()
	W.sizes = { [0] = 12, [1] = 3 }
	forever({ bagColumns = "8" })
	OpenAllBags()
	advance(0)
	local function find(bag, slot)
		for _, b in ipairs(bagButtons()) do if b.bagAttr == bag and b.slot == slot then return b end end
	end
	local r, c = cellOf(find(1, 1))
	eq(r .. "," .. c, "1,4", "bag 1 starts mid-row after the backpack's 12 slots")
	HB.SetOption("bagLayout", "split")
	advance(0)
	r, c = cellOf(find(1, 1))
	eq(r .. "," .. c, "2,0", "split: its own row")
	r, c = cellOf(find(0, 12))
	eq(r .. "," .. c, "1,3", "the backpack itself is unchanged")
end)

test("the keyring shows only the slots the game gives it", function()
	W.sizes = { [0] = 2, [-1] = 32 }
	C_ActionBar = { ShouldShowKeyring = function() return true end }
	GetKeyRingSize = function() return 4 end
	forever()
	OpenAllBags()
	advance(0)
	local keys = 0
	for _, b in ipairs(bagButtons()) do if b.bagAttr == -1 and b:IsShown() then keys = keys + 1 end end
	eq(keys, 4, "GetKeyRingSize slots, not the container's 32")
	GetKeyRingSize = function() return 0 end
	fire("BAG_UPDATE_DELAYED")
	advance(0)
	keys = 0
	for _, b in ipairs(bagButtons()) do if b.bagAttr == -1 and b:IsShown() then keys = keys + 1 end end
	eq(keys, 0, "an empty keyring shows no slots")
	GetKeyRingSize, C_ActionBar = nil, nil
end)

test("a picker with no value shows no text, not nil", function()
	forever()
	local w = HB.Test.BagWindows().Bags
	w.who:SetValue(nil)
	eq(w.who:GetText(), "", "no literal nil")
end)

test("the bank seen on a quick visit shows away from the bank, without a reload", function()
	W.sizes = { [0] = 1, [6] = 2 }
	W.items = { ["6:2"] = { itemID = 2589, stackCount = 5, iconFileID = 1 } }
	forever()
	fire("BANKFRAME_OPENED")
	fire("BANKFRAME_CLOSED")   -- before any timer runs
	advance(1)
	OpenAllBags()
	advance(0)
	local bags = HB.Test.BagWindows().Bags
	bags.bankButton.scripts.OnClick(bags.bankButton)
	local w = HB.Test.BagWindows().Bank
	eq(w:IsShown(), true, "bank window away from the bank")
	eq(w.plain[2].link, "item:2589", "the slot seen")
	assert(HaploBoxItems.chars.Haplo.scanned.bank, "the visit is recorded as seen")
	eq(w.sortButton:IsShown(), false, "no sorting away from the bank")
end)

test("Sort uses the game's sort: bags at once, bank per type, asking first when the game's choice says so", function()
	W.sizes = { [0] = 2, [6] = 1, [15] = 1 }
	local calls = {}
	forever()
	C_Container.SortBags = function() calls[#calls + 1] = "bags" end
	C_Container.SortBank = function(t) calls[#calls + 1] = "bank" .. t end
	C_Bank.FetchNumPurchasedBankTabs = function() return 1 end
	OpenAllBags()
	advance(0)
	local bags = HB.Test.BagWindows().Bags
	eq(bags.sortButton:IsShown(), true, "Sort on the live bags")
	eq(bags.sortButton.point[2], bags.findButton or bags.bankButton, "on the title row, left of Find or Bank")
	eq(bags.title.points.RIGHT[2], bags.sortButton, "the title stops short of Sort")
	eq(bags.stripButton.point[1], "BOTTOMRIGHT", "the bag strip button in the footer corner")
	eq(bags.stripButton.point[3], 1, "centred in the footer")
	for _, key in ipairs({ "sortButton", "stripButton", "bankButton", "blizzardBank" }) do eq(bags[key].height, 22, key .. ": the kit's height") end
	local bank = HB.Test.BagWindows().Bank
	for _, key in ipairs({ "sortButton", "sortAccount", "buySlot", "blizzardBank" }) do eq(bank[key].height, 22, "bank " .. key .. ": the kit's height") end
	eq(bank.sortButton.point[3], 1, "the bank's Sort centred in its footer")
	bags.sortButton.scripts.OnClick(bags.sortButton)
	eq(calls[1], "bags", "SortBags")
	W.combat = true
	bags.sortButton.scripts.OnClick(bags.sortButton)
	eq(#calls, 1, "not in combat")
	W.combat = false
	W.accountBank = true
	local confirm = false
	C_CVar.GetCVarBool = function(name) return name == "bankConfirmTabCleanUp" and confirm end
	fire("BANKFRAME_OPENED")
	advance(0)
	local w = HB.Test.BagWindows().Bank
	eq(w.sortAccount:IsShown(), true, "Sort A with the account bank")
	w.sortButton.scripts.OnClick(w.sortButton)
	eq(calls[2], "bank0", "the character's bank only")
	confirm = true
	w.sortAccount.scripts.OnClick(w.sortAccount)
	eq(#calls, 2, "asks first")
	HB.Test.Answer(true)
	eq(calls[3], "bank2", "the account bank after yes")
	w.sortAccount.scripts.OnClick(w.sortAccount)
	fire("BANKFRAME_CLOSED")
	advance(0)
	fire("BANKFRAME_OPENED")
	advance(0)
	HB.Test.Answer(true)
	eq(#calls, 3, "a question from an ended visit is gone, even after the bank opens again")
	C_CVar.GetCVarBool = nil
	C_Container.SortBags, C_Container.SortBank = nil, nil
end)

test("a redraw while an item is dragged never hides the buttons under the drag", function()
	W.sizes = { [0] = 4 }
	forever()
	OpenAllBags()
	advance(0)
	local hides = 0
	for _, b in ipairs(bagButtons()) do
		local hide = b.Hide
		b.Hide = function(self) hides = hides + 1 return hide(self) end
	end
	fire("ITEM_LOCK_CHANGED", 0, 1)   -- the pickup at drag start
	advance(0)
	fire("ITEM_LOCK_CHANGED", 0, 3)   -- the drop
	advance(0)
	eq(hides, 0, "source and destination stay shown")
	W.sizes[0] = 2
	fire("BAG_UPDATE_DELAYED")
	advance(0)
	eq(hides, 2, "only the slots that went are hidden")
end)

test("the bag window moves by dragging it and keeps the place", function()
	forever()
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	w.GetLeft = function() return 100 end
	w.GetBottom = function() return 200 end
	w.GetWidth = function() return 300 end
	w.GetHeight = function() return 150 end
	w.scripts.OnDragStart(w)
	w.scripts.OnDragStop(w)
	eq(HB.layout.bagsPos[1] .. "," .. HB.layout.bagsPos[2], "100,350", "top-left corner saved")
	HB.layout.bagsPos = nil
	w.scripts.OnDragStart(w)
	local before = HB.layout
	HB.layout = {}   -- another layout while held
	w.scripts.OnDragStop(w)
	eq(HB.layout.bagsPos, nil, "nothing saved into the other layout")
	eq(before.bagsPos, nil, "nor into the old one")
	HB.layout = before
	-- a profile change to another layout and back while held: still nothing saved
	w.scripts.OnDragStart(w)
	local a = HB.layout
	HB.layout = {}
	HB.Notify("ProfileChanged")
	HB.layout = a
	HB.Notify("ProfileChanged")
	w.scripts.OnDragStop(w)
	eq(a.bagsPos, nil, "A to B to A while held saves nothing")
	-- closed while held
	w.scripts.OnDragStart(w)
	w:Hide()
	w.scripts.OnDragStop(w)
	eq(a.bagsPos, nil, "a window closed while held saves nothing")
end)

local function typeSearch(w, text)
	w.search:SetText(text)
	for _, fn in ipairs(w.search.hooks and w.search.hooks.OnTextChanged or {}) do fn(w.search) end
end
local function slot(bag, s)
	for _, b in ipairs(bagButtons()) do if b.bagAttr == bag and b.slot == s then return b end end
end

test("the search dims what does not match; switched off, it clears and gives its row back", function()
	W.sizes = { [0] = 3 }
	W.items = { ["0:1"] = { itemID = 2589, stackCount = 1, iconFileID = 1, itemName = "Linen Cloth", hyperlink = "item:2589" },
		["0:2"] = { itemID = 118, stackCount = 1, iconFileID = 1, itemName = "Minor Healing Potion", hyperlink = "item:118" } }
	forever()
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	eq(w.search:IsShown(), true, "search row shown")
	typeSearch(w, "LINEN")
	eq(slot(0, 1).alpha, 1, "a match stays")
	eq(slot(0, 2).alpha, 0.25, "no match: dimmed")
	eq(slot(0, 3).alpha, 0.25, "an empty slot: dimmed")
	local withRow = w.height
	HB.SetOption("bagSearch", false)
	advance(0)
	eq(w.search:IsShown(), false, "row hidden")
	eq(w.search:GetText(), "", "text cleared")
	eq(slot(0, 2).alpha, 1, "dimming gone")
	eq(withRow - w.height, 24, "the window gives the row's height back")
end)

test("the bag strip picks up and puts bags, and hovering one dims the others; search and hover dim apart", function()
	W.sizes = { [0] = 2, [1] = 2 }
	W.items = { ["0:1"] = { itemID = 2589, stackCount = 1, iconFileID = 1, itemName = "Linen Cloth", hyperlink = "item:2589" },
		["1:1"] = { itemID = 2589, stackCount = 1, iconFileID = 1, itemName = "Linen Cloth", hyperlink = "item:2589" } }
	local did = {}
	PickupBagFromSlot = function(inv) did[#did + 1] = "pick" .. inv end
	PutItemInBag = function(inv) did[#did + 1] = "put" .. inv end
	local holding = false
	CursorHasItem = function() return holding end
	forever()
	C_Container.ContainerIDToInventoryID = function(bag) return 30 + bag end
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	eq(w.strip:IsShown(), false, "closed at first")
	w.stripButton.scripts.OnClick(w.stripButton)
	eq(w.strip:IsShown(), true, "opened from the footer")
	local b1 = w.strip.buttons[1]
	eq(b1.bag, 1, "first bag slot")
	b1.scripts.OnClick(b1)
	holding = true
	b1.scripts.OnClick(b1)
	b1.scripts.OnReceiveDrag(b1)
	eq(table.concat(did, ","), "pick31,put31,put31", "the game's own bag slot actions")
	W.combat = true
	b1.scripts.OnClick(b1)
	eq(#did, 3, "nothing in combat")
	W.combat = false
	b1.scripts.OnEnter(b1)
	eq(slot(0, 1).alpha, 0.25, "another bag's slot dims")
	eq(slot(1, 2).alpha, 1, "the hovered bag's slots stay")
	typeSearch(w, "linen")
	eq(slot(1, 2).alpha, 0.25, "empty slot of the hovered bag: dimmed by the search")
	w.stripButton.scripts.OnClick(w.stripButton)   -- strip closed while hovered
	eq(slot(0, 1).alpha, 1, "hover dim gone, the search match stays")
	eq(slot(0, 2).alpha, 0.25, "the search dim stays")
	PickupBagFromSlot, PutItemInBag, CursorHasItem, C_Container.ContainerIDToInventoryID = nil, nil, nil, nil
end)

test("hovering the gold lists every character's gold and the total; switched off it shows nothing", function()
	HaploBoxItems = { format = 1, chars = { Elya = { money = 50000, scanned = {} }, Nyra = { money = 0, scanned = {} }, Odd = { scanned = {} } } }
	W.money = 20000
	forever()
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	GameTooltip.lines = nil
	w.goldHover.scripts.OnEnter(w.goldHover)
	local l = GameTooltip.lines or {}
	eq(#l, 5, "title, three characters with known gold (a zero one too), total: " .. table.concat(l, " / "))
	assert(l[2]:find("^Elya"), "most first")
	assert(l[3]:find("^Haplo"), "this character, live gold")
	assert(l[4]:find("^Nyra"), "zero gold listed")
	assert(l[5]:find("^Total"), "total last")
	eq(GameTooltip:IsShown(), true, "tooltip open")
	HB.SetOption("bagGoldTooltip", false)   -- switched off while it shows
	advance(0)
	eq(GameTooltip:IsShown(), false, "the open tooltip goes")
	eq(w.goldHover:IsShown(), false, "and the hover target with it")
	HB.SetOption("bagGoldTooltip", true)
	advance(0)
	HaploBoxItems.chars.Elya.money = 0
	W.money = 0
	GameTooltip.lines = nil
	w.goldHover.scripts.OnEnter(w.goldHover)
	l = GameTooltip.lines or {}
	assert(l[#l] and l[#l]:find("^Total"), "an all-zero team still gets its tooltip")
end)

test("item level on gear, set marks and empty-slot tints; each switch takes them away", function()
	W.sizes = { [0] = 2, [5] = 1 }
	W.items = { ["0:1"] = { itemID = 50, stackCount = 1, iconFileID = 1, quality = 2, itemName = "Sword", hyperlink = "item:50" } }
	ITEM_QUALITY_COLORS = { [2] = { r = 0.1, g = 1, b = 0 } }
	C_Item.GetItemInfoInstant = function(link) return 50, "Weapon", "", "", 1, link == "item:50" and 2 or 0 end
	C_Item.GetDetailedItemLevelInfo = function() return 25 end
	forever()
	C_Container.GetContainerItemEquipmentSetInfo = function(bag, s) return bag == 0 and s == 1 end
	C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
	OpenAllBags()
	advance(0)
	local sword, reagent = slot(0, 1), slot(5, 1)
	eq(sword.hbLevel:GetText(), 25, "item level")
	eq(sword.hbLevel.textColor[2], 1, "in its quality colour")
	eq(sword.hbSet:IsShown(), true, "set mark")
	eq(reagent.hbTint:IsShown(), true, "an empty reagent bag slot is tinted")
	eq(slot(0, 2).hbTint:IsShown(), false, "a normal empty slot is not")
	HB.SetOption("bagItemLevel", false)
	HB.SetOption("bagSlotColors", false)
	advance(0)
	eq(sword.hbLevel:GetText(), "", "no item level")
	eq(sword.hbSet:IsShown(), false, "no set mark")
	eq(reagent.hbTint:IsShown(), false, "no tint")
	C_Item.GetItemInfoInstant, C_Item.GetDetailedItemLevelInfo, ITEM_QUALITY_COLORS = nil, nil, nil
	C_Container.GetContainerItemEquipmentSetInfo = nil
end)

test("an offline slot's edge takes its quality colour", function()
	W.sizes = { [0] = 1 }
	W.itemInfo = { [6948] = { "Hearthstone", 1, 1 }, [50] = { "Sword", 2, 1 } }
	ITEM_QUALITY_COLORS = { [1] = { r = 1, g = 1, b = 1 }, [2] = { r = 0.1, g = 1, b = 0 } }
	HaploBoxItems = { format = 1, chars = { Elya = { bags = { [0] = { [1] = "50", [2] = "6948" } }, scanned = { bags = 1 } } } }
	forever()
	OpenAllBags()
	advance(0)
	HB.Test.BagView("Bags", "Elya")
	local w = HB.Test.BagWindows().Bags
	eq(w.plain[1].hbBorder.top.color[2], 1, "green edge for the uncommon sword")
	eq(w.plain[1].hbBorder.top.color[1], 0.1, "its red part")
	eq(w.plain[1].hbBorder.bg.color[1], HB.Style.COLORS.footer[1], "the slot's fill stays")
	ITEM_QUALITY_COLORS = nil
	HB.Test.BagView("Bags", "Elya")
	eq(w.plain[1].hbBorder.top.color[1] + w.plain[1].hbBorder.top.color[2], 0, "no quality colour: the black neutral edge")
end)

local function shownTitles(w)
	local out = {}
	for _, t in ipairs(w.titles) do if t:IsShown() then out[#out + 1] = t:GetText() end end
	return table.concat(out, ",")
end
local function categoryItems()
	W.sizes = { [0] = 6, [1] = 3 }
	W.items = {
		["0:1"] = { itemID = 118, stackCount = 2, iconFileID = 1, quality = 1, itemName = "Potion", hyperlink = "item:118" },
		["0:2"] = { itemID = 50, stackCount = 1, iconFileID = 1, quality = 2, itemName = "Sword", hyperlink = "item:50" },
		["0:3"] = { itemID = 51, stackCount = 1, iconFileID = 1, quality = 3, itemName = "Axe", hyperlink = "item:51" },
		["0:4"] = { itemID = 52, stackCount = 1, iconFileID = 1, quality = 0, itemName = "Broken Sword", hyperlink = "item:52" },
		["1:1"] = { itemID = 2589, stackCount = 5, iconFileID = 1, quality = 1, itemName = "Linen Cloth", hyperlink = "item:2589" },
	}
	local class = { [118] = 0, [50] = 2, [51] = 2, [52] = 2, [2589] = 7 }
	C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, class[tonumber(id) or tonumber(tostring(id):match("%d+"))] end
end

test("categories: items under titles by kind, best quality first, junk apart, one empty slot per bag", function()
	categoryItems()
	forever({ bagLayout = "categories", bagColumns = "8" })
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	eq(shownTitles(w), "Equipment (2),Consumables (1),Trade goods (1),Junk (1),Empty (4)", "sections in order")
	local axe, sword = slot(0, 3), slot(0, 2)
	eq(axe.bagAttr .. ":" .. axe.slot, "0:3", "the game's button keeps its bag and slot")
	assert(axe.point[4] < sword.point[4], "the better item first")
	eq(slot(0, 5).hbFree:GetText(), 2, "the backpack's empty target carries its 2 free slots")
	eq(slot(1, 2).hbFree:GetText(), 2, "bag 1 has its own empty target")
	local s6 = slot(0, 6)
	eq(s6 == nil or not s6:IsShown(), true, "the other empty slots are not shown")
	HB.SetOption("bagLayout", "one")
	advance(0)
	eq(shownTitles(w), "", "titles gone in one grid")
	eq(slot(0, 6):IsShown(), true, "every slot back")
	eq(slot(0, 5).hbFree:GetText(), "", "no free count in the grid")
	C_Item.GetItemInfoInstant = nil
end)

test("categories hold still while an item is on the cursor, and lay out again when it is let go", function()
	categoryItems()
	local holding = false
	CursorHasItem = function() return holding end
	forever({ bagLayout = "categories", bagColumns = "8" })
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	local target = slot(0, 5)   -- the backpack's empty target
	local place = target.point[4] .. "," .. target.point[5]
	holding = true
	W.items["0:5"] = W.items["0:1"]   -- the potion moves there while held
	W.items["0:1"] = nil
	fire("ITEM_LOCK_CHANGED", 0, 1)
	advance(0)
	eq(target:IsShown(), true, "the drop target stays")
	eq(target.point[4] .. "," .. target.point[5], place, "in its place")
	holding = false
	fire("CURSOR_CHANGED")
	advance(0)
	eq(shownTitles(w), "Equipment (2),Consumables (1),Trade goods (1),Junk (1),Empty (4)", "laid out again")
	-- a window opened while an item is held still gets its first layout
	w:Hide()
	holding = true
	OpenAllBags()
	advance(0)
	eq(shownTitles(w), "Equipment (2),Consumables (1),Trade goods (1),Junk (1),Empty (4)", "first layout while held")
	-- another character's view never reuses the live placements
	HaploBoxItems = { format = 1, chars = { Elya = { bags = { [0] = { [1] = "50" } }, scanned = { bags = 1 } } } }
	HB.Test.BagView("Bags", "Elya")
	eq(shownTitles(w), "Equipment (1)", "offline categories, no empty section")
	CursorHasItem, C_Item.GetItemInfoInstant = nil, nil
end)

test("categories: an unreadable slot stays reachable and never counts as free", function()
	W.sizes = { [0] = 2 }
	forever({ bagLayout = "categories" })
	local get = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function(bag, s) if s == 1 then error("not loaded") end return get(bag, s) end
	OpenAllBags()
	advance(0)
	local w = HB.Test.BagWindows().Bags
	eq(shownTitles(w), "Other (1),Empty (1)", "the unreadable slot under Other, one free")
	eq(slot(0, 1):IsShown(), true, "reachable")
	eq(slot(0, 1).hbFree:GetText(), "", "no free count on it")
	eq(slot(0, 2).hbFree:GetText(), 1, "the real empty slot is the target")
end)

test("categories: reopening while an item is held lays out afresh", function()
	categoryItems()
	local holding = false
	CursorHasItem = function() return holding end
	forever({ bagLayout = "categories", bagColumns = "8" })
	OpenAllBags()
	advance(0)
	eq(slot(0, 5).hbFree:GetText(), 2, "two free in the backpack")
	CloseAllBags()
	advance(0)
	W.items["0:5"] = { itemID = 118, stackCount = 1, iconFileID = 1, quality = 1, itemName = "Potion", hyperlink = "item:118" }
	holding = true
	OpenAllBags()
	advance(0)
	eq(slot(0, 5).hbFree:GetText(), "", "the filled slot no longer advertises free slots")
	eq(slot(0, 6):IsShown(), true, "the real empty slot is shown")
	eq(slot(0, 6).hbFree:GetText(), 1, "with its count")
	CursorHasItem, C_Item.GetItemInfoInstant = nil, nil
end)

test("the bag window's Find button opens the item search", function()
	forever()
	local bags = HB.Test.BagWindows().Bags
	assert(bags.findButton, "Find button with the item search on")
	bags.findButton.scripts.OnClick(bags.findButton)
	assert(HB.Test.ItemSearch():IsShown(), "item search shown")
end)

test("at eight slots a row with Find, the bag window stays wide enough for its title beside the header buttons", function()
	forever({ modules = { bags = true, itemsearch = true } })
	HB.SetOption("bagColumns", "8")
	OpenAllBags()
	advance(0)
	local bags = HB.Test.BagWindows().Bags
	eq(bags.findButton.height, 22, "Find: the kit's height")
	eq(bags.findButton ~= nil, true, "Find made only with the item search")
	local buttons = 0   -- each with its gap to the next, the close button's with its inset
	for _, b in ipairs({ bags.sortButton, bags.bankButton, bags.who, bags.close, bags.findButton }) do buttons = buttons + b:GetWidth() + 4 end
	local room = bags:GetWidth() - buttons - 8 - 4   -- the title's left inset and its gap to Sort
	eq(room, 90, "room for the title")
end)

test("at eight slots a row without Find, the bag window stays wide enough for its title beside the header buttons", function()
	forever({ modules = { bags = true, itemsearch = false } })
	HB.SetOption("bagColumns", "8")
	OpenAllBags()
	advance(0)
	local bags = HB.Test.BagWindows().Bags
	eq(bags.findButton ~= nil, false, "Find made only with the item search")
	local buttons = 0   -- each with its gap to the next, the close button's with its inset
	for _, b in ipairs({ bags.sortButton, bags.bankButton, bags.who, bags.close, bags.findButton }) do buttons = buttons + b:GetWidth() + 4 end
	local room = bags:GetWidth() - buttons - 8 - 4   -- the title's left inset and its gap to Sort
	eq(room, 90, "room for the title")
end)

test("bag bar: the game's put away, HaploBox's hidden until /hb bagbar, bottom right; no minimap part needed", function()
	forever()
	eq(HB.Kit.IsParked(BagsBar), true, "the game's bag bar put away")
	local bar = HaploBoxBagBar
	eq(bar:IsShown(), false, "hidden at first")
	eq(bar.point[1] .. "," .. bar.point[3] .. "," .. bar.point[4] .. "," .. bar.point[5], "BOTTOMRIGHT,BOTTOMRIGHT,-4,4", "bottom right")
	SlashCmdList.HAPLOBOX("bagbar")
	eq(bar:IsShown(), true, "shown by /hb bagbar")
	eq(#bar.strip.buttons, 5, "the four bags and the reagent bag beside the backpack")
	eq(bar.keyring, nil, "no keyring where the game offers none")
	bar.pack.scripts.OnClick(bar.pack)
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), true, "the backpack button opens the bag window")
	SlashCmdList.HAPLOBOX("bagbar")
	eq(bar:IsShown(), false, "hidden again")
end)

test("bag bar switched off: the game's bar back, HaploBox's hidden, /hb bagbar says so; on again puts it away", function()
	forever()
	SlashCmdList.HAPLOBOX("bagbar")
	HB.SetOption("bagBar", false)
	eq(HB.Kit.IsParked(BagsBar), false, "the game's bag bar back")
	eq(BagsBar:GetParent(), UIParent, "where it was")
	eq(HaploBoxBagBar:IsShown(), false, "HaploBox's hidden")
	SlashCmdList.HAPLOBOX("bagbar")
	eq(HaploBoxBagBar:IsShown(), false, "not shown while off")
	eq(printedMatching("the bag bar is off"), 1, "says so")
	UIParent:SetSize(1600, 896)
	HB.Unlock.Open()
	eq(HaploBoxBagBar:IsShown(), false, "unlock mode shows only its mover while it is off")
	assert(HB.Test.UnlockMover("bagbar"), "a mover to place it before switching it on")
	HB.SetOption("bagBar", true)
	eq(HB.Kit.IsParked(BagsBar), true, "put away again")
	HB.SetOption("bagBar", false)
	eq(HaploBoxBagBar:IsShown(), false, "switched off while unlocked: hidden")
	HB.Unlock.Close()
	eq(HaploBoxBagBar:IsShown(), false, "still hidden after unlock mode")
	UIParent.width, UIParent.height = nil, nil
end)

test("bag bar off from the start: the same as switched off later", function()
	UIParent:SetSize(1600, 896)
	forever({ modules = { bags = true }, bagBar = false })
	eq(HB.Kit.IsParked(BagsBar), false, "the game's bag bar stays")
	HB.Unlock.Open()
	eq(HaploBoxBagBar:IsShown(), false, "unlock mode shows only its mover")
	assert(HB.Test.UnlockMover("bagbar"), "its mover")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("bag bar: the button beside the minimap shows with it and toggles it", function()
	forever({ modules = { bags = true, minimap = true } })
	local b = HB.Test.MinimapSystemButton("BagBar")
	assert(b and b:IsShown(), "the bag bar button beside the minimap")
	eq(b.normalTex.texture, "Interface\\AddOns\\HaploBox\\Media\\system-bagbar", "its own icon")
	b.scripts.PostClick(b)
	eq(HaploBoxBagBar:IsShown(), true, "a click shows the bar")
	b.scripts.PostClick(b)
	eq(HaploBoxBagBar:IsShown(), false, "another hides it")
	HB.SetOption("bagBar", false)
	eq(b:IsShown(), false, "no button while the bag bar is off")
	HB.SetOption("bagBar", true)
	eq(b:IsShown(), true, "back when it is on again")
end)

test("bag bar: without the Bag window part the game's bar stays and the minimap has no button for it", function()
	forever({ modules = { minimap = true } })
	eq(HB.Kit.IsParked(BagsBar), false, "the game's bag bar stays")
	eq(HB.Test.MinimapSystemButton("BagBar"), nil, "no button")
	eq(HaploBoxBagBar, nil, "no HaploBox bar")
end)

test("bag bar: unlock mode shows it and moves it; the place stays in the layout", function()
	UIParent:SetSize(1600, 896)
	forever()
	HB.Unlock.Open()
	eq(HaploBoxBagBar:IsShown(), true, "shown while unlocked")
	local m = HB.Test.UnlockMover("bagbar")
	m.scripts.OnDragStart(m)
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 300)
	m.scripts.OnDragStop(m)
	local p = HB.layout.bagBarPos
	eq(p[1], 400, "kept as a corner")
	HB.Unlock.Close()
	eq(HaploBoxBagBar:IsShown(), false, "hidden again")
	eq(HaploBoxBagBar.point[4] .. "," .. HaploBoxBagBar.point[5], p[1] .. "," .. p[2], "at its new place")
	UIParent.width, UIParent.height = nil, nil
end)

test("bag bar: the keyring where the game offers it; a click opens it or puts the held key on it", function()
	C_ActionBar = C_ActionBar or {}
	local had = C_ActionBar.ShouldShowKeyring
	C_ActionBar.ShouldShowKeyring = function() return true end
	local did = {}
	PutKeyInKeyRing = function() did[#did + 1] = "put" end
	forever()
	local k = HaploBoxBagBar.keyring
	assert(k, "a keyring button")
	eq(HaploBoxBagBar.width, 5 + 34 * 7 + 1, "the bar fits it")
	k.scripts.OnClick(k)
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), true, "a click opens the bag window, keys and all")
	CursorHasItem = function() return true end
	k.scripts.OnClick(k)
	k.scripts.OnReceiveDrag(k)
	eq(table.concat(did, ","), "put,put", "puts held keys on it")
	CursorHasItem, PutKeyInKeyRing = nil, nil
	C_ActionBar.ShouldShowKeyring = had
end)

test("opening and closing the bags plays the game's bag sounds; an unlock-mode preview plays none", function()
	SOUNDKIT.IG_BACKPACK_OPEN, SOUNDKIT.IG_BACKPACK_CLOSE = 862, 863
	ToggleBackpack = function() W.open = not W.open ContainerFrame1:SetShown(W.open) end
	UIParent:SetSize(1600, 896)
	forever()
	W.sounds = {}
	HB.Unlock.Open()
	eq(HB.Test.BagWindows().Bags:IsShown(), true, "previewed while unlocked")
	HB.Unlock.Close()
	eq(#W.sounds, 0, "no sound for the preview")
	HB.Unlock.Open()
	ToggleBackpack()   -- the bags key while the preview shows the window
	advance(0.1)
	eq(W.sounds[#W.sounds], 862, "the open sound even though the window was shown already")
	ToggleBackpack()
	advance(0.1)
	eq(W.sounds[#W.sounds], 863, "the close sound")
	HB.Unlock.Close()
	eq(#W.sounds, 2, "one each, nothing more when unlock mode closes")
	W.sounds = {}
	ToggleAllBags()
	advance(0.1)
	eq(HB.Test.BagWindows().Bags:IsShown(), true, "the bag window opens")
	eq(W.sounds[#W.sounds], 862, "the open sound")
	ToggleAllBags()
	advance(0.1)
	eq(HB.Test.BagWindows().Bags:IsShown(), false, "closed")
	eq(W.sounds[#W.sounds], 863, "the close sound")
	eq(#W.sounds, 2, "one sound each")
	SOUNDKIT.IG_BACKPACK_OPEN, SOUNDKIT.IG_BACKPACK_CLOSE = nil, nil
	ToggleBackpack = nil
	UIParent.width, UIParent.height = nil, nil
end)

-- the trade window's show and hide, as the game runs its scripts
local function tradeWindow(shown)
	for _, fn in ipairs(TradeFrame.hooks and TradeFrame.hooks[shown and "OnShow" or "OnHide"] or {}) do fn(TradeFrame) end
	advance(0)
end

test("the bags open with a trade window and close with it", function()
	forever()
	local w = HB.Test.BagWindows().Bags
	tradeWindow(true)
	eq(w:IsShown(), true, "open at the trade")
	tradeWindow(false)
	eq(w:IsShown(), false, "closed with it")
end)

test("bags open before a trade stay open after it", function()
	forever()
	OpenAllBags()
	advance(0)
	tradeWindow(true)
	tradeWindow(false)
	eq(HB.Test.BagWindows().Bags:IsShown(), true, "still open")
end)

test("a trade the game never shows opens nothing", function()
	forever()
	fire("TRADE_SHOW")
	advance(0)
	eq(HB.Test.BagWindows().Bags:IsShown(), false, "closed")
end)

test("open at a trade switched off: not at a trade, still at a vendor as the game does", function()
	forever({ bagOpenAtTrade = false })
	local w = HB.Test.BagWindows().Bags
	tradeWindow(true)
	eq(w:IsShown(), false, "not at the trade")
	tradeWindow(false)
	OpenAllBags(MerchantFrame, true)   -- the game's own MerchantFrame_OnShow
	advance(0)
	eq(w:IsShown(), true, "open at the vendor")
	CloseAllBags(MerchantFrame, true)  -- its OnHide
	advance(0)
	eq(w:IsShown(), false, "closed with it")
end)

test("probe: a right-click pressed on a bag slot and never handled is reported once; a handled one is not", function()
	W.sizes = { [0] = 1 }
	W.items = { ["0:1"] = { itemID = 2589, stackCount = 1, iconFileID = 1, itemName = "Pattern", hyperlink = "item:2589" } }
	forever()
	OpenAllBags()
	advance(0)
	local b = slot(0, 1)
	local function hook(k, ...) for _, fn in ipairs(b.hooks[k]) do fn(b, ...) end end
	hook("OnMouseDown", "RightButton")
	fire("GLOBAL_MOUSE_UP", "RightButton")
	hook("OnClick", "RightButton")   -- after the release, in the same frame
	advance(0)
	eq(printedMatching("bag probe"), 0, "handled: nothing said")
	hook("OnMouseDown", "RightButton")
	hook("OnClick", "LeftButton")
	fire("GLOBAL_MOUSE_UP", "RightButton")
	advance(0)
	eq(printedMatching("bag probe.*0 redraws"), 1, "a left click does not hide a lost right-click")
	hook("OnMouseDown", "RightButton")
	fire("BAG_UPDATE_DELAYED")
	advance(0)
	fire("GLOBAL_MOUSE_UP", "RightButton")
	advance(0)
	eq(printedMatching("bag probe: a right%-click on .* was not handled %([1-9]%d* redraws"), 1, "lost: said, with the redraw between")
	fire("GLOBAL_MOUSE_UP", "RightButton")
	advance(0)
	eq(printedMatching("bag probe"), 2, "once each")
end)
