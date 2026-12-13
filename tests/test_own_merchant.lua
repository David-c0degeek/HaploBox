-- Own windows: the merchant as HaploBox's window, opened by the game's interaction.

-- W.mer: the merchant. items[i] = { name, texture, price, stack, available (-1: unlimited), purchasable,
-- usable, link, id, refundable (true unless false), costs = { { texture, value, link, currency } },
-- maxStack, quest, currencyID }; buyback[i] = { name, texture, price, quantity, available, usable, bound, link }.
-- W.bag[link] / W.currency[link]: what the player owns; W.limited[link]: a capped currency's info.
local function ware(n, o)
	o = o or {}
	return { name = o.name or ("Ware " .. n), texture = 100 + n, price = o.price or 100, stack = o.stack or 1,
		available = o.available or -1, purchasable = o.purchasable ~= false, usable = o.usable ~= false,
		link = o.link or ("[Ware " .. n .. "]"), id = 5000 + n, refundable = o.refundable, costs = o.costs, maxStack = o.maxStack,
		quest = o.quest, extended = o.costs ~= nil }
end

local function merchantGame(o)
	o = o or {}
	local items = o.items
	if not items then
		items = {}
		for n = 1, o.count or 3 do items[n] = ware(n) end
	end
	W.mer = { items = items, buyback = o.buyback or {} }
	W.calls, W.interactions, W.money, W.linked = {}, {}, o.money or 100000, {}
	W.bag, W.currency, W.limited, W.itemq = o.bag or {}, o.currency or {}, o.limited or {}, o.itemq or {}
	local function it(i) return W.mer.items[i] end
	local function call(s) W.calls[#W.calls + 1] = s end
	C_MerchantFrame = {
		GetItemInfo = function(i)
			local w = it(i)
			if not w then return nil end
			return { name = w.name, texture = w.texture, price = w.price, stackCount = w.stack, numAvailable = w.available,
				isPurchasable = w.purchasable, isUsable = w.usable, hasExtendedCost = w.extended, isQuestStartItem = w.quest,
				currencyID = w.currencyID }
		end,
		IsMerchantItemRefundable = function(i) return it(i).refundable ~= false end,
	}
	GetMerchantNumItems = function() return #W.mer.items end
	GetMerchantItemLink = function(i) return it(i) and it(i).link end
	GetMerchantItemID = function(i) return it(i) and it(i).id end
	GetMerchantItemMaxStack = function(i) return it(i).maxStack or 1 end
	GetMerchantItemCostInfo = function(i) return #(it(i).costs or {}) end
	GetMerchantItemCostItem = function(i, n)
		local c = (it(i).costs or {})[n]
		if c then return c.texture, c.value, c.link, c.currency end
	end
	CanAffordMerchantItem = function(i) return it(i).price <= W.money end
	BuyMerchantItem = function(i, n) call("buy " .. i .. (n and (" " .. n) or "")) end
	BuybackItem = function(i) call("buyback " .. i) end
	PickupMerchantItem = function(i) call("pickup " .. i) end
	CloseMerchant = function() call("close") end
	GetNumBuybackItems = function() return #W.mer.buyback end
	GetBuybackItemInfo = function(i)
		local b = W.mer.buyback[i]
		if b then return b.name, b.texture, b.price, b.quantity, b.available, b.usable ~= false, b.bound end
	end
	GetBuybackItemLink = function(i) return W.mer.buyback[i] and W.mer.buyback[i].link end
	GetMoney = function() return W.money end
	C_Item = C_Item or {}
	C_Item.GetItemInfo = function(link) local q = W.itemq[link] if q then return link, link, q end end
	C_Item.GetItemQualityColor = function(q) return q / 10, 1, 1, "ffffffff" end   -- r, g, b and the hex string
	MERCHANT_STOCK = "(%d)"
	C_Item.GetItemCount = function(link) return W.bag[link] or 0 end
	C_Item.GetLimitedCurrencyItemInfo = function(link)
		local l = W.limited[link]
		if l then return l.name, 7, l.quantity, l.max, l.earned end
	end
	C_Item.IsItemBindToAccountUntilEquip = function() return false end
	C_Item.GetItemSpecInfo = function() return {} end
	C_CurrencyInfo = C_CurrencyInfo or {}
	C_CurrencyInfo.GetCurrencyInfoFromLink = function(link) if W.currency[link] then return { quantity = W.currency[link] } end end
	C_Heirloom = { IsItemHeirloom = function() return false end, PlayerHasHeirloom = function() return false end }
	CurrencyContainerUtil = { GetCurrencyContainerInfo = function(_, n, name, tex) return name, tex, n end }
	function SetItemButtonTexture(b, t) b.shownTexture = t end
	function SetItemButtonCount(b, n) b.shownCount = n end
	function SetItemButtonQuality(b, q) b.shownQuality = q end
	function SetItemButtonDesaturated(b, d) b.desat = d and true or false end
	function SetItemButtonTextureVertexColor(b, r, g, bl) b.tint = { r, g, bl } end
	function SetItemButtonNormalTextureVertexColor() end
	function HandleModifiedItemClick(link)
		if not (W.modified or {}).CHATLINK then return false end
		W.linked[#W.linked + 1] = link
		return true
	end
	function CursorHasItem() return W.cursorItem == true end
	StackSplitFrame = CreateFrame("Frame", "StackSplitFrame")
	StackSplitFrame:Hide()
	function StackSplitFrame:OpenStackSplitFrame(max, owner, _, _, step)
		self.maxStack, self.owner, self.minSplit = max, owner, step
		self:Show()
	end
	function StackSplitCancelButton_OnClick() StackSplitFrame:Hide() end
	GameTooltip.SetMerchantItem = function(_, i) W.tipMerchant = i end
	GameTooltip.SetBuybackItem = function(_, i) W.tipBuyback = i end
	GameTooltip_ShowCompareItem = function() end
	ShowInspectCursor = function() W.cursorKind = "inspect" end
	ShowBuybackSellCursor = function() W.cursorKind = "sell" end
	ResetCursor = function() W.cursorKind = nil end
	SetCursor = function(k) W.cursorKind = k end
	OpenAllBags = function() call("open bags") end
	CloseAllBags = function() call("close bags") end
	RegisterPlayerInteraction = function(t, info) call("register " .. t .. " " .. info.frame) W.interactions[t] = info end
	PlaySound = function(s) W.sound = s end
	local unitName = UnitName
	UnitName = function(u) if u == "npc" then return "Vendor Vic" end return unitName(u) end
	Enum.PlayerInteractionType.Merchant = Enum.PlayerInteractionType.Merchant or 5
	Enum.ItemQuality = Enum.ItemQuality or {}
	Enum.ItemQuality.Uncommon = Enum.ItemQuality.Uncommon or 2
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
	SOUNDKIT.IG_CHARACTER_INFO_TAB = SOUNDKIT.IG_CHARACTER_INFO_TAB or 841
	MAX_ITEM_COST, MERCHANT_ITEMS_PER_PAGE, BUYBACK_ITEMS_PER_PAGE, MERCHANT_HIGH_PRICE_COST = 3, 10, 12, 1500000
	MERCHANT, BUYBACK, MERCHANT_BUYBACK, MERCHANT_PAGE_NUMBER = "Merchant", "Buyback", "Buyback", "Page %s of %s"
	CONFIRM_HIGH_COST_ITEM = "Buy %s for:"
	CONFIRM_PURCHASE_TOKEN_ITEM = "Exchange %s for this?%s"
	CONFIRM_PURCHASE_NONREFUNDABLE_ITEM = "Exchange %s (no refund)?%s"
	LIMITED_CURRENCY_PURCHASE = "Spend %s? %d %s left. %s"
	LIMITED_CURRENCY_PURCHASE_FINAL = "Last %s: %s for %s"
	ITEM_QUANTITY_TEMPLATE, CURRENCY_QUANTITY_TEMPLATE, LIST_DELIMITER = "%d %s", "%d %s", ", "
	YES, NO, TEXTURE_ITEM_QUEST_BANG = "Yes", "No", "bang"
	NORMAL_FONT_COLOR = { GetRGB = function() return 1, 0.82, 0 end }
	RED_FONT_COLOR = RED_FONT_COLOR or { GetRGB = function() return 1, 0.1, 0.1 end }
	W.repair = o.repair or { merchant = false }
	W.junk = o.junk or { enabled = true, count = 0 }
	W.filter, W.repairMode = 5, false
	W.currencies, W.curInfo = o.currencies or {}, o.curInfo or {}
	CanMerchantRepair = function() return W.repair.merchant == true end
	CanGuildBankRepair = function() return W.repair.guild == true end
	GetRepairAllCost = function() return W.repair.cost or 0, W.repair.cost ~= nil and W.repair.cost > 0 end
	GetGuildBankWithdrawMoney = function() return W.repair.withdraw or 0 end
	GetGuildBankMoney = function() return W.repair.bank or 0 end
	RepairAllItems = function(guild) call(guild and "repair guild" or "repair") end
	InRepairMode = function() return W.repairMode end
	ShowRepairCursor = function() W.repairMode = true end
	HideRepairCursor = function() W.repairMode = false end
	C_MerchantFrame.IsSellAllJunkEnabled = function() return W.junk.enabled end
	C_MerchantFrame.GetNumJunkItems = function() return W.junk.count end
	C_MerchantFrame.SellAllJunkItems = function() call("sell junk") end
	C_MerchantFrame.GetMerchantCurrencies = function() return W.currencies end   -- may return nothing
	C_CurrencyInfo.GetCurrencyInfo = function(id) return W.curInfo[id] end
	GameTooltip.SetCurrencyByID = function(_, id) W.tipCurrency = id end
	GetMerchantFilter = function() return W.filter end
	SetMerchantFilter = function(f) W.filter = f call("filter " .. f) end
	ResetSetMerchantFilter = function() W.filter = 5 call("reset filter") end
	GetNumSpecializations = function() return 2 end
	C_SpecializationInfo = C_SpecializationInfo or {}
	C_SpecializationInfo.GetSpecializationInfo = function(i) return i, i == 1 and "Arms" or "Fury" end
	UnitClass = function() return "Warrior", "WARRIOR" end
	UnitSex = function() return 2 end
	LE_LOOT_FILTER_SPEC1, LE_LOOT_FILTER_CLASS, LE_LOOT_FILTER_BOE, LE_LOOT_FILTER_ALL = 1, 5, 6, 0
	ITEM_BIND_ON_EQUIP, ALL, MAX_MERCHANT_CURRENCIES = "Binds when equipped", "All", 6
	REPAIR_ALL_ITEMS, REPAIR_AN_ITEM, GUILDBANK_REPAIR = "Repair all", "Repair an item", "Guild bank pays"
	GUILDBANK_REPAIR_PERSONAL, GUILDBANK_REPAIR_INSUFFICIENT_FUNDS = "You pay", "Not enough money"
	SELL_ALL_JUNK_ITEMS, SELL_ALL_JUNK_ITEMS_POPUP = "Sell all junk", "Sell all junk items?"
	SOUNDKIT.ITEM_REPAIR = SOUNDKIT.ITEM_REPAIR or 1203
	TSM_API = o.tsm
end

local function start(o, db)
	merchantGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owMerchant == nil then db.owMerchant = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("merchant") end
local function ui() return HB.Test.Merchant() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function open()
	W.interactions[Enum.PlayerInteractionType.Merchant].showFunc()
	W.calls = {}
end
local function slot(i) return ui().slots[i] end
-- a click, then the next frame (HaploBox's first question shows one frame after it is asked)
local function rightClick(i) slot(i).item.scripts.OnClick(slot(i).item, "RightButton") advance(0.01) end
local function leftClick(i) slot(i).item.scripts.OnClick(slot(i).item, "LeftButton") advance(0.01) end
local function textColor(fs) return (fs.color or fs.textColor)[1] end
local function names()
	local out = {}
	for _, s in ipairs(ui().slots) do if shown(s) and s.index then out[#out + 1] = s.name:GetText() end end
	return table.concat(out, ", ")
end

test("merchant: off (the default): the game's route stays", function()
	merchantGame()
	login({ modules = { ownwindows = true } })
	eq(calls(), "", "nothing registered")
	eq(ours(), nil, "ours never built")
end)

test("merchant: on at login: ours is the merchant's interaction frame, opened and closed by the game", function()
	start()
	eq(calls(), "register 5 HaploBoxOwnMerchantWindow", "the manager's entry, no other route")
	W.interactions[Enum.PlayerInteractionType.Merchant].showFunc()
	eq(shown(ours()), true, "the manager's show opens ours")
	eq(calls(), "register 5 HaploBoxOwnMerchantWindow|reset filter|open bags", "the bags open with it, as the game's window opens them")
	eq(W.sound, SOUNDKIT.IG_CHARACTER_INFO_OPEN, "with the game's sound")
	eq(ui().header:GetText(), "Vendor Vic", "the merchant's name")
	fire("MERCHANT_SHOW")
	eq(shown(ours()), true, "the event as well: still one window")
	W.calls = {}
	W.interactions[Enum.PlayerInteractionType.Merchant].hideFunc()
	eq(shown(ours()), false, "the manager's hide closes it")
	eq(calls(), "close bags", "the bags close, the session is not ended again")
	fire("MERCHANT_SHOW")
	eq(shown(ours()), true, "the event alone opens ours")
	fire("MERCHANT_CLOSED")
	eq(shown(ours()), false, "MERCHANT_CLOSED closes it")
end)

test("merchant: closing ours ends the vendor session once", function()
	start()
	open()
	ours():Hide()
	eq(calls(), "close|close bags", "CloseMerchant")
	fire("MERCHANT_CLOSED")
	W.interactions[Enum.PlayerInteractionType.Merchant].hideFunc()
	eq(calls(), "close|close bags", "a late close from the game: nothing more")
end)

test("merchant: the switch applies after a reload", function()
	merchantGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	HB.SetOption("owMerchant", true)
	eq(calls(), "", "switched on mid-session: the game's route stays")
	fire("MERCHANT_SHOW")
	eq(ours(), nil, "ours does not open")
end)

test("merchant: a ware's slot as the game shows it", function()
	local items = {
		ware(1, { stack = 5, available = 3 }),
		ware(2, { price = 999999 }),
		ware(3, { usable = false }),
		ware(4, { available = 0 }),
		ware(5, { price = 0, costs = { { texture = 9, value = 2, link = "[Badge]" } } }),
		ware(6, { quest = true }),
	}
	start({ items = items, money = 5000 })
	open()
	local s = slot(1)
	eq(s.name:GetText(), "Ware 1", "the name")
	eq(s.item.shownCount, 5, "the vendor's stack")
	eq(s.item.Stock.text, "(3)", "the stock left, on our unnamed button")
	eq(shown(s.item.Stock), true, "shown")
	eq(shown(slot(2).item.Stock), false, "no stock count for a ware without a limit")
	eq(slot(6).name:GetText(), "Ware 6", "the wares after a limited one are filled")
	W.mer.items[1].available = -1
	fire("MERCHANT_UPDATE")
	advance(0.1)
	eq(shown(slot(1).item.Stock), false, "no longer limited: the count goes")
	eq(s.item.shownTexture, 101, "the icon")
	eq(s.price:GetText(), HB.FormatMoney(100), "its price")
	eq(textColor(slot(2).price), 0.5, "too dear: grey")
	eq(slot(3).item.tint[2], 0, "not usable: red")
	eq(slot(4).item.tint[1], 0.5, "sold out: dimmed")
	eq(slot(5).price:GetText(), "2 |T9:14:14|t", "a cost item instead of money")
	eq(shown(slot(6).quest), true, "a quest-starting item has the game's mark")
	eq(shown(slot(1).quest), false, "others not")
	eq(shown(slot(7)), true, "the empty slot still shows")
	eq(slot(7).index, nil, "with nothing in it")
end)

test("merchant: pages of ten, the arrows and the wheel; few wares show no page controls", function()
	start({ count = 23 })
	open()
	eq(names():match("^Ware 1, .*Ware 10$") ~= nil, true, "the first ten")
	eq(ui().pageText:GetText(), "Page 1 of 3", "the page number")
	eq(ui().prev:IsEnabled(), false, "no page before")
	ui().next.scripts.OnClick(ui().next)
	eq(slot(1).name:GetText(), "Ware 11", "the next page")
	ours().scripts.OnMouseWheel(ours(), -1)
	eq(slot(1).name:GetText(), "Ware 21", "the wheel down turns on")
	eq(names(), "Ware 21, Ware 22, Ware 23", "the last page")
	eq(ui().next:IsEnabled(), false, "no page after")
	ours().scripts.OnMouseWheel(ours(), 1)
	eq(slot(1).name:GetText(), "Ware 11", "the wheel up turns back")
	W.mer.items = { ware(1), ware(2) }
	fire("MERCHANT_UPDATE")
	advance(0.1)
	eq(ui().state.page, 1, "fewer wares: back on a page that exists")
	eq(shown(ui().pageText), false, "one page: no page controls")
	ours():Hide()
	W.mer.items = {}
	for n = 1, 23 do W.mer.items[n] = ware(n) end
	open()
	ui().next.scripts.OnClick(ui().next)
	ours():Hide()
	open()
	eq(ui().state.page, 1, "a new visit starts on page 1")
end)

test("merchant: the buyback page and the last item sold", function()
	local buyback = {}
	for n = 1, 13 do buyback[n] = { name = "Sold " .. n, texture = n, price = n * 10, quantity = 1, available = -1, link = "[Sold " .. n .. "]" } end
	buyback[2].usable = false
	start({ buyback = buyback })
	open()
	eq(ui().last.name:GetText(), "Sold 13", "the last item sold, under the wares")
	ui().last.item.scripts.OnClick(ui().last.item, "RightButton")
	ui().last.item.scripts.OnDragStart(ui().last.item)
	eq(calls(), "buyback 13|buyback 13", "bought back, by a click or a drag (never picked up as a ware)")
	W.modified = { CHATLINK = true }
	ui().last.item.scripts.OnClick(ui().last.item, "LeftButton")
	W.modified = nil
	eq(W.linked[1], "[Sold 13]", "a modified click links the item sold")
	ui().last.item.scripts.OnEnter(ui().last.item)
	eq(W.tipBuyback, 13, "its buyback tooltip")
	W.linked, W.calls = {}, {}
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(ui().header:GetText(), "Buyback", "the buyback page")
	eq(shown(ui().last), false, "no last item there")
	eq(shown(slot(12)), true, "twelve slots")
	eq(slot(12).name:GetText(), "Sold 12", "the items sold, in the game's order")
	eq(slot(2).item.tint[2], 0, "not usable: red")
	leftClick(3)
	eq(calls(), "buyback 3", "a click buys it back")
	W.modified = { CHATLINK = true }
	leftClick(4)
	eq(W.linked[1], "[Sold 4]", "a modified click links it")
	W.modified = nil
	slot(5).item.scripts.OnEnter(slot(5).item)
	eq(W.tipBuyback, 5, "its tooltip")
	eq(W.cursorKind, "sell", "the game's buyback cursor")
end)

test("merchant: right-click buys, left-click picks up; an item on the cursor buys nothing", function()
	start()
	open()
	rightClick(1)
	leftClick(2)
	eq(calls(), "buy 1|pickup 2", "bought, picked up")
	W.calls = {}
	W.cursorItem = true
	rightClick(1)
	eq(calls(), "", "nothing while the cursor holds an item")
	W.cursorItem = nil
	W.modified = { CHATLINK = true }
	rightClick(3)
	eq(W.linked[1], "[Ware 3]", "a modified click links it")
	eq(calls(), "", "and buys nothing")
	W.modified = nil
	slot(1).item.scripts.OnEnter(slot(1).item)
	eq(W.tipMerchant, 1, "its tooltip")
	for _, fn in ipairs(ours().hooks.OnUpdate) do fn(ours(), 0.1) end
	eq(W.cursorKind, "BUY_CURSOR", "the buy cursor")
	slot(1).item.scripts.OnLeave(slot(1).item)
	eq(W.cursorKind, nil, "reset on leaving")
end)

test("merchant: a dear item asks first, and buys only on the same terms", function()
	start({ items = { ware(1, { price = 2000000 }), ware(2) }, money = 5000000 })
	open()
	leftClick(1)
	eq(calls(), "", "no pick-up of an item that asks")
	eq(W.popup.text, "Buy [Ware 1] for:\n" .. HB.FormatMoney(2000000), "the game's question")
	clickPopup(1)
	eq(calls(), "buy 1", "bought")
	W.calls = {}
	rightClick(1)
	W.mer.items[1].price = 2500000
	clickPopup(1)
	eq(calls(), "", "the price changed meanwhile: nothing bought")
	rightClick(1)
	W.money = 100
	clickPopup(1)
	eq(calls(), "", "no longer affordable: nothing bought")
end)

test("merchant: a currency or token cost asks with its costs, and a changed cost or stack buys nothing", function()
	local cost = { { texture = 9, value = 3, link = "[Mark]", currency = "Mark of Honor" } }
	start({ items = { ware(1, { price = 0, costs = cost, stack = 2 }) }, currency = { ["[Mark]"] = 30 } })
	open()
	rightClick(1)
	eq(W.popup.text, "Exchange |T9:0:0:0:-1|t 3 Mark of Honor for this?\n\n[Ware 1] x2", "the cost and the item")
	clickPopup(1)
	eq(calls(), "buy 1", "bought")
	W.calls = {}
	rightClick(1)
	W.mer.items[1].costs = { { texture = 9, value = 4, link = "[Mark]", currency = "Mark of Honor" } }
	clickPopup(1)
	eq(calls(), "", "the cost changed: nothing bought")
	W.mer.items[1].costs = cost
	rightClick(1)
	W.mer.items[1].stack = 1
	clickPopup(1)
	eq(calls(), "", "the stack changed: nothing bought")
	W.mer.items[1].stack = 2
	rightClick(1)
	W.currency["[Mark]"] = 2
	clickPopup(1)
	eq(calls(), "", "not enough of the currency: nothing bought")
end)

test("merchant: a token below uncommon buys at once; a non-refundable item asks", function()
	start({ items = { ware(1, { price = 0, costs = { { texture = 9, value = 1, link = "[Copper Token]" } } }),
		ware(2, { refundable = false, price = 0, costs = { { texture = 9, value = 1, link = "[Epic Token]" } } }) },
		itemq = { ["[Copper Token]"] = 1, ["[Epic Token]"] = 4 }, bag = { ["[Copper Token]"] = 5, ["[Epic Token]"] = 5 } })
	open()
	rightClick(1)
	eq(calls(), "buy 1", "a common token: bought at once, as the game does")
	eq(W.popup, nil, "no question")
	W.calls = {}
	rightClick(2)
	eq(W.popup.text, "Exchange 1 [Epic Token] (no refund)?\n\n[Ware 2]", "the no-refund question")
	clickPopup(1)
	eq(calls(), "buy 2", "bought")
end)

test("merchant: a capped currency asks with the game's wait before Yes", function()
	start({ items = { ware(1, { price = 0, costs = { { texture = 9, value = 10, link = "[Seal]" } } }) },
		bag = { ["[Seal]"] = 50 }, limited = { ["[Seal]"] = { name = "Seal", quantity = 50, max = 100, earned = 60 } } })
	open()
	rightClick(1)
	eq(W.popup.text, "Spend |T7:16:16|t10 Seal? 80 Seal left. |T7:16:16|t10 Seal\n\n[Ware 1]", "the game's capped-currency text")
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), false, "Yes waits")
	clickPopup(1)
	eq(calls(), "", "an early click does nothing")
	advance(5.1)
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), true, "then it can be clicked")
	clickPopup(1)
	eq(calls(), "buy 1", "bought")
end)

