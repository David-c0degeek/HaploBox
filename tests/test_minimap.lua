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
	eq(HaploBoxMinimap.height, 250 + 18, "default size, and the info row under the map")
	local strip = HB.Test.MinimapSystemButton("CharacterMicroButton"):GetParent()
	eq(HaploBoxMinimap.width, 250 + strip.width, "and the strip of system buttons beside the map")
	eq(Minimap.width, 246, "the map inside the border")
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
	eq(HB.layout.minimapSize, 290, "bigger by the larger move")
	eq(HaploBoxMinimap.height, 290 + 18, "applied")
	resize.start()
	resize.drag(-40, 0)
	resize.stop()
	eq(HB.layout.minimapSize, 250, "a drag to the left shrinks it")
	resize.start()
	resize.drag(0, 30)
	resize.stop()
	eq(HB.layout.minimapSize, 220, "and a drag up")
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
	eq(sys("ProfessionMicroButton").point[5], -2 - (b.width + 2), "the next one below it")
end)

-- the shown system buttons, in the game's order
test("system buttons: the view button swaps the Main and Follower view", function()
	start()
	local b = sys("View")
	eq(b:IsShown(), true, "shown")
	eq(HB.Profiles.IsMainView(), true, "the leader: the Main view")
	b.scripts.PostClick(b)
	eq(HB.Profiles.IsMainView(), false, "the Follower view")
end)

test("system buttons: the guild view button (off by default) opens HaploBox's guild view", function()
	start()
	eq(sys("GuildView"), nil, "off by default")
	HB.SetOption("mmSysGuildView", true)
	local b = sys("GuildView")
	eq(b:IsShown(), true, "shown when switched on")
	local toggled
	local real = HB.OwnWindows.Toggle
	HB.OwnWindows.Toggle = function(id) toggled = id end
	b.scripts.PostClick(b)
	HB.OwnWindows.Toggle = real
	eq(toggled, "guild", "its click toggles the guild view")
	eq(b.attrs.type, nil, "no game button is clicked")
end)

