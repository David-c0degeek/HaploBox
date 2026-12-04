-- Setting values are checked against their own settings item.

test("a choice setting takes only its own choices, exactly", function()
	login({}, standardTeam("Haplo"))
	eq(HB.CheckOption("ammoLow", "400"), "400", "a listed choice")
	eq(HB.CheckOption("ammoLow", "400 "), nil, "not trimmed into a choice")
	eq(HB.CheckOption("ammoLow", 400), nil, "a number is not the text choice")
end)

test("a scale setting is clamped to its item's range", function()
	login({}, standardTeam("Haplo"))
	eq(HB.CheckOption("partyScale", 5), 2, "high")
	eq(HB.CheckOption("partyScale", 0.1), 0.5, "low")
	eq(HB.CheckOption("partyScale", "1.256"), 1.26, "rounded")
end)

test("a text setting keeps the shared text limit", function()
	login({}, standardTeam("Haplo"))
	eq(#HB.CheckOption("hazardAdd", string.rep("1", HB.TEXT_MAX + 50)), HB.TEXT_MAX, "cut to the limit")
end)
