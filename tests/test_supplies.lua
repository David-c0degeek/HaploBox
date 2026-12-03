-- Supplies: conjured water, food and healthstones per member, on the team frame and
-- as the leader's low-stock warning.

-- W.bag[itemId] = count in the bags
function GetItemCount(id) return (W.bag or {})[id] or 0 end

local WATER, FOOD, STONE = 8079, 22895, 9421

-- W.classOf[name]: a member's class (else the stub's mage)
local baseUnitClass = UnitClass
function UnitClass(u)
	local c = W.classOf and W.classOf[UnitName(u) or ""]
	if c then return c, c end
	return baseUnitClass(u)
end
local baseGetMoney = GetMoney
function GetMoney() return W.money or baseGetMoney() end

local function asElya(...)
	W.me = "Elya"
	party(...)
	login({}, standardTeam("Haplo"))
end
local function lastStats()
	local s = sentMatching("^S|")
	return s[#s] and s[#s].msg
end
local function field(i) return (lastStats() or ""):match("^S|" .. ("[^|]*|"):rep(i - 1) .. "([^|]*)") end
local function statsNow()
	addon("Haplo", "F|?")
	advance(1.5)
end
local function rowFor(name)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.name == name then return r end
	end
	error("no row for " .. name)
end
local function asLeader(classes)
	W.classOf = classes or { Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "MAGE" }
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
end

test("each toon reports its conjured water, food and healthstones from its bags", function()
	W.bag = { [WATER] = 12, [5350] = 3, [FOOD] = 7, [STONE] = 1 }
	asElya("Haplo", "Nyra")
	statsNow()
	eq(field(9), "15", "water, every rank")
	eq(field(10), "7", "food")
	eq(field(11), "1", "healthstones")
	W.bag = nil
end)

test("the part switched off sends empty supply fields", function()
	W.bag = { [WATER] = 12 }
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { supplies = false } }, standardTeam("Haplo"))
	statsNow()
	eq(field(9), "", "no water field")
	eq(field(11), "", "no stones field")
	W.bag = nil
end)

test("older 8-field stats and bad values read as unknown, a known 0 stays 0", function()
	asLeader()
	addon("Elya", "S|10|5|20|0|100|8|16|")
	eq(HB.stats.elya.water, nil, "old format: unknown")
	addon("Elya", "S|10|5|20|0|100|8|16||0|2.5|-1")
	eq(HB.stats.elya.water, 0, "known zero")
	eq(HB.stats.elya.food, nil, "fraction refused")
	eq(HB.stats.elya.stones, nil, "negative refused")
	addon("Elya", "S|10|5|20|0|100|8|16||abc|99999|3")
	eq(HB.stats.elya.water, nil, "text refused")
	eq(HB.stats.elya.food, nil, "too big refused")
	eq(HB.stats.elya.stones, 3, "fine")
end)

test("the team frame shows known counts; low and out in colour for who needs it", function()
	asLeader()
	addon("Elya", "S|10|5|20|0|100|8|16||3|0|1")
	local t = rowFor("Elya").bagText.text
	assert(t:find("ffaa33" .. "3"), "priest water low: " .. t)
	assert(t:find("ff5544" .. "0"), "priest food out: " .. t)
	assert(t:find("dddddd" .. "1"), "a stone in plain colour: " .. t)
	addon("Nyra", "S|10|5|20|0|100|8|16||0|20|")
	t = rowFor("Nyra").bagText.text
	eq(t:find("INV_Drink"), nil, "a warrior with no water shows none")
	assert(t:find("dddddd" .. "20"), "food: " .. t)
	eq(t:find("INV_Stone"), nil, "unknown stones not drawn")
end)

test("an unknown class shows plain counts and never warns", function()
	asLeader({ Haplo = "MAGE", Elya = "?" })
	HB.db.classCache.elya = nil
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||2|0|")
	local t = rowFor("Elya").bagText.text
	assert(t:find("dddddd" .. "2"), "plain: " .. t)
	eq(printedMatching("low"), 0, "no warning")
	eq(printedMatching("out of"), 0, "no warning")
end)

test("the leader is told once on going low and once on running out; 5+ re-arms", function()
	asLeader()
	addon("Elya", "S|10|5|20|0|100|8|16||3|20|")
	eq(printedMatching("water low"), 0, "the first count never warns")
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||4|20|")
	eq(printedMatching("Elya: water low %(4%)"), 1, "low")
	addon("Elya", "S|10|5|20|0|100|8|16||2|20|")
	eq(printedMatching("water low"), 1, "once")
	addon("Elya", "S|10|5|20|0|100|8|16||0|20|")
	eq(printedMatching("Elya: out of water"), 1, "out")
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||4|20|")
	eq(printedMatching("water low"), 2, "re-armed by 5+")
	addon("Nyra", "S|10|5|20|0|100|8|16||20|20|")
	addon("Nyra", "S|10|5|20|0|100|8|16||0|20|")
	eq(printedMatching("Nyra: out of water"), 0, "a warrior does not need water")
	addon("Elya", "S|10|5|20|0|100|8|16||20||")
	addon("Elya", "S|10|5|20|0|100|8|16||20|0|")
	eq(printedMatching("out of food"), 0, "unknown to 0 never warns")
end)

