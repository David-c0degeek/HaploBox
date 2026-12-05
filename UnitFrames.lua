-- Unit frames: HaploBox's own player, target, target of target and focus frames, built
-- from the unit frame kit (UnitKit.lua) in the HaploBox look and moved in unlock mode.
-- Each frame can be switched off on its own; while one is on, the game's frame it
-- replaces is hidden (out of combat, never while Edit Mode is open), and a /reload after
-- switching it off brings the game's back.
-- The target of target frame belongs to the target frame: the game's own one is a part
-- of its target frame, so it goes with it, and HaploBox's needs HaploBox's target frame.
-- Health and power the game hides in combat (secrets) only reach the bars and the
-- game's own number formatting (HB.Kit painters).
local HB = HaploBox
local Kit, S = HB.Kit, HB.Style
local secret = HB.secret
local C = HB.THEME

local M = HB.NewModule("unitframes", {
	title = "Unit frames (player, target, target of target, focus)",
	default = false,
	defaults = {
		ufPlayer = true,
		ufTarget = true,
		ufTargetTarget = true,
		ufFocus = true,
		ufBuffs = true,
		ufTargetAuras = true,
		ufTargetMine = false,
		ufFocusAuras = true,
		ufAuraSize = "24",
		ufCombo = true,
		ufDruidMana = true,
	},
	options = {
		unitframes = {
			{ "ufPlayer", "toggle", "Player frame",
				help = "Replaces the game's player frame. Switched off, the game's comes back after /reload." },
			{ "ufTarget", "toggle", "Target frame",
				help = "Replaces the game's target frame, and with it the game's target of target. Switched off, the game's come back after /reload." },
			{ "ufTargetTarget", "toggle", "Target of target frame",
				help = "Needs the Target frame. With the Target frame on and this off there is no target of target frame (the game's goes with its target frame)." },
			{ "ufFocus", "toggle", "Focus frame",
				help = "Replaces the game's focus frame and the focus target shown with it (HaploBox has no focus target frame). Switched off, the game's comes back after /reload." },
			{ "ufBuffs", "toggle", "Your buffs and debuffs",
				help = "Two rows of your buffs and debuffs in place of the game's. Right-click a buff to cancel it, also in combat. Move them in unlock mode. Switched off, the game's come back after /reload." },
			{ "ufTargetAuras", "toggle", "Target's buffs and debuffs",
				help = "Under the target frame (needs it): its debuffs, then its buffs." },
			{ "ufTargetMine", "toggle", "Target: only my debuffs",
				help = "The target's debuff row shows only the debuffs you put on it." },
			{ "ufFocusAuras", "toggle", "Focus's debuffs",
				help = "Under the focus frame (needs it)." },
			{ "ufAuraSize", "cycle", "Aura icon size", choices = { "20", "24", "28", "32" },
				help = "Takes effect after /reload." },
			{ "ufCombo", "toggle", "Combo points",
				help = "Rogues, and druids in cat form: a bar of your combo points on the target, in place of the game's. Switched off with the Target frame on there are none: the game's combo points sit on its target frame." },
			{ "ufDruidMana", "toggle", "Druid mana in forms",
				help = "Druids: your mana while a form shows energy or rage." },
		},
	},
})

-- point: the default place (centre of the screen based) while none is saved
local FRAMES = {
	{ id = "player", unit = "player", key = "ufPlayer", posKey = "ufPlayerPos", title = "Player frame",
		w = 220, h = 46, point = { "CENTER", -370, -150 }, blizzard = "PlayerFrame" },
	{ id = "target", unit = "target", key = "ufTarget", posKey = "ufTargetPos", title = "Target frame",
		w = 220, h = 46, point = { "CENTER", 150, -150 }, blizzard = "TargetFrame", watch = true },
	{ id = "targettarget", unit = "targettarget", key = "ufTargetTarget", needs = "ufTarget", posKey = "ufTargetTargetPos",
		title = "Target of target", w = 140, h = 30, point = { "CENTER", 300, -150 }, watch = true },
	{ id = "focus", unit = "focus", key = "ufFocus", posKey = "ufFocusPos", title = "Focus frame",
		w = 140, h = 30, point = { "CENTER", -370, -60 }, blizzard = "FocusFrame", watch = true },
}
local NAMES = { player = "HaploBoxPlayerFrame", target = "HaploBoxTargetFrame",
	targettarget = "HaploBoxTargetTargetFrame", focus = "HaploBoxFocusFrame" }