test("merchant: a question goes with a page turn, a tab change or the visit's end", function()
	local items = {}
	for n = 1, 12 do items[n] = ware(n, { price = 2000000 }) end
	start({ items = items, money = 99000000 })
	open()
	rightClick(1)
	ui().next.scripts.OnClick(ui().next)
	eq(W.popup, nil, "a page turn hides it")
	ui().prev.scripts.OnClick(ui().prev)
	rightClick(1)
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(W.popup, nil, "a tab change hides it")
	ui().tabs[1].scripts.OnClick(ui().tabs[1])
	rightClick(1)
	local asked = W.popup
	fire("MERCHANT_CLOSED")
	W.calls = {}
	eq(W.popup, nil, "the visit's end hides it")
	HB.Test.UIAsking = function() return asked end
	asked.q.accept(asked.data)
	eq(calls(), "", "an answer from a past visit buys nothing")
end)

test("merchant: Shift buys several: the picker counts items, the vendor's stack its step", function()
	start({ items = { ware(1, { price = 100, stack = 5, maxStack = 20 }), ware(2) }, money = 240 })
	open()
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	eq(shown(StackSplitFrame), true, "the game's picker")
	eq(StackSplitFrame.maxStack, 12, "as many items as 240 copper buy at 100 for 5")
	eq(StackSplitFrame.minSplit, 5, "in steps of the vendor's stack")
	StackSplitFrame:Hide()
	StackSplitFrame.owner.SplitStack(StackSplitFrame.owner, 10)
	eq(calls(), "buy 1 10", "ten bought")
	W.calls = {}
	StackSplitFrame.owner.SplitStack(StackSplitFrame.owner, 10)
	eq(calls(), "", "the picker's answer counts once")
	W.modified = { SPLITSTACK = true }
	slot(2).item.scripts.OnClick(slot(2).item, "LeftButton")
	W.modified = nil
	eq(shown(StackSplitFrame), false, "an item that does not stack: no picker")
end)

