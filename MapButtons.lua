-- The minimap button bag: other addons' minimap buttons gathered behind one button
-- beside the minimap; a left click on it opens them in a panel and closes it again.
-- LibDBIcon's buttons first, then the minimap's other named buttons with a click
-- script, minus the game's own frames and map pins (an ignore list, as MinimapButtonBag
-- keeps). Buttons are moved and placed only out of combat with Edit Mode closed; their
-- addons' clicks, tooltips and menus are their own. Switched off, the buttons are back
-- on the minimap after /reload.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("mapbuttons", {
	title = "Minimap button bag",
	help = "Other addons' minimap buttons gathered behind one button.",
	default = false,
	defaults = { mbPerRow = 6 },
	options = {
		screen = {
			{ "mbPerRow", "cycle", "Button bag: buttons per row", choices = { 4, 5, 6, 8, 10 },
				help = "How many addon buttons the opened bag shows side by side." },
		},
	},
})

local SIZE, CELL, PAD = 20, 32, 4
local ICON = "Interface\\AddOns\\HaploBox\\Media\\system-store"
-- names never collected: the game's minimap frames, HaploBox's own, and map pins and
-- arrows other addons draw on the minimap (MinimapButtonBag's list, extended)
local IGNORE = {
	"^Minimap", "^MiniMap", "^GameTimeFrame", "^TimeManagerClockButton", "^QueueStatus", "^GarrisonMinimap",
	"^ExpansionLandingPage", "^AddonCompartment", "^HaploBox", "GatherNote", "GatherMatePin", "GatherArchNote",
	"HandyNotes.*Pin", "^QuestieFrame", "ZGVMarker", "QuestPointerPOI", "poiMinimap", "GPSArrow",
	"DugisArrowMinimapPoint", "TTMinimapButton", "MiniNotePOI", "CartographerNotesPOI", "FWGMinimapPOI",
	"RecipeRadarMinimapIcon", "FishingExtravaganzaMini", "BookOfTracksFrame", "MBB_", "GFW_TrackMenu", "TDial_",
	"DA_Minimap", "ElvConfigToggle", "GuildInstanceDifficulty", "TukuiMinimapZone", "PremadeFilter_MinimapButton",
	"AM_MinimapButton", "^STC_",
}

local bag, panel
local buttons, known = {}, {}   -- the collected buttons in order; frame -> true
local placing = false   -- our own SetPoint calls, which the post-hook ignores

local function ignored(name)
	for _, p in ipairs(IGNORE) do if name:find(p) then return true end end
	return false
end

-- a frame HaploBox may move out of combat: never a protected one
local function safe(f)
	return not (f.IsProtected and f:IsProtected())
end

-- a button another addon put on the minimap
local function candidate(f)
	if known[f] or f == bag or not safe(f) then return false end
	local name = f.GetName and f:GetName()
	if type(name) ~= "string" or ignored(name) then return false end
	if not (f.GetObjectType and f:GetObjectType() == "Button") then return false end
	return f:GetScript("OnClick") ~= nil or f:GetScript("OnMouseUp") ~= nil
end

local layout   -- forward: the hooks lay the bag out again

local function take(f)
	known[f] = true
	buttons[#buttons + 1] = f
	f:RegisterForDrag()   -- no dragging it round the rim from inside the bag
	hooksecurefunc(f, "SetPoint", function() if not placing then Kit.WhenSafe("mapbuttons", layout) end end)
	hooksecurefunc(f, "Show", function() Kit.WhenSafe("mapbuttons", layout) end)
	hooksecurefunc(f, "Hide", function() Kit.WhenSafe("mapbuttons", layout) end)
end

-- every button not yet in the bag: LibDBIcon's, then the minimap's own children
local function collect()
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.GetButtonList then
		for _, name in ipairs(lib:GetButtonList()) do
			local f = lib:GetMinimapButton(name)
			if f and not known[f] and safe(f) then take(f) end
		end
	end
	local ok, children = pcall(function() return { Minimap:GetChildren() } end)
	if ok then
		for _, f in ipairs(children) do
			local good, yes = pcall(candidate, f)
			if good and yes then take(f) end
		end
	end
	table.sort(buttons, function(a, b) return (a:GetName() or "") < (b:GetName() or "") end)
end

-- the panel opens beside the bag button, toward the middle of the screen when it fits,
-- from the button's top down; always inside the screen
local function placePanel()
	local l, b, w, h = HB.Unlock.RectOf(bag)
	if not l then return end
	local k = panel:GetEffectiveScale() / (UIParent:GetEffectiveScale() or 1)
	local pw, ph = (panel:GetWidth() or 0) * k, (panel:GetHeight() or 0) * k
	local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	local right, left = l + w + PAD, l - PAD - pw
	local x
	if l < sw / 2 then x = (right + pw <= sw or left < 0) and right or left
	else x = (left >= 0 or right + pw > sw) and left or right end
	x = math.max(0, math.min(sw - pw, x))
	local top = math.max(math.min(ph, sh), math.min(sh, b + h))
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / k, top / k)
end

-- the grid's columns: the setting, widened until every row fits the screen's height
-- and capped at its width; a grid still too big is scaled down, so every button stays
-- on screen
local function columns(count)
	local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	local fitRows = math.max(1, math.floor((sh - PAD * 2) / CELL))
	local fitCols = math.max(1, math.floor((sw - PAD * 2) / CELL))
	local perRow = math.max(tonumber(HB.db.mbPerRow) or 6, math.ceil(count / fitRows))
	return math.min(perRow, fitCols)
end

function layout()
	collect()
	local shown = 0
	for _, f in ipairs(buttons) do if f:IsShown() then shown = shown + 1 end end
	local perRow = columns(shown)
	local n = 0
	placing = true
	for _, f in ipairs(buttons) do
		f:SetParent(panel)
		f:ClearAllPoints()
		if f:IsShown() then
			f:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (n % perRow) * CELL, -PAD - math.floor(n / perRow) * CELL)
			n = n + 1
		end
	end
	placing = false
	local rows = math.max(1, math.ceil(n / perRow))
	local pw, ph = PAD * 2 + math.max(1, math.min(n, perRow)) * CELL, PAD * 2 + rows * CELL
	panel:SetSize(pw, ph)
	panel:SetScale(math.min(1, (UIParent:GetHeight() or ph) / ph, (UIParent:GetWidth() or pw) / pw))
	bag.count = n
	placePanel()
