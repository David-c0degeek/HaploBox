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
--   * Blizzard's bag frames are parked under the hidden frame (Kit.ParkBlizzard), never replaced, and
--     the game's bag functions are only hooked, never called: called from here they leave
--     tainted values that the bank reads, and then item use and bank purchases are refused.
--     HaploBox's window keeps its own open state, so the game may count its parked bags
--     as open while the window is closed.
--     Blizzard's bank frame stays shown under a tiny frame, since the bag template
--     reads BankFrame:IsShown() to deposit; a button gives it back for the visit.
--   * Offline slots are plain buttons: a click does nothing, so another character's
--     slot can never act on this character's items.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("bags", {
	title = "Bag window",
	help = "One window for your bags and one for the bank, plus an offline view of your other characters.",
	default = false,
	defaults = {
		bagColumns = "10",  -- slots per row in the bag and bank windows
		bagLayout = "one",  -- "one": one grid; "split": each bag starts a row; "categories": by kind
		bagSearch = true,       -- a search row that dims the slots that do not match
		bagGoldTooltip = true,  -- every character's gold when hovering the gold
		bagSlotColors = true,   -- empty slots tinted by bag kind, set marks, quality edges offline
		bagItemLevel = true,    -- weapons' and armour's item level on the slot
		bagBar = true,          -- HaploBox's bag bar in place of the game's
		bagOpenAtTrade = true,  -- the bags open with the trade window
	},
	options = {
		bags = {
			{ "bagColumns", "cycle", "Slots per row", choices = { "8", "10", "12", "14", "16" }, range = { 4, 24 },
				text = { ["8"] = "8", ["10"] = "10", ["12"] = "12", ["14"] = "14", ["16"] = "16" },
				help = "In the bag window and the bank window." },
			{ "bagLayout", "cycle", "Bag layout", choices = { "one", "split", "categories" },
				text = { one = "One grid", split = "Each bag on its own rows", categories = "Categories" },
				help = "In the bag window and the bank window (each bank tab counts as a bag)." },
			{ "bagSearch", "toggle", "Search row in the bag and bank windows" },
			{ "bagGoldTooltip", "toggle", "Every character's gold when hovering the gold" },
			{ "bagSlotColors", "toggle", "Colour slots: empty slots by bag kind, items in a set, quality edges offline" },
			{ "bagItemLevel", "toggle", "Item level on weapons and armour" },
			{ "bagOpenAtTrade", "toggle", "Open the bags at a trade",
				help = "They close again with the trade, unless they were open before. The game itself opens them at a vendor, the mailbox and the bank, also with this off." },
			{ "bagBar", "toggle", "Bag bar in place of the game's",
				help = "The game's bag bar is put away. HaploBox's (backpack, bags and keyring: click or drag to change bags) shows with the bag bar button beside the minimap or /hb bagbar; bottom right, moved in unlock mode." },
		},
	},
})

local SIZE, GAP, PAD, HEAD, FOOT = 37, 4, HB.Style.INSET, 30, 24
local TITLE_W = 90   -- the bag window's title room at its narrowest: "Bags" and a short name
local SEARCH_H, STRIP_H, DIM, TITLE_H = 24, 36, 0.25, 16
local FOOT_BUTTON_Y = (FOOT - HB.UI.BUTTON_H) / 2   -- a footer button's bottom, centred in the footer

local function CC() return C_Container or {} end
local function numSlots(bag) return HB.ContainerSlots(bag) or 0 end

-- ---------------------------------------------------------------- windows
local windows = {}      -- id -> window
local bankOpen = false  -- the game's bank interaction
local blizzardBank = false   -- the player asked for Blizzard's bank this visit
local tiny

local myKey = HB.CharKey


-- the game's bank button must exist here; otherwise Blizzard's bank stays
local bankTemplate
local function bankTemplateWorks()
	if bankTemplate == nil then
		bankTemplate = pcall(CreateFrame, "ItemButton", nil, nil, "CamelotBankItemButtonTemplate") and true or false  -- blizzard: item-button-templates
	end
	return bankTemplate
end

local function columns()
	return HB.Clamp(tonumber(HB.Option("bagColumns")), 4, 24, 10)
end

-- a slot at column col, y pixels below the top of the grid
local function cellAt(content, b, y, col)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", content, "TOPLEFT", col * (SIZE + GAP), -y)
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

-- ---------------------------------------------------------------- slot extras
-- What a slot shows besides the game's own drawing: item level, a set mark, an
-- empty-slot tint by bag kind and the dimming of search and bag hover. Only our own
-- textures, font strings and alpha; nothing the game's item actions read.
local function extras(b)
	if b.hbLevel then return b end
	b.hbLevel = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.hbLevel:SetPoint("TOPLEFT", 2, -2)
	b.hbSet = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.hbSet:SetPoint("BOTTOMLEFT", 2, 2)
	b.hbSet:SetText("S")
	b.hbSet:SetTextColor(0.45, 0.75, 1)
	b.hbTint = b:CreateTexture(nil, "ARTWORK", nil, -1)
	b.hbTint:SetAllPoints()
	b.hbFree = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.hbFree:SetPoint("CENTER")
	return b
end

local itemInfo = HB.ItemInfo   -- name, quality, level, ...

-- a weapon's or armour's item level, nil for anything else
local function gearLevel(link)
	local class = link and HB.ItemClass(link)
	if class ~= 2 and class ~= 4 then return nil end
	local level
	if C_Item and C_Item.GetDetailedItemLevelInfo then
		local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
		level = ok and l or nil
	end
	if not level then level = select(3, itemInfo(link)) end
	if type(level) ~= "number" or HB.secret(level) or level <= 1 then return nil end
	return level
end

local TINT = { reagent = { 0.2, 0.8, 0.3 }, keyring = { 0.9, 0.75, 0.2 }, special = { 0.3, 0.55, 1 } }
local function bagKind(bag)
	local B = Enum.BagIndex
	if bag == B.ReagentBag then return "reagent" end
	if bag == B.Keyring then return "keyring" end
	local ok, _, family = pcall(CC().GetContainerNumFreeSlots, bag)
	if ok and type(family) == "number" and not HB.secret(family) and family ~= 0 then return "special" end
	return nil
