-- Delete cheapest item: a window that lists the cheapest stacks in the bags by vendor
-- value, with the number of free bag slots, and a Delete button on each row. Nothing is
-- deleted except by a click on a row's Delete button. The window opens by /hb cheapest
-- or its key, and by itself when the bags are full while looting, or when the items
-- offered in a trade need more slots than are free. Off by default.
--
-- Safety: only general bags are read (soul shards and ammo in their own bags stay).
-- The Hearthstone, quest items, soulbound items, anything above Uncommon and items in
-- an equipment set are never listed; a value that cannot be read leaves the item out.
-- At the click the slot must still hold the row's item and count, the cursor must be
-- empty, and after the pick-up the cursor must hold that item; otherwise nothing is
-- deleted and the cursor is cleared. "Deleted" is said only once the stack has left
-- its slot.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("cheapest", {
	title = "Delete cheapest item",
	default = false,
	defaults = {
		cheapestOnLoot = true,   -- open when the bags are full while looting
		cheapestOnTrade = true,  -- open when a trade offers more items than there are free slots
	},
	options = {
		bags = {
			{ "cheapestOnLoot", "toggle", "Show the cheapest items when my bags are full while looting" },
			{ "cheapestOnTrade", "toggle", "Show the cheapest items when a trade offers more items than I have free slots" },
		},
	},
})

local HEARTHSTONE = 6948
local MAX_QUALITY = 2    -- Uncommon
local QUEST_CLASS = 12   -- item class of quest items
local TRADE_SLOTS = 6    -- slot 7 is "will not be traded"
local MAX_ROWS = 100
local W, ROW, PAD = 330, 34, 8

local function CC() return C_Container or {} end
local function readable(v) return v ~= nil and not HB.secret(v) end

-- A general bag among bags 0-4: a quiver, ammo pouch or soul bag is not, and neither
-- is a bag whose kind cannot be read.
local function generalBag(bag)
	if type(bag) ~= "number" or bag < 0 or bag > (NUM_BAG_SLOTS or 4) then return false end
	local numFree = CC().GetContainerNumFreeSlots
	if not numFree then return false end
	local ok, _, family = pcall(numFree, bag)
	return ok and readable(family) and family == 0
end