-- Aura rows. A row on a unit frame (on) goes with that frame; the player's are windows
-- of their own (posKey) that replace the game's buff and debuff frames.
local ROWS = {
	{ id = "buffs", unit = "player", key = "ufBuffs", perLine = 16, posKey = "ufBuffsPos", title = "Your buffs",
		point = { "TOPRIGHT", -220, -20 }, blizzard = "BuffFrame",
		groups = { { key = "buffs", filter = "HELPFUL", max = 32, cancel = true } } },
	{ id = "debuffs", unit = "player", key = "ufBuffs", perLine = 16, posKey = "ufDebuffsPos", title = "Your debuffs",
		point = { "TOPRIGHT", -220, -80 }, blizzard = "DebuffFrame",
		groups = { { key = "debuffs", filter = "HARMFUL", max = 16, debuff = true } } },
	{ id = "targetAuras", unit = "target", key = "ufTargetAuras", on = "target", perLine = 8,
		groups = { { key = "debuffs", filter = "HARMFUL", mine = "ufTargetMine", max = 16, debuff = true },
			{ key = "buffs", filter = "HELPFUL", max = 16 } } },
	{ id = "focusAuras", unit = "focus", key = "ufFocusAuras", on = "focus", perLine = 5,
		groups = { { key = "debuffs", filter = "HARMFUL", max = 10, debuff = true } } },
}

local frames = {}        -- id -> frame
local previewing = false -- unlock mode shows every frame, also without a unit
local rows = {}          -- id -> aura row (K.AuraRow), only once the game took its setup
local rowFailed = {}     -- id -> true: the game refused it; the game's frame stays

local function wanted(def)
	return HB.db[def.key] and (not def.needs or HB.db[def.needs]) and true or false
end

-- ---------------------------------------------------------------- painting
local CLASS_TEXT = { elite = "+", rareelite = "+ rare", rare = " rare", worldboss = " boss" }

local function nameColor(u)
	if UnitIsPlayer(u) then
		local _, class = UnitClass(u)
		local r, g, b = S.ClassColor(class)
		if r then return r, g, b end
	end
	local reaction = UnitReaction and UnitReaction(u, "player")
	local c = type(reaction) == "number" and not secret(reaction) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
	if c then return c.r, c.g, c.b end
	return C.health[1], C.health[2], C.health[3]
end

local function paint(f)
	local u = f.unit
	if not UnitExists(u) then
		f.nameText:SetText(previewing and f.def.title or "")
		f.levelText:SetText("")
		f.raidIcon:Hide()
		Kit.PaintHealth(f.health, f.healthText, nil)
		Kit.PaintPower(f.power, nil)
		return
	end
	local name = UnitName(u)
	f.nameText:SetText(type(name) == "string" and not secret(name) and name or "")
	local r, g, b = nameColor(u)
	f.health:SetStatusBarColor(r, g, b)
	f.health.back:SetColorTexture(r * 0.28, g * 0.28, b * 0.28, 0.9)
	local level = UnitLevel(u)
	local kind = UnitClassification and UnitClassification(u)
	if type(level) == "number" and not secret(level) then
		f.levelText:SetText((level < 0 and "??" or tostring(level)) .. (type(kind) == "string" and CLASS_TEXT[kind] or ""))
	else
		f.levelText:SetText("")
	end
	local icon = GetRaidTargetIndex and GetRaidTargetIndex(u)
	if type(icon) == "number" and not secret(icon) and SetRaidTargetIconTexture then
		SetRaidTargetIconTexture(f.raidIcon, icon)
		f.raidIcon:Show()
	else
		f.raidIcon:Hide()
	end
	Kit.PaintHealth(f.health, f.healthText, u)
	Kit.PaintPower(f.power, u)
	if f.state then
		-- the player: in combat (red) or resting (gold), like the game's player frame
		if UnitAffectingCombat("player") then
			f.state:SetTexCoord(0.5, 1, 0, 0.484375) f.state:Show()
		elseif IsResting() then
			f.state:SetTexCoord(0, 0.5, 0, 0.421875) f.state:Show()
		else
			f.state:Hide()
		end
	end
end

local function paintUnit(unit)
	for _, f in pairs(frames) do
		if f.unit == unit and f:IsShown() then paint(f) end
	end
end

local function paintAll()
	for _, f in pairs(frames) do if f:IsShown() then paint(f) end end
