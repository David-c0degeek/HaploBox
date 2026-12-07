-- The main-window minimap: the game's minimap square in a HaploBox frame.

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { minimap = true } end
	login(db, standardTeam("Haplo"))
end

local function editMode(open)
	W.editMode = open
	EditModeManagerFrame = EditModeManagerFrame or { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
end

local function taken()
	return Minimap:GetParent() == HaploBoxMinimap and Minimap.mask == "Interface\\Buttons\\WHITE8X8"
end

test("switched off (the default): the game's minimap is left alone", function()
	start({ modules = {} })
	eq(HB.GetModule("minimap").enabled, false, "off by default")
	eq(HaploBoxMinimap, nil, "no HaploBox minimap")
	eq(Minimap:GetParent(), MinimapCluster, "the minimap stays in the game's frame")
	eq(GetMinimapShape, nil, "no shape answered")
	HB.Unlock.Open()
	eq(HB.Test.UnlockMover("minimap"), nil, "no unlock element")
	HB.Unlock.Close()
end)

test("on: the minimap is square in the HaploBox frame, the game's frame parked, its buttons on the corners", function()
	start()
	assert(taken(), "square minimap in the HaploBox frame")
	eq(HaploBoxMinimap.width, 180, "default size")
	eq(Minimap.width, 176, "the map inside the border")
	eq(HB.Kit.IsParked(MinimapCluster), true, "the game's minimap frame parked")
	for _, f in ipairs({ MinimapCluster.Tracking, MinimapCluster.IndicatorFrame, GameTimeFrame, AddonCompartmentFrame }) do
		eq(f:GetParent(), HaploBoxMinimap, "a game button moved onto the HaploBox minimap")
	end
	eq(MinimapCompassTexture.alpha, 0, "the round frame art is hidden")
	eq(MinimapCompassTexture:GetParent(), MinimapCluster, "its parent is not touched")
	eq(GetMinimapShape(), "SQUARE", "minimap addons are told it is square")
end)

test("the game's re-layout and its indoor map get the square mask back", function()
	start()
	MinimapCluster:UpdateMinimapConfig()   -- rotate setting, Edit Mode: the game puts its round mask back
	assert(taken(), "square again after the game's re-layout")
	MinimapCluster:SetHeaderUnderneath(true)
	assert(taken(), "and after a header change")
	HybridMinimap = CreateFrame("Frame", "HybridMinimap")
	HybridMinimap.CircleMask = HybridMinimap:CreateTexture()
	fire("ADDON_LOADED", "Blizzard_HybridMinimap")
	eq(HybridMinimap.CircleMask.texture, "Interface\\Buttons\\WHITE8X8", "the indoor map is square too")
end)

test("in combat nothing moves until combat ends; the mask still comes back at once", function()
	start(nil, { combat = true })
	eq(Minimap:GetParent(), MinimapCluster, "the map stays in combat")
	eq(HB.Kit.IsParked(MinimapCluster), false, "the game's frame stays in combat")
	MinimapCluster:UpdateMinimapConfig()   -- the game's re-layout before HaploBox took the map
	HybridMinimap = CreateFrame("Frame", "HybridMinimap")
	HybridMinimap.CircleMask = HybridMinimap:CreateTexture()
	fire("ADDON_LOADED", "Blizzard_HybridMinimap")
	eq(Minimap.mask, "round", "the game's map keeps its own mask until it is taken")
	eq(HybridMinimap.CircleMask.texture, nil, "and so does the indoor map")
	eq(GetMinimapShape, nil, "nothing says square yet")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(taken(), "moved after combat")
	eq(HB.Kit.IsParked(MinimapCluster), true, "parked after combat")
	eq(HybridMinimap.CircleMask.texture, "Interface\\Buttons\\WHITE8X8", "the indoor map square with it")
	eq(GetMinimapShape(), "SQUARE", "square from then on")
	W.combat = true
	MinimapCluster:UpdateMinimapConfig()
	eq(Minimap.mask, "Interface\\Buttons\\WHITE8X8", "the mask is put back in combat")
end)

test("while Edit Mode is open nothing moves; it does when Edit Mode closes", function()
	editMode(true)
	start()
	eq(Minimap:GetParent(), MinimapCluster, "waits for Edit Mode")
	MinimapCluster:UpdateMinimapConfig()
	eq(Minimap.mask, "round", "the game's mask stays while it waits")
	eq(GetMinimapShape, nil, "not square yet")
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	assert(taken(), "moved when Edit Mode closed")
	EditModeManagerFrame = nil
end)

test("clock and zone name: shown by their switches, the zone in the game's colours", function()
	W.zone, W.pvp, W.clock = "Stormwind City", "sanctuary", "21:05"
	start()
	local clock, zone = HB.Test.MinimapTexts()
	eq(clock.text.text, "21:05", "the game's clock text")
	eq(zone.text, "Stormwind City", "zone name")
	eq(table.concat(zone.textColor, ","), "0.41,0.8,0.94", "sanctuary colour")
	W.zone, W.pvp = "Duskwood", "contested"
	fire("ZONE_CHANGED_NEW_AREA")
	eq(zone.text, "Duskwood", "new zone")
	eq(table.concat(zone.textColor, ","), "1,0.7,0", "contested colour")
	HB.SetOption("mmClock", false)
	eq(clock:IsShown(), false, "clock off")
	HB.SetOption("mmZone", false)
	eq(zone:IsShown(), false, "zone off")
end)

test("unlock mode moves and resizes it; the place and size stay in the layout", function()
	start()
	HB.Unlock.Open()
	local el = HB.Test.UnlockMover("minimap").el
	HB.layout.minimapPos = { 100, 700 }
	el.apply()
	local p = HaploBoxMinimap.point
	eq(p[1] == "TOPLEFT" and p[4] == 100 and p[5] == 700, true, "placed at its corner")
	eq(HB.Profiles.InLayout("minimapPos"), true, "position in the layout")
	local resize = el.resize
	resize.start()
	resize.drag(40, -10)
	resize.stop()
	eq(HB.layout.minimapSize, 220, "bigger by the larger move")
	eq(HaploBoxMinimap.width, 220, "applied")
	resize.start()
	resize.drag(-40, 0)
	resize.stop()
	eq(HB.layout.minimapSize, 180, "a drag to the left shrinks it")
	resize.start()
	resize.drag(0, 30)
	resize.stop()
	eq(HB.layout.minimapSize, 150, "and a drag up")
	resize.start()
	resize.drag(-1000, 0)
	resize.stop()
	eq(HB.layout.minimapSize, 120, "never below the smallest size")
	resize.start()
	resize.drag(1000, 0)
	resize.stop()
	eq(HB.layout.minimapSize, 360, "never past the largest size")
	eq(HB.Profiles.CheckLayout("minimapSize", 9999), nil, "an imported size out of bounds is refused")
	HB.Unlock.Close()
end)
