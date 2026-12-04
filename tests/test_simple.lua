-- The simple view: small name and health rows for the dps followers.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
		r = _G["HaploBoxHeaderUnitButton" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

-- Haplo leads (tank), Elya heals, Nyra is dps; me: who plays
-- a small (follower) window: the view by role applies there; the main window gets main
local function setup(me, db, roles)
	W.me = me
	W.screenW = W.screenW or 1280
	if me == "Haplo" then party("Elya", "Nyra")
	elseif me == "Nyra" then party("Haplo", "Elya")
	else party("Haplo", "Nyra") end
	local team = standardTeam("Haplo")
	if roles then team.roles = roles end
	login(db or {}, team)
end

test("by role: a dps follower gets the simple rows, shown without asking", function()
	setup("Nyra")
	eq(HB.RoleOf("Nyra"), "dps", "Nyra is dps in the standard team")
	eq(HB.AppliedView(), "simple", "simple view")
	eq(HaploBoxPartyFrame.shown, true, "auto shows it on a dps follower")
	local r = rowFor("party1")
	eq(r.nameText.shown ~= false, true, "names always")
	eq(r.power.shown, false, "no power bar")
	eq(r.box.shown, false, "no status box")
	eq(r.bg.width, 140, "140 wide")
	eq(r.bg.height, 24, "24 high")
	eq(r.attrs["*type2"], "togglemenu", "right click: the menu (trade, whisper)")
	eq(HaploBoxPetHeader == nil or HaploBoxPetHeader.shown == false, true, "no pet tiles")
end)

test("by role: the healer keeps Mini Heal, also when leading; the leader keeps main", function()
	setup("Elya")
	eq(HB.AppliedView(), "mini", "healer")
	setup("Haplo")
	eq(HB.AppliedView(), "main", "leader")
	setup("Elya", nil, { Haplo = "tank", Elya = "healer", Nyra = "dps" })
	HB.IAmLeader = function() return true end
	HB.LayoutPartyFrame()
	eq(HB.AppliedView(), "mini", "a healer who leads keeps Mini Heal")
end)

test("a follower tank or a follower with no role keeps the old rule; simple can be picked", function()
	setup("Nyra", nil, { Haplo = "dps", Elya = "healer", Nyra = "tank" })
	eq(HB.AppliedView(), "main", "tank follower: main")
	eq(HaploBoxPartyFrame.shown, false, "and hidden on auto, as before")
	setup("Nyra", nil, { Haplo = "tank", Elya = "healer" })
	eq(HB.AppliedView(), "main", "no role: main")
	eq(HaploBoxPartyFrame.shown, false, "hidden as before")
	SlashCmdList.HAPLOBOX("frame simple")
	eq(HB.db.teamFrameView, "simple", "picked")
	HB.SetOption("teamFrame", "show")
	eq(HB.AppliedView(), "simple", "shown simple")
end)

test("hide still wins; simple has its own size", function()
	setup("Nyra", { teamFrame = "hide" })
	eq(HaploBoxPartyFrame.shown, false, "hidden")
	setup("Nyra", { teamSimpleW = 200, teamSimpleH = 30, teamMiniW = 120 })
	local r = rowFor("party1")
	eq(r.bg.width, 200, "own width")
	eq(r.bg.height, 30, "own height")
	HB.ResetPartyPosition()
	eq(HB.layout.teamSimpleW, nil, "reset clears it")
end)
