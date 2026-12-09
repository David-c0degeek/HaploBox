-- Delete cheapest item: the window lists the cheapest stacks, deletes only on a row's
-- Delete click after checking the slot and the cursor, and opens by itself for full
-- bags while looting and for a trade that needs more slots than are free.

local function info(id, count, extra)
	local t = { itemID = id, stackCount = count or 1, hyperlink = "|Hitem:" .. id .. "|h[item " .. id .. "]|h",
		quality = 1, isBound = false, isLocked = false, iconFileID = 100 + id }
	for k, v in pairs(extra or {}) do t[k] = v end
	return t
end

-- W.slots["bag:slot"] = container info; W.family[bag]; W.free[bag]; W.quest / W.sets by
-- "bag:slot"; W.prices[id] = { price, class }
local function start(db, slots)
	W.slots = slots or {}
	W.sizes, W.family, W.free = { [0] = 8, [1] = 4 }, { [0] = 0, [1] = 256 }, { [0] = 0, [1] = 0 }
	W.quest, W.sets, W.prices = {}, {}, {}
	W.deletes, W.picks, W.cleared = 0, 0, 0
	C_Container = C_Container or {}
	C_Container.GetContainerNumSlots = function(bag) return W.sizes[bag] or 0 end
	C_Container.GetContainerNumFreeSlots = function(bag) return W.free[bag] or 0, W.family[bag] or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot) return W.slots[bag .. ":" .. slot] end
	C_Container.GetContainerItemQuestInfo = function(bag, slot)
		return W.quest[bag .. ":" .. slot] or { isQuestItem = false, isActive = false }
	end
	C_Container.GetContainerItemEquipmentSetInfo = function(bag, slot)
		local s = W.sets[bag .. ":" .. slot]
		if s == nil then return false, "" end
		return s, "Set"
	end
	C_Container.PickupContainerItem = function(bag, slot)
		W.picks = W.picks + 1
		local it = W.slots[bag .. ":" .. slot]
		if it then W.cursor = { id = W.cursorId or it.itemID, bag = bag, slot = slot } end
	end
	GetCursorInfo = function() if W.cursor then return "item", W.cursor.id end end
	ClearCursor = function() W.cleared = W.cleared + 1 W.cursor = nil end
	DeleteCursorItem = function()
		W.deletes = W.deletes + 1
		if W.refuseDelete then return end
		local c = W.cursor
		W.cursor = nil
		if c and not W.keepStack then W.slots[c.bag .. ":" .. c.slot] = nil end
	end
	C_Item.GetItemInfo = function(id)
		local p = W.prices[id]
		if not p then return nil end
		return "item " .. id, "|Hitem:" .. id .. "|h[item " .. id .. "]|h", 1, 1, 1, "", "", 1, "", 100 + id, p[1], p[2] or 0
	end
	db = db or {}
	db.modules = db.modules or { cheapest = true }
	login(db, standardTeam("Haplo"))
	local win = HB.Test.Cheapest()
	if win then
		local show = win.Show
		win.Show = function(self)
			if self.shown == false then
				show(self)
				if self.scripts and self.scripts.OnShow then self.scripts.OnShow(self) end
			end
		end
		local hide = win.Hide
		win.Hide = function(self)
			if self.shown ~= false then
				hide(self)
				for _, fn in ipairs(self.hooks and self.hooks.OnHide or {}) do fn(self) end
			end
		end
		win.shown = false
	end
	return win
end

