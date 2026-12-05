-- Temporary check, removed after one in-game test: can addon code feed the game's
-- cast and channel duration objects into a status bar's timer while in combat?
-- /hb castprobe shows a test bar and reports each cast or channel of the player or
-- the target in chat.
local HB = HaploBox

local M = HB.NewModule("castprobe", { title = "Cast bar check (temporary)" })

local bar

local function report(unit, kind)
	bar:Hide()   -- the last sample's bar goes first
	local read
	if kind == "channel" then read = UnitChannelDuration else read = UnitCastingDuration end
	if not read then HB.print("castprobe: no " .. kind .. " duration function") return end
	local ok, dur = pcall(read, unit)
	if not ok then
		HB.print(("castprobe: %s %s, read failed: %s"):format(unit, kind, tostring(dur)))
		return
	end
	local isSecret = HB.secret(dur)
	-- a secret is never compared: only a value known not to be secret is checked for nil
	if not isSecret and dur == nil then
		HB.print(("castprobe: %s %s, in combat: %s, no duration"):format(unit, kind, InCombatLockdown() and "yes" or "no"))
		return
	end
	local okBar, err = pcall(bar.SetTimerDuration, bar, dur)
	if okBar then bar:Show() end
	HB.print(("castprobe: %s %s, in combat: %s, read: ok%s, bar: %s"):format(unit, kind,
		InCombatLockdown() and "yes" or "no", isSecret and " (secret)" or "", okBar and "ok" or ("refused: " .. tostring(err))))
end

function M:OnEnable()
	local on = false
	self:RegisterSlash("castprobe", function()
		if not bar then
			bar = CreateFrame("StatusBar", nil, UIParent)
			bar:SetSize(220, 16)
			bar:SetPoint("CENTER", 0, -220)
			bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
			bar:SetStatusBarColor(1, 0.7, 0)
			bar:Hide()
		end
		on = not on
		if not on then bar:Hide() end
		HB.print("castprobe: " .. (on and "on: cast or let the target cast, in and out of combat" or "off"))
	end, "- temporary cast bar check")
	local function watch(kind)
		return function(unit) if on and (unit == "player" or unit == "target") then report(unit, kind) end end
	end
	self:RegisterEvent("UNIT_SPELLCAST_START", watch("cast"))
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", watch("channel"))
end
