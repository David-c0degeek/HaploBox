-- Meters: small windows with damage, healing, deaths or threat for the group, from
-- the game's own damage meter (C_DamageMeter) and threat API. In combat the game
-- hides the numbers and names from addons ("secret"): they go only to a status bar
-- or SetFormattedText, which show them, and are never compared, added or joined to
-- text in Lua then. The game already sorts the meter rows, so in combat they are
-- drawn in its order. Main game window only. On the leader, a warning when a team
-- member who is not the tank pulls aggro from the tank's target.
local HB = HaploBox

local KINDS = { "damage", "healing", "deaths", "threat" }
local KIND_TEXT = { damage = "Damage", healing = "Healing", deaths = "Deaths", threat = "Threat" }
local MAXWIN, ROWS, WIDTH, ROWH, TITLEH = 3, 8, 200, 14, 16

local M = HB.NewModule("meters", {
	title = "Meters (damage, healing, deaths, threat)",
	defaults = {
		meterWindows = "1",   -- how many windows, main game window only
		meterKind1 = "damage", meterKind2 = "healing", meterKind3 = "threat",
		meterSeg1 = "current", meterSeg2 = "current", meterSeg3 = "current",
		meterPos1 = nil, meterPos2 = nil, meterPos3 = nil,   -- { left, top } in UIParent units
		meterAggroAlert = true,
	},
	options = {
		combat = {
			{ "meterWindows", "cycle", "Meter windows", choices = { "0", "1", "2", "3" },
				text = { ["0"] = "none", ["1"] = "1", ["2"] = "2", ["3"] = "3" },
				help = "Only in the main game window. Click a window's title for damage, healing, deaths or threat; right-click for this fight or all fights. Move them in unlock mode." },
			{ "meterKind1", "cycle", "Meter window 1 shows", choices = KINDS, text = KIND_TEXT },
			{ "meterSeg1", "cycle", "Meter window 1 counts", choices = { "current", "overall" }, text = { current = "this fight", overall = "all fights" } },
			{ "meterKind2", "cycle", "Meter window 2 shows", choices = KINDS, text = KIND_TEXT },
			{ "meterSeg2", "cycle", "Meter window 2 counts", choices = { "current", "overall" }, text = { current = "this fight", overall = "all fights" } },
			{ "meterKind3", "cycle", "Meter window 3 shows", choices = KINDS, text = KIND_TEXT },
			{ "meterSeg3", "cycle", "Meter window 3 counts", choices = { "current", "overall" }, text = { current = "this fight", overall = "all fights" } },
			{ "meterAggroAlert", "toggle", "Warn when a team member pulls aggro from the tank", who = "leader",
				help = "In combat, on the tank's target. Needs a team tank in the party." },
		},
	},
})

local function secret(v) return HB.secret(v) and true or false end
local function plainNumber(v) return not secret(v) and type(v) == "number" end
-- a value for a sink, or the fallback when it is missing; a secret is never truth-tested
local function orDefault(v, fallback)
	if secret(v) then return v end
	if v == nil then return fallback end
	return v
end

-- 1234567 -> "1.2m"; only for plain numbers
local function short(n)
	if n >= 1e6 then return string.format("%.1fm", n / 1e6) end
	if n >= 1e4 then return string.format("%.0fk", n / 1e3) end
	if n >= 1e3 then return string.format("%.1fk", n / 1e3) end
	return string.format("%d", math.floor(n + 0.5))
end

-- text into a font string: a plain value as text, a secret through the game's format
local function put(fs, fmt, ...)
	if not pcall(fs.SetFormattedText, fs, fmt, ...) then fs:SetText("") end
end

-- ---------------------------------------------------------------- data
local SESSION = { current = 1, overall = 0 }   -- DamageMeterSessionType
local TYPE = { damage = 0, healing = 2, deaths = 9 }   -- DamageMeterType

local function enumValue(enum, key, fallback)
	local e = Enum and Enum[enum]
	return e and e[key] or fallback
end
local function sessionType(seg) return seg == "overall" and enumValue("DamageMeterSessionType", "Overall", 0) or enumValue("DamageMeterSessionType", "Current", 1) end
local function meterType(kind)
	if kind == "healing" then return enumValue("DamageMeterType", "HealingDone", TYPE.healing) end
	if kind == "deaths" then return enumValue("DamageMeterType", "Deaths", TYPE.deaths) end
	return enumValue("DamageMeterType", "DamageDone", TYPE.damage)
