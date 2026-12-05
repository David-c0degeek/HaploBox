-- Item data: each toon records its own items, gold and currencies on WoW Forever.

local KEY = "Haplo"

-- W.containers[bag] = { size = n, [slot] = { id, count, link } or "fail" }
local function forever(db)
	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 }
	for i = 1, 9 do
		Enum.BagIndex["CharacterBankTab_" .. i] = 5 + i
		Enum.BagIndex["AccountBankTab_" .. i] = 14 + i
	end
	Enum.BankType = { Character = 0, Account = 2 }
	W.containers = W.containers or { [0] = { size = 16 } }
	C_Container = C_Container or {}
	C_Container.GetContainerNumSlots = function(bag) local c = W.containers[bag] return c and c.size or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot)
		local c = W.containers[bag]
		local it = c and c[slot]
		if it == "fail" then error("not loaded") end
		if not it then return nil end
		return { itemID = it[1], stackCount = it[2] or 1, hyperlink = it[3] }
	end
	login(db or {}, standardTeam("Haplo"))
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
end
local function data() return HaploBoxItems and HaploBoxItems.chars and HaploBoxItems.chars[KEY] end
-- a table as sorted text, to compare contents
local function flat(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. flat(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function same(a, b, what) eq(flat(a), flat(b), what) end
local function link(s) return "|cffffffff|H" .. s .. "|h[Thing]|h|r" end

test("bags are stored compactly by bag and slot", function()
	W.containers = { [0] = { size = 16, [1] = { 6948 }, [3] = { 2589, 20 } }, [1] = { size = 10, [2] = { 159, 5 } } }
	forever()
	local c = data()
	eq(HaploBoxItems.format, 1, "the format is recorded")
	eq(c.bags[0][1], "6948", "one item: its id")
	eq(c.bags[0][3], "2589;20", "a stack: id;count")
	eq(c.bags[1][2], "159;5", "other bags too")
	same(c.bags[2], {}, "an empty bag is known empty")
	assert(c.scanned.bags, "the scan time is kept")
end)

test("the item string is kept only when it carries more than the id", function()
	W.containers = { [0] = { size = 4,
		[1] = { 1234, 1, link("item:1234:0:0:0:0:0:0:0:20:0:0:0:0:0") },
		[2] = { 1234, 1, link("item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0") },
		[3] = { 1234, 1, link("item:1234:0:0:0:0:0:1017:0:20:0:0:0:0:0") },
		[4] = { 1234, 1, link("item:1234:0:0:0:0:0:0:0:20:0:0:0:1:42") } } }
	forever()
	local b = data().bags[0]
	eq(b[1], "1234", "plain link: the id")
	eq(b[2], "item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0", "an enchant")
	eq(b[3], "item:1234:0:0:0:0:0:1017:0:20:0:0:0:0:0", "a random suffix")
	eq(b[4], "item:1234:0:0:0:0:0:0:0:20:0:0:0:1:42", "bonus IDs")
end)

test("the key is the character's name: WoW Forever gives no readable realm", function()
	local savedN, savedR = GetNormalizedRealmName, W.realm
	GetNormalizedRealmName = function() return nil end
	W.realm = nil
	W.containers = { [0] = { size = 1, [1] = { 6948 } } }
	forever()
	eq(HaploBoxItems.chars.Haplo.bags[0][1], "6948", "saved under the name")
	GetNormalizedRealmName, W.realm = savedN, savedR
end)

test("a bank tab with no slots yet keeps what was seen before", function()
	W.containers = { [0] = { size = 1 }, [6] = { size = 2, [1] = { 2589 } } }
	forever()
	fire("BANKFRAME_OPENED")
	fire("BANKFRAME_CLOSED")
	eq(data().bank[6][1], "2589", "read at once on opening")
	W.containers[6] = { size = 0 }
	fire("BANKFRAME_OPENED")
	advance(1)
	eq(data().bank[6][1], "2589", "a tab still loading keeps the last read")
	fire("BANKFRAME_CLOSED")
end)

test("a partly loaded bank keeps the tabs not loaded yet; a loaded empty tab clears", function()
	W.containers = { [0] = { size = 1 }, [6] = { size = 2, [1] = { 2589 } }, [7] = { size = 2, [1] = { 2770 } } }
	forever()
	fire("BANKFRAME_OPENED")
	fire("BANKFRAME_CLOSED")
	W.containers[7] = { size = 0 }
	fire("BANKFRAME_OPENED")
	fire("BANKFRAME_CLOSED")
	advance(1)
	eq(data().bank[6][1], "2589", "the loaded tab")
	eq(data().bank[7][1], "2770", "the tab still loading keeps its items")
	W.containers[7] = { size = 2 }
	fire("BANKFRAME_OPENED")
	fire("BANKFRAME_CLOSED")
	same(data().bank[7], {}, "loaded and empty: cleared")
end)

test("the keyring keeps only the slots the game gives it", function()
	W.containers = { [0] = { size = 1 }, [-1] = { size = 32, [2] = { 5396 } } }
	C_ActionBar = { ShouldShowKeyring = function() return true end }
	GetKeyRingSize = function() return 4 end
	forever()
	eq(data().bags[-1][2], "5396", "keyring read")
	eq(HB.ContainerSlots(-1), 4, "GetKeyRingSize, not the container's 32")
	GetKeyRingSize, C_ActionBar = nil, nil
end)

test("the keyring is read only when the game shows it", function()
	W.containers = { [0] = { size = 1 }, [-1] = { size = 4, [1] = { 5396 } } }
	forever()
	eq(data().bags[-1], nil, "no keyring shown")
	C_ActionBar = { ShouldShowKeyring = function() return true end }
	fire("BAG_UPDATE_DELAYED")
	advance(1)
	eq(data().bags[-1][1], "5396", "keyring read")
end)

test("a slot that cannot be read keeps the last full scan", function()
	W.containers = { [0] = { size = 2, [1] = { 6948 } } }
	forever()
	W.containers[0][1] = "fail"
	W.containers[0][2] = { 2589 }
	fire("BAG_UPDATE_DELAYED")
	advance(1)
	same(data().bags[0], { [1] = "6948" }, "error: previous data")
	W.containers[0][1] = { "secret-id" }
	W.secrets = { ["secret-id"] = true }
	fire("BAG_UPDATE_DELAYED")
	advance(1)
	same(data().bags[0], { [1] = "6948" }, "secret: previous data")
end)

test("the bank is read while open and kept after it closes", function()
	W.containers = { [0] = { size = 1 }, [6] = { size = 4, [1] = { 2770, 10 } }, [7] = { size = 4 } }
	forever()
	eq(data().bank, nil, "not seen yet")
	fire("BANKFRAME_OPENED")
	advance(1)
	eq(data().bank[6][1], "2770;10", "tab 1")
	same(data().bank[7], {}, "tab 2 empty")
	W.containers[6][1] = nil
	fire("BAG_UPDATE_DELAYED")   -- the scan waits its moment, and the bank closes first
	fire("BANKFRAME_CLOSED")
	advance(1)
	eq(data().bank[6][1], "2770;10", "kept as last seen")
end)

test("the shared account bank is read while the bank is open and the game shows it", function()
	W.containers = { [0] = { size = 1 }, [15] = { size = 4, [2] = { 2589, 20 } }, [16] = { size = 0 } }
	local viewable = false
	C_Bank = { CanViewBank = function(t) return t == Enum.BankType.Account and viewable end }
	forever()
	fire("BANKFRAME_OPENED")
	advance(1)
	eq(HaploBoxItems.account and HaploBoxItems.account.bank, nil, "not viewable: nothing")
	fire("BANKFRAME_CLOSED")
	viewable = true
	fire("BANKFRAME_OPENED")
	advance(1)
	local a = HaploBoxItems.account
	same(a.bank[15], { [2] = "2589;20" }, "account tab 1")
	same(a.bank[16], {}, "a tab not bought: empty")
	assert(a.scanned.accountBank, "scan time kept")
	eq(data().bank and data().bank[15], nil, "not in the character's own bank")
	W.containers[15][2] = nil
	fire("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED")
	fire("BANKFRAME_CLOSED")
	advance(1)
	same(HaploBoxItems.account.bank[15], { [2] = "2589;20" }, "closed before the read: kept")
	W.containers[15][2] = "fail"
	fire("BANKFRAME_OPENED")
	advance(1)
	same(HaploBoxItems.account.bank[15], { [2] = "2589;20" }, "unreadable: kept")
end)

test("combat waits: the scan runs once it ends", function()
	W.containers = { [0] = { size = 1 } }
	forever()
	W.combat = true
	W.containers[0][1] = { 6948 }
	fire("BAG_UPDATE_DELAYED")
	advance(1)
	same(data().bags[0], {}, "nothing read in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(data().bags[0][1], "6948", "read after combat")
end)

test("equipped items, money and currencies are recorded", function()
	GetInventoryItemID = function(_, slot) return slot == 16 and 2488 or nil end
	GetInventoryItemLink = function(_, slot) return slot == 16 and link("item:2488:241:0:0:0:0:0:0:20:0:0:0:0:0") or nil end
	W.money = 98765
	C_CurrencyInfo = {
		GetCurrencyListSize = function() return 3 end,
		GetCurrencyListInfo = function(i)
			return ({ { isHeader = true, isHeaderExpanded = true }, { currencyID = 81, quantity = 7 },
				{ isHeader = true, isHeaderExpanded = false } })[i]
		end,
	}
	forever()
	local c = data()
	same(c.equipped, { [16] = "item:2488:241:0:0:0:0:0:0:20:0:0:0:0:0" }, "the enchanted weapon")
	eq(c.money, 98765, "money")
	same(c.currencies.list, { [81] = 7 }, "currency by id")
	eq(c.currencies.partial, true, "a collapsed header: partial")
	C_CurrencyInfo.GetCurrencyListInfo = function(i)
		return ({ { isHeader = true, isHeaderExpanded = true }, { currencyID = 81, quantity = 9 }, { name = "?" } })[i]
	end
	fire("CURRENCY_DISPLAY_UPDATE")
	advance(1)
	same(data().currencies.list, { [81] = 7 }, "an unreadable row: the last list kept")
end)

test("a currency sent by mail is not taken for an item", function()
	forever()
	GetInboxNumItems = function() return 1, 1 end
	GetInboxItem = function(_, a)
		if a == 1 then return "Coins", 81, nil, 3, nil, nil, true end
		if a == 2 then return "Thing", 81, nil, 1, nil, nil, false end
	end
	GetInboxItemLink = function() return nil end
	fire("MAIL_SHOW")
	advance(1)
	same(data().mail.items, { "81" }, "only the item with that number")
end)

test("mail says how much of the inbox it saw", function()
	forever()
	local shown, total = 2, 5
	GetInboxNumItems = function() return shown, total end
	GetInboxItem = function(i, a) if a == 1 then return "Thing", 1000 + i, nil, i end end
	GetInboxItemLink = function() return nil end
	fire("MAIL_SHOW")
	advance(1)
	local m = data().mail
	same(m.items, { "1001", "1002;2" }, "attachments")
	eq(m.loaded, 2, "loaded")
	eq(m.total, 5, "of five: partial")
	shown, total = 0, 0
	fire("MAIL_INBOX_UPDATE")
	advance(1)
	m = data().mail
	same(m.items, {}, "complete empty inbox")
	eq(m.loaded, 0, "loaded none")
	eq(m.total, 0, "of none: complete")
end)

test("a mailbox closed before the read, or an unknown total, keeps the last mail", function()
	forever()
	local shown, total = 1, 1
	GetInboxNumItems = function() return shown, total end
	GetInboxItem = function(_, a) if a == 1 then return "Thing", 6948, nil, 1 end end
	GetInboxItemLink = function() return nil end
	fire("MAIL_SHOW")
	advance(1)
	same(data().mail.items, { "6948" }, "read while open")
	shown, total = 0, 0
	fire("MAIL_INBOX_UPDATE")
	fire("MAIL_CLOSED")
	advance(1)
	same(data().mail.items, { "6948" }, "closed: not taken as empty")
	fire("MAIL_SHOW")
	shown, total = 0, nil
	advance(1)
	same(data().mail.items, { "6948" }, "unknown total: kept")
end)

test("owned auctions still up are recorded, sold ones are not", function()
	forever()
	C_AuctionHouse = { GetOwnedAuctions = function()
		return { { itemKey = { itemID = 2589 }, quantity = 20, status = 0 }, { itemKey = { itemID = 6948 }, quantity = 1, status = 0 },
			{ itemKey = { itemID = 159 }, quantity = 5, status = 1 } }   -- sold: no longer owned
	end }
	fire("OWNED_AUCTIONS_UPDATED")
	advance(1)
	same(data().auctions, { "2589;20", "6948" }, "active auctions only")
end)

test("owned auctions wait until the game has all of them", function()
	forever()
	local full, list = true, { { itemKey = { itemID = 2589 }, quantity = 20, status = 0 } }
	C_AuctionHouse = {
		HasFullOwnedAuctionResults = function() return full end,
		GetOwnedAuctions = function() return list end,
	}
	fire("OWNED_AUCTIONS_UPDATED")
	advance(1)
	same(data().auctions, { "2589;20" }, "full answer read")
	full, list = false, {}
	fire("OWNED_AUCTIONS_UPDATED")
	advance(1)
	same(data().auctions, { "2589;20" }, "partial answer: kept")
	full = true
	fire("OWNED_AUCTIONS_UPDATED")
	advance(1)
	same(data().auctions, {}, "full empty answer: none left")
end)

test("data in another format is replaced, not read", function()
	HaploBoxItems = { format = 0, chars = { ["Old-Realm"] = { bags = {} } } }
	forever()
	eq(HaploBoxItems.format, 1, "current format")
	eq(HaploBoxItems.chars["Old-Realm"], nil, "old data gone")
	assert(data(), "this character written")
end)

test("other clients write nothing", function()
	login({}, standardTeam("Haplo"))
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	eq(HaploBoxItems, nil, "not WoW Forever")
end)

test("with the module off nothing is written", function()
	forever({ modules = { items = false } })
	eq(HaploBoxItems, nil, "off")
end)

-- a full character's saved size, as Lua text
local function size(v)
	if type(v) ~= "table" then return #tostring(v) + 2 end
	local n = 2
	for k, x in pairs(v) do n = n + size(k) + size(x) + 4 end
	return n
end
test("a full character stays small", function()
	local link1 = link("item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0")
	W.containers = {}
	for bag = 0, 5 do
		W.containers[bag] = { size = 20 }
		for s = 1, 20 do W.containers[bag][s] = { 2000 + s, 20 } end
	end
	for bag = 6, 14 do
		W.containers[bag] = { size = 98 }
		for s = 1, 98 do W.containers[bag][s] = (s % 10 == 0) and { 1234, 1, link1 } or { 3000 + s, 200 } end
	end
	W.containers[-1] = { size = 32 }
	for s = 1, 32 do W.containers[-1][s] = { 5000 + s } end
	C_ActionBar = { ShouldShowKeyring = function() return true end }
	forever()
	fire("BANKFRAME_OPENED")
	advance(1)
	local n = size(HaploBoxItems)
	assert(n < 40000, "full character in " .. n .. " bytes")
end)
