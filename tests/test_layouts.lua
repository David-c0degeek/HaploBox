-- Frame positions and sizes belong to the window: one layout for the main window and
-- one per role for small windows, the same in every profile.

local P
-- Elya is the healer; mainWindowWidth 1600: a 1920 window is the main window, 1280 a small one
local function start(width, db)
	W.me = "Elya"
	W.screenW = width or 1280
	party("Haplo", "Nyra")
	UIParent:SetSize(1600, 900)
	db = db or {}
	db.mainWindowWidth = 1600
	login(db, standardTeam("Haplo"))
	P = HB.Profiles
end
local function windowTo(width)
	W.screenW = width
	fire("DISPLAY_SIZE_CHANGED")
end
local function done() W.screenW = nil UIParent.width, UIParent.height = nil, nil end

test("a small window uses its role's layout, the main window its own; no role uses the damage one", function()
	start(1280)
	eq(P.LayoutKind(), "healer", "small window, healer")
	eq(HB.layout, HaploBoxDB.layouts.healer, "in use")
	windowTo(1920)
	eq(P.LayoutKind(), "main", "the main window")
	eq(HB.layout, HaploBoxDB.layouts.main, "in use")
	HaploBoxTeam.roles.Elya = nil
	windowTo(1280)
	eq(P.LayoutKind(), "dps", "no role: the damage layout")
	done()
end)

test("a window swap moves the frames to the other layout even when the profile stays", function()
	start(1280, { profilePin = { elya = "Default" } })
	HaploBoxDB.profilePin = { [HB.Norm("Elya")] = "Default" }
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }
	HB.LayoutPartyFrame()
	windowTo(1920)
	eq(P.Active(), "Default", "the same profile")
	eq(HB.layout.partyPos, nil, "the main window's layout: nothing placed yet")
	eq(HaploBoxPartyFrame.point[4], 20, "the frame went to its starting place")
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 700, 300 }
	windowTo(1280)
	eq(HaploBoxPartyFrame.point[4], 100, "back in the small window: the healer layout's place")
	done()
end)

test("a profile switch keeps the layout", function()
	start(1280)
	HB.layout.teamMiniW = 300
	P.New("Other")
	P.Pick("Other")
	eq(HB.layout.teamMiniW, 300, "the same layout")
	eq(rawget(HaploBoxDB.profiles.Other, "teamMiniW"), nil, "nothing in the profile")
	P.Pick(nil)
	done()
end)

test("unlock mode edits another layout in that window's view, and closing goes back", function()
	start(1920)
	eq(HB.AppliedView(), "main", "the main window's view")
	HB.Unlock.Open()
	eq(HB.Test.UnlockBanner().layout.value, "main", "shows which layout")
	HB.Unlock.EditLayout("healer")
	eq(P.LayoutKind(), "healer", "editing the healer's small-window layout")
	eq(HB.layout, HaploBoxDB.layouts.healer, "its frames")
	eq(HB.AppliedView(), "mini", "in Mini Heal, as the healer's small window shows it")
	HB.Unlock.EditLayout("dps")
	eq(HB.AppliedView(), "simple", "the damage layout in the simple view")
	HB.Unlock.Close()
	eq(P.LayoutKind(), "main", "this window's own again")
	eq(HB.AppliedView(), "main", "and its view")
	done()
end)

test("undo after switching the edited layout never writes into the other one", function()
	start(1920)
	HB.Unlock.Open()
	local g = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX = 30
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	local mainW = HB.layout.teamW
	assert(mainW, "resized the main layout")
	HB.Unlock.EditLayout("tank")
	HB.Unlock.Undo()
	eq(HaploBoxDB.layouts.tank.teamW, nil, "nothing written into the tank layout")
	eq(HaploBoxDB.layouts.main.teamW, mainW, "the main layout keeps the resize")
	HB.Unlock.Close()
	done()
end)

test("a layout made on one screen size fits another: positions keep their distance to the nearest screen anchor, sizes kept", function()
	start(1920)
	HB.Unlock.Open()
	HB.Unlock.EditLayout("healer")
	HB.layout.decursePos = { 1200, 450 }
	HB.layout.teamMiniW = 300
	HB.Unlock.Close()
	UIParent:SetSize(640, 360)   -- the healer's small window has a smaller UI
	windowTo(1280)
	eq(P.LayoutKind(), "healer", "used in the small window")
	eq(HB.layout.decursePos[1], 240, "x: right third, 400 from the right edge as before")
	eq(HB.layout.decursePos[2], 180, "y: middle third, on the middle as before")
	eq(HB.layout.teamMiniW, 300, "sizes stay")
	eq(HB.layout.screen[1], 640, "stamped with this screen")
	done()
end)

test("a UI scale change while a layout is in use refits it before anything is written", function()
	start(1280)
	HB.layout.decursePos = { 800, 450 }
	UIParent:SetSize(800, 450)
	fire("UI_SCALE_CHANGED")
	eq(HB.layout.decursePos[1], 400, "fitted to the new size")
	eq(HB.layout.screen[1], 800, "and stamped, so the next drop is in the new units")
	done()
end)