end

-- ---------------------------------------------------------------- frames
local function build(def)
	local f = Kit.UnitButton(CreateFrame("Button", NAMES[def.id], UIParent, "SecureUnitButtonTemplate"))
	f.def, f.unit, f.posKey, f.defaultPoint = def, def.unit, def.posKey, def.point
	f:SetAttribute("unit", def.unit)
	f:SetSize(def.w, def.h)
	S.Border(f, "rowBg", "border")
	local big = def.h >= 40
	local nameH = big and 16 or 0
	f.health = Kit.Bar(f, C.health, C.healthBg)
	f.health:SetPoint("TOPLEFT", 2, -2 - nameH)
	f.health:SetPoint("BOTTOMRIGHT", -2, big and 8 or 6)
	f.power = Kit.Bar(f, C.power, C.powerBg)
	f.power:SetPoint("TOPLEFT", f.health, "BOTTOMLEFT", 0, -1)
	f.power:SetPoint("BOTTOMRIGHT", -2, 2)
	f.healthText = f.health:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	f.healthText:SetPoint("RIGHT", f.health, "RIGHT", -3, 0)
	f.nameText = (big and f or f.health):CreateFontString(nil, "OVERLAY", big and "HaploBoxGameFontNormal" or "HaploBoxGameFontHighlightSmall")
	f.nameText:SetPoint("LEFT", big and f or f.health, big and "TOPLEFT" or "LEFT", 4, big and -9 or 0)
	f.nameText:SetJustifyH("LEFT")
	f.nameText:SetWidth(def.w * 0.62)
	f.nameText:SetWordWrap(false)
	f.levelText = (big and f or f.health):CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	if big then f.levelText:SetPoint("RIGHT", f, "TOPRIGHT", -4, -9) else f.levelText:Hide() end
	f.raidIcon = f:CreateTexture(nil, "OVERLAY")
	f.raidIcon:SetSize(16, 16)
	f.raidIcon:SetPoint("CENTER", f, "TOP", 0, 0)
	f.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	f.raidIcon:Hide()
	if def.id == "player" then
		f.state = f:CreateTexture(nil, "OVERLAY")
		f.state:SetSize(16, 16)
		f.state:SetPoint("CENTER", f, "TOPLEFT", 0, 0)
		f.state:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
		f.state:Hide()
	end
	frames[def.id] = f
	return f
end

-- ---------------------------------------------------------------- aura rows
local FRAME_OF = {}
for _, def in ipairs(FRAMES) do FRAME_OF[def.id] = def end

local function rowWanted(row)
	if not HB.db[row.key] then return false end
	return not row.on or wanted(FRAME_OF[row.on])
end

-- each group's filter: "only mine" narrows the target's debuffs to the player's own
local function rowFilters(row)
	local out = {}
	for _, g in ipairs(row.groups) do
		out[g.key] = (g.mine and HB.db[g.mine]) and (g.filter .. "|PLAYER") or g.filter
	end
	return out
end

-- the icon size read when the part starts: a new one takes a /reload, so every block
-- (also one built later in the session) has the same size
local loadedAuraSize
local function auraSize()
	loadedAuraSize = loadedAuraSize or tonumber(HB.db.ufAuraSize) or 24
	return loadedAuraSize
end

local function placeRow(row, r)
	if row.posKey then HB.Unlock.PlaceWindow(r) return end
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", frames[row.on], "BOTTOMLEFT", 0, -3)
end

local function buildRow(row)
	local parent = row.on and frames[row.on] or UIParent
	local groups = {}
	local filters = rowFilters(row)
	for i, g in ipairs(row.groups) do
		groups[i] = { key = g.key, filter = filters[g.key], max = g.max, debuff = g.debuff, cancel = g.cancel }
	end
	local r = Kit.AuraRow(parent, row.unit, {
		name = "HaploBox" .. row.id:gsub("^%l", string.upper),
		size = auraSize(), perLine = row.perLine, groups = groups,
	})
	if not r then rowFailed[row.id] = true return nil end
	r.posKey, r.defaultPoint = row.posKey, row.point
	rows[row.id] = r
	return r
end

