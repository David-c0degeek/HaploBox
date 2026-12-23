-- Meters: small windows with damage, healing, deaths or threat for the group, from
-- the game's own damage meter (C_DamageMeter) and threat API. In combat the game
-- hides the numbers and names from addons ("secret"): they go only to a status bar
-- or SetFormattedText, which show them, and are never compared, added or joined to
-- text in Lua then. The game already sorts the meter rows, so in combat they are
-- drawn in its order. Where they show: meterShowOn (HB.ShownOn). On the leader, a warning when a team
-- member who is not the tank pulls aggro from the tank's target.
local HB = HaploBox

local KINDS = { "damage", "healing", "deaths", "threat" }
local KIND_TEXT = { damage = "Damage", healing = "Healing", deaths = "Deaths", threat = "Threat" }
local MAXWIN, ROWS, WIDTH, ROWH, TITLEH = 3, 8, 200, 14, 16   -- ROWS, WIDTH: a window's default size
local B = HB.Profiles.METER                                       -- resize bounds (unlock mode)
local MINROWS, MAXROWS, MINW, MAXW = B.minRows, B.maxRows, B.minW, B.maxW

local M = HB.NewModule("meters", {
	title = "Meters (damage, healing, deaths, threat)",
	help = "Small windows with damage, healing, deaths and threat.",
	defaults = {
		meterWindows = "1",   -- how many windows
		meterShowOn = "main", -- where: the Main view, the leader only or every character
		meterKind1 = "damage", meterKind2 = "healing", meterKind3 = "threat",
		meterSeg1 = "current", meterSeg2 = "current", meterSeg3 = "current",
		meterAggroAlert = true,
		meterAutoClear = true, -- clear the meters 5 minutes after a fight, unless another starts
	},
	options = {
		combat = {
			{ "meterWindows", "cycle", "Meter windows", choices = { "0", "1", "2", "3" },
				text = { ["0"] = "none", ["1"] = "1", ["2"] = "2", ["3"] = "3" },
				help = "Click a window's title for damage, healing, deaths or threat; right-click for this fight or all fights. Drag a window's title to move it; resize them in unlock mode." },
			{ "meterShowOn", "cycle", "Meters show on", choices = { "main", "leader", "all" },
				text = { main = "the Main view", leader = "the leader only", all = "every character" },
				help = "The Main view: characters you switched to the Main view. The leader only: the character that leads now, in either view." },
			{ "meterAutoClear", "toggle", "Clear the meters 5 minutes after a fight",
				help = "Unless another fight starts first; also 5 minutes after a login or /reload. The Clear button on a meter window's title clears them at once, out of combat. Both clear the game's own damage meter too (it is the same data)." },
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

local secret = HB.secret
local function plainNumber(v) return not secret(v) and type(v) == "number" end
-- a value for a sink, or the fallback when it is missing; a secret is never truth-tested
local function orDefault(v, fallback)
	if secret(v) then return v end
	if v == nil then return fallback end
	return v
end

-- text into a font string: a plain value as text, a secret through the game's format
local function put(fs, fmt, ...)
	if not pcall(fs.SetFormattedText, fs, fmt, ...) then fs:SetText("") end
end

-- ---------------------------------------------------------------- data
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

-- me and the party units that exist (never raid units)
local function partyWithMe()
	local out = { "player" }
	if IsInGroup() and not IsInRaid() then
		for _, u in ipairs(HB.PartyUnits()) do out[#out + 1] = u end
	end
	return out
end

-- the team tank's unit in my party, or nil
local function tankUnit()
	for _, u in ipairs(partyWithMe()) do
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
	elseif type(name) == "string" then fs:SetText((HB.ShortName(name)))
	else fs:SetText("?") end
end

local function paintMeter(w, kind, seg)
	local src, n = sources(kind, seg)
	local shown = 0
	if src then
		local top, max = src[1], nil
		if type(top) == "table" then max = top.totalAmount end
		for i = 1, math.min(w.n, n) do
			local e, row = src[i], w.rows[i]
			if type(e) == "table" then
				shown = i
				local r, g, b = HB.Style.ClassColor(e.classFilename)
				nameInto(row.left, e.name)
				if kind == "deaths" then
					row.bar:SetMinMaxValues(0, 1)
					row.bar:SetValue(1)
					local t = e.deathTimeSeconds
					if plainNumber(t) then row.right:SetText(HB.MinSec(t))
					else put(row.right, "%s", t) end
				else
					pcall(row.bar.SetMinMaxValues, row.bar, 0, orDefault(max, 1))
					pcall(row.bar.SetValue, row.bar, orDefault(e.totalAmount, 0))
					-- both amounts in the client's short form: a hidden number gives a hidden
					-- text; no numbers when one is missing
					-- blizzard: short-numbers
					local okT, total = HB.PCall(AbbreviateNumbers, e.totalAmount)
					-- the client's short form keeps every decimal of a number under a thousand:
					-- cut to two
					local rate = e.amountPerSecond
					if plainNumber(rate) then
						local hundredths = math.floor(rate * 100)
						-- an exact hundredth can multiply to just under it (0.29 * 100)
						if (hundredths + 1) / 100 == rate then hundredths = hundredths + 1 end
						rate = hundredths / 100
					end
					local okP, ps = HB.PCall(AbbreviateNumbers, rate)
					if okT and okP then put(row.right, "%s (%s)", total, ps) else row.right:SetText("") end
				end
				setRow(row, r, g, b)
			end
		end
	end
	for i = shown + 1, MAXROWS do w.rows[i]:Hide() end
	-- the damage window also says who died in this fight
	if kind == "damage" then
		local dsrc, dn = sources("deaths", seg)
		if dsrc and dn > 0 then
			local first, name = dsrc[1], nil
			if type(first) == "table" then name = first.name end
			if dn == 1 and secret(name) then put(w.foot, "Died: %s", name)
			elseif dn == 1 and type(name) == "string" then w.foot:SetText("Died: " .. HB.ShortName(name))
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
		for _, u in ipairs(partyWithMe()) do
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
	for i = 1, MAXROWS do
		local e, row = list[i], w.rows[i]
		if e and i <= w.n then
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
	w.title:SetText(KIND_TEXT[kind] .. (kind ~= "threat" and (seg == "overall" and " - all fights" or " - this fight") or "")
		.. (i > (tonumber(HB.db.meterWindows) or 0) and " (off)" or ""))
	local ok, count = pcall(kind == "threat" and paintThreat or paintMeter, w, kind, seg)
	if not ok then   -- nothing half-painted stays: rows and the death line go
		for r = 1, MAXROWS do w.rows[r]:Hide() end
		w.foot:SetText("")
		w.foot:Hide()
	end
	w.hbBorder.bg:SetAlpha(ok and (count > 0 or w.foot:IsShown()) and 1 or 0.38)
end
local function paintAll() for i = 1, MAXWIN do paint(i) end end
HB.Test.PaintMeters = paintAll

local function cycleKind(i, step)
	local k = kindOf(i)
	for idx, v in ipairs(KINDS) do
		if v == k then HB.SetOption("meterKind" .. i, KINDS[(idx - 1 + step) % #KINDS + 1]) break end
	end
end

-- a click on window i's title: left the next kind (Shift: back), right this fight / all fights
local function meterTitleClick(i, button)
	if button == "RightButton" then
		HB.SetOption("meterSeg" .. i, segOf(i) == "overall" and "current" or "overall")
	else
		cycleKind(i, IsShiftKeyDown and IsShiftKeyDown() and -1 or 1)
	end
end

local clamp = HB.Clamp
local function height(n) return TITLEH + n * ROWH + 16 end

-- the saved top-left corner of window i, or nil (the default place)
local function savedCorner(i)
	local p = HB.Profiles.CheckLayout("meterPos" .. i, HB.layout["meterPos" .. i])
	if p then return p[1], p[2] end
end
-- where a window of this size may stand: the corner moved onto the screen (the saved
-- corner itself is never rewritten)
local function onScreen(l, t, wd, h)
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if sw then l = clamp(l, 0, math.max(0, sw - wd), 0) end
	if sh then t = clamp(t, math.min(h, sh), sh, math.min(h, sh)) end
	return l, t
end
-- the largest size that keeps a window standing at corner l, t on the screen (its
-- corner grip reachable), never below the minimum. No corner: the bounds alone.
local function caps(l, t)
	local maxW, maxN = MAXW, MAXROWS
	if l then
		l, t = onScreen(l, t, MINW, height(MINROWS))
		local sw = UIParent:GetWidth()
		if sw then maxW = math.max(MINW, math.min(maxW, math.floor(sw - l))) end
		maxN = math.max(MINROWS, math.min(maxN, math.floor((t - TITLEH - 16) / ROWH)))
	end
	return maxW, maxN
end
-- a width and row count within the bounds and the room at corner l, t
local function fit(wd, n, l, t)
	local maxW, maxN = caps(l, t)
	return clamp(wd, MINW, maxW, MINW), clamp(n, MINROWS, maxN, MINROWS)
end
-- ---------------------------------------------------------------- docking
-- Windows click together in unlock mode: a window docked to another (meterDock) hangs
-- on one of its sides, off units along that edge, and moves with it. The windows that
-- hang together are a unit; its root keeps the saved corner.
local OPPOSITE = { right = "left", left = "right", below = "above", above = "below" }
local function rawDock(i)
	local d = HB.Profiles.CheckLayout("meterDock" .. i, HB.layout["meterDock" .. i])
	if d then return d.to, d.side, d.off end
end
-- window i's dock (to, side, off) when it is valid and leads to a root (a loop: none)
local function dockOf(i)
	local to, side, off = rawDock(i)
	if not to then return nil end
	local seen, j = { [i] = true }, to
	while j do
		if seen[j] then return nil end
		seen[j] = true
		j = rawDock(j)
	end
	return to, side, off
end
local function children(i)
	local out = {}
	for j = 1, MAXWIN do if dockOf(j) == i then out[#out + 1] = j end end
	return out
end
local function rootOf(i)
	local to = dockOf(i)
	while to do i, to = to, dockOf(to) end
	return i
end
-- the windows of i's unit, as a set
local function unitOf(i)
	local r, set = rootOf(i), {}
	for j = 1, MAXWIN do if rootOf(j) == r then set[j] = true end end
	return set
end
local function lone(i) return not dockOf(i) and #children(i) == 0 end
-- window i and every window joined to it by docks above and below (column) or left and
-- right (row), as a set
local function linked(i, column)
	local set, todo = { [i] = true }, { i }
	local function along(side) return (side == "below" or side == "above") == column end
	while #todo > 0 do
		local j = table.remove(todo)
		local to, side = dockOf(j)
		local near = {}
		if to and along(side) then near[#near + 1] = to end
		for _, c in ipairs(children(j)) do
			local _, cs = dockOf(c)
			if along(cs) then near[#near + 1] = c end
		end
		for _, k in ipairs(near) do
			if not set[k] then set[k], todo[#todo + 1] = true, k end
		end
	end
	return set
end

-- window i's width and row count from the profile (a window on its own also fits the
-- room at its corner; in a unit the unit as a whole is kept on the screen)
local function dims(i)
	local wd, n = tonumber(HB.layout["meterW" .. i]), tonumber(HB.layout["meterRows" .. i])
	wd, n = HB.Finite(wd), HB.Finite(n)
	wd = wd and math.floor(wd + 0.5) or WIDTH
	n = n and math.floor(n + 0.5) or ROWS
	if lone(i) then return fit(wd, n, savedCorner(i)) end
	return fit(wd, n)
end

-- a unit's extent around its root's top-left corner (x right, y up)
local function extent(r)
	local minX, maxX, minY, maxY = 0, 0, 0, 0
	local function walk(i, x, y)
		local wd, n = dims(i)
		local h = height(n)
		minX, maxX = math.min(minX, x), math.max(maxX, x + wd)
		minY, maxY = math.min(minY, y - h), math.max(maxY, y)
		for _, j in ipairs(children(i)) do
			local _, side, off = dockOf(j)
			local cw, cn = dims(j)
			if side == "right" then walk(j, x + wd, y - off)
			elseif side == "left" then walk(j, x - cw, y - off)
			elseif side == "below" then walk(j, x + off, y - h)
			else walk(j, x + off, y + height(cn)) end
		end
	end
	walk(r, 0, 0)
	return minX, maxX, minY, maxY
end

local create
local function place(i)
	local w = windows[i]
	if not w then return end
	w:ClearAllPoints()
	local to, side, off = dockOf(i)
	if to then
		local p = create(to)   -- also when that window is switched off: it holds the unit
		if side == "right" then w:SetPoint("TOPLEFT", p, "TOPRIGHT", 0, -off)
		elseif side == "left" then w:SetPoint("TOPRIGHT", p, "TOPLEFT", 0, -off)
		elseif side == "below" then w:SetPoint("TOPLEFT", p, "BOTTOMLEFT", off, 0)
		else w:SetPoint("BOTTOMLEFT", p, "TOPLEFT", off, 0) end
		return
	end
	local l, t = savedCorner(i)
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	local wd, n = dims(i)
	if not l then
		if lone(i) or not sw then
			w:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20 - (i - 1) * (WIDTH + 8), 220)
			return
		end
		l, t = sw - 20 - (i - 1) * (WIDTH + 8) - wd, 220 + height(n)   -- the default place
	end
	if lone(i) then
		w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", onScreen(l, t, wd, height(n)))
		return
	end
	-- a unit: all of it on the screen when it fits; one bigger than the screen may
	-- move as far as its overflow, so every member can be brought into view
	local minX, maxX, minY, maxY = extent(i)
	local function within(v, a, b) return clamp(v, math.min(a, b), math.max(a, b), math.min(a, b)) end
	if sw then l = within(l, -minX, sw - maxX) end
	if sh then t = within(t, -minY, sh - maxY) end
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end

-- the window's size and its rows' width; rows past the count are hidden
local function layout(i)
	local w = windows[i]
	if not w then return end
	local wd, n = dims(i)
	w.n = n
	w:SetSize(wd, height(n))
	for r = 1, MAXROWS do
		w.rows[r]:SetWidth(wd - 4)
		if r > n then w.rows[r]:Hide() end
	end
end

-- Clear: the game's damage meter forgets every fight (its own meter window too); out of combat
local function clearMeters()
	if InCombatLockdown() or not (C_DamageMeter and C_DamageMeter.ResetAllCombatSessions) then return end
	C_DamageMeter.ResetAllCombatSessions()
	paintAll()
end
local function showClearButtons()
	for _, w in pairs(windows) do w.clear:SetShown(not InCombatLockdown()) end
end

local function fitClear(b)
	local fs = b.label
	local width = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	b:SetWidth(math.max(44, math.ceil(width) + 14))
end

function create(i)
	if windows[i] then return windows[i] end
	local w = CreateFrame("Frame", "HaploBoxMeter" .. i, UIParent)
	w:SetSize(WIDTH, TITLEH + ROWS * ROWH + 16)
	HB.Style.Border(w, "bg", "border")
	local title = CreateFrame("Button", nil, w)
	title:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0)
	title:SetPoint("TOPRIGHT", w, "TOPRIGHT", 0, 0)
	title:SetHeight(TITLEH)
	title:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	title:SetScript("OnClick", function(_, button) meterTitleClick(i, button) end)
	w.titleButton = title
	w:SetClampedToScreen(true)
	HB.Unlock.DragBy(title, w, "meter" .. i)
	HB.Kit.Solid(title, "BACKGROUND", HB.Style.COLORS.footer):SetAllPoints()
	w.title = HB.Style.Title(title, "Small")
	w.title:SetPoint("LEFT", title, "LEFT", 6, 0)
	w.clear = HB.UI.Button(title, "Clear", 48, HB.UI.SLIM_H)
	w.clear.label:SetFontObject("HaploBoxGameFontHighlightSmall")
	fitClear(w.clear)
	w.clear:SetPoint("RIGHT", title, "RIGHT", -3, 0)
	w.clear:SetScript("OnClick", clearMeters)
	w.clear:HookScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Clear the meters: every fight, the game's own meter too")
		GameTooltip:Show()
	end)
	w.clear:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	w.clear:SetShown(not InCombatLockdown())
	-- the title stops at the button and shortens with "..." on a narrow window
	w.title:SetPoint("RIGHT", w.clear, "LEFT", -2, 0)
	w.title:SetJustifyH("LEFT")
	w.title:SetWordWrap(false)
	w.rows = {}
	for r = 1, MAXROWS do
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
	layout(i)
	place(i)
	return w
end

local previewing = false
local function here() return HB.ShownOn("meterShowOn", HB.Profiles.IsMainView) end
local function wanted() return here() and tonumber(HB.db.meterWindows) or 0 end

-- the automatic clear: CLEAR_AFTER seconds after a fight's end or a login, unless a
-- fight starts first; it clears only where the meters still show and the setting is on
local CLEAR_AFTER, clearGen = 300, 0
local function stopAutoClear() clearGen = clearGen + 1 end
local function startAutoClear()
	stopAutoClear()
	local gen = clearGen
	C_Timer.After(CLEAR_AFTER, function()
		if gen == clearGen and M.enabled and HB.db.meterAutoClear and wanted() > 0 then clearMeters() end
	end)
end

local startTicker
local function update()
	if not M.enabled then return end
	local n = wanted()
	-- a profile switch may bring other sizes, corners and docks: sizes first, then places
	for i = 1, MAXWIN do if windows[i] then layout(i) end end
	for i = 1, MAXWIN do if windows[i] then place(i) end end
	for i = 1, MAXWIN do
		-- unlock mode shows every window where meters show, also one switched off, so it
		-- can be placed for later
		if i <= n or (previewing and here()) then create(i):Show()
		elseif windows[i] then windows[i]:Hide() end
	end
	paintAll()
	startTicker()
end
HB.Test.UpdateMeters = update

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
	for _, u in ipairs(partyWithMe()) do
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
local sizing   -- a resize in progress: the window, its start size and the saved values before it

-- every window's size, then its place (a docked one follows its parent), then paint
local function placeAll()
	for j = 1, MAXWIN do if windows[j] then layout(j) end end
	for j = 1, MAXWIN do if windows[j] then place(j) end end
	paintAll()
end
-- window j's top-left corner in UIParent units, or nil
local function topLeft(j)
	local l, b, _, h = HB.Unlock.RectOf(windows[j])
	if l then return l, b + h end
end
local function setDock(j, to, side, off)
	HB.layout["meterDock" .. j] = to and { to = to, side = side, off = math.floor(off + 0.5) } or nil
end
-- makes i the root of its unit: every dock on the way up turns around
local function reroot(i)
	local edges, j = {}, i
	while true do
		local to, side, off = dockOf(j)
		if not to then break end
		edges[#edges + 1] = { child = j, parent = to, side = side, off = off }
		j = to
	end
	if #edges == 0 then return end
	setDock(i, nil)
	for _, e in ipairs(edges) do setDock(e.parent, e.child, OPPOSITE[e.side], -e.off) end
end
-- true when a window of set a covers part of a window of set b (shared edges do not)
local function overlaps(a, b)
	for x in pairs(a) do
		local xl, xt = topLeft(x)
		for y in pairs(b) do
			local yl, yt = topLeft(y)
			if xl and yl then
				local xw, xh, yw, yh = windows[x]:GetWidth(), windows[x]:GetHeight(), windows[y]:GetWidth(), windows[y]:GetHeight()
				if math.min(xl + xw, yl + yw) - math.max(xl, yl) > 0.5
					and math.min(xt, yt) - math.max(xt - xh, yt - yh) > 0.5 then return true end
			end
		end
	end
	return false
end
-- after a drop with Snap on: window i docks to a window of another unit whose edge it
-- now touches, unless the two units would cover each other
local function tryDock(i)
	if not HB.Unlock.snap then return end
	local mine = unitOf(i)
	local wl, wt = topLeft(i)
	if not wl then return end
	local ww, wh = windows[i]:GetWidth(), windows[i]:GetHeight()
	for o = 1, MAXWIN do
		local ow = windows[o]
		if not mine[o] and ow and ow:IsShown() then
			local ol, ot = topLeft(o)
			if ol then
				local w2, h2 = ow:GetWidth(), ow:GetHeight()
				local vOver = wt > ot - h2 and wt - wh < ot
				local hOver = wl < ol + w2 and wl + ww > ol
				local side, off
				if vOver and math.abs(wl - (ol + w2)) <= 1 then side, off = "right", ot - wt
				elseif vOver and math.abs(wl + ww - ol) <= 1 then side, off = "left", ot - wt
				elseif hOver and math.abs(wt - (ot - h2)) <= 1 then side, off = "below", wl - ol
				elseif hOver and math.abs(wt - wh - ot) <= 1 then side, off = "above", wl - ol
				end
				if side and not overlaps(mine, unitOf(o)) then
					reroot(i)
					setDock(i, o, side, off)
					HB.layout["meterPos" .. i] = nil   -- its place comes from the unit now
					placeAll()
					return
				end
			end
		end
	end
end
-- every meter key, for undo: a move can touch the whole unit and the docks
local ALL_KEYS = {}
for j = 1, MAXWIN do
	for _, k in ipairs({ "meterPos", "meterW", "meterRows", "meterDock" }) do ALL_KEYS[#ALL_KEYS + 1] = k .. j end
end

local function unlockElement(i)
	local wKey, nKey, pKey = "meterW" .. i, "meterRows" .. i, "meterPos" .. i
	return {
		title = "Meter " .. i,
		frame = function() return windows[i] end,
		-- a window in a unit moves the whole unit; a drop that touches another window's
		-- edge docks it there. A move may also give a window room for its saved size again.
		place = function(left, top, how)
			local r = rootOf(i)
			local cl, ct = topLeft(i)
			local rl, rt = topLeft(r)
			if r ~= i and cl and rl then
				HB.layout["meterPos" .. r] = { rl + (left - cl), rt + (top - ct) }
			else
				HB.layout["meterPos" .. r] = { left, top }
			end
			placeAll()
			if how == "drop" then tryDock(i) end
		end,
		-- back to its default: its own place, size and dock (windows docked to it stay)
		reset = function()
			HB.Profiles.ResetLayout({ pKey, wKey, nKey, "meterDock" .. i })
			-- the standard's dock would close a loop with a window docked to this one: none
			if HB.layout["meterDock" .. i] and not dockOf(i) then setDock(i, nil) end
			placeAll()
		end,
		keys = ALL_KEYS,
		apply = placeAll,
		unit = function()
			local set = {}
			for j in pairs(unitOf(i)) do set["meter" .. j] = true end
			return set
		end,
		extra = {
			text = "Unlink",
			shown = function() return dockOf(i) ~= nil end,
			-- off its unit where it stands; windows docked to it stay with it
			click = function()
				local l, t = topLeft(i)
				setDock(i, nil)
				if l then HB.layout[pKey] = { l, t } end
				placeAll()
			end,
		},
		preview = function(on) previewing = on update() end,
		resize = {
			start = function()
				local w = windows[i]
				if not w then return end
				local wd, n = dims(i)
				sizing = { i = i, w = wd, n = n, old = {} }
				-- windows that share an edge with it take the same size along that edge:
				-- above and below the same width, left and right the same rows
				sizing.cols, sizing.rows = linked(i, true), linked(i, false)
				for j in pairs(sizing.cols) do sizing.old["meterW" .. j] = HB.layout["meterW" .. j] end
				for j in pairs(sizing.rows) do sizing.old["meterRows" .. j] = HB.layout["meterRows" .. j] end
				-- the top-left corner stays put: a window on its own still at its default
				-- place keeps its current corner, saved on the first real change (undone by
				-- a cancel); in a unit the unit keeps its place
				if not HB.layout[pKey] and lone(i) then
					local l, t = topLeft(i)
					if l then sizing.corner = { l, t } end
				end
			end,
			-- dx, dy: how far the corner moved, in UIParent units (y up). Nothing is saved
			-- until the size really changes, so a click on the grip changes nothing.
			drag = function(dx, dy)
				if not sizing or sizing.i ~= i then return end
				-- the size that fits at the corner the window will stand at
				local l, t
				if lone(i) then
					l, t = savedCorner(i)
					if not l and sizing.corner then l, t = sizing.corner[1], sizing.corner[2] end
				end
				local nw, nn = fit(math.floor(sizing.w + dx + 0.5), sizing.n + math.floor(-dy / ROWH + 0.5), l, t)
				if not sizing.changed then
					if nw == sizing.w and nn == sizing.n then return end   -- no room or no motion
					sizing.changed = true
					if sizing.corner then
						sizing.madePos = true
						HB.layout[pKey] = sizing.corner
					end
				end
				-- an axis left at its starting size keeps its saved value (a window held
				-- smaller by the screen edge keeps its wish for when it moves inward)
				for j in pairs(sizing.cols) do
					HB.layout["meterW" .. j] = nw ~= sizing.w and nw or sizing.old["meterW" .. j]
				end
				for j in pairs(sizing.rows) do
					HB.layout["meterRows" .. j] = nn ~= sizing.n and nn or sizing.old["meterRows" .. j]
				end
				placeAll()   -- windows docked to it follow its edges
			end,
			stop = function() sizing = nil end,
			cancel = function()
				if not sizing or sizing.i ~= i then return end
				for j in pairs(sizing.cols) do HB.layout["meterW" .. j] = sizing.old["meterW" .. j] end
				for j in pairs(sizing.rows) do HB.layout["meterRows" .. j] = sizing.old["meterRows" .. j] end
				if sizing.madePos then HB.layout[pKey] = nil end
				sizing = nil
				placeAll()
			end,
		},
	}
end

function M:OnEnable()
	self:RegisterCallback("StyleChanged", function()
		for _, w in pairs(windows) do fitClear(w.clear) end
	end)
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key == "meterAutoClear" and not HB.db.meterAutoClear then stopAutoClear() end
		if key:match("^meter") and not switching then update() end
	end)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload)
		if login or reload then startAutoClear() end   -- not on a zone change
		update()
	end)
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", update)
	self:RegisterCallback("MainViewChanged", update)   -- where meters show (meterShowOn)
	self:RegisterCallback("TeamChanged", update)   -- team, role or leader changes (update repaints and starts the warning)
	-- the team, its roles or its leader may have changed: repaint, and the warning may
	-- have become possible in the middle of a fight
	local function teamChanged() paintSoon() startTicker() end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", teamChanged)
	-- a group member's name read late (the tank's, for one)
	self:RegisterEvent("UNIT_NAME_UPDATE", function(unit) if HB.IsGroupUnit(unit) then teamChanged() end end)
	-- threat follows the mob: my target, or the tank's
	self:RegisterEvent("PLAYER_TARGET_CHANGED", paintSoon)
	self:RegisterEvent("UNIT_TARGET", function(unit)
		if unit == "player" or (type(unit) == "string" and unit:match("^party%d$")) then paintSoon() end
	end)
	self:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", paintSoon)
	self:RegisterEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED", paintSoon)
	self:RegisterEvent("DAMAGE_METER_RESET", paintSoon)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		stopAutoClear()
		showClearButtons()
		C_Timer.After(0, startTicker)
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		tickGen, ticking = tickGen + 1, false
		warned, lastWarn = {}, {}
		showClearButtons()
		startAutoClear()
		paintAll()
	end)
	self:RegisterCallback("ProfileChanged", update)
	for i = 1, MAXWIN do HB.Unlock.Register("meter" .. i, unlockElement(i)) end
	C_Timer.After(0, update)   -- once this part has started
end
HB.Test.MeterTitleClick = meterTitleClick
