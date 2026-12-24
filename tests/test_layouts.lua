-- Frame positions and sizes belong to the view: one layout for the Main view and one
-- per role for the Follower view, the same in every profile.

local P
-- Elya is the healer, in the Main view (main) or the Follower view
local function start(main, db)
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1600, 900)
	login(db or {}, standardTeam("Haplo"))
	P = HB.Profiles
	setMainView(main == true)
end
-- the view button (in combat it waits for the end of combat)
local viewTo = function(main) HB.ToggleMainView() assert(main ~= nil) end
local function done() UIParent.width, UIParent.height = nil, nil end

test("a Follower view uses its role's layout, the Main view its own; no role uses the damage one", function()
	start(false)
	eq(P.LayoutKind(), "healer", "Follower view, healer")
	eq(HB.layout, HaploBoxDB.layouts.healer, "in use")
	viewTo(true)
	eq(P.LayoutKind(), "main", "the Main view")
	eq(HB.layout, HaploBoxDB.layouts.main, "in use")
	HaploBoxTeam.roles.Elya = nil
	viewTo(false)
	eq(P.LayoutKind(), "dps", "no role: the damage layout")
	done()
end)

test("a view switch moves the frames to the other layout even when the profile stays", function()
	start(false, { profilePin = { elya = "Default" } })
	HaploBoxDB.profilePin = { [HB.Norm("Elya")] = "Default" }
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }
	HB.LayoutPartyFrame()
	viewTo(true)
	eq(P.Active(), "Default", "the same profile")
	eq(HB.layout.partyPos, nil, "the Main view's layout: nothing placed yet")
	eq(HaploBoxPartyFrame.point[4], 20, "the frame went to its starting place")
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 700, 300 }
	viewTo(false)
	eq(HaploBoxPartyFrame.point[4], 100, "back in the Follower view: the healer layout's place")
	done()
end)

test("a profile switch keeps the layout", function()
	start(false)
	HB.layout.teamMiniW = 300
	P.New("Other")
	P.Pick("Other")
	eq(HB.layout.teamMiniW, 300, "the same layout")
	eq(rawget(HaploBoxDB.profiles.Other, "teamMiniW"), nil, "nothing in the profile")
	P.Pick(nil)
	done()
end)

test("unlock mode edits another layout in that window's view, and closing goes back", function()
	start(true)
	eq(HB.AppliedView(), "main", "the Main view's view")
	HB.Unlock.Open()
	eq(HB.Test.UnlockBanner().layout.value, "main", "shows which layout")
	eq(HB.Test.UnlockBanner().title.text, "Moving: Main view", "and names it in the title")
	HB.Test.EditLayout("healer")
	eq(HB.Test.UnlockBanner().title.text, "Moving: Follower view: healer", "the title follows the layout picked")
	eq(HB.Test.UnlockBanner().layout.value, "healer", "as the drop-down does")
	eq(P.LayoutKind(), "healer", "editing the healer's small-window layout")
	eq(HB.layout, HaploBoxDB.layouts.healer, "its frames")
	eq(HB.AppliedView(), "mini", "in Mini Heal, as the healer's Follower view shows it")
	HB.Test.EditLayout("dps")
	eq(HB.AppliedView(), "simple", "the damage layout in the simple view")
	HB.Unlock.Close()
	eq(P.LayoutKind(), "main", "this window's own again")
	eq(HB.AppliedView(), "main", "and its view")
	done()
end)

test("undo after switching the edited layout never writes into the other one", function()
	start(true)
	HB.Unlock.Open()
	local g = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX = 30
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	local mainW = HB.layout.teamW
	assert(mainW, "resized the main layout")
	HB.Test.EditLayout("tank")
	HB.Test.UnlockUndo()
	eq(HaploBoxDB.layouts.tank.teamW, nil, "nothing written into the tank layout")
	eq(HaploBoxDB.layouts.main.teamW, mainW, "the main layout keeps the resize")
	HB.Unlock.Close()
	done()
end)

test("a layout made on one screen size fits another: positions keep their distance to the nearest screen anchor, sizes kept", function()
	start(true)
	HB.Unlock.Open()
	HB.Test.EditLayout("healer")
	HB.layout.decursePos = { 1300, 450 }
	HB.layout.meterPos1 = { 1072, 150 }   -- past two thirds, but nearer the centre
	HB.layout.teamMiniW = 300
	HB.Unlock.Close()
	UIParent:SetSize(640, 360)   -- the healer's Follower view has a smaller UI
	viewTo(false)
	eq(P.LayoutKind(), "healer", "used in the Follower view")
	eq(HB.layout.decursePos[1], 340, "x: nearest the right edge, 300 from it as before")
	eq(HB.layout.decursePos[2], 180, "y: nearest the middle, on it as before")
	eq(HB.layout.meterPos1[1], 592, "x: nearest the centre, 272 right of it as before")
	eq(HB.layout.teamMiniW, 300, "sizes stay")
	eq(HB.layout.screen[1], 640, "stamped with this screen")
	done()
end)

test("a UI scale change while a layout is in use refits it before anything is written", function()
	start(false)
	HB.layout.decursePos = { 800, 450 }
	UIParent:SetSize(800, 450)
	fire("UI_SCALE_CHANGED")
	eq(HB.layout.decursePos[1], 400, "fitted to the new size")
	eq(HB.layout.screen[1], 800, "and stamped, so the next drop is in the new units")
	done()
end)

