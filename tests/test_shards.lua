-- Soul shards: a warlock reports the shards in its bags as the eighteenth stats field; the
-- team frame shows the count after the ammo.

-- W.shards: the count the game gives for the Soul Shard item; "error": the call raises
C_Item.GetItemCount = function(id)
	if W.shards == "error" then error("not ready") end
	if id == 6265 then return W.shards end
	return 0
end

local function asElya(class, ...)
	W.me, W.class = "Elya", class
	party(...)
	login({}, standardTeam("Haplo"))
end
local function lastStats()
	local s = sentMatching("^S|")
	return s[#s] and s[#s].msg
end
local function shardField() return (lastStats() or ""):match("^S|" .. ("[^|]*|"):rep(17) .. "([^|]*)") end
local function statsNow()
	W.sent = {}
	addon("Haplo", "F|?")
	advance(6)   -- past the wait of a count that changed alone
end
local OLD = "S|10|5|20|0|100|8|16||||||||||"   -- seventeen fields: a message without the count

test("a warlock reports its shards; another class, or a count that cannot be read, sends an empty field", function()
	W.shards = 7
	asElya("WARLOCK", "Haplo", "Nyra")
	statsNow()
	eq(shardField(), "7", "seven shards")
	W.shards = 0
	statsNow()
	eq(shardField(), "0", "none left is a count")
	for what, v in pairs({ ["a failing call"] = "error", ["a hidden count"] = W.secret(), ["a negative count"] = -1, ["text"] = "3" }) do
		W.shards = 4
		statsNow()
		eq(shardField(), "4", "a count again")
		W.shards = v
		statsNow()
		eq(shardField(), "", what)
	end
	W.shards, W.class, W.secrets = 7, "MAGE", nil
	statsNow()
	eq(shardField(), "", "a mage carrying shards reports none")
	W.class = nil
end)

test("shards alone go out at most every 5 seconds, the last count follows, and none left goes at once", function()
	W.shards = 10
	asElya("WARLOCK", "Haplo", "Nyra")
	fire("BAG_UPDATE", 1)
	advance(1.5)
	W.sent = {}
	for n = 9, 6, -1 do
		W.shards = n
		fire("BAG_UPDATE", 1)
		advance(1)
	end
	eq(#sentMatching("^S|"), 0, "held while within 5 seconds")
	advance(2)
	eq(#sentMatching("^S|"), 1, "trailing send")
	eq(shardField(), "6", "the last count")
	W.sent = {}
	W.shards = 5
	fire("BAG_UPDATE", 1)
	advance(1.5)
	eq(#sentMatching("^S|"), 0, "held again")
	W.shards = 0
	fire("BAG_UPDATE", 1)
	advance(1.5)
	eq(#sentMatching("^S|"), 1, "none left goes at once")
	eq(shardField(), "0", "zero")
	W.sent = {}
	W.shards = 1
	fire("BAG_UPDATE", 1)
	advance(1.5)
	eq(#sentMatching("^S|"), 0, "a count going up from none waits like any other")
	advance(5)
	eq(shardField(), "1", "and follows")
	W.sent = {}
	GetMoney = function() return 4242 end
	W.shards = 2
	fire("PLAYER_MONEY")
	advance(1.5)
	eq(#sentMatching("^S|"), 1, "another stat is not held")
	eq(shardField(), "2", "and carries the new count")
	W.class, W.shards = nil, nil
end)

test("the team frame shows a warlock's shards after the ammo, red at none, with its own switch", function()
	local ICON = "INV_Misc_Gem_Amethyst_02"
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local function rowOf(name) for _, r in ipairs(HB.ShownRows()) do if r.name == name then return r end end end
	addon("Elya", OLD .. "|7")
	addon("Nyra", OLD)
	local elya, nyra = rowOf("Elya"), rowOf("Nyra")
	assert(elya.bagText.text:find(ICON .. "[^|]*|t|cffdddddd7|r"), "Elya's shards: " .. tostring(elya.bagText.text))
	assert(not nyra.bagText.text:find(ICON), "Nyra reports none")
	addon("Elya", "S|10|5|20|0|100|8|16|840||||||||||3")
	local a, b = elya.bagText.text:find("840", 1, true), elya.bagText.text:find(ICON, 1, true)
	assert(a and b and a < b, "after the ammo: " .. elya.bagText.text)
	addon("Elya", OLD .. "|0")
	assert(elya.bagText.text:find("|cffff55440|r", 1, true), "red at none")
	addon("Elya", OLD .. "|7")
	HB.SetOption("teamShowBags", false)
	HB.SetOption("teamShowAmmo", false)
	eq(elya.bagText:IsShown(), true, "shown with the bag slots and the ammo hidden")
	assert(elya.bagText.text:find(ICON) and not elya.bagText.text:find("|cffdddddd8|r", 1, true), "shards only: " .. elya.bagText.text)
	eq(elya.countsShown, true, "takes room from the buffs")
	HB.SetOption("teamShowShards", false)
	assert(not elya.bagText.text:find(ICON), "hidden with its switch")
	eq(elya.countsShown, false, "room back")
	SlashCmdList.HAPLOBOX("frame shards")
	eq(HB.db.teamShowShards, true, "/hb frame shards flips it")
	assert(elya.bagText.text:find(ICON), "back")
	addon("Elya", OLD)
	assert(not elya.bagText.text:find(ICON), "a message without the count clears it")
	addon("Elya", OLD .. "|-1")
	eq(HB.stats.elya.shards, nil, "a negative count is not taken")
	SlashCmdList.HAPLOBOX("help")
	assert(printedMatching("crown | rez | shards %- ") > 0, "/hb help lists it")
end)