end

-- the search text (lower case), or nil when the row is off or empty
local function query(w)
	if not (w.search and HB.Option("bagSearch")) then return nil end
	local t = w.search:GetText()
	if type(t) ~= "string" or t == "" then return nil end
	return t:lower()
end

-- One alpha per slot from both the search and the hovered bag.
local function applyAlpha(w)
	for b in pairs(w.used or {}) do
		local dim = (b.hbMatch == false) or (w.hoverBag ~= nil and b.hbBag ~= w.hoverBag)
		b:SetAlpha(dim and DIM or 1)
	end
end

-- the extras for one slot: link and quality of its item (nil when empty), its bag
local function dress(w, b, bag, link, name, quality, inSet)
	extras(b)
	local q = query(w)
	b.hbBag = bag
	if q then
		name = name or (link and itemInfo(link))
		b.hbMatch = name ~= nil and name:lower():find(q, 1, true) ~= nil
	else
		b.hbMatch = nil
	end
	local level = HB.Option("bagItemLevel") and gearLevel(link)
	b.hbLevel:SetText(level or "")
	local c = level and quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if c then b.hbLevel:SetTextColor(c.r, c.g, c.b) else b.hbLevel:SetTextColor(1, 1, 1) end
	local colors = HB.Option("bagSlotColors")
	b.hbSet:SetShown(colors and inSet == true)
	local kind = colors and not link and not w.offline and bagKind(bag)
	if kind then
		local t = TINT[kind]
		b.hbTint:SetColorTexture(t[1], t[2], t[3], 0.25)
		b.hbTint:Show()
	else
		b.hbTint:Hide()
	end
	-- an offline slot's edge in its quality colour
	local qc = colors and link and quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if qc then HB.UI.Edge(b, qc.r, qc.g, qc.b) else HB.UI.Edge(b, "unknown") end
end

local function dressLive(w, b, bag, slot)
	local ok, info = pcall(CC().GetContainerItemInfo, bag, slot)
	info = ok and type(info) == "table" and info or nil
	local link = info and not HB.secret(info.hyperlink) and info.hyperlink or nil
	local name = info and type(info.itemName) == "string" and not HB.secret(info.itemName) and info.itemName or nil
	local quality = info and not HB.secret(info.quality) and info.quality or nil
	local inSet = false
	if link and w.id ~= "Bank" and CC().GetContainerItemEquipmentSetInfo then
		local okS, isIn = pcall(CC().GetContainerItemEquipmentSetInfo, bag, slot)
		inSet = okS and isIn == true
	end
	dress(w, b, bag, link, name, quality, inSet)
end

-- Probe: a right-click on a bag slot that the game never handled (pressed, released, no
-- OnClick) is reported in chat with the redraws between press and release. Temporary.
local probe, probeRedraws, probeWatch = nil, 0, nil
local function probeRelease(self, _, button)
	if button ~= "RightButton" then return end
	self:UnregisterEvent("GLOBAL_MOUSE_UP")
	local p = probe
	probe = nil
	if not p then return end
	-- what the release saw; the verdict waits a frame for the slot's OnClick to mark it
	local between, over = probeRedraws - p.redraws, p.b:IsMouseOver()
	C_Timer.After(0, function()
		if p.clicked then return end
		local link = HB.Call(CC().GetContainerItemLink, p.b:GetBagID(), p.b:GetID())
		HB.print("|cffff8800bag probe: a right-click on " .. tostring(link or "a slot") .. " was not handled ("
			.. between .. " redraws between press and release; mouse "
			.. (over and "still over" or "no longer over") .. " the slot)|r")
	end)
end
local function probeSlot(b)
	if not probeWatch then
		probeWatch = CreateFrame("Frame")
		probeWatch:SetScript("OnEvent", probeRelease)
	end
	b:HookScript("OnMouseDown", function(self, button)
		if button ~= "RightButton" then return end
		probe = { b = self, redraws = probeRedraws }
		self.hbProbe = probe
		probeWatch:RegisterEvent("GLOBAL_MOUSE_UP")
	end)
	b:HookScript("OnClick", function(self, button)
		if button == "RightButton" and self.hbProbe then self.hbProbe.clicked = true end
	end)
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
		b = CreateFrame("ItemButton", name, holder, "CamelotBankItemButtonTemplate")  -- blizzard: item-button-templates
		local account = bag >= (B.AccountBankTab_1 or math.huge)
		b.bankType = account and T.Account or T.Character
		b:Init(b.bankType, bag, slot)
	else
		b = CreateFrame("ItemButton", name, holder, "ContainerFrameItemButtonTemplate")  -- blizzard: item-button-templates
		b:SetBagID(bag)
		b:SetID(slot)
		probeSlot(b)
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

-- Hides the buttons a redraw did not use. A button that stays is never hidden: the
-- redraw after a drag picks an item up (ITEM_LOCK_CHANGED) would end the drag.
local function hideUnused(w, used)
	for _, slots in pairs(w.live) do
		for _, b in pairs(slots) do if not used[b] then b:Hide() end end
	end
	for _, b in ipairs(w.plain) do if not used[b] then b:Hide() end end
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
	local data = HB.ItemCharacters()[key]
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

-- ---------------------------------------------------------------- categories
local categorize
local CATEGORIES = { "Quest", "Equipment", "Consumables", "Trade goods", "Recipes", "Bags", "Keys", "Other", "Junk" }
local BY_CLASS = { [0] = "Consumables", [1] = "Bags", [2] = "Equipment", [4] = "Equipment", [5] = "Trade goods",
	[7] = "Trade goods", [9] = "Recipes", [12] = "Quest", [13] = "Keys" }

