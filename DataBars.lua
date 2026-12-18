-- XP and reputation bars: your experience (with rested experience as a lighter band) and
-- your watched faction, each a thin HaploBox bar placed anywhere in unlock mode, in place
-- of the game's status bars (put away while this part is on, out of combat and never
-- while Edit Mode is open; switched off, the game's come back after /reload). The XP bar
-- hides at the level cap or with experience turned off, the reputation bar with no
-- watched faction. Hover a bar for its numbers. The look is the theme's: its XP colours,
-- the fill's track in a darker shade, a spark at the fill's edge and a mark at each tenth.
local HB = HaploBox
local Kit = HB.Kit
local commas = HB.Commas

local M = HB.NewModule("databars", {
	home = "unitframes",
	title = "XP and reputation bars",
	help = "Thin XP and reputation bars in place of the game's.",
	default = false,
	defaults = { dbXP = true, dbRep = false, dbText = true },
	options = {
		screen = {
			{ "dbXP", "toggle", "XP bar", help = "Your experience, rested experience as a lighter band; hidden at the level cap." },
			{ "dbRep", "toggle", "Reputation bar", help = "The faction you watch (tick \"Show as experience bar\" in the game's reputation window), in its standing's colour." },
			{ "dbText", "toggle", "Text on the XP and reputation bars", help = "Level, percent and rested on the XP bar; faction and standing on the reputation bar. Hover a bar for the numbers either way." },
		},
	},
})

local WIDTH, HEIGHT = 480, 12
local C = HB.Style.COLORS
-- the game's standing colours (FACTION_BAR_COLORS), used when the game gives none
local STANDING = {
	{ 0.8, 0.3, 0.22 }, { 0.8, 0.3, 0.22 }, { 0.75, 0.27, 0 }, { 0.9, 0.7, 0 },
	{ 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 },
}
local BARS = {
	{ id = "xp", key = "dbXP", posKey = "xpBarPos", name = "HaploBoxXPBar", title = "XP bar", point = { "BOTTOM", 0, 0 } },
	{ id = "rep", key = "dbRep", posKey = "repBarPos", name = "HaploBoxRepBar", title = "Reputation bar", point = { "BOTTOM", 0, 0 } },
}
local bars = {}   -- id -> bar

-- the track under a fill of colour c: the colour darkened, as the theme's health track
local function track(c)
	return { (c.r or c[1]) * 0.3, (c.g or c[2]) * 0.3, (c.b or c[3]) * 0.3, 0.9 }
end

-- the watched faction: name, standing (1-8), and the value within the standing
local function watched()
	local d = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
	if not d or not d.name or d.name == "" or d.factionID == 0 then return nil end
	local low, high = d.currentReactionThreshold or 0, d.nextReactionThreshold or 1
	-- the last standing has no next one: a full bar, as the game draws it
	if high <= low then return d.name, d.reaction or 4, 1, 1 end
	return d.name, d.reaction or 4, (d.currentStanding or 0) - low, high - low
end

-- each bar's paint: shown, then the bar's values, colour, text and tooltip lines
local PAINT = {
	xp = function(b)
		if HB.AtMaxLevel() then return false end
		local cur, max = UnitXP("player") or 0, math.max(1, UnitXPMax("player") or 1)
		local rested = GetXPExhaustion and GetXPExhaustion() or 0
		b:SetMinMaxValues(0, max)
		b:SetValue(cur)
		b.rested:SetMinMaxValues(0, max)
		b.rested:SetValue(math.min(max, cur + rested))   -- hidden under the experience without rest
		local pct = math.floor(cur / max * 100)
		local text = "Level " .. UnitLevel("player") .. "  " .. pct .. "%"
		if rested > 0 then text = text .. "  (" .. math.floor(rested / max * 100) .. "% rested)" end
		b.text:SetText(text)
		b.lines = { { "Experience", commas(cur) .. " / " .. commas(max) .. " (" .. pct .. "%)" },
			{ "To level", commas(max - cur) } }
		if rested > 0 then b.lines[3] = { "Rested", commas(rested) } end
		return true
	end,
	rep = function(b)
		local name, standing, value, span = watched()
		if not name then return false end
		local c = (FACTION_BAR_COLORS and FACTION_BAR_COLORS[standing]) or STANDING[standing] or STANDING[4]
		b:SetStatusBarColor(c.r or c[1], c.g or c[2], c.b or c[3])
		local t = track(c)
		b.back:SetColorTexture(t[1], t[2], t[3], t[4])
		b:SetMinMaxValues(0, span)
		b:SetValue(value)
		local label = _G["FACTION_STANDING_LABEL" .. standing] or ""  -- blizzard: faction-labels
		b.text:SetText(name .. "  " .. label)
		b.lines = { { label, commas(value) .. " / " .. commas(span) .. " (" .. math.floor(value / span * 100) .. "%)" } }
		return true
	end,
}