end

-- the sources of one meter, in the game's order, and how many (nil when unreadable)
local function sources(kind, seg)
	local DM = C_DamageMeter
	if not (DM and DM.GetCombatSessionFromType) then return nil end
	local ok, s = pcall(DM.GetCombatSessionFromType, sessionType(seg), meterType(kind))
	if not ok or type(s) ~= "table" then return nil end
	local src = s.combatSources
	if type(src) ~= "table" then return nil end
	local okN, n = pcall(function() return #src end)
	if not okN or not plainNumber(n) then return nil end
	return src, n
end

-- the party units that exist: player first
local function groupUnits()
	local out = { "player" }
	if IsInGroup() and not IsInRaid() then
		for i = 1, 4 do if UnitExists("party" .. i) then out[#out + 1] = "party" .. i end end
	end
	return out
end

-- the team tank's unit in my party, or nil
local function tankUnit()
	for _, u in ipairs(groupUnits()) do
		local name = HB.UnitIdent(u)
		if name and HB.IsTeamName(name) and HB.RoleOf(name) == "tank" then return u end
	end
end

-- the mob threat is read against: the tank's target, else mine
local function threatMob()
	local t = tankUnit()
	if t then return t == "player" and "target" or (t .. "target") end
	return "target"
end

local function threat(unit, mob)
	if not UnitDetailedThreatSituation then return nil end
	local ok, tanking, status, scaled = pcall(UnitDetailedThreatSituation, unit, mob)
	if not ok then return nil end
	return tanking, status, scaled, secret(tanking) or secret(status) or secret(scaled)
end

-- ---------------------------------------------------------------- windows
local windows = {}

local function kindOf(i) local k = HB.db["meterKind" .. i] return KIND_TEXT[k] and k or "damage" end
local function segOf(i) return HB.db["meterSeg" .. i] == "overall" and "overall" or "current" end

local function setRow(row, r, g, b)
	row.bar:SetStatusBarColor(r or 0.5, g or 0.5, b or 0.55, 0.85)
	row:Show()
end

local function nameInto(fs, name)
	if secret(name) then put(fs, "%s", name)
	elseif type(name) == "string" then fs:SetText((name:gsub("%-.*$", "")))
	else fs:SetText("?") end
end

local function paintMeter(w, kind, seg)
	local src, n = sources(kind, seg)
	local shown = 0
	if src then
		local top, max = src[1], nil
		if type(top) == "table" then max = top.totalAmount end
		for i = 1, math.min(ROWS, n) do
			local e, row = src[i], w.rows[i]
			if type(e) == "table" then
				shown = i
				local r, g, b = HB.Style.ClassColor(e.classFilename)
				nameInto(row.left, e.name)
				if kind == "deaths" then
					row.bar:SetMinMaxValues(0, 1)
					row.bar:SetValue(1)
					local t = e.deathTimeSeconds
					if plainNumber(t) then row.right:SetText(string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60)))
					else put(row.right, "%s", t) end
				else
					pcall(row.bar.SetMinMaxValues, row.bar, 0, orDefault(max, 1))
					pcall(row.bar.SetValue, row.bar, orDefault(e.totalAmount, 0))
					local total, ps = e.totalAmount, e.amountPerSecond
					if plainNumber(total) and plainNumber(ps) then
						row.right:SetText(short(total) .. " (" .. short(ps) .. ")")
					elseif not pcall(row.right.SetFormattedText, row.right, "%.0f (%.0f)", total, ps) then
						put(row.right, "%s (%s)", total, ps)
					end
				end
				setRow(row, r, g, b)
			end
		end
	end
	for i = shown + 1, ROWS do w.rows[i]:Hide() end
	-- the damage window also says who died in this fight
	if kind == "damage" then
		local dsrc, dn = sources("deaths", seg)
		if dsrc and dn > 0 then
			local first, name = dsrc[1], nil
			if type(first) == "table" then name = first.name end
			if dn == 1 and secret(name) then put(w.foot, "Died: %s", name)
			elseif dn == 1 and type(name) == "string" then w.foot:SetText("Died: " .. (name:gsub("%-.*$", "")))
			else w.foot:SetText("Deaths: " .. dn) end
			w.foot:Show()
			return shown
		end
	end
	w.foot:SetText("")
	w.foot:Hide()
	return shown
end

