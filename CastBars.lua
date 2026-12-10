-- Cast bars: HaploBox's own cast and channel bars for you, your target and your focus,
-- drawn by the unit kit's cast bar driver (HB.Kit.ShowCast) and moved in unlock mode.
-- Each bar can be switched off on its own; while one is on, the game's cast bar for
-- that unit is hidden (out of combat, never while Edit Mode is open), and a /reload
-- after switching it off brings the game's back.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("castbars", {
	title = "Cast bars (player, target, focus)",
	help = "Cast bars for you, your target and your focus in place of the game's.",
	default = false,
	defaults = {
		cbPlayer = true,
		cbTarget = true,
		cbFocus = true,
	},
	options = {
		unitframes = {
			{ "cbPlayer", "toggle", "Your cast bar",
				help = "Needs the Cast bars part. Replaces the game's cast bar; switched off, the game's comes back after /reload." },
			{ "cbTarget", "toggle", "Target's cast bar",
				help = "Needs the Cast bars part. Replaces the cast bar on the game's target frame; switched off, it comes back after /reload." },
			{ "cbFocus", "toggle", "Focus's cast bar",
				help = "Needs the Cast bars part. Replaces the cast bar on the game's focus frame; switched off, it comes back after /reload." },
		},
	},
})

-- point: the default place while none is saved; under: the unit frame it sits right under
-- instead while that frame shows and no place is saved (the frame's auras move below
-- it, as in Shadowed Unit Frames); blizzard(): the game's bar it replaces
-- blizzard: cast-bars-hide
local BARS = {
	{ id = "player", unit = "player", key = "cbPlayer", posKey = "cbPlayerPos", title = "Your cast bar",
		name = "HaploBoxPlayerCastBar", w = 240, h = 20, point = { "CENTER", 0, -240 },
		blizzard = function() return PlayerCastingBarFrame end },
	{ id = "target", unit = "target", key = "cbTarget", posKey = "cbTargetPos", title = "Target's cast bar",
		name = "HaploBoxTargetCastBar", w = 230, h = 16, point = { "CENTER", 310, -230 }, under = "target",
		blizzard = function() return TargetFrame and TargetFrame.spellbar end },
	{ id = "focus", unit = "focus", key = "cbFocus", posKey = "cbFocusPos", title = "Focus's cast bar",
		name = "HaploBoxFocusCastBar", w = 160, h = 14, point = { "CENTER", -290, -100 },
		blizzard = function() return FocusFrame and FocusFrame.spellbar end },
}
local BAR_OF = {}
for _, def in ipairs(BARS) do BAR_OF[def.unit] = def end

local bars = {}          -- id -> bar
local previewing = false -- unlock mode shows every bar, also with nothing cast

local function build(def)
	local b = Kit.CastBar(UIParent, def.name, { text = true, icon = true, flash = true })
	b.posKey, b.defaultPoint = def.posKey, def.point
	b:SetSize(def.w, def.h)
	b.icon:SetWidth(def.h)
	HB.Style.Border(b, "rowBg", "border")
	bars[def.id] = b
	return b
end

local function show(def, event, castGUID, interruptedBy)
	local b = bars[def.id]
	if not b or previewing then return end
	if HB.db[def.key] then Kit.ShowCast(b, def.unit, event, castGUID, interruptedBy) else Kit.StopCast(b) end
end

-- another unit on the token: nothing of the old one's cast stays, then the new one's
local function unitChanged(def)
	local b = bars[def.id]
	if b and not previewing then Kit.StopCast(b, true) end
	show(def)
end

-- while unlock mode shows it the bar follows no cast, so it keeps no old one either
local function previewBar(b, def)
	Kit.StopCast(b, true)
	b:SetValue(0.6)
	b.nameText:SetText(def.title)
	b.timeText:SetText("")
	b:Show()
end

local GAP = 3   -- as far under its unit frame as the frame's auras sit

-- the unit frame the bar sits under now, nil when it has a place of its own or none
local function frameAbove(def)
	if not (def.under and HB.db[def.key] and HB.UnitFrame) or HB.layout[def.posKey] then return nil end
	return HB.UnitFrame(def.under)
end

local function place(def)
	local b = bars[def.id]
	if not b then return end
	local f = frameAbove(def)
	if f then
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -GAP)   -- its icon hangs off the left, inside the frame's width
	else
		HB.Unlock.PlaceWindow(b)
	end
end

local function placeAll()
	for _, def in ipairs(BARS) do place(def) end
	HB.Notify("CastBarsPlaced")
end

local function apply()
	for _, def in ipairs(BARS) do
		local on = HB.db[def.key]
		local b = bars[def.id] or ((on or previewing) and build(def))
		if b then
			place(def)
			if previewing then previewBar(b, def) else Kit.StopCast(b) show(def) end
		end
		if on then Kit.HideBlizzard(def.blizzard(), function() return M.enabled and HB.db[def.key] end) end  -- blizzard: cast-bars-hide
	end
	HB.Notify("CastBarsPlaced")
end

local function element(def)
	return {
		title = def.title,
		frame = function() return bars[def.id] end,
		place = function(left, top)
			HB.layout[def.posKey] = { left, top }
			placeAll()
		end,
		reset = function()
			HB.Profiles.ResetLayout({ def.posKey })
			placeAll()
		end,
		keys = { def.posKey },
		apply = placeAll,
		preview = function(on)
			if previewing == on then return end
			previewing = on
			apply()
		end,
	}
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^cb") and not switching then apply() end
	end)
	-- the room a cast bar takes right under a unit frame (UnitFrames.lua puts the frame's
	-- auras below it); 0 when none sits there
	HB.CastBarUnder = function(id)
		for _, def in ipairs(BARS) do
			if def.under == id and frameAbove(def) then return def.h + GAP end
		end
		return 0
	end
	HB.Test.UpdateCastBars = apply
	for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
		"UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE",
		"UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
		-- CHANNEL_STOP's fourth argument names who interrupted the channel
		self:RegisterEvent(event, function(unit, castGUID, _spellID, interruptedBy)
			local def = BAR_OF[unit]
			if def then show(def, event, castGUID, interruptedBy) end
		end)
	end
	self:RegisterEvent("PLAYER_TARGET_CHANGED", function() unitChanged(BAR_OF.target) end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() unitChanged(BAR_OF.focus) end)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", apply)
	self:RegisterCallback("ProfileChanged", apply)
	self:RegisterCallback("UnitFramesPlaced", placeAll)
	for _, def in ipairs(BARS) do HB.Unlock.Register("castbar-" .. def.id, element(def)) end
	apply()
end
