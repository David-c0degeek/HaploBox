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

-- a small (follower) window: the view by role applies there; the main window gets main
local function setup(db, me)
	W.me = me or "Haplo"
	W.screenW = W.screenW or 1280
	party("Elya", "Nyra")
	if me == "Elya" then W.units.party1 = "Haplo" end
	db = db or {}
	db.teamFrame = db.teamFrame or "show"
	login(db, standardTeam("Haplo"))
	return rowFor("party1")
end

test("by role: Mini Heal on the healer, main on the others", function()
	setup(nil, "Elya")
	eq(HB.db.teamFrameView, "role", "the default follows the role")
	eq(HB.AppliedView(), "mini", "the healer gets the healer frame")
	setup(nil, nil)
	eq(HB.AppliedView(), "main", "the tank (leader) keeps the main view")
end)

test("a stale teamView = 'main' in the settings or a profile is not read: the healer still gets the healer frame", function()
	setup({ teamView = "main", profiles = { Healer = { teamView = "main" } } }, "Elya")
	eq(HB.AppliedView(), "mini", "by role in a small window")
end)

test("an untouched follower healer sees the healer frame; hide still hides it", function()
	W.me = "Elya"
	W.screenW = 1280
	party("Haplo", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HaploBoxPartyFrame.shown, true, "shown on the healer by default")
	eq(HB.AppliedView(), "mini", "as the healer frame")
	HB.SetOption("teamFrame", "hide")
	eq(HaploBoxPartyFrame.shown, false, "an explicit hide wins")
	HB.SetOption("teamFrame", "auto")
	HB.SetOption("teamFrameView", "main")
	eq(HaploBoxPartyFrame.shown, false, "a follower in main view keeps the leader-only rule")
end)

test("a follower who becomes healer in combat gets the frame after combat", function()
	W.me = "Nyra"
	W.screenW = 1280
	party("Haplo", "Elya")
	login({}, standardTeam("Haplo"))
	eq(HB.AppliedView(), "simple", "a dps follower: the simple rows")
	W.combat = true
	SlashCmdList.HAPLOBOX("role healer")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxPartyFrame.shown, true, "shown after combat")
	eq(HB.AppliedView(), "mini", "as the healer frame")
end)

-- a team member's stats with only its window area (the 13th field)
local function reports(name, area) addon(name, "S|" .. ("|"):rep(12) .. tostring(area)) end

