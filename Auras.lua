-- Team auras beyond the long-buff strip (#12): heal-over-time icons and missing
-- required buffs on the rows, and two optional overview windows listing every
-- member's buffs or debuffs. Additive displays only (all off or empty by default
-- where they add windows); Blizzard's own frames are left alone.
-- When the client restricts aura data (secret values, in combat) the displays show
-- "unknown", except buffs in combat: the required-buff text and the buff window show the
-- buffs last read out of combat, less those whose time ran out, marked as remembered.
local HB = HaploBox
local secret = HB.secret

local MAX_AURAS = 40                -- traversal bound, even for a broken API
local HOT_SIZE, HOT_MAX = 12, 4
local LINE_ICONS, LINE_MAX, ICON = 8, 10, 16

-- ---------------------------------------------------------------- reading
local function plain(v) return not secret(v) end   -- nil is plain too

local fromGroup = HB.FromGroup

-- Auras on unit, filter "HELPFUL" or "HARMFUL". Returns a list sorted by time left
-- (lasting auras last), then name, and whether the list is complete (false when the
-- traversal bound was reached before the end); or nil when the data is unknown.
-- Expired entries are dropped.
local function readAuras(unit, filter)
	local list, now, complete = {}, GetTime(), false
	for i = 1, MAX_AURAS do  -- no end seen within the bound: complete stays false
		local name, icon, duration, expires, source, dispel
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
			if not ok or secret(a) then return nil end
			if not a then complete = true break end
			-- the fields are read under protection too: the record can be inaccessible
			local okRead = pcall(function()
				name, icon, duration, expires, source, dispel = a.name, a.icon, a.duration, a.expirationTime, a.sourceUnit, a.dispelName
			end)
			if not okRead then return nil end
		else
			local api = filter == "HARMFUL" and UnitDebuff or UnitBuff
			if not api then return nil end
			local ok, n, ic, _, kind, d, e, src = pcall(api, unit, i)
			if not ok then return nil end
			if not n then complete = true break end
			name, icon, duration, expires, source, dispel = n, ic, d, e, src, kind
		end
		if not (plain(name) and plain(icon) and plain(duration) and plain(expires) and plain(source) and plain(dispel)) then
			return nil
		end
		if type(name) ~= "string" then return nil end
		local lasting = not (type(expires) == "number" and expires > 0)
		if lasting or expires > now then
			list[#list + 1] = {
				name = name, icon = icon, duration = duration, source = source, dispel = dispel,
				expires = not lasting and expires or nil,
			}
		end
	end
	table.sort(list, function(a, b)
		local ea, eb = a.expires or math.huge, b.expires or math.huge
		if ea ~= eb then return ea < eb end
		return a.name < b.name
	end)
	return list, complete
end

-- Aura data is only current for a unit the client can see: offline members keep
-- returning nothing or an old list, so they count as unknown.
local function observable(u)
	if not (u and UnitExists(u)) then return false end
	local ok, connected = pcall(UnitIsConnected, u)
	return ok and not secret(connected) and connected ~= false
end

-- buffs last read out of combat, by member name: { list, complete }
local last = {}