local function shownRows(win)
	local out = {}
	for _, r in ipairs(win.rows) do if r.item and r.shown ~= false then out[#out + 1] = r end end
	return out
end
local function ids(win)
	local out = {}
	for _, r in ipairs(shownRows(win)) do out[#out + 1] = r.item.id .. "x" .. r.item.count end
	return table.concat(out, ",")
end

test("the window lists the cheapest stacks first and never what must not be deleted", function()
	local win = start(nil, {
		["0:1"] = info(2589, 2), ["0:2"] = info(4306), ["0:3"] = info(6948),
		["0:4"] = info(5000), ["0:5"] = info(5001, 1, { isBound = true }), ["0:6"] = info(5002, 1, { quality = 3 }),
		["0:7"] = info(5003, 1, { isLocked = true }), ["0:8"] = info(5004),
		["1:1"] = info(6265, 5),
	})
	W.prices = { [2589] = { 10 }, [4306] = { 50 }, [6948] = { 0 }, [5000] = { 1 }, [5001] = { 1 }, [5002] = { 1 },
		[5003] = { 1 }, [5004] = { 1 }, [6265] = { 0 } }
	W.quest["0:4"] = { isQuestItem = true, isActive = false }
	W.slots["0:8"].quality = nil
	HB.ToggleCheapest()
	eq(win:IsShown(), true, "opened")
	eq(ids(win), "2589x2,4306x1", "cheapest first; hearthstone, quest, soulbound, rare, locked, unknown quality and the soul bag left out")
	local first = shownRows(win)[1]
	assert(first.value:GetText():find("20", 1, true), "value is price times count: " .. tostring(first.value:GetText()))
	assert(win.info:GetText():find("You have", 1, true) and win.info:GetText():find("0", 1, true), "free slots shown")
	eq(W.deletes, 0, "opening deletes nothing")
end)

test("an item in an equipment set, a quest class item, an unloaded item or unreadable filters are left out", function()
	local win = start(nil, { ["0:1"] = info(2589), ["0:2"] = info(4306), ["0:3"] = info(7000), ["0:4"] = info(7001), ["0:5"] = info(7002) })
	W.prices = { [2589] = { 10 }, [4306] = { 50, 12 }, [7001] = { 5 }, [7002] = { 5 } }
	W.sets["0:1"] = true
	W.sets["0:5"] = "unreadable"
	W.secrets = { ["unreadable"] = true }
	local quest = C_Container.GetContainerItemQuestInfo
	C_Container.GetContainerItemQuestInfo = function(bag, slot)
		if slot == 4 then error("no quest info") end
		return quest(bag, slot)
	end
	HB.ToggleCheapest()
	W.secrets = nil
	eq(ids(win), "", "set, quest class, loading, quest info error and secret set flag: all left out")
	local asked = false
	for _, id in ipairs(W.itemRequests or {}) do if id == 7000 then asked = true end end
	eq(asked, true, "an unloaded item is asked for")
	C_Container.GetContainerItemEquipmentSetInfo = nil
	W.sets = {}
	HB.ToggleCheapest() HB.ToggleCheapest()
	eq(ids(win), "", "no equipment set API: nothing listed")
end)

test("a bag that changed kind or cannot be read, or an unknown item class, deletes nothing", function()
	local win = start(nil, { ["0:1"] = info(2589), ["0:2"] = info(4306), ["0:3"] = info(7000) })
	W.prices = { [2589] = { 10 }, [4306] = { 50 }, [7000] = { 5, "class" } }
	W.secrets = { ["class"] = true }
	HB.ToggleCheapest()
	eq(ids(win), "2589x1,4306x1", "a secret class is left out")
	local r = shownRows(win)[1]
	W.family[0] = 256
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "the bag became a special bag: nothing picked up")
	W.family[0] = "secret"
	W.secrets["secret"] = true
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "unreadable bag kind")
	W.family[0], W.secrets = 0, nil
	HB.ToggleCheapest() HB.ToggleCheapest()
	r = shownRows(win)[1]
	W.prices[2589] = { 10, nil }
	local get = C_Item.GetItemInfo
	C_Item.GetItemInfo = function(id)
		if id == 2589 then return "item 2589", "", 1, 1, 1, "", "", 1, "", 1, 10, nil end
		return get(id)
	end
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "class no longer known at the click")
	HB.ToggleCheapest() HB.ToggleCheapest()
	eq(ids(win), "4306x1", "an unknown class is not listed")
	eq(W.deletes, 0, "nothing deleted")
end)

test("a slot that cannot be read after the delete is not reported as deleted; an old timer never settles a later delete", function()
	local win = start(nil, { ["0:1"] = info(2589), ["0:2"] = info(4306) })
	W.prices = { [2589] = { 10 }, [4306] = { 50 } }
	HB.ToggleCheapest()
	W.keepStack = true
	shownRows(win)[1].delete.scripts.OnClick()
	local read = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function() error("no read") end
	advance(0.6)
	eq(printedMatching("deleted |Hitem"), 0, "not reported as deleted")
	eq(printedMatching("could not check"), 1, "says it could not check")
	C_Container.GetContainerItemInfo = read
	W.keepStack = false
	W.slots["0:1"] = nil
	HB.ToggleCheapest() HB.ToggleCheapest()
	W.printed = {}
	-- the first delete settles on the bag update; the second starts 0.3 s later and its
	-- check waits its own 0.5 s, not the first one's timer
	local win2 = win
	W.slots["0:1"] = info(2589)
	HB.ToggleCheapest() HB.ToggleCheapest()
	shownRows(win2)[1].delete.scripts.OnClick()
	fire("BAG_UPDATE_DELAYED")
	eq(printedMatching("deleted |Hitem"), 1, "first settled by the bag update")
	advance(0.3)
	W.keepStack = true
	HB.ToggleCheapest() HB.ToggleCheapest()
	shownRows(win2)[1].delete.scripts.OnClick()
	eq(W.deletes, 3, "second delete asked (the first part asked once)")
	advance(0.25)
	eq(printedMatching("could not delete"), 0, "the first timer did not settle the second delete")
	advance(0.3)
	eq(printedMatching("could not delete"), 1, "the second delete settles on its own timer")
	eq(printedMatching("deleted |Hitem"), 1, "only the first was deleted")
end)

