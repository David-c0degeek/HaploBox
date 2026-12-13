-- The item slot kit: an equipment slot drawn and read as the game's character window's.


local function slot(unit, name, opts)
	login({}, standardTeam("Haplo"))
	inventoryGame()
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
	inventoryGame()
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

test("item slot: SetUnit shows another unit; read-only asked at creation holds for the player", function()
	party("Elya")
	W.other = { [1] = { texture = 301, quality = 3, id = 7001, link = "[Her Helm]" } }
	local s = slot("player", "HeadSlot")
	eq(s.readOnly, false, "the player's own: usable")
	s:SetUnit("party1")
	eq(s.shownTexture, 301, "repainted for the other unit")
	eq(s.readOnly, true, "another unit: read-only")
	s:SetUnit("player")
	eq(s.shownTexture, 101, "back to the player's")
	eq(s.readOnly, false, "usable again")
	local r = slot("party1", "HeadSlot", { readOnly = true })
	r:SetUnit("player")
	eq(r.readOnly, true, "asked read-only: kept for the player")
	r.scripts.OnClick(r, "LeftButton")
	eq(#W.picked, 0, "nothing picked up")
end)

test("item slot: a slot the game does not know gives no button", function()
	eq(slot("player", "NoSuchSlot"), nil, "nil")
end)

test("item slot: lit while the cursor's item fits it; not for a read-only slot", function()
	local s = slot("player", "HeadSlot")
	W.cursorFits[1] = true
	fire("CURSOR_CHANGED")
	eq(s.highlightLocked, true, "fits: lit")
	W.cursorFits[1] = nil
	fire("CURSOR_CHANGED")
	eq(s.highlightLocked, false, "no longer: unlit")
	local r = HB.Kit.ItemSlot(UIParent, "player", "HeadSlot", { readOnly = true })
	W.cursorFits[1] = true
	fire("CURSOR_CHANGED")
	eq(r.highlightLocked, false, "read-only: never lit")
end)

test("item slot: the fit light is right when shown again after the cursor changed, and when shown with an item held", function()
	inventoryGame()
	local parent = CreateFrame("Frame", nil, UIParent)
	local s = HB.Kit.ItemSlot(parent, "player", "HeadSlot")
	W.cursorFits[1] = true
	fire("CURSOR_CHANGED")
	eq(s.highlightLocked, true, "lit")
	parent:Hide()
	W.cursorFits[1] = nil
	fire("CURSOR_CHANGED")
	parent:Show()
	s.scripts.OnShow(s)
	eq(s.highlightLocked, false, "reopened after the item changed: unlit")
	W.cursorFits[1] = true
	local n = HB.Kit.ItemSlot(UIParent, "player", "HeadSlot")
	eq(n.highlightLocked, true, "made while a fitting item is held: lit")
end)

test("item slot: the socket click opens a filled slot's sockets, and links nothing", function()
	local s = slot("player", "HeadSlot")
	W.modified = { EXPANDITEM = true }
	s.scripts.OnClick(s, "LeftButton")
	eq(table.concat(W.socketed, ","), "1", "its sockets")
	eq(#W.linked, 0, "no link")
	local e = HB.Kit.ItemSlot(UIParent, "player", "RangedSlot")
	e.scripts.OnClick(e, "LeftButton")
	eq(#W.socketed, 1, "empty: nothing")
	W.modified = nil
end)
