-- Your buffs and debuffs: two HaploBox windows in place of the game's buff and debuff
-- frames (hidden while this part is on, out of combat and never while Edit Mode is
-- open; switched off, the game's come back after /reload). Unsaved, the buff window
-- sits beside HaploBox's minimap (its buttons included): on its left, else on its right,
-- else under it, wherever the screen has room; it follows the minimap, the debuff window
-- under it; a place saved in unlock mode wins. Right-click a buff to
-- cancel it, also in combat.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("buffs", {
	home = "unitframes",
	title = "Your buffs and debuffs",
	help = "Your buffs and debuffs in HaploBox windows in place of the game's.",
	default = false,
	defaults = {
		buffsSize = "24",
		buffsShadow = true,
		buffsEnchants = true,
	},
	options = {
		screen = {
			{ "buffsSize", "cycle", "Buff icon size", choices = { "20", "24", "28", "32" },
				help = "Your buff and debuff windows. Takes effect after /reload." },
			{ "buffsShadow", "toggle", "Buff text shadow",
				help = "A dark shadow under each buff and debuff icon's time and stacks." },
			{ "buffsEnchants", "toggle", "Weapon enchants in the buff window",
				help = "A poison, sharpening stone, oil or imbue on your weapons shows before your buffs with its time left, as on the game's buff frame. Right-click cancels it." },
		},
	},
})

local GAP = 4   -- between the minimap and the buff window, and between the two windows
-- point: the default place without HaploBox's minimap
-- blizzard: buffs-hide
local WINDOWS = {
	{ id = "buffs", posKey = "buffsPos", title = "Your buffs", name = "HaploBoxBuffs", blizzard = "BuffFrame",
		point = { "TOPRIGHT", -220, -20 }, group = { key = "buffs", filter = "HELPFUL", max = 32, cancel = true },
		enchants = true },
	{ id = "debuffs", posKey = "debuffsPos", title = "Your debuffs", name = "HaploBoxDebuffs", blizzard = "DebuffFrame",
		point = { "TOPRIGHT", -220, -80 }, group = { key = "debuffs", filter = "HARMFUL", max = 16, debuff = true } },
}
local PER_LINE = 16

local windows = {}   -- id -> the window, once built
local failed = {}    -- id -> true: the game refused it; the game's frame stays

-- the icon size read when the part starts: a new one takes a /reload
local loadedSize
local function iconSize()
	loadedSize = loadedSize or tonumber(HB.db.buffsSize) or 24
	return loadedSize
end

local function build(def)
	local w = Kit.AuraRow(UIParent, "player", {
		name = def.name, size = iconSize(), perLine = PER_LINE,
		groups = { { key = def.group.key, filter = def.group.filter, max = def.group.max, debuff = def.group.debuff, cancel = def.group.cancel } },
		textShadow = HB.db.buffsShadow, enchants = def.enchants,
	})
	if not w then failed[def.id] = true return nil end
	w.posKey, w.defaultPoint = def.posKey, def.point
	windows[def.id] = w
	return w
end

-- a saved window on the right half of the screen grows left from its right edge, else right
local function savedGrowsFromRight(def, w)
	local p, screen = HB.layout[def.posKey], UIParent:GetWidth()
	if type(p) == "table" and p[1] and screen and screen > 0 then return p[1] + (w:GetWidth() or 0) / 2 > screen / 2 end
	return true
end

-- Puts the buff window beside the minimap: its left while the screen has room for the
-- window there, else its right, else under the map by the side nearer the screen's edge.
-- Returns whether it grows from its right edge, or nil without HaploBox's minimap.
local function besideMinimap(w)
	if not HB.MinimapEdges then return end
	local left, right, map = HB.MinimapEdges()
	if not left then return end
	local width, screen, high = (w:GetWidth() or 0) + GAP, UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	-- the height of both windows, the debuffs under the buffs
	local need = (w:GetHeight() or 0) + (windows.debuffs and windows.debuffs:GetHeight() + GAP * 2 or 0)
	local l, lb = HB.Unlock.RectOf(left)
	local r = HB.Unlock.RectOf(right)
	w:ClearAllPoints()
	-- beside the map from its top, raised as far as the screen's bottom needs
	local function lift() return lb and math.max(0, math.min(need - lb, high - lb)) or 0 end
	if not l or l >= width then
		w:SetPoint("TOPRIGHT", left, "TOPLEFT", -GAP, lift())
		return true
	end
	if r and r + width <= screen then
		w:SetPoint("TOPLEFT", right, "TOPRIGHT", GAP, lift())
		return false
	end
	-- under the map, else over it, else as high as the screen allows; by the map's edge
	-- nearer the screen's side; both windows kept on the screen
	local ml, mb, mw, mh = HB.Unlock.RectOf(map)
	if not ml then
		HB.Unlock.PlaceWindow(w)
		return true
	end
	local fromRight = ml + mw / 2 > screen / 2
	local x = math.max(0, math.min(screen - width + GAP, fromRight and ml + mw - width + GAP or ml))
	local top
	if mb - GAP - need >= 0 then top = mb - GAP
	elseif mb + mh + GAP + need <= high then top = mb + mh + GAP + need
	else top = high end
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
	return fromRight
end

-- saved: where unlock mode put it; unsaved: the buff window beside the minimap (else its
-- own default), the debuff window under the buff window (else its own default).
-- Returns whether it grows from its right edge.
local function anchor(def, w)
	if HB.layout[def.posKey] then
		HB.Unlock.PlaceWindow(w)
		return savedGrowsFromRight(def, w)
	end
	local above = def.id == "debuffs" and windows.buffs
	if def.id == "buffs" then
		local fromRight = besideMinimap(w)
		if fromRight ~= nil then return fromRight end
	elseif above and above:IsShown() then
		local fromRight = above.hbFromRight ~= false
		w:ClearAllPoints()
		if fromRight then w:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -GAP * 2)
		else w:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 2) end
		return fromRight
	end
	HB.Unlock.PlaceWindow(w)
	return true
