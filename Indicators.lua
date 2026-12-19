-- Extra displays on the team frame rows, all from the game's own unit data (no addon
-- messages): incoming heals on the health bar and a slim cast/channel bar.
-- Display only: nothing here targets or casts.
-- Values the client marks secret are never compared or used in arithmetic: the bars
-- take them as they are, and nothing is guessed.
local HB = HaploBox

local function noMouse(f) if f.EnableMouse then f:EnableMouse(false) end return f end

-- ---------------------------------------------------------------- incoming heals
-- A bar from the end of the health fill, as wide as the health bar, gets the client's
-- incoming heals and the maximum health as they come: secret numbers too, since a status
-- bar takes them and Lua never reads them. Its holder clips what runs past full health.
local function updatePrediction(r)
	local u, inc = r.unit, r.incoming
	if not (HB.db.teamHealPrediction and u and UnitExists(u) and UnitGetIncomingHeals) then return inc:Hide() end
	-- unit state can be restricted too: unknown state shows nothing
	local connected, dead = HB.Call(UnitIsConnected, u), HB.Call(UnitIsDeadOrGhost, u)
	if connected ~= true or dead ~= false then return inc:Hide() end
	local ok, m, incoming = pcall(function() return UnitHealthMax(u), UnitGetIncomingHeals(u) end)
	if not ok or type(m) ~= "number" or type(incoming) ~= "number" then return inc:Hide() end
	inc:SetMinMaxValues(0, m)
	inc:SetValue(incoming)
	inc:Show()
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
	-- under the health bar, so the health text stays on top: the health background moves
	-- into the holder, under the incoming bar
	local holder = noMouse(CreateFrame("Frame", nil, r))
	holder:SetAllPoints(r.health)
	holder:SetClipsChildren(true)
	r.health.back:SetParent(holder)
	local inc = noMouse(CreateFrame("StatusBar", nil, holder))
	local fill = r.health:GetStatusBarTexture()
	inc:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	inc:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
	inc:SetWidth(r.health:GetWidth())
	r.health:HookScript("OnSizeChanged", function(_, w) inc:SetWidth(w) end)
	inc:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	inc:SetStatusBarColor(T.health[1], T.health[2], T.health[3], 0.45)
	holder:SetFrameLevel(r.health:GetFrameLevel())
	inc:SetFrameLevel(holder:GetFrameLevel() + 1)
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
	r.incoming:Hide()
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