-- A member's buffs for the displays: the live read when the client gives one; in combat,
-- when it does not, the list read last out of combat less what ran out since, and true as
-- the third value. A failed read out of combat or an unseen member forgets the list. nil:
-- unknown.
local function buffsOf(name, unit)
	if not observable(unit) then
		if name then last[name] = nil end
		return nil
	end
	local list, complete = readAuras(unit, "HELPFUL")
	local fighting = InCombatLockdown()
	if list then
		if name and not fighting then last[name] = { list = list, complete = complete } end
		return list, complete
	end
	local kept = name and last[name]
	if not fighting then
		if name then last[name] = nil end
		return nil
	end
	if not kept then return nil end
	local now, out = GetTime(), {}
	for _, a in ipairs(kept.list) do
		if not a.expires or a.expires > now then out[#out + 1] = a end
	end
	return out, kept.complete, true
end

local function nameSet(text)
	local set, n = {}, 0
	for part in (text or ""):gmatch("[^,]+") do
		local name = HB.Trim(part):lower()
		if name ~= "" and not set[name] then set[name] = true n = n + 1 end
	end
	return set, n
end

-- Built-in HoTs, by spell id so the names come out in the client's language.
-- Ids a client does not know are skipped.
local HOT_IDS = { 139, 774, 8936, 33763, 48438, 61295 }
local builtinHots
local spellName = HB.SpellName
local function HotNames()
	if HB.db.teamHotNames ~= "" then return HB.db.teamHotNames end
	if not builtinHots then
		local names = {}
		for _, id in ipairs(HOT_IDS) do
			local n = spellName(id)
			if n then names[#names + 1] = n end
		end
		builtinHots = table.concat(names, ", ")
	end
	return builtinHots
end

local function secondsText(expires)
	if not expires then return "" end
	local left = expires - GetTime()
	if left <= 0 then return "" end
	if left >= 60 then return math.floor(left / 60) .. "m" end
	return tostring(math.floor(left))
end

local function iconFrame(parent, size)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(size, size)
	b:EnableMouse(false)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -1, 1)
	b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.border:SetColorTexture(0.27, 0.28, 0.32, 1)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.time = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.time:SetPoint("BOTTOM", 0, -1)  -- HoT icons move it inside the icon (see size)
	HB.Style.SetFont(b.time, 8, "OUTLINE")
	return b
end

-- ---------------------------------------------------------------- rows
local function hideRow(r)
	if not r.hots then return end
	for _, b in ipairs(r.hots) do b:Hide() end
	r.required:SetText("")
end

local function updateRow(r)
	if not r.hots then return end
	-- the simple view is name and health only
	if HB.AppliedView and HB.AppliedView() == "simple" then return hideRow(r) end
	local u = r.unit
	local wantHots = HB.db.teamShowHots
	local required, nRequired = nameSet(HB.db.teamRequiredBuffs)
	if not (u and UnitExists(u)) or (not wantHots and nRequired == 0) then return hideRow(r) end
	local buffs, complete, remembered = buffsOf(r.name, u)
	-- heal over time icons: only from a live read (HoTs are cast in combat)
	local shown = 0
	if wantHots and buffs and not remembered then
		local hots = nameSet(HotNames())
		for _, a in ipairs(buffs) do
			if shown < HOT_MAX and hots[a.name:lower()] and fromGroup(a.source) then
				shown = shown + 1
				local b = r.hots[shown]
				b.tex:SetTexture(a.icon)
				b.time:SetText(secondsText(a.expires))
				b:Show()
			end
		end
	end
	for i = shown + 1, HOT_MAX do r.hots[i]:Hide() end
	-- required buffs: missing / all there / unknown
	if nRequired == 0 then
		r.required:SetText("")
	elseif not buffs then
		r.required:SetText(r.requiredShort and "|cff999999?|r" or "|cff999999buffs ?|r")
	else
		local have = {}
		for _, a in ipairs(buffs) do have[a.name:lower()] = true end
		local missing = {}
		for name in pairs(required) do if not have[name] then missing[#missing + 1] = name end end
		table.sort(missing)
		if #missing > 0 and not complete then
			r.required:SetText(r.requiredShort and "|cff999999?|r" or "|cff999999buffs ?|r")  -- not seen, but the list was cut short
		else
			local text = r.requiredShort and ("-" .. #missing) or ("no " .. table.concat(missing, ", "))
			r.required:SetText(#missing > 0 and ((remembered and "|cffaa6655" or "|cffff5544") .. text .. "|r") or "")
		end
	end
end
HB.Test.UpdateRowAuras = updateRow

local function create(r)
	r.hots = {}
	for i = 1, HOT_MAX do
		local b = iconFrame(r, HOT_SIZE)
		b.time:ClearAllPoints()
		b.time:SetPoint("CENTER", 0, 0)  -- inside the icon, so it never covers the mana bar
		b:SetFrameLevel(r.health:GetFrameLevel() + 3)
		b:Hide()
		r.hots[i] = b
	end
	local holder = CreateFrame("Frame", nil, r)
	holder:SetAllPoints(r.health)
	holder:EnableMouse(false)
	holder:SetFrameLevel(r.health:GetFrameLevel() + 3)
	r.required = holder:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.required:SetWordWrap(false)
	r.requiredHolder = holder
end

-- Room for the required-buff text: right of the HoT icons, left of the percent.
-- Narrow bars (Mini Heal at its smallest) only get a short count at the right.
local HOTS_W, PCT_W, MIN_TEXT = 4 + HOT_MAX * (HOT_SIZE + 2), 34, 50
local function size(r)
	local w = r.health.GetWidth and r.health:GetWidth()
	if type(w) ~= "number" or secret(w) then w = 0 end
	local h = r.health.GetHeight and r.health:GetHeight()
	if type(h) ~= "number" or secret(h) then h = HOT_SIZE + 2 end
	-- HoT icons fit inside the health bar: centred on the thin main bar, along the
	-- bottom of the tall Mini Heal tile (the name sits at its top)
	local mini = HB.AppliedView and HB.AppliedView() == "mini"
	if HB.AppliedView and HB.AppliedView() == "simple" then hideRow(r) end   -- switching into it
	local s = math.max(8, math.min(mini and 16 or HOT_SIZE, math.floor(h - 2)))
	for i, b in ipairs(r.hots) do
		b:SetSize(s, s)
		b:ClearAllPoints()
		if mini then
			b:SetPoint("BOTTOMLEFT", r.health, "BOTTOMLEFT", 2 + (i - 1) * (s + 2), 2)
		else
			b:SetPoint("LEFT", r.health, "LEFT", 2 + (i - 1) * (s + 2), 0)
		end
	end
	r.required:ClearAllPoints()
	r.requiredShort = w - HOTS_W - PCT_W < MIN_TEXT
	if r.requiredShort then
		r.required:SetPoint("BOTTOMRIGHT", r.requiredHolder, "BOTTOMRIGHT", -3, 2)
		r.required:SetJustifyH("RIGHT")
	else
		r.required:SetPoint("LEFT", r.requiredHolder, "LEFT", HOTS_W, 0)
		r.required:SetPoint("RIGHT", r.requiredHolder, "RIGHT", -PCT_W, 0)
		r.required:SetJustifyH("LEFT")
	end
end

-- ---------------------------------------------------------------- overviews
local DISPEL_COLOR = {
	Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
}
local overviews = {}

-- each window's top-left corner in the layout, as every moved frame keeps it
local POS_KEY = { buffs = "teamBuffsPos", debuffs = "teamDebuffsPos" }

local function place(o) HB.Unlock.PlaceWindow(o) end

local function createOverview(kind)
	local T = HB.Style.COLORS
	local o = CreateFrame("Frame", "HaploBox" .. (kind == "buffs" and "Buff" or "Debuff") .. "Overview", UIParent)
	o.kind, o.lines = kind, {}
	o.posKey, o.defaultPoint = POS_KEY[kind], { "CENTER", kind == "buffs" and -200 or 200, 100 }
	o:SetClampedToScreen(true)
	o:EnableMouse(false)  -- clicks pass through; only the title takes the mouse (drag)
	o:SetWidth(32 + 70 + LINE_ICONS * (ICON + 2))
	local bg = o:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T.footer[1], T.footer[2], T.footer[3], 0.85)
	local title = CreateFrame("Frame", nil, o)
	title:SetPoint("TOPLEFT") title:SetPoint("TOPRIGHT")
	title:SetHeight(16)
	local tbg = title:CreateTexture(nil, "BACKGROUND")
	tbg:SetAllPoints()
	tbg:SetColorTexture(T.footer[1], T.footer[2], T.footer[3], 1)
	local text = title:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	text:SetPoint("LEFT", 6, 0)
	text:SetText(kind == "buffs" and "Team buffs" or "Team debuffs")
	text:SetTextColor(T.gold[1], T.gold[2], T.gold[3])
	o.title = title
	title:EnableMouse(true)   -- the title drags the window; the rest lets clicks through
	HB.Unlock.DragBy(title, o, kind)
	o.more = o:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontDisableSmall")
	o:Hide()
	overviews[kind] = o
	place(o)
	return o
end

local function overviewLine(o, i)
	local l = o.lines[i]
	if l then return l end
	l = CreateFrame("Frame", nil, o)
	l:EnableMouse(false)
	l:SetHeight(ICON + 2)
	l:SetPoint("TOPLEFT", 4, -18 - (i - 1) * (ICON + 4))
	l:SetPoint("RIGHT", o, "RIGHT", -4, 0)
	l.name = l:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	l.name:SetPoint("LEFT", 2, 0)
	l.name:SetWidth(66)
	l.name:SetJustifyH("LEFT")
	l.name:SetWordWrap(false)
	l.icons = {}
	for k = 1, LINE_ICONS do
		local b = iconFrame(l, ICON)
		b:SetPoint("LEFT", 70 + (k - 1) * (ICON + 2), 0)
		l.icons[k] = b
	end
	l.note = l:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontDisableSmall")
	l.note:SetPoint("LEFT", 70, 0)
	o.lines[i] = l
	return l
end

local function fillLine(o, l, r)
	l.name:SetText((HB.ShortName(r.name)))
	local list, complete, remembered
	if r.unit and not r.stale then
		if o.kind == "buffs" then
			list, complete, remembered = buffsOf(r.name, r.unit)
		elseif observable(r.unit) then
			list, complete = readAuras(r.unit, "HARMFUL")
		end
	end
	for _, b in ipairs(l.icons) do b:Hide() end
	l.note:SetText("")
	if r.stale or not r.unit then l.note:SetText(r.unit and "?" or "away") return end
	if not observable(r.unit) then l.note:SetText("offline") return end
	if not list then l.note:SetText("unknown") return end
	if #list == 0 then
		-- a remembered list may have lost every entry it read while one it did not read is left
		if remembered and not complete then l.note:SetText("unknown")
		elseif remembered then l.note:SetText("none (earlier)")
		else l.note:SetText(o.kind == "buffs" and "none" or "-") end
		return
	end
	local n = (#list > LINE_ICONS or not complete) and math.min(#list, LINE_ICONS - 1) or #list
	for k = 1, n do
		local a, b = list[k], l.icons[k]
		b.tex:SetTexture(a.icon)
		b.time:SetText(secondsText(a.expires))
		b:SetAlpha(remembered and 0.6 or 1)
		local c = o.kind == "debuffs" and type(a.dispel) == "string" and DISPEL_COLOR[a.dispel]
		if c then b.border:SetColorTexture(c[1], c[2], c[3], 1) else b.border:SetColorTexture(0.27, 0.28, 0.32, 1) end
		b:Show()
	end
	if #list > n or not complete then
		local b = l.icons[LINE_ICONS]
		b.tex:SetTexture(nil)
		b.border:SetColorTexture(0.27, 0.28, 0.32, 1)
		b.time:SetText("+" .. (#list - n) .. (complete and "" or "?"))
		b:SetAlpha(remembered and 0.6 or 1)
		b:Show()
	end
end

local previewing = false  -- unlock mode shows both windows

local function refreshOverview(kind)
	local on = HB.ShownOn("teamAuraShowOn", HB.Profiles.IsMainView)
		and (previewing or kind == "buffs" and HB.db.teamBuffOverview or kind == "debuffs" and HB.db.teamDebuffOverview)
	local o = overviews[kind]
	if not on then if o then o:Hide() end return end
	o = o or createOverview(kind)
	local rows = HB.ShownRows()
	local n = math.min(#rows, LINE_MAX)
	for i = 1, n do
		local l = overviewLine(o, i)
		fillLine(o, l, rows[i])
		l:Show()
	end
	for i = n + 1, #o.lines do o.lines[i]:Hide() end
	o.more:ClearAllPoints()
	o.more:SetPoint("TOPLEFT", 8, -18 - n * (ICON + 4))
	o.more:SetText(#rows > n and ("+" .. (#rows - n) .. " more") or (#rows == 0 and "team frame hidden" or ""))
	o:SetHeight(18 + n * (ICON + 4) + ((#rows > n or #rows == 0) and 16 or 4))
	o:Show()
end
local function placeOverviews()
	for _, o in pairs(overviews) do place(o) end
end
local function refreshAuraOverviews()
	refreshOverview("buffs")
	refreshOverview("debuffs")
end
HB.Test.AuraOverview = function(kind) return overviews[kind] end

-- unlock mode: one mover per window
local function unlockElement(kind)
	return HB.Unlock.CornerElement(kind == "buffs" and "Team buffs" or "Team debuffs", POS_KEY[kind],
		function() return overviews[kind] end, {
			preview = function(on)
				previewing = on
				refreshAuraOverviews()
			end,
		})
end
table.insert(HB.RowHooks.enable, function(team)
	HB.Unlock.Register("buffs", unlockElement("buffs"))
	HB.Unlock.Register("debuffs", unlockElement("debuffs"))
	team:RegisterCallback("ProfileChanged", function()
		placeOverviews()
		refreshAuraOverviews()
	end)
	team:RegisterCallback("MainViewChanged", refreshAuraOverviews)   -- where they show (teamAuraShowOn)
	team:RegisterCallback("TeamChanged", refreshAuraOverviews)
	team:RegisterEvent("GROUP_ROSTER_UPDATE", function() last = {} end)   -- another roster: no old buffs
	-- a fight's end: the next one starts from what is read before it, not this one's list
	team:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		last = {}
		for _, r in ipairs(HB.ShownRows()) do if not r.stale then updateRow(r) end end
		refreshAuraOverviews()
	end)
end)

-- ---------------------------------------------------------------- hooks and timers
local pending = false
local function refreshSoon()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function() pending = false refreshAuraOverviews() end)
end

table.insert(HB.RowHooks.create, create)
table.insert(HB.RowHooks.size, size)
table.insert(HB.RowHooks.clear, hideRow)
table.insert(HB.RowHooks.refresh, function(r) updateRow(r) refreshSoon() end)
HB.AddRowEvent("UNIT_AURA", function(r) updateRow(r) refreshSoon() end)

-- Once a second: timers count down and expired auras drop out of every display.
-- Started by the team frame module, so nothing ticks while it is off.
table.insert(HB.RowHooks.enable, function() C_Timer.NewTicker(1, function()
	if not HB.db then return end
	local rows = HB.ShownRows()
	if HB.db.teamShowHots or HB.db.teamRequiredBuffs ~= "" then
		for _, r in ipairs(rows) do if not r.stale then updateRow(r) end end
	end
	if HB.db.teamBuffOverview or HB.db.teamDebuffOverview or overviews.buffs or overviews.debuffs then
		refreshAuraOverviews()
	end
end) end)
HB.Test.ReadAuras = readAuras
HB.Test.RefreshAuraOverviews = refreshAuraOverviews