-- names asked of the game: an id is asked for once per session
local asked = {}
local function requestItem(id)
	if asked[id] then return end
	asked[id] = true
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- name, vendor price, item class; nil while the game has not loaded the item or a
-- value cannot be read
local function itemInfo(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return nil end
	local ok, name, _, _, _, _, _, _, _, _, _, price, classID = pcall(get, id)
	if not ok or not readable(name) or type(name) ~= "string" then return nil end
	if not readable(price) or type(price) ~= "number" then return nil end
	if not readable(classID) or type(classID) ~= "number" then return nil end
	return name, price, classID
end

-- The stack in a bag slot; false when the slot is empty; nil when it cannot be read.
local function readSlot(bag, slot)
	local ok, info = pcall(CC().GetContainerItemInfo, bag, slot)
	if not ok then return nil end
	if info == nil then return false end
	if type(info) ~= "table" then return nil end
	local id, count, link = info.itemID, info.stackCount, info.hyperlink
	if not (readable(id) and readable(count) and readable(link)) then return nil end
	if type(id) ~= "number" or type(count) ~= "number" or type(link) ~= "string" then return nil end
	return { bag = bag, slot = slot, id = id, count = count, link = link, icon = info.iconFileID,
		quality = info.quality, bound = info.isBound, locked = info.isLocked, noValue = info.hasNoValue }
end

-- may it be offered for deletion
local function listable(it)
	if it.id == HEARTHSTONE or not generalBag(it.bag) then return false end
	if not readable(it.quality) or type(it.quality) ~= "number" or it.quality > MAX_QUALITY then return false end
	if not readable(it.bound) or it.bound ~= false then return false end
	if not readable(it.locked) or it.locked then return false end
	local okQ, quest = pcall(CC().GetContainerItemQuestInfo, it.bag, it.slot)
	if not okQ or type(quest) ~= "table" or not readable(quest.isQuestItem) or quest.isQuestItem
		or (quest.questID ~= nil and (not readable(quest.questID) or quest.questID ~= 0)) then return false end
	local okS, inSet = pcall(CC().GetContainerItemEquipmentSetInfo, it.bag, it.slot)
	if not okS or not readable(inSet) or inSet ~= false then return false end
	local name, price, classID = itemInfo(it.id)
	if not name then requestItem(it.id) return false end
	if classID == QUEST_CLASS then return false end
	it.name = name
	it.value = (it.noValue == true) and 0 or price * it.count
	return true
end

-- the listable stacks, cheapest first
local function cheapest()
	local out = {}
	local numSlots = CC().GetContainerNumSlots
	if not numSlots then return out end
	for bag = 0, NUM_BAG_SLOTS or 4 do
		local ok, n = pcall(numSlots, bag)
		n = generalBag(bag) and ok and HB.Finite(n, 0, 1000) or 0
		for slot = 1, n do
			local it = readSlot(bag, slot)
			if it and listable(it) then out[#out + 1] = it end
		end
	end
	table.sort(out, function(a, b)
		if a.value ~= b.value then return a.value < b.value end
		if a.id ~= b.id then return a.id < b.id end
		if a.bag ~= b.bag then return a.bag < b.bag end
		return a.slot < b.slot
	end)
	while #out > MAX_ROWS do table.remove(out) end
	return out
end

-- ---------------------------------------------------------------- window
local win
local redraw

local function cursorEmpty()
	if not GetCursorInfo then return false end
	local ok, kind = pcall(GetCursorInfo)
	return ok and kind == nil
end
local function clearCursor() if ClearCursor then pcall(ClearCursor) end end

-- a delete waiting for its stack to leave the slot: { bag, slot, id, count, link };
-- settle(p) checks only that delete, so an older timer never settles a later one
local pending
local function settle(p)
	if not p or pending ~= p then return end
	pending = nil
	local now = readSlot(p.bag, p.slot)
	if now == nil then
		HB.print("|cffffaa00could not check whether|r " .. p.link .. " |cffffaa00was deleted|r")
	elseif now and now.id == p.id and now.count == p.count and now.link == p.link then
		HB.print("|cffffaa00could not delete|r " .. p.link)
	else
		HB.print("deleted " .. p.link .. (p.count > 1 and (" x" .. p.count) or ""))
	end
	if win and win:IsShown() then redraw() end
end

-- The only place that deletes: a click on a row's Delete button.
local function deleteRow(it)
	if not it or pending then return end
	local function refuse(why)
		clearCursor()
		HB.print("|cffffaa00nothing deleted:|r " .. why)
		redraw()
	end
	if not cursorEmpty() then HB.print("|cffffaa00nothing deleted:|r the cursor holds something") return end
	local now = readSlot(it.bag, it.slot)
	if not (now and now.id == it.id and now.count == it.count and now.link == it.link and listable(now)) then
		return refuse("the bags changed")
	end
	if not (pcall(CC().PickupContainerItem, it.bag, it.slot)) then return refuse("the item could not be picked up") end
	local okC, kind, id = pcall(GetCursorInfo)
	if not (okC and kind == "item" and readable(id) and id == it.id) then return refuse("the cursor does not hold " .. it.link) end
	local okD = pcall(DeleteCursorItem)
	if not okD or not cursorEmpty() then return refuse("the game kept " .. it.link) end
	local p = { bag = it.bag, slot = it.slot, id = it.id, count = it.count, link = it.link }
	pending = p
	C_Timer.After(0.5, function() settle(p) end)
end

local function row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, win.content)
	r:SetSize(W - 2 * PAD - 12, ROW - 2)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	r:EnableMouse(true)
	S.Border(r)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW - 8, ROW - 8)
	r.icon:SetPoint("LEFT", 3, 0)
	r.count = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, 0)
	r.delete = HB.UI.Button(r, "Delete", 60, 22)
	r.delete:SetPoint("RIGHT", -4, 0)
	r.delete:SetScript("OnClick", function() deleteRow(r.item) end)
	r.name = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, -1)
	r.name:SetPoint("RIGHT", r.delete, "LEFT", -6, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.value = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.value:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 1)
	r.value:SetPoint("RIGHT", r.delete, "LEFT", -6, 0)
	r.value:SetJustifyH("LEFT")
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetBagItem(self.item.bag, self.item.slot)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.rows[i] = r
	return r
end