local function paintThreat(w)
	local mob = threatMob()
	local list, allPlain = {}, true
	if UnitExists(mob) then
		for _, u in ipairs(groupUnits()) do
			local tanking, status, scaled, hidden = threat(u, mob)
			if hidden or tanking ~= nil or status ~= nil or scaled ~= nil then
				if hidden then allPlain = false end
				list[#list + 1] = { unit = u, tanking = tanking, status = status, scaled = scaled }
			end
		end
	end
	if allPlain then
		table.sort(list, function(a, b) return (tonumber(a.scaled) or 0) > (tonumber(b.scaled) or 0) end)
	end
	for i = 1, ROWS do
		local e, row = list[i], w.rows[i]
		if e then
			local _, class = UnitClass(e.unit)
			local r, g, b = HB.Style.ClassColor(not secret(class) and class or nil)
			nameInto(row.left, HB.UnitIdent(e.unit) or "?")
			row.bar:SetMinMaxValues(0, 100)
			pcall(row.bar.SetValue, row.bar, orDefault(e.scaled, 0))
			if plainNumber(e.scaled) then
				row.right:SetText(string.format("%d%%", math.floor(e.scaled + 0.5)) .. ((not secret(e.tanking) and e.tanking) and " *" or ""))
			elseif not pcall(row.right.SetFormattedText, row.right, "%.0f%%", e.scaled) then
				put(row.right, "%s%%", e.scaled)
			end
			setRow(row, r, g, b)
		else
			row:Hide()
		end
	end
	w.foot:Hide()
	return #list
end

local function paint(i)
	local w = windows[i]
	if not w or not w:IsShown() then return end
	local kind, seg = kindOf(i), segOf(i)
	w.title:SetText(KIND_TEXT[kind] .. (kind ~= "threat" and (seg == "overall" and " - all fights" or " - this fight") or ""))
	local ok = pcall(kind == "threat" and paintThreat or paintMeter, w, kind, seg)
	if not ok then for r = 1, ROWS do w.rows[r]:Hide() end end
end
local function paintAll() for i = 1, MAXWIN do paint(i) end end
HB.PaintMeters = paintAll

local function cycleKind(i, step)
	local k = kindOf(i)
	for idx, v in ipairs(KINDS) do
		if v == k then HB.db["meterKind" .. i] = KINDS[(idx - 1 + step) % #KINDS + 1] break end
	end
	if HB.UpdateMeters then HB.UpdateMeters() end
end

-- a click on window i's title: left the next kind (Shift: back), right this fight / all fights
function HB.MeterTitleClick(i, button)
	if button == "RightButton" then
		HB.db["meterSeg" .. i] = segOf(i) == "overall" and "current" or "overall"
		if HB.UpdateMeters then HB.UpdateMeters() end
	else
		cycleKind(i, IsShiftKeyDown and IsShiftKeyDown() and -1 or 1)
	end
end

local function place(i)
	local w = windows[i]
	if not w then return end
	w:ClearAllPoints()
	local p = HB.db["meterPos" .. i]
	if p and p[1] and p[2] then w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	else w:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20 - (i - 1) * (WIDTH + 8), 220) end
end

local function create(i)
	if windows[i] then return windows[i] end
	local w = CreateFrame("Frame", "HaploBoxMeter" .. i, UIParent)
	w:SetSize(WIDTH, TITLEH + ROWS * ROWH + 16)
	HB.Style.Border(w, "bg", "border")
	local title = CreateFrame("Button", nil, w)
	title:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0)
	title:SetPoint("TOPRIGHT", w, "TOPRIGHT", 0, 0)
	title:SetHeight(TITLEH)
	title:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	title:SetScript("OnClick", function(_, button) HB.MeterTitleClick(i, button) end)
	w.titleButton = title
	w.title = title:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	w.title:SetPoint("LEFT", title, "LEFT", 6, 0)
	w.rows = {}
	for r = 1, ROWS do
		local row = CreateFrame("Frame", nil, w)
		row:SetSize(WIDTH - 4, ROWH - 1)
		row:SetPoint("TOPLEFT", w, "TOPLEFT", 2, -TITLEH - (r - 1) * ROWH)
		row.bar = CreateFrame("StatusBar", nil, row)
		row.bar:SetAllPoints()
		row.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		row.left = row:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		row.left:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.right = row:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		row.right:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		row:Hide()
		w.rows[r] = row
	end
	w.foot = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontDisableSmall")
	w.foot:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 6, 3)
	windows[i] = w
	place(i)
	return w
end