test("no warning without a mage in the team, or when turned off", function()
	asLeader({ Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "WARRIOR" })
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||0|20|")
	eq(printedMatching("out of water"), 0, "nobody can conjure")
	asLeader()
	HB.SetOption("supplyAlert", false)
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||0|20|")
	eq(printedMatching("out of water"), 0, "off")
end)

test("a change in supplies alone waits for the end of combat; other changes carry them", function()
	W.bag = { [WATER] = 20 }
	asElya("Haplo", "Nyra")
	statsNow()
	W.sent = {}
	W.combat = true
	W.bag[WATER] = 19
	fire("BAG_UPDATE_DELAYED")
	advance(2)
	eq(#sentMatching("^S|"), 0, "held in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(#sentMatching("^S|"), 1, "sent when combat ends")
	eq(field(9), "19", "the newest count")
	W.sent = {}
	W.combat = true
	W.bag[WATER] = 18
	W.money = 99999
	fire("PLAYER_MONEY")
	advance(2)
	eq(#sentMatching("^S|"), 1, "a money change goes as before")
	eq(field(9), "18", "carrying the newest water")
	W.combat, W.bag = false, nil
end)

test("supplies off on the team frame hides them", function()
	asLeader()
	addon("Elya", "S|10|5|20|0|100|8|16||3|0|1")
	HB.SetOption("teamShowSupplies", false)
	eq(rowFor("Elya").bagText.text:find("INV_Drink"), nil, "hidden")
end)

test("newer clients: C_Item.GetItemCount counts; an id the client does not have is skipped", function()
	local base = GetItemCount
	GetItemCount = nil
	C_Item = {
		GetItemCount = function(id) if id == 231778 then return nil end return (W.bag or {})[id] or 0 end,
		DoesItemExistByID = function(id) return id ~= 231778 end,
	}
	W.bag = { [WATER] = 6, [FOOD] = 4 }
	asElya("Haplo", "Nyra")
	statsNow()
	eq(field(9), "6", "water counted without the absent id")
	eq(field(10), "4", "food")
	C_Item.GetItemCount = function(id) if id == FOOD then return nil end return (W.bag or {})[id] or 0 end
	W.bag = { [WATER] = 7 }
	fire("BAG_UPDATE_DELAYED")
	advance(2)
	eq(field(10), "", "a known item without a count: unknown, never 0")
	GetItemCount, C_Item, W.bag = base, nil, nil
end)

test("a failed read makes that kind unknown, never 0", function()
	local base = GetItemCount
	GetItemCount = function(id) if id == 8078 then error("not ready") end return (W.bag or {})[id] or 0 end
	W.bag = { [FOOD] = 4 }
	asElya("Haplo", "Nyra")
	statsNow()
	eq(field(9), "", "water unknown")
	eq(field(10), "4", "food fine")
	GetItemCount, W.bag = base, nil
end)

test("mixed party: supplies ride the per-member whispers, nothing to the outsider", function()
	W.bag = { [WATER] = 7 }
	W.me = "Elya"
	party("Haplo", "Nyra", "Mallory")
	login({}, standardTeam("Haplo"))
	statsNow()
	local toMallory, toTeam = 0, 0
	for _, m in ipairs(sentMatching("^S|")) do
		if m.target == "Mallory" then toMallory = toMallory + 1 end
		if m.target == "Haplo" and m.msg:match("|7|%d*|%d*|%d*|%d*$") then toTeam = toTeam + 1 end
	end
	eq(toMallory, 0, "nothing to the outsider")
	eq(toTeam >= 1, true, "the leader gets the counts")
	W.bag = nil
end)

test("the leader with the part off ignores the counts", function()
	W.classOf = { Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "MAGE" }
	party("Elya", "Nyra")
	login({ modules = { supplies = false } }, standardTeam("Haplo"))
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||0|20|")
	eq(printedMatching("out of water"), 0, "no warning")
	eq(rowFor("Elya").bagText.text:find("INV_Drink"), nil, "no text")
end)

test("on the narrowest row the counts give way: low ones only, gold and buffs keep their room", function()
	W.textWidth = function(t)
		local icons = select(2, t:gsub("|T.-|t", ""))
		local plain = t:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		return #plain * 6 + icons * 12
	end
	W.classOf = { Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "MAGE" }
	party("Elya", "Nyra")
	login({ teamW = 150 }, standardTeam("Haplo"))
	addon("Elya", "S|10|5|20|0|1234567|8|16|500|3|20|1")
	local r = rowFor("Elya")
	local t = r.bagText.text
	assert(t:find("INV_Drink"), "the low water stays: " .. t)
	eq(t:find("INV_Misc_Food"), nil, "the fine food gives way")
	local room = 150 - 6 - (r.moneyText:GetStringWidth() + 8) - 22
	eq(r.bagText:GetStringWidth() <= room, true, "fits before the gold")
	eq(r.lineLeft + 0 <= 150, true, "measured")
	W.textWidth = nil
end)

test("the unit tooltip of a team member lists the full counts", function()
	asLeader()
	addon("Elya", "S|10|5|20|0|100|8|16||12|7|1")
	local lines = {}
	local tip = { GetUnit = function() return "Elya", "party1" end, AddLine = function(_, l) lines[#lines + 1] = l end }
	for _, fn in ipairs(W.tipPostCalls and W.tipPostCalls[Enum.TooltipDataType.Unit] or {}) do fn(tip) end
	eq(lines[#lines], "Water 12  Food 7  Healthstones 1", "full counts")
	SlashCmdList.HAPLOBOX("supplies")
	eq(printedMatching("Elya: Water 12  Food 7  Healthstones 1"), 1, "/hb supplies")
end)

test("a wider stat line in combat moves the kept buffs aside even when auras cannot be read", function()
	W.textWidth = function(t)
		local icons = select(2, t:gsub("|T.-|t", ""))
		local plain = t:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		return #plain * 6 + icons * 12
	end
	W.classOf = { Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "MAGE" }
	local buffs = {}
	for i = 1, 8 do buffs[i] = { name = "B" .. i, icon = i, duration = 3600, expirationTime = W.now + 3000, sourceUnit = "player" } end
	W.auras = { party1 = { HELPFUL = buffs } }
	party("Elya", "Nyra")
	login({ teamW = 250 }, standardTeam("Haplo"))
	addon("Elya", "S|10|5|20|0|100|8|16|||")
	fire("UNIT_AURA", "party1")
	local r = rowFor("Elya")
	local function shown() local n = 0 for _, b in ipairs(r.buffs) do if b.shown then n = n + 1 end end return n end
	local before = shown()
	eq(before > 0, true, "buffs shown")
	W.auraError = true
	addon("Elya", "S|10|5|20|0|123456789|8|16|500|3|20|1")
	local after = shown()
	eq(after < before, true, "fewer buffs fit: " .. before .. " -> " .. after)
	for _, b in ipairs(r.buffs) do
		if b.shown then eq(b.point[4] >= r.lineLeft, true, "right of the counts") end
	end
	W.auraError, W.textWidth, W.auras = nil, nil, nil
end)

test("kept buffs never move to someone else behind the same unit", function()
	local buffs = {}
	for i = 1, 3 do buffs[i] = { name = "B" .. i, icon = i, duration = 3600, expirationTime = W.now + 3000, sourceUnit = "player" } end
	W.auras = { party1 = { HELPFUL = buffs } }
	party("Elya", "Nyra")
	HaploBoxTeam = nil
	login({}, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra", "Brann" }, roles = {} })
	fire("UNIT_AURA", "party1")
	local r = rowFor("Elya")
	local function shown() local n = 0 for _, b in ipairs(r.buffs) do if b.shown then n = n + 1 end end return n end
	eq(shown(), 3, "Elya's buffs")
	W.auraError = true
	W.combat = true
	W.units.party1 = "Brann"   -- same token, someone else
	fire("UNIT_AURA", "party1")
	eq(shown(), 0, "Elya's buffs not shown for Brann")
	W.auraError, W.combat, W.auras = nil, false, nil
end)

test("with class colours off and no class seen yet, the leader is still warned", function()
	W.classOf = { Elya = "PRIEST", Nyra = "WARRIOR", Haplo = "MAGE" }
	party("Elya", "Nyra")
	login({ teamClassColors = false }, standardTeam("Haplo"))
	HB.db.classCache = {}
	addon("Elya", "S|10|5|20|0|100|8|16||20|20|")
	addon("Elya", "S|10|5|20|0|100|8|16||4|20|")
	eq(printedMatching("Elya: water low %(4%)"), 1, "warned")
	eq(HB.db.classCache.elya, "PRIEST", "learned from the group unit")
end)

test("a class seen before stays known while the member is away or unreadable", function()
	W.classOf = { Haplo = "MAGE" }
	party("Nyra")
	login({ teamClassColors = false }, standardTeam("Haplo"))
	HB.db.classCache = { elya = "PRIEST" }
	eq(HB.ClassOf("Elya"), "PRIEST", "away: the cached class")
	W.classOf.Nyra = "?"
	HB.db.classCache.nyra = "WARRIOR"
	eq(HB.ClassOf("Nyra"), "WARRIOR", "an unreadable class keeps the cached one")
end)
