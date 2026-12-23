-- Shared game readers in Core: item info, spell names, parts waiting for /reload.
-- The shared item info: the game is asked to load an item once per session, the
-- loading state is shared by every part, and the answer notifies them.

local heard
local function start()
	W.itemInfo, W.itemRequests = {}, {}
	heard = {}
	HB.NewModule("probeItems", { home = "advanced", OnEnable = function(m)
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

test("a spell name; secret, empty or thrown answers are unreadable", function()
	start()
	local old = C_Spell.GetSpellName
	C_Spell.GetSpellName = function(id) if id == 1 then return "Flash Heal" end if id == 2 then error("no") end if id == 3 then return "" end end
	eq(HB.SpellName(1), "Flash Heal", "known")
	eq(HB.SpellName(2), nil, "thrown")
	eq(HB.SpellName(3), nil, "empty")
	eq(HB.SpellName(4), nil, "not known")
	W.secrets = { secretId = true, ["Secret Name"] = true }
	eq(HB.SpellName("secretId"), nil, "a secret id")
	C_Spell.GetSpellName = function() return "Secret Name" end
	eq(HB.SpellName(1), nil, "a secret name")
	W.secrets = nil
	C_Spell.GetSpellName = old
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

test("a known spell: known, known or in the book, the pet's; unreadable answers are false", function()
	start()
	W.known, W.inBook, W.petBook = { [1] = true }, { [2] = true }, { [3] = true }
	eq(HB.SpellKnown(1), true, "known")
	eq(HB.SpellKnown(2), false, "only in the book: not known")
	eq(HB.SpellKnown(2, "book"), true, "in the book")
	eq(HB.SpellKnown(3), false, "the pet's is not mine")
	eq(HB.SpellKnown(3, "pet"), true, "the pet's")
	local known = C_SpellBook.IsSpellKnown
	C_SpellBook.IsSpellKnown = function() error("no") end
	eq(HB.SpellKnown(1), false, "thrown")
	C_SpellBook.IsSpellKnown = function() return "secretAnswer" end
	W.secrets = { secretAnswer = true }
	eq(HB.SpellKnown(1), false, "secret")
	W.secrets, W.known, W.inBook, W.petBook = nil, nil, nil, nil
	C_SpellBook.IsSpellKnown = known
end)

test("game settings: text and true/false; unreadable or secret answers give nil", function()
	start()
	local get, getBool = C_CVar.GetCVar, C_CVar.GetCVarBool
	C_CVar.GetCVar = function(k) if k == "a" then return "1" end if k == "b" then error("no") end if k == "s" then return "secretValue" end end
	C_CVar.GetCVarBool = function(k) if k == "a" then return true end if k == "b" then error("no") end return "1" end
	W.secrets = { secretValue = true }
	eq(HB.CVar("a"), "1", "text")
	eq(HB.CVar("b"), nil, "thrown")
	eq(HB.CVar("s"), nil, "secret")
	eq(HB.CVarBool("a"), true, "true/false")
	eq(HB.CVarBool("b"), nil, "thrown")
	eq(HB.CVarBool("c"), nil, "not a boolean")
	W.secrets = nil
	C_CVar.GetCVar, C_CVar.GetCVarBool = get, getBool
end)

test("from my group, my class and the server clock", function()
	start()
	W.secrets = { secretUnit = true }
	eq(HB.FromGroup("secretUnit"), false, "a secret source")
	W.secrets = nil
	eq(HB.FromGroup(nil), false, "no source")
	eq(HB.FromGroup("player"), true, "me")
	local inParty, inRaid = UnitInParty, UnitInRaid
	UnitInParty = function() return false end
	W.units.target, W.units.targettarget, W.restrictedMap = "Mob", "Haplo", true
	eq(HB.FromGroup("targettarget"), false, "a comparison the game hides is not a yes")
	UnitInRaid = function() return 3 end
	eq(HB.FromGroup("targettarget"), true, "the raid's answer still counts, as a plain true")
	UnitInParty, UnitInRaid = function() error("no") end, function() error("no") end
	eq(HB.FromGroup("target"), false, "calls that fail: false, not an error")
	UnitInParty, UnitInRaid, W.restrictedMap, W.secrets, W.units.target, W.units.targettarget = inParty, inRaid, nil, nil, nil, nil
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