function redraw()
	local list = cheapest()
	for i, it in ipairs(list) do
		local r = row(i)
		r.item = it
		r.icon:SetTexture(it.icon)
		r.count:SetText(it.count > 1 and it.count or "")
		local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
		r.name:SetText(c and c.hex and (c.hex .. it.name .. "|r") or it.name)
		r.value:SetText("Vendor  " .. (it.value > 0 and HB.FormatMoney(it.value) or "no value"))
		r:Show()
	end
	for i = #list + 1, #win.rows do win.rows[i].item = nil win.rows[i]:Hide() end
	win.content:SetHeight(math.max(1, #list * ROW))
	local free = HB.BagSpace()
	win.info:SetText((free and ("You have " .. (free == 0 and "|cffff4040" or "") .. free .. (free == 0 and "|r" or "")
		.. " empty bag slots.") or "") .. (#list == 0 and "  Nothing to delete." or ""))
end

local soon = false
local function redrawSoon()
	if pending then settle(pending) end
	if soon or not (win and win:IsShown()) then return end
	soon = true
	C_Timer.After(0.2, function() soon = false if win:IsShown() then redraw() end end)
end

local function build()
	win = CreateFrame("Frame", "HaploBoxCheapestWindow", UIParent)
	win.posKey, win.defaultPoint, win.rows = "cheapestPos", { "CENTER", -260, 80 }, {}
	win:SetSize(W, 330)
	win:SetFrameStrata("HIGH")
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:Hide()
	S.Border(win)
	win.title = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	win.title:SetPoint("TOPLEFT", PAD, -8)
	win.title:SetText("Cheapest items")
	win.close = HB.UI.Button(win, "x", 20, 20)
	win.close:SetPoint("TOPRIGHT", -4, -4)
	win.close:SetScript("OnClick", function() win:Hide() end)
	win.info = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.info:SetPoint("TOPLEFT", PAD, -30)
	win.info:SetPoint("RIGHT", -PAD, 0)
	win.info:SetJustifyH("LEFT")
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -50)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win:SetScript("OnShow", function() HB.Unlock.PlaceWindow(win) redraw() end)
	win:HookScript("OnHide", function() win.openedFor = nil end)
	if UISpecialFrames then table.insert(UISpecialFrames, win:GetName()) end
	HB.Unlock.Register("cheapest", HB.Unlock.WindowElement(win, "Cheapest items"))
end

local function open(reason)
	if win:IsShown() then return end
	win.openedFor = reason
	win:Show()
end

-- /hb cheapest and the key binding
function HB.ToggleCheapest()
	if not win then HB.print("Delete cheapest item is off (HaploBox options)") return end
	if win:IsShown() then win:Hide() else open(nil) end
end

-- ---------------------------------------------------------------- opening by itself
-- Full bags while looting: the game's loot count says whether loot is open, so it does
-- not matter which addon's loot event handler runs first (a fast auto loot can raise
-- the error before LOOT_OPENED). Once per loot window.
local shownForLoot = false
local function onUIError(_, msg)
	if not HB.db.cheapestOnLoot or shownForLoot then return end
	if HB.secret(msg) or type(msg) ~= "string" or type(ERR_INV_FULL) ~= "string" or msg ~= ERR_INV_FULL then return end
	if not GetNumLootItems then return end
	local ok, n = pcall(GetNumLootItems)
	if not (ok and HB.Finite(n, 1)) then return end
	shownForLoot = true
	open("loot")
end

-- A trade that offers more items than there are free slots; the window opened for a
-- trade closes with it.
local function onTradeItems()
	if not HB.db.cheapestOnTrade or not GetTradeTargetItemInfo then return end
	local offered = 0
	for i = 1, TRADE_SLOTS do
		local ok, name = pcall(GetTradeTargetItemInfo, i)
		if ok and readable(name) and name ~= "" then offered = offered + 1 end
	end
	local free = HB.BagSpace()
	if free and offered > free then open("trade") end
end
local function onTradeClosed()
	if win:IsShown() and win.openedFor == "trade" then win:Hide() end
end

HB.Test.Cheapest = function() return win end

function M:OnEnable()
	build()
	self:RegisterSlash("cheapest", HB.ToggleCheapest, "- show or hide the cheapest items in my bags, to delete one")
	self:RegisterEvent("UI_ERROR_MESSAGE", onUIError)
	self:RegisterEvent("LOOT_CLOSED", function() shownForLoot = false end)
	self:RegisterEvent("TRADE_SHOW", onTradeItems)
	self:RegisterEvent("TRADE_TARGET_ITEM_CHANGED", onTradeItems)
	self:RegisterEvent("TRADE_CLOSED", onTradeClosed)
	self:RegisterEvent("BAG_UPDATE_DELAYED", redrawSoon)
	self:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(id) if asked[id] then redrawSoon() end end)
	self:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
end
