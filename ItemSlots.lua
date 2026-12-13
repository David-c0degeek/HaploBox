-- The item slot kit: one equipment slot of a unit as an item button, drawn with the game's
-- own item button helpers as Bags draws its slots, and read as the game's character
-- window reads its slots (Camelot PaperDollFrame.lua): the icon or the slot's empty art,
-- the count, the quality edge, the cooldown, a red tint for a broken or unusable item, the
-- lock while it is on the cursor and a highlight while the cursor's item fits. The mouse
-- shows the item's tooltip; a modified click links it (the socket click opens its sockets);
-- for the player, a click, a drag or a drop picks the item up or puts the cursor's item there. Using the item (right click) is protected and is not done here.
local HB = HaploBox
local K = HB.Kit

-- the events that change what a slot shows (the game's slot OnEvent)
-- blizzard: item-slot-kit
local EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "BAG_UPDATE", "ITEM_LOCK_CHANGED",
	"BAG_UPDATE_COOLDOWN", "UPDATE_INVENTORY_ALERTS", "UPDATE_INVENTORY_DURABILITY", "CURSOR_CHANGED" }

-- An item button tinted red (a broken or unusable item) or back to white, as the game's
-- item buttons are.
-- blizzard: item-slot-kit
function K.TintItem(b, red)
	local g = red and 0 or 1
	SetItemButtonTextureVertexColor(b, red and 0.9 or 1, g, g)
	SetItemButtonNormalTextureVertexColor(b, red and 0.9 or 1, g, g)
end

-- the slot's art while it is empty (the relic art where the unit has a relic slot)
-- blizzard: item-slot-kit
local function emptyArt(b)
	if b.checkRelic and UnitHasRelicSlot(b.unit) then return "Interface\\Paperdoll\\UI-PaperDoll-Slot-Relic.blp" end
	return b.emptyTexture
end

-- blizzard: item-slot-kit
-- lit while the cursor's item fits here
local function lightFit(b)
	if b.isPlayer and not b.readOnly and C_PaperDollInfo.CursorCanGoInSlot(b:GetID()) then b:LockHighlight() else b:UnlockHighlight() end
end

-- blizzard: item-slot-kit
local function paint(b)
	local u, id = b.unit, b:GetID()
	local texture = GetInventoryItemTexture(u, id)
	if texture then
		SetItemButtonTexture(b, texture)
		SetItemButtonCount(b, GetInventoryItemCount(u, id))
		K.TintItem(b, GetInventoryItemBroken(u, id) or GetInventoryItemEquippedUnusable(u, id))
		CooldownFrame_Set(b.Cooldown, GetInventoryItemCooldown(u, id))
	else
		SetItemButtonTexture(b, emptyArt(b))
		SetItemButtonCount(b, 0)
		K.TintItem(b, false)
		b.Cooldown:Hide()
	end
	SetItemButtonQuality(b, GetInventoryItemQuality(u, id), GetInventoryItemID(u, id))
	SetItemButtonDesaturated(b, b.isPlayer and IsInventoryItemLocked(id))
	lightFit(b)
end

-- blizzard: item-slot-kit
local function tooltip(b)
	if b.tooltipAnchor then GameTooltip:SetOwner(b.tooltipAnchor(b)) else GameTooltip:SetOwner(b, "ANCHOR_RIGHT") end
	if not GameTooltip:SetInventoryItem(b.unit, b:GetID()) then GameTooltip:SetText(_G[b.slotName:upper()]) end
	GameTooltip:Show()
end

-- blizzard: item-slot-kit
local function pickup(b)
	if b.isPlayer and not b.readOnly then PickupInventoryItem(b:GetID()) end
end

-- blizzard: item-slot-kit
local function onEvent(b, event, a, c)
	if not b:IsVisible() then return end
	if event == "PLAYER_EQUIPMENT_CHANGED" then
		if a == b:GetID() then paint(b) end
	elseif event == "UNIT_INVENTORY_CHANGED" then
		if a and UnitIsUnit(a, b.unit) then paint(b) end
	elseif event == "ITEM_LOCK_CHANGED" then
		if c == nil and a == b:GetID() then paint(b) end
	elseif event == "CURSOR_CHANGED" then
		lightFit(b)
	else
		paint(b)
	end
end

-- An equipment slot of a unit ("HeadSlot", "MainHandSlot", ... as the game names them),
-- or nil for a slot the game does not know. opts.readOnly: tooltip and links only (another
-- unit is always read-only). slot:Refresh() repaints it; it repaints itself on show.
-- slot:SetIgnored(on) marks it as left out of a gear set being saved (the game's mark).
-- slot:EmptyArt() is its art while empty. slot.tooltipAnchor = fn(slot) returning
-- GameTooltip:SetOwner's arguments places its tooltip elsewhere.
-- blizzard: item-slot-kit
function K.ItemSlot(parent, unit, slotName, opts)
	local id, emptyTexture, checkRelic = C_PaperDollInfo.GetInventorySlotInfo(slotName)
	if not id then return nil end
	local b = CreateFrame("ItemButton", nil, parent)
	b:SetID(id)
	b.unit, b.slotName, b.emptyTexture, b.checkRelic = unit, slotName, emptyTexture, checkRelic
	b.isPlayer = UnitIsUnit(unit, "player")
	b.readOnly = opts and opts.readOnly or not b.isPlayer
	b.Cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.Cooldown:SetAllPoints()
	b.ignoreTexture = b:CreateTexture(nil, "OVERLAY")
	b.ignoreTexture:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Transparent")
	b.ignoreTexture:SetAllPoints()
	b.ignoreTexture:Hide()
	b.SetIgnored = function(self, on) self.ignoreTexture:SetShown(on == true) end
	b.EmptyArt = emptyArt
	b:RegisterForDrag("LeftButton")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnEnter", tooltip)
	b.UpdateTooltip = tooltip
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self, button)
		if IsModifiedClick() then
			if IsModifiedClick("EXPANDITEM") then   -- the item's sockets
				if self.isPlayer and not self.readOnly and GetInventoryItemTexture(self.unit, self:GetID()) then SocketInventoryItem(self:GetID()) end
				return
			end
			HandleModifiedItemClick(GetInventoryItemLink(self.unit, self:GetID()))
		elseif button == "LeftButton" then
			pickup(self)
		end
	end)
	b:SetScript("OnDragStart", pickup)
	b:SetScript("OnReceiveDrag", pickup)
	for _, e in ipairs(EVENTS) do b:RegisterEvent(e) end
	b:SetScript("OnEvent", onEvent)
	b:SetScript("OnShow", paint)
	b.Refresh = paint
	if b:IsVisible() then paint(b) end   -- under a shown parent no OnShow comes
	return b
end