-- Out of combat, after the unit frames: builds, places and shows the wanted rows and
-- hides the game's buff and debuff frames a working row replaces.
local function applyRows()
	for _, row in ipairs(ROWS) do
		local on = rowWanted(row)
		local show = on or (previewing and row.posKey ~= nil)
		local r = rows[row.id]
		if not r and show and not rowFailed[row.id] then r = buildRow(row) end
		if r then
			Kit.SetAuraRow(r, rowFilters(row))
			placeRow(row, r)
			r:SetShown(show)
		end
		if on and r and row.blizzard then
			Kit.HideBlizzard(_G[row.blizzard], function() return rowWanted(row) and rows[row.id] ~= nil end)
		end
	end
end

local function refreshRows(unit)
	for _, row in ipairs(ROWS) do
		if row.unit == unit and rows[row.id] then Kit.RefreshAuraRow(rows[row.id]) end
	end
end

-- ---------------------------------------------------------------- class resources
-- One window under the player frame with what this character has beyond its power bar:
-- combo points (rogue; druid while its power is energy) and a druid's mana in forms.
-- Both are plain status bars fed straight from the game, which take values the game
-- hides in combat, so nothing here compares a number.
local POWER = Enum and Enum.PowerType or {}
local MANA, ENERGY, COMBO = POWER.Mana or 0, POWER.Energy or 3, POWER.ComboPoints or 4
local COMBO_COLOR, MANA_COLOR = { 1, 0.82, 0.1 }, { 0.2, 0.45, 1 }

local res              -- the window, once built
local lastDruidForm    -- the druid's last readable "power is not mana", kept through secrets

local function powerIs(kind)
	local ok, p = pcall(UnitPowerType, "player")
	if not ok or secret(p) then return nil end
	return p == kind
end

local function comboWanted()
	if not HB.db.ufCombo then return false end
	local class = HB.MyClass()
	if class == "ROGUE" then return true end
	return class == "DRUID" and powerIs(ENERGY) == true
end

local function druidManaWanted()
	if not HB.db.ufDruidMana or HB.MyClass() ~= "DRUID" then return false end
	local mana = powerIs(MANA)
	if mana ~= nil then lastDruidForm = not mana end
	return lastDruidForm == true
end

-- the game's combo points are replaced only for a class that has them, with our bar built
local function comboReplaces() return HB.db.ufCombo and res ~= nil and (HB.MyClass() == "ROGUE" or HB.MyClass() == "DRUID") end

local function dividers(max)
	local n = (type(max) == "number" and not secret(max) and max >= 2 and max <= 10) and max or 5
	local w = res.combo:GetWidth() or 0
	if n == res.comboMax and w == res.comboWidth then return end   -- nothing moved
	res.comboWidth = w
	for i = 1, 9 do
		local d = res.dividers[i]
		if i < n then
			d:ClearAllPoints()
			d:SetPoint("TOP", res.combo, "TOPLEFT", w * i / n, 0)
			d:SetPoint("BOTTOM", res.combo, "BOTTOMLEFT", w * i / n, 0)
			d:Show()
		else
			d:Hide()
		end
	end
	res.comboMax = n
end

local function paintResources()
	if not res then return end
	local combo, mana = comboWanted() or previewing, druidManaWanted() or (previewing and HB.MyClass() == "DRUID")
	res.combo:SetShown(combo)
	if combo then
		local max = UnitPowerMax("player", COMBO)
		res.combo:SetMinMaxValues(0, max)
		res.combo:SetValue(GetComboPoints("player", "target") or 0)
		dividers(max)
	end
	res.mana:ClearAllPoints()
	res.mana:SetPoint("TOPLEFT", combo and res.combo or res, combo and "BOTTOMLEFT" or "TOPLEFT", 0, combo and -2 or 0)
	res.mana:SetPoint("RIGHT", res, "RIGHT", 0, 0)
	res.mana:SetShown(mana)
	if mana then
		res.mana:SetMinMaxValues(0, UnitPowerMax("player", MANA))
		res.mana:SetValue(UnitPower("player", MANA))
	end
	res:SetShown(combo or mana)
end

local function buildResources()
	res = CreateFrame("Frame", "HaploBoxClassResources", UIParent)
	res.posKey, res.defaultPoint = "ufResourcesPos", { "CENTER", -370, -185 }
	res:SetSize(220, 22)
	res.combo = Kit.Bar(res, COMBO_COLOR, { 0.15, 0.12, 0.02 })
	res.combo:SetPoint("TOPLEFT", res, "TOPLEFT", 0, 0)
	res.combo:SetPoint("TOPRIGHT", res, "TOPRIGHT", 0, 0)
	res.combo:SetHeight(10)
	res.dividers = {}
	for i = 1, 9 do
		local d = res.combo:CreateTexture(nil, "OVERLAY")
		d:SetColorTexture(0, 0, 0, 1)
		d:SetWidth(2)
		res.dividers[i] = d
	end
	res.mana = Kit.Bar(res, MANA_COLOR, { 0.03, 0.07, 0.18 })
	res.mana:SetHeight(8)
	return res