local previewing = false
local function wanted() return HB.Profiles.IsMainWindow() and tonumber(HB.db.meterWindows) or 0 end

local startTicker
local function update()
	if not M.enabled then return end
	local n = wanted()
	for i = 1, MAXWIN do
		if i <= n or (previewing and HB.Profiles.IsMainWindow() and i <= math.max(n, 1)) then create(i):Show()
		elseif windows[i] then windows[i]:Hide() end
	end
	paintAll()
	startTicker()
end
HB.UpdateMeters = update

-- ---------------------------------------------------------------- aggro warning
local warned, lastWarn = {}, {}

local function alertEligible()
	return HB.db.meterAggroAlert and HB.IAmLeader() and InCombatLockdown() and tankUnit() ~= nil
end

local function checkAggro()
	if not alertEligible() then return end
	local tank = tankUnit()
	local mob = threatMob()
	if not UnitExists(mob) then return end
	local _, tankStatus = threat(tank, mob)
	if not plainNumber(tankStatus) or tankStatus >= 3 then return end
	local okG, guid = pcall(UnitGUID, mob)
	if not okG or secret(guid) then guid = "?" end
	local now = GetTime()
	for _, u in ipairs(groupUnits()) do
		if u ~= tank then
			local name = HB.UnitIdent(u)
			if name and HB.IsTeamName(name) then
				local _, status = threat(u, mob)
				local key = name .. "@" .. tostring(guid)
				if plainNumber(status) and status >= 3 and not warned[key] and now - (lastWarn[name] or -1e9) >= 5 then
					warned[key], lastWarn[name] = true, now
					HB.print("|cffff4444" .. HB.ShortName(name) .. " has aggro|r")
					HB.PlaySound("aggroPulled")
				end
			end
		end
	end
end
HB.CheckAggro = checkAggro

-- ---------------------------------------------------------------- the combat ticker
local function threatShown()
	for i = 1, MAXWIN do
		if windows[i] and windows[i]:IsShown() and kindOf(i) == "threat" then return true end
	end
	return false
end

local tickGen, ticking = 0, false
local function tickWanted() return InCombatLockdown() and (threatShown() or alertEligible()) end
local function tick(gen)
	if gen ~= tickGen then return end   -- an older chain: the new one owns the flag
	if not tickWanted() then ticking = false return end
	checkAggro()
	if threatShown() then paintAll() end
	C_Timer.After(0.5, function() tick(gen) end)
end
-- starts the chain when it is wanted and not already running
startTicker = function()
	if ticking or not tickWanted() then return end
	ticking = true
	tickGen = tickGen + 1
	tick(tickGen)
end

-- the meter events come often in a fight: one repaint per half second at most
local paintDue = false
local function paintSoon()
	if paintDue then return end
	paintDue = true
	C_Timer.After(0.5, function() paintDue = false paintAll() end)
end

-- ---------------------------------------------------------------- unlock
local function unlockElement(i)
	return {
		title = "Meter " .. i,
		frame = function() return windows[i] end,
		place = function(left, top) HB.db["meterPos" .. i] = { left, top } place(i) end,
		reset = function() HB.db["meterPos" .. i] = nil place(i) end,
		preview = function(on) previewing = on update() end,
	}
end

function M:OnEnable()
	self:RegisterEvent("PLAYER_ENTERING_WORLD", update)
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", update)
	-- the team, its roles or its leader may have changed: repaint, and the warning may
	-- have become possible in the middle of a fight
	local function teamChanged() paintSoon() startTicker() end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", teamChanged)
	-- threat follows the mob: my target, or the tank's
	self:RegisterEvent("PLAYER_TARGET_CHANGED", paintSoon)
	self:RegisterEvent("UNIT_TARGET", function(unit)
		if unit == "player" or (type(unit) == "string" and unit:match("^party%d$")) then paintSoon() end
	end)
	self:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", paintSoon)
	self:RegisterEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED", paintSoon)
	self:RegisterEvent("DAMAGE_METER_RESET", paintSoon)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", function() C_Timer.After(0, startTicker) end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		tickGen, ticking = tickGen + 1, false
		warned, lastWarn = {}, {}
		paintAll()
	end)
	self:RegisterCallback("ProfileChanged", update)
	for i = 1, MAXWIN do HB.Unlock.Register("meter" .. i, unlockElement(i)) end
	C_Timer.After(0, update)   -- once this part has started
	hooksecurefunc(HB, "LayoutPartyFrame", teamChanged)   -- team, role or leader changes
end