test("by role in the main window: the healer gets the main view, and the frame still shows", function()
	W.screenW, W.screenH = 1920, 1080
	setup(nil, "Elya")
	eq(HB.AppliedView(), "mini", "sizes not known yet: a small window")
	reports("Haplo", 1280 * 720)
	reports("Nyra", 1280 * 720)
	eq(HB.AppliedView(), "main", "the biggest window: main view")
	eq(HaploBoxPartyFrame.shown, true, "the healer still sees the frame")
	reports("Nyra", 2560 * 1440)
	eq(HB.AppliedView(), "mini", "another window is bigger: the healer frame")
	W.combat = true
	reports("Nyra", 100)
	eq(HB.AppliedView(), "mini", "no change in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.AppliedView(), "main", "after combat")
end)

test("a fixed main window width picks the view again, also when the profile stays", function()
	W.screenW = 1920
	setup(nil, "Elya")
	eq(HB.AppliedView(), "mini", "not known as the biggest")
	eq(HB.Profiles.SetMainWindowWidth(1600), 1600, "width set")
	eq(HB.AppliedView(), "main", "1920 is wide enough")
end)

test("explicit views ignore the window", function()
	W.screenW = 1920
	setup({ teamFrameView = "mini" }, nil)
	eq(HB.AppliedView(), "mini", "mini in the main window")
	W.screenW = 1280
	fire("DISPLAY_SIZE_CHANGED")
	HB.SetOption("teamFrameView", "main")
	eq(HB.AppliedView(), "main", "main in a small window")
end)

test("a saved main or mini choice still wins over the role", function()
	setup({ teamFrameView = "main" }, "Elya")
	eq(HB.AppliedView(), "main", "saved main kept on the healer")
	setup({ teamFrameView = "mini" }, nil)
	eq(HB.AppliedView(), "mini", "saved mini kept on the tank")
end)

test("the toggle from by role goes to the other view, and /hb frame role brings it back", function()
	setup(nil, "Elya")
	HB.ToggleView()
	eq(HB.db.teamFrameView, "main", "from the healer frame to main")
	SlashCmdList.HAPLOBOX("frame role")
	eq(HB.db.teamFrameView, "role", "back to by role")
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

test("big tiles by default: health fills the tile, no name unless asked", function()
	local r = setup({ teamFrameView = "mini" })
	eq(r.bg.width, 180, "180 wide")
	eq(r.bg.height, 46, "46 high, nothing under it")
	eq(r.health.width, 178, "health fills the tile")
	eq(r.health.height, 44, "edge to edge")
	eq(r.nameText.shown, false, "no name")
	HB.SetOption("teamMiniNames", true)
	eq(r.nameText.shown, true, "names on request")
	HB.SetOption("teamFrameView", "main")
	HB.SetOption("teamMiniNames", false)
	eq(r.nameText.shown ~= false, true, "the main view keeps its names")
end)

test("missing health as a number, blank when full, the game's number when secret", function()
	local r = setup({ teamFrameView = "mini" })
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
	W.health.party1 = 100
	W.secrets = { [100] = true }
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "", "secret and full: blank, never -0")
	W.secrets = nil
	HB.SetOption("teamMiniDeficit", false)
	W.health.party1 = 70
	fire("UNIT_HEALTH", "party1")
	eq(r.pctText.text, "70%", "off: the percent")
end)

test("missing health falls back to the percent when the game has no number", function()
	local r = setup({ teamFrameView = "mini" })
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
	local r = setup({ teamFrameView = "mini" })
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

local function petTile(unit)
	for i = 1, 5 do
		local p = _G["HaploBoxPetHeaderUnitButton" .. i]
		if p and p.unit == unit then return p end
	end
end

test("pets: their own tiles after the members, the game shows them while the pet is out", function()
	W.header = true
	setup({ teamFrameView = "mini" })
	eq(HaploBoxPetHeader ~= nil, true, "a pet header")
	eq(HaploBoxPetHeader.attrs.nameList, HaploBoxHeader.attrs.nameList, "the team members' pets only")
	eq(HaploBoxPetHeader.point[2], HaploBoxHeader, "anchored to the members")
	eq(HaploBoxPetHeader.point[3], "BOTTOMLEFT", "under the column")
	eq(petTile("partypet1"), nil, "no pet yet")
	W.units.partypet1 = "Wolfie"
	W.health = { partypet1 = 30 }
	fire("UNIT_PET", "party1")
	local p = petTile("partypet1")
	eq(p ~= nil, true, "summoned: a tile")
	eq(p.attrs.type1, "target", "click targets it")
	eq(p.attrs["*type2"], "togglemenu", "right click: its menu")
	eq(p.nameText.text, "Wolfie", "named")
	eq(p.health.value, 30, "its own health")
	eq(p.width, 180, "a column: full width")
	eq(p.height, math.floor(46 * 0.6), "and smaller")
	W.health.partypet1 = 20
	fire("UNIT_HEALTH", "party1pet")
	eq(p.health.value, 20, "either spelling of the pet token")
	advance(0.1)
	eq(HaploBoxPartyFrame.height, 2 * (46 + 3) + 46 + (math.floor(46 * 0.6) + 3), "the frame fits the pet")
	W.units.partypet1 = nil
	fire("UNIT_PET", "party1")
	eq(petTile("partypet1"), nil, "dismissed")
	W.header = false
end)

test("pets: members in a row put the pets at the end of the row", function()
	W.header = true
	W.units = W.units or {}
	setup({ teamFrameView = "mini", teamMiniRow = true })
	W.units.pet = "Imp"
	fire("UNIT_PET", "player")
	eq(HaploBoxPetHeader.attrs.point, "LEFT", "side by side")
	eq(HaploBoxPetHeader.point[3], "TOPRIGHT", "after the last member")
	local p = petTile("pet")
	eq(p.width, math.floor(180 * 0.6), "narrower")
	eq(p.height, 46, "as high as the members")
	W.header = false
end)

test("pets: someone outside the team gets no pet tile; pets off hides them", function()
	W.header = true
	setup({ teamFrameView = "mini" })
	W.units.party3 = "Brann"
	W.units.partypet3 = "Boar"
	W.units.partypet2 = "Cat"
	fire("GROUP_ROSTER_UPDATE")
	eq(petTile("partypet3"), nil, "not a team member's pet")
	eq(petTile("partypet2") ~= nil, true, "a team member's pet")
	HB.SetOption("teamMiniPets", false)
	eq(HaploBoxPetHeader.shown, false, "pets off")
	W.header = false
end)

test("pets: summoned or dismissed in combat, the frame fits after combat; pets off shrinks it", function()
	W.header = true
	setup({ teamFrameView = "mini" })
	local base = HaploBoxPartyFrame.height
	W.combat = true
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	eq(petTile("partypet1") ~= nil, true, "the game shows it in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxPartyFrame.height, base + math.floor(46 * 0.6) + 3, "fits after combat")
	W.combat = true
	W.units.partypet1 = nil
	fire("UNIT_PET", "party1")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxPartyFrame.height, base, "and shrinks after a dismiss")
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	advance(0.1)
	HB.SetOption("teamMiniPets", false)
	eq(HaploBoxPartyFrame.height, base, "pets off: no room kept for them")
	W.header = false
end)

test("pets: a pet tile fades with its owner's range", function()
	W.header = true
	setup({ teamFrameView = "mini" })
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	local old = UnitInRange
	UnitInRange = function(u) return u ~= "party1", true end
	fire("UNIT_HEALTH", "partypet1")
	eq(petTile("partypet1").alpha, 0.5, "owner out of range: faded")
	UnitInRange = old
	W.header = false
end)

test("pets: a click-cast spell works on a pet tile too", function()
	W.header = true
	setup({ teamFrameView = "mini" })
	HB.AddClickBinding(2, "shift", "spell", "Renew")
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	eq(petTile("partypet1").attrs["shift-spell2"], "Renew", "bound")
	W.header = false
end)

test("main view never shows pets or the aggro edge", function()
	local r = setup({ teamFrameView = "main" })
	W.units.partypet1 = "Wolfie"
	W.threat = { party1 = 3 }
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	eq(HaploBoxPetHeader == nil or HaploBoxPetHeader.shown == false, true, "no pet tiles")
	eq(r.aggro[1].shown, false, "no aggro edge")
end)

test("members in a row: the header goes sideways and the frame fits them", function()
	W.header = true
	setup({ teamFrameView = "mini", teamMiniRow = true })
	local h = HaploBoxHeader
	eq(h.attrs.point, "LEFT", "side by side")
	eq(HaploBoxPartyFrame.width, 3 * 180 + 2 * 3, "three tiles wide, gaps between")
	HB.SetOption("teamMiniRow", false)
	eq(h.attrs.point, "TOP", "a column again")
	eq(HaploBoxPartyFrame.width, 180, "one tile wide")
	W.header = false
end)

test("members in a row also for rows without the group header", function()
	setup({ teamFrameView = "mini", teamMiniRow = true, teamHeader = false })
	local a, b = rowFor("party1"), rowFor("party2")
	eq(a.point[4] ~= b.point[4], true, "placed side by side")
	eq(a.point[5], 0, "same height")
end)
