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

local frames = {}        -- id -> frame
local previewing = false -- unlock mode shows every frame, also without a unit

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
end

-- ---------------------------------------------------------------- unlock
local function element(def)
	return {
		title = def.title,
		frame = function() return frames[def.id] end,
		place = function(left, top)
			HB.layout[def.posKey] = { left, top }
			if frames[def.id] then HB.Unlock.PlaceWindow(frames[def.id]) end
		end,
		reset = function()
			HB.layout[def.posKey] = nil
			if frames[def.id] then HB.Unlock.PlaceWindow(frames[def.id]) end
		end,
		keys = { def.posKey },
		apply = function() if frames[def.id] then HB.Unlock.PlaceWindow(frames[def.id]) end end,
		preview = function(on)
			if previewing == on then return end
			previewing = on
			apply()
		end,
	}
end

local function onTargetChanged() paintUnit("target") paintUnit("targettarget") end

function M:OnEnable()
	HB.UpdateUnitFrames = apply   -- setting changes reach the frames only while the part runs
	for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
		"UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION", "UNIT_FACTION", "UNIT_CLASSIFICATION_CHANGED" }) do
		self:RegisterEvent(event, paintUnit)
	end
	self:RegisterEvent("PLAYER_TARGET_CHANGED", onTargetChanged)
	self:RegisterEvent("UNIT_TARGET", function(unit) if unit == "target" then paintUnit("targettarget") end end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() paintUnit("focus") end)
	self:RegisterEvent("RAID_TARGET_UPDATE", paintAll)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_UPDATE_RESTING", function() paintUnit("player") end)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function() apply() paintAll() end)
	self:RegisterCallback("ProfileChanged", apply)
	-- the target of target has no events of its own: the game's frame polls it too
	C_Timer.NewTicker(0.2, function() paintUnit("targettarget") end)
	for _, def in ipairs(FRAMES) do HB.Unlock.Register("unitframe-" .. def.id, element(def)) end
	apply()
end