test("merchant: a picker closes when its slot changes, and a late answer buys nothing", function()
	local items = {}
	for n = 1, 12 do items[n] = ware(n, { maxStack = 20 }) end
	start({ items = items })
	open()
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	local owner = StackSplitFrame.owner
	ui().next.scripts.OnClick(ui().next)
	eq(shown(StackSplitFrame), false, "a page turn closes it")
	owner.SplitStack(owner, 3)
	eq(calls(), "", "its late answer buys nothing")
	ui().prev.scripts.OnClick(ui().prev)
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	W.mer.items[1] = ware(1, { maxStack = 20, price = 300 })
	fire("MERCHANT_UPDATE")
	advance(0.1)
	eq(shown(StackSplitFrame), false, "the ware under it changed: closed")
	owner.SplitStack(owner, 3)
	eq(calls(), "", "nothing bought")
end)

test("merchant: every buy checks the ware now: sold out, not for sale, unaffordable or shown on old terms buys nothing", function()
	start({ items = { ware(1, { available = 0 }), ware(2, { purchasable = false }), ware(3, { price = 900 }), ware(4) }, money = 500 })
	open()
	rightClick(1)
	rightClick(2)
	rightClick(3)
	leftClick(3)
	eq(calls(), "", "nothing bought or picked up")
	W.mer.items[4].price = 450
	rightClick(4)
	eq(calls(), "", "the slot still showed the old price: nothing bought")
	eq(slot(4).price:GetText(), HB.FormatMoney(450), "it shows the new one instead")
	rightClick(4)
	eq(calls(), "buy 4", "then it buys")
end)

