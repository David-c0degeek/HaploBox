-- The healer frame: Mini Heal grown with missing health, aggro, pets and a role view.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
		r = _G["HaploBoxHeaderUnitButton" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

local function setup(db, me)
	W.me = me or "Haplo"
	party("Elya", "Nyra")
	if me == "Elya" then W.units.party1 = "Haplo" end
	db = db or {}
	db.teamFrame = db.teamFrame or "show"
	login(db, standardTeam("Haplo"))
	return rowFor("party1")
end

test("by role: Mini Heal on the healer, main on the others", function()
	setup(nil, "Elya")
	eq(HB.db.teamView, "role", "the default follows the role")
	eq(HB.AppliedView(), "mini", "the healer gets the healer frame")
	setup(nil, nil)
	eq(HB.AppliedView(), "main", "the tank (leader) keeps the main view")
end)

test("an untouched follower healer sees the healer frame; hide still hides it", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HaploBoxPartyFrame.shown, true, "shown on the healer by default")
	eq(HB.AppliedView(), "mini", "as the healer frame")
	HB.SetOption("teamFrame", "hide")
	eq(HaploBoxPartyFrame.shown, false, "an explicit hide wins")
	HB.SetOption("teamFrame", "auto")
	HB.SetOption("teamView", "main")
	eq(HaploBoxPartyFrame.shown, false, "a follower in main view keeps the leader-only rule")
end)

test("a follower who becomes healer in combat gets the frame after combat", function()
	W.me = "Nyra"
	party("Haplo", "Elya")
	login({}, standardTeam("Haplo"))
	eq(HaploBoxPartyFrame.shown, false, "a dps follower: hidden")
	W.combat = true
	SlashCmdList.HAPLOBOX("role healer")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxPartyFrame.shown, true, "shown after combat")
	eq(HB.AppliedView(), "mini", "as the healer frame")
end)

test("a saved main or mini choice still wins over the role", function()
	setup({ teamView = "main" }, "Elya")
	eq(HB.AppliedView(), "main", "saved main kept on the healer")
	setup({ teamView = "mini" }, nil)
	eq(HB.AppliedView(), "mini", "saved mini kept on the tank")
end)

test("the toggle from by role goes to the other view, and /hb frame role brings it back", function()
	setup(nil, "Elya")
	HB.ToggleView()
	eq(HB.db.teamView, "main", "from the healer frame to main")
	SlashCmdList.HAPLOBOX("frame role")
	eq(HB.db.teamView, "role", "back to by role")
	eq(HB.AppliedView(), "mini", "healer frame again")
end)

test("a role change waits for the end of combat", function()
	setup(nil, nil)
	W.combat = true
	SlashCmdList.HAPLOBOX("role healer")
	eq(HB.MyRole(), "healer", "role set")
	eq(HB.AppliedView(), "main", "no change in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.AppliedView(), "mini", "after combat")
end)

test("big tiles by default", function()
	local r = setup({ teamView = "mini" })
	eq(r.bg.width, 180, "180 wide")
	eq(r.bg.height, 46 + 16, "46 high plus the pet strip")
	HB.SetOption("teamMiniPets", false)
	eq(r.bg.height, 46, "no pet strip with pets off")
end)

test("missing health as a number, blank when full, the game's number when secret", function()
	local r = setup({ teamView = "mini" })
	W.health = { party1 = 70 }
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "-30", "30 missing")
	W.health.party1 = 100
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "", "full: blank")
	W.health.party1 = 49
	W.secrets = { [49] = true }
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "-51", "secret health: the game's missing-health number")
	W.secrets = nil
	HB.SetOption("teamMiniDeficit", false)
	W.health.party1 = 70
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "70%", "off: the percent")
end)

test("missing health falls back to the percent when the game has no number", function()
	local r = setup({ teamView = "mini" })
	local was = UnitHealthMissing
	UnitHealthMissing = nil
	W.health = { party1 = 49 }
	W.secrets = { [49] = true }
	fire("UNIT_HEALTH", "party1")
	UnitHealthMissing = was
	W.secrets = nil
	eq(r.pctText.text ~= "-51", true, "no missing-health number without the API")
end)