end

local function place(def, w)
	w.hbFromRight = anchor(def, w)
	Kit.SetAuraRowGrowth(w, w.hbFromRight)
end

-- Out of combat, Edit Mode closed: builds, places and shows the windows and hides the
-- game's frame each working window replaces.
local function apply()
	-- both built and sized first: the buff window's place counts the debuff window's height,
	-- and its own height its weapon enchants
	for _, def in ipairs(WINDOWS) do
		if not windows[def.id] and not failed[def.id] then build(def) end
		if windows[def.id] and def.enchants then Kit.SetAuraRowEnchants(windows[def.id], HB.db.buffsEnchants) end
	end
	for _, def in ipairs(WINDOWS) do
		local w = windows[def.id]
		if w then
			Kit.SetAuraRowLook(w, HB.db.buffsShadow)
			w:Show()
			place(def, w)
			Kit.HideBlizzard(_G[def.blizzard], function() return windows[def.id] ~= nil end)  -- blizzard: buffs-hide
		end
	end
end

local function element(def)
	local function get() return windows[def.id] end
	return {
		title = def.title,
		frame = get,
		place = function(left, top)
			HB.layout[def.posKey] = { left, top }
			Kit.WhenSafe("buffs", apply)
		end,
		reset = function()
			HB.Profiles.ResetLayout({ def.posKey })
			Kit.WhenSafe("buffs", apply)
		end,
		keys = { def.posKey },
		apply = function() Kit.WhenSafe("buffs", apply) end,
	}
end

local function update() Kit.WhenSafe("buffs", apply) end
HB.Test.UpdateBuffs = update

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^buffs") and not switching then update() end
	end)
	iconSize()   -- fixes the icon size for this session
	self:RegisterCallback("ProfileChanged", update)
	self:RegisterCallback("MinimapPlaced", update)
	for _, def in ipairs(WINDOWS) do HB.Unlock.Register("player" .. def.id, element(def)) end
	update()
end