test("Delete deletes the row's stack and says so once it has left the slot", function()
	local win = start(nil, { ["0:1"] = info(2589, 3), ["0:2"] = info(4306) })
	W.prices = { [2589] = { 10 }, [4306] = { 50 } }
	HB.ToggleCheapest()
	shownRows(win)[1].delete.scripts.OnClick()
	eq(W.deletes, 1, "deleted")
	eq(W.slots["0:1"], nil, "the cheapest stack")
	eq(W.slots["0:2"] ~= nil, true, "the other one stays")
	eq(printedMatching("deleted"), 0, "not said before the check")
	advance(0.6)
	eq(printedMatching("deleted .*item 2589.* x3"), 1, "said after the stack left")
end)

test("a changed slot or a busy cursor deletes nothing", function()
	local win = start(nil, { ["0:1"] = info(2589, 3) })
	W.prices = { [2589] = { 10 } }
	HB.ToggleCheapest()
	local r = shownRows(win)[1]
	W.slots["0:1"] = info(2589, 2)
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "other count: not even picked up")
	W.slots["0:1"] = info(4306, 3)
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "other item")
	W.slots["0:1"] = info(2589, 3, { isLocked = true })
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "locked")
	W.slots["0:1"] = info(2589, 3)
	HB.ToggleCheapest() HB.ToggleCheapest()   -- the locked stack had left the list
	r = shownRows(win)[1]
	W.cursor = { id = 1 }
	r.delete.scripts.OnClick()
	eq(W.picks, 0, "cursor busy")
	eq(W.cursor ~= nil, true, "someone else's cursor item is left alone")
	W.cursor = nil
	W.cursorId = 999
	r.delete.scripts.OnClick()
	eq(W.picks, 1, "picked up")
	eq(W.deletes, 0, "cursor holds another item: not deleted")
	eq(W.cursor, nil, "cursor cleared")
	eq(W.slots["0:1"] ~= nil, true, "stack kept")
end)

test("a delete the game refuses, or a stack still in its slot, is never reported as deleted", function()
	local win = start(nil, { ["0:1"] = info(2589, 3) })
	W.prices = { [2589] = { 10 } }
	HB.ToggleCheapest()
	W.refuseDelete = true
	shownRows(win)[1].delete.scripts.OnClick()
	eq(W.deletes, 1, "asked")
	eq(W.cursor, nil, "the item left on the cursor is cleared")
	eq(printedMatching("nothing deleted"), 1, "says nothing was deleted")
	W.refuseDelete, W.keepStack = false, true
	shownRows(win)[1].delete.scripts.OnClick()
	advance(0.6)
	eq(printedMatching("could not delete"), 1, "the stack stayed")
	eq(printedMatching("deleted |Hitem"), 0, "never deleted")
	DeleteCursorItem = function() error("restricted") end
	C_Container.PickupContainerItem(0, 1)
	W.cursor = nil
	shownRows(win)[1].delete.scripts.OnClick()
	eq(W.cursor, nil, "an error clears the cursor too")
end)

-- loot: W.lootSlots as in the loot tests
local function lootStubs(n)
	ERR_INV_FULL = ERR_INV_FULL or "Inventory is full."
	W.lootClosed = 0
	CloseLoot = function() W.lootClosed = W.lootClosed + 1 end
	W.lootCount = n
	GetNumLootItems = function() return W.lootCount end
end

test("full bags during a fast auto loot open the window; the loot window stays open", function()
	lootStubs(2)
	C_CVar = C_CVar or {}
	C_CVar.GetCVarBool = function(k) return k == "autoLootDefault" end
	IsModifiedClick = function() return false end
	GetLootSlotInfo = function() return 1, "item", 1, nil, 1, false end
	LootSlot = function(i) if i == 2 then fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL) end end
	local win = start({ modules = { cheapest = true, loot = true } })
	fire("LOOT_READY", true)
	eq(win:IsShown(), true, "shown although the error came before LOOT_OPENED")
	fire("LOOT_OPENED", true, false)
	advance(0.5)
	eq(W.lootClosed, 0, "the loot window stays open beside it")
	eq(W.deletes, 0, "nothing deleted")
