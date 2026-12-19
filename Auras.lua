-- Team auras beyond the long-buff strip (#12): heal-over-time icons on the rows, and two
-- optional windows: the buff watch (the buffs each member should have, missing ones in
-- red) and every member's debuffs. Additive
-- displays only (all off or empty by default where they add windows); Blizzard's own
-- frames are left alone.
-- When the client restricts aura data (secret values, in combat) the displays show
-- "unknown", except buffs in combat: the buff watch uses the buffs last read out of
-- combat, less those whose time ran out, marked as remembered.
local HB = HaploBox
local secret = HB.secret

HB.Profiles.AccountKey("teamWatchOff")   -- the buff watch's switches per member, the same in every profile

local MAX_AURAS = 40                -- traversal bound, even for a broken API
local HOT_SIZE, HOT_MAX = 12, 4
local LINE_ICONS, LINE_MAX, ICON = 8, 10, 16
local WATCH_ICONS = 10   -- the buff watch: 7 families for others and 3 self families at most

-- ---------------------------------------------------------------- reading
local function plain(v) return not secret(v) end   -- nil is plain too

local fromGroup = HB.FromGroup

-- HB.ReadAuras(unit, filter): auras on unit, filter "HELPFUL" or "HARMFUL". Returns a list sorted by time left
-- (lasting auras last), then name, and whether the list is complete (false when the
-- traversal bound was reached before the end); or nil when the data is unknown.
-- Expired entries are dropped.
local function readAuras(unit, filter)
	local list, now, complete = {}, GetTime(), false
	for i = 1, MAX_AURAS do  -- no end seen within the bound: complete stays false
		local name, icon, duration, expires, source, dispel, spellId
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
			if not ok or secret(a) then return nil end
			if not a then complete = true break end
			-- the fields are read under protection too: the record can be inaccessible
			local okRead = pcall(function()
				name, icon, duration, expires, source, dispel, spellId = a.name, a.icon, a.duration, a.expirationTime,
					a.sourceUnit, a.dispelName, a.spellId
			end)
			if not okRead then return nil end
		else
			local api = filter == "HARMFUL" and UnitDebuff or UnitBuff
			if not api then return nil end
			local ok, n, ic, _, kind, d, e, src, _, _, id = pcall(api, unit, i)
			if not ok then return nil end
			if not n then complete = true break end
			name, icon, duration, expires, source, dispel, spellId = n, ic, d, e, src, kind, id
		end
		if not (plain(name) and plain(icon) and plain(duration) and plain(expires) and plain(source) and plain(dispel)) then
			return nil
		end
		if type(name) ~= "string" then return nil end
		local lasting = not (type(expires) == "number" and expires > 0)
		if lasting or expires > now then
			list[#list + 1] = {
				name = name, icon = icon, duration = duration, source = source, dispel = dispel,
				spellId = plain(spellId) and type(spellId) == "number" and spellId or nil,   -- nil: not known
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
HB.ReadAuras = readAuras

-- Aura data is only current for a unit the client can see: offline members keep
-- returning nothing or an old list, so they count as unknown.
local function observable(u)
	if not (u and UnitExists(u)) then return false end
	local ok, connected = pcall(UnitIsConnected, u)
	return ok and not secret(connected) and connected ~= false
end

-- buffs last read out of combat, by member name: { list, complete }
local last = {}

-- the client has the member in sight and says it is online: a read of its buffs then
-- shows what it has (out of sight the list comes back empty)
-- blizzard: unit-visible
local function inSight(u)
	return HB.Read("boolean", UnitIsConnected, u) == true and HB.Read("boolean", UnitIsVisible, u) == true
end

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
		if name and not fighting then last[name] = inSight(unit) and { list = list, complete = complete } or nil end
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
end

local function updateRow(r)
	if not r.hots then return end
	-- the simple view is name and health only
	if HB.AppliedView and HB.AppliedView() == "simple" then return hideRow(r) end
	local u = r.unit
	if not (u and UnitExists(u)) or not HB.db.teamShowHots then return hideRow(r) end
	local buffs, _, remembered = buffsOf(r.name, u)
	-- heal over time icons: only from a live read (HoTs are cast in combat)
	local shown = 0
	if buffs and not remembered then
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
end

local function size(r)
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
end

-- ---------------------------------------------------------------- overviews
local DISPEL_COLOR = {
	Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
}
local overviews = {}

-- each window's top-left corner in the layout, as every moved frame keeps it
local POS_KEY = { buffs = "teamBuffsPos", debuffs = "teamDebuffsPos" }

local function place(o) HB.Unlock.PlaceWindow(o) end
local previewing = false  -- unlock mode shows both windows
local armClicks

local function createOverview(kind)
	local T = HB.Style.COLORS
	local o = CreateFrame("Frame", "HaploBox" .. (kind == "buffs" and "Buff" or "Debuff") .. "Overview", UIParent)
	o.kind, o.lines = kind, {}
	o.posKey, o.defaultPoint = POS_KEY[kind], { "CENTER", kind == "buffs" and -200 or 200, 100 }
	o:SetClampedToScreen(true)
	o:EnableMouse(false)  -- clicks pass through; only the title takes the mouse (drag)
	o.iconCount = kind == "buffs" and WATCH_ICONS or LINE_ICONS
	o:SetWidth(32 + 70 + o.iconCount * (ICON + 2))
	local bg = o:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T.footer[1], T.footer[2], T.footer[3], 0.85)
	local title = CreateFrame("Frame", nil, o)
	title:SetPoint("TOPLEFT") title:SetPoint("TOPRIGHT")
	title:SetHeight(16)
	local tbg = title:CreateTexture(nil, "BACKGROUND")
	tbg:SetAllPoints()
	tbg:SetColorTexture(T.footer[1], T.footer[2], T.footer[3], 1)
	local text = HB.Style.Title(title, "Small")
	text:SetPoint("LEFT", 6, 0)
	text:SetText(kind == "buffs" and "Team buffs" or "Team debuffs")
	o.title = title
	title:EnableMouse(true)   -- the title drags the window; the rest lets clicks through
	HB.Unlock.DragBy(title, o, kind)
	if kind == "buffs" then
		title:HookScript("OnDragStart", function() armClicks(nil) end)
		title:HookScript("OnDragStop", function() armClicks(o) end)
	end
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
	for k = 1, o.iconCount do
		local b = iconFrame(l, ICON)
		b:SetPoint("LEFT", l, "LEFT", 70 + (k - 1) * (ICON + 2), 0)
		l.icons[k] = b
	end
	l.note = l:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontDisableSmall")
	l.note:SetPoint("LEFT", 70, 0)
	o.lines[i] = l
	return l
end

-- ---------------------------------------------------------------- the watch
-- The buffs window shows per member the buffs watched for it: every family for others
-- that a present, online member can cast, the self families it can cast itself, and the
-- buffs of the list in the settings (by spell ID or by name, some only below a level),
-- less those switched off for that member. Each is present (on the member), missing (a
-- complete read in sight where every aura it needs to tell has its ID, none of it) or
-- unknown; only missing is red.
local MISSING_RED = { 1, 0.15, 0.15 }
local QUESTION_ICON = 134400
local refreshAuraOverviews

local function castBits(r)
	if r.unit == "player" then return HB.BuffCasts() end
	local s = HB.stats[HB.Norm(r.name)]
	return s and s.buffs
end

local function casts(bits, family) return bits ~= nil and math.floor(bits / family.bit) % 2 == 1 end

local function sharedFamilies(rows)
	local set = {}
	for _, r in ipairs(rows) do
		if r.unit and not r.stale and HB.Read("boolean", UnitIsConnected, r.unit) == true then
			local bits = castBits(r)
			for _, f in ipairs(HB.BuffFamilies) do
				if not f.self and casts(bits, f) then set[f] = true end
			end
		end
	end
	return set
end

-- the list in the settings: { key, label, id or name (lower case), below }
local listText, listEntries
local function watchList()
	local text = HB.db.teamWatchList or ""
	if text ~= listText then
		listText, listEntries = text, {}
		local seen = {}   -- an entry typed twice: the first one; a key names one icon and one switch
		for part in text:gmatch("[^,]+") do
			local what, below = part:match("^(.-)<%s*(%d+)%s*$")
			what = HB.Trim(what or part)
			local key = "list:" .. what:lower()
			if what ~= "" and not seen[key] then
				seen[key] = true
				local id = what:match("^%d+$") and tonumber(what)
				listEntries[#listEntries + 1] = { key = key, label = what, id = id,
					name = not id and what:lower() or nil, below = tonumber(below) }
			end
		end
	end
	return listEntries
end

-- "present" and the aura, "missing" or "unknown"; item: a buff family, or an entry of the
-- list (by ID, or by name, which every read aura has)
local function watchState(item, list, complete)
	if not list then return "unknown" end
	local sure = complete
	for _, a in ipairs(list) do
		if item.name then
			if a.name:lower() == item.name then return "present", a end
		elseif a.spellId == nil then sure = false
		elseif a.spellId == item.id or HB.BuffFamily(a.spellId) == item then return "present", a end
	end
	return sure and "missing" or "unknown"
end

local itemIcons = {}
local function itemIcon(item)
	local icon = itemIcons[item.key]
	if icon == nil then
		local get = C_Spell and C_Spell.GetSpellTexture
		local what = item.lines and item.lines[1][1] or item.id or item.label
		icon = get and HB.Read("number", get, what) or false
		itemIcons[item.key] = icon
	end
	return icon or QUESTION_ICON
end

-- the spell this toon casts for an icon: a family it can cast (a self family only on
-- itself), or a spell ID from the list that it knows and that the game calls helpful
local function castable(item, unit)
	if item.lines then
		if item.self and unit ~= "player" then return nil end
		return HB.BuffCast(item)
	end
	return item.id and HB.SpellKnown(item.id) and HB.Read("boolean", C_Spell.IsSpellHelpful, item.id) and item.id or nil
end

local function switchedOff(name)
	local off = HB.db.teamWatchOff
	return type(off) == "table" and type(off[HB.Norm(name)]) == "table" and off[HB.Norm(name)] or {}
end

local function fillWatch(l, r, shared)
	local bits, off, watched = castBits(r), switchedOff(r.name), {}
	for _, f in ipairs(HB.BuffFamilies) do
		if (shared[f] or (f.self and casts(bits, f))) and not off[f.key] then watched[#watched + 1] = f end
	end
	local level
	for _, e in ipairs(watchList()) do
		if not off[e.key] then
			if e.below and level == nil then
				local v = HB.Read("number", UnitLevel, r.unit)
				level = v and v > 0 and v or false   -- the game answers 0 or less for a level it does not know
			end
			-- a level that cannot be read: watched, and unknown below
			if not e.below or not level or level < e.below then watched[#watched + 1] = e end
		end
	end
	if #watched == 0 then l.note:SetText("-") return end
	local list, complete, remembered
	if inSight(r.unit) then list, complete, remembered = buffsOf(r.name, r.unit)
	elseif not InCombatLockdown() then last[r.name] = nil end
	local byState = { missing = {}, unknown = {}, present = {} }
	for _, item in ipairs(watched) do
		local state, a = watchState(item, list, complete)
		if item.below and not level then state, a = "unknown", nil end
		table.insert(byState[state], { item = item, aura = a })
	end
	local k, total = 0, #watched
	for _, state in ipairs({ "missing", "unknown", "present" }) do
		for _, e in ipairs(byState[state]) do
			k = k + 1
			local b = l.icons[k]
			if k == #l.icons and total > k then
				b.state, b.family, b.cast, b.unit, b.member = nil, nil, nil, nil, nil
				b.tex:SetTexture(nil)
				b.tex:SetDesaturated(false)
				b.border:SetColorTexture(0.27, 0.28, 0.32, 1)
				b.time:SetText("+" .. (total - k + 1))
				b:SetAlpha(1)
				b:Show()
				return
			end
			b.state, b.family, b.unit, b.member = state, e.item.key, r.unit, r.name
			b.cast = state == "missing" and castable(e.item, r.unit) or nil
			b.tex:SetTexture(e.aura and e.aura.icon or itemIcon(e.item))
			b.tex:SetDesaturated(state == "unknown")
			b.time:SetText(e.aura and secondsText(e.aura.expires) or "")
			if state == "missing" then b.border:SetColorTexture(MISSING_RED[1], MISSING_RED[2], MISSING_RED[3], 1)
			else b.border:SetColorTexture(0.27, 0.28, 0.32, 1) end
			b:SetAlpha((remembered or state == "unknown") and 0.6 or 1)
			b:Show()
		end
	end
end

-- The settings block for the per-member switches: a team member, one of the watchable
-- buffs, and whether the watch shows it on that member.
local function setWatched(name, key, on)
	local member = HB.Norm(name)
	if not (member and key) then return end
	HB.db.teamWatchOff = type(HB.db.teamWatchOff) == "table" and HB.db.teamWatchOff or {}
	local off = HB.db.teamWatchOff[member]
	off = type(off) == "table" and off or {}
	off[key] = not on or nil
	HB.db.teamWatchOff[member] = next(off) and off or nil
end

HB.Test.SetWatched = setWatched

function HB.WatchSwitches(parent, y, width)
	local UI = HB.UI
	local ed = {}
	local row = CreateFrame("Frame", nil, parent)
	row:SetPoint("TOPLEFT", 8, y)
	row:SetSize(width - 16, 22)
	ed.member = UI.Dropdown(row, 150, {}, {}, function(v) ed.member:SetValue(v) ed.refresh() end)
	ed.member:SetPoint("LEFT")
	ed.buff = UI.Dropdown(row, 180, {}, {}, function(v) ed.buff:SetValue(v) ed.refresh() end)
	ed.buff:SetPoint("LEFT", ed.member, "RIGHT", 6, 0)
	ed.on = UI.Toggle(row)
	ed.on:SetPoint("LEFT", ed.buff, "RIGHT", 8, 0)
	ed.on:SetScript("OnClick", function(self)
		setWatched(ed.member.value, ed.buff.value, self:GetChecked())
		ed.refresh()
		refreshAuraOverviews()
	end)
	ed.status = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	ed.status:SetPoint("TOPLEFT", 8, y - 26)
	ed.status:SetWidth(width - 16)
	ed.status:SetJustifyH("LEFT")
	function ed.refresh()
		local members, names = {}, {}
		for i, n in ipairs(HB.TeamOrder()) do members[i] = n names[n] = HB.TeamDisplayName(n) end
		local buffs, labels = {}, {}
		for _, f in ipairs(HB.BuffFamilies) do buffs[#buffs + 1] = f.key labels[f.key] = f.label end
		for _, e in ipairs(watchList()) do buffs[#buffs + 1] = e.key labels[e.key] = e.label end
		ed.member.choices, ed.member.choiceText = members, names
		ed.member:SetValue(names[ed.member.value] and ed.member.value or members[1])
		ed.buff.choices, ed.buff.choiceText = buffs, labels
		ed.buff:SetValue(labels[ed.buff.value] and ed.buff.value or buffs[1])
		local off = ed.member.value and switchedOff(ed.member.value) or {}
		ed.on:SetChecked(not off[ed.buff.value])
		ed.on:SetEnabled(ed.member.value ~= nil)
		local list = {}
		for _, key in ipairs(buffs) do if off[key] then list[#list + 1] = labels[key] end end
		ed.status:SetText(#members == 0 and "No team yet."
			or (#list > 0 and ("Not watched on " .. names[ed.member.value] .. ": " .. table.concat(list, ", "))
			or "Every buff is watched on " .. names[ed.member.value] .. "."))
	end
	ed.refresh()
	return y - 48, ed.refresh, ed
end

-- ---------------------------------------------------------------- click to cast
-- A click on a watch icon casts its buff on that member, from this client. The icons
-- stay plain textures that may change at any time; the clicks go to secure buttons
-- that are neither children of the window nor anchored to it (so nothing about the
-- window is protected), set, placed over the icons and shown only out of combat. As
-- combat starts the state driver clears and hides them, so nothing casts in combat and
-- a roster change in combat cannot send a click to another member.
local clickHandler, clickButtons = nil, {}

local function clickButton(i)
	if not clickHandler then
		clickHandler = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
		clickHandler:SetAttribute("_onstate-combat", [[
			if newstate == 1 then
				local i, b = 1, self:GetFrameRef("cast1")
				while b do
					b:SetAttribute("type", nil) b:SetAttribute("spell", nil) b:SetAttribute("unit", nil) b:Hide()
					i = i + 1
					b = self:GetFrameRef("cast" .. i)
				end
			end
		]])
		RegisterStateDriver(clickHandler, "combat", "[combat] 1; 0")
	end
	local c = clickButtons[i]
	if c then return c end
	c = CreateFrame("Button", "HaploBoxWatchCast" .. i, clickHandler, "SecureActionButtonTemplate")  -- blizzard: secure-templates
	c:RegisterForClicks("AnyUp", "AnyDown")
	c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	c:Hide()
	clickButtons[i] = c
	SecureHandlerSetFrameRef(clickHandler, "cast" .. i, c)
	return c
end

-- Out of combat: one armed button over each missing icon this toon can cast, while its
-- unit still names that member; o nil or hidden, unlock mode or a drag clears them all
-- (the buttons stay where they were put, the icons move).
function armClicks(o)
	if InCombatLockdown() then return end
	local n = 0
	if o and o:IsShown() and not previewing and not o.dragLayout then
		local scale = UIParent:GetEffectiveScale()
		for _, l in ipairs(o.lines) do
			for _, b in ipairs(l:IsShown() and l.icons or {}) do
				local x, y, s = b:GetLeft(), b:GetBottom(), b:GetEffectiveScale() / scale
				if b:IsShown() and b.cast and x and y and HB.Norm(HB.UnitIdent(b.unit)) == HB.Norm(b.member) then
					n = n + 1
					local c = clickButton(n)
					c:SetAttribute("type", "spell")
					c:SetAttribute("spell", b.cast)
					c:SetAttribute("unit", b.unit)
					c:ClearAllPoints()
					c:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x * s, y * s)
					c:SetSize(ICON * s, ICON * s)
					c:SetFrameStrata(o:GetFrameStrata())
					c:SetFrameLevel(o:GetFrameLevel() + 10)
					c:Show()
				end
			end
		end
	end
	for i = n + 1, #clickButtons do
		local c = clickButtons[i]
		c:SetAttribute("type", nil) c:SetAttribute("spell", nil) c:SetAttribute("unit", nil)
		c:Hide()
	end
end

local function fillLine(o, l, r, shared)
	l.name:SetText(HB.TeamDisplayName(r.name))
	for _, b in ipairs(l.icons) do
		b.state, b.family, b.cast, b.unit, b.member = nil, nil, nil, nil, nil
		b:Hide()
	end
	l.note:SetText("")
	if r.stale or not r.unit then l.note:SetText(r.unit and "?" or "away") return end
	if not observable(r.unit) then
		last[r.name] = nil   -- as a read of an unseen member does
		l.note:SetText("offline")
		return
	end
	if o.kind == "buffs" then fillWatch(l, r, shared) return end
	local list, complete = readAuras(r.unit, "HARMFUL")
	if not list then l.note:SetText("unknown") return end
	if #list == 0 then l.note:SetText("-") return end
	local n = (#list > #l.icons or not complete) and math.min(#list, #l.icons - 1) or #list
	for k = 1, n do
		local a, b = list[k], l.icons[k]
		b.tex:SetTexture(a.icon)
		b.time:SetText(secondsText(a.expires))
		local c = type(a.dispel) == "string" and DISPEL_COLOR[a.dispel]
		if c then b.border:SetColorTexture(c[1], c[2], c[3], 1) else b.border:SetColorTexture(0.27, 0.28, 0.32, 1) end
		b:Show()
	end
	if #list > n or not complete then
		local b = l.icons[#l.icons]
		b.tex:SetTexture(nil)
		b.border:SetColorTexture(0.27, 0.28, 0.32, 1)
		b.time:SetText("+" .. (#list - n) .. (complete and "" or "?"))
		b:Show()
	end
end

local function refreshOverview(kind)
	local on = HB.ShownOn("teamAuraShowOn", HB.Profiles.IsMainView)
		and (previewing or kind == "buffs" and HB.db.teamBuffOverview or kind == "debuffs" and HB.db.teamDebuffOverview)
	local o = overviews[kind]
	if not on then
		if o then o:Hide() end
		if kind == "buffs" then armClicks(nil) end
		return
	end
	o = o or createOverview(kind)
	local rows = HB.ShownRows()
	local n = math.min(#rows, LINE_MAX)
	local shared = kind == "buffs" and sharedFamilies(rows)
	for i = 1, n do
		local l = overviewLine(o, i)
		fillLine(o, l, rows[i], shared)
		l:Show()
	end
	for i = n + 1, #o.lines do o.lines[i]:Hide() end
	o.more:ClearAllPoints()
	o.more:SetPoint("TOPLEFT", 8, -18 - n * (ICON + 4))
	o.more:SetText(#rows > n and ("+" .. (#rows - n) .. " more") or (#rows == 0 and "team frame hidden" or ""))
	o:SetHeight(18 + n * (ICON + 4) + ((#rows > n or #rows == 0) and 16 or 4))
	o:Show()
	if kind == "buffs" then armClicks(o) end
end
local function placeOverviews()
	for _, o in pairs(overviews) do place(o) end
end
function refreshAuraOverviews()
	refreshOverview("buffs")
	refreshOverview("debuffs")
end
HB.Test.AuraOverview = function(kind) return overviews[kind] end

-- ---------------------------------------------------------------- buff probe
-- Temporary: whether the game draws a buff limited to spell IDs on a member's unit in
-- combat (an aura container slot with includeSpellIDs). /hb buffprobe <unit> <id>[,<id>...]
-- out of combat; /hb buffprobe off hides it.
local probe   -- { holder, container, slot, unit, ids, said }

local function probeRead()
	if not observable(probe.unit) then return "not known (unit not seen)" end
	local found, ids, ended = {}, probe.ids, false
	for i = 1, MAX_AURAS do
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, probe.unit, i, "HELPFUL")
		if not ok or secret(a) then return "secret" end
		if not a then ended = true break end
		local id = HB.ReadField(a, "spellId", "number")
		if id == nil then return "secret" end
		if ids[id] then found[#found + 1] = id end
	end
	if #found > 0 then return table.concat(found, ",") end
	return ended and "none" or "not known (too many buffs to read)"
end

local function probeSay(why)
	if not (probe and probe.holder:IsShown()) then return end
	local shown = HB.Read("boolean", probe.slot.IsShown, probe.slot)
	HB.print(("buff probe (%s): %s, combat %s, the game's slot %s, our read: %s"):format(why, probe.unit,
		InCombatLockdown() and "yes" or "no", shown == nil and "unreadable" or (shown and "shown" or "hidden"), probeRead()))
end

local function buffProbe(args)
	local unit, list = (args or ""):match("^(%S+)%s*(.*)$")
	if unit == "off" then
		if probe then probe.holder:Hide() end
		return
	end
	local ids = HB.IdSet(list)
	if not unit or next(ids) == nil then HB.print("/hb buffprobe <unit> <spell ID>[,<spell ID>...] or /hb buffprobe off") return end
	if InCombatLockdown() then HB.print("buff probe: out of combat only") return end
	if not probe then
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:Hide()   -- shown only once the unit and the IDs are set
		holder:SetSize(160, 40)
		holder:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
		local bg = holder:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0, 0, 0, 0.6)
		local label = holder:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		label:SetPoint("LEFT", 44, 0)
		label:SetText("buff probe")
		local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")  -- blizzard: aura-templates
		if not ok or not c then HB.print("buff probe: this client has no aura containers") return end
		c:SetAllPoints(holder)
		local okSlot, slot = pcall(c.AddAuraSlot, c, "HB_BUFFPROBE", "HELPFUL", {
			sortMethod = 0, sortDirection = 0, candidateFilters = { includeSpellIDs = {} },
			initializeFrame = function(ab)
				ab:ClearAllPoints()
				ab:SetSize(32, 32)
				ab:SetPoint("LEFT", holder, "LEFT", 4, 0)
			end,
		})
		if not okSlot or not slot then HB.print("buff probe: the slot was refused: " .. tostring(slot)) return end
		probe = { holder = holder, container = c, slot = slot }
	end
	probe.holder:Hide()
	local okSet, err = pcall(function()
		probe.container:SetUnit(unit)
		probe.container:SetAuraSlotCandidateFilters("HB_BUFFPROBE", { includeSpellIDs = ids })
	end)
	if not okSet then   -- half set: hidden until a command sets both again
		HB.print("buff probe: " .. tostring(err))
		return
	end
	probe.unit, probe.ids = unit, ids
	probe.holder:Show()
	probeSay("set")
end

-- Temporary: the buff families' spell IDs this client does not know (no spell name).
local function buffIds()
	local unknown, n = {}, 0
	for _, family in ipairs(HB.BuffFamilies) do
		local ids = {}
		for _, line in ipairs(family.lines) do for _, id in ipairs(line) do ids[#ids + 1] = id end end
		for _, id in ipairs(family.also or {}) do ids[#ids + 1] = id end
		for _, id in ipairs(ids) do
			n = n + 1
			if not HB.SpellName(id) then unknown[#unknown + 1] = family.key .. " " .. id end
		end
	end
	HB.print(("buff IDs: %d checked, %d unknown%s"):format(n, #unknown,
		#unknown > 0 and (": " .. table.concat(unknown, ", ")) or ""))
end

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
	team:RegisterEvent("GROUP_ROSTER_UPDATE", function()
		last = {}          -- another roster: no old buffs
		armClicks(nil)     -- nor clicks on unit tokens that may name someone else now
	end)
	team:RegisterSlash("buffprobe", buffProbe, "<unit> <spell IDs> - temporary: does the game draw these buffs in combat")
	team:RegisterSlash("buffids", buffIds, "- temporary: the watched buffs' spell IDs this client does not know")
	team:RegisterEvent("PLAYER_REGEN_DISABLED", function() probeSay("combat starts") end)
	team:RegisterEvent("UNIT_AURA", function(unit)
		if not (probe and unit == probe.unit) then return end
		local now = GetTime()
		if probe.said and now - probe.said < 1 then return end
		probe.said = now
		probeSay("aura change")
	end)
	-- a fight's end: the next one starts from what is read before it, not this one's list
	team:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		probeSay("combat ends")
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
	if HB.db.teamShowHots then
		for _, r in ipairs(rows) do if not r.stale then updateRow(r) end end
	end
	if HB.db.teamBuffOverview or HB.db.teamDebuffOverview or overviews.buffs or overviews.debuffs then
		refreshAuraOverviews()
	end
end) end)
HB.Test.RefreshAuraOverviews = refreshAuraOverviews
