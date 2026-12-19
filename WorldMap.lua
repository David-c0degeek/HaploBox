-- The world map: the player's and the cursor's coordinates, no fading while you move,
-- and a map you can drag by its title and scale. Each has its own switch, all off by
-- default (Leatrix Maps has the same options: switch its own off first).
-- The map is moved and scaled only when the client allows it (out of combat, or the map
-- not protected), else after combat; it is placed again each time the game lays it out.
-- Switched off, the map's own place comes back the next time it opens.
local HB = HaploBox

local M = HB.NewModule("worldmap", {
	title = "World map",
	help = "Coordinates on the world map, no fade while moving, and a map you can move and scale.",
	default = false,
	defaults = { wmCoords = false, wmNoFade = false, wmMove = false, wmScale = "1" },
	options = {
		screen = {
			{ "wmCoords", "toggle", "Coordinates on the world map", help = "Yours and the mouse's, under the map. With Leatrix Maps, switch its coordinates off first." },
			{ "wmNoFade", "toggle", "World map does not fade while you move", help = "With Leatrix Maps, switch its map fade option off first." },
			{ "wmMove", "toggle", "Drag the world map by its title", help = "Its place is kept per layout; switched off, the game's place comes back the next time it opens. With Leatrix Maps, switch its unlock option off first." },
			{ "wmScale", "cycle", "World map size", choices = { "1", "0.9", "0.8", "0.7", "0.6" },
				text = { ["1"] = "the game's", ["0.9"] = "90%", ["0.8"] = "80%", ["0.7"] = "70%", ["0.6"] = "60%" },
				help = "The small map only; the full-screen map stays the game's. With Leatrix Maps, switch its scale option off first." },
		},
	},
})

local TICK = 0.1
local coordFrame, coordText, handle, scaled

local function map() return WorldMapFrame end  -- blizzard: world-map-place

-- The world map, once loaded and able to take a data provider.
-- blizzard: map-canvas-pins
function HB.WorldMapCanvas()
	local canvas = rawget(_G, "WorldMapFrame")
	if type(canvas) == "table" and type(canvas.AddDataProvider) == "function" and rawget(_G, "MapCanvasDataProviderMixin") then
		return canvas
	end
end
local function canPlace() return not (InCombatLockdown() and map():IsProtected()) end

-- ---------------------------------------------------------------- coordinates
local function pct(x, y) return string.format("%.1f, %.1f", x * 100, y * 100) end

local function paintCoords()
	local w = map()
	local _, x, y = HB.MinimapMath.PlayerMapPosition(w:GetMapID())
	local text = "Player " .. (x and pct(x, y) or "-")
	if w.ScrollContainer:IsMouseOver() then
		local ok, cx, cy = pcall(w.GetNormalizedCursorPosition, w)
		if ok and not (HB.secret(cx) or HB.secret(cy)) and type(cx) == "number" and type(cy) == "number"
			and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
			text = text .. "    Cursor " .. pct(cx, cy)
		end
	end
	coordText:SetText(text)
end

local function applyCoords()
	coordFrame:SetShown(HB.db.wmCoords == true)
	local wait = TICK
	coordFrame:SetScript("OnUpdate", HB.db.wmCoords and function(_, elapsed)
		wait = wait + elapsed
		if wait < TICK then return end
		wait = 0
		paintCoords()
	end or nil)
end

-- ---------------------------------------------------------------- place and size
local function canDrag() return HB.db.wmMove and not map():IsMaximized() end

-- a drag ends; its place is kept only when it ended well (keep)
local function endDrag(keep)
	handle:SetScript("OnUpdate", nil)
	if keep and handle.at then HB.layout.wmPos = HB.Profiles.CheckLayout("wmPos", handle.at) end
	handle.at = nil
end

-- the map's size and kept place (UIParent units) on the small map; the full-screen map
-- gets the game's size back
local function placeMap()
	local w = map()
	if not canDrag() then endDrag(false) end
	handle:EnableMouse(canDrag())
	if not w:IsShown() then return end
	if not canPlace() then HB.AfterCombat("worldmapPlace", placeMap) return end
	local small = not w:IsMaximized()
	local s = small and tonumber(HB.db.wmScale) or 1
	if s ~= 1 or scaled then
		w:SetScale(s)
		scaled = s ~= 1
	end
	if not small then return end
	local pos = HB.db.wmMove and HB.layout.wmPos
	if pos then
		w:ClearAllPoints()
		w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1] / s, pos[2] / s)
	end
end

-- dragging by the title: the map follows the cursor, its place kept on release
local function startDrag()
	local w = map()
	if not canDrag() or not canPlace() then return end
	local s, ui = w:GetScale(), UIParent:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	local left, top = w:GetLeft() * s, w:GetTop() * s
	handle:SetScript("OnUpdate", function()
		if not canDrag() or not canPlace() then endDrag(false) return end
		local x, y = GetCursorPosition()
		local l, t = left + (x - cx) / ui, top + (y - cy) / ui
		w:ClearAllPoints()
		w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / s, t / s)
		handle.at = { l, t }
	end)
end


-- a setting changed; on a profile switch ProfileChanged places the map
local function update(key, switching)
	if key == "wmCoords" then applyCoords()
	elseif key == "wmNoFade" then HB.HoldCVar("mapFade", HB.db.wmNoFade and "0" or nil, true)
	elseif not switching then placeMap() end
end

function HB.Test.WorldMap() return coordFrame, coordText, handle end

function M:OnEnable()
	local w = map()
	if not w then return end
	coordFrame = CreateFrame("Frame", nil, w.ScrollContainer)
	coordFrame:SetAllPoints()
	coordFrame:SetFrameLevel(w.ScrollContainer:GetFrameLevel() + 20)
	coordText = HB.Style.Text(coordFrame, 12)
	coordText:SetPoint("BOTTOM", 0, 8)
	-- the title bar, between the portrait and the buttons at the top right
	handle = CreateFrame("Frame", nil, w.BorderFrame)
	handle:SetPoint("TOPLEFT", 60, 0)
	handle:SetPoint("TOPRIGHT", -70, 0)
	handle:SetHeight(24)
	handle:EnableMouse(canDrag())
	handle:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then startDrag() end end)
	handle:SetScript("OnMouseUp", function() endDrag(canDrag() and canPlace()) end)
	handle:SetScript("OnHide", function() endDrag(false) end)
	w:HookScript("OnShow", placeMap)
	if w.SynchronizeDisplayState then hooksecurefunc(w, "SynchronizeDisplayState", placeMap) end  -- blizzard: world-map-place
	if UpdateUIPanelPositions then hooksecurefunc("UpdateUIPanelPositions", function() if w:IsShown() then placeMap() end end) end  -- blizzard: world-map-place
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^wm") then update(key, switching) end
	end)
	self:RegisterCallback("ProfileChanged", function()   -- another layout: another place
		endDrag(false)
		placeMap()
	end)
	applyCoords()
	HB.HoldCVar("mapFade", HB.db.wmNoFade and "0" or nil, false)
end
