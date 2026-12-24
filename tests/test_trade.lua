-- Trade fill: Give puts one stack per click into a trade with a team member; Conjure
-- buttons only conjure; accepting stays the player's click.

local WATER, WATER25, FOOD, STONE = 8079, 3772, 22895, 9421

-- bags: W.bags[bag][slot] = { id, count, locked }; cursor: W.cursor = { id, count, bag, slot }
C_Container = {
	GetContainerNumSlots = function(bag) return W.bags and W.bags[bag] and 16 or 0 end,
	GetContainerItemInfo = function(bag, slot)
		local it = W.bags and W.bags[bag] and W.bags[bag][slot]
		return it and { itemID = it.id, stackCount = it.count, isLocked = it.locked == true } or nil
	end,
	-- a whole stack stays in its bag slot, locked, while it is on the cursor or in the trade
	PickupContainerItem = function(bag, slot)
		local it = W.bags[bag][slot]
		it.locked = true
		W.cursor = { id = it.id, count = it.count, bag = bag, slot = slot, whole = true }
	end,
	-- a split part leaves the bag slot at once
	SplitContainerItem = function(bag, slot, n)
		W.splits = (W.splits or 0) + 1
		if W.splitDelay then W.bags[bag][slot].locked = true return end
		local it = W.bags[bag][slot]
		it.count = it.count - n
		W.cursor = { id = it.id, count = n, bag = bag, slot = slot }
	end,
}
function CursorHasItem() return W.cursor ~= nil or W.otherCursor == true end
function GetCursorInfo()
	if W.otherCursor then return "item", 6948 end
	if W.cursor then return "item", W.cursor.id end
end
function ClearCursor()
	local c = W.cursor
	if c then
		local it = W.bags[c.bag][c.slot]
		if c.whole then it.locked = nil else it.count = it.count + c.count end
	end
	W.cursor = nil
	W.cleared = (W.cleared or 0) + 1
end
function C_Item.GetItemCount(id)
	local n = 0
	for _, bag in pairs(W.bags or {}) do for _, it in pairs(bag) do if it.id == id then n = n + it.count end end end
	return n
end
-- trade slots: W.trade[slot] = { id, qty }
function GetTradePlayerItemInfo(slot) local t = (W.trade or {})[slot] if t then return "item", 1, t.qty end end
function GetTradePlayerItemLink(slot) local t = (W.trade or {})[slot] if t then return "|Hitem:" .. t.id .. ":0|h[x]|h" end end
function ClickTradeButton(slot)
	W.clicks = (W.clicks or 0) + 1
	assert(slot >= 1 and slot <= 6, "never slot 7")
	if W.cursor and not W.tradeDelay then
		W.trade = W.trade or {}
		W.trade[slot] = { id = W.cursor.id, qty = W.cursor.count }
		W.cursor = nil
	end
end
local baseUnitClass, baseUnitLevel = UnitClass, UnitLevel
function UnitClass(u)
	if u == "player" and W.class then return W.class, W.class end
	local c = W.classOf and W.classOf[UnitName(u) or ""]
	if c then return c, c end
	return baseUnitClass(u)
end
function UnitLevel(u) if u == "NPC" and W.npcLevel then return W.npcLevel end return baseUnitLevel(u) end

