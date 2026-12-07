-- The main-window minimap: the game's own minimap, square, in a HaploBox frame with the
-- clock at its top left and the zone name at its top centre; the game's tracking,
-- calendar, mail and addon-compartment buttons sit on its corners, and the system
-- buttons (character, spellbook, game menu...) run down its right side. While the part
-- is on, the game's minimap frame (MinimapCluster, an Edit Mode frame) is parked under a
-- hidden frame, and so is its micro menu while the system buttons are on. Moves wait
-- until combat ends and Edit Mode is closed. Switched off, the game's minimap is back
-- after /reload.
local HB = HaploBox
local Kit = HB.Kit

-- the game's micro buttons, in its order, each with its own switch (key) and default
-- (icon: the art for a button the game draws without a texture name, its portrait button)
local SYSTEM = {
	{ "CharacterMicroButton", "Character", icon = "Interface\\Icons\\INV_Misc_Head_Human_01" }, { "ProfessionMicroButton", "Professions" },
	{ "SpellbookMicroButton", "Spellbook" }, { "TalentMicroButton", "Talents" },
	{ "LegacyMicroButton", "Legacy" }, { "QuestLogMicroButton", "Quest log" },
	{ "HousingMicroButton", "Housing" }, { "GuildMicroButton", "Guild and communities" },
	{ "LFDMicroButton", "Group finder" }, { "CollectionsMicroButton", "Collections" },
	{ "EJMicroButton", "Adventure guide" }, { "HelpMicroButton", "Help" },
	{ "StoreMicroButton", "Shop", off = true }, { "MainMenuMicroButton", "Game menu" },
}
local defaults = { mmClock = true, mmZone = true, mmSystem = true }
local options = {
	{ "mmClock", "toggle", "Clock on the minimap",
		help = "Top left. Local or server time and 24-hour as the game's clock settings say; a click opens the game's alarm and stopwatch." },
	{ "mmZone", "toggle", "Zone name on the minimap",
		help = "Top centre, in the game's colour for the zone: friendly, contested, hostile or sanctuary." },
	{ "mmSystem", "toggle", "System buttons beside the minimap",
		help = "Down its right side, in place of the game's micro menu (put away while this is on). Each is the game's own button, clicked for you; which ones show is below." },
}
for _, s in ipairs(SYSTEM) do
	s.key = "mmSys" .. s[1]:gsub("MicroButton$", "")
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
local SIZE = 180
local BOUNDS = HB.Profiles.MINIMAP
local INSET = 2   -- the border round the map
local NORMAL = { 1, 0.82, 0 }
-- the game's own zone colours
local ZONE_COLOR = {
	sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, friendly = { 0.1, 1, 0.1 },
	hostile = { 1, 0.1, 0.1 }, contested = { 1, 0.7, 0 },
}

local BUTTON, GAP = 20, 2
local EDGE = 16   -- the default place's distance from the screen's top right

local holder, clock, zone, system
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

local function seat(f, point, x, y)
	if not f then return end
	f:SetParent(holder)
	f:ClearAllPoints()
	f:SetPoint(point, holder, point, x, y)
	f:SetFrameLevel(Minimap:GetFrameLevel() + 5)
end