end

local function build()
	bag = CreateFrame("Button", "HaploBoxButtonBag", UIParent)
	bag:SetSize(SIZE, SIZE)
	bag:SetFrameStrata("MEDIUM")
	HB.Style.Border(bag, "bg", "border")
	bag:SetNormalTexture(ICON)
	bag:GetNormalTexture():SetVertexColor(0.8, 0.8, 0.8)
	bag:SetHighlightTexture(ICON, "ADD")
	bag:RegisterForClicks("LeftButtonUp")
	panel = CreateFrame("Frame", "HaploBoxButtonBagPanel", UIParent)
	panel:SetFrameStrata("DIALOG")
	HB.Style.Border(panel, "bg", "border")
	panel:Hide()
	bag:SetScript("OnClick", function()
		if not panel:IsShown() then placePanel() end
		panel:SetShown(not panel:IsShown())
	end)
	bag:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Addon buttons (" .. (self.count or 0) .. ")")
		GameTooltip:AddLine("Click to show or hide them.", 1, 1, 1)
		GameTooltip:Show()
	end)
	bag:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- with HaploBox's minimap it joins the buttons beside it, else it sits by the game's
	if HB.MinimapStack then
		table.insert(HB.MinimapStack, bag)
	else
		bag:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -PAD, 0)
	end
end

function HB.Test.ButtonBag() return bag, panel, buttons end

function M:OnEnable()
	if not Minimap then return end
	build()
	if HB.UpdateMinimap then HB.UpdateMinimap() end
	local function later() Kit.WhenSafe("mapbuttons", layout) end
	-- addons make their buttons as they load, some a moment after
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, later) end)
	self:RegisterEvent("ADDON_LOADED", function() C_Timer.After(1, later) end)
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.RegisterCallback then lib.RegisterCallback(M, "LibDBIcon_IconCreated", later) end
	self:RegisterCallback("MinimapPlaced", later)
	HB.UpdateButtonBag = later   -- setting changes reach the bag only while the part runs
	self:RegisterCallback("SettingChanged", function(key)
		if key:match("^mb") then HB.UpdateButtonBag() end
	end)
	later()
end
