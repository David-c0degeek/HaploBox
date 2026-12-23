-- Item data: each toon records where its own items are (bags and keyring, bank tabs,
-- mail, owned auctions, equipped), its gold and currencies, and what it sees in the
-- shared account bank, in HaploBoxItems (shared by the account's characters). Data only: nothing is shown or sent here. The format
-- is written down in docs/item-data.md; a table in another format is replaced, never
-- read. WoW Forever only: other clients number their containers differently, so this
-- part writes nothing there.
local HB = HaploBox

local M = HB.NewModule("items", {
	home = "bags", title = "Item data",
	help = "Each character records its bags, bank, mail and gold, for the bag window and item search." })

local FORMAT = 1
local DELAY = 0.2   -- events in a burst make one scan

-- This character's key: its name as the game gives it, the Forever surname included
-- ("First Last", unique in the region); nil until known. No realm part: WoW Forever
-- (the only client this part writes on) gives no readable realm name. Shared: the bag
-- window reads the same keys.
function HB.CharKey() return HB.UnitIdent("player") end
local charKey = HB.CharKey

-- the saved table; one in another format starts over
local function root()
	if type(HaploBoxItems) ~= "table" or HaploBoxItems.format ~= FORMAT or type(HaploBoxItems.chars) ~= "table" then
		HaploBoxItems = { format = FORMAT, chars = {} }
	end
	return HaploBoxItems
end

-- the character's table, made when needed
local function charData()
	local key = charKey()
	if not key then return nil end
	local c = root().chars[key]
	if type(c) ~= "table" then
		c = { scanned = {} }
		HaploBoxItems.chars[key] = c
	end
	c.scanned = type(c.scanned) == "table" and c.scanned or {}
	local class = HB.MyClass()
	if class and class:match("^%u+$") then c.class = class end
	return c
end

-- The saved item data (made when needed); the team's sync keeps what it receives
-- under .team. Shared with ItemSync.lua.
HB.ItemStore = root

-- Every character known: the team's (received) and this account's own, which win.
-- key -> record in the chars shape (docs/item-data.md).
function HB.ItemCharacters()
	local out = {}
	local store = type(HaploBoxItems) == "table" and HaploBoxItems.format == FORMAT and HaploBoxItems or nil
	if not store then return out end
	for key, t in pairs(type(store.team) == "table" and store.team or {}) do
		if type(t) == "table" and type(t.data) == "table" then out[key] = t.data end
	end
	for key, c in pairs(type(store.chars) == "table" and store.chars or {}) do
		if type(c) == "table" then out[key] = c end
	end
	return out
end

-- the account bank's table: shared by the account's characters, not one character's
local function accountData()
	if not charKey() then return nil end
	local r = root()
	local a = type(r.account) == "table" and r.account or {}
	a.scanned = type(a.scanned) == "table" and a.scanned or {}
	r.account = a
	return a
end

-- An item as stored: "id" or "id;count"; the item string instead of the id when it
-- carries more than the id (an enchant, gems, a random suffix or bonus IDs).
-- nil: unreadable.
local function entry(id, count, link)
	id, count = tonumber(id), tonumber(count) or 1
	if not id or id <= 0 or id ~= math.floor(id) or count < 1 or count ~= math.floor(count) then return nil end
	local value = tostring(id)
	local s = type(link) == "string" and (link:match("|H(item:[^|]+)|h") or link:match("^(item:[%-%d:]+)$"))
	if s then
		local f = {}
		for part in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = part end
		local more = false
		for i = 3, 8 do if f[i] and f[i] ~= "" and f[i] ~= "0" then more = true end end
		local bonuses = tonumber(f[14])
		if bonuses and bonuses > 0 then more = true end
		if more and tonumber(f[2]) == id then value = s end
	end
	if count > 1 then value = value .. ";" .. count end
	return value
end

-- An entry read back (saved, received from the team or shown): id, count, item
-- string. nil unless it is "id", "id;count", "item:..." or "item:...;count" with an id
-- the item functions take (1..2147483647) and a count of 1..1000000.
local MAX_ID, MAX_COUNT = 2147483647, 1000000
local function wholeIn(s, lo, hi)
	local n = tonumber(s)
	if n and n >= lo and n <= hi and n == math.floor(n) then return n end
	return nil
end
function HB.ParseItemEntry(e)
	if type(e) ~= "string" or #e > 200 then return nil end
	local item, count = e:match("^([^;]+);(%d+)$")
	item = item or e
	local s = item:match("^item:[%-%d:]+$") and item or nil
	local id = wholeIn(s and s:match("^item:(%d+)") or item:match("^%d+$"), 1, MAX_ID)
	local n = (count == nil) and 1 or wholeIn(count, 1, MAX_COUNT)
	if not id or not n then return nil end
	return id, n, s or ("item:" .. id)
end

-- ---------------------------------------------------------------- containers
local function CC() return C_Container or {} end

-- A container's usable slots, nil when unreadable. Shared with the bag window. The
-- keyring's are GetKeyRingSize(), as in the game's own bag frame: the container reports
-- more, and the game's slot button shows the rest as locked.
function HB.ContainerSlots(bag)
	local B = Enum and Enum.BagIndex
	local ok, n
	if B and bag == B.Keyring and GetKeyRingSize then
		ok, n = pcall(GetKeyRingSize)
	else
		ok, n = HB.PCall(CC().GetContainerNumSlots, bag)
	end
	return ok and HB.Finite(n, 0, 1000) or nil
end

HB.QUEST_CLASS = 12   -- the item class of quest items

-- Whether a bag slot's item is left alone by anything that sells or deletes it: a quest
-- item, an item that starts a quest, or one in an equipment set. True also when the game
-- does not say. An item of the quest class is the caller's to ask (HB.QUEST_CLASS): that
-- is the item's data, not the slot's.
-- blizzard: slot-protected
function HB.SlotProtected(bag, slot)
	local okQ, quest = HB.PCall(CC().GetContainerItemQuestInfo, bag, slot)
	if not okQ or HB.Readable(quest, "table") == nil then return true end
	if HB.Readable(quest.isQuestItem, "boolean") ~= false then return true end
	local id = quest.questID
	if HB.secret(id) or (id ~= nil and id ~= 0) then return true end
	local okS, inSet = HB.PCall(CC().GetContainerItemEquipmentSetInfo, bag, slot)
	return not okS or HB.Readable(inSet, "boolean") ~= false
end

-- one container's entries by slot, or nil when any of it cannot be read
local function readContainer(bag)
	local n = HB.ContainerSlots(bag)
	if not n then return nil end
	local out = {}
	for slot = 1, n do
		local ok2, info = HB.PCall(CC().GetContainerItemInfo, bag, slot)
		if not ok2 then return nil end
		if info ~= nil then
			if type(info) ~= "table" or not HB.Readable(info.itemID, "number") or not HB.Readable(info.stackCount, "number")
				or (info.hyperlink ~= nil and HB.secret(info.hyperlink)) then return nil end
			local e = entry(info.itemID, info.stackCount, info.hyperlink)
			if not e then return nil end
			out[slot] = e
		end
	end
	return out
end

-- Which containers there are, shared with the bag window: IDs by their names in
-- Enum.BagIndex (only those this client has), never by number.
local function bagIDs(names)
	local out = {}
	local B = Enum and Enum.BagIndex
	if not B then return out end
	for _, name in ipairs(names) do
		if type(B[name]) == "number" then out[#out + 1] = B[name] end
	end
	return out
end
local BAG_NAMES = { "Backpack", "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag" }
local BANK_NAMES, ACCOUNT_BANK_NAMES = {}, {}
for i = 1, 9 do
	BANK_NAMES[i] = "CharacterBankTab_" .. i
	ACCOUNT_BANK_NAMES[i] = "AccountBankTab_" .. i
end

local function keyringShown()
	local A = C_ActionBar
	if not (A and A.ShouldShowKeyring) then return false end
	local ok, v = pcall(A.ShouldShowKeyring)
	return ok and v == true
end

-- the bags (the keyring last, while the game shows it), the character's bank tabs,
-- the account bank tabs
function HB.BagContainers()
	local ids = bagIDs(BAG_NAMES)
	if keyringShown() then
		local k = bagIDs({ "Keyring" })[1]
		if k then ids[#ids + 1] = k end
	end
	return ids
end
function HB.BankContainers() return bagIDs(BANK_NAMES) end
function HB.AccountBankContainers() return bagIDs(ACCOUNT_BANK_NAMES) end

-- the containers' entries, or nil when one of them cannot be read
local function readAll(ids)
	local out = {}
	for _, bag in ipairs(ids) do
		local t = readContainer(bag)
		if not t then return nil end
		out[bag] = t
	end
	return out
end

local bankOpen = false
local scans = {}

function scans.bags(c)
	local t = readAll(HB.BagContainers())
	if not t then return false end
	c.bags = t
	return true
end

-- the bank only while it is open; what was seen last stays after it closes
-- Tabs that show no slots yet (still loading) keep what was seen before; a tab with
-- slots and no items is empty. nil when no tab shows slots or one cannot be read.
local function readTabs(ids, last)
	local any = false
	for _, bag in ipairs(ids) do if (HB.ContainerSlots(bag) or 0) > 0 then any = true end end
	if not any then return nil end
	local t = readAll(ids)
	if not t then return nil end
	for _, bag in ipairs(ids) do
		if (HB.ContainerSlots(bag) or 0) == 0 and type(last) == "table" and type(last[bag]) == "table" then
			t[bag] = last[bag]
		end
	end
	return t
end
function scans.bank(c)
	if not bankOpen then return false end
	local t = readTabs(HB.BankContainers(), c.bank)
	if not t then return false end
	c.bank = t
	return true
end

-- the account bank (shared by the account's characters): while the bank is open and the
-- game lets this character see it; what was seen last stays
function HB.AccountBankShown()
	local B, T = C_Bank, Enum and Enum.BankType
	if not (B and B.CanViewBank and T and T.Account ~= nil) then return false end
	local ok, v = pcall(B.CanViewBank, T.Account)
	return ok and v == true
end
function scans.accountBank(a)
	if not bankOpen or not HB.AccountBankShown() then return false end
	local t = readTabs(HB.AccountBankContainers(), a.bank)
	if not t then return false end
	a.bank = t
	return true
end

local EQUIPPED_SLOTS = 19
function scans.equipped(c)
	local out = {}
	for slot = 1, EQUIPPED_SLOTS do
		local ok, id = HB.PCall(GetInventoryItemID, "player", slot)
		if not ok or HB.secret(id) then return false end
		if id then
			local ok2, link = HB.PCall(GetInventoryItemLink, "player", slot)
			if not ok2 or HB.secret(link) then return false end
			local e = entry(id, 1, link)
			if not e then return false end
			out[slot] = e
		end
	end
	c.equipped = out
	return true
end

function scans.money(c)
	local ok, m = HB.PCall(GetMoney)
	m = ok and HB.Readable(m, "number")
	if not m or m < 0 then return false end
	c.money = math.floor(m)
	return true
end

-- Mail: the inbox shows only part of a big one, so the scan says how much it saw
-- (loaded of total); readers never take an unseen attachment as gone. Read only while
-- the mailbox is open: a closed one is not an empty one.
local ATTACHMENTS = 16
local mailOpen = false
function scans.mail(c)
	if not mailOpen then return false end
	local ok, shown, total = HB.PCall(GetInboxNumItems)
	shown, total = ok and HB.Readable(shown, "number"), ok and HB.Readable(total, "number")
	if not (shown and total) then return false end
	local items = {}
	for i = 1, shown do
		for a = 1, (ATTACHMENTS_MAX_RECEIVE or ATTACHMENTS) do
			local ok2, _, id, _, count, _, _, isCurrency = HB.PCall(GetInboxItem, i, a)
			if not ok2 or HB.secret(id) or HB.secret(count) or HB.secret(isCurrency) then return false end
			if id and not isCurrency then   -- a currency attachment is not an item
				local ok3, link = HB.PCall(GetInboxItemLink, i, a)
				local e = entry(id, count, ok3 and not HB.secret(link) and link or nil)
				if not e then return false end
				items[#items + 1] = e
			end
		end
	end
	c.mail = { items = items, loaded = shown, total = math.max(total, shown) }
	return true
end

-- owned auctions once the game has all of them (an empty full answer included)
function scans.auctions(c)
	local AH = C_AuctionHouse
	if AH and AH.HasFullOwnedAuctionResults then
		local okFull, full = pcall(AH.HasFullOwnedAuctionResults)
		if not okFull or full ~= true then return false end
	end
	local ok, list = HB.PCall(AH and AH.GetOwnedAuctions)
	if not ok or type(list) ~= "table" then return false end
	-- only auctions still up: a sold one is no longer the character's
	local active = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Active or 0
	local items = {}
	for _, a in ipairs(list) do
		if type(a) ~= "table" or HB.Readable(a.status, "number") == nil then return false end
		if a.status == active then
			local id = type(a.itemKey) == "table" and a.itemKey.itemID
			if HB.secret(id) or HB.secret(a.quantity) then return false end
			local e = id and entry(id, a.quantity or 1, not HB.secret(a.itemLink) and a.itemLink or nil)
			if not e then return false end
			items[#items + 1] = e
		end
	end
	c.auctions = items
	return true
end

-- Currencies from the player's list; a collapsed header hides its rows, so the scan
-- then says it is partial (the list is never opened for the player).
function scans.currencies(c)
	local CI = C_CurrencyInfo
	if not (CI and CI.GetCurrencyListSize and CI.GetCurrencyListInfo) then return false end
	local n = HB.Read("number", CI.GetCurrencyListSize)
	if not n then return false end
	local list, partial = {}, false
	for i = 1, n do
		local ok2, info = pcall(CI.GetCurrencyListInfo, i)
		if not ok2 or type(info) ~= "table" or HB.secret(info.isHeader) or HB.secret(info.isHeaderExpanded) then return false end
		if info.isHeader then
			if not info.isHeaderExpanded then partial = true end
		else
			local id = info.currencyID
			if id == nil and CI.GetCurrencyListLink then
				local ok3, link = pcall(CI.GetCurrencyListLink, i)
				id = ok3 and type(link) == "string" and not HB.secret(link) and tonumber(link:match("currency:(%d+)")) or nil
			end
			local q = info.quantity
			-- a row that cannot be read: the whole list keeps its last read
			if not (HB.Readable(id, "number") and HB.Readable(q, "number")) then return false end
			list[id] = q
		end
	end
	c.currencies = { list = list, partial = partial or nil }
	return true
end

-- ---------------------------------------------------------------- who has what
-- id -> { [character key] = { bags = n, bank = n, equipped = n, mail = n, auctions = n } }
-- over every known character, and id -> n in the account bank; built when first
-- asked after a change. An entry the parser rejects counts nowhere.
local PLACES = { "bags", "bank", "equipped", "mail", "auctions" }
local index
local function stale() index = nil end
local function each(t, fn)
	if type(t) == "table" then for _, v in pairs(t) do fn(v) end end
end
local function buildIndex()
	local chars, account, classes = {}, {}, {}
	local function add(key, place, e)
		local id, n = HB.ParseItemEntry(e)
		if not id then return end
		local byKey = chars[id] or {}
		chars[id] = byKey
		local row = byKey[key] or {}
		byKey[key] = row
		row[place] = (row[place] or 0) + n
	end
	for key, c in pairs(HB.ItemCharacters()) do
		classes[key] = type(c.class) == "string" and c.class or nil
		for _, place in ipairs({ "bags", "bank" }) do
			each(c[place], function(bag) each(bag, function(e) add(key, place, e) end) end)
		end
		each(c.equipped, function(e) add(key, "equipped", e) end)
		each(type(c.mail) == "table" and c.mail.items, function(e) add(key, "mail", e) end)
		each(c.auctions, function(e) add(key, "auctions", e) end)
	end
	local store = type(HaploBoxItems) == "table" and HaploBoxItems.format == FORMAT and HaploBoxItems or nil
	each(store and type(store.account) == "table" and store.account.bank, function(bag)
		each(bag, function(e)
			local id, n = HB.ParseItemEntry(e)
			if id then account[id] = (account[id] or 0) + n end
		end)
	end)
	index = { chars = chars, account = account, classes = classes }
end

-- Who has the item and where: nil when nobody known has it, else { total, account
-- (count in the account bank), rows = { { key, class, count, places = { bags = n, ... } } } },
-- most first, then by key. The places in order: HB.ItemPlaces.
HB.ItemPlaces = PLACES
function HB.ItemOwners(id)
	if not index then buildIndex() end
	local rows, total = {}, 0
	for key, places in pairs(index.chars[id] or {}) do
		local n = 0
		for _, p in ipairs(PLACES) do n = n + (places[p] or 0) end
		rows[#rows + 1] = { key = key, class = index.classes[key], places = places, count = n }
		total = total + n
	end
	local account = index.account[id] or 0
	total = total + account
	if total == 0 then return nil end
	table.sort(rows, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.key < b.key
	end)
	return { total = total, account = account, rows = rows }
end

-- every item id some known character (or the account bank) has
function HB.KnownItemIds()
	if not index then buildIndex() end
	local seen, out = {}, {}
	for _, t in ipairs({ index.chars, index.account }) do
		for id in pairs(t) do
			if not seen[id] then seen[id] = true out[#out + 1] = id end
		end
	end
	table.sort(out)
	return out
end

-- ---------------------------------------------------------------- scheduling
local waiting = {}
local function run(kind)
	if InCombatLockdown() then
		HB.AfterCombat("items:" .. kind, function() run(kind) end)
		return
	end
	local c = (kind == "accountBank" and accountData or charData)()
	if c and scans[kind](c) then
		c.scanned[kind] = time()
		HB.Notify("ItemDataChanged", kind)
	end
end
local function schedule(kind)
	if waiting[kind] then return end
	waiting[kind] = true
	C_Timer.After(DELAY, function()
		waiting[kind] = nil
		run(kind)
	end)
end
local function on(...)
	local kinds = { ... }
	return function() for _, k in ipairs(kinds) do schedule(k) end end
end

function M:OnEnable()
	if not HB.IsForever() or not (Enum and Enum.BagIndex) then return end
	self:RegisterCallback("ItemDataChanged", stale)
	self:RegisterCallback("TeamItemsChanged", stale)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", on("bags", "equipped", "money", "currencies"))
	self:RegisterEvent("BAG_UPDATE_DELAYED", function()
		schedule("bags")
		if bankOpen then schedule("bank") schedule("accountBank") end
	end)
	-- read at once (a quick visit may close before the timer), and again a moment later
	-- for tabs that load late
	self:RegisterEvent("BANKFRAME_OPENED", function()
		bankOpen = true
		run("bank") run("accountBank")
		schedule("bank") schedule("accountBank")
	end)
	self:RegisterEvent("BANKFRAME_CLOSED", function() bankOpen = false end)
	self:RegisterEvent("PLAYERBANKSLOTS_CHANGED", on("bank"))
	self:RegisterEvent("BANK_TABS_CHANGED", on("bank", "accountBank"))
	self:RegisterEvent("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", on("accountBank"))
	self:RegisterEvent("MAIL_SHOW", function() mailOpen = true schedule("mail") end)
	self:RegisterEvent("MAIL_CLOSED", function() mailOpen = false end)
	self:RegisterEvent("MAIL_INBOX_UPDATE", on("mail"))
	self:RegisterEvent("OWNED_AUCTIONS_UPDATED", on("auctions"))
	self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", on("equipped"))
	self:RegisterEvent("PLAYER_MONEY", on("money"))
	self:RegisterEvent("CURRENCY_DISPLAY_UPDATE", on("currencies"))
end
