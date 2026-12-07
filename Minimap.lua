-- The main-window minimap: the game's own minimap, square, in a HaploBox frame with the
-- clock at its top left, the zone name at its top centre and the player's coordinates at
-- its bottom; a strip of system buttons (character, spellbook, game menu...) down its
-- right side; the game's tracking, calendar and addon-compartment buttons outside its
-- left edge and its mail icon in the map's bottom right corner. While the part
-- is on, the game's minimap frame (MinimapCluster, an Edit Mode frame) is parked under a
-- hidden frame, and so is its micro menu while the system buttons are on. Moves wait
-- until combat ends and Edit Mode is closed. Switched off, the game's minimap is back
-- after /reload.
local HB = HaploBox
local Kit = HB.Kit

-- the game's micro buttons, in its order, each with its own switch (key) and default
local SYSTEM = {
	{ "CharacterMicroButton", "Character" }, { "ProfessionMicroButton", "Professions" },
	{ "SpellbookMicroButton", "Spellbook" }, { "TalentMicroButton", "Talents" },
	{ "LegacyMicroButton", "Legacy" }, { "QuestLogMicroButton", "Quest log" },
	{ "HousingMicroButton", "Housing" }, { "GuildMicroButton", "Guild and communities" },
	{ "LFDMicroButton", "Group finder" }, { "CollectionsMicroButton", "Collections" },
	{ "EJMicroButton", "Adventure guide" }, { "HelpMicroButton", "Help", off = true },
	{ "StoreMicroButton", "Shop", off = true }, { "MainMenuMicroButton", "Game menu" },
}
local defaults = { mmClock = true, mmZone = true, mmCoords = true, mmSystem = true }
local options = {
	{ "mmClock", "toggle", "Clock on the minimap",
		help = "Top left. Local or server time and 24-hour as the game's clock settings say; a click opens the game's alarm and stopwatch." },
	{ "mmZone", "toggle", "Zone name on the minimap",
		help = "Top centre, in the game's colour for the zone: friendly, contested, hostile or sanctuary." },
	{ "mmCoords", "toggle", "Coordinates on the minimap",
		help = "Bottom centre: where you stand on the zone's map, as the world map counts it. Blank where the game gives no position (most instances)." },
	{ "mmSystem", "toggle", "System buttons beside the minimap",
		help = "A strip down its right side, in place of the game's micro menu (put away while this is on). Each clicks the game's own button, so it works as the game's does; which ones show is below." },
}
for _, s in ipairs(SYSTEM) do
	local short = s[1]:gsub("MicroButton$", "")
	s.key, s.icon = "mmSys" .. short, "Interface\\AddOns\\HaploBox\\Media\\system-" .. short:lower()
	defaults[s.key] = not s.off
	options[#options + 1] = { s.key, "toggle", s[2] .. " button", help = "With the system buttons on; a button the game does not offer stays away." }
end

local M = HB.NewModule("minimap", {
	title = "Minimap",
	default = false,
	defaults = defaults,
	options = { screen = options },
})

local SQUARE = "Interface\\Buttons\\WHITE8X8"
local SIZE = 196   -- the default: room for ten system buttons down the strip
local BOUNDS = HB.Profiles.MINIMAP
local INSET = 2   -- the border round the map
local NORMAL = { 1, 0.82, 0 }
-- the game's own zone colours
local ZONE_COLOR = {
	sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, friendly = { 0.1, 1, 0.1 },
	hostile = { 1, 0.1, 0.1 }, contested = { 1, 0.7, 0 },
}

local BUTTON, GAP = 18, 2   -- a system button and the space round it
local EDGE = 16   -- the default place's distance from the screen's top right
local TICK = 0.5   -- seconds between clock and coordinate updates

local holder, clock, zone, coords, system
local edges = {}   -- the frame's outer left and right edges, the buttons beside it included
local sysButtons = {}   -- the game's button name -> its HaploBox button
local owned = false   -- the map is in the HaploBox frame (until then the game's stays as it is)
local sizing   -- unlock mode's resize in progress

local function size() return HB.layout.minimapSize or SIZE end

-- the square mask, also over the round ones the game puts back (its own re-layout of the
-- minimap frame, and the map it draws in some indoor zones)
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
local function sysButton(s)
	if sysButtons[s[1]] then return sysButtons[s[1]] end
	local game = _G[s[1]]
	local b = CreateFrame("Button", nil, system, "SecureActionButtonTemplate")
	b:SetSize(BUTTON, BUTTON)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/click " .. s[1])
	b:SetNormalTexture(s.icon)
	b:GetNormalTexture():SetVertexColor(0.8, 0.8, 0.8)
	b:SetHighlightTexture(s.icon, "ADD")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(game.tooltipText or s[2])
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	sysButtons[s[1]] = b
	return b
end

-- the shown buttons in a column down the strip, another column where the map ends; the
-- game's micro menu put away while they are on (out of combat, Edit Mode closed).
-- Returns how many columns they take.
local function layoutSystem()
	local on = HB.db.mmSystem == true
	local perColumn = math.max(1, math.floor((size() - GAP) / (BUTTON + GAP)))
	local n = 0
	for _, s in ipairs(SYSTEM) do
		local game = _G[s[1]]
		-- the game gives a button a layoutIndex when it offers it on this character
		if on and HB.db[s.key] and game and game.layoutIndex then
			local b = sysButton(s)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", system, "TOPLEFT", GAP + math.floor(n / perColumn) * (BUTTON + GAP), -GAP - (n % perColumn) * (BUTTON + GAP))
			b:Show()
			n = n + 1
		elseif sysButtons[s[1]] then
			sysButtons[s[1]]:Hide()
		end
	end
	Kit.ParkBlizzard(_G.MicroMenuContainer, function() return HB.db.mmSystem == true end)
	return math.ceil(n / perColumn)
end

-- the map, the game's buttons and the system buttons into the HaploBox frame, placed (out
-- of combat, Edit Mode closed: the frame holds secure buttons)
local function take()
	local s = size()
	local columns = layoutSystem()
	local strip = columns > 0 and columns * (BUTTON + GAP) + GAP or 0
	system:SetWidth(math.max(strip, 1))
	system:SetShown(columns > 0)
	HB.Unlock.PlaceWindow(holder)
	holder:SetSize(s + strip, s)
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
	if not owned then
		owned = true
		-- minimap button addons (LibDBIcon) and HaploBox's gathering pins ask the shape
		GetMinimapShape = function() return "SQUARE" end
	end
	HB.Notify("MinimapPlaced")
end

-- the game laid its minimap frame out again: the mask now on a map already taken, the
-- rest when it is safe
local function retake()
	if owned then mask() end
	Kit.WhenSafe("minimap", take)
end

local function tick()
	if GameTime_GetTime then clock.text:SetText(GameTime_GetTime(false)) end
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
	clock.text = clock:CreateFontString(nil, "OVERLAY")
	clock.text:SetPoint("LEFT")
	HB.Style.SetFont(clock.text, 14, "OUTLINE")
	clock.text:SetTextColor(1, 1, 1)
	clock:SetScript("OnClick", function() if TimeManager_Toggle then TimeManager_Toggle() end end)
	local elapsed = 0
	over:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed >= TICK then elapsed = 0 tick() end
	end)
	coords = over:CreateFontString(nil, "OVERLAY")
	coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 6)
	HB.Style.SetFont(coords, 12, "OUTLINE")
	coords:SetTextColor(1, 1, 1)
	-- the strip down the right side, the map's border round it too
	for _, s in ipairs({ "left", "right" }) do
		edges[s] = CreateFrame("Frame", nil, holder)
		edges[s]:SetSize(1, 1)
	end
	system = CreateFrame("Frame", nil, holder)
	system:SetPoint("TOPRIGHT")
	system:SetPoint("BOTTOMRIGHT")
	HB.Style.Border(system, "bg", "border")
	zone = over:CreateFontString(nil, "OVERLAY")
	zone:SetPoint("TOP", Minimap, "TOP", 0, -6)
	zone:SetWordWrap(false)
	HB.Style.SetFont(zone, 12, "OUTLINE")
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
			HB.layout.minimapPos, HB.layout.minimapSize = nil, nil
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

function HB.Test.MinimapTexts() return clock, zone, coords end
function HB.Test.MinimapSystemButton(name) return sysButtons[name] end

function M:OnEnable()
	if not (Minimap and MinimapCluster) then return end
	build()
	hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", retake)
	hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", retake)
	self:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_HybridMinimap" and owned then mask() end end)
	for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		self:RegisterEvent(e, paintZone)
	end
	HB.UpdateMinimap = apply   -- setting changes reach the minimap only while the part runs
	HB.MinimapStack = {}
	-- what sits beside the minimap lines up on these, once the map is in the HaploBox frame
	HB.MinimapEdges = function()
		if owned then return edges.left, edges.right, holder end
	end
	self:RegisterCallback("ProfileChanged", apply)
	HB.Unlock.Register("minimap", element())
	apply()
	Kit.ParkBlizzard(MinimapCluster, function() return true end)
end