test("merchant: several bought through a question check the whole count against the stock at the answer", function()
	local cost = { { texture = 9, value = 1, link = "[Mark]", currency = "Mark" } }
	start({ items = { ware(1, { price = 0, costs = cost, stack = 5, available = 2, maxStack = 20 }) }, currency = { ["[Mark]"] = 99 } })
	open()
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	eq(StackSplitFrame.maxStack, 10, "two stacks of five in stock")
	StackSplitFrame:Hide()
	StackSplitFrame.owner.SplitStack(StackSplitFrame.owner, 10)
	advance(0.01)
	eq(W.popup ~= nil, true, "the currency question")
	W.mer.items[1].available = 1
	clickPopup(1)
	eq(calls(), "", "only one stack left by the answer: nothing bought")
	W.mer.items[1].available = 2
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	StackSplitFrame:Hide()
	StackSplitFrame.owner.SplitStack(StackSplitFrame.owner, 10)
	advance(0.01)
	clickPopup(1)
	eq(calls(), "buy 1 10", "with the stock still there: bought")
end)

test("merchant: a ware is known by its link or ID; one known by name only, or replaced by another, is not bought", function()
	local cost = { { texture = 9, value = 1, link = "[Mark]", currency = "Mark" } }
	local nameOnly = ware(1, { price = 0, costs = cost })
	nameOnly.link, nameOnly.id = nil, nil
	start({ items = { nameOnly, ware(2, { price = 0, costs = cost }) }, currency = { ["[Mark]"] = 99 } })
	open()
	rightClick(1)
	eq(W.popup, nil, "no question for a ware known by name only")
	eq(calls(), "", "and nothing bought")
	rightClick(2)
	W.mer.items[2].id = 7777
	clickPopup(1)
	eq(calls(), "", "another item with the same name and link: nothing bought")
end)

