-- The item slot kit: an equipment slot drawn and read as the game's character window's.

local function game()
	W.inv = {
		[1] = { texture = 101, count = 0, quality = 4, id = 9001, link = "[Helm]", cd = { 10, 30, 1 } },
		[0] = { texture = 102, count = 200, quality = 1, id = 9002, link = "[Arrows]" },
	}
	W.slots = { HeadSlot = { 1, "head-empty" }, AmmoSlot = { 0, "ammo-empty" }, RangedSlot = { 18, "ranged-empty", true } }
	W.locked, W.relic, W.picked, W.linked = {}, false, {}, {}
	HEADSLOT, AMMOSLOT, RANGEDSLOT = "Head", "Ammo", "Ranged"
	C_PaperDollInfo = { GetInventorySlotInfo = function(name) local s = W.slots[name] if s then return s[1], s[2], s[3] end end }
	local function at(u, id) return u == "player" and W.inv[id] or (W.other and W.other[id]) or nil end
	function GetInventoryItemTexture(u, id) local i = at(u, id) return i and i.texture end
	function GetInventoryItemCount(u, id) local i = at(u, id) return i and i.count or 0 end
	function GetInventoryItemQuality(u, id) local i = at(u, id) return i and i.quality end
	function GetInventoryItemID(u, id) local i = at(u, id) return i and i.id end
	function GetInventoryItemLink(u, id) local i = at(u, id) return i and i.link end
	function GetInventoryItemBroken(u, id) local i = at(u, id) return i and i.broken or false end
	function GetInventoryItemEquippedUnusable(u, id) local i = at(u, id) return i and i.unusable or false end
	function GetInventoryItemCooldown(u, id) local i = at(u, id) local c = i and i.cd or { 0, 0, 0 } return c[1], c[2], c[3] end
	function IsInventoryItemLocked(id) return W.locked[id] == true end
	function UnitHasRelicSlot() return W.relic end
	function PickupInventoryItem(id) W.picked[#W.picked + 1] = id end
	function HandleModifiedItemClick(link) W.linked[#W.linked + 1] = link return true end
	function SetItemButtonTexture(b, t) b.shownTexture = t end
	function SetItemButtonCount(b, n) b.shownCount = n end
	function SetItemButtonQuality(b, q, id) b.shownQuality, b.shownItem = q, id end
	function SetItemButtonDesaturated(b, d) b.desat = d and true or false end
	function SetItemButtonTextureVertexColor(b, r, g, bl) b.tint = { r, g, bl } end
	function SetItemButtonNormalTextureVertexColor(b, r, g, bl) b.edgeTint = { r, g, bl } end
	GameTooltip.SetInventoryItem = function(self, u, id) self.invShown = at(u, id) and (u .. ":" .. id) or nil return self.invShown ~= nil end
end

local function slot(unit, name, opts)
	login({}, standardTeam("Haplo"))
	game()
	return HB.Kit.ItemSlot(UIParent, unit, name, opts)   -- under a shown parent: painted at once
end

test("item slot: an equipped item: icon, count, quality, cooldown, no tint", function()
	local s = slot("player", "HeadSlot")
	eq(s:GetID(), 1, "the game's slot id")
	eq(s.shownTexture, 101, "the icon")
	eq(s.shownCount, 0, "the count")
	eq(s.shownQuality, 4, "the quality edge")
	eq(s.shownItem, 9001, "for its item")
	eq(s.tint[1] == 1 and s.edgeTint[2] == 1, true, "not tinted")
	eq(s.desat, false, "not locked")
	eq(table.concat(s.Cooldown.cd, ","), "10,30", "its cooldown")
	W.inv[1].cd = { 50, 60, 1 }
	fire("BAG_UPDATE_COOLDOWN")
	eq(table.concat(s.Cooldown.cd, ","), "50,60", "a cooldown update repaints it")
end)

test("item slot: made under a hidden parent, painted when it shows", function()
	login({}, standardTeam("Haplo"))
	game()
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:Hide()
	local s = HB.Kit.ItemSlot(holder, "player", "HeadSlot")
	eq(s.shownTexture, nil, "hidden: not painted")
	holder:Show()
	s.scripts.OnShow(s)
	eq(s.shownTexture, 101, "shown: painted")
end)

test("item slot: empty shows the slot's own art; a relic slot its relic art", function()
	local s = slot("player", "RangedSlot")
	eq(s.shownTexture, "ranged-empty", "the slot's art")
	eq(s.shownCount, 0, "no count")
	eq(s.Cooldown:IsShown(), false, "no cooldown")
	W.relic = true
	s:Refresh()
	eq(s.shownTexture, "Interface\\Paperdoll\\UI-PaperDoll-Slot-Relic.blp", "the relic art")
end)

test("item slot: ammo shows its count", function()
	eq(slot("player", "AmmoSlot").shownCount, 200, "the stack")
end)

test("item slot: broken or unusable tints red; the alert event alone repaints it", function()
	local s = slot("player", "HeadSlot")
	W.inv[1].broken = true
	fire("UPDATE_INVENTORY_ALERTS")
	eq(table.concat(s.tint, ","), "0.9,0,0", "broken: red")
	eq(table.concat(s.edgeTint, ","), "0.9,0,0", "its edge too")
	W.inv[1].broken, W.inv[1].unusable = false, true
	fire("UPDATE_INVENTORY_ALERTS")
	eq(table.concat(s.tint, ","), "0.9,0,0", "unusable: red")
	W.inv[1].unusable = false
	fire("UPDATE_INVENTORY_ALERTS")
	eq(table.concat(s.tint, ","), "1,1,1", "fine again")
end)

test("item slot: the lock follows ITEM_LOCK_CHANGED for its own slot only", function()
	local s = slot("player", "HeadSlot")
	W.locked[1] = true
	fire("ITEM_LOCK_CHANGED", 5, 3)
	eq(s.desat, false, "a bag slot's lock: not this one")
	fire("ITEM_LOCK_CHANGED", 1)
	eq(s.desat, true, "its own: locked")
end)

test("item slot: an equipment change repaints only its slot, and only while shown", function()
	local s = slot("player", "HeadSlot")
	W.inv[1].texture = 111
	fire("PLAYER_EQUIPMENT_CHANGED", 5, true)
	eq(s.shownTexture, 101, "another slot: unchanged")
	fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
	eq(s.shownTexture, 111, "its slot: repainted")
	s:Hide()
	W.inv[1].texture = 121
	fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
	eq(s.shownTexture, 111, "hidden: not painted")
	s:Show()
	s.scripts.OnShow(s)
	eq(s.shownTexture, 121, "shown again: painted")
end)

test("item slot: the tooltip is the item's, or the slot's name when empty", function()
	local s = slot("player", "HeadSlot")
	s.scripts.OnEnter(s)
	eq(GameTooltip.invShown, "player:1", "the item's tooltip")
	local e = HB.Kit.ItemSlot(UIParent, "player", "RangedSlot")
	e.scripts.OnEnter(e)
	eq(GameTooltip.text, "Ranged", "the slot's name")
end)

test("item slot: a modified click links; a click, drag or drop picks up for the player", function()
	local s = slot("player", "HeadSlot")
	W.modified = { CHATLINK = true }
	s.scripts.OnClick(s, "LeftButton")
	eq(W.linked[1], "[Helm]", "linked")
	eq(#W.picked, 0, "not picked up")
	W.modified = nil
	s.scripts.OnClick(s, "LeftButton")
	s.scripts.OnDragStart(s)
	s.scripts.OnReceiveDrag(s)
	eq(table.concat(W.picked, ","), "1,1,1", "click, drag and drop")
	s.scripts.OnClick(s, "RightButton")
	eq(#W.picked, 3, "a right click does not pick up or use")
end)

test("item slot: read-only and another unit's slot: tooltip and links, nothing picked up", function()
	local s = slot("player", "HeadSlot", { readOnly = true })
	s.scripts.OnClick(s, "LeftButton")
	s.scripts.OnReceiveDrag(s)
	eq(#W.picked, 0, "read-only: nothing")
	party("Elya")
	W.other = { [1] = { texture = 301, quality = 3, id = 7001, link = "[Her Helm]" } }
	local o = HB.Kit.ItemSlot(UIParent, "party1", "HeadSlot")
	eq(o.shownTexture, 301, "the other unit's item")
	eq(o.desat, false, "no lock read for another unit")
	o.scripts.OnClick(o, "LeftButton")
	o.scripts.OnDragStart(o)
	eq(#W.picked, 0, "another unit: nothing picked up")
	W.modified = { CHATLINK = true }
	o.scripts.OnClick(o, "LeftButton")
	eq(W.linked[#W.linked], "[Her Helm]", "linked")
	W.modified = nil
	W.other[1].texture = 302
	fire("UNIT_INVENTORY_CHANGED", "party2")
	eq(o.shownTexture, 301, "another unit's change: not this one")
	fire("UNIT_INVENTORY_CHANGED", "party1")
	eq(o.shownTexture, 302, "its unit's change: repainted")
end)

test("item slot: a slot the game does not know gives no button", function()
	eq(slot("player", "NoSuchSlot"), nil, "nil")
end)
