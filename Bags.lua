-- Bag window: one window for the bags (bags 0-4, the reagent bag, the keyring when the
-- game shows it) and one for the bank (the character's bank tabs and the shared account
-- bank), in HaploBox's look, plus an offline view of any character Item data knows.
-- WoW Forever only; off by default (switch it on once another bag addon is off).
--
-- Taint rules (the game guards item use by checking that the bag and slot numbers
-- were not touched by addon code):
--   * Live bag slots are the game's own ContainerFrameItemButtonTemplate; the bag goes
--     in through the template's SetBagID (an attribute) and the slot through SetID.
--     Clicks, drags, splitting, selling and the right-click deposit at the bank are the
--     template's own code; HaploBox never calls an item action itself.
--   * Live bank slots are the game's own CamelotBankItemButtonTemplate (Init with the
--     bank type, tab and slot), whose right-click takes the item out of the bank.
--   * Blizzard's bag frames are moved under a hidden frame, never replaced; HaploBox's
--     window follows the game's own open state (IsBagOpen) after every open or close.
--     Blizzard's bank frame stays shown under a tiny frame, since the bag template
--     reads BankFrame:IsShown() to deposit; a button gives it back for the visit.
--   * Offline slots are plain buttons: a click does nothing, so another character's
--     slot can never act on this character's items.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("bags", {
	title = "Bag window",
	default = false,
	defaults = {
		bagColumns = "10",  -- slots per row in the bag and bank windows
	},
	options = {
		bags = {
			{ "bagColumns", "cycle", "Slots per row", choices = { "8", "10", "12", "14", "16" }, range = { 4, 24 },
				text = { ["8"] = "8", ["10"] = "10", ["12"] = "12", ["14"] = "14", ["16"] = "16" },
				help = "In the bag window and the bank window." },
		},
	},
})

local SIZE, GAP, PAD, HEAD, FOOT = 37, 4, 8, 30, 24

local function CC() return C_Container or {} end
local function numSlots(bag)
	local ok, n = pcall(CC().GetContainerNumSlots, bag)
	return ok and type(n) == "number" and not HB.secret(n) and n or 0
end

-- ---------------------------------------------------------------- windows
local windows = {}      -- id -> window
local bankOpen = false  -- the game's bank interaction
local blizzardBank = false   -- the player asked for Blizzard's bank this visit
local hidden, tiny

local myKey = HB.CharKey

-- an item entry from Item data: id, count, item string
local function parseEntry(e)
	if type(e) ~= "string" then return nil end
	local item, count = e:match("^([^;]+);?(%d*)$")
	if not item then return nil end
	local id = tonumber(item) or tonumber(item:match("^item:(%d+)"))
	if not id then return nil end
	return id, tonumber(count) or 1, item:find("^item:") and item or ("item:" .. id)
end

-- the game's bank button must exist here; otherwise Blizzard's bank stays
local bankTemplate
local function bankTemplateWorks()
	if bankTemplate == nil then
		bankTemplate = pcall(CreateFrame, "ItemButton", nil, nil, "CamelotBankItemButtonTemplate") and true or false
	end
	return bankTemplate
end

local redrawWindow   -- redraw, for the tab buttons made before it

local function placeWindow(w)
	w:ClearAllPoints()
	local p = HB.layout[w.posKey]
	if type(p) == "table" and p[1] and p[2] then
		w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	else
		w:SetPoint(w.defaultPoint[1], UIParent, w.defaultPoint[1], w.defaultPoint[2], w.defaultPoint[3])
	end
end

local function columns()
	return HB.Clamp(tonumber(HB.Option("bagColumns")), 4, 24, 10)
end

-- grid position of the n-th slot (from 0) of a group that starts on row r
local function cell(content, b, row, col)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", content, "TOPLEFT", col * (SIZE + GAP), -row * (SIZE + GAP))
	b:SetSize(SIZE, SIZE)
end