-- each bar at its saved place, else centred at the screen's bottom, the reputation bar
-- on top of the XP bar while that one shows at its own default place
local function place(def)
	local b = bars[def.id]
	if not b then return end
	local xp = bars.xp
	if def.id == "rep" and not HB.layout[def.posKey] and xp and xp:IsShown() and not HB.layout.xpBarPos then
		b:ClearAllPoints()
		b:SetPoint("BOTTOM", xp, "TOP", 0, 0)
	else
		HB.Unlock.PlaceWindow(b)
	end
end

local function paint(def)
	local b = bars[def.id]
	if not b then return end
	local on = HB.db[def.key] == true and PAINT[def.id](b)
	b:SetShown(on or HB.Unlock.IsActive())
	local low, high = b:GetMinMaxValues()
	local value = b:GetValue()
	b.spark:SetShown(on and value > low and value < high)
	b.text:SetShown(HB.db.dbText == true)
	if def.id == "xp" then place(BARS[2]) end   -- the reputation bar sits on it only while it shows
end

-- how high the shown bars at their default place reach from the screen's bottom, unlock
-- mode's previews included (the action bars' default places start above it); told to the
-- other parts when it changes
local stackTop
local function stackHeight()
	local h = 0
	for _, def in ipairs(BARS) do
		local b = bars[def.id]
		if b and b:IsShown() and not HB.layout[def.posKey] then h = h + HEIGHT end
	end
	return h
end
local function tell()
	local h = stackHeight()
	if h ~= stackTop then
		stackTop = h
		HB.Notify("DataBarsPlaced")
	end
end

local function paintAll()
	for _, def in ipairs(BARS) do paint(def) end
	tell()
end

-- the marks at each tenth, as thin as the border and drawn between pixels, sized again
-- when the screen's pixels change
local function layMarks(b)
	local w, strength = HB.Style.Thick(b, 1)
	for i, m in ipairs(b.marks) do
		m:ClearAllPoints()
		m:SetPoint("TOP", b, "TOPLEFT", WIDTH * i / 10, 0)
		m:SetPoint("BOTTOM", b, "BOTTOMLEFT", WIDTH * i / 10, 0)
		m:SetWidth(w)
		m:SetAlpha(strength)
	end
end

local function build(def)
	local xp = def.id == "xp"
	local b = Kit.Bar(UIParent, xp and C.xp or STANDING[4], xp and C.xpBg or track(STANDING[4]), def.name)
	b.posKey, b.defaultPoint = def.posKey, def.point
	b:SetSize(WIDTH, HEIGHT)
	b:SetFrameStrata("LOW")
	-- no fill of its own: it would cover the track and, on the XP bar, the rested band
	HB.Style.Border(b, "none", "border")
	if xp then
		-- rested experience: a lighter band under the experience
		b.rested = Kit.Bar(b, C.rested, { 0, 0, 0, 0 })
		b.rested:SetAllPoints()
		b.rested:SetFrameLevel(b:GetFrameLevel())
		b:SetFrameLevel(b:GetFrameLevel() + 1)
		b.back:SetParent(b.rested)
	end
	b.spark = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	b.spark:SetBlendMode("ADD")
	b.spark:SetSize(8, HEIGHT * 2)
	b.spark:SetPoint("CENTER", b:GetStatusBarTexture(), "RIGHT")
	b.marks = {}
	for i = 1, 9 do b.marks[i] = HB.Style.Unsnapped(Kit.Solid(b, "OVERLAY", C.border)) end
	layMarks(b)
	b.text = HB.Style.Text(b, 10)
	b.text:SetDrawLayer("OVERLAY", 7)   -- over the marks and the spark
	b.text:SetPoint("CENTER")
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(def.title)
		for _, l in ipairs(self.lines or {}) do GameTooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bars[def.id] = b
	place(def)
end

local function element(def)
	local function placeAll()
		for _, d in ipairs(BARS) do place(d) end
		tell()
	end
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
		apply = function()
			placeAll()
			paint(def)
		end,
		-- shown while unlocked, so a hidden bar can be placed too
		preview = function()
			paint(def)
			tell()
		end,
	}
end

function HB.Test.DataBar(id) return bars[id] end

local function update()
	for _, def in ipairs(BARS) do place(def) end
	paintAll()
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^db") and not switching then update() end
	end)
	for _, def in ipairs(BARS) do
		build(def)
		HB.Unlock.Register(def.id .. "bar", element(def))
	end
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
		"ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "UPDATE_FACTION", "PLAYER_UPDATE_RESTING" }) do
		self:RegisterEvent(e, paintAll)
	end
	HB.DataBarsTop = function() return stackTop or 0 end
	self:RegisterCallback("ProfileChanged", update)
	self:RegisterCallback("PixelsChanged", function() for _, b in pairs(bars) do layMarks(b) end end)
	-- the game's bars through their manager: each bar container calls its parent's
	-- CheckForLayoutChange, so they keep the manager as parent
	if StatusTrackingBarManager then Kit.ParkBlizzard(StatusTrackingBarManager, function() return true end) end  -- blizzard: status-tracking-park
	paintAll()
end
