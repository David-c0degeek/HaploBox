-- The main-window minimap: the game's own minimap, square, in a HaploBox frame with the
-- clock at its top left and the zone name at its top centre; the game's tracking,
-- calendar, mail and addon-compartment buttons sit on its corners. While the part is on,
-- the game's minimap frame (MinimapCluster, an Edit Mode frame) is parked under a hidden
-- frame. Moves wait until combat ends and Edit Mode is closed. Switched off, the game's
-- minimap is back after /reload.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("minimap", {
	title = "Minimap",
	default = false,
	defaults = {
		mmClock = true,
		mmZone = true,
	},
	options = {
		screen = {
			{ "mmClock", "toggle", "Clock on the minimap",
				help = "Top left. Local or server time and 24-hour as the game's clock settings say; a click opens the game's alarm and stopwatch." },
			{ "mmZone", "toggle", "Zone name on the minimap",
				help = "Top centre, in the game's colour for the zone: friendly, contested, hostile or sanctuary." },
		},
	},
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

local holder, clock, zone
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

-- the map and the game's buttons into the HaploBox frame (out of combat, Edit Mode closed)
local function take()
	local s = size()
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
	holder.posKey, holder.defaultPoint = "minimapPos", { "TOPRIGHT", -16, -16 }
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
	zone = over:CreateFontString(nil, "OVERLAY")
	zone:SetPoint("TOP", 0, -6)
	zone:SetWordWrap(false)
	HB.Style.SetFont(zone, 12, "OUTLINE")
end

local function apply()
	HB.Unlock.PlaceWindow(holder)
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
			HB.Unlock.PlaceWindow(holder)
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
					if l then HB.layout.minimapPos = { l, b + h } HB.Unlock.PlaceWindow(holder) end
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
