-- Own windows: loot as HaploBox's window, in place of the game's LootFrame (Blizzard_UIPanels_Game's
-- LootFrame.lua and .xml): one row per loot slot with the game's looks, clicks and tooltips, at
-- its own place or under the mouse. Opened from the game's loot events (the "event" kind of
-- OwnWindows); master loot keeps the game's window, whose clicks the master looter's menu reads
-- (GroupLootFrame.lua: LootFrame.selectedSlot and selectedLootFrame).
local HB = HaploBox
local OW = HB.OwnWindows

local W = 270
local ROW_H, GAP, TOP, MAX_ROWS = 40, 4, -34, 6

local win, scroll, content
local rows = {}   -- rows[slot]: a slot keeps its row for the whole loot
local state = { fromItem = false }

local function shown() return win ~= nil and win:IsShown() end
local function master() return HB.LootMethod() == "master" end

-- one slot as LootFrameElementMixin:Init and LootFrameItemElementMixin:Init paint it
-- blizzard: own-loot
local function fill(r, slot)
	r.slot = slot
	r.kind = GetLootSlotType(slot)
	local texture, item, quantity, currencyID, quality, locked, isQuestItem, questID, isActive = GetLootSlotInfo(slot)
	r.usable = r.kind ~= Enum.LootSlotType.None and texture ~= nil
	if not r.usable then
		r:Hide()
		return
	end
	if currencyID then
		item, texture, quantity, quality = CurrencyContainerUtil.GetCurrencyContainerInfo(currencyID, quantity, item, texture, quality)
	end
	quality = quality or Enum.ItemQuality.Common
	SetItemButtonTexture(r.item, texture)
	r.name:SetText(item)
	local red, green, blue = C_Item.GetItemQualityColor(quality)   -- its fourth return is the colour's hex string
	r.name:SetTextColor(red, green, blue)
	r.quality:SetText(r.kind == Enum.LootSlotType.Item and _G["ITEM_QUALITY" .. quality .. "_DESC"] or "")
	SetItemButtonCount(r.item, quantity)
	if questID and not isActive then
		r.quest:SetTexture(TEXTURE_ITEM_QUEST_BANG)
		r.quest:Show()
	elseif questID or isQuestItem then
		r.quest:SetTexture(TEXTURE_ITEM_QUEST_BORDER)
		r.quest:Show()
	else
		r.quest:Hide()
	end
	local tint = locked and 0 or 1
	SetItemButtonTextureVertexColor(r.item, locked and 0.9 or 1, tint, tint)
	SetItemButtonNormalTextureVertexColor(r.item, locked and 0.9 or 1, tint, tint)
	SetItemButtonQuality(r.item, quality, GetLootSlotLink(slot), false, false)
	r:Show()
end

-- a click loots the slot, a modified click links it (the game's row OnClick); master loot that
-- came in while ours is still open waits for the game's window, so ours does not loot then
-- blizzard: own-loot
local function click(r)
	if not r.usable then return end
	if IsModifiedClick() then HandleModifiedItemClick(GetLootSlotLink(r.slot)) return end
	if master() then return end
	LootSlot(r.slot)
	HB.Notify("LootSlotClicked", r.slot)
end

-- blizzard: own-loot
local function enter(r)
	if not r.usable then return end
	if r.kind == Enum.LootSlotType.Currency then
		GameTooltip:SetOwner(r.item, "ANCHOR_RIGHT")
		GameTooltip:SetLootCurrency(r.slot)
		CursorUpdate(r.item)
	elseif r.kind == Enum.LootSlotType.Item then
		GameTooltip:SetOwner(r.item, "ANCHOR_RIGHT")
		GameTooltip:SetLootItem(r.slot)
		CursorUpdate(r.item)
	end
end

-- blizzard: own-loot
local function leave()
	GameTooltip:Hide()
	ResetCursor()
end

local function makeRow(i)
	local r = CreateFrame("Frame", nil, content)
	r:SetSize(W - 34, ROW_H)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW_H + GAP))
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bg:SetColorTexture(1, 1, 1, 0.06)
	r.item = CreateFrame("ItemButton", nil, r)
	r.item:SetSize(36, 36)
	r.item:SetPoint("LEFT", 2, 0)
	r.item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.item:SetScript("OnClick", function() click(r) end)
	r.item:SetScript("OnEnter", function() enter(r) end)
	r.item:SetScript("OnLeave", leave)
	r.quest = r.item:CreateTexture(nil, "OVERLAY")
	r.quest:SetAllPoints()
	r.name = HB.Style.Text(r, 12)
	r.name:SetPoint("TOPLEFT", r.item, "TOPRIGHT", 6, -3)
	r.name:SetPoint("RIGHT", -4, 0)
	r.name:SetJustifyH("LEFT")
	r.quality = HB.Style.Text(r, 10)
	r.quality:SetPoint("BOTTOMLEFT", r.item, "BOTTOMRIGHT", 6, 3)
	r.quality:SetTextColor(0.7, 0.7, 0.7)
	rows[i] = r
	return r
