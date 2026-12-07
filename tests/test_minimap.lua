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

test("on: the minimap is square in the HaploBox frame, the game's frame parked, its buttons round it", function()
	start()
	assert(taken(), "square minimap in the HaploBox frame")
	eq(HaploBoxMinimap.height, 196, "default size")
	eq(HaploBoxMinimap.width, 196 + 42, "and the strip of system buttons (two columns of 20) beside the map")
	eq(Minimap.width, 192, "the map inside the border")
	eq(Minimap.point[1] .. Minimap.point[3], "TOPLEFTTOPLEFT", "the map on the frame's left, the strip on its right")
	local t = MinimapCluster.Tracking.point
	eq(t[1] .. t[3], "TOPRIGHTTOPLEFT", "tracking outside the left edge")
	eq(t[2], HaploBoxMinimap, "of the HaploBox frame")
	eq(GameTimeFrame.point[2], MinimapCluster.Tracking, "the calendar below it")
	eq(AddonCompartmentFrame.point[2], GameTimeFrame, "the addon compartment below that")
	eq(MinimapCluster.IndicatorFrame.point[2], Minimap, "mail in the map's corner")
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

test("coordinates: where the player stands on the zone's map, blank where the game gives none", function()
	W.map = { id = 1429, x = 0.4567, y = 0.123 }
	start()
	local _, _, coords = HB.Test.MinimapTexts()
	eq(coords.text, "45, 12", "x and y in hundredths")
	W.map = nil
	HB.UpdateMinimap()
	eq(coords.text, "", "no position: blank")
	HB.SetOption("mmCoords", false)
	eq(coords:IsShown(), false, "switched off")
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
	eq(HB.layout.minimapSize, 236, "bigger by the larger move")
	eq(HaploBoxMinimap.height, 236, "applied")
	resize.start()
	resize.drag(-40, 0)
	resize.stop()
	eq(HB.layout.minimapSize, 196, "a drag to the left shrinks it")
	resize.start()
	resize.drag(0, 30)
	resize.stop()
	eq(HB.layout.minimapSize, 166, "and a drag up")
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

-- ---------------------------------------------------------------- system buttons
local function sys(name) return HB.Test.MinimapSystemButton(name) end

test("system buttons: one per button the game offers, each clicking the game's own, the micro menu put away", function()
	start()
	local b = sys("CharacterMicroButton")
	eq(b:IsShown(), true, "character button shown")
	eq(b.attrs.type, "macro", "a secure macro")
	eq(b.attrs.macrotext, "/click CharacterMicroButton", "that clicks the game's own button")
	eq(b.scripts.OnClick, nil, "no HaploBox code runs on the click")
	eq(b.normalTex.texture, "Interface\\AddOns\\HaploBox\\Media\\system-character", "HaploBox's own icon")
	eq(sys("StoreMicroButton"), nil, "the shop is off by default")
	eq(sys("HelpMicroButton"), nil, "and so is help")
	eq(HB.Kit.IsParked(MicroMenuContainer), true, "the game's micro menu put away")
	eq(b.point[4] .. "," .. b.point[5], "2,-2", "the first at the strip's top")
	eq(sys("ProfessionMicroButton").point[5], -22, "the next one below it")
end)

test("system buttons: a button the game does not offer stays away; each has its own switch", function()
	HelpMicroButton = nil
	start({ modules = { minimap = true }, mmSysSpellbook = false, mmSysStore = true, mmSysHelp = true })
	eq(sys("HelpMicroButton"), nil, "not offered by the game: none")
	eq(sys("SpellbookMicroButton"), nil, "switched off: none")
	eq(sys("StoreMicroButton"), nil, "not offered here even when switched on")
	eq(sys("TalentMicroButton").point[5], -42, "the third shown sits third")
	HB.SetOption("mmSysTalent", false)
	eq(sys("TalentMicroButton"):IsShown(), false, "switched off later: hidden")
end)

test("system buttons off: none shown and the game's micro menu is back", function()
	start()
	HB.SetOption("mmSystem", false)
	eq(sys("CharacterMicroButton"):IsShown(), false, "hidden")
	eq(HB.Kit.IsParked(MicroMenuContainer), false, "the game's micro menu back")
end)

test("system buttons wrap into another column beside a small map", function()
	start()
	HB.layout.minimapSize = 120
	HB.UpdateMinimap()
	local p = sys("QuestLogMicroButton").point   -- the sixth: 5 fit beside a 120 map
	eq(p[4], 22, "second column")
	eq(p[5], -2, "at the top")
end)

test("in combat the secure buttons wait, and a profile change does not move the frame", function()
	start(nil, { combat = true })
	eq(sys("CharacterMicroButton"), nil, "no secure buttons made in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(sys("CharacterMicroButton"):IsShown(), true, "made after combat")
	local before = HaploBoxMinimap.point
	W.combat = true
	HB.layout.minimapPos = { 50, 600 }
	HB.Notify("ProfileChanged")
	eq(HaploBoxMinimap.point, before, "not moved in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxMinimap.point[4], 50, "moved after combat")
end)

test("in a vehicle with HaploBox's bars the micro menu still shows, and is put away again after", function()
	for _, n in ipairs({ "MainActionBar", "OverrideActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
		"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar" }) do
		local f = CreateFrame("Frame", n, UIParent)
		f.button = CreateFrame("CheckButton", n .. "Button1", f)
	end
	function MicroMenu:OverrideMicroMenuPosition(parent) self:SetParent(parent) end
	function MicroMenu:ResetMicroMenuPosition() self:SetParent(MicroMenuContainer) end
	start({ modules = { minimap = true, actionbars = true } })
	eq(HB.Kit.IsParked(MicroMenuContainer), true, "micro menu put away")
	MicroMenu:OverrideMicroMenuPosition(OverrideActionBar)
	eq(MicroMenu:GetParent(), UIParent, "in the vehicle: on screen, lifted off the put-away vehicle bar")
	eq(sys("CharacterMicroButton"):IsShown(), true, "the minimap's buttons stay")
	MicroMenu:ResetMicroMenuPosition()
	eq(MicroMenu:GetParent(), MicroMenuContainer, "out of the vehicle: back in the put-away menu")
	eq(HB.Kit.IsParked(MicroMenuContainer), true, "still put away")
end)

test("the tracking, calendar and addon buttons stay on screen beside the frame at either screen edge", function()
	start()
	HB.Unlock.Open()
	local el = HB.Test.UnlockMover("minimap").el
	HB.layout.minimapPos = { 0, 700 }
	el.apply()
	local t = MinimapCluster.Tracking.point
	eq(t[1] .. t[3], "TOPLEFTTOPRIGHT", "at the screen's left edge: outside the right edge")
	eq(GameTimeFrame.point[1] .. GameTimeFrame.point[3], "TOPLEFTBOTTOMLEFT", "the calendar below it")
	HB.layout.minimapPos = nil
	el.apply()
	t = MinimapCluster.Tracking.point
	eq(t[1] .. t[3], "TOPRIGHTTOPLEFT", "by the screen's right edge: outside the left edge")
	HB.Unlock.Close()
end)

test("the strip holds every column of buttons, and goes with the buttons off", function()
	start()
	eq(HaploBoxMinimap.point[1] .. HaploBoxMinimap.point[4], "TOPRIGHT-16", "default: by the screen's top right")
	HB.layout.minimapSize = 120
	HB.UpdateMinimap()
	local b = sys("MainMenuMicroButton")
	eq(b.point[4], 42, "three columns beside a small map")
	local strip = b:GetParent()
	eq(strip.width, 3 * 20 + 2, "the strip as wide as its columns")
	eq(HaploBoxMinimap.width, 120 + strip.width, "inside the frame")
	HB.SetOption("mmSystem", false)
	eq(strip:IsShown(), false, "no buttons: no strip")
	eq(HaploBoxMinimap.width, 120, "the frame just the map")
end)