test("a window swap in combat moves the frames when combat ends", function()
	start(1280, {})
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }
	HB.LayoutPartyFrame()
	W.combat = true
	windowTo(1920)
	eq(HaploBoxPartyFrame.point[4], 100, "not moved in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.layout, HaploBoxDB.layouts.main, "the main window's layout")
	eq(HaploBoxPartyFrame.point[4], 20, "moved after combat")
	done()
end)

test("a window swap while unlock mode is open takes effect when it closes", function()
	start(1280)
	HB.Unlock.Open()
	windowTo(1920)
	eq(P.LayoutKind(), "main", "the window is the main window now")
	eq(HB.layout, HaploBoxDB.layouts.healer, "the layout being edited stays while unlocked")
	HB.Unlock.Close()
	eq(HB.layout, HaploBoxDB.layouts.main, "then the window's own")
	done()
end)

test("a screen size change while unlock mode is open closes it before the layout is refitted", function()
	start(1280)
	HB.layout.decursePos = { 800, 450 }
	HB.Unlock.Open()
	UIParent:SetSize(800, 450)
	fire("DISPLAY_SIZE_CHANGED")
	eq(HB.Unlock.IsActive(), false, "closed: its steps held the old size")
	eq(HB.layout.decursePos[1], 400, "refitted")
	done()
end)

test("the team frame scale belongs to the layout: two scales under one pinned profile, none in a profile string", function()
	start(1920, {})
	HaploBoxDB.profilePin = { [HB.Norm("Elya")] = "Default" }
	HB.SetOption("partyScale", 1.5)
	eq(HB.layout.partyScale, 1.5, "in the main window's layout")
	HB.Unlock.Open()
	HB.Unlock.EditLayout("healer")
	eq(HB.Option("partyScale"), 1, "the healer layout has its own (the default)")
	HB.SetOption("partyScale", 0.8)
	eq(HaploBoxPartyFrame.scale, 0.8, "shown at its scale")
	HB.Unlock.EditLayout("main")
	eq(HaploBoxPartyFrame.scale, 1.5, "the main window's again")
	HB.Unlock.Close()
	eq(HaploBoxDB.layouts.healer.partyScale, 0.8, "the healer layout keeps 0.8")
	assert(not HB.Profiles.Export():find("partyScale"), "not in a profile string")
	eq(HB.Profiles.Clean(HB.db).partyScale, nil, "nor in a profile's content")
	local text = HB.Profiles.LayoutString("healer")
	assert(text:find("partyScale"), "sent with the layout")
	done()
end)

test("a profile never gets the layout's settings filled in as defaults", function()
	start(1280)
	eq(rawget(HaploBoxDB, "partyScale"), nil, "Default: no scale written")
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	eq(rawget(HaploBoxDB.profiles.Other, "partyScale"), nil, "a named profile neither")
	eq(HB.Option("partyScale"), 1, "the default still reads")
	HB.Profiles.Pick(nil)
	done()
end)

test("the decurse bar goes to the place and size of the layout in use after a window swap", function()
	W.header, W.class, W.known = true, "MAGE", { [475] = true }
	start(1280)
	HaploBoxDB.layouts.main = { decursePos = { 300, 500 }, decurseSize = "48", screen = { 1600, 900 } }
	HB.layout.decursePos = { 100, 200 }
	HB.UpdateDispels()
	local bar = _G.HaploBoxDecurseBar
	assert(bar, "the bar exists (the healer knows a cure)")
	windowTo(1920)
	eq(bar.point[4], 300, "moved to the main window's place")
	eq(HB.Option("decurseSize"), "48", "and its size")
	done()
end)

test("main rows go back to the shared font after a tile preview, also when the game keeps a set size", function()
	start(1920, { teamFrameView = "role" })
	HB.Unlock.Open()
	HB.Unlock.EditLayout("healer")
	HB.layout.teamMiniH = 150
	HB.LayoutPartyFrame()
	local r = _G.HaploBoxPartyRow1
	assert(r and r.nameText.fontSize and r.nameText.fontSize > 12, "big text on the tall tiles")
	HB.Unlock.Close()
	local _, size = HaploBoxGameFontNormal:GetFont()
	eq(r.nameText.fontSize, size, "the shared font's size again")
	done()
end)

test("a window swap to another layout moves the lead button and the team aura windows too", function()
	start(1280, { leadButton = true, teamBuffOverview = true })
	HaploBoxDB.layouts.main = { leadPos = { "CENTER", "BOTTOMLEFT", 300, 200 }, auraPos = { buffs = { x = 0.25, y = 0.5 } } }
	windowTo(1920)
	local lead = HaploBoxLeadButton
	eq(lead and lead.point and lead.point[4], 300, "the lead button at the main window's place")
	local buffs = HB.Test.AuraOverview("buffs")
	eq(buffs and buffs.point and buffs.point[4], 0.25 * UIParent:GetWidth(), "the team buffs window at the main window's place")
	done()
end)