local function shownSys()
	local list = {}
	for _, n in ipairs({ "CharacterMicroButton", "ProfessionMicroButton", "SpellbookMicroButton", "TalentMicroButton",
		"LegacyMicroButton", "QuestLogMicroButton", "HousingMicroButton", "GuildMicroButton", "LFDMicroButton",
		"CollectionsMicroButton", "EJMicroButton", "HelpMicroButton", "StoreMicroButton", "MainMenuMicroButton" }) do
		local b = sys(n)
		if b and b:IsShown() then list[#list + 1] = b end
	end
	return list
end

test("system buttons: one column down the frame's whole height, smaller to fit", function()
	start({ modules = { minimap = true }, mmSysHelp = true, mmSysView = false })
	local list = shownSys()
	eq(#list > 10, true, "many buttons shown")
	for _, b in ipairs(list) do
		eq(b.point[4], 2, "one column")
		eq(-b.point[5] + b.height <= HaploBoxMinimap.height, true, "inside the frame: " .. b.point[5])
	end
	eq(list[1].width, 18, "full size at the default size")
	HB.layout.minimapSize = 210
	HB.UpdateMinimap()
	list = shownSys()
	for _, b in ipairs(list) do eq(b.point[4], 2, "still one column on a smaller map") end
	eq(list[1].width >= 14 and list[1].width < 18, true, "smaller to fit: " .. list[1].width)
end)

test("system buttons: the game menu opens and closes the game's menu, out of combat", function()
	start()
	GameMenuFrame = CreateFrame("Frame", "GameMenuFrame")
	GameMenuFrame:Hide()
	ShowUIPanel = function(f) f:Show() end
	HideUIPanel = function(f) f:Hide() end
	local b = sys("MainMenuMicroButton")
	eq(b.attrs.type, nil, "no secure action: the game's button opens only under the mouse")
	b.scripts.PostClick(b)
	eq(GameMenuFrame:IsShown(), true, "opened")
	b.scripts.PostClick(b)
	eq(GameMenuFrame:IsShown(), false, "closed")
	W.combat = true
	b.scripts.PostClick(b)
	eq(GameMenuFrame:IsShown(), false, "not in combat")
	W.combat = false
	GameMenuFrame, ShowUIPanel, HideUIPanel = nil, nil, nil
end)

test("system buttons: a button the game does not offer stays away; each has its own switch", function()
	HelpMicroButton = nil
	start({ modules = { minimap = true }, mmSysSpellbook = false, mmSysStore = true, mmSysHelp = true })
	eq(sys("HelpMicroButton"), nil, "not offered by the game: none")
	eq(sys("SpellbookMicroButton"), nil, "switched off: none")
	eq(sys("StoreMicroButton"), nil, "not offered here even when switched on")
	eq(sys("TalentMicroButton").point[5], -2 - 2 * (sys("TalentMicroButton").width + 2), "the third shown sits third")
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
	local list = shownSys()
	local second
	for _, b in ipairs(list) do
		eq(-b.point[5] + b.height <= HaploBoxMinimap.height, true, "inside the frame")
		if b.point[4] == 22 and not second then second = b end
	end
	eq(second ~= nil and second.point[5] == -2, true, "a second column from the top")
	eq(list[1].width, 18, "full size")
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
	start({ modules = { minimap = true }, mmSysView = false })
	eq(HaploBoxMinimap.point[1] .. HaploBoxMinimap.point[4], "TOPRIGHT-16", "default: by the screen's top right")
	HB.layout.minimapSize = 120
	HB.UpdateMinimap()
	local b = sys("MainMenuMicroButton")
	eq(b.point[4], 22, "two columns beside a small map")
	local strip = b:GetParent()
	eq(strip.width, 2 * 20 + 2, "the strip as wide as its columns")
	eq(HaploBoxMinimap.width, 120 + strip.width, "inside the frame")
	HB.SetOption("mmSystem", false)
	eq(strip:IsShown(), false, "no buttons: no strip")
	eq(HaploBoxMinimap.width, 120, "the frame just the map")
end)

-- ---------------------------------------------------------------- the info row
local function info(key) return HB.Test.MinimapInfo(key).text.text end

test("the info row: bag space, gold, durability, frame rate and latency under the map", function()
	W.money = 1234567
	W.fps, W.worldMs = 59.6, 87
	W.durability = { [1] = { 30, 60 }, [5] = { 90, 100 }, [16] = { 10, 100 } }
	local free, total = 26, 76
	local bagSpace = HB.BagSpace
	HB.BagSpace = function() return free, total end
	start()
	assert(info("mmInfoBags"):find("26/76", 1, true), "free and total bag slots: " .. info("mmInfoBags"))
	eq(info("mmInfoGold"), HB.FormatMoney(1234567), "all coins by default")
	assert(info("mmInfoDurability"):find("|cffff202010%|r", 1, true), "the most worn item, red under 25%: " .. info("mmInfoDurability"))
	eq(info("mmInfoFps"), "60fps", "frame rate")
	eq(info("mmInfoLatency"), "87ms", "world latency")
	local row = HB.Test.MinimapInfo("mmInfoBags"):GetParent()
	eq(row.point[1] .. row.point[3], "BOTTOMLEFTBOTTOMLEFT", "at the bottom of the frame")
	free = 3
	fire("BAG_UPDATE_DELAYED")
	assert(info("mmInfoBags"):find("3/76", 1, true), "bags repainted on their event")
	W.money = 5
	fire("PLAYER_MONEY")
	eq(info("mmInfoGold"), HB.FormatMoney(5, true), "gold repainted on its event")
	W.durability = { [1] = { 40, 100 } }
	fire("UPDATE_INVENTORY_DURABILITY")
	assert(info("mmInfoDurability"):find("|cffffd00040%|r", 1, true), "yellow under 50%")
	W.durability = {}
	fire("UPDATE_INVENTORY_DURABILITY")
	eq(info("mmInfoDurability"):sub(-2), " -", "nothing that wears: a dash")
	W.worldMs = 120
	local over = (HB.Test.MinimapTexts()):GetParent()
	over.scripts.OnUpdate(over, 1)
	eq(info("mmInfoLatency"), "120ms", "latency refreshed by the tick")
	W.fps, W.worldMs, W.durability, W.money = nil, nil, nil, nil
	HB.BagSpace = bagSpace
end)

test("the info row: each item has its own switch; all off and the row goes", function()
	start()
	HB.SetOption("mmInfoGold", false)
	eq(HB.Test.MinimapInfo("mmInfoGold"):IsShown(), false, "gold off")
	for _, k in ipairs({ "mmInfoBags", "mmInfoDurability", "mmInfoFps", "mmInfoLatency" }) do HB.SetOption(k, false) end
	eq(HB.Test.MinimapInfo("mmInfoBags"):GetParent():IsShown(), false, "the row hidden")
	eq(HaploBoxMinimap.height, 250, "the frame just the map")
end)

test("the info row: a click on bags opens the bags; durability opens nothing", function()
	start()
	local bags = 0
	ToggleAllBags = function() bags = bags + 1 end
	local cell = HB.Test.MinimapInfo("mmInfoBags")
	cell.scripts.OnClick(cell)
	eq(bags, 1, "bags opened")
	cell = HB.Test.MinimapInfo("mmInfoDurability")
	eq(cell.scripts.OnClick, nil, "no click: the character window is never opened from add-on code")
	ToggleAllBags = nil
end)

-- text as wide as the shipped font draws it at 11 px: about 6 px a character, 3 a space,
-- an icon its given size (a coin the font's height, 11)
local function textWidth(s)
	local icons = 0
	s = s:gsub("|T[^|]-:(%d+):%d+:0:0|t", function(n) icons = icons + tonumber(n) return "" end)
	s = s:gsub("|T.-|t", function() icons = icons + 11 return "" end):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local spaces = select(2, s:gsub(" ", ""))
	return (#s - spaces) * 6 + spaces * 3 + icons
end

-- every shown item: its text fits its cell, and its cell lies inside the row's lines
local function rowFits(what, cut)
	local row = HB.Test.MinimapInfo("mmInfoBags"):GetParent()
	local lines = row.height / 18
	for _, k in ipairs({ "mmInfoBags", "mmInfoGold", "mmInfoDurability", "mmInfoFps", "mmInfoLatency" }) do
		local c = HB.Test.MinimapInfo(k)
		if c:IsShown() then
			local p = c.point
			if not cut then eq(textWidth(c.text.text) <= c.width, true, what .. ": " .. k .. " text fits its cell") end
			eq(p[2] == row and p[4] >= 0 and p[4] + c.width <= row.width + 0.001 and -p[5] + 18 <= lines * 18, true,
				what .. ": " .. k .. " cell inside the row " .. p[4] .. "+" .. c.width .. " of " .. row.width)
		end
	end
	return lines
end

test("the info row: every item legible at the default and the smallest map, a second line when needed", function()
	W.textWidth = textWidth
	W.durability = { [1] = { 87, 100 } }
	local free = 26
	local bagSpace = HB.BagSpace
	HB.BagSpace = function() return free, 76 end
	start()
	local wide = rowFits("default size")
	eq(wide, 1, "one line at the default size")
	eq(HaploBoxMinimap.height, 250 + wide * 18, "the frame holds every line")
	HB.layout.minimapSize = 120
	HB.UpdateMinimap()
	local lines = rowFits("smallest map")
	eq(lines > wide, true, "more lines on the smallest map")
	eq(HaploBoxMinimap.height, 120 + lines * 18, "the frame holds every line")
	HB.layout.minimapSize = nil
	HB.UpdateMinimap()
	W.money = 123456789012
	free = 1234
	fire("PLAYER_MONEY")
	lines = rowFits("wider values after an event")
	eq(HaploBoxMinimap.height, 250 + lines * 18, "the frame follows the row's lines")
	W.textWidth, W.durability, W.money = nil, nil, nil
	HB.BagSpace = bagSpace
end)

test("the info row: a value that needs another line in combat waits, inside the row, for combat's end", function()
	W.textWidth = textWidth
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 640, 480
	W.money = 5
	start({ minimapPos = { 300, 300 }, minimapSize = 200 })
	local lines = rowFits("before combat")
	local before = HaploBoxMinimap.height
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	W.money = 123456789012345
	fire("PLAYER_MONEY")
	eq(HaploBoxMinimap.height, before, "the frame keeps its size in combat")
	rowFits("in combat", true)
	eq(HB.Test.MinimapInfo("mmInfoBags"):GetParent().height, lines * 18, "the row keeps its lines")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	local after = rowFits("after combat")
	eq(after > lines, true, "another line after combat")
	eq(HaploBoxMinimap.height, 200 + after * 18, "the frame holds it")
	local _, b = HB.Unlock.RectOf(HaploBoxMinimap)
	eq(b >= 0, true, "still on screen at the bottom: " .. b)
	eq(HB.layout.minimapPos[2], 300, "the saved corner kept")
	UIParent.width, UIParent.height = width, height
	W.textWidth, W.money = nil, nil
end)

test("a saved corner too low for the frame: shown higher, the saved corner kept", function()
	start({ minimapPos = { 300, 100 } })
	local _, b = HB.Unlock.RectOf(HaploBoxMinimap)
	eq(b >= 0, true, "inside the screen's bottom: " .. b)
	eq(HB.layout.minimapPos[2], 100, "the saved corner kept")
end)

test("the info row: frame rate and latency keep their room, so a third digit does not move the row", function()
	W.textWidth = textWidth
	W.fps, W.worldMs = 9, 8
	start()
	local fps = HB.Test.MinimapInfo("mmInfoFps")
	local lines, x, w = HB.Test.MinimapInfo("mmInfoBags"):GetParent().height, fps.point[4], fps.width
	W.fps, W.worldMs = 159, 120
	local over = (HB.Test.MinimapTexts()):GetParent()
	over.scripts.OnUpdate(over, 1)
	eq(HB.Test.MinimapInfo("mmInfoBags"):GetParent().height, lines, "the same lines")
	eq(fps.point[4] .. "," .. fps.width, x .. "," .. w, "the frame rate's cell where it was")
	eq(lines, 18, "one line at the default size")
	W.textWidth, W.fps, W.worldMs = nil, nil, nil
end)

test("the info row: which coins the gold shows is a choice", function()
	W.money = 1234567
	start()
	local gold = HB.Test.MinimapInfo("mmInfoGold").text
	eq(select(2, gold.text:gsub("|T", "")), 3, "gold, silver and copper by default")
	HB.SetOption("mmInfoCoins", "gold and silver")
	eq(select(2, gold.text:gsub("|T", "")), 2, "gold and silver")
	W.money = 4512
	fire("PLAYER_MONEY")
	eq(select(2, gold.text:gsub("|T", "")), 1, "gold and silver, under a gold: silver only")
	assert(gold.text:find("^45"), "45 silver: " .. gold.text)
	W.money = 1234567
	fire("PLAYER_MONEY")
	HB.SetOption("mmInfoCoins", "gold")
	eq(gold.text, HB.FormatMoney(1230000, true), "gold only")
	W.money = 4512
	fire("PLAYER_MONEY")
	eq(select(2, gold.text:gsub("|T", "")), 1, "under a gold: the largest coin there is")
	assert(gold.text:find("^45"), "45 silver: " .. gold.text)
	W.money = nil
end)

-- ---------------------------------------------------------------- gatherer map
-- Elya (healer), in the Follower view unless main
local function startGather(db, main, opts)
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1600, 900)
	Minimap.mouseOn, Minimap.wheelOn, Minimap.strata = true, true, "LOW"
	Minimap.IsMouseEnabled = function(self) return self.mouseOn end
	Minimap.EnableMouse = function(self, v) self.mouseOn = v end
	Minimap.IsMouseWheelEnabled = function(self) return self.wheelOn end
	Minimap.EnableMouseWheel = function(self, v) self.wheelOn = v end
	Minimap.GetFrameStrata = function(self) return self.strata end
	Minimap.SetFrameStrata = function(self, s) self.strata = s end
	-- the game's zoom buttons and area take the mouse; another child does not
	local function child(mouse)
		local c = { mouse = mouse }
		c.IsMouseEnabled = function(self) return self.mouse end
		c.EnableMouse = function(self, v) self.mouse = v end
		return c
	end
	W.mapChildren = { child(true), child(true), child(false) }
	Minimap.GetChildren = function() return unpack(W.mapChildren) end
	db = db or {}
	db.modules = { minimap = true }
	W.combat = opts and opts.combat
	login(db, standardTeam("Haplo"))
	if main then setMainView(true) end   -- Elya follows: the Follower view at first
end
-- the view button (in combat it waits for the end of combat)
local function viewTo(main) setMainView(main) end
local function doneGather() UIParent.width, UIParent.height = nil, nil W.me = nil end

local function big()
	return HB.Test.Gathering() and Minimap:GetParent() == UIParent and Minimap.width == 720
		and Minimap.alpha == 0.5 and Minimap.mouseOn == false and Minimap.wheelOn == false
		and Minimap.strata == "BACKGROUND" and HaploBoxMinimap.shown == false
		and not W.mapChildren[1].mouse and not W.mapChildren[2].mouse and not W.mapChildren[3].mouse
end
local function normal()
	return not HB.Test.Gathering() and taken() and (Minimap.alpha or 1) == 1 and Minimap.mouseOn == true
		and Minimap.wheelOn == true and Minimap.strata == "LOW" and HaploBoxMinimap.shown ~= false
		and W.mapChildren[1].mouse and W.mapChildren[2].mouse and not W.mapChildren[3].mouse
end

test("gatherer map: off by default; always on the Follower view, see-through and click-through", function()
	startGather({})
	eq(HB.Test.Gathering(), false, "off by default")
	HB.SetOption("mmGather", "always")
	eq(big(), true, "big on the Follower view")
	HB.SetOption("mmGather", "off")
	eq(normal(), true, "the normal minimap back, its own mouse, wheel and layer")
	doneGather()
end)

test("gatherer map: never on the Main view; a swap either way follows", function()
	startGather({ mmGather = "always" }, true)
	eq(normal(), true, "Main view: normal")
	viewTo(false)
	eq(big(), true, "Follower view: big")
	viewTo(true)
	eq(normal(), true, "main again: normal")
	doneGather()
end)

test("gatherer map: a swap to the Main view in combat goes back right after combat", function()
	startGather({ mmGather = "always" })
	eq(big(), true, "big")
	W.combat = true
	viewTo(true)
	eq(HB.Test.Gathering(), true, "the client blocks it in combat: waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(normal(), true, "after combat: normal")
	W.combat = true
	viewTo(false)
	eq(HB.Test.Gathering(), false, "and going big waits too")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(big(), true, "after combat: big")
	doneGather()
end)

test("gatherer map: with its key, the key shows and hides it; the key does nothing on the Main view", function()
	startGather({ mmGather = "key" })
	eq(HB.Test.Gathering(), false, "hidden until the key")
	HB.ToggleGatherMap()
	eq(big(), true, "the key shows it")
	HB.ToggleGatherMap()
	eq(normal(), true, "and hides it")
	HB.ToggleGatherMap()
	viewTo(true)
	eq(normal(), true, "Main view: never")
	viewTo(false)
	HB.ToggleGatherMap()   -- hidden on the Follower view
	viewTo(true)
	HB.ToggleGatherMap()   -- pressed on the Main view: ignored
	viewTo(false)
	eq(normal(), true, "a press on the Main view does not wait for the next Follower view")
	doneGather()
end)

test("gatherer map: size and see-through settings", function()
	startGather({ mmGather = "always", mmGatherSize = "1", mmGatherAlpha = "0.3" })
	eq(Minimap.width, 900, "the screen height")
	eq(Minimap.alpha, 0.3, "faint")
	doneGather()
end)

test("gatherer map: the key does nothing while the minimap part is off", function()
	start({ modules = {}, mmGather = "key" })
	HB.ToggleGatherMap()
	eq(Minimap:GetParent(), MinimapCluster, "left alone")
end)

test("a client without the game's minimap frame: the part makes nothing and its settings do nothing", function()
	local cluster = MinimapCluster
	MinimapCluster = nil
	start({ debug = true, modules = { minimap = true } })
	W.printed = {}
	eq(HB.SetOption("mmClock", false), false, "the setting is saved")
	local errors = 0
	for _, l in ipairs(W.printed) do if tostring(l):find("SettingChanged") then errors = errors + 1 end end
	eq(errors, 0, "no setting hook runs without the minimap")
	eq(HaploBoxMinimap, nil, "nothing made")
	MinimapCluster = cluster
end)