test("merchant: a Shift-click on a slot showing an older ware opens no picker; it shows the ware first", function()
	start({ items = { ware(1, { maxStack = 20 }) } })
	open()
	W.mer.items[1] = ware(2, { maxStack = 20 })
	fire("MERCHANT_UPDATE")
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	eq(shown(StackSplitFrame), false, "no picker for a ware the slot did not show")
	eq(slot(1).name:GetText(), "Ware 2", "the slot shows the ware there now")
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	eq(shown(StackSplitFrame), true, "the next Shift-click opens it")
	StackSplitFrame:Hide()
	StackSplitFrame.owner.SplitStack(StackSplitFrame.owner, 2)
	eq(calls(), "buy 1 2", "and buys the ware shown")
end)

test("merchant: an item sold is bought back only as shown: a changed buyback list repaints first, on its page and the last tile", function()
	local function soldItem(name, price) return { name = name, texture = 1, price = price, quantity = 1, available = -1, link = "[" .. name .. "]" } end
	start({ buyback = { soldItem("Old", 10) } })
	open()
	W.mer.buyback[1] = soldItem("New", 50)
	ui().last.item.scripts.OnClick(ui().last.item, "RightButton")
	eq(calls(), "", "the last tile still showed Old: nothing bought back")
	eq(ui().last.name:GetText(), "New", "it shows New now")
	ui().last.item.scripts.OnClick(ui().last.item, "RightButton")
	eq(calls(), "buyback 1", "the next click buys it back")
	W.calls = {}
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	W.mer.buyback[1] = soldItem("New", 60)
	leftClick(1)
	eq(calls(), "", "a changed price on the buyback page: nothing bought back")
	leftClick(1)
	eq(calls(), "buyback 1", "then it buys back")
end)