-- Sections of the cells: the items by category (quality high to low, then name,
-- then id), then one empty slot per bag that has free slots, carrying its free count
-- (live only, so every bag stays a drop target).
categorize = function(cells, offline)
	local by, empties, emptyOf = {}, {}, {}
	for _, c in ipairs(cells) do
		local id, quality, name, quest, unknown
		if offline then
			id = HB.ParseItemEntry(c.entry)
			if id then name, quality = itemInfo(id) end
		else
			local ok, info = pcall(CC().GetContainerItemInfo, c.bag, c.slot)
			-- a slot that cannot be read is not free: it stays reachable under Other
			unknown = not ok or (info ~= nil and type(info) ~= "table")
			info = ok and type(info) == "table" and info or nil
			if info then
				id = not HB.secret(info.itemID) and type(info.itemID) == "number" and info.itemID or nil
				if not id then unknown = true end
				quality = not HB.secret(info.quality) and info.quality or nil
				name = type(info.itemName) == "string" and not HB.secret(info.itemName) and info.itemName or nil
				local okQ, q = pcall(CC().GetContainerItemQuestInfo, c.bag, c.slot)
				quest = okQ and type(q) == "table" and q.isQuestItem == true
			end
		end
		if unknown then
			c.sortQ, c.sortName, c.sortId = -1, "", 0
			by.Other = by.Other or {}
			table.insert(by.Other, c)
		elseif id then
			local cat = (quality == 0 and "Junk") or (quest and "Quest") or BY_CLASS[HB.ItemClass(id) or -1] or "Other"
			c.sortQ, c.sortName, c.sortId = quality or -1, name or "", id
			by[cat] = by[cat] or {}
			table.insert(by[cat], c)
		elseif not offline then
			local e = emptyOf[c.bag]
			if e then e.free = e.free + 1
			else
				c.free = 1
				emptyOf[c.bag] = c
				empties[#empties + 1] = c
			end
		end
	end
	local out = {}
	for _, cat in ipairs(CATEGORIES) do
		local list = by[cat]
		if list then
			table.sort(list, function(a, b)
				if a.sortQ ~= b.sortQ then return a.sortQ > b.sortQ end
				if a.sortName ~= b.sortName then return a.sortName < b.sortName end
				if a.sortId ~= b.sortId then return a.sortId < b.sortId end
				if a.bag ~= b.bag then return a.bag < b.bag end
				return a.slot < b.slot
			end)
			out[#out + 1] = { title = cat .. " (" .. #list .. ")", cells = list }
		end
	end
	if #empties > 0 then
		local free = 0
		for _, e in ipairs(empties) do free = free + e.free end
		out[#out + 1] = { title = "Empty (" .. free .. ")", cells = empties }
	end
	return out
end

local function sectionTitle(w, i)
	local t = w.titles[i]
	if not t then
		t = w.content:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
		w.titles[i] = t
	end
	return t
end

-- the bank's bag slots: how many there are and the bought ones (more under "bank bag slots")
-- blizzard: bank-bag-slots
local function bankSlots()
	local Bk, T = C_Bank, Enum.BankType
	if not (Bk and T) then return 0, {} end
	local max = HB.Finite(HB.Call(Bk.FetchMaxNumBankTabs, T.Character), 0, 100) or 0
	local bought = HB.Call(Bk.FetchPurchasedBankTabData, T.Character)
	return max, type(bought) == "table" and bought or {}
end
-- the next slot's cost and whether it can be paid, nil when there is none to buy
-- blizzard: bank-bag-slots
local function nextBankSlot()
	local max, bought = bankSlots()
	if #bought >= max then return nil end
	local d = C_Bank and HB.Call(C_Bank.FetchNextPurchasableBankTabData, Enum.BankType.Character)
	local cost = type(d) == "table" and HB.Finite(d.tabCost, 0) or nil
	if not cost then return nil end
	return cost, d.canAfford == true
end
local function footer(w, data)
	w.info:SetTextColor(1, 1, 1)
	if w.viewing == myKey() and not w.offline then
		if w.id ~= "Bank" then
			-- free slots in the general bags (what loot and trades can use)
			w.info:SetText((HB.BagSpace() or "?") .. " free   " .. HB.FormatMoney(GetMoney and GetMoney()))
		else
			-- the next bank bag slot's cost, red when it can not be paid
			local cost, afford = nextBankSlot()
			w.info:SetText(cost and ("bag slot " .. HB.FormatMoney(cost)) or "")
			if cost and not afford then w.info:SetTextColor(1, 0.3, 0.3) end
		end
	else
		local seen = data and data.scanned and data.scanned[w.id == "Bank" and "bank" or "bags"]
		local when = seen and date and date("%d %b %H:%M", seen) or "never"
		w.info:SetText("seen " .. when .. (data and data.money and ("   " .. HB.FormatMoney(data.money)) or ""))
	end
end

local function redraw(w)
	if not w or not w:IsShown() then return end
	probeRedraws = probeRedraws + 1
	local me = myKey()
	w.viewing = w.viewing or me
	w.who:SetValue(w.viewing)
	local offline = w.viewing ~= me or (w.id == "Bank" and not (bankOpen and bankTemplateWorks()))
	w.offline = offline
	w.needsLayout = nil
	local groups, data
	if offline then groups, data = offlineGroups(w, w.viewing) else groups = liveGroups(w) end
	-- every bag (every bank tab) in one scrolling grid; "split" starts each on a new row;
	-- "categories" groups the items under titles
	local cols = columns()
	local width = math.max(cols, 8) * (SIZE + GAP) - GAP + PAD * 2 + 10
	local layout = HB.Option("bagLayout")
	local viewKey = tostring(w.viewing) .. "|" .. tostring(layout) .. "|" .. tostring(offline)
	-- an item on the cursor keeps the categories where they are, so the slot it was
	-- picked up over is still the drop target; the cursor clearing lays them out again
	if layout == "categories" and not offline and w.placedKey == viewKey and w.used
		and CursorHasItem and CursorHasItem() then
		for b in pairs(w.used) do
			drawLive(b, w)
			dressLive(w, b, b.hbBag, b.hbSlot)
			b.hbFree:SetText(b.hbFreeCount or "")
		end
		applyAlpha(w)
		footer(w, data)
		return
	end
	local cells = {}
	for _, g in ipairs(groups) do
		for slot = 1, g.n do
			cells[#cells + 1] = { bag = g.bag, slot = slot, entry = g.entries and g.entries[slot], first = slot == 1 }
		end
	end
	local sections
	if layout == "categories" then sections = categorize(cells, offline)
	else sections = { { cells = cells, split = layout == "split" } } end
	local used, plainN, titleN, y = {}, 0, 0, 0
	local STEP = SIZE + GAP
	for _, sec in ipairs(sections) do
		if sec.title then
			titleN = titleN + 1
			local t = sectionTitle(w, titleN)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", w.content, "TOPLEFT", 0, -y)
			t:SetText(sec.title)
			t:Show()
			y = y + TITLE_H
		end
		local run = 0
		for _, c in ipairs(sec.cells) do
			if sec.split and c.first and run > 0 then y, run = y + math.ceil(run / cols) * STEP, 0 end
			local col, cy = run % cols, y + math.floor(run / cols) * STEP
			run = run + 1
			local b
			if offline then
				plainN = plainN + 1
				b = plainButton(w, plainN)
				local id, count, link = HB.ParseItemEntry(c.entry)
				b.link = link
				b.icon:SetTexture(id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil)
				b.count:SetText(count and count > 1 and count or "")
				local name, quality = nil, nil
				if id then name, quality = itemInfo(id) end
				dress(w, b, c.bag, link, name, quality, false)
			else
				b = liveButton(w, c.bag, c.slot)
				if b then
					drawLive(b, w)
					dressLive(w, b, c.bag, c.slot)
				else
					w.needsLayout = true
				end
			end
			if b then
				b.hbSlot, b.hbFreeCount = c.slot, c.free
				b.hbFree:SetText(c.free or "")
				cellAt(w.content, b, cy, col)
				b:Show()
				used[b] = true
			end
		end
		y = y + math.ceil(run / cols) * STEP
	end
	for i = titleN + 1, #w.titles do w.titles[i]:Hide() end
	hideUnused(w, used)
	w.used = used
	w.placedKey = viewKey
	applyAlpha(w)
	-- a slot that has no button yet waits for the end of combat
	if w.needsLayout then HB.AfterCombat("bags:" .. w.id, function() redraw(w) end) end
	w:SetWidth(math.max(width, w.headerMin or 0))
	-- the search row and the bag strip under the header, when shown
	local top = HEAD
	local searchOn = HB.Option("bagSearch") and true or false
	if not searchOn and w.search:GetText() ~= "" then w.search:SetText("") end
	w.search:SetShown(searchOn)
	if searchOn then
		w.search:ClearAllPoints()
		w.search:SetPoint("TOPLEFT", PAD, -top)
		w.search:SetPoint("TOPRIGHT", -PAD, -top)
		top = top + SEARCH_H
	end
	local stripOn = w.strip and w.stripOpen and not offline
	if w.strip then
		w.strip:SetShown(stripOn and true or false)
		if stripOn then
			w.strip:ClearAllPoints()
			w.strip:SetPoint("TOPLEFT", PAD, -top)
			top = top + STRIP_H
			w.strip:Refresh()
		elseif w.hoverBag ~= nil then
			w.hoverBag = nil
			applyAlpha(w)
		end
	end
	local gridH = math.max(y - GAP, SIZE)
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
	local CC_ = C_Container or {}
	if w.id == "Bank" then
		local live = not offline and bankOpen and CC_.SortBank ~= nil
		w.sortButton:SetShown(live)
		w.sortAccount:SetShown(live and HB.AccountBankShown())
		local buy = not offline and bankOpen and nextBankSlot() ~= nil
		w.buySlot:SetShown(buy)
		if buy then
			w.buySlot:ClearAllPoints()
			-- left of the shown sort buttons, else where Sort sits
			if w.sortAccount:IsShown() then w.buySlot:SetPoint("RIGHT", w.sortAccount, "LEFT", -4, 0)
			elseif w.sortButton:IsShown() then w.buySlot:SetPoint("RIGHT", w.sortButton, "LEFT", -4, 0)
			else w.buySlot:SetPoint("BOTTOMRIGHT", -PAD, FOOT_BUTTON_Y) end
		end
	else
		w.sortButton:SetShown(not offline and CC_.SortBags ~= nil)
		if w.stripButton then w.stripButton:SetShown(not offline) end
		if w.goldHover then
			local on = HB.Option("bagGoldTooltip") and true or false
			w.goldHover:SetShown(on)
			if not on and GameTooltip:GetOwner() == w.goldHover then GameTooltip:Hide() end
		end
	end
end

local function knownChars()
	local list, me = {}, myKey()
	if me then list[1] = me end
	local others = {}
	for k in pairs(HB.ItemCharacters()) do if k ~= me then others[#others + 1] = k end end
	table.sort(others)
	for _, k in ipairs(others) do list[#list + 1] = k end
	return list
end

-- ---------------------------------------------------------------- sorting (the game's own)
local function inCombat()
	if not InCombatLockdown() then return false end
	HB.print("not sorted: in combat")
	return true
end
local function sortBags()
	if inCombat() then return end
	pcall(C_Container.SortBags)
end
-- the live bank of this visit, with bought tabs of that type
local function canSortBank(t)
	local w = windows.Bank
	if not (w and w:IsShown() and not w.offline and bankOpen and not blizzardBank) then return false end
	if t == Enum.BankType.Account and not HB.AccountBankShown() then return false end
	local fetch = C_Bank and C_Bank.FetchNumPurchasedBankTabs
	local ok, n = pcall(fetch, t)
	return ok and type(n) == "number" and not HB.secret(n) and n > 0
end
local function sortBank(t)
	if inCombat() or not canSortBank(t) then return end
	pcall(C_Container.SortBank, t)
end
-- asks first while the game's own "confirm bank clean up" choice is on
local function askSortBank(t, what)
	if inCombat() or not canSortBank(t) then return end
	if HB.CVarBool("bankConfirmTabCleanUp") then
		HB.UI.Ask({ id = "bankSort", text = "Sort " .. what .. "?", accept = function() sortBank(t) end })
	else
		sortBank(t)
	end
end

-- ---------------------------------------------------------------- gold of every character
local function showGold(owner)
	if not HB.Option("bagGoldTooltip") then return end
	local me, rows, total = myKey(), {}, 0
	local chars = HB.ItemCharacters()
	if me and not chars[me] then chars[me] = {} end   -- this character before its first scan
	for key, c in pairs(chars) do
		local m = c.money
		if key == me and GetMoney then
			local ok, live = pcall(GetMoney)
			if ok and type(live) == "number" and not HB.secret(live) then m = live end
		end
		if type(m) == "number" and not HB.secret(m) and m >= 0 then
			rows[#rows + 1] = { key = key, money = m }
			total = total + m
		end
	end
	if #rows == 0 then return end
	table.sort(rows, function(a, b) if a.money ~= b.money then return a.money > b.money end return a.key < b.key end)
	GameTooltip:SetOwner(owner, "ANCHOR_TOPLEFT")
	GameTooltip:AddLine("Gold")
	for _, r in ipairs(rows) do GameTooltip:AddDoubleLine(r.key, HB.FormatMoney(r.money), 1, 1, 1, 1, 1, 1) end
	GameTooltip:AddDoubleLine("Total", HB.FormatMoney(total))
	GameTooltip:Show()
end

-- ---------------------------------------------------------------- bag strip
-- The equipped bags, as the game's own bag slots behave: a click picks the bag up or
-- puts the held one in, dragging works the same; hovering one dims the other bags'
-- slots.
local STRIP_BAGS = { "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag" }
local function invSlot(bag)
	local fn = C_Container and C_Container.ContainerIDToInventoryID
	if not fn then return nil end
	local ok, inv = pcall(fn, bag)
	return ok and type(inv) == "number" and inv or nil
end
local function bagAction(inv, put)
	if InCombatLockdown() then HB.print("bags can not be changed in combat") return end
	if put == nil then put = CursorHasItem and CursorHasItem() end
	if put then
		if PutItemInBag then pcall(PutItemInBag, inv) end
	elseif PickupBagFromSlot then
		pcall(PickupBagFromSlot, inv)
	end
end
-- w: the bag window whose slots a hovered bag dims
local function makeStrip(parent, w)
	local strip = CreateFrame("Frame", nil, parent)
	strip:SetSize(5 * 34, 32)
	strip.buttons = {}
	local B = Enum.BagIndex
	for _, name in ipairs(STRIP_BAGS) do
		local bag = B[name]
		if type(bag) == "number" then
			local b = CreateFrame("Button", nil, strip)
			b:SetSize(30, 30)
			b:SetPoint("LEFT", #strip.buttons * 34, 0)
			S.Border(b, "footer", "unknown")
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetPoint("TOPLEFT", 1, -1)
			b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
			b.bag = bag
			b:RegisterForDrag("LeftButton")
			b:SetScript("OnClick", function(self) if self.inv then bagAction(self.inv) end end)
			b:SetScript("OnDragStart", function(self) if self.inv then bagAction(self.inv, false) end end)
			b:SetScript("OnReceiveDrag", function(self) if self.inv then bagAction(self.inv, true) end end)
			b:SetScript("OnEnter", function(self)
				w.hoverBag = self.bag
				applyAlpha(w)
				if self.inv then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetInventoryItem("player", self.inv)
					GameTooltip:Show()
				end
			end)
			b:SetScript("OnLeave", function()
				w.hoverBag = nil
				applyAlpha(w)
				GameTooltip:Hide()
			end)
			strip.buttons[#strip.buttons + 1] = b
		end
	end
	function strip:Refresh()
		for _, b in ipairs(self.buttons) do
			b.inv = invSlot(b.bag)
			local tex = b.inv and GetInventoryItemTexture and GetInventoryItemTexture("player", b.inv)
			b.icon:SetTexture(tex or nil)
		end
	end
	strip:Hide()
	return strip
end

-- ---------------------------------------------------------------- bank bag slots
-- The bank's bag slots, as the game's bank shows them (BankFrameMixin:RefreshBagButtons,
-- BankItemButtonBagMixin): slot 1 is the bank itself, the others hold a bag once bought.
-- A click picks the bag up or puts the held one in, dragging works the same; hovering one
-- dims the other tabs' slots. The next slot is bought with the game's own question.
-- blizzard: bank-bag-slots
local function pickupBankBag(slot)
	if InCombatLockdown() then HB.print("bags can not be changed in combat") return end
	local bag = Enum.BagIndex.Characterbanktab
	if bag and C_Container and C_Container.PickupContainerItem then pcall(C_Container.PickupContainerItem, bag, slot) end
end
-- blizzard: bank-bag-slots
local function makeBankStrip(w)
	local strip = CreateFrame("Frame", nil, w)
	strip:SetSize(34, 32)
	strip.buttons = {}
	local function pick(self) if self.bought then pickupBankBag(self.slot) end end
	local function button(i)
		if strip.buttons[i] then return strip.buttons[i] end
		local b = CreateFrame("Button", nil, strip)
		b:SetSize(30, 30)
		b:SetPoint("LEFT", (i - 1) * 34, 0)
		S.Border(b, "footer", "unknown")
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		b.lock = b:CreateTexture(nil, "OVERLAY")
		b.lock:SetAllPoints()
		b.lock:SetAtlas("bankslot-icon-lock")
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnClick", pick)
		b:SetScript("OnDragStart", pick)
		b:SetScript("OnReceiveDrag", pick)
		b:SetScript("OnEnter", function(self)
			w.hoverBag = self.bought and self.tab or nil
			applyAlpha(w)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			local bag = Enum.BagIndex.Characterbanktab
			if not (self.bought and bag and GameTooltip:SetBagItem(bag, self.slot)) then
				GameTooltip:SetText(self.bought and (BANK_BAG or "Bank bag") or (BANK_BAG_PURCHASE or "Buy this slot"))
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function()
			w.hoverBag = nil
			applyAlpha(w)
			GameTooltip:Hide()
		end)
		strip.buttons[i] = b
		return b
	end
	function strip:Refresh()
		local max, bought = bankSlots()
		local inv, T, first = C_Bank and C_Bank.BankBagTypeAndIDToInvSlot, Enum.BankType, Enum.BagIndex.CharacterBankTab_1
		local n = 0
		for slot = 2, max do
			n = n + 1
			local b = button(n)
			b.slot, b.tab, b.bought = slot, first and first + slot - 1, bought[slot] ~= nil
			local id = b.bought and HB.Call(inv, T.Character, slot)
			b.icon:SetTexture(id and GetInventoryItemTexture and GetInventoryItemTexture("player", id + 1) or nil)
			b.lock:SetShown(not b.bought)
			b:Show()
		end
		for i = n + 1, #self.buttons do self.buttons[i]:Hide() end
		self:SetWidth(math.max(n, 1) * 34)
	end
	strip:Hide()
	return strip
end

local function closeBank()
	local close = C_Bank and C_Bank.CloseBankFrame
	if close then pcall(close) end
end

local function newWindow(id, label, posKey, defaultPoint)
	local w = HB.Unlock.Window("HaploBox" .. id .. "Window", {
		id = id:lower(), title = id, label = label, posKey = posKey, defaultPoint = defaultPoint,
		onShow = function(self)
			self.placedKey = nil   -- a fresh layout on every open, even with an item held
			redraw(self)
		end,
	})
	w.id = id
	w.holders, w.plain, w.live, w.titles = {}, {}, {}, {}
	w.who = HB.UI.Dropdown(w, 150, {}, nil, function(v)
		w.viewing = v
		w.who:SetValue(v)
		redraw(w)
	end)
	w.who:SetPoint("RIGHT", w.close, "LEFT", -4, 0)
	w.who:HookScript("OnMouseDown", function(self) self.choices = knownChars() end)
	w.blizzardBank = HB.UI.Button(w, "Blizzard bank", 100)
	w.blizzardBank:SetPoint("RIGHT", w.who, "LEFT", -4, 0)
	w.blizzardBank:Hide()
	w.sortButton = HB.UI.Button(w, "Sort", 44)
	w.sortButton:Hide()
	w.sortButton:SetPoint("BOTTOMRIGHT", -PAD, FOOT_BUTTON_Y)
	if id == "Bank" then
		w.sortButton:SetScript("OnClick", function() askSortBank(Enum.BankType.Character, "the bank") end)
		w.sortAccount = HB.UI.Button(w, "Sort A", 52)
		w.sortAccount:SetPoint("RIGHT", w.sortButton, "LEFT", -4, 0)
		w.sortAccount:SetScript("OnClick", function() askSortBank(Enum.BankType.Account, "the account bank") end)
		w.sortAccount:Hide()
		-- The template's own click asks the game's question: buying is protected, so a
		-- question opened from addon code is refused at its Yes.
		-- blizzard: bank-bag-slots
		w.buySlot = HB.UI.Button(w, "Buy slot", 64, nil, nil, "BankPanelPurchaseButtonScriptTemplate")
		w.buySlot:SetAttribute("overrideBankType", Enum.BankType.Character)
		w.buySlot:Hide()
	else
		w.sortButton:SetScript("OnClick", sortBags)
	end
	-- the grid scrolls when it is taller than the screen allows
	w.scroll = HB.UI.ScrollArea(w)
	w.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, FOOT)
	w.content = CreateFrame("Frame", nil, w.scroll)
	w.scroll:SetScrollChild(w.content)
	w.info = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	w.info:SetPoint("BOTTOMLEFT", PAD, 7)
	w.search = HB.UI.Input(w, 200, "Search")
	w.search:HookScript("OnTextChanged", function() redraw(w) end)
	w.search:Hide()
	windows[id] = w
	return w
end

-- ---------------------------------------------------------------- following the game
-- plays the game's open or close sound when the bags' open state changes
local function bagSound(w, open)
	open = open and true or false
	if open == (w.soundOpen or false) then return end
	w.soundOpen = open
	local kit = SOUNDKIT and SOUNDKIT[open and "IG_BACKPACK_OPEN" or "IG_BACKPACK_CLOSE"]
	if kit and PlaySound then PlaySound(kit) end
end

-- The game's bag functions call each other, so what they ask for in one frame is
-- gathered in wanted and applied to the window once, on the next.
local isOpen, wanted = false, false
local opener          -- the game window that opened the bags; its close closes them
local opened = false  -- the bags went from closed to open in this frame
local queued = false
local function sync()
	queued, opened = false, false
	local w = windows.Bags
	isOpen = wanted
	if isOpen then
		if not w:IsShown() then w:Show() end
		bagSound(w, true)   -- also when an unlock-mode preview had shown it already
	elseif w:IsShown() then
		w:Hide()
	end
end
local function queueSync()
	if queued then return end
	queued = true
	C_Timer.After(0, sync)
end

-- blizzard: bag-frames
local function mayOpen() return not ContainerFrame_AllowedToOpenBags or ContainerFrame_AllowedToOpenBags() end

local function openBags(frame)
	if not mayOpen() then return end
	if not wanted then wanted, opened = true, true end
	if frame and opened and not opener then opener = frame end
	queueSync()
end
local function closeBags(frame)
	if frame and frame ~= opener then return end
	wanted, opened, opener = false, false, nil
	queueSync()
end
local function setOpen(open)
	if open and not mayOpen() then return end
	wanted, opened, opener = open, false, nil
	queueSync()
end
-- against the state before this frame: the game's toggles open or close bags inside them
local function gameToggled() setOpen(not isOpen) end
local function toggleBags() setOpen(not wanted) end
-- The game opens only the bags with a fitting item, and none that it counts as open
-- already, so the match is asked for here.
local function openMatching(frame)
	for _, bag in ipairs(HB.BagContainers()) do
		if ItemButtonUtil.GetItemContextMatchResultForContainer(bag) == ItemButtonUtil.ItemContextMatchResult.Match then
			openBags(frame)
			return
		end
	end
end
local function bagsHidden(w)
	isOpen, wanted, opened, opener = false, false, false, nil
	bagSound(w, false)
	if w:IsShown() then w:Hide() end   -- hidden with the whole interface: stays closed after it
end

-- blizzard: bag-frames
local function blizzardBagFrames()
	local out = {}
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then out[#out + 1] = f end
	end
	if ContainerFrameCombinedBags then out[#out + 1] = ContainerFrameCombinedBags end
	return out
end

local bar   -- the bag bar (below)
local function refreshShown()
	for _, w in pairs(windows) do if w:IsShown() then redraw(w) end end
	if bar and bar:IsShown() then bar.strip:Refresh() end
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

-- blizzard: bank-frame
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
-- blizzard: bank-frame
local function onBankClosed()
	bankOpen = false
	HB.UI.HideAsk("bankSort")   -- a question from this visit ends with it
	if BankFrame and tiny and BankFrame:GetParent() == tiny then BankFrame:SetParent(UIParent) end
	local w = windows.Bank
	if w and w:IsShown() then w.closing = true w:Hide() w.closing = nil end
end

-- ---------------------------------------------------------------- bag bar
-- In place of the game's bag bar (BagsBar, put away while this is on): the backpack and
-- the equipped bags and the keyring in HaploBox's look, hidden until the minimap's bag bar button or
-- /hb bagbar shows it (to change bags). Bottom right; moved in unlock mode.
local function barOn() return HB.db.bagBar == true end

local function buildBar()
	bar = CreateFrame("Frame", "HaploBoxBagBar", UIParent)
	bar.posKey, bar.defaultPoint = "bagBarPos", { "BOTTOMRIGHT", -4, 4 }
	bar:SetFrameStrata("MEDIUM")
	bar:SetClampedToScreen(true)
	S.Border(bar, nil, "border")
	local w = windows.Bags
	local pack = CreateFrame("Button", nil, bar)
	pack:SetSize(30, 30)
	pack:SetPoint("LEFT", 5, 0)
	S.Border(pack, "footer", "unknown")
	pack.icon = pack:CreateTexture(nil, "ARTWORK")
	pack.icon:SetPoint("TOPLEFT", 1, -1)
	pack.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	pack.icon:SetTexture("Interface\\Buttons\\Button-Backpack-Up")
	pack:SetScript("OnClick", toggleBags)
	pack:SetScript("OnEnter", function(self)
		w.hoverBag = Enum.BagIndex.Backpack
		applyAlpha(w)
		local free, total = HB.BagSpace()
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Backpack")
		if free then GameTooltip:AddLine(free .. "/" .. total .. " free; a click opens your bags", 1, 1, 1) end
		GameTooltip:Show()
	end)
	pack:SetScript("OnLeave", function()
		w.hoverBag = nil
		applyAlpha(w)
		GameTooltip:Hide()
	end)
	bar.pack = pack
	bar.strip = makeStrip(bar, w)
	bar.strip:SetPoint("LEFT", pack, "RIGHT", 4, 0)
	bar.strip:Show()
	local slots = 1 + #bar.strip.buttons
	-- the keyring, when the game offers it: a click opens the bags with it, or puts the held key on it
	local ring = Enum.BagIndex.Keyring
	if ring and C_ActionBar and C_ActionBar.ShouldShowKeyring and C_ActionBar.ShouldShowKeyring() then
		local k = CreateFrame("Button", nil, bar)
		k:SetSize(30, 30)
		k:SetPoint("LEFT", 5 + 34 * slots, 0)
		S.Border(k, "footer", "unknown")
		k.icon = k:CreateTexture(nil, "ARTWORK")
		k.icon:SetPoint("TOPLEFT", 1, -1)
		k.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		k.icon:SetTexture("Interface\\Icons\\INV_Misc_Key_14")
		local function putKey() if PutKeyInKeyRing then PutKeyInKeyRing() end end
		k:SetScript("OnClick", function()
			if CursorHasItem and CursorHasItem() then putKey() else toggleBags() end
		end)
		k:SetScript("OnReceiveDrag", function() if CursorHasItem and CursorHasItem() then putKey() end end)
		k:SetScript("OnEnter", function(self)
			w.hoverBag = ring
			applyAlpha(w)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText(KEYRING or "Keyring")
			GameTooltip:Show()
		end)
		k:SetScript("OnLeave", function()
			w.hoverBag = nil
			applyAlpha(w)
			GameTooltip:Hide()
		end)
		bar.keyring = k
		slots = slots + 1
	end
	bar:SetSize(5 + 34 * slots + 1, 40)
	bar:Hide()
	HB.Unlock.PlaceWindow(bar)
	HB.Unlock.Register("bagbar", HB.Unlock.CornerElement("Bag bar", "bagBarPos", function() return bar end, {
		preview = function(on)
			-- switched off, only its mover shows: it can be placed before it is switched on
			if on and barOn() then
				bar.previewing = not bar:IsShown()
				bar.strip:Refresh()
				bar:Show()
			elseif bar.previewing then
				bar.previewing = nil
				bar:Hide()
			end
		end,
	}))
end

-- the setting applied: the game's bar put away or given back, ours hidden when off, and
-- the minimap's button shown or not
-- blizzard: bags-bar-park
local function applyBar()
	HB.Kit.ParkBlizzard(_G.BagsBar, barOn)
	if not barOn() then
		bar.previewing = nil
		bar:Hide()
	end
	if HB.UpdateMinimap then HB.UpdateMinimap() end
end

function HB.ToggleBagBar()
	if not barOn() then HB.print("the bag bar is off (Settings > Bag window)") return end
	bar.previewing = nil
	if bar:IsShown() then bar:Hide() return end
	bar.strip:Refresh()
	bar:Show()
end

HB.Test.BagWindows = function() return windows end
HB.Test.BagView = function(id, key)
	windows[id].viewing = key
	redraw(windows[id])
end

function M:OnEnable()
	if not HB.IsForever() or not (Enum and Enum.BagIndex) then return end
	-- the game's item template must exist here; otherwise Blizzard's bags stay
	local ok = pcall(CreateFrame, "ItemButton", nil, nil, "ContainerFrameItemButtonTemplate")  -- blizzard: item-button-templates
	if not ok then
		HB.print("bag window: this client has no item buttons for it; the game's bags stay")
		return
	end
	tiny = CreateFrame("Frame", nil, UIParent)
	tiny:SetScale(0.001)
	tiny:SetAlpha(0)
	local bags = newWindow("Bags", "Bag window", "bagsPos", { "BOTTOMRIGHT", -60, 120 })
	local bank = newWindow("Bank", "Bank window", "bankPos", { "TOPLEFT", 40, -120 })
	-- the game's bag sounds (its own bag frames sit hidden, so theirs never play), only
	-- when the bags open or close: not for an unlock-mode preview
	bags:HookScript("OnShow", function(w) bagSound(w, isOpen) end)
	bags:HookScript("OnHide", bagsHidden)
	bank:HookScript("OnHide", function(w)
		if not w.closing and bankOpen and not blizzardBank then closeBank() end
	end)
	bank.blizzardBank:SetScript("OnClick", function()
		blizzardBank = true
		if BankFrame then BankFrame:SetParent(UIParent) end  -- blizzard: bank-frame
		bank.closing = true
		bank:Hide()
		bank.closing = nil
	end)
	-- the bank's bag slots, always shown at the bank
	bank.strip = makeBankStrip(bank)
	bank.stripOpen = true
	-- the bag strip, opened from the footer
	bags.strip = makeStrip(bags, bags)
	bags.stripButton = HB.UI.Button(bags, "Bags", 44)
	bags.stripButton:SetPoint("BOTTOMRIGHT", -PAD, FOOT_BUTTON_Y)
	bags.stripButton:SetScript("OnClick", function()
		bags.stripOpen = not bags.stripOpen
		redraw(bags)
	end)
	-- every character's gold when hovering the gold
	bags.goldHover = CreateFrame("Frame", nil, bags)
	bags.goldHover:SetPoint("TOPLEFT", bags.info, "TOPLEFT")
	bags.goldHover:SetPoint("BOTTOMRIGHT", bags.info, "BOTTOMRIGHT")
	bags.goldHover:EnableMouse(true)
	bags.goldHover:SetScript("OnEnter", showGold)
	bags.goldHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bags.bankButton = HB.UI.Button(bags, "Bank", 50)
	bags.bankButton:SetPoint("RIGHT", bags.who, "LEFT", -4, 0)
	bags.bankButton:SetScript("OnClick", function()
		if bank:IsShown() then bank:Hide() return end
		bank.viewing = bags.viewing
		bank:Show()
	end)
	if HB.IsModuleOn("itemsearch") then
		bags.findButton = HB.UI.Button(bags, "Find", 44)
		bags.findButton:SetPoint("RIGHT", bags.bankButton, "LEFT", -4, 0)
		bags.findButton:SetScript("OnClick", function() HB.ShowItemSearch() end)
	end
	-- Sort on the title row, left of Find (else Bank); the title stops short of it
	bags.sortButton:ClearAllPoints()
	bags.sortButton:SetPoint("RIGHT", bags.findButton or bags.bankButton, "LEFT", -4, 0)
	bags.title:SetPoint("RIGHT", bags.sortButton, "LEFT", -4, 0)
	-- the narrowest window still leaves the title TITLE_W (a longer one is cut)
	bags.headerMin = PAD + TITLE_W + 4
	for _, b in ipairs({ bags.sortButton, bags.bankButton, bags.who, bags.close, bags.findButton }) do   -- Find last: nil without the item search
		bags.headerMin = bags.headerMin + b:GetWidth() + 4
	end
	bags.title:SetJustifyH("LEFT")
	bags.title:SetWordWrap(false)
	-- blizzard: bag-frames
	for _, f in ipairs(blizzardBagFrames()) do HB.Kit.ParkBlizzard(f, function() return true end) end
	-- blizzard: bag-frames
	for fn, follow in pairs({
		ToggleAllBags = gameToggled, ToggleBackpack = gameToggled, ToggleBag = gameToggled,
		ToggleBackpack_Combined = gameToggled,   -- a gamepad runs it directly
		OpenAllBags = openBags, CloseAllBags = closeBags,
		OpenBackpack = function() openBags() end,
		OpenBag = function() openBags() end,   -- its argument is a bag, not a window
		OpenAllBagsMatchingContext = openMatching,
	}) do
		if _G[fn] then hooksecurefunc(fn, follow) end
	end
	-- the game closes bags opened for a fitting item only when it opened one itself
	-- blizzard: bag-frames
	if ItemButtonUtil then hooksecurefunc(ItemButtonUtil, "CloseFilteredBags", closeBags) end
	HB.ToggleBags = toggleBags
	-- the game opens the bags at a vendor itself, at a trade only with a gamepad; tied to
	-- the trade window showing, so a trade the game refuses opens nothing. The close
	-- closes only bags the trade opened.
	-- blizzard: trade-frame
	if TradeFrame and TradeFrame.HookScript then
		TradeFrame:HookScript("OnShow", function(f) if HB.db.bagOpenAtTrade then openBags(f) end end)
		TradeFrame:HookScript("OnHide", closeBags)
	end
	self:RegisterEvent("BANKFRAME_OPENED", onBankOpened)
	self:RegisterEvent("BANKFRAME_CLOSED", onBankClosed)
	for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
		"QUEST_ACCEPTED", "QUEST_REMOVED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY",
		"PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TABS_CHANGED", "BAG_CONTAINER_UPDATE" }) do
		self:RegisterEvent(e, queueRefresh)
	end
	self:RegisterEvent("PLAYER_REGEN_ENABLED", queueRefresh)
	-- the categories lay out again once the cursor lets go of an item
	self:RegisterEvent("CURSOR_CHANGED", function() if not (CursorHasItem and CursorHasItem()) then queueRefresh() end end)
	-- names and levels the game loads later (search, item level, quality edges)
	self:RegisterCallback("ItemInfoLoaded", queueRefresh)
	self:RegisterCallback("ProfileChanged", function()
		for _, w in pairs(windows) do HB.Unlock.PlaceWindow(w) end
		if bar then HB.Unlock.PlaceWindow(bar) end
		queueRefresh()
	end)
	HB.BagBarOn = barOn
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^bag") and key ~= "bagFullAlert" and not switching then queueRefresh() end
		if key == "bagBar" then applyBar() end
	end)
	self:RegisterSlash("bagbar", HB.ToggleBagBar, "- show or hide the bag bar (to change bags)")
	buildBar()
	applyBar()
end