end)

test("full bags in a loot window opened by hand open it with the Loot module off; once per window", function()
	lootStubs(2)
	local win = start({ modules = { cheapest = true, loot = false } })
	fire("LOOT_OPENED", false, false)
	fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL)
	eq(win:IsShown(), true, "shown")
	win:Hide()
	fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL)
	eq(win:IsShown(), false, "the same window: not again")
	fire("LOOT_CLOSED")
	W.lootCount = 0
	fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL)
	eq(win:IsShown(), false, "no loot (a quest reward, crafting): no window")
	W.lootCount = 1
	fire("LOOT_OPENED", false, false)
	fire("UI_ERROR_MESSAGE", 0, "Out of range.")
	eq(win:IsShown(), false, "another error")
	fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL)
	eq(win:IsShown(), true, "the next loot window opens it again")
	HB.SetOption("cheapestOnLoot", false)
	win:Hide()
	fire("LOOT_CLOSED")
	fire("UI_ERROR_MESSAGE", 0, ERR_INV_FULL)
	eq(win:IsShown(), false, "setting off")
	eq(W.deletes, 0, "events never delete")
end)

test("a trade opens it only when the offered items need more slots than are free, and it closes with the trade", function()
	local win = start()
	W.free[0] = 2
	W.trade = { "a" }
	GetTradeTargetItemInfo = function(i) return W.trade[i] end
	fire("TRADE_SHOW")
	fire("TRADE_TARGET_ITEM_CHANGED", 1)
	eq(win:IsShown(), false, "2 free, 1 offered")
	W.trade = { "a", "b", "c" }
	fire("TRADE_TARGET_ITEM_CHANGED", 3)
	eq(win:IsShown(), true, "2 free, 3 offered")
	fire("TRADE_CLOSED")
	eq(win:IsShown(), false, "closes with the trade")
	HB.ToggleCheapest()
	fire("TRADE_CLOSED")
	eq(win:IsShown(), true, "a window opened by hand stays")
	eq(W.deletes, 0, "events never delete")
end)

test("off: no window, no events, and the key says it is off", function()
	start({ modules = { cheapest = false } })
	eq(HB.Test.Cheapest(), nil, "no window")
	HB.ToggleCheapest()
	eq(printedMatching("Delete cheapest item is off"), 1, "says so")
end)

test("a named item whose price or class cannot be read is asked for, listed once it loads, and read again at the click", function()
	local win = start(nil, { ["0:1"] = info(7100), ["0:2"] = info(7101) })
	W.prices = { [7100] = { "unreadable price" }, [7101] = { 5, "unreadable class" } }
	HB.ToggleCheapest()
	eq(ids(win), "", "neither listed")
	local asked = {}
	for _, id in ipairs(W.itemRequests or {}) do asked[id] = (asked[id] or 0) + 1 end
	eq((asked[7100] or 0) .. "," .. (asked[7101] or 0), "1,1", "both asked for once")
	W.prices = { [7100] = { 3 }, [7101] = { 5 } }
	fire("ITEM_DATA_LOAD_RESULT", 7100, true)
	fire("ITEM_DATA_LOAD_RESULT", 7101, true)
	advance(1)
	eq(ids(win), "7100x1,7101x1", "listed after the load")
	W.prices[7100] = { 3, "unreadable class" }
	shownRows(win)[1].delete.scripts.OnClick(shownRows(win)[1].delete)
	eq(W.deletes, 0, "a class that became unreadable at the click deletes nothing")
end)

test("another item's info arriving between the click and the bag update does not settle the delete", function()
	local win = start(nil, { ["0:1"] = info(2589), ["0:2"] = info(4306) })
	W.prices = { [2589] = { 10 }, [4306] = { 50 } }
	HB.ToggleCheapest()
	W.printed = {}
	W.keepStack = true   -- the stack is still in its slot after the delete call
	shownRows(win)[1].delete.scripts.OnClick()
	HB.ItemInfo(9999)    -- another part asks for an item
	fire("ITEM_DATA_LOAD_RESULT", 9999, true)
	advance(0.1)
	eq(printedMatching("could not delete"), 0, "not settled by the item info")
	W.slots["0:1"] = nil   -- the stack leaves
	fire("BAG_UPDATE_DELAYED")
	eq(printedMatching("deleted |Hitem"), 1, "settled by the bag update")
	eq(printedMatching("could not delete"), 0, "never said it failed")
end)

test("the window drags by itself, keeps the place, and closes with Esc", function()
	start()
	HB.ToggleCheapest()
	checkWindowDrag(HB.Test.Cheapest(), "cheapestPos")
end)
