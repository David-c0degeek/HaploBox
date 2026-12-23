-- Team frame rows from the game's secure group header.

local function kid(i) return HaploBoxHeaderUnitButton1 and _G["HaploBoxHeaderUnitButton" .. i] end

local function setup(db, units)
	W.header = true
	party(unpack(units or { "Elya", "Nyra" }))
	login(db or {}, standardTeam("Haplo"))
end

local function shownKids()
	local out = {}
	if HaploBoxHeader.shown == false then return out end  -- children of a hidden header are not visible
	for i = 1, 5 do
		local c = kid(i)
		if c and c.shown ~= false and c.attrs.unit then out[#out + 1] = c end
	end
	return out
end

test("five header rows are made out of combat and follow the team order", function()
	setup()
	for i = 1, 5 do assert(kid(i), "row " .. i .. " made") end
	eq(HaploBoxHeader.attrs.nameList, "Haplo,Elya,Nyra", "team order")
	eq(HaploBoxHeader.attrs.unitsPerColumn, 5, "capped at five")
	local k = shownKids()
	eq(#k, 3, "three in the group")
	eq(k[1].name, "Haplo", "leader first")
	eq(k[2].attrs.unit, "party1", "Elya's row targets party1")
	eq(k[2].attrs.type1, "target", "clickable")
	eq(ClickCastFrames[k[2]], true, "Clique")
	eq(HB.Test.TeamHeaderActive(), true, "header in use")
end)

local function kidNamed(name)
	for _, c in ipairs(shownKids()) do if c.name == name then return c end end
end

test("a group member outside the team gets a secure row after the team; a team member outside the group gets AWAY", function()
	setup({}, { "Elya", "Mallory" })
	eq(HaploBoxHeader.attrs.nameList, "Haplo,Elya,Nyra,Mallory", "the whole team, then Mallory")
	local mallory = kidNamed("Mallory")
	assert(mallory, "Mallory has a row")
	eq(mallory.attrs.unit, "party2", "bound to Mallory's unit")
	eq(mallory.attrs.type1, "target", "clickable")
	eq(HaploBoxAwayRow1.name, "Nyra", "Nyra is away")
	eq(HaploBoxAwayRow1.attrs and HaploBoxAwayRow1.attrs.type1, nil, "away row has nothing to click")
end)

test("a row outside the team shows no team data, and the TEAM line leaves it out", function()
	setup({}, { "Elya", "Mallory" })
	for _, n in ipairs({ "Haplo", "Elya", "Nyra" }) do HB.stats[HB.Norm(n)] = { copper = 10000, free = 1, slots = 10 } end
	-- an old report under the outsider's name must not count
	HB.stats[HB.Norm("Mallory")] = { copper = 990000, free = 50, slots = 50, lvl = 60, xp = 1, xpMax = 10 }
	HB.Test.RefreshPartyFrame()
	local m = kidNamed("Mallory")
	eq(m.bagText.text .. m.moneyText.text .. m.xpText.text .. m.focusText.text .. m.box.label.text, "",
		"no bags, gold, XP, focus or follow box text")
	eq(m.bagIcon.alpha .. m.focusIcon.alpha .. m.rested.alpha, "000", "no bag icon, focus mark or XP bar")
	eq(m.lineLeft, 6, "its buffs get the whole line")
	assert(m.nameText.text:find("Mallory"), "named")
	local ft = HaploBoxPartyFrame.footer
	eq(ft.bagText.text:find("/ 30 free", 1, true) ~= nil, true, "bag slots of the team only: " .. ft.bagText.text)
	eq(ft.known.text, "", "every team member known: no 'of' count")
	eq(ft.bagText.text:find("|cffa0a5af / 30 free|r", 1, true) ~= nil, true, "the slots in the style's dim grey: " .. ft.bagText.text)
	local elya = kidNamed("Elya")
	eq(elya.moneyText.text ~= "", true, "a team row keeps its gold")
end)

test("a team member who joins in combat is counted once in the TEAM line", function()
	setup({}, { "Elya" })
	for _, n in ipairs({ "Haplo", "Elya", "Nyra" }) do HB.stats[HB.Norm(n)] = { copper = 10000, free = 1, slots = 10 } end
	HB.Test.RefreshPartyFrame()
	W.combat = true
	W.units = { party1 = "Elya", party2 = "Nyra" }
	fire("GROUP_ROSTER_UPDATE")
	eq(kidNamed("Nyra") ~= nil and HaploBoxAwayRow1.shown ~= false, true, "Nyra's secure row and AWAY row both show")
	HB.Test.RefreshPartyFrame()
	eq(HaploBoxPartyFrame.footer.bagText.text:find("/ 30 free", 1, true) ~= nil, true,
		"three members' slots: " .. HaploBoxPartyFrame.footer.bagText.text)
end)

test("someone outside the team who joins in combat gets a row after combat; a stale pet report shows no pet", function()
	setup({}, { "Elya" })
	HB.stats[HB.Norm("Mallory")] = { pet = 1 }
	W.combat = true
	W.units = { party1 = "Elya", party2 = "Mallory" }
	fire("GROUP_ROSTER_UPDATE")
	eq(kidNamed("Mallory"), nil, "not in the list during combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(0)
	local m = kidNamed("Mallory")
	assert(m, "a row after combat")
	HB.Test.RefreshPartyFrame()
	eq(m.petIcon == nil or m.petIcon.shown ~= true, true, "no pet mark from an old report")
end)

test("a unit token passing between someone outside the team and a team member shows each one's own data", function()
	setup({}, { "Elya", "Mallory" })
	HB.stats[HB.Norm("Nyra")] = { copper = 10000, free = 4, slots = 10 }
	local row = kidNamed("Mallory")
	W.combat = true
	W.units = { party1 = "Elya", party2 = "Nyra" }   -- Mallory leaves, Nyra joins at party2
	fire("GROUP_ROSTER_UPDATE")
	eq(row.name, "Nyra", "the row follows the unit")
	eq(row.bagText.text:find("4", 1, true) ~= nil, true, "Nyra's bag slots: " .. row.bagText.text)
	eq(row.box.label.text ~= "", true, "a follow box")
	W.units = { party1 = "Elya", party2 = "Mallory" }
	fire("GROUP_ROSTER_UPDATE")
	eq(row.name, "Mallory", "back to Mallory")
	eq(row.bagText.text .. row.box.label.text, "", "no team data again")
	W.combat = false
	W.units = { party1 = "Elya" }
	fire("PLAYER_REGEN_ENABLED")
	advance(0)
	eq(HaploBoxHeader.attrs.nameList, "Haplo,Elya,Nyra", "Mallory gone from the list once out of the group")
	eq(kidNamed("Mallory"), nil, "and from the rows")
end)

test("in combat the game rebinds the rows and every label matches its unit", function()
	setup({}, { "Elya", "Nyra" })
	W.combat = true
	W.units = { party1 = "Nyra" }  -- Elya leaves in combat; Nyra moves to party1
	fire("GROUP_ROSTER_UPDATE")
	for _, c in ipairs(shownKids()) do
		eq(HB.Norm(c.name), HB.Norm(UnitName(c.attrs.unit)), "label is the bound unit's name")
		eq(c.stale, nil, "no stale state needed")
	end
	eq(#shownKids(), 2, "Haplo and Nyra")
end)

test("a team member who joins in combat gets a secure row at once", function()
	setup({}, { "Elya" })
	eq(HaploBoxAwayRow1.name, "Nyra", "Nyra away")
	W.combat = true
	W.units = { party1 = "Elya", party2 = "Nyra" }
	fire("GROUP_ROSTER_UPDATE")
	local found
	for _, c in ipairs(shownKids()) do
		if c.name == "Nyra" then found = c end
		eq(HB.Norm(c.name), HB.Norm(UnitName(c.attrs.unit)), "label matches")
	end
	assert(found, "Nyra has a header row in combat")
	eq(found.attrs.unit, "party2", "bound to party2")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxAwayRow1.shown, false, "AWAY row gone after combat")
end)

test("Elya at party1 leaves in combat: the row that keeps party1 now says Nyra", function()
	setup({}, { "Elya", "Nyra" })
	local row = kid(2)
	eq(row.attrs.unit, "party1", "Elya's row")
	eq(row.name, "Elya", "labelled Elya")
	W.combat = true
	W.units = { party1 = "Nyra" }
	fire("GROUP_ROSTER_UPDATE")
	eq(row.attrs.unit, "party1", "same token, no attribute change")
	eq(row.name, "Nyra", "label follows the person behind the token")
end)

test("the same unit token with a new person gets the new name", function()
	setup({}, { "Elya", "Nyra" })
	W.combat = true
	HaploBoxTeam.order = { "Haplo", "Elya", "Nyra", "Vex" }
	W.units = { party1 = "Elya", party2 = "Vex" }  -- Nyra swapped for Vex at party2
	fire("GROUP_ROSTER_UPDATE")
	for _, c in ipairs(shownKids()) do
		eq(HB.Norm(c.name), HB.Norm(UnitName(c.attrs.unit)), "label matches " .. c.attrs.unit)
	end
end)

test("unit events reach the row bound to that unit only", function()
	setup()
	W.combat = true
	W.units = { party1 = "Nyra" }
	fire("GROUP_ROSTER_UPDATE")
	local nyra
	for _, c in ipairs(shownKids()) do if c.name == "Nyra" then nyra = c end end
	assert(nyra, "Nyra has a row")
	W.health = { party1 = 10 }
	fire("UNIT_HEALTH", "party1")
	eq(nyra.health.value, 10, "Nyra's row got party1's health")
end)

test("raid frames off: a raid hides the header rows and falls back to direct rows after combat", function()
	setup({ teamRaid = false })
	W.combat = true
	W.raid = true
	fire("GROUP_ROSTER_UPDATE")
	eq(#shownKids(), 0, "no header rows in a raid, not wrong ones")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.Test.TeamHeaderActive(), false, "direct rows")
	assert(HaploBoxPartyRow1 and HaploBoxPartyRow1.shown, "direct rows shown")
end)

test("a header row the game made but HaploBox did not set up cannot be clicked", function()
	setup()
	local h = HaploBoxHeader
	h.attrs.unitsPerColumn = 6
	W.units = { party1 = "Elya", party2 = "Nyra", party3 = "A", party4 = "B" }
	HaploBoxTeam.order = { "Haplo", "Elya", "Nyra", "A", "B", "C" }
	h:SetAttribute("startingIndex", -5)
	local extra = h.attrs.child6
	assert(extra, "an extra row exists")
	eq(extra.attrs.type1, nil, "no click action")
end)

test("Mini Heal and sizes apply to the header rows; turning it off uses direct rows", function()
	setup({ teamFrameView = "mini", teamMiniW = 120 })
	eq(kid(2).bg.width, 120, "mini width")
	eq(kid(2).power.shown, false, "mini layout")
	HB.SetOption("teamHeader", false)
	eq(HB.Test.TeamHeaderActive(), false, "off")
	eq(#shownKids(), 0, "header rows hidden")
	assert(HaploBoxPartyRow1.shown, "direct rows")
end)

test("logging in solo, then grouping, still gets the header rows", function()
	W.header = true
	login({}, standardTeam("Haplo"))
	eq(HaploBoxPartyFrame.shown, false, "hidden solo")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(0)   -- the layout runs on the next frame
	eq(HB.Test.TeamHeaderActive(), true, "header rows after joining")
	eq(#shownKids(), 3, "three rows")
end)

test("without the template the direct rows are used", function()
	W.header = false
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HaploBoxHeader, nil, "no header")
	assert(HaploBoxPartyRow1.shown, "direct rows")
end)

test("team names spelt differently from the game still get their secure rows", function()
	W.header = true
	party("Elya", "Nyra-Other")
	login({}, { leader = "haplo-forever", order = { "haplo-forever", "elya", "nyra-other" }, roles = {} })
	eq(HaploBoxHeader.attrs.nameList, "Haplo,Elya,Nyra-Other", "the game's own spelling")
	local k = shownKids()
	eq(#k, 3, "a row for each member in the party")
	eq(k[2].attrs.unit, "party1", "elya -> Elya")
	eq(k[3].attrs.unit, "party2", "nyra-other -> Nyra-Other")
	eq(HaploBoxAwayRow1 == nil or HaploBoxAwayRow1.shown == false, true, "no away rows")
end)

test("a two-toon party of a bigger team: two secure rows, the rest away", function()
	W.header = true
	W.me = "Elya"
	party("Nyra")
	login({ teamFrame = "show" }, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra", "Vex", "Mora" }, roles = {} })
	eq(#shownKids(), 2, "Elya and Nyra")
	eq(HaploBoxAwayRow3 and HaploBoxAwayRow3.name, "Mora", "three away")
end)

test("WoW Forever names with a surname get their secure rows", function()
	-- the team list holds "Name Surname" (GetUnitName); the header builds its key from
	-- UnitName's two values joined with "-", as the upstream header code does
	W.header = true
	W.me = "Haplina Willow"
	party("Haplina Purr")
	login({ teamFrame = "show" }, { leader = "Haplina Willow", order = { "Haplina Willow", "Haplina Purr", "Haplina Vex" }, roles = {} })
	eq(HaploBoxHeader.attrs.nameList, "Haplina-Willow,Haplina-Purr,Haplina Vex", "present members in the header's own form")
	eq(#shownKids(), 2, "both toons in the party have rows")
	eq(HaploBoxAwayRow1.name, "Haplina Vex", "the absent one is away")
end)

local function anchorCount(c)
	local n = 0
	for _ in pairs(c.anchors or {}) do n = n + 1 end
	return n
end

test("switching Mini Heal between a column and a row leaves every tile one anchor (no staircase)", function()
	setup({ teamFrameView = "mini" })
	HB.SetOption("teamMiniRow", true)
	HB.SetOption("teamMiniRow", false)
	HB.SetOption("teamMiniRow", true)
	for i = 1, 3 do
		local c = HaploBoxHeader.attrs["child" .. i]
		eq(anchorCount(c), 1, "child " .. i .. " has one anchor")
		eq(next(c.anchors), "LEFT", "in a row")
	end
end)