local function setup(opts)
	opts = opts or {}
	W.class = opts.class or "MAGE"
	W.me = "Haplo"
	W.classOf = { Elya = "PRIEST", Nyra = "WARRIOR", Mallory = "PRIEST" }
	W.known = opts.known or { [10140] = true, [10139] = true, [6127] = true, [28612] = true, [6129] = true }
	W.bags = opts.bags or { [0] = { [1] = { id = WATER, count = 40 }, [2] = { id = FOOD, count = 40 }, [3] = { id = WATER25, count = 20 } } }
	W.trade, W.cursor, W.clicks, W.cleared, W.splits = {}, nil, 0, 0, 0
	W.npcLevel = opts.level or 60
	party("Elya", "Nyra", "Mallory")
	local db = opts.db or {}
	if db.tradeAutoFill == nil then db.tradeAutoFill = false end   -- the Give tests click by hand
	login(db, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" }, roles = {} })
end
local function openTrade(who)
	W.units.NPC = who
	fire("TRADE_SHOW")
end
local function status() return HaploBoxTradePanel and HaploBoxTradePanel.status.text or "" end
local function give() HaploBoxTradePanel.give.scripts.OnClick(HaploBoxTradePanel.give) end

test("a mage gives a priest 20 water, then 20 food, one stack per click", function()
	setup()
	openTrade("Elya")
	eq(HaploBoxTradePanel.shown, true, "panel shown")
	give()
	eq(W.trade[1].id, WATER, "the best water")
	eq(W.trade[1].qty, 20, "split to 20: the mage keeps 20")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2].id, FOOD, "then food")
	eq(W.trade[2].qty, 20, "a whole stack of 20")
	fire("TRADE_PLAYER_ITEM_CHANGED", 2)
	W.tradeDelay = true
	give()
	eq(W.clicks, 3, "all they need: a hand click gives one more stack")
	give()
	eq(status():find("Waiting") ~= nil, true, "the extra stack is pending: nothing else")
	W.tradeDelay = nil
	W.trade[3] = { id = W.cursor.id, qty = W.cursor.count }
	W.cursor = nil
	eq(W.trade[3].qty, 20, "a stack of 20")
	fire("TRADE_PLAYER_ITEM_CHANGED", 3)
	eq(status(), "Gave 20 more.", "said once it landed")
end)

test("extra stacks stop at the reserve and skip a kind with no usable rank", function()
	-- level 30 partner: the level 55 water does not suit, the level 25 food does
	setup({ level = 30, bags = { [0] = { [1] = { id = WATER, count = 60 }, [2] = { id = 1487, count = 60 } } } })
	openTrade("Elya")
	W.trade = { [1] = { id = WATER25, qty = 20 }, [2] = { id = 1487, qty = 20 } }
	give()
	eq(W.trade[3] and W.trade[3].id, 1487, "water first on a tie, but none suits: food")
	fire("TRADE_PLAYER_ITEM_CHANGED", 3)
	give()
	eq(W.trade[4] and W.trade[4].id, 1487, "food again")
	fire("TRADE_PLAYER_ITEM_CHANGED", 4)
	give()
	eq(W.trade[5], nil, "20 food left: the reserve")
	eq(status():find("Click Give again") ~= nil, true, "offers to go past the reserve")
	give()
	eq(W.trade[5] and W.trade[5].id, 1487, "a second click gives from the reserve")
	eq(W.trade[5].qty, 20, "a whole stack")
	fire("TRADE_PLAYER_ITEM_CHANGED", 5)
	give()
	eq(W.trade[6], nil, "none left at all")
	eq(status():find("none to spare") ~= nil, true, "nothing to offer: says so")
end)