-- the game's own drawing of a bag slot (its container frame's UpdateItems)
local function drawBagSlot(b)
	local bag, slot = b:GetBagID(), b:GetID()
	local ok, info = pcall(CC().GetContainerItemInfo, bag, slot)
	info = ok and type(info) == "table" and info or nil
	local qok, q = pcall(CC().GetContainerItemQuestInfo, bag, slot)
	q = qok and type(q) == "table" and q or {}
	local texture = info and info.iconFileID
	if ClearItemButtonOverlay then ClearItemButtonOverlay(b) end
	if b.SetHasItem then b:SetHasItem(texture) end
	if b.SetItemButtonTexture then b:SetItemButtonTexture(texture) end
	if b.SyncAppearanceWithHasItem then b:SyncAppearanceWithHasItem() end
	if SetItemButtonQuality then SetItemButtonQuality(b, info and info.quality, info and info.hyperlink, false, info and info.isBound) end
	if SetItemButtonCount then SetItemButtonCount(b, info and info.stackCount) end
	if SetItemButtonDesaturated then SetItemButtonDesaturated(b, info and info.isLocked) end
	if b.UpdateExtended then b:UpdateExtended() end
	if b.UpdateQuestItem then b:UpdateQuestItem(q.isQuestItem, q.questID, q.isActive) end
	if b.UpdateNewItem then b:UpdateNewItem(info and info.quality) end
	if b.UpdateJunkItem then b:UpdateJunkItem(info and info.quality, info and info.hasNoValue) end
	if b.UpdateCooldown then b:UpdateCooldown(texture) end
	if b.SetReadable then b:SetReadable(info and info.isReadable) end
	if b.CheckUpdateTooltip and GameTooltip and GameTooltip.GetOwner then b:CheckUpdateTooltip(GameTooltip:GetOwner()) end
end

-- live slot buttons, made once per window, bag and slot (never in combat)
local function liveButton(w, bag, slot)
	w.live[bag] = w.live[bag] or {}
	local b = w.live[bag][slot]
	if b then return b end
	if InCombatLockdown() then return nil end
	local holder = w.holders[bag]
	if not holder then
		holder = CreateFrame("Frame", nil, w.content)
		holder:SetID(bag)
		holder:SetAllPoints(w.content)
		w.holders[bag] = holder
	end
	local name = "HaploBox" .. w.id .. "Item" .. (bag + 1) .. "_" .. slot
	local B, T = Enum.BagIndex, Enum.BankType
	if w.id == "Bank" then
		b = CreateFrame("ItemButton", name, holder, "CamelotBankItemButtonTemplate")
		local account = bag >= (B.AccountBankTab_1 or math.huge)
		b.bankType = account and T.Account or T.Character
		b:Init(b.bankType, bag, slot)
	else
		b = CreateFrame("ItemButton", name, holder, "ContainerFrameItemButtonTemplate")
		b:SetBagID(bag)
		b:SetID(slot)
	end
	w.live[bag][slot] = b
	return b
end

local function drawLive(b, w)
	if w.id == "Bank" then b:Refresh() else drawBagSlot(b) end
end

