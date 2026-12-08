-- Extra displays on the team frame rows, all from the game's own unit data (no addon
-- messages): incoming heals on the health bar (#11) and a slim cast/channel bar
-- (#13). Display only: nothing here targets or casts.
-- Values the client marks secret are never compared or used in arithmetic; the
-- display then shows nothing rather than a guess.
local HB = HaploBox
local secret = HB.secret

local function num(v) return type(v) == "number" and not secret(v) end

local function safeCall(fn, ...)
	if not fn then return nil end
	local ok, a, b, c, d, e = pcall(fn, ...)
	if ok then return a, b, c, d, e end
end

local function noMouse(f) if f.EnableMouse then f:EnableMouse(false) end return f end

-- ---------------------------------------------------------------- incoming heals
-- A second bar under the health fill shows health + incoming heals. The row's own
-- health background is hidden only while that bar shows, so without data the
-- health bar looks exactly as before.
local function setPrediction(r, value, maxValue)
	local inc = r.incoming
	if not value then
		inc:Hide()
		r.health.back:SetAlpha(1)
		return
	end
	inc:SetMinMaxValues(0, maxValue)
	inc:SetValue(value)
	inc:Show()
	r.health.back:SetAlpha(0)
end

local function updatePrediction(r)
	local u = r.unit
	if not (HB.db.teamHealPrediction and u and UnitExists(u)) then return setPrediction(r) end
	-- the client's own numbers whenever it has the API (even nil or secret); the
	-- team's announcements (Heals.lua) only where the API does not exist
	local source = UnitGetIncomingHeals
	if not source then
		if not HB.TeamIncoming then return setPrediction(r) end
		source = function() return HB.TeamIncoming(r.name or HB.UnitIdent(u)) end
	end
	-- unit state can be restricted too: unknown state shows nothing
	local connected, dead = safeCall(UnitIsConnected, u), safeCall(UnitIsDeadOrGhost, u)
	if secret(connected) or secret(dead) or connected == false or dead then return setPrediction(r) end
	local h, m, incoming = safeCall(UnitHealth, u), safeCall(UnitHealthMax, u), safeCall(source, u)
	if not (num(h) and num(m) and num(incoming)) or m <= 0 or incoming <= 0 then return setPrediction(r) end
	setPrediction(r, math.min(m, h + incoming), m)
end
HB.UpdateHealPrediction = updatePrediction

-- ---------------------------------------------------------------- cast bar
-- the unit kit's cast bar driver (HB.Kit.ShowCast) on a slim bar under the health
local function updateCast(r)
	local u = r.unit
	if not (HB.db.teamCastBars and u and UnitExists(u)) then return HB.Kit.StopCast(r.cast) end
	HB.Kit.ShowCast(r.cast, u)
end

-- ---------------------------------------------------------------- hooks
local function create(r)
	local T = HB.Style.COLORS
	local inc = noMouse(CreateFrame("StatusBar", nil, r))
	inc:SetAllPoints(r.health)
	inc:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	inc:SetStatusBarColor(T.health[1], T.health[2], T.health[3], 0.45)
	inc.back = inc:CreateTexture(nil, "BACKGROUND")
	inc.back:SetAllPoints()
	inc.back:SetColorTexture(T.healthBg[1], T.healthBg[2], T.healthBg[3], T.healthBg[4] or 1)
	inc:SetFrameLevel(r.health:GetFrameLevel())
	r.health:SetFrameLevel(inc:GetFrameLevel() + 1)
	inc:Hide()
	r.incoming = inc

	local cast = noMouse(CreateFrame("StatusBar", nil, r))
	cast:SetPoint("BOTTOMLEFT", r.health, "BOTTOMLEFT")
	cast:SetPoint("BOTTOMRIGHT", r.health, "BOTTOMRIGHT")
	cast:SetHeight(3)
	cast:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	cast:SetMinMaxValues(0, 1)
	cast:SetFrameLevel(r.health:GetFrameLevel() + 2)
	cast:Hide()
	r.cast = cast

end

local function clear(r)
	if not r.incoming then return end
	setPrediction(r)
	HB.Kit.StopCast(r.cast)
end

local function refresh(r)
	updatePrediction(r)
	updateCast(r)
end

table.insert(HB.RowHooks.create, create)
table.insert(HB.RowHooks.clear, clear)
table.insert(HB.RowHooks.refresh, refresh)

for _, e in ipairs({ "UNIT_HEAL_PREDICTION", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_FLAGS" }) do
	HB.AddRowEvent(e, updatePrediction)
end
for _, e in ipairs({
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP",
}) do
	HB.AddRowEvent(e, updateCast)
end