test("a view switch in combat moves the frames when combat ends", function()
	start(false, {})
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }
	HB.LayoutPartyFrame()
	W.combat = true
	viewTo(true)
	eq(HaploBoxPartyFrame.point[4], 100, "not moved in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.layout, HaploBoxDB.layouts.main, "the Main view's layout")
	eq(HaploBoxPartyFrame.point[4], 20, "moved after combat")
	done()
end)

test("a view switch while unlock mode is open closes it and takes effect at once", function()
	local seen
	HB.NewModule("probeView", { home = "advanced", OnEnable = function(m)
		m:RegisterCallback("MainViewChanged", function()
			seen = { HB.Profiles.IsMainView(), P.LayoutKind(), HB.layout == HaploBoxDB.layouts.main, HB.Unlock.IsActive() }
		end)
	end })
	start(false)
	HB.Unlock.Open()
	viewTo(true)
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
	eq(P.LayoutKind(), "main", "the Main view's layout")
	eq(HB.layout, HaploBoxDB.layouts.main, "in use")
	eq(seen and table.concat({ tostring(seen[1]), seen[2], tostring(seen[3]), tostring(seen[4]) }, " "),
		"true main true false", "the parts hear it with the view, layout and unlock mode already settled")
	done()
end)

test("a screen size change while unlock mode is open closes it before the layout is refitted", function()
	start(false)
	HB.layout.decursePos = { 800, 450 }
	HB.Unlock.Open()
	UIParent:SetSize(800, 450)
	fire("DISPLAY_SIZE_CHANGED")
	eq(HB.Unlock.IsActive(), false, "closed: its steps held the old size")
	eq(HB.layout.decursePos[1], 400, "refitted")
	done()
end)

test("the team frame scale belongs to the layout: two scales under one pinned profile, none in a profile string", function()
	start(true, {})
	HaploBoxDB.profilePin = { [HB.Norm("Elya")] = "Default" }
	HB.SetOption("partyScale", 1.5)
	eq(HB.layout.partyScale, 1.5, "in the Main view's layout")
	HB.Unlock.Open()
	HB.Test.EditLayout("healer")
	eq(HB.Option("partyScale"), 1, "the healer layout has its own (the default)")
	HB.SetOption("partyScale", 0.8)
	eq(HaploBoxPartyFrame.scale, 0.8, "shown at its scale")
	HB.Test.EditLayout("main")
	eq(HaploBoxPartyFrame.scale, 1.5, "the Main view's again")
	HB.Unlock.Close()
	eq(HaploBoxDB.layouts.healer.partyScale, 0.8, "the healer layout keeps 0.8")
	assert(not HB.Profiles.Export():find("partyScale"), "not in a profile string")
	eq(HB.Profiles.Clean(HB.db).partyScale, nil, "nor in a profile's content")
	local text = HB.Profiles.LayoutString("healer")
	assert(text:find("partyScale"), "sent with the layout")
	done()
end)

test("a profile never gets the layout's settings filled in as defaults", function()
	start(false)
	eq(rawget(HaploBoxDB, "partyScale"), nil, "Default: no scale written")
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	eq(rawget(HaploBoxDB.profiles.Other, "partyScale"), nil, "a named profile neither")
	eq(HB.Option("partyScale"), 1, "the default still reads")
	HB.Profiles.Pick(nil)
	done()
end)

test("the decurse bar goes to the place and size of the layout in use after a view switch", function()
	W.header, W.class, W.known = true, "MAGE", { [475] = true }
	start(false)
	HaploBoxDB.layouts.main = { decursePos = { 300, 500 }, decurseSize = "48", screen = { 1600, 900 } }
	HB.layout.decursePos = { 100, 200 }
	HB.Test.UpdateDispels()
	local bar = _G.HaploBoxDecurseBar
	assert(bar, "the bar exists (the healer knows a cure)")
	viewTo(true)
	eq(bar.point[4], 300, "moved to the Main view's place")
	eq(HB.Option("decurseSize"), "48", "and its size")
	done()
end)

test("main rows go back to the shared font after a tile preview, also when the game keeps a set size", function()
	start(true, { teamFrameView = "role" })
	HB.Unlock.Open()
	HB.Test.EditLayout("healer")
	HB.layout.teamMiniH = 150
	HB.LayoutPartyFrame()
	local r = _G.HaploBoxPartyRow1
	assert(r and r.nameText.fontSize and r.nameText.fontSize > 12, "big text on the tall tiles")
	HB.Unlock.Close()
	local _, size = HaploBoxGameFontNormal:GetFont()
	eq(r.nameText.fontSize, size, "the shared font's size again")
	done()
end)

test("a view switch to another layout moves the lead button and the team aura windows too", function()
	start(false, { leadButton = true, teamBuffOverview = true })
	HaploBoxDB.layouts.main = { leadPos = { "CENTER", "BOTTOMLEFT", 300, 200 }, teamBuffsPos = { 400, 500 } }
	viewTo(true)
	local lead = HaploBoxLeadButton
	eq(lead and lead.point and lead.point[4], 300, "the lead button at the Main view's place")
	local buffs = HB.Test.AuraOverview("buffs")
	eq(buffs and buffs.point and buffs.point[4], 400, "the team buffs window at the Main view's place")
	done()
end)
