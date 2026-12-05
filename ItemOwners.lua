-- Who has an item: the item tooltip lists every known character holding it (this
-- account's and the team's, from Item data) and where, plus the account bank; and an
-- item search window finds items by name across all of them. Two parts, each with its
-- own switch. WoW Forever only, and only with Item data on.
-- Tooltip lines go in through TooltipDataProcessor.AddTooltipPostCall for items and
-- never replace a tooltip method.
local HB = HaploBox
local S = HB.Style

local Tips = HB.NewModule("itemowners", { title = "Item owners on tooltips" })
local Search = HB.NewModule("itemsearch", { title = "Item search" })

local HEARTHSTONE = 6948
local MAX_ROWS = 10        -- character lines on a tooltip
local MAX_RESULTS = 200
local PLACE_TEXT = { bags = "Bags", bank = "Bank", equipped = "Equipped", mail = "Mail", auctions = "Auctions" }
local GOLD = { 1, 0.82, 0 }
local COUNT = { 0.4, 0.78, 1 }

local function usable() return HB.IsModuleOn("items") and HB.IsForever() end

-- a key without the realm when it is this character's realm
local function shortName(key)
	local realm = GetNormalizedRealmName and GetNormalizedRealmName()
	if realm and key:sub(-#realm - 1) == "-" .. realm then return key:sub(1, -#realm - 2) end
	return key
end

local function placesText(places)
	local out = {}
	for _, p in ipairs(HB.ItemPlaces) do
		if (places[p] or 0) > 0 then out[#out + 1] = PLACE_TEXT[p] .. ": " .. places[p] end
	end
	return table.concat(out, "  ")
end

-- the class icon (circle) and the name in its class colour
local function ownerText(row)
	local name = shortName(row.key)
	local class = row.class
	local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	local icon = c and string.format("|TInterface\\TargetingFrame\\UI-Classes-Circles:14:14:0:0:256:256:%d:%d:%d:%d|t ",
		c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256) or ""
	local r, g, b = S.ClassColor(class)
	if r then name = string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, name) end
	return icon .. name
end

-- ---------------------------------------------------------------- tooltip
local TIPS = { GameTooltip = true, ItemRefTooltip = true }

local function addOwners(tip, data)
	if not HB.IsModuleOn("itemowners") then return end
	local name = tip and tip.GetName and tip:GetName()
	if not (name and TIPS[name]) then return end
	local id = type(data) == "table" and data.id or nil
	if id == nil or HB.secret(id) or type(id) ~= "number" or id == HEARTHSTONE then return end
	local o = HB.ItemOwners(id)
	if not o then return end
	tip:AddLine(" ")
	tip:AddDoubleLine("Inventory", "Total: " .. o.total, GOLD[1], GOLD[2], GOLD[3], COUNT[1], COUNT[2], COUNT[3])
	for i, row in ipairs(o.rows) do
		if i > MAX_ROWS then
			tip:AddLine("+" .. (#o.rows - MAX_ROWS) .. " more", 0.6, 0.6, 0.6)
			break
		end
		tip:AddDoubleLine(ownerText(row), placesText(row.places), 1, 1, 1, COUNT[1], COUNT[2], COUNT[3])
	end
	if o.account > 0 then
		tip:AddDoubleLine("Account bank", "Bank: " .. o.account, GOLD[1], GOLD[2], GOLD[3], COUNT[1], COUNT[2], COUNT[3])
	end
	tip:Show()
end

function Tips:OnEnable()
	if not usable() then return end
	local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
	if itemType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(itemType, addOwners)
	end
end

-- ---------------------------------------------------------------- search
local W, ROW, PAD = 440, 22, 8
local win
local function itemInfo(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return nil end
	local ok, name, _, quality, _, _, _, _, _, _, icon = pcall(get, id)
	if not ok or type(name) ~= "string" or HB.secret(name) then return nil end
	return name, quality, icon
end
-- names asked of the game: id -> true while loading, false once its answer came
-- (ITEM_DATA_LOAD_RESULT, either way); an id is asked for once per session
local asked = {}
local function requestItem(id)
	if asked[id] ~= nil then return end
	if C_Item and C_Item.RequestLoadItemDataByID and pcall(C_Item.RequestLoadItemDataByID, id) then
		asked[id] = true
	else
		asked[id] = false
	end
end

-- items whose name holds the text (any case), by name; pending: some names still loading
local function find(text)
	text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local out, pending = {}, false
	if text == "" then return out, false end
	for _, id in ipairs(HB.KnownItemIds()) do
		local name, quality, icon = itemInfo(id)
		if not name then
			requestItem(id)
			if asked[id] then pending = true end
		elseif name:lower():find(text, 1, true) then
			out[#out + 1] = { id = id, name = name, quality = quality, icon = icon, owners = HB.ItemOwners(id) }
		end
	end
	table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
	while #out > MAX_RESULTS do table.remove(out) end
	return out, pending
end

local function ownersLine(o)
	local parts = {}
	for _, row in ipairs(o.rows) do parts[#parts + 1] = shortName(row.key) .. " " .. row.count end
	if o.account > 0 then parts[#parts + 1] = "Account bank " .. o.account end
	return table.concat(parts, ", ")
end

local function row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win.content)
	r:SetSize(W - 2 * PAD - 12, ROW)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW - 4, ROW - 4)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
	r.name:SetWidth(150)
	r.name:SetJustifyH("LEFT")
	r.owners = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.owners:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.owners:SetPoint("RIGHT", -4, 0)
	r.owners:SetJustifyH("LEFT")
	r.owners:SetWordWrap(false)
	r:SetScript("OnEnter", function(self)
		if not self.id then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.id)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.rows[i] = r
	return r
end

local function redraw()
	local results, pending = find(win.input:GetText())
	for i, it in ipairs(results) do
		local r = row(i)
		r.id = it.id
		r.icon:SetTexture(it.icon)
		local c = it.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
		r.name:SetText(c and c.hex and (c.hex .. it.name .. "|r") or it.name)
		r.owners:SetText((it.owners and it.owners.total or 0) .. "  " .. (it.owners and ownersLine(it.owners) or ""))
		r:Show()
	end
	for i = #results + 1, #win.rows do win.rows[i].id = nil win.rows[i]:Hide() end
	win.content:SetHeight(math.max(1, #results * ROW))
	local text = win.input:GetText() or ""
	win.info:SetText(text == "" and "Type part of an item name." or (#results == 0 and (pending and "Loading item names..." or "Nothing found.")
		or (#results .. " items" .. (#results >= MAX_RESULTS and " (first " .. MAX_RESULTS .. ")" or ""))))
end

local soon = false
local function redrawSoon()
	if soon or not (win and win:IsShown()) then return end
	soon = true
	C_Timer.After(0.2, function() soon = false if win:IsShown() then redraw() end end)
end

local function build()
	win = CreateFrame("Frame", "HaploBoxItemSearchWindow", UIParent)
	win.posKey, win.defaultPoint, win.rows = "itemSearchPos", { "CENTER", 0, 80 }, {}
	win:SetSize(W, 380)
	win:SetFrameStrata("HIGH")
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:Hide()
	S.Border(win)
	win.title = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	win.title:SetPoint("TOPLEFT", PAD, -8)
	win.title:SetText("Item search")
	win.close = HB.UI.Button(win, "x", 20, 20)
	win.close:SetPoint("TOPRIGHT", -4, -4)
	win.close:SetScript("OnClick", function() win:Hide() end)
	win.input = HB.UI.Input(win, W - 2 * PAD, "Item name")
	win.input:SetPoint("TOPLEFT", PAD, -30)
	win.input:HookScript("OnTextChanged", redrawSoon)
	win.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -58)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, 26)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.info = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.info:SetPoint("BOTTOMLEFT", PAD, 8)
	win:SetScript("OnShow", function() HB.Unlock.PlaceWindow(win) redraw() end)
	if UISpecialFrames then table.insert(UISpecialFrames, win:GetName()) end
	HB.Unlock.Register("itemsearch", HB.Unlock.WindowElement(win, "Item search"))
end

-- Opens the search window, with text in the box when given (the bag window's Find
-- button, /hb find).
function HB.ShowItemSearch(text)
	if not win then return end
	if text then win.input:SetText(text) end
	win:Show()
	if win:IsShown() then redraw() end
	win.input:SetFocus()
end

HB.Test.ItemSearch = function() return win end

function Search:OnEnable()
	if not usable() then return end
	build()
	self:RegisterSlash("find", function(args)
		HB.ShowItemSearch(args and args ~= "" and args or nil)
	end, "[text] - find an item on every known character (Item data)")
	self:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(id)
		if asked[id] then
			asked[id] = false
			redrawSoon()
		end
	end)
	self:RegisterCallback("ItemDataChanged", redrawSoon)
	self:RegisterCallback("TeamItemsChanged", redrawSoon)
	self:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
end
