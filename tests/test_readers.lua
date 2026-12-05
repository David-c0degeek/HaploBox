-- Shared game readers in Core: item info, spell names, parts waiting for /reload.
-- The shared item info: the game is asked to load an item once per session, the
-- loading state is shared by every part, and the answer notifies them.

local heard
local function start()
	W.itemInfo, W.itemRequests = {}, {}
	heard = {}
	HB.NewModule("probeItems", { OnEnable = function(m)
		m:RegisterCallback("ItemInfoLoaded", function(id) heard[#heard + 1] = id end)
	end })
	login({ modules = { probeItems = true } }, standardTeam("Haplo"))
end

local function asks(id)
	local n = 0
	for _, x in ipairs(W.itemRequests or {}) do if x == id then n = n + 1 end end
	return n
end

test("two parts asking for the same item ask the game once and both see it loading", function()
	start()
	eq(HB.ItemInfo(2589), nil, "not loaded")
	eq(HB.ItemInfo("|Hitem:2589::::|h[x]|h"), nil, "a link of the same item")
	eq(asks(2589), 1, "asked once")
	eq(HB.ItemLoading(2589), true, "loading for every part")
	W.itemInfo[2589] = { "Linen Cloth", 1, 132889 }
	fire("ITEM_DATA_LOAD_RESULT", 2589, true)
	fire("ITEM_DATA_LOAD_RESULT", 2589, true)
	eq(HB.ItemLoading(2589), false, "answered")
	eq(#heard .. ":" .. tostring(heard[1]), "1:2589", "one notification")
	eq((HB.ItemInfo(2589)), "Linen Cloth", "name read")
	eq(asks(2589), 1, "never asked again")
end)

test("a missing or throwing loader leaves nothing loading, and an answer during the call settles it", function()
	start()
	C_Item.RequestLoadItemDataByID = nil
	HB.ItemInfo(3000)
	eq(HB.ItemLoading(3000), false, "no loader")
	C_Item.RequestLoadItemDataByID = function() error("refused") end
	HB.ItemInfo(3001)
	eq(HB.ItemLoading(3001), false, "the loader threw")
	C_Item.RequestLoadItemDataByID = function(id) fire("ITEM_DATA_LOAD_RESULT", id, true) end
	HB.ItemInfo(3002)
	eq(HB.ItemLoading(3002), false, "settled by the answer during the call")
	eq(#heard .. ":" .. tostring(heard[1]), "1:3002", "one notification")
	eq(#heard, 1, "the refused ones notified nothing")
end)

test("the item class comes from the instant info, nil when unreadable", function()
	start()
	C_Item.GetItemInfoInstant = function(id) if id == 1 then error("no") end return id, "", "", "", 1, 2, 7 end
	local c, s = HB.ItemClass(5)
	eq(c .. "," .. s, "2,7", "class and subclass")
	eq(HB.ItemClass(1), nil, "unreadable")
	C_Item.GetItemInfoInstant = nil
end)

test("a spell name: C_Spell first, then GetSpellInfo; secret, empty or thrown answers are unreadable", function()
	start()
	C_Spell = C_Spell or {}
	local old, oldInfo = C_Spell.GetSpellName, GetSpellInfo
	C_Spell.GetSpellName = function(id) if id == 1 then return "Flash Heal" end if id == 2 then error("no") end if id == 3 then return "" end end
	GetSpellInfo = function(id) if id == 2 or id == 3 then return "Renew" end end
	eq(HB.SpellName(1), "Flash Heal", "C_Spell")
	eq(HB.SpellName(2), "Renew", "C_Spell threw: GetSpellInfo")
	eq(HB.SpellName(3), "Renew", "empty: GetSpellInfo")
	eq(HB.SpellName(4), nil, "neither knows it")
	W.secrets = { secretId = true, ["Secret Name"] = true }
	eq(HB.SpellName("secretId"), nil, "a secret id")
	C_Spell.GetSpellName = function() return "Secret Name" end
	GetSpellInfo = nil
	eq(HB.SpellName(1), nil, "a secret name")
	W.secrets = nil
	C_Spell.GetSpellName, GetSpellInfo = old, oldInfo
end)

test("a part waits for /reload while its saved switch differs from how it was loaded, either way", function()
	start()
	eq(HB.ModulesWaitReload(), false, "as loaded")
	HB.SetModuleOn("probeItems", false)
	eq(HB.ModulesWaitReload(), true, "on to off")
	HB.SetModuleOn("probeItems", true)
	eq(HB.ModulesWaitReload(), false, "switched back before reload")
	local off
	for _, m in ipairs(HB.modules) do if not m.enabled then off = m.id break end end
	assert(off, "a part that loaded off")
	HB.SetModuleOn(off, true)
	eq(HB.ModulesWaitReload(), true, "off to on")
	HB.SetModuleOn(off, false)
	eq(HB.ModulesWaitReload(), false, "back again")
end)

test("money: coin icons with commas; compact drops the smaller coins; anything but a plain number is empty", function()
	start()
	local G, S, C = "UI-GoldIcon", "UI-SilverIcon", "UI-CopperIcon"
	local plain = function(s) return (s:gsub("|T[^|]*(UI%-%a+Icon)[^|]*|t", "%1")) end
	eq(plain(HB.FormatMoney(12345678)), "1,234" .. G .. " 56" .. S .. " 78" .. C, "full")
	eq(plain(HB.FormatMoney(12345678, true)), "1,234" .. G, "compact, 100g and up")
	eq(plain(HB.FormatMoney(123456, true)), "12" .. G .. " 34" .. S, "compact, under 100g")
	eq(plain(HB.FormatMoney(0, true)), "0" .. C, "zero")
	eq(HB.FormatMoney(nil) .. HB.FormatMoney(0 / 0) .. HB.FormatMoney(math.huge) .. HB.FormatMoney(-5), "", "unusable")
end)

test("from my group, my class and the server clock", function()
	start()
	W.secrets = { secretUnit = true }
	eq(HB.FromGroup("secretUnit"), false, "a secret source")
	W.secrets = nil
	eq(HB.FromGroup(nil), false, "no source")
	eq(HB.FromGroup("player"), true, "me")
	local uc = UnitClass
	UnitClass = function() error("no") end
	eq(HB.MyClass(), nil, "unreadable class")
	UnitClass = uc
	eq(type(HB.MyClass()), "string", "my class")
	local st = GetServerTime
	GetServerTime = nil
	eq(HB.ServerTime(), math.floor(time()), "the local clock without the server's")
	GetServerTime = st
	eq(HB.ServerTime(), GetServerTime(), "the server's clock")
end)
