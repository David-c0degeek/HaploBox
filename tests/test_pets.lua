-- Pets: each hunter and warlock reports its pet state as the twelfth stats field; the
-- team frame shows hunter pet happiness and missing pets, and the leader is told.

C_PetInfo = { GetPetHappiness = function() return W.happy end }
function UnitIsDead(u) return u == "pet" and W.petDead or false end
-- W.classOf[name]: a member's class (else the stub's)
local baseUnitClass = UnitClass
function UnitClass(u)
	local c = W.classOf and W.classOf[UnitName(u) or ""]
	if c then return c, c end
	return baseUnitClass(u)
end

local function S(pet) return "S|10|5|20|0|100|8|16||||" .. "|" .. (pet or "") end
local function lastStats()
	local s = sentMatching("^S|")
	return s[#s] and s[#s].msg
end
local function petField() return (lastStats() or ""):match("^S|" .. ("[^|]*|"):rep(11) .. "([^|]*)|") end
local function asElya(class, ...)
	W.me, W.class = "Elya", class
	party(...)
	login({}, standardTeam("Haplo"))
end
local function statsNow()
	W.sent = {}
	addon("Haplo", "F|?")
	advance(1.5)
end
local function row(name)
	for i = 1, 5 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.name == name then return r end
	end
end

test("a hunter sends its pet's happiness, no pet, and a dead pet", function()
	W.known = { [883] = true }
	W.units.pet, W.happy = "Wolf", 3
	asElya("HUNTER", "Haplo", "Nyra")
	W.units.pet = "Wolf"
	statsNow()
	eq(petField(), "3", "happy")
	W.happy = 1
	fire("UNIT_HAPPINESS", "pet")
	advance(1.5)
	eq(HB.stats.elya.pet, 1, "unhappy taken at once")
	eq(petField(), "1", "and sent")
	W.happy = nil
	statsNow()
	eq(petField(), "4", "a pet with no happiness known: out")
	W.petDead = true
	fire("UNIT_HEALTH", "pet")
	advance(1.5)
	eq(petField(), "5", "dead")
	W.petDead, W.units.pet = nil, nil
	fire("UNIT_PET", "player")
	advance(1.5)
	eq(petField(), "0", "no pet")
end)

test("no pet field before the pet spell, for other classes, or with the part off", function()
	W.known = {}
	asElya("HUNTER", "Haplo", "Nyra")
	statsNow()
	eq(petField(), "", "hunter without Call Pet")
	W.known = { [883] = true }
	fire("SPELLS_CHANGED")
	advance(1.5)
	eq(HB.stats.elya.pet, 0, "learned: now it should have one")
	W.class = "MAGE"
	statsNow()
	eq(petField(), "", "a mage has no pet state")
end)

test("with the part off nothing is sent and no row hook is added", function()
	W.known = { [883] = true }
	W.me, W.class = "Elya", "HUNTER"
	party("Haplo", "Nyra")
	login({ modules = { pets = false } }, standardTeam("Haplo"))
	statsNow()
	eq(petField(), "", "part off: empty field")
	eq(HB.PetState, nil, "nothing set")
	for _, list in pairs(HB.RowHooks) do
		for _, fn in ipairs(list) do
			local info = debug.getinfo(fn, "S")
			assert(not (info.source or ""):find("Pets.lua", 1, true), "no Pets.lua row hook while off")
		end
	end
end)

test("a warlock without a demon is missing one, unless it sacrificed it", function()
	W.known = { [688] = true }
	W.units.pet = "Imp"
	asElya("WARLOCK", "Haplo", "Nyra")
	W.units.pet = "Imp"
	statsNow()
	eq(petField(), "4", "demon out")
	W.units.pet = nil
	W.auras = { player = { HELPFUL = { { name = "Touch of Shadow", spellId = 18791 } } } }
	fire("UNIT_AURA", "player")
	advance(1.5)
	eq(petField(), "", "sacrificed on purpose: not missing")
	W.auras = nil
	fire("UNIT_AURA", "player")
	advance(1.5)
	eq(petField(), "0", "buff gone: missing")
end)

test("a warlock whose buffs cannot be read is not called missing", function()
	W.known = { [688] = true }
	asElya("WARLOCK", "Haplo", "Nyra")
	W.secrets = { [99991] = true }
	-- each case starts from a readable "no demon" (0), so every result is a new message
	local function case(set, what)
		W.auraError, W.auraEndless, W.auras = nil, nil, nil
		advance(10)  -- the send queue's pace
		statsNow()
		eq(petField(), "0", "no demon, buffs read (before: " .. what .. ")")
		set()
		statsNow()
		eq(petField(), "", what)
	end
	case(function() W.auraError = true end, "restricted aura data: unknown")
	case(function() W.auraEndless = true end, "more buffs than the scan reads: unknown")
	case(function() W.auras = { player = { HELPFUL = { { name = "x", spellId = 99991 } } } } end, "a secret spell ID: unknown")
	case(function() W.auras = { player = { HELPFUL = { { name = "x" } } } } end, "no spell ID: unknown")
	case(function()
		W.auras = { player = { HELPFUL = { { name = "x", spellId = 99991 }, { name = "Burning Wish", spellId = 18789 } } } }
	end, "an unreadable one does not hide a later sacrifice")
end)

test("a pet state out of range is dropped", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", S("3"))
	eq(HB.stats.elya.pet, 3, "taken")
	addon("Elya", S("7"))
	eq(HB.stats.elya.pet, nil, "out of range")
	addon("Elya", S("2.5"))
	eq(HB.stats.elya.pet, nil, "not whole")
	addon("Elya", "S|10|5|20|0|100|8|16")
	eq(HB.stats.elya.pet, nil, "left out: unknown")
end)

test("the leader is told when a pet gets hungry, unhappy, dies or goes", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", S("1"))
	eq(printedMatching("pet"), 0, "the first state heard never warns")
	addon("Elya", S("3"))
	addon("Elya", S("2"))
	eq(printedMatching("Elya's pet is content: feed it"), 1, "content")
	addon("Elya", S("1"))
	eq(printedMatching("Elya's pet is unhappy"), 1, "unhappy")
	addon("Elya", S("5"))
	eq(printedMatching("Elya: pet is dead"), 1, "dead")
	addon("Elya", S("0"))
	eq(printedMatching("Elya: no pet"), 0, "dead to gone is no news")
	addon("Nyra", S("4"))
	addon("Nyra", S("0"))
	eq(printedMatching("Nyra: no pet"), 1, "demon gone")
	addon("Nyra", S("4"))
	addon("Nyra", S(""))
	addon("Nyra", S("0"))
	eq(printedMatching("Nyra: no pet"), 1, "unknown in between: no message")
	HB.SetOption("petAlert", false)
	addon("Elya", S("3"))
	addon("Elya", S("1"))
	eq(printedMatching("unhappy"), 1, "off: nothing")
end)

test("a follower is never told", function()
	asElya("HUNTER", "Haplo", "Nyra")
	addon("Nyra", S("3"))
	addon("Nyra", S("1"))
	addon("Nyra", S("0"))
	eq(printedMatching("pet"), 0, "follower: nothing")
end)

test("at a pull the leader is reminded once per member without a pet, only for members in the group", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", S("0"))
	addon("Nyra", S("5"))
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("Elya has no pet"), 1, "Elya")
	eq(printedMatching("Nyra's pet is dead"), 1, "Nyra")
	fire("PLAYER_REGEN_ENABLED")
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("Elya has no pet"), 1, "not again at the next pull")
	addon("Elya", S("3"))
	addon("Elya", S("0"))
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("Elya has no pet"), 2, "again after having a pet")
	-- Nyra has her demon again, loses it, then leaves: her cached stats still say
	-- missing and she is not reminded yet, but she is not in the group
	addon("Nyra", S("4"))
	addon("Nyra", S("0"))
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	addon("Elya", S("3"))
	addon("Elya", S("0"))
	W.printed = {}
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("Nyra"), 0, "absent member: no reminder")
	eq(printedMatching("Elya has no pet"), 1, "member still here")