-- A secure button that clicks the game's own button: a click on it runs the game's button
-- in the game's secure code, so no HaploBox code opens a panel.
local function sysButton(s)
	if sysButtons[s[1]] then return sysButtons[s[1]] end
	local game = _G[s[1]]
	local b = CreateFrame("Button", nil, system, "SecureActionButtonTemplate")
	b:SetSize(BUTTON, BUTTON)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("type", "click")
	b:SetAttribute("clickbutton", game)
	if game.textureName then
		local atlas = "UI-HUD-MicroMenu-" .. game.textureName
		b:SetNormalAtlas(atlas .. "-Up")
		b:SetPushedAtlas(atlas .. "-Down")
		b:SetHighlightAtlas(atlas .. "-Mouseover")
	else
		b:SetNormalTexture(s.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(game.tooltipText or s[2])
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	sysButtons[s[1]] = b
	return b
end

-- the shown buttons in a column down the map's right side, another column where the map
-- ends; the game's micro menu put away while they are on (out of combat, Edit Mode closed).
-- Returns how many columns they take.
local function layoutSystem()
	local on = HB.db.mmSystem == true
	local perColumn = math.max(1, math.floor((size() + GAP) / (BUTTON + GAP)))
	local n = 0
	for _, s in ipairs(SYSTEM) do
		local game = _G[s[1]]
		-- the game gives a button a layoutIndex when it offers it on this character
		if on and HB.db[s.key] and game and game.layoutIndex then
			local b = sysButton(s)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", system, "TOPLEFT", math.floor(n / perColumn) * (BUTTON + GAP), -(n % perColumn) * (BUTTON + GAP))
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
	-- the default place keeps the system buttons' columns on screen too
	local columns = layoutSystem()
	holder.defaultPoint = { "TOPRIGHT", -(EDGE + columns * (BUTTON + GAP)), -EDGE }
	HB.Unlock.PlaceWindow(holder)
	holder:SetSize(s, s)
	Minimap:SetParent(holder)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("CENTER", holder, "CENTER")
	Minimap:SetSize(s - 2 * INSET, s - 2 * INSET)
	mask()
	-- the round frame art goes; its textures only, so the compass still turns
	for _, t in ipairs({ _G.MinimapCompassTexture, _G.MinimapCompassTextureUnderlay }) do t:SetAlpha(0) end
	local c = MinimapCluster
	seat(c.Tracking, "BOTTOMLEFT", 4, 4)
	seat(c.IndicatorFrame, "BOTTOMRIGHT", -4, 4)
	seat(_G.GameTimeFrame, "TOPRIGHT", -4, -4)
	seat(_G.AddonCompartmentFrame, "TOPRIGHT", -4, -30)
	zone:SetWidth(s - 100)
	if not owned then
		owned = true
		-- minimap button addons (LibDBIcon) and HaploBox's gathering pins ask the shape
		GetMinimapShape = function() return "SQUARE" end
	end
end

-- the game laid its minimap frame out again: the mask now on a map already taken, the
-- rest when it is safe
local function retake()
	if owned then mask() end
	Kit.WhenSafe("minimap", take)
end

local function tick()
	if GameTime_GetTime then clock.text:SetText(GameTime_GetTime(false)) end
end

local function paintZone()
	zone:SetText(GetMinimapZoneText() or "")
	local pvp = C_PvP and C_PvP.GetZonePVPInfo and C_PvP.GetZonePVPInfo()
	local c = ZONE_COLOR[pvp] or NORMAL
	zone:SetTextColor(c[1], c[2], c[3])
end

local function build()
	holder = CreateFrame("Frame", "HaploBoxMinimap", UIParent)
	holder.posKey = "minimapPos"
	holder:SetFrameStrata("LOW")
	HB.Style.Border(holder, "rowBg", "border")
	-- the texts over the map, above the game's buttons
	local over = CreateFrame("Frame", nil, holder)
	over:SetAllPoints()
	over:SetFrameLevel(Minimap:GetFrameLevel() + 10)
	clock = CreateFrame("Button", nil, over)
	clock:SetSize(44, 16)
	clock:SetPoint("TOPLEFT", 4, -4)
	clock.text = clock:CreateFontString(nil, "OVERLAY")
	clock.text:SetPoint("LEFT")
	HB.Style.SetFont(clock.text, 12, "OUTLINE")
	clock:SetScript("OnClick", function() if TimeManager_Toggle then TimeManager_Toggle() end end)
	local elapsed = 0
	clock:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed >= 1 then elapsed = 0 tick() end
	end)
	system = CreateFrame("Frame", nil, holder)
	system:SetSize(1, 1)
	system:SetPoint("TOPLEFT", holder, "TOPRIGHT", GAP, 0)
	zone = over:CreateFontString(nil, "OVERLAY")
	zone:SetPoint("TOP", 0, -6)
	zone:SetWordWrap(false)
	HB.Style.SetFont(zone, 12, "OUTLINE")
end

local function apply()
	clock:SetShown(HB.db.mmClock == true)
	zone:SetShown(HB.db.mmZone == true)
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

function HB.Test.MinimapTexts() return clock, zone end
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
	self:RegisterCallback("ProfileChanged", apply)
	HB.Unlock.Register("minimap", element())
	apply()
	Kit.ParkBlizzard(MinimapCluster, function() return true end)
end