test("aggro edge for threat 2 and 3, none for 0, 1, nothing or secret, and it goes away", function()
	local r = setup({ teamView = "mini" })
	local function lit() return r.aggro[1].shown end
	W.threat = { party1 = 3 }
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), true, "tanking")
	W.threat.party1 = 2
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), true, "has aggro")
	W.threat.party1 = 1
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), false, "only high threat")
	W.threat.party1 = nil
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), false, "no threat")
	W.threat.party1 = 3
	W.secrets = { [3] = true }
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), false, "secret: never guessed")
	W.secrets = nil
	HB.SetOption("teamMiniAggro", false)
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(lit(), false, "switched off")
end)

test("pets: a small bar under the owner while the pet is out, clicks aim at the owner's pet", function()
	local r = setup({ teamView = "mini" })
	local p = r.pet
	eq(p.attrs["useparent-unit"], true, "unit from the owner row")
	eq(p.attrs.unitsuffix, "pet", "the owner's pet")
	eq(p.attrs.type1, "target", "click targets it")
	eq(ClickCastFrames[p], true, "click-casting addons see it")
	eq(p.shown, false, "no pet yet")
	W.units.partypet1 = "Wolfie"
	W.health = { partypet1 = 30 }
	unitWatchTick()
	fire("UNIT_PET", "party1")
	eq(p.shown, true, "summoned")
	eq(p.nameText.text, "Wolfie", "named from the owner's token on UNIT_PET")
	eq(p.health.value, 30, "its own health")
	W.health.partypet1 = 20
	fire("UNIT_HEALTH", "partypet1")
	eq(p.health.value, 20, "pet health event")
	W.units.partypet1 = "Fang"
	fire("UNIT_NAME_UPDATE", "partypet1")
	eq(p.nameText.text, "Fang", "pet name event (the game's partypet1)")
	W.units.partypet1 = "Fenris"
	fire("UNIT_NAME_UPDATE", "party1pet")
	eq(p.nameText.text, "Fenris", "the party1pet alias too")
	W.units.partypet1 = nil
	unitWatchTick()
	fire("UNIT_PET", "party1")
	eq(p.shown, false, "dismissed")
	eq(p.nameText.text, "", "old name cleared")
	eq(p.health.value, 0, "old health cleared")
end)

test("pets: a new owner on the same token brings their own pet, and pets off hides them", function()
	local r = setup({ teamView = "mini" })
	W.units.partypet1 = "Wolfie"
	unitWatchTick()
	W.combat = true
	W.units.party1 = "Brann"          -- someone else on party1, no attribute change
	W.units.partypet1 = "Imp"
	unitWatchTick()
	fire("UNIT_PET", "party1")
	eq(r.pet.shown, true, "still a pet on party1")
	eq(r.pet.nameText.text, "Imp", "the label follows the same token as the click")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	HB.SetOption("teamMiniPets", false)
	eq(r.pet.shown, false, "pets off")
	W.units.partypet1 = "Imp"
	unitWatchTick()
	eq(r.pet.shown, false, "no longer watched")
end)

test("main view never shows pets or the aggro edge", function()
	local r = setup({ teamView = "main" })
	W.units.partypet1 = "Wolfie"
	unitWatchTick()
	W.threat = { party1 = 3 }
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(r.pet.shown, false, "no pet bar")
	eq(r.aggro[1].shown, false, "no aggro edge")
end)

test("members in a row: the header goes sideways and the frame fits them", function()
	W.header = true
	setup({ teamView = "mini", teamMiniRow = true })
	local h = HaploBoxHeader
	eq(h.attrs.point, "LEFT", "side by side")
	eq(HaploBoxPartyFrame.width, 3 * 180 + 2 * 3, "three tiles wide, gaps between")
	HB.SetOption("teamMiniRow", false)
	eq(h.attrs.point, "TOP", "a column again")
	eq(HaploBoxPartyFrame.width, 180, "one tile wide")
	W.header = false
end)

test("members in a row also for rows without the group header", function()
	setup({ teamView = "mini", teamMiniRow = true, teamHeader = false })
	local a, b = rowFor("party1"), rowFor("party2")
	eq(a.point[4] ~= b.point[4], true, "placed side by side")
	eq(a.point[5], 0, "same height")
end)