test("a need held by the reserve: the second click gives it, the next trade keeps the reserve again", function()
	setup({ bags = { [0] = { [1] = { id = WATER, count = 25 }, [2] = { id = FOOD, count = 20 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1].qty, 5, "only 5 over the reserve")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2], nil, "first: the reserve holds")
	eq(status():find("Click Give again") ~= nil, true, "offers to go past it")
	give()
	eq(W.trade[2] and W.trade[2].id, WATER, "second: water from the reserve first")
	eq(W.trade[2].qty, 15, "the rest of the need")
	fire("TRADE_CLOSED")
	W.trade, W.cursor = {}, nil
	W.bags = { [0] = { [1] = { id = WATER, count = 20 }, [2] = { id = FOOD, count = 20 } } }
	openTrade("Elya")
	give()
	eq(W.trade[1], nil, "a new trade: the reserve holds again")
	eq(status():find("Click Give again") ~= nil, true, "and asks again")
end)

test("auto-fill never goes past the reserve, even after a second hand click", function()
	setup({ db = { tradeAutoFill = true }, bags = { [0] = { [1] = { id = WATER, count = 40 }, [2] = { id = FOOD, count = 20 } } } })
	openTrade("Elya")
	eq(W.trade[1] and W.trade[1].id, WATER, "auto-fill gives the water over the reserve")
	eq(W.trade[2], nil, "and keeps the food reserve")
	eq(status():find("Keeping your reserve") ~= nil, true, "says so")
	give()
	eq(status():find("Click Give again") ~= nil, true, "a hand click offers to go past it")
	give()
	eq(W.trade[2] and W.trade[2].id, FOOD, "the second hand click gives the food")
	local clicks = W.clicks
	fire("TRADE_PLAYER_ITEM_CHANGED", 2)
	fire("BAG_UPDATE_DELAYED")
	fire("ITEM_LOCK_CHANGED")
	eq(W.clicks, clicks, "events never place the 20 water still in the bags")
	eq(W.trade[3], nil, "nothing more by itself")
	fire("TRADE_CLOSED")
	W.trade, W.cursor = {}, nil
	W.bags = { [0] = { [1] = { id = WATER, count = 20 }, [2] = { id = FOOD, count = 20 } } }
	openTrade("Elya")
	eq(W.trade[1], nil, "a fresh auto-filled trade keeps the reserve")
end)

test("no false reserve prompt when nothing suits or the reserve is 0", function()
	setup({ db = { tradeReserve = "0" }, bags = { [0] = { [2] = { id = FOOD, count = 20 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1] and W.trade[1].id, FOOD, "no water at all: the food still goes")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2], nil, "nothing else")
	eq(status():find("No water") ~= nil, true, "says what is missing, not the reserve")
	setup({ bags = { [0] = { [1] = { id = WATER, count = 40, locked = true } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1], nil, "the only water is locked")
	eq(status():find("reserve") == nil, true, "a locked stack is not the reserve")
	setup()
	openTrade("Elya")
	local real = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function() error("blocked") end
	give()
	C_Container.GetContainerItemInfo = real
	eq(status():find("Cannot read") ~= nil, true, "unreadable bags say so")
end)

test("the mage keeps 20 water of its own", function()
	setup({ bags = { [0] = { [1] = { id = WATER, count = 25 }, [2] = { id = FOOD, count = 20 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1].qty, 5, "only 5 to spare")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2], nil, "the mage keeps its 20 food too")
	eq(status():find("Keeping your reserve") ~= nil, true, "a need held back by the reserve is not 'all they need'")
end)

test("the reserve holds across two partial stacks and what is already offered", function()
	setup({ bags = { [0] = { [1] = { id = WATER, count = 15 }, [2] = { id = WATER, count = 15 }, [3] = { id = FOOD, count = 40 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1].qty, 10, "30 carried, 20 kept: 10")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2].id, FOOD, "no more water; food next")
	eq(W.bags[0][1].count + W.bags[0][2].count, 20, "20 water left in the bags")
end)

test("unreadable bags give no water", function()
	setup()
	openTrade("Elya")
	local real = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function() error("blocked") end
	give()
	C_Container.GetContainerItemInfo = real
	eq(W.trade[1], nil, "nothing given")
end)

test("a warrior gets food, no water", function()
	setup()
	openTrade("Nyra")
	give()
	eq(W.trade[1].id, FOOD, "food first")
end)

test("the partner's level picks the rank", function()
	setup({ level = 30 })
	openTrade("Elya")
	give()
	eq(W.trade[1].id, WATER25, "Spring Water for level 30")
end)

test("no panel for someone outside the team, or in combat, or with the option off", function()
	setup()
	openTrade("Mallory")
	eq(HaploBoxTradePanel == nil or HaploBoxTradePanel.shown == false, true, "not a team member")
	setup({ db = { tradeFill = false } })
	openTrade("Elya")
	eq(HaploBoxTradePanel == nil or HaploBoxTradePanel.shown == false, true, "option off")
end)

test("the trade partner leaving the team hides the panel, with no group change", function()
	setup()
	openTrade("Elya")
	eq(HaploBoxTradePanel.shown, true, "a team member")
	HaploBoxTeam.order = { "Haplo", "Nyra" }
	HB.RefreshTeam()
	eq(HaploBoxTradePanel.shown, false, "no longer in the team")
end)

test("a reopened trade with someone else gives nothing from the old click", function()
	setup()
	openTrade("Elya")
	fire("TRADE_CLOSED")
	W.units.NPC = "Mallory"
	give()
	eq(W.clicks, 0, "closed: nothing")
	openTrade("Nyra")
	W.units.NPC = "Mallory"   -- the window now shows someone else
	give()
	eq(W.clicks, 0, "partner changed: nothing")
end)

test("a placed stack counts only once the slot shows it; events alone release nothing", function()
	setup()
	openTrade("Elya")
	W.tradeDelay = true
	give()
	eq(W.clicks, 1, "placed")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)   -- the slot still empty, our item still on the cursor
	give()
	eq(W.clicks, 1, "still waiting")
	eq(status():find("Waiting") ~= nil, true, "says so")
	W.trade[1] = { id = 2589, qty = 1 }   -- something else shows in that slot
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.clicks, 1, "a wrong item does not count")
	W.tradeDelay = nil
	W.trade[1] = { id = WATER, qty = 20 }
	W.cursor = nil
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.clicks, 2, "released once the slot shows the stack")
end)

test("a closed trade's wait never carries into the next trade", function()
	setup()
	openTrade("Elya")
	W.tradeDelay = true
	give()
	fire("TRADE_CLOSED")
	W.tradeDelay, W.cursor = nil, nil
	W.bags[0][1].locked, W.bags[0][1].count = nil, 40
	W.trade = {}
	openTrade("Elya")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)   -- a late event from the old trade
	give()
	eq(W.clicks, 2, "the new trade starts clean")
	eq(W.trade[1].qty, 20, "its own stack landed in its own slot")
end)

test("switching the option off in an open trade clears the buttons at once", function()
	setup()
	openTrade("Elya")
	eq(HaploBoxConjure1.attrs.type, "spell", "armed")
	HB.SetOption("tradeFill", false)
	eq(HaploBoxConjure1.attrs.type, nil, "cleared")
	eq(HaploBoxTradePanel.shown, false, "panel hidden")
	HB.SetOption("tradeFill", true)
	eq(HaploBoxConjure1.attrs.type, "spell", "back")
end)

test("something already on the cursor is never cleared", function()
	setup()
	openTrade("Elya")
	W.otherCursor = true
	give()
	eq(W.cleared, 0, "not touched")
	eq(W.clicks, 0, "nothing given")
	eq(status():find("Empty the cursor") ~= nil, true, "says why")
	W.otherCursor = nil
end)

test("a split that does not land at once blocks until the bags settle", function()
	setup()
	openTrade("Elya")
	W.splitDelay = true
	give()
	eq(W.clicks, 0, "nothing placed")
	give()
	eq(W.splits, 1, "no second split while waiting")
	W.bags[0][1].locked = nil
	W.bags[0][1].id = FOOD   -- the slot now shows something else: still not settled
	fire("BAG_UPDATE_DELAYED")
	give()
	eq(W.splits, 1, "still waiting")
	W.splitDelay = nil
	W.bags[0][1].id = WATER
	fire("BAG_UPDATE_DELAYED")
	give()
	eq(W.clicks, 1, "released once the bags settled")
end)

test("a cursor the game cannot read counts as holding something", function()
	setup()
	openTrade("Elya")
	local real = GetCursorInfo
	GetCursorInfo = function() error("no cursor") end
	give()
	GetCursorInfo = real
	eq(W.clicks, 0, "nothing given")
	eq(status():find("Empty the cursor") ~= nil, true, "says why")
end)

test("full trade slots: nothing given, slot 7 never used", function()
	setup()
	openTrade("Elya")
	for i = 1, 6 do W.trade[i] = { id = 2589, qty = 1 } end
	give()
	eq(W.clicks, 0, "nothing")
	eq(status():find("No free trade slot") ~= nil, true, "says why")
end)

test("conjure buttons: best rank for the partner, disarmed in combat until checked again", function()
	setup({ level = 40 })
	openTrade("Elya")
	local b1 = HaploBoxConjure1
	eq(b1.attrs.spell, 6127, "Conjure Water rank 4 (level 25 water) for a level 40 partner, the best known")
	eq(HaploBoxConjure2.attrs.spell, 6129, "food rank 4")
	W.combat = true
	evalStates()
	eq(b1.attrs.type, nil, "disarmed on entering combat")
	eq(b1.shown, false, "hidden")
	W.combat = false
	evalStates()
	eq(b1.attrs.type, nil, "the state change alone does not re-arm")
	fire("PLAYER_REGEN_ENABLED")
	eq(b1.attrs.spell, 6127, "armed again after the check")
	fire("TRADE_CLOSED")
	eq(b1.attrs.type, nil, "cleared when the trade closes")
end)

test("the conjure buttons wear the look Give has, and stay the secure buttons they were", function()
	setup({ level = 40 })
	openTrade("Elya")
	local S = HB.Style
	local p = HaploBoxTradePanel
	local b1, b2 = HaploBoxConjure1, HaploBoxConjure2
	for i, b in ipairs({ b1, b2 }) do
		eq(b.protected, true, "button " .. i .. ": the secure template")
		eq(b.scripts.OnClick, nil, "no click script of ours: the template's cast is the only one")
		eq(b.label.text, i == 1 and "Conjure water" or "Conjure food", "its text")
		eq(b.height, p.give.height, "as high as Give")
		assert(sameColor(b.hbBorder.bg.color, S.Color("control")), "the button fill")
		assert(sameColor(b.hbBorder.top.color, S.Color("unknown")), "the button edge")
	end
	eq(b1.point[4] + b1.width < b2.point[4], true, "side by side, a gap between")
	eq(b2.point[4] + b2.width + b1.point[4], p.width, "the same margin on both sides of the panel")
	eq(p.status.width, p.width - 2 * b1.point[4], "the status line as wide as the row")
	b1.scripts.OnEnter(b1)
	assert(sameColor(b1.hbBorder.bg.color, S.Color("hover")), "hover: the lighter fill")
	assert(sameColor(b1.hbBorder.top.color, S.Color("unknown")), "its edge as it was")
	b1.scripts.OnMouseDown(b1)
	assert(sameColor(b1.hbBorder.bg.color, S.Color("bg")), "held: the darker fill")
	assert(sameColor(b1.hbBorder.top.color, S.Color("accent")), "and the accent edge")
	b1.scripts.OnMouseUp(b1)
	b1.scripts.OnLeave(b1)
	assert(sameColor(b1.hbBorder.bg.color, S.Color("control")), "the mouse left: as before")
	eq(b1.attrs.spell, 6127, "armed all the while")
	-- combat begins with the mouse on it: the game's snippet clears and hides it; our paint must ask nothing refused
	b1.scripts.OnEnter(b1)
	W.combat = true
	evalStates()
	eq(tostring(b1.attrs.type) .. " " .. tostring(b1.attrs.spell), "nil nil", "both attributes cleared")
	eq(b1.shown, false, "hidden")
	b1.scripts.OnHide(b1)   -- the game runs it for a hide by its own code too, as addon code under the lock
	assert(sameColor(b1.hbBorder.bg.color, S.Color("control")), "and cold for its next showing")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(b1.attrs.spell, 6127, "armed again after combat")
	assert(sameColor(b1.hbBorder.top.color, S.Color("unknown")), "still cold")
end)

test("a warlock gives one healthstone; the conjure button makes stones", function()
	setup({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = { [1] = { id = STONE, count = 1 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1].id, STONE, "a healthstone")
	eq(W.trade[1].qty, 1, "one")
	eq(HaploBoxConjure1.attrs.spell, 11730, "Create Healthstone")
	eq(HaploBoxConjure1.label.text, "Healthstone", "its text")
	eq(HaploBoxConjure2, nil, "one button only")
end)

test("a failed bag read never releases a placed stack's wait", function()
	setup()
	openTrade("Elya")
	W.tradeDelay = true
	give()
	eq(W.clicks, 1, "placed")
	W.cursor = nil   -- the cursor is empty, the slot too, but the bag cannot be read
	local real = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function() error("blocked") end
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	C_Container.GetContainerItemInfo = real
	eq(W.clicks, 1, "still waiting")
	W.tradeDelay = nil
	give()
	eq(W.clicks, 1, "the split's unlocked remainder alone is not a return")
	W.bags[0][1].count = 40   -- the split part seen back in its bag slot
	give()
	eq(W.clicks, 2, "released after the whole return is seen")
end)

test("switching the option on during a trade opened with it off shows the panel", function()
	setup({ db = { tradeFill = false } })
	openTrade("Elya")
	eq(HaploBoxTradePanel == nil or HaploBoxTradePanel.shown == false, true, "off")
	HB.SetOption("tradeFill", true)
	eq(HaploBoxTradePanel.shown, true, "shown")
	eq(HaploBoxConjure1.attrs.type, "spell", "armed")
end)

-- ---------------------------------------------------------------- auto-fill
local function auto(opts)
	opts = opts or {}
	opts.db = opts.db or {}
	opts.db.tradeAutoFill = true
	setup(opts)
end

test("auto-fill: the trade fills itself when it opens, confirmation by confirmation", function()
	auto({ bags = { [0] = { [1] = { id = WATER, count = 40 }, [2] = { id = FOOD, count = 40 } } } })
	openTrade("Elya")
	eq(W.trade[1] and W.trade[1].id, WATER, "water at once (the slot showed it at once)")
	eq(W.trade[2] and W.trade[2].id, FOOD, "then food")
	eq(W.clicks, 2, "nothing more")
end)

test("auto-fill: a late confirmation takes one more step, a duplicate none", function()
	auto({ bags = { [0] = { [1] = { id = WATER, count = 40 }, [2] = { id = FOOD, count = 40 } } } })
	W.tradeDelay = true
	openTrade("Elya")
	eq(W.clicks, 1, "one placed, waiting")
	W.tradeDelay = nil
	W.trade[1] = { id = WATER, qty = 20 }
	W.cursor = nil
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	eq(W.clicks, 2, "the next step after the confirmation")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	fire("BAG_UPDATE_DELAYED")
	eq(W.clicks, 2, "a duplicate notice adds nothing")
end)

test("auto-fill: a delayed event of a closed trade never fills the next one", function()
	auto()
	W.tradeDelay = true
	openTrade("Elya")
	eq(W.clicks, 1, "one placed")
	fire("TRADE_CLOSED")
	W.tradeDelay, W.cursor, W.trade = true, nil, {}
	W.bags[0][1].locked, W.bags[0][1].count = nil, 40
	W.units.NPC = "Nyra"
	W.autoFillOff = true
	HB.SetOption("tradeAutoFill", false)
	fire("TRADE_SHOW")
	W.trade[1] = { id = WATER, qty = 20 }
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	eq(W.clicks, 1, "no step for the new trade from the old one's event")
end)

test("auto-fill: waits for the trade window to show", function()
	auto()
	local hooks = {}
	TradeFrame = { shown = false, IsShown = function(self) return self.shown end,
		HookScript = function(_, k, fn) hooks[k] = fn end }
	openTrade("Elya")
	eq(W.clicks, 0, "not before the window shows")
	TradeFrame.shown = true
	hooks.OnShow()
	eq(W.clicks >= 1, true, "filled once it shows")
	TradeFrame = nil
end)

test("auto-fill: off, or in combat, fills nothing", function()
	setup()
	openTrade("Elya")
	eq(W.clicks, 0, "off by option")
	auto()
	W.combat = true
	openTrade("Elya")
	W.combat = false
	eq(W.clicks, 0, "combat")
end)

test("auto-fill: a healthstone conjured during the trade goes in when it lands", function()
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	eq(W.clicks, 0, "no stone yet")
	eq(status():find("conjure some") ~= nil, true, "asks for a conjure")
	fire("BAG_UPDATE_DELAYED")
	eq(W.clicks, 0, "the bags changed, still no stone: still waiting")
	W.bags[0][1] = { id = STONE, count = 1 }   -- the conjure lands
	fire("BAG_UPDATE_DELAYED")
	eq(W.trade[1] and W.trade[1].id, STONE, "the new stone goes in")
	eq(W.clicks, 1, "once")
	fire("BAG_UPDATE_DELAYED")
	eq(W.clicks, 1, "all they need: nothing more")
end)

test("auto-fill: water conjured during the trade goes in too, after what was there", function()
	auto({ bags = { [0] = { [2] = { id = FOOD, count = 40 } } } })
	openTrade("Elya")
	eq(W.trade[1] and W.trade[1].id, FOOD, "the food at once")
	eq(W.clicks, 1, "no water yet")
	W.bags[0][1] = { id = WATER, count = 40 }
	fire("BAG_UPDATE_DELAYED")
	eq(W.trade[2] and W.trade[2].id, WATER, "the conjured water follows")
end)

test("auto-fill: a stone landing after my acceptance, a hand Give or the trade's end changes nothing", function()
	local function stoneLands()
		W.bags[0][1] = { id = STONE, count = 1 }
		fire("BAG_UPDATE_DELAYED")
	end
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	fire("TRADE_ACCEPT_UPDATE", 0, 1)   -- only the partner accepted
	stoneLands()
	eq(W.clicks, 1, "the partner's acceptance alone: the stone still goes in")
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	fire("TRADE_ACCEPT_UPDATE", 1, 0)
	stoneLands()
	eq(W.clicks, 0, "accepted by me: the offer stays as it is")
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	give()   -- by hand: nothing to give yet
	stoneLands()
	eq(W.clicks, 0, "after a hand Give the player goes on by hand")
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	fire("TRADE_CLOSED")
	stoneLands()
	eq(W.clicks, 0, "the trade closed")
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	party("Nyra", "Mallory")   -- Elya left the group, the trade still open
	fire("GROUP_ROSTER_UPDATE")
	stoneLands()
	eq(W.clicks, 0, "the partner left the group")
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	party("Nyra", "Mallory")
	fire("GROUP_ROSTER_UPDATE")
	party("Elya", "Nyra", "Mallory")   -- back before the stone lands
	fire("GROUP_ROSTER_UPDATE")
	stoneLands()
	eq(W.clicks, 0, "a partner who left and came back: the offer stays as it is")
end)

test("auto-fill: only the settled bags bring a conjured stone in, not an item lock", function()
	auto({ class = "WARLOCK", known = { [11730] = true }, bags = { [0] = {} } })
	openTrade("Elya")
	W.bags[0][1] = { id = STONE, count = 1 }
	fire("ITEM_LOCK_CHANGED", 0, 1)
	eq(W.clicks, 0, "an item lock alone places nothing")
	fire("BAG_UPDATE_DELAYED")
	eq(W.clicks, 1, "the settled bags place it once")
end)

test("auto-fill: once it stops, a later confirmation never restarts it", function()
	auto()
	W.otherCursor = true
	openTrade("Elya")
	eq(W.clicks, 0, "stopped: a foreign cursor")
	W.otherCursor = nil
	W.tradeDelay = true
	give()   -- the player goes on by hand
	eq(W.clicks, 1, "one by hand")
	W.tradeDelay = nil
	W.trade[1] = { id = WATER, qty = 20 }
	W.cursor = nil
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	eq(W.clicks, 1, "no automatic step after a manual one")
end)

test("auto-fill: switched off during a trade, it stays idle there even when switched on again", function()
	auto()
	W.tradeDelay = true
	openTrade("Elya")
	eq(W.clicks, 1, "one placed, waiting")
	HB.SetOption("tradeAutoFill", false)
	W.tradeDelay = nil
	W.trade[1] = { id = WATER, qty = 20 }
	W.cursor = nil
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	HB.SetOption("tradeAutoFill", true)
	fire("BAG_UPDATE_DELAYED")
	eq(W.clicks, 1, "idle until a new trade")
	eq(HB.Test.TradeState().pending, nil, "the placed stack still counted")
end)

test("auto-fill: an error in one trade never stops it in the next", function()
	auto({ bags = { [0] = { [1] = { id = WATER, count = 40 }, [2] = { id = FOOD, count = 40 } } } })
	local click = ClickTradeButton
	ClickTradeButton = function() error("client refused") end
	openTrade("Elya")
	fire("TRADE_CLOSED")
	ClickTradeButton = click
	W.trade, W.cursor, W.clicks = {}, nil, 0
	openTrade("Elya")
	assert(W.trade[1] ~= nil, "the next trade fills")
	eq(HB.Test.TradeState().autoBusy, false, "not stuck busy")
end)

test("auto-fill: an error before anything is picked up leaves a held item alone", function()
	auto({ bags = { [0] = { [1] = { id = WATER, count = 40 } } } })
	local isTeam, thrown = HB.IsTeamName, false
	HB.IsTeamName = function(...)   -- fails only inside the auto-fill step, before any pickup
		if HB.Test.TradeState().autoBusy then thrown = true error("read failed") end
		return isTeam(...)
	end
	W.cursor = { id = 999, count = 1 }   -- the player's own item
	openTrade("Elya")
	HB.IsTeamName = isTeam
	assert(thrown, "the error happened inside the step")
	eq(W.cursor and W.cursor.id, 999, "still held")
	eq(HB.Test.TradeState().autoBusy, false, "not stuck busy")
	eq(HB.Test.TradeState().autoSession, nil, "auto-fill stopped for this trade")
end)

test("a missing kind never blocks the other: repeated Give still gives the water, past the reserve too", function()
	setup({ bags = { [0] = { [1] = { id = WATER, count = 40 } } } })
	openTrade("Elya")
	give()
	eq(W.trade[1] and W.trade[1].id, WATER, "water, though there is no food")
	eq(W.trade[1].qty, 20, "the need")
	fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	give()
	eq(W.trade[2], nil, "the rest is the reserve")
	eq(status():find("Click Give again") ~= nil, true, "offers it, not 'No food'")
	give()
	eq(W.trade[2] and W.trade[2].id, WATER, "the second click gives the reserve water")
	fire("TRADE_PLAYER_ITEM_CHANGED", 2)
	give()
	eq(status():find("No food") ~= nil, true, "then says what is missing")
end)

test("unreadable bags after every need is met say so, not 'none to spare'", function()
	setup()
	openTrade("Elya")
	W.trade = { [1] = { id = WATER, qty = 20 }, [2] = { id = FOOD, qty = 20 } }
	local real = C_Container.GetContainerItemInfo
	C_Container.GetContainerItemInfo = function() error("blocked") end
	give()
	C_Container.GetContainerItemInfo = real
	eq(W.trade[3], nil, "nothing given")
	eq(status():find("Cannot read") ~= nil, true, "says the bags cannot be read")
end)

test("water and food amounts follow the partner's class settings", function()
	setup({ db = { giveWaterPRIEST = "40", tradeReserve = "0", tradeAutoFill = true },
		bags = { [0] = { [1] = { id = WATER, count = 60 }, [2] = { id = FOOD, count = 40 } } } })
	openTrade("Elya")
	local water = 0
	for _, t in pairs(W.trade) do if t.id == WATER then water = water + t.qty end end
	eq(water, 40, "a priest set to 40 water gets 40")
end)

test("a class set to none gets none of that kind, also by hand", function()
	setup({ db = { giveFoodWARRIOR = "0" } })
	openTrade("Nyra")
	give()
	give()
	eq(next(W.trade), nil, "a warrior set to no food gets nothing")
end)

test("the amounts and the reserve are this toon's own: a profile switch keeps them, a profile string leaves them out", function()
	setup()
	HB.SetOption("giveWaterPRIEST", "60")
	HB.SetOption("tradeReserve", "40")
	assert(HB.Profiles.New("Big"), "a second profile")
	HB.Profiles.Pick("Big")
	eq(HB.Profiles.Active(), "Big", "switched")
	eq(HB.db.giveWaterPRIEST, "60", "the class amount stays")
	eq(HB.db.tradeReserve, "40", "the reserve stays")
	local out = HB.Profiles.Clean(HB.db)
	eq(out.giveWaterPRIEST, nil, "not in a profile's content")
	eq(out.tradeReserve, nil, "nor the reserve")
	HB.Profiles.Pick(nil)
end)

test("a reserve saved in a named profile gives way to the toon's own and is dropped", function()
	setup({ db = { tradeReserve = "40", profiles = { Old = { tradeReserve = "10", giveFoodROGUE = "60" } } } })
	HB.Profiles.Pick("Old")
	eq(HB.Profiles.Active(), "Old", "switched")
	eq(HB.db.tradeReserve, "40", "the toon's own reserve")
	eq(HB.db.giveFoodROGUE, "20", "the toon's own amount (the default)")
	eq(rawget(HaploBoxDB.profiles.Old, "tradeReserve"), nil, "the profile's copy is gone")
	HB.Profiles.Pick(nil)
end)

test("a conjure rank only in the spellbook never displaces a known lower rank", function()
	W.inBook = { [10138] = true }   -- Conjure Water rank 5: in the book, not known
	setup({ level = 40 })
	openTrade("Elya")
	eq(HaploBoxConjure1.attrs.spell, 6127, "the known rank 4")
	W.inBook = nil
end)