-- plain buttons for the offline view: icon, count, tooltip; no click
local function plainButton(w, i)
	local b = w.plain[i]
	if b then return b end
	b = CreateFrame("Button", nil, w.content)
	S.Border(b, "footer", "unknown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.count = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:SetScript("OnEnter", function(self)
		if not self.link then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(self.link)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	w.plain[i] = b
	return b
end

local function hideAll(w)
	for _, slots in pairs(w.live) do
		for _, b in pairs(slots) do b:Hide() end
	end
	for _, b in ipairs(w.plain) do b:Hide() end
end

-- the groups the window shows: { bag = id, n = slots, entries = {...} (offline) }
local function liveGroups(w)
	local ids
	if w.id == "Bank" then
		ids = HB.BankContainers()
		if HB.AccountBankShown() then
			for _, id in ipairs(HB.AccountBankContainers()) do ids[#ids + 1] = id end
		end
	else
		ids = HB.BagContainers()
	end
	local out = {}
	for _, bag in ipairs(ids) do
		local n = numSlots(bag)
		if n > 0 then out[#out + 1] = { bag = bag, n = n } end
	end
	return out
end
local function offlineGroups(w, key)
	local data = type(HaploBoxItems) == "table" and type(HaploBoxItems.chars) == "table" and HaploBoxItems.chars[key]
	local out = {}
	local function add(src)
		if type(src) ~= "table" then return end
		local bags = {}
		for bag in pairs(src) do if type(bag) == "number" then bags[#bags + 1] = bag end end
		table.sort(bags, function(a, b) if (a < 0) ~= (b < 0) then return b < 0 end return a < b end)
		for _, bag in ipairs(bags) do
			local slots, n = src[bag], 0
			for slot in pairs(slots) do if type(slot) == "number" and slot > n then n = slot end end
			if n > 0 then out[#out + 1] = { bag = bag, n = n, entries = slots } end
		end
	end
	if type(data) == "table" then
		if w.id == "Bank" then add(data.bank) else add(data.bags) end
	end
	if w.id == "Bank" and type(HaploBoxItems) == "table" and type(HaploBoxItems.account) == "table" then
		add(HaploBoxItems.account.bank)
	end
	return out, data
end

-- the bank's tab strip: one button per tab (character tabs by number, account tabs A1..)
local TAB = 24
-- wrapped to the window's width; returns the rows it takes
local function showTabs(w, groups, width)
	local B = Enum.BagIndex
	local perRow = math.max(1, math.floor((width - PAD * 2 + 2) / 32))
	for i, g in ipairs(groups) do
		local t = w.tabs[i]
		if not t then
			t = HB.UI.Button(w, "", 30, 20)
			t:SetScript("OnClick", function(self)
				w.tab = self.index
				redrawWindow(w)
			end)
			w.tabs[i] = t
		end
		t.index = i
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", PAD + ((i - 1) % perRow) * 32, -HEAD + 2 - math.floor((i - 1) / perRow) * TAB)
		local account = B.AccountBankTab_1 and g.bag >= B.AccountBankTab_1
		t:SetText(account and ("A" .. (g.bag - B.AccountBankTab_1 + 1)) or tostring(g.bag - (B.CharacterBankTab_1 or 6) + 1))
		t.highlight = i == w.tab
		t:Paint()
		t:Show()
	end
	for i = #groups + 1, #w.tabs do w.tabs[i]:Hide() end
	return math.max(1, math.ceil(#groups / perRow))
end

local function formatMoney(m)
	if type(m) ~= "number" then return "" end
	if GetCoinTextureString then return GetCoinTextureString(m) end
	return string.format("%dg %ds %dc", math.floor(m / 10000), math.floor(m / 100) % 100, m % 100)
end

local function footer(w, data)
	if w.viewing == myKey() and not w.offline then
		local free = 0
		if w.id ~= "Bank" then
			for _, bag in ipairs(HB.BagContainers()) do
				local ok, n = pcall(CC().GetContainerNumFreeSlots, bag)
				if ok and type(n) == "number" and not HB.secret(n) then free = free + n end
			end
			w.info:SetText(free .. " free   " .. formatMoney(GetMoney and GetMoney()))
		else
			w.info:SetText("")
		end
	else
		local seen = data and data.scanned and data.scanned[w.id == "Bank" and "bank" or "bags"]
		local when = seen and date and date("%d %b %H:%M", seen) or "never"
		w.info:SetText("seen " .. when .. (data and data.money and ("   " .. formatMoney(data.money)) or ""))
	end
end

local function redraw(w)
	if not w or not w:IsShown() then return end
	local me = myKey()
	w.viewing = w.viewing or me
	local offline = w.viewing ~= me or (w.id == "Bank" and not (bankOpen and bankTemplateWorks()))
	w.offline = offline
	w.needsLayout = nil
	local groups, data
	if offline then groups, data = offlineGroups(w, w.viewing) else groups = liveGroups(w) end
	-- the bank shows one tab at a time (nine tabs of up to 98 slots would not fit)
	local cols = columns()
	local width = math.max(cols, 8) * (SIZE + GAP) - GAP + PAD * 2 + 10
	local tabRows = 0
	if w.tabs then
		w.tab = math.min(w.tab or 1, math.max(#groups, 1))
		tabRows = showTabs(w, groups, width)
		groups = { groups[w.tab] }
	end
	hideAll(w)
	local row, plainN, maxCol = 0, 0, 0
	for _, g in ipairs(groups) do
		for slot = 1, g.n do
			local col = (slot - 1) % cols
			local r = row + math.floor((slot - 1) / cols)
			if offline then
				plainN = plainN + 1
				local b = plainButton(w, plainN)
				local id, count, link = parseEntry(g.entries[slot])
				b.link = link
				b.icon:SetTexture(id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil)
				b.count:SetText(count and count > 1 and count or "")
				cell(w.content, b, r, col)
				b:Show()
			else
				local b = liveButton(w, g.bag, slot)
				if b then
					cell(w.content, b, r, col)
					b:Show()
					drawLive(b, w)
				else
					w.needsLayout = true
				end
			end
			if col + 1 > maxCol then maxCol = col + 1 end
		end
		row = row + math.ceil(g.n / cols)
	end
	-- a slot that has no button yet waits for the end of combat
	if w.needsLayout then HB.AfterCombat("bags:" .. w.id, function() redraw(w) end) end
	w:SetWidth(width)
	local top = HEAD + tabRows * TAB
	local gridH = math.max(row, 1) * (SIZE + GAP) - GAP
	local gridW = math.max(cols, 8) * (SIZE + GAP) - GAP
	w.content:SetSize(gridW, gridH)
	w.scroll:ClearAllPoints()
	w.scroll:SetPoint("TOPLEFT", PAD, -top)
	w.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, FOOT)
	local maxH = math.max(200, (UIParent:GetHeight() or 768) - 40)
	w:SetHeight(math.min(top + gridH + FOOT + PAD, maxH))
	if w.scroll.UpdateBar then w.scroll:UpdateBar() end
	w.title:SetText((w.id == "Bank" and "Bank" or "Bags") .. (w.viewing ~= me and (": " .. tostring(w.viewing)) or ""))
	footer(w, data)
	w.blizzardBank:SetShown(w.id == "Bank" and bankOpen)
end

redrawWindow = redraw

local function knownChars()
	local list, me = {}, myKey()
	if me then list[1] = me end
	local chars = type(HaploBoxItems) == "table" and type(HaploBoxItems.chars) == "table" and HaploBoxItems.chars or {}
	local others = {}
	for k in pairs(chars) do if k ~= me then others[#others + 1] = k end end
	table.sort(others)
	for _, k in ipairs(others) do list[#list + 1] = k end
	return list
end

-- Blizzard's state: any of the bags open (its frames keep their own shown flag
-- under the hidden parent)
local function blizzardBagsOpen()
	if not IsBagOpen then return false end
	for _, bag in ipairs(HB.BagContainers()) do
		local ok, open = pcall(IsBagOpen, bag)
		if ok and open then return true end
	end
	return false
end

local function closeBank()
	local close = (C_Bank and C_Bank.CloseBankFrame) or CloseBankFrame
	if close then pcall(close) end
end

local function newWindow(id, title, posKey, defaultPoint)
	local w = CreateFrame("Frame", "HaploBox" .. id .. "Window", UIParent)
	w.id, w.posKey, w.defaultPoint = id, posKey, defaultPoint
	w.holders, w.plain, w.live = {}, {}, {}
	if id == "Bank" then w.tabs = {} end
	w:SetFrameStrata("HIGH")
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:Hide()
	S.Border(w)
	w.title = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	w.title:SetPoint("TOPLEFT", PAD, -8)
	w.title:SetText(title)
	w.close = HB.UI.Button(w, "x", 20, 20)
	w.close:SetPoint("TOPRIGHT", -4, -4)
	w.close:SetScript("OnClick", function() w:Hide() end)
	w.who = HB.UI.Dropdown(w, 150, {}, nil, function(v)
		w.viewing = v
		w.who:SetValue(v)
		redraw(w)
	end)
	w.who:SetPoint("RIGHT", w.close, "LEFT", -4, 0)
	w.who:HookScript("OnMouseDown", function(self) self.choices = knownChars() end)
	w.blizzardBank = HB.UI.Button(w, "Blizzard bank", 100, 20)
	w.blizzardBank:SetPoint("RIGHT", w.who, "LEFT", -4, 0)
	w.blizzardBank:Hide()
	-- the grid scrolls when it is taller than the screen allows
	w.scroll = HB.UI.ScrollArea(w)
	w.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, FOOT)
	w.content = CreateFrame("Frame", nil, w.scroll)
	w.scroll:SetScrollChild(w.content)
	w.info = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	w.info:SetPoint("BOTTOMLEFT", PAD, 7)
	w:SetScript("OnShow", function(self)
		self.viewing = self.viewing or myKey()
		self.who:SetValue(self.viewing)
		placeWindow(self)
		redraw(self)
	end)
	if UISpecialFrames then table.insert(UISpecialFrames, w:GetName()) end
	windows[id] = w
	return w
end

-- ---------------------------------------------------------------- following the game
local queued = false
local function sync()
	queued = false
	local w = windows.Bags
	if not w then return end
	if blizzardBagsOpen() then
		if not w:IsShown() then w:Show() end
	elseif w:IsShown() then
		w.syncing = true
		w:Hide()
		w.syncing = nil
	end
end
local function queueSync()
	if queued then return end
	queued = true
	C_Timer.After(0, sync)
end

local function blizzardBagFrames()
	local out = {}
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then out[#out + 1] = f end
	end
	if ContainerFrameCombinedBags then out[#out + 1] = ContainerFrameCombinedBags end
	return out
end

local function refreshShown()
	for _, w in pairs(windows) do if w:IsShown() then redraw(w) end end
end
local refreshQueued = false
local function queueRefresh()
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0, function()
		refreshQueued = false
		refreshShown()
	end)
end

local function onBankOpened()
	bankOpen, blizzardBank = true, false
	if not bankTemplateWorks() then blizzardBank = true return end
	if BankFrame and tiny then BankFrame:SetParent(tiny) end
	local w = windows.Bank
	w.viewing = myKey()
	-- any error while the window builds gives the game's bank back
	local ok = pcall(function() if w:IsShown() then redraw(w) else w:Show() end end)
	if not ok then
		blizzardBank = true
		if BankFrame then BankFrame:SetParent(UIParent) end
		w.closing = true
		w:Hide()
		w.closing = nil
	end
end
local function onBankClosed()
	bankOpen = false
	if BankFrame and tiny and BankFrame:GetParent() == tiny then BankFrame:SetParent(UIParent) end
	local w = windows.Bank
	if w and w:IsShown() then w.closing = true w:Hide() w.closing = nil end
end

-- ---------------------------------------------------------------- unlock
local function unlockElement(w, title)
	return {
		title = title,
		frame = function() return w end,
		place = function(left, top)
			HB.layout[w.posKey] = { left, top }
			placeWindow(w)
		end,
		reset = function() HB.layout[w.posKey] = nil placeWindow(w) end,
		keys = { w.posKey },
		apply = function() placeWindow(w) end,
		preview = function(on)
			if on then w.previewing = not w:IsShown() w:Show()
			elseif w.previewing then w.previewing = nil w:Hide() end
		end,
	}
end

HB.Test.BagWindows = function() return windows end
HB.Test.BagView = function(id, key)
	windows[id].viewing = key
	redraw(windows[id])
end

function M:OnEnable()
	if not HB.IsForever() or not (Enum and Enum.BagIndex) then return end
	-- the game's item template must exist here; otherwise Blizzard's bags stay
	local ok = pcall(CreateFrame, "ItemButton", nil, nil, "ContainerFrameItemButtonTemplate")
	if not ok then
		HB.print("bag window: this client has no item buttons for it; the game's bags stay")
		return
	end
	hidden = CreateFrame("Frame", nil, UIParent)
	hidden:Hide()
	tiny = CreateFrame("Frame", nil, UIParent)
	tiny:SetScale(0.001)
	tiny:SetAlpha(0)
	local bags = newWindow("Bags", "Bags", "bagsPos", { "BOTTOMRIGHT", -60, 120 })
	local bank = newWindow("Bank", "Bank", "bankPos", { "TOPLEFT", 40, -120 })
	bags:HookScript("OnHide", function(w)
		if not w.syncing and blizzardBagsOpen() and CloseAllBags then CloseAllBags() end
	end)
	bank:HookScript("OnHide", function(w)
		if not w.closing and bankOpen and not blizzardBank then closeBank() end
	end)
	bank.blizzardBank:SetScript("OnClick", function()
		blizzardBank = true
		if BankFrame then BankFrame:SetParent(UIParent) end
		bank.closing = true
		bank:Hide()
		bank.closing = nil
	end)
	bags.bankButton = HB.UI.Button(bags, "Bank", 50, 20)
	bags.bankButton:SetPoint("RIGHT", bags.who, "LEFT", -4, 0)
	bags.bankButton:SetScript("OnClick", function()
		if bank:IsShown() then bank:Hide() return end
		bank.viewing = bags.viewing
		bank:Show()
	end)
	for _, f in ipairs(blizzardBagFrames()) do
		f:SetParent(hidden)
		hooksecurefunc(f, "Show", queueSync)
		hooksecurefunc(f, "Hide", queueSync)
	end
	for _, fn in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags", "ToggleBackpack", "OpenBackpack",
		"CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do
		if _G[fn] then hooksecurefunc(fn, queueSync) end
	end
	self:RegisterEvent("BANKFRAME_OPENED", onBankOpened)
	self:RegisterEvent("BANKFRAME_CLOSED", onBankClosed)
	for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
		"QUEST_ACCEPTED", "QUEST_REMOVED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY",
		"PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TABS_CHANGED" }) do
		self:RegisterEvent(e, queueRefresh)
	end
	self:RegisterEvent("PLAYER_REGEN_ENABLED", queueRefresh)
	self:RegisterCallback("ProfileChanged", function() for _, w in pairs(windows) do placeWindow(w) end queueRefresh() end)
	HB.Unlock.Register("bags", unlockElement(bags, "Bag window"))
	HB.Unlock.Register("bank", unlockElement(bank, "Bank window"))
end
