-- The main-window minimap: the game's own minimap, square, in a HaploBox frame with the
-- clock at its top left, the zone name at its top centre and the player's coordinates at
-- its bottom; a strip of system buttons (character, spellbook, game menu...) down its
-- right side; a row under the map with bag space, gold, durability, frame rate and
-- latency; the game's tracking, calendar and addon-compartment buttons outside its
-- left edge and its mail icon in the map's bottom right corner. While the part
-- is on, the game's minimap frame (MinimapCluster, an Edit Mode frame) is parked under a
-- hidden frame, and so is its micro menu while the system buttons are on. Moves wait
-- until combat ends and Edit Mode is closed. Switched off, the game's minimap is back
-- after /reload.
local HB = HaploBox
local Kit = HB.Kit

-- the game's micro buttons, in its order, each with its own switch (key) and default
-- blizzard: minimap-system-buttons
local SYSTEM = {
	{ "CharacterMicroButton", "Character" }, { "ProfessionMicroButton", "Professions" },
	{ "SpellbookMicroButton", "Spellbook" }, { "TalentMicroButton", "Talents" },
	{ "LegacyMicroButton", "Legacy" }, { "QuestLogMicroButton", "Quest log" },
	{ "HousingMicroButton", "Housing" }, { "GuildMicroButton", "Guild and communities" },
	{ "GuildView", "Guild view", run = function() HB.OwnWindows.Toggle("guild") end, off = true,
		icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
		help = "HaploBox's guild view (with its own window part on): the roster, beside the game's guild and communities window." },
	{ "LFDMicroButton", "Group finder" }, { "CollectionsMicroButton", "Collections" },
	{ "EJMicroButton", "Adventure guide" }, { "HelpMicroButton", "Help", off = true },
	{ "StoreMicroButton", "Shop", off = true },
	{ "BagBar", "Bag bar", toggle = true, help = "Shows or hides HaploBox's bag bar (with the Bag window part and its bag bar on)." },
	{ "View", "Main view / Follower view", run = function() HB.ToggleMainView() end, icon = "Interface\\AddOns\\HaploBox\\Media\\crown.tga",
		help = "Swaps this character between the Main view and the Follower view: its profile and layout." },
	{ "MainMenuMicroButton", "Game menu", own = true },
}
-- the row under the map: each item its own switch; text() is what it shows
local INFO = {
	{ key = "mmInfoBags", label = "Free bag slots", icon = "Interface\\Buttons\\Button-Backpack-Up",
		help = "Free and total slots of your general bags; a click opens your bags." },
	{ key = "mmInfoGold", label = "Gold", help = "The money you carry; a click opens your bags." },
	{ key = "mmInfoDurability", label = "Durability", icon = "Interface\\Icons\\Trade_BlackSmithing",
		help = "Your most worn equipped item, yellow under 50% and red under 25%; a click opens your character." },
	{ key = "mmInfoFps", label = "Frame rate", reserve = "999fps", help = "Frames per second." },
	{ key = "mmInfoLatency", label = "Latency", reserve = "999ms", help = "Your connection's delay to the world server; the tooltip shows home and world." },
}
local defaults = { mmClock = true, mmZone = true, mmCoords = true, mmSystem = true }
for _, i in ipairs(INFO) do defaults[i.key] = true end
defaults.mmInfoCoins = "gold, silver, copper"
local options = {
	{ "mmClock", "toggle", "Clock on the minimap",
		help = "Top left. Local or server time and 24-hour as the game's clock settings say; a click opens the clock window with the alarm and stopwatch (HaploBox's while its own clock window is on; Shift-click: the game's)." },
	{ "mmZone", "toggle", "Zone name on the minimap",
		help = "Top centre, in the game's colour for the zone: friendly, contested, hostile or sanctuary." },
	{ "mmCoords", "toggle", "Coordinates on the minimap",
		help = "Bottom centre: where you stand on the zone's map, as the world map counts it. Blank where the game gives no position (most instances)." },
	{ "mmSystem", "toggle", "System buttons beside the minimap",
		help = "A strip down its right side, in place of the game's micro menu (put away while this is on). Each clicks the game's own button, so it works as the game's does; which ones show is below." },
}
for _, i in ipairs(INFO) do
	options[#options + 1] = { i.key, "toggle", i.label .. " under the minimap", help = i.help }
	if i.key == "mmInfoGold" then
		options[#options + 1] = { "mmInfoCoins", "cycle", "Coins shown under the minimap",
			choices = { "gold, silver, copper", "gold and silver", "gold" },
			help = "Which coins the gold under the minimap shows (less money than one of them shows the next smaller)." }
	end
end
defaults.mmGather, defaults.mmGatherSize, defaults.mmGatherAlpha = "off", "0.8", "0.5"
options[#options + 1] = { "mmGather", "cycle", "Gatherer map (not in the Main view)", choices = { "off", "key", "always" },
	text = { off = "off", key = "with its key", always = "always" },
	help = "In the Follower view, the minimap fills the screen, see-through and click-through, with the game's tracking (herbs, ore). With its key: Esc > Options > Keybindings > AddOns > Gatherer map. The Main view always keeps the normal minimap." }
options[#options + 1] = { "mmGatherSize", "cycle", "Gatherer map size", choices = { "0.6", "0.8", "1" },
	text = { ["0.6"] = "60% of the screen height", ["0.8"] = "80%", ["1"] = "the screen height" } }
options[#options + 1] = { "mmGatherAlpha", "cycle", "Gatherer map see-through", choices = { "0.3", "0.5", "0.7" },
	text = { ["0.3"] = "faint", ["0.5"] = "half", ["0.7"] = "strong" } }
for _, s in ipairs(SYSTEM) do
	local short = s[1]:gsub("MicroButton$", "")
	s.key = "mmSys" .. short
	s.icon = s.icon or "Interface\\AddOns\\HaploBox\\Media\\system-" .. short:lower()
	defaults[s.key] = not s.off
	options[#options + 1] = { s.key, "toggle", s[2] .. " button", help = s.help or "With the system buttons on; a button the game does not offer stays away." }
end

local M = HB.NewModule("minimap", {
	title = "Minimap",
	help = "A square minimap with clock, zone, coordinates, system buttons and an info row.",
	default = false,
	defaults = defaults,
	options = { screen = options },
})

local SQUARE = "Interface\\Buttons\\WHITE8X8"
local SIZE = 250   -- the default: the info row in one line, the system buttons in one column at full size
local BOUNDS = HB.Profiles.MINIMAP
local INSET = 2   -- the border round the map
local NORMAL = { 1, 0.82, 0 }
-- the game's own zone colours
local ZONE_COLOR = {
	sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, friendly = { 0.1, 1, 0.1 },
	hostile = { 1, 0.1, 0.1 }, contested = { 1, 0.7, 0 },
}

local BUTTON, MIN_BUTTON, GAP = 18, 14, 2   -- a system button (largest, smallest) and the space round it
local EDGE = 16   -- the default place's distance from the screen's top right
local TICK = 0.5   -- seconds between clock, coordinate, frame rate and latency updates
local ROW, CELL_PAD = 18, 2   -- a line of the row under the map; the room round each item's text

local holder, clock, zone, coords, system, info
local edges = {}   -- the frame's outer left and right edges, the buttons beside it included
local sysButtons = {}   -- the game's button name -> its HaploBox button
local owned = false   -- the map is in the HaploBox frame (until then the game's stays as it is)
local sizing   -- unlock mode's resize in progress

local function size() return HB.layout.minimapSize or SIZE end

-- the square mask, also over the round ones the game puts back (its own re-layout of the
-- minimap frame, and the map it draws in some indoor zones)
-- blizzard: minimap-frame
local function mask()
	Minimap:SetMaskTexture(SQUARE)
	local hybrid = _G.HybridMinimap
	if hybrid and hybrid.CircleMask then hybrid.CircleMask:SetTexture(SQUARE) end
end

local function seat(f, point, relativeTo, relativePoint, x, y)
	if not f then return end
	f:SetParent(holder)
	f:ClearAllPoints()
	f:SetPoint(point, relativeTo, relativePoint, x, y)
	f:SetFrameLevel(Minimap:GetFrameLevel() + 5)
end

-- A secure button that runs "/click" on the game's own button: the game's button runs as
-- if clicked, so no HaploBox code opens a panel (the secure "click" action refuses the
-- game's micro buttons).
-- blizzard: minimap-system-buttons
local function sysButton(s)
	if sysButtons[s[1]] then return sysButtons[s[1]] end
	local game = not (s.toggle or s.run) and _G[s[1]] or nil
	local b = CreateFrame("Button", nil, system, "SecureActionButtonTemplate")
	b:SetSize(BUTTON, BUTTON)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("useOnKeyDown", false)
	if s.own then
		-- the game's game-menu button opens only with the mouse over it, so this one opens
		-- the menu as it does (out of combat; Esc opens it in combat)
		b:SetScript("PostClick", function()
			if InCombatLockdown() or not GameMenuFrame then return end
			if GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) else ShowUIPanel(GameMenuFrame) end
		end)
	elseif s.toggle then
		b:SetScript("PostClick", function() if HB.ToggleBagBar then HB.ToggleBagBar() end end)
	elseif s.run then
		b:SetScript("PostClick", s.run)
	else
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/click " .. s[1])
	end
	b:SetNormalTexture(s.icon)
	b:GetNormalTexture():SetVertexColor(0.8, 0.8, 0.8)
	b:SetHighlightTexture(s.icon, "ADD")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(game and game.tooltipText or s[2])
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	sysButtons[s[1]] = b
	return b
end

-- the shown buttons in one column down the strip (the frame's height: the map and the row
-- under it), smaller to fit, down to MIN_BUTTON; below that full size in more columns. The
-- game's micro menu put away while they are on (out of combat, Edit Mode closed).
-- Returns the strip's width.
-- blizzard: minimap-system-buttons
local function layoutSystem(height)
	local on = HB.db.mmSystem == true
	local shown = {}
	for _, s in ipairs(SYSTEM) do
		local game = _G[s[1]]
		-- the game gives a button a layoutIndex when it offers it on this character; the
		-- bag bar's button shows while the Bag window part runs its bag bar
		local offered = s.run or (s.toggle and HB.BagBarOn and HB.BagBarOn()) or (not s.toggle and game and game.layoutIndex)
		if on and HB.db[s.key] and offered then
			shown[#shown + 1] = sysButton(s)
		elseif sysButtons[s[1]] then
			sysButtons[s[1]]:Hide()
		end
	end
	local n = #shown
	local button = math.min(BUTTON, math.floor((height - GAP) / math.max(1, n)) - GAP)
	local perColumn = n
	if button < MIN_BUTTON then
		button = BUTTON
		perColumn = math.max(1, math.floor((height - GAP) / (BUTTON + GAP)))
	end
	for i, b in ipairs(shown) do
		b:SetSize(button, button)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", system, "TOPLEFT", GAP + math.floor((i - 1) / perColumn) * (button + GAP), -GAP - ((i - 1) % perColumn) * (button + GAP))
		b:Show()
	end
	Kit.ParkBlizzard(_G.MicroMenuContainer, function() return HB.db.mmSystem == true end)
	return n > 0 and math.ceil(n / perColumn) * (button + GAP) + GAP or 0
end

local function icon(path) return path and "|T" .. path .. ":12:12:0:0|t " or "" end

-- the most worn equipped item's durability in percent; nil with nothing that wears
local function durability()
	if not GetInventoryItemDurability then return nil end
	local low
	for slot = 1, 19 do
		local cur, max = GetInventoryItemDurability(slot)
		if cur and max and max > 0 then low = math.min(low or 100, cur / max * 100) end
	end
	return low
end

INFO[1].text = function()
	local free, total = HB.BagSpace()
	return free and (free .. "/" .. total) or "?"
end
local COINS = { gold = 1, ["gold and silver"] = 2 }   -- else all three
INFO[2].text = function() return HB.FormatMoney(GetMoney and GetMoney(), false, COINS[HB.db.mmInfoCoins]) end
INFO[3].text = function()
	local d = durability()
	if not d then return "-" end
	local colour = d < 25 and "|cffff2020" or d < 50 and "|cffffd000" or "|cffffffff"
	return colour .. math.floor(d) .. "%|r"
end
INFO[4].text = function() return math.floor((GetFramerate and GetFramerate() or 0) + 0.5) .. "fps" end
INFO[5].text = function()
	local _, _, home, world = GetNetStats()
	return (world or home or 0) .. "ms"
end

local LIVE = { mmInfoFps = true, mmInfoLatency = true }   -- the items the tick refreshes
local infoLines = 0   -- the row's lines as the frame was last sized

-- the shown items in order, each as wide as its text, packed into lines as many as the
-- map's width needs: { { cell, w }, ..., used = width } per line
local function packInfo()
	local width = info:GetWidth() or 0
	local lines, line, used = {}, nil, 0
	for _, i in ipairs(INFO) do
		local cell = i.cell
		if cell:IsShown() then
			local w = math.min(width, math.max(cell.least or 0, (cell.text:GetStringWidth() or 0) + CELL_PAD))
			if not line or used + w > width then
				line, used = {}, 0
				lines[#lines + 1] = line
			end
			line[#line + 1] = { cell, w }
			used = used + w
			line.used = used
		end
	end
	return lines
end

-- the cells where packInfo put them, each line's spare room shared out between its cells
local function placeInfo(lines)
	local width = info:GetWidth() or 0
	for n, l in ipairs(lines) do
		local extra = (width - l.used) / #l
		local x = 0
		for _, c in ipairs(l) do
			local cell, w = c[1], c[2] + extra
			cell:SetSize(w, ROW)
			cell.text:SetWidth(w)
			cell:ClearAllPoints()
			cell:SetPoint("TOPLEFT", info, "TOPLEFT", x, -(n - 1) * ROW)
			x = x + w
		end
	end
end

local take   -- forward: a text that needs another line makes the frame taller

-- the texts again (only the given items, else all), the cells re-packed; texts that need
-- another number of lines wait for the frame's resize (out of combat), cut short in their
-- cells until then
local function paintInfo(only)
	for _, i in ipairs(INFO) do
		if i.cell:IsShown() and (not only or only[i.key]) then i.cell.text:SetText(icon(i.icon) .. i.text()) end
	end
	local lines = packInfo()
	if #lines == infoLines then placeInfo(lines) else Kit.WhenSafe("minimap", take) end
end

-- the row sized for the map's width: its height (0 with every item off)
local function layoutInfo(width)
	local any = false
	for _, i in ipairs(INFO) do
		i.cell:SetShown(HB.db[i.key] == true)
		any = any or i.cell:IsShown()
	end
	info:SetShown(any)
	info:SetWidth(width)
	for _, i in ipairs(INFO) do
		-- the values that change all the time keep the room of their widest usual text, so
		-- the row does not jump with them
		if i.reserve then
			i.cell.text:SetText(icon(i.icon) .. i.reserve)
			i.cell.least = (i.cell.text:GetStringWidth() or 0) + CELL_PAD
		end
		if i.cell:IsShown() then i.cell.text:SetText(icon(i.icon) .. i.text()) end
	end
	local lines = packInfo()
	placeInfo(lines)
	infoLines = #lines
	info:SetHeight(math.max(1, infoLines) * ROW)
	return infoLines * ROW
end

local function own()
	if owned then return end
	owned = true
	-- minimap button addons (LibDBIcon) and HaploBox's gathering pins ask the shape
	GetMinimapShape = function() return "SQUARE" end
end

-- ---------------------------------------------------------------- gatherer map
-- In the Follower view: the real minimap fills the screen, see-through,
-- mouse off (also its children: the game's zoom buttons and area, other addons' and
-- HaploBox's pins; pins drawn later ask HB.MinimapClickThrough), at the lowest layer; the
-- HaploBox frame is hidden meanwhile. Leaving it gives the map and those children back
-- their own mouse, wheel and layer, read before it went big.
local gatherKey, gathering = false, nil

local function gatherWanted()
	local mode = HB.db.mmGather
	if (mode ~= "key" and mode ~= "always") or HB.Profiles.IsMainView() then return false end
	return mode == "always" or gatherKey
end

-- blizzard: minimap-frame
local function showGather()
	if not gathering then
		gathering = { strata = Minimap:GetFrameStrata(), mouse = Minimap:IsMouseEnabled(), wheel = Minimap:IsMouseWheelEnabled(), quiet = {} }
		for _, child in ipairs({ Minimap:GetChildren() }) do
			if child:IsMouseEnabled() then
				child:EnableMouse(false)
				gathering.quiet[#gathering.quiet + 1] = child
			end
		end
	end
	Minimap:SetParent(UIParent)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("CENTER", UIParent, "CENTER")
	local s = (UIParent:GetHeight() or 768) * (tonumber(HB.db.mmGatherSize) or 0.8)
	Minimap:SetSize(s, s)
	mask()
	Minimap:SetAlpha(tonumber(HB.db.mmGatherAlpha) or 0.5)
	Minimap:EnableMouse(false)
	Minimap:EnableMouseWheel(false)
	Minimap:SetFrameStrata("BACKGROUND")
	holder:Hide()
	own()
end

-- blizzard: minimap-frame
local function leaveGather()
	local g = gathering
	gathering = nil
	Minimap:SetAlpha(1)
	Minimap:EnableMouse(g.mouse)
	Minimap:EnableMouseWheel(g.wheel)
	Minimap:SetFrameStrata(g.strata)
	for _, child in ipairs(g.quiet) do child:EnableMouse(true) end
	holder:Show()
end

-- the map, the game's buttons and the system buttons into the HaploBox frame, placed (out
-- of combat, Edit Mode closed: the frame holds secure buttons); on a gatherer's window the
-- big map instead
-- blizzard: minimap-frame, minimap-cluster
function take()
	if gatherWanted() then
		showGather()
		if HB.RefreshNodePins then HB.RefreshNodePins() end
		return
	end
	local wasGathering = gathering ~= nil
	if wasGathering then leaveGather() end
	local s = size()
	local high = s + layoutInfo(s)
	local strip = layoutSystem(high)
	system:SetWidth(math.max(strip, 1))
	system:SetShown(strip > 0)
	HB.Unlock.PlaceWindow(holder)
	holder:SetSize(s + strip, high)
	-- a saved corner too low for the frame's height: shown higher, the corner kept
	local p = HB.layout.minimapPos
	if type(p) == "table" and p[1] and p[2] and p[2] < high then
		holder:ClearAllPoints()
		holder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], high)
	end
	Minimap:SetParent(holder)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("TOPLEFT", holder, "TOPLEFT", INSET, -INSET)
	Minimap:SetSize(s - 2 * INSET, s - 2 * INSET)
	mask()
	-- the round frame art goes; its textures only, so the compass still turns
	for _, t in ipairs({ _G.MinimapCompassTexture, _G.MinimapCompassTextureUnderlay }) do t:SetAlpha(0) end
	local c = MinimapCluster
	-- outside the left edge, top down: tracking, calendar, addon compartment and what other
	-- parts add (HB.MinimapStack); outside the right edge when the frame stands too close
	-- to the screen's left
	local stack, wide = {}, 0
	local function add(f)
		if f then
			stack[#stack + 1] = f
			wide = math.max(wide, f:GetWidth() or 0)
		end
	end
	for _, f in ipairs({ c.Tracking or false, _G.GameTimeFrame or false, _G.AddonCompartmentFrame or false }) do add(f) end
	for _, f in ipairs(HB.MinimapStack) do add(f) end
	local l = HB.Unlock.RectOf(holder)
	local side, other, x = "RIGHT", "LEFT", -GAP
	if l and l < wide + GAP then side, other, x = "LEFT", "RIGHT", GAP end
	local above
	for _, f in ipairs(stack) do
		if above then seat(f, "TOP" .. side, above, "BOTTOM" .. side, 0, -GAP)
		else seat(f, "TOP" .. side, holder, "TOP" .. other, x, 0) end
		above = f
	end
	local out = #stack > 0 and wide + GAP or 0
	edges.left:ClearAllPoints()
	edges.left:SetPoint("TOPRIGHT", holder, "TOPLEFT", side == "RIGHT" and -out or 0, 0)
	edges.right:ClearAllPoints()
	edges.right:SetPoint("TOPLEFT", holder, "TOPRIGHT", side == "LEFT" and out or 0, 0)
	seat(c.IndicatorFrame, "BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", -2, 2)
	zone:SetWidth(s - 100)
	own()
	HB.Notify("MinimapPlaced")
	if wasGathering and HB.RefreshNodePins then HB.RefreshNodePins() end
end

-- the game laid its minimap frame out again: the mask now on a map already taken, the
-- rest when it is safe
local function retake()
	if owned then mask() end
	Kit.WhenSafe("minimap", take)
end

local function tick()
	if GameTime_GetTime then clock.text:SetText(GameTime_GetTime(false)) end
	paintInfo(LIVE)
	local _, x, y = Kit.PlayerMapPosition()
	coords:SetText(x and string.format("%d, %d", x * 100, y * 100) or "")
end

local function paintZone()
	zone:SetText(GetMinimapZoneText() or "")
	local pvp = C_PvP and C_PvP.GetZonePVPInfo and C_PvP.GetZonePVPInfo()
	local c = ZONE_COLOR[pvp] or NORMAL
	zone:SetTextColor(c[1], c[2], c[3])
end

local function build()
	holder = CreateFrame("Frame", "HaploBoxMinimap", UIParent)
	holder.posKey, holder.defaultPoint = "minimapPos", { "TOPRIGHT", -EDGE, -EDGE }
	holder:SetFrameStrata("LOW")
	HB.Style.Border(holder, "rowBg", "border")
	-- the texts over the map, above the game's buttons
	local over = CreateFrame("Frame", nil, holder)
	over:SetAllPoints()
	over:SetFrameLevel(Minimap:GetFrameLevel() + 10)
	clock = CreateFrame("Button", nil, over)
	clock:SetSize(50, 18)
	clock:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 4, -4)
	clock.text = HB.Style.Text(clock, 14)
	clock.text:SetPoint("LEFT")
	clock:SetScript("OnClick", function() HB.OwnWindows.Toggle("clock") end)
	local elapsed = 0
	over:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed >= TICK then elapsed = 0 tick() end
	end)
	coords = HB.Style.Text(over, 12)
	coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 6)
	-- the strip down the right side, the map's border round it too
	for _, s in ipairs({ "left", "right" }) do
		edges[s] = CreateFrame("Frame", nil, holder)
		edges[s]:SetSize(1, 1)
	end
	system = CreateFrame("Frame", nil, holder)
	system:SetPoint("TOPRIGHT")
	system:SetPoint("BOTTOMRIGHT")
	HB.Style.Border(system, "bg", "border")
	zone = HB.Style.Text(over, 12)
	zone:SetPoint("TOP", Minimap, "TOP", 0, -6)
	zone:SetWordWrap(false)
	-- the row under the map, inside the frame's border
	info = CreateFrame("Frame", nil, holder)
	info:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
	-- the game's functions looked up at the click: bag addons replace them after load
	local function bags() if ToggleAllBags then ToggleAllBags() end end
	-- no click opens the character window: from add-on code the game's would run tainted
	local clicks = { mmInfoBags = bags, mmInfoGold = bags }
	for _, i in ipairs(INFO) do
		local cell = CreateFrame("Button", nil, info)
		cell.text = HB.Style.Text(cell, 11)
		cell.text:SetPoint("CENTER")
		cell.text:SetWordWrap(false)
		if clicks[i.key] then cell:SetScript("OnClick", clicks[i.key]) end
		cell:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(i.label)
			if i.key == "mmInfoLatency" then
				local _, _, home, world = GetNetStats()
				GameTooltip:AddDoubleLine("Home", (home or 0) .. " ms", 1, 1, 1, 1, 1, 1)
				GameTooltip:AddDoubleLine("World", (world or 0) .. " ms", 1, 1, 1, 1, 1, 1)
			end
			GameTooltip:AddLine(i.help, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
		i.cell = cell
	end
end

local function apply()
	clock:SetShown(HB.db.mmClock == true)
	zone:SetShown(HB.db.mmZone == true)
	coords:SetShown(HB.db.mmCoords == true)
	tick()
	paintZone()
	Kit.WhenSafe("minimap", take)
end

local function element()
	return {
		title = "Minimap",
		frame = function() return holder end,
		place = function(left, top)
			HB.layout.minimapPos = { left, top }
			Kit.WhenSafe("minimap", take)
		end,
		reset = function()
			HB.Profiles.ResetLayout({ "minimapPos", "minimapSize" })
			apply()
		end,
		keys = { "minimapPos", "minimapSize" },
		apply = apply,
		-- square, its top-left corner kept (saved at the start while still at its default place)
		resize = {
			start = function()
				sizing = { s = size(), oldSize = HB.layout.minimapSize, oldPos = HB.layout.minimapPos }
				if not HB.layout.minimapPos then
					local l, b, _, h = HB.Unlock.RectOf(holder)
					if l then HB.layout.minimapPos = { l, b + h } end
				end
			end,
			drag = function(dx, dy)
				if not sizing then return end
				-- the corner's bigger move decides: right or down grows, left or up shrinks
				local d = math.abs(dx) >= math.abs(dy) and dx or -dy
				HB.layout.minimapSize = math.floor(math.min(BOUNDS.max, math.max(BOUNDS.min, sizing.s + d)) + 0.5)
				Kit.WhenSafe("minimap", take)
			end,
			stop = function() sizing = nil end,
			cancel = function()
				if not sizing then return end
				HB.layout.minimapSize, HB.layout.minimapPos = sizing.oldSize, sizing.oldPos
				sizing = nil
				apply()
			end,
		},
	}
end

-- the gatherer map's key; nothing while the part is off
function HB.ToggleGatherMap()
	if not M.enabled then return end
	if HB.Profiles.IsMainView() then
		HB.print("gatherer map: never in the Main view")
		return
	end
	if HB.db.mmGather ~= "key" then
		HB.print("gatherer map: pick \"with its key\" under Settings > Minimap first")
		return
	end
	gatherKey = not gatherKey
	Kit.WhenSafe("minimap", take)
end

function HB.Test.MinimapTexts() return clock, zone, coords end
function HB.Test.Gathering() return gathering ~= nil end
function HB.Test.MinimapInfo(key)
	for _, i in ipairs(INFO) do if i.key == key then return i.cell end end
end
function HB.Test.MinimapSystemButton(name) return sysButtons[name] end

function M:OnEnable()
	if not (Minimap and MinimapCluster) then return end
	build()
	hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", retake)  -- blizzard: minimap-cluster
	hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", retake)  -- blizzard: minimap-cluster
	self:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_HybridMinimap" and owned then mask() end end)
	for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		self:RegisterEvent(e, paintZone)
	end
	local function repaint() paintInfo() end
	for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "UPDATE_INVENTORY_DURABILITY", "PLAYER_ENTERING_WORLD" }) do
		self:RegisterEvent(e, repaint)
	end
	HB.UpdateMinimap = apply   -- setting changes reach the minimap only while the part runs
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^mm") and not switching then HB.UpdateMinimap() end
	end)
	HB.MinimapClickThrough = function() return gathering ~= nil end
	HB.MinimapStack = {}
	-- what sits beside the minimap lines up on these, once the map is in the HaploBox frame
	HB.MinimapEdges = function()
		if owned then return edges.left, edges.right, holder end
	end
	-- also a view switch: the Main view has its own layout, so the gatherer map follows it
	self:RegisterCallback("ProfileChanged", apply)
	HB.Unlock.Register("minimap", element())
	apply()
	Kit.ParkBlizzard(MinimapCluster, function() return true end)  -- blizzard: minimap-cluster
end
