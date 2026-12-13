-- Own windows: the merchant as HaploBox's window, in place of the game's MerchantFrame
-- (Blizzard_UIPanels_Game's MerchantFrame.lua, which Camelot loads). The wares a page at a
-- time with the last item sold, the buyback page, and buying with the game's rules and
-- questions, repair, Sell all junk, the item filter and the merchant's currencies. Opened by the
-- game's interaction (the "interaction" kind of OwnWindows); it steps aside while
-- TradeSkillMaster's vendoring window shows (TSM_API.IsUIVisible, its public API).
local HB = HaploBox

local W, H = 420, 500
local SLOT_W, SLOT_H, GAP = 192, 44, 6
local TOP = -84
local ASK = "HaploBoxMerchantBuy"
local JUNK = "HaploBoxMerchantJunk"
local FOOT = -366   -- the currencies' row, under the page arrows

local win, header, money, pageText, prev, nxt, last, filter
local repairAll, repairItem, repairGuild, junk
local tabs, slots, tokens = {}, {}, {}
local state = { tab = 1, page = 1, hover = nil }
local session = 0   -- one number per opening: a question or a picker from an older one buys nothing
local picker        -- the stack picker's buy: { owner, listing }
local queued = false
local paint, paintButtons, paintCurrencies

local function shown() return win ~= nil and win:IsShown() end

-- what buying one entry costs, as the game shows it now (C_MerchantFrame.GetItemInfo and the
-- cost items); key holds every term, so a changed price, cost, stack or kind no longer matches
-- blizzard: own-merchant
local function listing(index)
	local info = C_MerchantFrame.GetItemInfo(index)
	if not info then return nil end
	local l = { session = session, index = index, link = GetMerchantItemLink(index), id = GetMerchantItemID(index),
		currency = info.currencyID, name = info.name, price = info.price or 0, stack = info.stackCount or 1,
		available = info.numAvailable or -1, purchasable = info.isPurchasable, extended = info.hasExtendedCost == true,
		refundable = C_MerchantFrame.IsMerchantItemRefundable(index) == true, costs = {} }
	-- a ware with neither link nor ID is not known well enough to buy on a remembered quote
	l.known = l.link ~= nil or l.id ~= nil or l.currency ~= nil
	l.costCount = GetMerchantItemCostInfo(index) or 0
	local parts = { index, l.link or "", tostring(l.id), tostring(l.currency), l.price, l.stack, tostring(l.extended),
		tostring(l.refundable), l.costCount }
	if l.costCount > 0 then
		for i = 1, MAX_ITEM_COST do
			local texture, value, link, currency = GetMerchantItemCostItem(index, i)
			if texture then
				l.costs[#l.costs + 1] = { texture = texture, value = value or 0, link = link, currency = currency }
				parts[#parts + 1] = (link or currency or "") .. "=" .. tostring(value)
			end
		end
	end
	l.key = table.concat(parts, "|")
	return l
end

-- how many of a cost the player has: an item in the bags, or a currency (nil when unknown)
-- blizzard: own-merchant
local function owned(c)
	if c.currency then
		local info = c.link and C_CurrencyInfo.GetCurrencyInfoFromLink(c.link)
		return info and info.quantity
	end
	if c.link then return C_Item.GetItemCount(c.link, false, false, true) end
end

-- can the player pay for that many items now (price and costs are per vendor stack)
-- blizzard: own-merchant
local function canPay(l, items)
	local stacks = items / l.stack
	if l.price * stacks > GetMoney() then return false end
	for _, c in ipairs(l.costs) do
		local have = owned(c)
		if have and have < c.value * stacks then return false end
	end
	return true
end

-- the most items the stack picker offers (MerchantItemButton_BuyMultipleStacks), with the stock
-- left when it is limited
-- blizzard: own-merchant
local function most(l)
	local n = GetMerchantItemMaxStack(l.index) or 1
	if l.price > 0 then n = math.min(n, math.floor(GetMoney() / (l.price / l.stack))) end
	for _, c in ipairs(l.costs) do
		local have = owned(c)
		if have and c.value > 0 then n = math.min(n, math.floor(have / (c.value / l.stack))) end
	end
	if l.available >= 0 then n = math.min(n, l.available * l.stack) end
	return n
end

local function product(l, items)
	local count = items or l.stack
	return "\n\n" .. (l.link or l.name or "") .. (count > 1 and (" x" .. count) or "")
end

-- blizzard: own-merchant
local function high(l, stacks)
	return { kind = "high", text = CONFIRM_HIGH_COST_ITEM:format(l.link or l.name or "") .. "\n" .. HB.FormatMoney(l.price * stacks) }
end

-- a capped currency spent (MerchantFrame_ConfirmLimitedCurrencyPurchase): asked with the
-- game's wait before Yes
-- blizzard: own-merchant
local function limited(l, link, items, total)
	local name, icon, quantity, maxQuantity, earned = C_Item.GetLimitedCurrencyItemInfo(link)
	if not name then return nil end
	local cost = "|T" .. icon .. ":16:16|t" .. total .. " " .. name
	local unused = maxQuantity - (earned - quantity)
	local text
	if unused - total <= 0 then text = LIMITED_CURRENCY_PURCHASE_FINAL:format(name, name, cost)
	else text = LIMITED_CURRENCY_PURCHASE:format(cost, unused - total, name, cost) end
	return { kind = "delayed", text = text .. product(l, items), delay = 5 }
end

-- the specs an item is for, after the question (MerchantFrame_ConfirmExtendedItemCost)
-- blizzard: own-merchant
local function specText(l)
	if not l.link then return "" end
	if C_Item.IsItemBindToAccountUntilEquip(l.link) then
		local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(l.link)
		local shield = classID == Enum.ItemClass.Armor and subclassID == Enum.ItemArmorSubclass.Shield
		if not (classID == Enum.ItemClass.Weapon or shield) then return "" end
	end
	local specs = C_Item.GetItemSpecInfo(l.link)
	if not (specs and #specs > 0) then return "" end
	local out = {}
	for i, id in ipairs(specs) do
		local _, specName, _, specIcon = GetSpecializationInfoByID(id, UnitSex("player"))
		out[i] = " |T" .. specIcon .. ":0:0:0:-1|t " .. NORMAL_FONT_COLOR_CODE .. specName .. FONT_COLOR_CODE_CLOSE
	end
	return "\n\n" .. table.concat(out, PLAYER_LIST_DELIMITER)
end

-- the question the game asks before buying items of an entry (MerchantItemButton_OnClick and
-- MerchantFrame_ConfirmExtendedItemCost), or nil when it buys at once; items nil: one stack
-- blizzard: own-merchant
local function question(l, items)
	local stacks = (items or l.stack) / l.stack
	local price = not (l.extended and l.price <= 0) and l.price or nil   -- the game's button.price
	local nonrefundable = not l.refundable
	if not (l.extended or nonrefundable) or (l.costCount == 0 and not nonrefundable) then
		if price and price >= MERCHANT_HIGH_PRICE_COST then return high(l, stacks) end
		return nil
	end
	local list, currency, best = {}, false, 0
	for i, c in ipairs(l.costs) do
		local n = c.value * stacks
		if c.currency then
			currency = true
			list[#list + 1] = "|T" .. c.texture .. ":0:0:0:-1|t " .. CURRENCY_QUANTITY_TEMPLATE:format(n, c.currency)
		elseif c.link then
			local _, link, quality = C_Item.GetItemInfo(c.link)
			if i == 1 and l.costCount == 1 then
				local q = limited(l, link or c.link, items, n)
				if q then return q end
			end
			best = math.max(quality or 0, best)
			list[#list + 1] = ITEM_QUANTITY_TEMPLATE:format(n, link or c.link)
		end
	end
	local costs = #list > 0 and table.concat(list, LIST_DELIMITER) or nil
	if nonrefundable and price then
		if costs then
			costs = costs .. LIST_DELIMITER .. HB.FormatMoney(price * stacks)
		elseif price < MERCHANT_HIGH_PRICE_COST then
			return nil
		else
			costs = HB.FormatMoney(price * stacks)
		end
	end
	if (not currency and best <= Enum.ItemQuality.Uncommon and not nonrefundable) or (not costs and not price) then return nil end
	local text = (nonrefundable and CONFIRM_PURCHASE_NONREFUNDABLE_ITEM or CONFIRM_PURCHASE_TOKEN_ITEM):format(costs, specText(l))
	return { kind = nonrefundable and "nonrefundable" or "token", text = text .. product(l, items) }
end

-- can that many items (one vendor stack when nil) be bought now on this listing, read just now:
-- the same visit, a known ware the vendor sells, in stock for all of them, and paid for
local function buyable(l, items)
	items = items or l.stack
	if not (l.session == session and shown() and l.known and l.purchasable) then return false end
	if l.available == 0 or (items ~= l.stack and items > most(l)) then return false end
	return canPay(l, items)
end

-- every buy passes here, after buyable on a fresh listing
-- blizzard: own-merchant
local function buyNow(l, items)
	if items then BuyMerchantItem(l.index, items) else BuyMerchantItem(l.index) end
end

-- the entry read again: still sold on the terms asked about, and buyable now
local function still(l, items, kind)
	local now = listing(l.index)
	if not (now and now.key == l.key and buyable(now, items)) then return nil end
	local q = question(now, items)
	if (q and q.kind) ~= kind then return nil end
	return now
end

-- blizzard: own-merchant
local function buy(l, items)
	if not buyable(l, items) then return end
	local q = question(l, items)
	if not q then buyNow(l, items) return end
	HB.UI.Ask({ id = ASK, text = q.text, delay = q.delay, acceptText = YES, declineText = NO,
		data = { listing = l, items = items, kind = q.kind },
		accept = function(d)
			local now = still(d.listing, d.items, d.kind)
			if now then buyNow(now, d.items) end
		end })
end

-- the game's rule: the picker closes when the page under it changes (MerchantFrame_CloseStackSplitFrame)
-- blizzard: own-merchant
local function closePicker()
	picker = nil
	if not StackSplitFrame:IsShown() then return end
	for _, s in ipairs(slots) do
		if StackSplitFrame.owner == s.item then StackSplitCancelButton_OnClick() return end
	end
end

-- Shift-click: as many as the picker says, the vendor's stack its step
-- blizzard: own-merchant
local function pickStacks(s, l)
	if (GetMerchantItemMaxStack(l.index) or 1) <= 1 then return end
	picker = { owner = s.item, listing = l }
	StackSplitFrame:OpenStackSplitFrame(most(l), s.item, "BOTTOMLEFT", "TOPLEFT", l.stack)
end

local function splitStack(item, split)
	local p = picker
	picker = nil
	if not (p and p.owner == item and split > 0) or p.listing.session ~= session then return end
	local now = listing(p.listing.index)
	if not (now and now.key == p.listing.key and split <= most(now)) then return end
	buy(now, split)
end

-- a slot showing an item sold: the buyback page's, or the last one under the wares
local function sold(s) return s.buyback or state.tab == 2 end

-- an item sold as the game lists it now: its place, link, name, price and count
-- blizzard: own-merchant
local function soldKey(index)
	local name, _, price, quantity = GetBuybackItemInfo(index)
	if not name then return nil end
	return table.concat({ index, GetBuybackItemLink(index) or "", name, price or 0, quantity or 0 }, "|")
end

-- blizzard: own-merchant
local function click(s, button)
	if not s.index then return end
	local back, l, now = sold(s), nil
	if back then now = soldKey(s.index) else
		l = listing(s.index)
		now = l and l.key
	end
	-- the slot shows another item or other terms than the game's now (a repaint is waiting):
	-- it shows them first, and the next click acts
	if now == nil or now ~= s.key then paint() return end
	if IsModifiedClick() then
		if back then HandleModifiedItemClick(GetBuybackItemLink(s.index)) return end
		if HandleModifiedItemClick(l.link) then return end
		if IsModifiedClick("SPLITSTACK") then pickStacks(s, l) end
		return
	end
	if back then BuybackItem(s.index) return end
	if CursorHasItem() then return end
	-- a left click picks it up to drop into a bag, but only when that buys without a question:
	-- the bag asks from the game's own window, which is not the one open
	if button == "LeftButton" and not question(l) then
		if buyable(l) then PickupMerchantItem(s.index) end
		return
	end
	buy(l)
end

-- blizzard: own-merchant
local function enter(s)
	if not s.index then return end
	GameTooltip:SetOwner(s.item, "ANCHOR_RIGHT")
	if sold(s) then
		GameTooltip:SetBuybackItem(s.index)
		if IsModifiedClick("DRESSUP") then ShowInspectCursor() else ShowBuybackSellCursor(s.index) end
	else
		GameTooltip:SetMerchantItem(s.index)
		GameTooltip_ShowCompareItem(GameTooltip)
		state.hover = s.index
	end
end

local function leave()
	state.hover = nil
	GameTooltip:Hide()
	ResetCursor()
end

-- the cursor over a ware: inspect, or buy (red when it cannot be paid for), as the game's OnUpdate
-- blizzard: own-merchant
local function cursor()
	if not state.hover then return end
	if IsModifiedClick("DRESSUP") then ShowInspectCursor()
	elseif CanAffordMerchantItem(state.hover) == false then SetCursor("BUY_ERROR_CURSOR")
	else SetCursor("BUY_CURSOR") end
end

-- the stock count, as SetItemButtonStock paints it; the game's reads the button's global
-- name, which ours has not
-- blizzard: own-merchant
local function stock(button, n)
	button.numInStock = n or ""
	if n and n > 0 then
		button.Stock:SetFormattedText(MERCHANT_STOCK, n)
		button.Stock:Show()
	else
		button.Stock:Hide()
	end
end

local function makeSlot(parent)
	local s = CreateFrame("Frame", nil, parent)
	s:SetSize(SLOT_W, SLOT_H)
	s.bg = s:CreateTexture(nil, "BACKGROUND")
	s.bg:SetAllPoints()
	s.bg:SetColorTexture(1, 1, 1, 0.06)
	s.item = CreateFrame("ItemButton", nil, s)
	s.item:SetSize(37, 37)
	s.item:SetPoint("LEFT", 3, 0)
	s.item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	s.item:RegisterForDrag("LeftButton")
	s.item.SplitStack = splitStack
	s.item:SetScript("OnClick", function(_, button) click(s, button) end)
	s.item:SetScript("OnDragStart", function() click(s, "LeftButton") end)
	s.item:SetScript("OnEnter", function() enter(s) end)
	s.item:SetScript("OnLeave", leave)
	s.quest = s.item:CreateTexture(nil, "OVERLAY")
	s.quest:SetAllPoints()
	s.name = HB.Style.Text(s, 12)
	s.name:SetPoint("TOPLEFT", s.item, "TOPRIGHT", 6, -1)
	s.name:SetPoint("RIGHT", -4, 0)
	s.name:SetJustifyH("LEFT")
	s.name:SetWordWrap(false)
	s.price = HB.Style.Text(s, 11)
	s.price:SetPoint("BOTTOMLEFT", s.item, "BOTTOMRIGHT", 6, 1)
	return s
end

-- the slot's art and tint (MerchantFrameItem_UpdateQuality and the game's vertex colours)
-- blizzard: own-merchant
local function quality(s, link, bound)
	local q = link and select(3, C_Item.GetItemInfo(link)) or nil
	if q then
		local r, g, b = C_Item.GetItemQualityColor(q)   -- its fourth return is the colour's hex string
		s.name:SetTextColor(r, g, b)
	else s.name:SetTextColor(NORMAL_FONT_COLOR:GetRGB()) end
	SetItemButtonQuality(s.item, q, link, false, bound)
end

-- blizzard: own-merchant
local function tint(s, r, g, b, slot)
	SetItemButtonTextureVertexColor(s.item, r, g, b)
	SetItemButtonNormalTextureVertexColor(s.item, r, g, b)
	s.bg:SetVertexColor(slot, slot, slot)
end

local function empty(s)
	s.index, s.key = nil, nil
	s.item:Hide()
	s.name:SetText("")
	s.price:SetText("")
	s.bg:SetVertexColor(0.4, 0.4, 0.4)
end

-- the price: money, the cost items, or both; grey when it cannot be paid for
-- blizzard: own-merchant
local function priceText(index, info, canAfford)
	local parts = {}
	if not (info.hasExtendedCost and info.price <= 0) then parts[1] = HB.FormatMoney(info.price) end
	if info.hasExtendedCost then
		for i = 1, MAX_ITEM_COST do
			local texture, value = GetMerchantItemCostItem(index, i)
			if texture then parts[#parts + 1] = value .. " |T" .. texture .. ":14:14|t" end
		end
	end
	return table.concat(parts, "  "), canAfford == false
end

-- one ware (MerchantFrame_UpdateMerchantInfo)
-- blizzard: own-merchant
local function fillWare(s, index)
	local info = index <= GetMerchantNumItems() and C_MerchantFrame.GetItemInfo(index)
	if not info then empty(s) return end
	if info.currencyID then
		info.name, info.texture, info.numAvailable = CurrencyContainerUtil.GetCurrencyContainerInfo(info.currencyID,
			info.numAvailable, info.name, info.texture, nil)
	end
	s.index = index
	s.key = listing(index).key
	s.name:SetText(info.name)
	SetItemButtonCount(s.item, info.stackCount)
	stock(s.item, info.numAvailable)
	SetItemButtonTexture(s.item, info.texture)
	local text, grey = priceText(index, info, CanAffordMerchantItem(index))
	s.price:SetText(text)
	if grey then s.price:SetTextColor(0.5, 0.5, 0.5) else s.price:SetTextColor(1, 1, 1) end
	if info.isQuestStartItem then s.quest:SetTexture(TEXTURE_ITEM_QUEST_BANG) s.quest:Show() else s.quest:Hide() end
	quality(s, GetMerchantItemLink(index))
	local id = GetMerchantItemID(index)
	local heirloom = id and C_Heirloom.IsItemHeirloom(id)
	local known = heirloom and C_Heirloom.PlayerHasHeirloom(id)
	SetItemButtonDesaturated(s.item, known)
	local red = not info.isPurchasable or (not info.isUsable and not heirloom)
	if info.numAvailable == 0 or known then
		if red then tint(s, 0.5, 0, 0, 0.5) else tint(s, 0.5, 0.5, 0.5, 0.5) end
	elseif red then
		tint(s, 0.9, 0, 0, 1)
	else
		tint(s, 1, 1, 1, 1)
	end
	s.item:Show()
end

-- one item sold to this merchant (MerchantFrame_UpdateBuybackInfo)
-- blizzard: own-merchant
local function fillBuyback(s, index)
	local name, texture, price, quantity, available, usable, bound = GetBuybackItemInfo(index)
	if not name then empty(s) return end
	s.index, s.key = index, soldKey(index)
	s.name:SetText(name)
	SetItemButtonCount(s.item, quantity)
	stock(s.item, available)
	SetItemButtonTexture(s.item, texture)
	s.price:SetText(HB.FormatMoney(price))
	s.price:SetTextColor(1, 1, 1)
	s.quest:Hide()
	quality(s, GetBuybackItemLink(index), bound)
	SetItemButtonDesaturated(s.item, false)
	if usable then tint(s, 1, 1, 1, 1) else tint(s, 0.9, 0, 0, 1) end
	s.item:Show()
end

local function pages() return math.max(1, math.ceil(GetMerchantNumItems() / MERCHANT_ITEMS_PER_PAGE)) end

local function place()
	local rows = state.tab == 1 and MERCHANT_ITEMS_PER_PAGE / 2 or BUYBACK_ITEMS_PER_PAGE / 2
	for i, s in ipairs(slots) do
		s:ClearAllPoints()
		local row, col = math.floor((i - 1) / 2), (i - 1) % 2
		s:SetPoint("TOPLEFT", win, "TOPLEFT", 14 + col * (SLOT_W + GAP), TOP - row * (SLOT_H + GAP))
		s:SetShown(row < rows)
	end
end

-- blizzard: own-merchant
paint = function()
	if not win then return end
	money:SetText(HB.FormatMoney(GetMoney()))
	for n, t in ipairs(tabs) do t:SetAlpha(n == state.tab and 1 or 0.6) end
	place()
	local merchant = state.tab == 1
	if merchant then
		header:SetText(UnitName("npc") or "")
		state.page = math.min(state.page, pages())
		for i = 1, MERCHANT_ITEMS_PER_PAGE do fillWare(slots[i], (state.page - 1) * MERCHANT_ITEMS_PER_PAGE + i) end
		local many = GetMerchantNumItems() > MERCHANT_ITEMS_PER_PAGE
		pageText:SetFormattedText(MERCHANT_PAGE_NUMBER, state.page, pages())
		prev:SetEnabled(state.page > 1)
		nxt:SetEnabled(state.page < pages())
		for _, f in ipairs({ pageText, prev, nxt }) do f:SetShown(many) end
		fillBuyback(last, GetNumBuybackItems())
	else
		header:SetText(MERCHANT_BUYBACK)
		for i = 1, BUYBACK_ITEMS_PER_PAGE do fillBuyback(slots[i], i) end
		for _, f in ipairs({ pageText, prev, nxt }) do f:Hide() end
	end
	last:SetShown(merchant)
	filter:SetShown(merchant)
	paintButtons(merchant)
	paintCurrencies()
	-- a picker on a slot whose ware changed closes
	if picker then
		for _, s in ipairs(slots) do
			if picker and s.item == picker.owner then
				local now = s.index and state.tab == 1 and listing(s.index)
				if not (now and now.key == picker.listing.key) then closePicker() end
			end
		end
	end
end

local function queuePaint()
	if queued or not shown() then return end
	queued = true
	C_Timer.After(0, function()
		queued = false
		if shown() then paint() end
	end)
end

-- a page or tab change: what was asked about or picked on the old one goes
local function turn()
	closePicker()
	HB.UI.HideAsk(ASK)
	paint()
end

local function page(delta)
	if state.tab ~= 1 then return end
	local to = state.page + delta
	if to < 1 or to > pages() then return end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	state.page = to
	turn()
end

-- a square button with one of the game's spell-icon atlases and a tooltip
local function iconButton(parent, atlas, tip, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(30, 30)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetAtlas(atlas)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		tip(self)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", onClick)
	return b
end

local function enable(b, on)
	b:SetEnabled(on)
	b.icon:SetDesaturated(not on)
end

-- the repair cost's tooltip lines (MerchantRepairAllButton and MerchantGuildBankRepairButton's OnEnter)
-- blizzard: own-merchant
local function repairTip(guild)
	local cost, can = GetRepairAllCost()
	if not (can and cost > 0) then return end
	GameTooltip:SetText(REPAIR_ALL_ITEMS)
	GameTooltip:AddLine(HB.FormatMoney(cost), 1, 1, 1)
	local own = cost
	if guild then
		local amount, bank = GetGuildBankWithdrawMoney(), GetGuildBankMoney()
		amount = amount == -1 and bank or math.min(amount, bank)
		GameTooltip:AddLine(GUILDBANK_REPAIR, nil, nil, nil, true)
		GameTooltip:AddLine(HB.FormatMoney(amount), 1, 1, 1)
		if cost <= amount then return end
		own = cost - amount
		if GetMoney() >= own then
			GameTooltip:AddLine(GUILDBANK_REPAIR_PERSONAL, nil, nil, nil, true)
			GameTooltip:AddLine(HB.FormatMoney(own), 1, 1, 1)
			return
		end
	end
	if own > GetMoney() then GameTooltip:AddLine(GUILDBANK_REPAIR_INSUFFICIENT_FUNDS, RED_FONT_COLOR:GetRGB()) end
end

-- repair, guild repair and Sell all junk as the game shows them on the wares page, hidden on the
-- buyback page (MerchantFrame_UpdateRepairButtons, UpdateCanRepairAll, UpdateGuildBankRepair, the
-- junk button's state; UpdateBuybackInfo hides them)
-- blizzard: own-merchant
paintButtons = function(merchant)
	local repairs = merchant and CanMerchantRepair()
	local _, can = GetRepairAllCost()
	repairAll:SetShown(repairs)
	repairItem:SetShown(repairs)
	repairGuild:SetShown(repairs and CanGuildBankRepair())
	enable(repairAll, can)
	enable(repairGuild, can)
	junk:SetShown(merchant and C_MerchantFrame.IsSellAllJunkEnabled())
	enable(junk, C_MerchantFrame.GetNumJunkItems() > 0)
end

-- the merchant's currencies with what you hold (MerchantFrame_UpdateCurrencies and UpdateCurrencyButton)
-- blizzard: own-merchant
paintCurrencies = function()
	local list = C_MerchantFrame.GetMerchantCurrencies() or {}
	for i = 1, MAX_MERCHANT_CURRENCIES do
		local t, id = tokens[i], list[i]
		local info = id and C_CurrencyInfo.GetCurrencyInfo(id)
		if info and info.name and info.name ~= "" then
			t.currencyID = id
			t.icon:SetTexture(info.iconFileID)
			t.count:SetText((info.quantity > 99999 and #list > 1) and "*" or info.quantity)
			t:Show()
		else
			t.currencyID = nil
			t:Hide()
		end
	end
end

-- the game's merchant filter: each specialization, the class, bind on equip, all (MerchantFrame_OnLoad)
-- blizzard: own-merchant
local function filterChoices()
	local values, text = {}, {}
	local sex = UnitSex("player")
	for i = 1, GetNumSpecializations() do
		local v = LE_LOOT_FILTER_SPEC1 + i - 1
		values[#values + 1] = v
		text[v] = select(2, C_SpecializationInfo.GetSpecializationInfo(i, false, false, nil, sex))
	end
	for _, v in ipairs({ LE_LOOT_FILTER_CLASS, LE_LOOT_FILTER_BOE, LE_LOOT_FILTER_ALL }) do values[#values + 1] = v end
	text[LE_LOOT_FILTER_CLASS], text[LE_LOOT_FILTER_BOE], text[LE_LOOT_FILTER_ALL] = UnitClass("player"), ITEM_BIND_ON_EQUIP, ALL
	filter.choices, filter.choiceText = values, text
	filter:SetValue(GetMerchantFilter())
end

-- blizzard: own-merchant
local function sellJunk()
	local asked = session
	HB.UI.Ask({ id = JUNK, text = SELL_ALL_JUNK_ITEMS_POPUP, acceptText = YES, declineText = NO,
		accept = function()
			if asked == session and shown() then C_MerchantFrame.SellAllJunkItems() end
		end })
end

-- blizzard: own-merchant
local function buildFooter(w)
	filter = HB.UI.Dropdown(w, 150, {}, {}, function(v)
		SetMerchantFilter(v)
		filter:SetValue(v)
		state.page = 1
		turn()
	end)
	filter:SetPoint("TOPRIGHT", -14, -54)
	for i = 1, MAX_MERCHANT_CURRENCIES do
		local t = CreateFrame("Frame", nil, w)
		t:SetSize(62, 18)
		t:SetPoint("TOPLEFT", 14 + (i - 1) * 64, FOOT)
		t.icon = t:CreateTexture(nil, "ARTWORK")
		t.icon:SetSize(16, 16)
		t.icon:SetPoint("LEFT")
		t.count = HB.Style.Text(t, 11)
		t.count:SetPoint("LEFT", t.icon, "RIGHT", 3, 0)
		t:Hide()   -- until a currency is painted on it
		t:EnableMouse(true)
		t:SetScript("OnEnter", function(self)
			if not self.currencyID then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetCurrencyByID(self.currencyID)
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tokens[i] = t
	end
	repairAll = iconButton(w, "SpellIcon-256x256-RepairAll", function() repairTip(false) end, function()
		RepairAllItems()
		PlaySound(SOUNDKIT.ITEM_REPAIR)
		GameTooltip:Hide()
	end)
	repairAll:SetPoint("BOTTOMRIGHT", -14, 20)
	repairItem = iconButton(w, "SpellIcon-256x256-Repair", function() GameTooltip:SetText(REPAIR_AN_ITEM) end, function()
		if InRepairMode() then HideRepairCursor() else ShowRepairCursor() end
	end)
	repairItem:SetPoint("RIGHT", repairAll, "LEFT", -4, 0)
	repairGuild = iconButton(w, "SpellIcon-256x256-RepairAllGuild", function() repairTip(true) end, function()
		if CanGuildBankRepair() then
			RepairAllItems(true)
			PlaySound(SOUNDKIT.ITEM_REPAIR)
		end
		GameTooltip:Hide()
	end)
	repairGuild:SetPoint("RIGHT", repairItem, "LEFT", -4, 0)
	junk = iconButton(w, "SpellIcon-256x256-SellJunk", function() GameTooltip:SetText(SELL_ALL_JUNK_ITEMS) end, function()
		GameTooltip:Hide()
		sellJunk()
	end)
	junk:SetPoint("RIGHT", repairGuild, "LEFT", -12, 0)
end

-- TradeSkillMaster's vendoring window takes the visit: ours steps aside while it shows. The
-- watcher is made on the first visit with its API there, and looks each frame of a visit.
local watcher
local function watchTSM()
	if not (TSM_API and type(TSM_API.IsUIVisible) == "function") then return end
	if not watcher then
		watcher = CreateFrame("Frame")
		watcher:SetScript("OnUpdate", function()
			HB.OwnWindows.Yield("merchant", TSM_API.IsUIVisible("VENDORING") == true)
		end)
	end
	watcher:Show()
end

local function build(w)
	win = w
	header = HB.Style.Text(w, 14, "gold")
	header:SetPoint("TOPLEFT", 14, -34)
	money = HB.Style.Text(w, 12)
	money:SetPoint("TOPRIGHT", -14, -34)
	for n, text in ipairs({ MERCHANT, BUYBACK }) do
		local t = HB.UI.Button(w, text, 100, 20)
		t:SetPoint("TOPLEFT", 14 + (n - 1) * 104, -54)
		t:SetScript("OnClick", function()
			if state.tab == n then return end
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			state.tab = n
			turn()
		end)
		tabs[n] = t
	end
	for i = 1, BUYBACK_ITEMS_PER_PAGE do slots[i] = makeSlot(w) end
	prev = HB.UI.Button(w, "<", 26, 22)
	prev:SetPoint("TOPLEFT", 14, TOP - 5 * (SLOT_H + GAP) - 4)
	prev:SetScript("OnClick", function() page(-1) end)
	nxt = HB.UI.Button(w, ">", 26, 22)
	nxt:SetPoint("TOPRIGHT", -14, TOP - 5 * (SLOT_H + GAP) - 4)
	nxt:SetScript("OnClick", function() page(1) end)
	pageText = HB.Style.Text(w, 12)
	pageText:SetPoint("TOP", 0, TOP - 5 * (SLOT_H + GAP) - 8)
	last = makeSlot(w)
	last.buyback = true
	last:SetPoint("BOTTOMLEFT", 14, 14)
	last.label = HB.Style.Text(w, 11, "gold")
	last.label:SetPoint("BOTTOMLEFT", last, "TOPLEFT", 0, 2)
	last.label:SetText(BUYBACK)
	w:EnableMouseWheel(true)
	w:SetScript("OnMouseWheel", function(_, delta) page(delta > 0 and -1 or 1) end)
	w:HookScript("OnUpdate", cursor)
	buildFooter(w)
	-- the single-item repair button stays lit while the repair cursor is out, however it was put away
	-- (MerchantFrame_OnUpdate)
	-- blizzard: own-merchant
	w:HookScript("OnUpdate", function()
		if InRepairMode() then repairItem:LockHighlight() else repairItem:UnlockHighlight() end
	end)
end

local function start(part)
	for _, e in ipairs({ "MERCHANT_UPDATE", "MERCHANT_FILTER_ITEM_UPDATE", "BAG_UPDATE", "PLAYER_MONEY",
		"CURRENCY_DISPLAY_UPDATE", "GET_ITEM_INFO_RECEIVED", "UNIT_INVENTORY_CHANGED", "UPDATE_INVENTORY_DURABILITY",
		"GUILDBANK_UPDATE_MONEY", "GUILDBANK_UPDATE_WITHDRAWMONEY" }) do
		part:RegisterEvent(e, queuePaint)
	end
	part:RegisterEvent("HEIRLOOMS_UPDATED", function(itemID, reason)
		if itemID and reason == "NEW" then queuePaint() end
	end)
end

-- blizzard: own-merchant
HB.OwnWindows.Register({
	id = "merchant", kind = "interaction", settings = { "owMerchant" }, title = "Merchant", name = "Merchant",
	posKey = "owMerchantPos", size = { W, H },
	interaction = Enum.PlayerInteractionType.Merchant, showEvent = "MERCHANT_SHOW", closeEvent = "MERCHANT_CLOSED",
	finish = function() CloseMerchant() end,
	opened = function(w)
		if w:IsShown() then return end
		session = session + 1
		state.tab, state.page = 1, 1
		ResetSetMerchantFilter()
		filterChoices()
		OpenAllBags(w, true)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		watchTSM()
	end,
	-- TradeSkillMaster's window shows: what ours had pending goes; the visit goes on
	yielded = function()
		session = session + 1
		closePicker()
		HB.UI.HideAsk(ASK)
		HB.UI.HideAsk(JUNK)
		leave()
		if InRepairMode() then HideRepairCursor() end
	end,
	ended = function()
		if watcher then watcher:Hide() end
		session = session + 1
		closePicker()
		HB.UI.HideAsk(ASK)
		HB.UI.HideAsk(JUNK)
		leave()
		if InRepairMode() then HideRepairCursor() end
		CloseAllBags(win, true)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Merchant()
	return { slots = slots, last = last, tabs = tabs, prev = prev, next = nxt, pageText = pageText, header = header,
		money = money, state = state, picker = function() return picker end, filter = filter, tokens = tokens,
		repairAll = repairAll, repairItem = repairItem, repairGuild = repairGuild, junk = junk, watcher = watcher }
end
