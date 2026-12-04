-- Group and number helpers in Core, and the loops built on them.

local function petsMissingOnPull()
	HB.db.petAlert = true
	for _, n in ipairs({ "haplo", "elya", "nyra" }) do
		HB.stats = HB.stats or {}
		HB.stats[n] = HB.stats[n] or {}
		HB.stats[n].pet = 0
	end
	W.printed = {}
	fire("PLAYER_REGEN_DISABLED")
	local said = {}
	for _, line in ipairs(W.printed) do
		local who = tostring(line):match("(%a+) has no pet")
		if who then said[#said + 1] = who end
	end
	return table.concat(said, ",")
end

test("pet reminders on a pull: solo only me", function()
	login({}, standardTeam("Haplo"))
	eq(petsMissingOnPull(), "Haplo", "solo")
end)

test("pet reminders on a pull: in a party me first", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(petsMissingOnPull(), "Haplo,Elya,Nyra", "party")
end)

test("pet reminders on a pull in a raid: me first although my raid token comes second", function()
	W.raid = true
	W.units = { raid1 = "Elya", raid2 = "Haplo", raid3 = "Nyra" }
	login({}, standardTeam("Haplo"))
	eq(petsMissingOnPull(), "Haplo,Elya,Nyra", "my raid token second")
end)

test("pet reminders on a pull in a raid: me first also when my raid token is missing", function()
	W.raid = true
	W.units = { raid1 = "Nyra", raid2 = "Elya" }
	login({}, standardTeam("Haplo"))
	eq(petsMissingOnPull(), "Haplo,Nyra,Elya", "my raid token missing")
end)

test("party scale: out-of-range values are clamped and rounded, NaN and infinity refused", function()
	login({}, standardTeam("Haplo"))
	eq(HB.CheckOption("partyScale", 1e999), nil, "infinity")
	eq(HB.CheckOption("partyScale", -1e999), nil, "minus infinity")
	eq(HB.CheckOption("partyScale", 0/0), nil, "NaN")
	eq(HB.CheckOption("partyScale", "x"), nil, "not a number")
	eq(HB.CheckOption("partyScale", "1.234"), 1.23, "rounded")
	eq(HB.CheckOption("partyScale", 100), HB.CheckOption("partyScale", 1e9), "clamped high")
	eq(HB.CheckOption("partyScale", -100), HB.CheckOption("partyScale", 0), "clamped low")
end)

test("aura positions: clamped to the screen, NaN and infinity refused", function()
	login({}, standardTeam("Haplo"))
	local p = HB.Test.ClampAuraPos({ x = 2, y = -1 })
	eq(p.x, 1, "x clamped") eq(p.y, 0, "y clamped")
	eq(HB.Test.ClampAuraPos({ x = 0/0, y = 0.5 }), nil, "NaN")
	eq(HB.Test.ClampAuraPos({ x = 0.5, y = 1e999 }), nil, "infinity")
	eq(HB.Test.ClampAuraPos({ x = "1", y = 0 }), nil, "text")
	eq(HB.Test.ClampAuraPos(nil), nil, "nothing")
end)

test("screen size: nil until the screen has a real size", function()
	login({}, standardTeam("Haplo"))
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	local gw, gh = UIParent.GetWidth, UIParent.GetHeight
	eq(select(1, HB.ScreenSize()), w, "normal")
	UIParent.GetWidth = function() return 0 end
	eq(HB.ScreenSize(), nil, "zero")
	UIParent.GetWidth = function() return 0/0 end
	eq(HB.ScreenSize(), nil, "NaN")
	UIParent.GetWidth = function() return 1e999 end
	eq(HB.ScreenSize(), nil, "infinity")
	UIParent.GetWidth, UIParent.GetHeight = gw, gh
	eq(select(2, HB.ScreenSize()), h, "back")
end)

test("Finite: plain numbers within optional bounds; NaN, infinity, secrets and text are nil", function()
	eq(HB.Finite(3), 3, "plain") eq(HB.Finite(0), 0, "zero")
	eq(HB.Finite(3, 1, 3), 3, "upper bound kept") eq(HB.Finite(1, 1), 1, "lower bound kept")
	eq(HB.Finite(4, 1, 3), nil, "above") eq(HB.Finite(0, 1), nil, "below")
	eq(HB.Finite(0/0), nil, "NaN") eq(HB.Finite(1e999), nil, "infinity") eq(HB.Finite(-1e999), nil, "minus infinity")
	eq(HB.Finite("3"), nil, "text") eq(HB.Finite(nil), nil, "nothing")
	local was = issecretvalue
	issecretvalue = function(v) return v == 7 end
	eq(HB.Finite(7), nil, "secret")
	issecretvalue = was
end)

test("Clamp: moves a number into the range; anything else gives the fallback", function()
	eq(HB.Clamp(5, 0, 1), 1, "high") eq(HB.Clamp(-5, 0, 1), 0, "low") eq(HB.Clamp(0.5, 0, 1), 0.5, "inside")
	eq(HB.Clamp(0/0, 0, 1), nil, "NaN") eq(HB.Clamp(1e999, 0, 1, 0.25), 0.25, "fallback")
end)

test("team members in my group: party, raid or any scope; never me, never outsiders", function()
	party("Elya", "Stranger", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(table.concat(HB.TeamMembersInGroup("party"), ","), "Elya,Nyra", "party")
	eq(#HB.TeamMembersInGroup("raid"), 0, "raid scope in a party")
	eq(table.concat(HB.TeamMembersInGroup("any"), ","), "Elya,Nyra", "any in a party")
	W.raid = true
	W.units = { raid1 = "Nyra", raid2 = "Haplo", raid3 = "Stranger", raid4 = "Elya" }
	eq(#HB.TeamMembersInGroup("party"), 0, "party scope in a raid")
	eq(table.concat(HB.TeamMembersInGroup("raid"), ","), "Nyra,Elya", "raid")
	eq(table.concat(HB.TeamMembersInGroup("any"), ","), "Nyra,Elya", "any in a raid")
	W.raid, W.units = nil, {}
	eq(#HB.TeamMembersInGroup("any"), 0, "solo")
end)

test("party units: party1-4 that exist, the player first when asked", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(table.concat(HB.PartyUnits(), ","), "party1,party2", "without me")
	eq(table.concat(HB.PartyUnits(true), ","), "player,party1,party2", "with me")
	local was = UnitExists
	UnitExists = function(u) return u ~= "player" and was(u) end
	eq(table.concat(HB.PartyUnits(true), ","), "party1,party2", "no player unit yet")
	UnitExists = was
end)