end

-- every slot the game lists now (LootFrameMixin:Open); the window grows to six rows, then scrolls
-- blizzard: own-loot
local function paint()
	if not win then return end
	local n = GetNumLootItems()
	for i = 1, n do fill(rows[i] or makeRow(i), i) end
	state.count = n
	for i = n + 1, #rows do
		rows[i].usable = false
		rows[i]:Hide()
	end
	content:SetSize(W - 34, math.max(1, n * (ROW_H + GAP)))
	win:SetHeight(-TOP + math.max(1, math.min(n, MAX_ROWS)) * (ROW_H + GAP) + 12)
	scroll:UpdateBar()
end

local function rowOf(slot)
	return shown() and slot <= (state.count or 0) and rows[slot]
end

-- ours at the cursor with the game's lootUnderMouse setting, once shown (LootFrameMixin:Open's
-- offsets); otherwise it shows at its own place
-- blizzard: own-loot
local function underMouse(w)
	local x, y = GetCursorPosition()
	local s = w:GetEffectiveScale()
	w:ClearAllPoints()
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 30, math.max(y / s + 50, 350))
end

local function build(w)
	win = w
	scroll = HB.UI.ScrollArea(w)
	scroll:SetPoint("TOPLEFT", 12, TOP)
	scroll:SetPoint("BOTTOMRIGHT", -20, 12)
	content = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(content)
end

-- blizzard: own-loot
local function start(part)
	part:RegisterEvent("LOOT_OPENED", function(_, fromItem)
		if not OW.Owns("loot") then return end
		state.fromItem = fromItem == true
		local again = shown()
		if not again and scroll then scroll:SetVerticalScroll(0) end   -- a new loot starts at the top
		OW.OpenSession("loot")
		if not shown() then return end
		if not again and HB.CVarBool("lootUnderMouse") then underMouse(win) end
		if state.fromItem then PlaySound(SOUNDKIT.UI_CONTAINER_ITEM_OPEN)
		elseif IsFishingLoot() then PlaySound(SOUNDKIT.FISHING_REEL_IN)
		elseif GetNumLootItems() == 0 then PlaySound(SOUNDKIT.LOOT_WINDOW_OPEN_EMPTY) end
	end)
	part:RegisterEvent("LOOT_CLOSED", function() OW.EndSession("loot") end)
	-- a slot taken stays a gap, as the game's row hides in place
	part:RegisterEvent("LOOT_SLOT_CLEARED", function(slot)
		local r = rowOf(slot)
		if r then
			r.usable = false
			r:Hide()
		end
	end)
	part:RegisterEvent("LOOT_SLOT_CHANGED", function(slot)
		local r = rowOf(slot)
		if r then fill(r, slot) end
	end)
	for _, e in ipairs({ "PARTY_LOOT_METHOD_CHANGED", "GROUP_ROSTER_UPDATE" }) do
		part:RegisterEvent(e, function() OW.Reroute("loot") end)
	end
end

-- blizzard: own-loot
OW.Register({
	id = "loot", kind = "event", settings = { "owLoot" }, title = "Loot", name = "Loot",
	posKey = "owLootPos", size = { W, 200 },
	routes = { { frame = "LootFrame", events = { "LOOT_OPENED", "LOOT_CLOSED" } } },
	busy = function() return LootFrame:IsShown() end,
	ends = { "LOOT_CLOSED" },
	when = function() return not master() end,
	finish = function() CloseLoot() end,
	ended = function()
		leave()
		StaticPopup_Hide("LOOT_BIND")
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Loot() return { rows = rows, state = state } end