end

-- Out of combat, from apply(): builds and places the window, hides the game's combo points
-- only while ours replace them.
local function applyResources()
	local class = HB.MyClass()
	local any = (HB.db.ufCombo and (class == "ROGUE" or class == "DRUID")) or (HB.db.ufDruidMana and class == "DRUID")
	if not res and (any or previewing) then buildResources() end
	if not res then return end
	HB.Unlock.PlaceWindow(res)
	paintResources()
	if comboReplaces() then Kit.HideBlizzard(ComboFrame, comboReplaces) end
end

-- Puts every frame where it belongs and shows the wanted ones; hides the game's frames
-- that ours replace. Out of combat (secure frames).
local function apply()
	if InCombatLockdown() then HB.AfterCombat("unitframes", apply) return end
	for _, def in ipairs(FRAMES) do
		local on = wanted(def)
		local f = frames[def.id] or ((on or previewing) and build(def))
		if f then
			HB.Unlock.PlaceWindow(f)
			if UnregisterUnitWatch then UnregisterUnitWatch(f) end
			if previewing then
				f:Show()
			elseif on and def.watch and RegisterUnitWatch then
				RegisterUnitWatch(f)
			else
				f:SetShown(on)
			end
			if f:IsShown() then paint(f) end
		end
		if on and def.blizzard then Kit.HideBlizzard(_G[def.blizzard], function() return wanted(def) end) end
	end
	applyRows()
	applyResources()
end

-- ---------------------------------------------------------------- unlock
-- a frame or a row window: get() returns it once built
local function element(def, get)
	local function place() if get() then HB.Unlock.PlaceWindow(get()) end end
	return {
		title = def.title,
		frame = get,
		place = function(left, top)
			HB.layout[def.posKey] = { left, top }
			place()
		end,
		reset = function()
			HB.layout[def.posKey] = nil
			place()
		end,
		keys = { def.posKey },
		apply = place,
		preview = function(on)
			if previewing == on then return end
			previewing = on
			apply()
		end,
	}
end

local function onTargetChanged() paintUnit("target") paintUnit("targettarget") refreshRows("target") paintResources() end

function M:OnEnable()
	auraSize()   -- fixes the icon size for this session
	HB.UpdateUnitFrames = apply   -- setting changes reach the frames only while the part runs
	for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
		"UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION", "UNIT_FACTION", "UNIT_CLASSIFICATION_CHANGED" }) do
		self:RegisterEvent(event, paintUnit)
	end
	self:RegisterEvent("PLAYER_TARGET_CHANGED", onTargetChanged)
	self:RegisterEvent("UNIT_TARGET", function(unit) if unit == "target" then paintUnit("targettarget") end end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() paintUnit("focus") refreshRows("focus") end)
	self:RegisterEvent("RAID_TARGET_UPDATE", paintAll)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_UPDATE_RESTING", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function() apply() paintAll() end)
	local function playerPower(unit) if unit == "player" then paintResources() end end
	for _, event in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_POWER_POINT_CHARGE" }) do
		self:RegisterEvent(event, playerPower)
	end
	self:RegisterEvent("UPDATE_SHAPESHIFT_FORM", paintResources)
	self:RegisterEvent("COMBO_TARGET_CHANGED", paintResources)
	self:RegisterCallback("ProfileChanged", apply)
	-- the target of target has no events of its own: the game's frame polls it too
	C_Timer.NewTicker(0.2, function() paintUnit("targettarget") end)
	for _, def in ipairs(FRAMES) do
		HB.Unlock.Register("unitframe-" .. def.id, element(def, function() return frames[def.id] end))
	end
	HB.Unlock.Register("unitframe-resources", element({ title = "Class resources", posKey = "ufResourcesPos" }, function() return res end))
	for _, row in ipairs(ROWS) do
		if row.posKey then HB.Unlock.Register("unitframe-" .. row.id, element(row, function() return rows[row.id] end)) end
	end
	apply()
end