end)

test("the team frame shows hunter happiness and missing pets, not on Mini Heal", function()
	W.classOf = { Elya = "HUNTER", Nyra = "WARLOCK" }
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", S("2"))
	addon("Nyra", S("4"))
	local elya, nyra = row("Elya"), row("Nyra")
	assert(elya and nyra, "rows")
	eq(elya.petShown, 2, "content face")
	eq(elya.petIcon:IsShown(), true, "shown")
	eq(nyra.petShown, nil, "a demon out shows nothing")
	eq(nyra.petIcon:IsShown(), false, "hidden")
	addon("Nyra", S("0"))
	eq(nyra.petShown, 0, "missing")
	eq(nyra.petIcon.texture, "Interface\\Icons\\Spell_Shadow_SummonImp", "the warlock's pet icon")
	HB.SetOption("teamShowPets", false)
	eq(elya.petIcon:IsShown(), false, "off")
	HB.SetOption("teamShowPets", true)
	eq(elya.petIcon:IsShown(), true, "on again")
	HB.SetOption("teamFrameView", "mini")
	for i = 1, 5 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.petIcon then eq(r.petIcon:IsShown(), false, "Mini Heal: none") end
	end
end)

test("a Simple row holds the pet mark and the follow warning side by side", function()
	W.classOf = { Elya = "HUNTER" }
	party("Elya", "Nyra")
	login({ teamFrameView = "simple" }, standardTeam("Haplo"))
	addon("Elya", S("2"))
	HB.followState.elya = "X"
	HB.OnFollowStateChanged()
	local r = row("Elya")
	eq(r.petIcon:IsShown() and r.followMark:IsShown(), true, "both shown")
	eq(r.petIcon.point[2] == r.pctText and r.followMark.point[2] == r.pctText, true, "both hang on the health text")
	eq(r.petIcon.point[4] .. " " .. r.petIcon.width, "-3 12", "the pet mark next to the text")
	eq(r.followMark.point[4] .. " " .. r.followMark.width, "-18 12", "the warning one mark further left")
	HB.followState.elya = nil
end)

test("with class colours off a missing demon still shows the warlock's pet icon", function()
	W.classOf = { Elya = "HUNTER", Nyra = "WARLOCK" }
	party("Elya", "Nyra")
	login({ teamClassColors = false }, standardTeam("Haplo"))
	HB.db.classCache = {}
	addon("Nyra", S("0"))
	eq(row("Nyra").petIcon.texture, "Interface\\Icons\\Spell_Shadow_SummonImp", "the warlock's icon, not the hunter fallback")
end)

test("a hunter whose Call Pet is only in the spellbook still reports its pet", function()
	W.known, W.inBook = {}, { [883] = true }
	W.units.pet, W.happy = "Wolf", 3
	asElya("HUNTER", "Haplo", "Nyra")
	W.units.pet = "Wolf"
	statsNow()
	eq(petField(), "3", "happy")
	W.inBook = nil
end)