local function tipLines(b)
	GameTooltip.lines = nil
	b.scripts.OnEnter(b)
	local out = { GameTooltip.text or "" }
	for _, l in ipairs(GameTooltip.lines or {}) do out[#out + 1] = l end
	return table.concat(out, "|")
end

test("merchant: repair buttons follow the merchant, the cost and the guild; each repairs as the game's", function()
	start({ repair = { merchant = false } })
	open()
	eq(shown(ui().repairAll), false, "a merchant that does not repair: no repair buttons")
	eq(shown(ui().repairItem), false, "nor the single-item one")
	W.repair = { merchant = true, cost = 0 }
	fire("UPDATE_INVENTORY_DURABILITY")
	advance(0.01)
	eq(shown(ui().repairAll), true, "a repairer: Repair all")
	eq(shown(ui().repairGuild), false, "no guild repair without the guild's leave")
	eq(ui().repairAll:IsEnabled(), false, "nothing to repair: disabled")
	eq(ui().repairAll.icon.desaturated, true, "and grey")
	W.repair = { merchant = true, cost = 5000, guild = true, withdraw = 2000, bank = 100000 }
	fire("UPDATE_INVENTORY_DURABILITY")
	advance(0.01)
	eq(ui().repairAll:IsEnabled(), true, "something to repair: enabled")
	eq(shown(ui().repairGuild), true, "the guild pays: its button")
	eq(tipLines(ui().repairAll), "Repair all|" .. HB.FormatMoney(5000), "the cost")
	eq(tipLines(ui().repairGuild), "Repair all|" .. HB.FormatMoney(5000) .. "|Guild bank pays|" .. HB.FormatMoney(2000)
		.. "|You pay|" .. HB.FormatMoney(3000), "the guild's part and yours")
	W.money = 1000
	eq(tipLines(ui().repairGuild):match("Not enough money") ~= nil, true, "your part too much: in red")
	eq(tipLines(ui().repairAll):match("Not enough money") ~= nil, true, "Repair all too")
	W.repair.withdraw = -1
	W.money = 100000
	eq(tipLines(ui().repairGuild), "Repair all|" .. HB.FormatMoney(5000) .. "|Guild bank pays|" .. HB.FormatMoney(100000),
		"the guild master: the bank's money, nothing for you")
	ui().repairAll.scripts.OnClick(ui().repairAll)
	ui().repairGuild.scripts.OnClick(ui().repairGuild)
	eq(calls(), "repair|repair guild", "each repairs")
	eq(W.sound, SOUNDKIT.ITEM_REPAIR, "with the game's sound")
	local function tick() for _, f in ipairs(ours().hooks.OnUpdate) do f(ours(), 0.01) end end
	ui().repairItem.scripts.OnClick(ui().repairItem)
	tick()
	eq(W.repairMode, true, "the single-item cursor")
	eq(ui().repairItem.highlightLocked, true, "the button stays lit")
	W.repairMode = false
	tick()
	eq(ui().repairItem.highlightLocked, false, "the cursor put away elsewhere: unlit")
	ui().repairItem.scripts.OnClick(ui().repairItem)
	ui().repairItem.scripts.OnClick(ui().repairItem)
	eq(W.repairMode, false, "a second click puts it away")
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(shown(ui().repairAll) or shown(ui().repairItem) or shown(ui().repairGuild), false, "none on the buyback page")
	ui().tabs[1].scripts.OnClick(ui().tabs[1])
	eq(shown(ui().repairGuild), true, "back on the wares page")
	ui().repairItem.scripts.OnClick(ui().repairItem)
	fire("MERCHANT_CLOSED")
	eq(W.repairMode, false, "closing the merchant puts the repair cursor away")
end)

test("merchant: Sell all junk shows as the game allows, asks first and sells only in the same visit", function()
	start({ junk = { enabled = false, count = 2 } })
	open()
	eq(shown(ui().junk), false, "the game's junk selling off: no button")
	W.junk.enabled = true
	W.junk.count = 0
	fire("BAG_UPDATE")
	advance(0.01)
	eq(shown(ui().junk), true, "shown")
	eq(ui().junk:IsEnabled(), false, "no junk: disabled")
	W.junk.count = 2
	fire("BAG_UPDATE")
	advance(0.01)
	eq(ui().junk:IsEnabled(), true, "junk in the bags: enabled")
	eq(tipLines(ui().junk), "Sell all junk", "its tooltip")
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(shown(ui().junk), false, "not on the buyback page")
	ui().tabs[1].scripts.OnClick(ui().tabs[1])
	ui().junk.scripts.OnClick(ui().junk)
	advance(0.01)
	eq(W.popup ~= nil and W.popup.text, "Sell all junk items?", "it asks")
	clickPopup(1)
	eq(calls(), "sell junk", "and sells")
	W.calls = {}
	local asked
	local ask = HB.UI.Ask
	HB.UI.Ask = function(q) asked = q return ask(q) end
	ui().junk.scripts.OnClick(ui().junk)
	HB.UI.Ask = ask
	advance(0.01)
	fire("MERCHANT_CLOSED")
	eq(W.popup, nil, "closing the merchant takes the question away")
	open()
	asked.accept(asked.data)
	eq(calls(), "", "an answer from the last visit sells nothing in this one")
end)

test("merchant: the filter is the game's: reset on each visit, picked from the class's choices, back to page 1", function()
	start({ count = 25 })
	open()
	eq(calls(), "", "")
	W.calls = {}
	fire("MERCHANT_CLOSED")
	W.filter = 0
	W.calls = {}
	open()
	eq(W.filter, 5, "a new visit starts on the game's default (reset)")
	local f = ui().filter
	eq(table.concat(f.choices, ","), "1,2,5,6,0", "each spec, the class, bind on equip, all")
	eq(f.choiceText[1] .. "/" .. f.choiceText[5] .. "/" .. f.choiceText[6], "Arms/Warrior/Binds when equipped", "their names")
	eq(f:GetText(), "Warrior", "shows the current one")
	ui().next.scripts.OnClick(ui().next)
	eq(ui().state.page, 2, "page 2")
	local items
	local showMenu = HB.UI.ShowMenu
	HB.UI.ShowMenu = function(_, i) items = i end
	f.scripts.OnClick(f)
	HB.UI.ShowMenu = showMenu
	for _, it in ipairs(items) do if it.text == "Fury" then it.pick(it.value) end end
	eq(W.filter, 2, "picked")
	eq(ui().state.page, 1, "back to page 1")
	eq(f:GetText(), "Fury", "and shown")
	eq(shown(f), true, "on the merchant page")
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(shown(f), false, "not on the buyback page")
end)

test("merchant: a ware's name in its quality colour", function()
	start({ items = { ware(1) }, itemq = { ["[Ware 1]"] = 4 } })
	open()
	eq(textColor(slot(1).name), 0.4, "the quality's colour")
end)

test("merchant: a currency token with no currency is hidden and shows no tooltip", function()
	start({ currencies = {} })
	local currencies = C_MerchantFrame.GetMerchantCurrencies
	C_MerchantFrame.GetMerchantCurrencies = function() error("the refresh stopped before the currencies") end
	pcall(open)
	C_MerchantFrame.GetMerchantCurrencies = currencies
	local t = ui().tokens[1]
	eq(shown(t), false, "never painted: hidden")
	W.tipCurrency = "none"
	t.scripts.OnEnter(t)
	eq(W.tipCurrency, "none", "no tooltip asked for")
end)

test("merchant: the merchant's currencies with what you hold; '*' above 99999 when there are several", function()
	start({ currencies = { 10, 20 }, curInfo = { [10] = { name = "Marks", quantity = 12, iconFileID = 7 },
		[20] = { name = "Seals", quantity = 123456, iconFileID = 8 } } })
	open()
	local t = ui().tokens
	eq(shown(t[1]) and shown(t[2]) and not shown(t[3]), true, "two currencies")
	eq(t[1].count:GetText(), 12, "the count")
	eq(t[2].count:GetText(), "*", "too many digits with two shown")
	t[1].scripts.OnEnter(t[1])
	eq(W.tipCurrency, 10, "its tooltip")
	W.currencies = { 20 }
	fire("CURRENCY_DISPLAY_UPDATE")
	advance(0.01)
	eq(t[1].count:GetText(), 123456, "one currency: the whole count")
	eq(shown(t[2]), false, "the second goes")
	W.currencies = nil
	fire("CURRENCY_DISPLAY_UPDATE")
	advance(0.01)
	eq(shown(t[1]), false, "the game returns no list: none shown")
end)

test("merchant: TradeSkillMaster's vendoring window takes the visit; ours steps aside and comes back", function()
	local tsmShown = false
	local tsm = { IsUIVisible = function(name) return name == "VENDORING" and tsmShown end }
	start({ tsm = tsm, items = { ware(1, { price = 2000000, maxStack = 5 }) }, money = 50000000, repair = { merchant = true, cost = 10 } })
	-- a frame passes: the watcher looks while it is shown
	local function frame()
		local w = ui().watcher
		if w:IsShown() then w.scripts.OnUpdate(w, 0.01) end
		advance(0.01)
	end
	open()
	eq(shown(ours()), true, "ours opens")
	rightClick(1)
	eq(W.popup ~= nil, true, "a costly ware asks")
	tsmShown = true
	frame()
	eq(shown(ours()), false, "TSM's window shows: ours steps aside")
	eq(calls(), "", "without ending the visit")
	eq(W.popup, nil, "its question went")
	tsmShown = false
	frame()
	ui().repairItem.scripts.OnClick(ui().repairItem)
	eq(W.repairMode, true, "back: the repair cursor out")
	tsmShown = true
	frame()
	eq(W.repairMode, false, "TSM shows again: the repair cursor is put away")
	tsmShown = false
	frame()
	W.modified = { SPLITSTACK = true }
	slot(1).item.scripts.OnClick(slot(1).item, "LeftButton")
	W.modified = nil
	eq(shown(StackSplitFrame), true, "back: a picker")
	tsmShown = true
	frame()
	eq(shown(StackSplitFrame), false, "TSM shows again: the picker went")
	eq(ui().picker(), nil, "and what it would buy")
	W.interactions[Enum.PlayerInteractionType.Merchant].showFunc()
	fire("MERCHANT_SHOW")
	frame()
	eq(shown(ours()), false, "a second show of the same visit does not bring ours back")
	tsmShown = false
	frame()
	eq(shown(ours()), true, "TSM's switch to the game's window: ours is back")
	tsmShown = true
	frame()
	W.calls = {}
	fire("MERCHANT_CLOSED")
	eq(calls(), "close bags", "the visit's end while TSM shows: ours ends once, without closing the merchant again")
	tsmShown = false
	frame()
	eq(shown(ours()), false, "and does not come back")
end)

test("merchant: without TradeSkillMaster nothing watches", function()
	start()
	open()
	eq(ui().watcher, nil, "no watcher made")
end)

test("merchant: Vendor's selling and repair work with ours open; ours shows the result", function()
	start({ repair = { merchant = true, cost = 900 } }, { modules = { ownwindows = true, vendor = true } })
	local bag = { ["0:1"] = { itemID = 11, quality = 0, stackCount = 1 } }
	local sold = {}
	C_Container = {
		GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
		GetContainerItemInfo = function(b, s) return bag[b .. ":" .. s] end,
		UseContainerItem = function(b, s)
			sold[#sold + 1] = b .. ":" .. s
			bag[b .. ":" .. s] = nil
		end,
	}
	Enum.BagIndex = { Backpack = 0 }
	local itemInfo = C_Item.GetItemInfo
	C_Item.GetItemInfo = function(id)
		if type(id) ~= "number" then return itemInfo(id) end
		return "item" .. id, nil, 0, 1, 1, nil, nil, 1, nil, 1, 25 * id, 15
	end
	IsShiftKeyDown = function() return false end
	W.interactions[Enum.PlayerInteractionType.Merchant].showFunc()
	fire("MERCHANT_SHOW")
	eq(shown(ours()), true, "ours is open")
	eq(calls():match("repair") ~= nil, true, "Vendor repaired")
	advance(1)
	eq(table.concat(sold, " "), "0:1", "and sold the grey item")
	W.repair.cost = 0
	fire("UPDATE_INVENTORY_DURABILITY")
	advance(0.01)
	eq(ui().repairAll:IsEnabled(), false, "repaired: ours shows it")
end)
