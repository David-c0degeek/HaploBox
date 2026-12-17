-- Enemy players: the enemy players this toon sees on nameplates, as its target, focus or
-- mouseover and casting, and those the team's followers see, in a nearby list (the last
-- minute) and a last-hour list, kept in memory only; an ignore list and a kill-on-sight list
-- (players and whole guilds), saved for the account. A kill-on-sight enemy seen gives an
-- alert and a sound, a mark over its nameplate and a line in its tooltip; a button by the
-- target frame puts the target (shift: its guild) on the list or takes it off. Wins (an enemy
-- this toon killed, PARTY_KILL) and losses (the enemy that dealt this toon's killing blow, from
-- the game's death recap) are saved per toon; a follower sends its counts to the leader, whose
-- lists show the team's sums. Only enemies seen in the last hour are counted.
-- A follower sends each sighting to the leader by addon whisper, with the name, level,
-- class, guild and zone alone. Off by default; with Spy loaded it stays off.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("enemies", {
	title = "Enemy players",
	help = "Lists the enemy players the team sees, nearby and in the last hour, with an ignore list and a kill-on-sight list (alert, sound, nameplate mark, tooltip line, a button by the target frame); /hb enemies.",
	default = false,
})

HB.Profiles.AccountKey("enemyIgnore")   -- the ignore list, the same in every profile
HB.Profiles.AccountKey("enemyKos")      -- the kill-on-sight list, the same in every profile

local NEARBY, HOUR = 60, 3600       -- seconds a sighting counts as nearby, and is kept
local SEEN_MAX, IGNORE_MAX, KOS_MAX = 200, 500, 500
local ALERT_AGAIN = 60              -- seconds before the same enemy alerts again
local STATS_MAX, COUNT_MAX = 500, 99999   -- enemies with counts kept per toon; one count's top
local FIELD_MAX, MSG_MAX = 64, 255  -- characters of a name, guild or zone, and of a message
local MAX_LEVEL = 80
local REREAD = 15                   -- seconds between reads of the plates, target and focus
local RELAY_WAITING, RELAY_GAP, RELAY_STALE = 5, 2, 30
local REDRAW = 5                    -- seconds between redraws while the window shows
local TOKENS = { target = true, focus = true, mouseover = true }
local W, ROW, PAD = 420, 34, 8

local seen = {}     -- name key -> { key, name, level, class, guild, zone, at, by }
local plates = {}   -- nameplate tokens shown now
local relayedAt = {}   -- name key -> when this follower last sent it
local ignore        -- HaploBoxDB.enemyIgnore: name key -> name
local kos           -- HaploBoxDB.enemyKos: name key -> name; "guild:" .. guild key -> guild name
local alerted = {}  -- name key -> when its kill-on-sight alert last showed
local stats         -- HaploBoxCharDB.enemyStats: name key -> { name, w, l, at }
local teamStats = {}   -- leader: follower key -> name key -> { w, l }, this session's reports
local relay
local win, tab = nil, "nearby"
local queueRedraw

-- a name, guild or zone without the message separator and control characters, at most
-- FIELD_MAX characters; nil when there is nothing readable
local function clean(s)
	s = HB.CleanField(s)
	s = s and s:gsub("%c", ""):sub(1, FIELD_MAX)
	return s ~= "" and s or nil
end

-- -1 for a level the toon cannot judge (a skull), nil when unknown
local function levelOf(u)
	local n = HB.Read("number", UnitLevel, u)
	if n == -1 then return -1 end
	return n and n >= 1 and n <= MAX_LEVEL and math.floor(n) or nil
end

local function classOf(u)
	local ok, _, file = HB.PCall(UnitClass, u)
	return ok and HB.Readable(file, "string") or nil
end

local function size(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- drops sightings older than an hour, then the oldest past SEEN_MAX
local function prune()
	local now = GetTime()
	for key, e in pairs(seen) do
		if now - e.at > HOUR then seen[key] = nil end
	end
	for _ = SEEN_MAX + 1, size(seen) do
		local oldest
		for _, e in pairs(seen) do
			if not oldest or e.at < oldest.at then oldest = e end
		end
		seen[oldest.key] = nil
	end
end

local function guildKey(guild) return guild and "guild:" .. guild:lower() end

-- "player" or "guild" when that enemy is on the kill-on-sight list, else nil
local function kosWhy(name, guild)
	local key = HB.Norm(name)
	if key and kos[key] then return "player" end
	if guild and kos[guildKey(guild)] then return "guild" end
	return nil
end

local function kosAlert(e)
	local why = kosWhy(e.name, e.guild)
	local now = GetTime()
	if not why or (alerted[e.key] and now - alerted[e.key] < ALERT_AGAIN) then return end
	alerted[e.key] = now
	HB.LeaderAlert("Kill on sight: " .. e.name .. (e.guild and (" <" .. e.guild .. ">") or "")
		.. (e.zone and (" - " .. e.zone) or "") .. (e.by and (" (seen by " .. e.by .. ")") or ""))
	HB.PlaySound("enemyKos")
end

-- Keeps a sighting; a field not read this time keeps what an earlier sighting read.
-- by: the follower who saw it. True when it was kept.
local function note(name, level, class, guild, zone, by)
	local key = HB.Norm(name)
	if not key or ignore[key] or HB.IsTeamName(name) then return false end
	local e = seen[key] or { key = key }
	seen[key] = e
	e.name, e.at, e.by = name, GetTime(), by
	e.level, e.class = level or e.level, class or e.class
	e.guild, e.zone = guild or e.guild, zone or e.zone
	kosAlert(e)
	prune()
	queueRedraw()
	return true
end

-- An enemy player on that unit token. Its name may be secret in combat: the sighting is
-- then skipped, and the next read of the plates after combat takes it.
local function read(u)
	if HB.Read("boolean", UnitIsPlayer, u) ~= true or HB.Read("boolean", UnitIsEnemy, "player", u) ~= true then return end
	local name = clean(HB.UnitIdent(u))
	if not name then return end
	local level, class = levelOf(u), classOf(u)
	local guild, zone = clean(HB.Read("string", GetGuildInfo, u)), clean(HB.Read("string", GetZoneText))
	if note(name, level, class, guild, zone) then
		seen[HB.Norm(name)].guid = HB.Read("string", UnitGUID, u) or seen[HB.Norm(name)].guid
		relay(name, level, class, guild, zone)
	end
end

local function readAll()
	for u in pairs(plates) do read(u) end
	read("target")
	read("focus")
	prune()
	queueRedraw()
end

-- ---------------------------------------------------------------- team
local toLeader

-- A follower sends a sighting new to it, or sent more than RELAY_STALE seconds ago.
function relay(name, level, class, guild, zone)
	local key = HB.Norm(name)
	if relayedAt[key] and GetTime() - relayedAt[key] < RELAY_STALE then return end
	local msg = "Ep|" .. name .. "|" .. (level and tostring(level) or "") .. "|" .. (class or "") .. "|"
		.. (guild or "") .. "|" .. (zone or "")
	if #msg <= MSG_MAX and toLeader(msg) then relayedAt[key] = GetTime() end
end

local function onSighting(sender, msg)
	if #msg > MSG_MAX or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local name, level, class, guild, zone = msg:match("^Ep|([^|]+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
	if not name or #name > FIELD_MAX or #guild > FIELD_MAX or #zone > FIELD_MAX
		or (name .. guild .. zone):find("%c") then return end
	if level == "-1" then
		level = -1
	elseif level == "" then
		level = nil
	else
		level = HB.WireNumber(level)
		if not level or level < 1 or level > MAX_LEVEL then return end
	end
	if class ~= "" and not class:match("^%u+$") then return end
	note(name, level, class ~= "" and class or nil, guild ~= "" and guild or nil, zone ~= "" and zone or nil,
		HB.ShortName(sender))
end

-- ---------------------------------------------------------------- wins and losses
-- one more win ("w") or loss ("l") against a sighted enemy; the oldest past STATS_MAX dropped
local function count(e, kind)
	local s = stats[e.key] or { name = e.name, w = 0, l = 0 }
	stats[e.key] = s
	s[kind], s.at = math.min(s[kind] + 1, COUNT_MAX), time()
	for _ = STATS_MAX + 1, size(stats) do
		local oldest
		for key, t in pairs(stats) do
			if not oldest or t.at < stats[oldest].at then oldest = key end
		end
		stats[oldest] = nil
	end
	if not HB.IAmLeader() then toLeader("Es|" .. s.name .. "|" .. s.w .. "|" .. s.l) end
	queueRedraw()
end

-- an enemy player this toon killed: one it saw in the last hour, by its GUID
local function onPartyKill(attacker, target)
	if HB.secret(attacker) or HB.secret(target) or attacker ~= HB.Read("string", UnitGUID, "player") then return end
	for _, e in pairs(seen) do
		if e.guid == target then count(e, "w") return end
	end
end

-- this toon died: the killing blow's source in the game's death recap (its first event),
-- when that is an enemy player seen in the last hour
local function onDeath()
	local events = HB.Readable(HB.Call(HB.ReadField(C_DeathRecap, "GetRecapEvents", "function")), "table")
	local source = clean(HB.ReadField(events and events[1], "sourceName", "string"))
	local e = source and seen[HB.Norm(source)]
	if e then count(e, "l") end
end

-- leader: a follower's counts against one enemy
local function onCounts(sender, msg)
	if #msg > MSG_MAX or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local name, w, l = msg:match("^Es|([^|]+)|(%d+)|(%d+)$")
	w, l = HB.WireNumber(w), HB.WireNumber(l)
	local key = name and #name <= FIELD_MAX and not name:find("%c") and HB.Norm(name)
	if not (key and w and l and w <= COUNT_MAX and l <= COUNT_MAX) then return end
	local from = HB.Norm(sender)
	teamStats[from] = teamStats[from] or {}
	if not teamStats[from][key] and size(teamStats[from]) >= STATS_MAX then return end
	teamStats[from][key] = { w = w, l = l }
	queueRedraw()
end

-- wins and losses against an enemy: this toon's, plus the followers' reports on the leader
local function score(key)
	local s = stats[key]
	local w, l = s and s.w or 0, s and s.l or 0
	for _, t in pairs(teamStats) do
		if t[key] then w, l = w + t[key].w, l + t[key].l end
	end
	return w, l
end

-- ---------------------------------------------------------------- ignore and kill-on-sight lists
local refreshMarks, refreshButton

local function setIgnored(name, key, on)
	if on then
		if size(ignore) >= IGNORE_MAX then
			HB.print("Enemy players: the ignore list is full (" .. IGNORE_MAX .. ")")
			return
		end
		ignore[key], seen[key], kos[key] = name, nil, nil
	else
		ignore[key] = nil
	end
	refreshMarks()
	queueRedraw()
end

-- a player (key: its name key) or a whole guild (key: guildKey) on the kill-on-sight list or off
local function setKos(label, key, on)
	if on then
		if size(kos) >= KOS_MAX then
			HB.print("Enemy players: the kill-on-sight list is full (" .. KOS_MAX .. ")")
			return
		end
		kos[key], ignore[key] = label, nil
	else
		kos[key] = nil
	end
	HB.print("Enemy players: " .. label .. (on and " is kill on sight" or " is off the kill-on-sight list"))
	refreshMarks()
	refreshButton()
	queueRedraw()
end

-- a saved list with its entries checked (keyOf gives an entry's key from its label), at most max
local function loadList(dbKey, max, keyOf)
	local saved, out = HaploBoxDB[dbKey], {}
	if type(saved) == "table" then
		for key, label in pairs(saved) do
			if size(out) < max and type(label) == "string" and #label <= FIELD_MAX and keyOf(key, label) == key then
				out[key] = label
			end
		end
	end
	return out
end
local function playerKey(_, name) return HB.Norm(name) end
local function kosKey(key, label)
	if tostring(key):find("^guild:") then return guildKey(label) end
	return HB.Norm(label)
end

-- ---------------------------------------------------------------- marks, button, tooltip
local marks = {}   -- nameplate token -> its kill-on-sight mark
local button

-- an enemy player's name and guild on a unit token, when readable
local function enemyOn(u)
	if HB.Read("boolean", UnitIsPlayer, u) ~= true or HB.Read("boolean", UnitIsEnemy, "player", u) ~= true then return nil end
	return clean(HB.UnitIdent(u)), clean(HB.Read("string", GetGuildInfo, u))
end

-- a red "KOS" over the nameplate of a kill-on-sight enemy
-- blizzard: enemy-kos-plates
local function markPlate(u)
	local name, guild = enemyOn(u)
	local plate = name and kosWhy(name, guild) and HB.Call(C_NamePlate.GetNamePlateForUnit, u)
	local m = marks[u]
	if not (plate and HB.Skins.AnchorSafe(plate)) then
		if m then m:Hide() end
		return
	end
	if not m then
		m = UIParent:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		m:SetText("KOS")
		m:SetTextColor(1, 0.2, 0.2)
		marks[u] = m
	end
	m:ClearAllPoints()
	m:SetPoint("BOTTOM", plate, "TOP", 0, 2)
	m:Show()
end
function refreshMarks()
	for u, m in pairs(marks) do if not plates[u] then m:Hide() end end
	for u in pairs(plates) do markPlate(u) end
end

-- the target frame in use: HaploBox's, else the game's
-- blizzard: enemy-kos-target
local function targetFrame() return HB.UnitFrame and HB.UnitFrame("target") or TargetFrame end

-- the button shows for an enemy player target: a click puts it on the kill-on-sight list or
-- takes it off, a shift-click its guild
function refreshButton()
	if not button then return end
	local name, guild = enemyOn("target")
	local frame = targetFrame()
	if not (name and frame and HB.Skins.AnchorSafe(frame)) then button:Hide() return end
	button.name, button.guild = name, guild
	button:ClearAllPoints()
	button:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
	button:SetText(kosWhy(name, guild) and "KOS -" or "KOS +")
	button:Show()
end

local function onButton(self)
	local name, guild = self.name, self.guild
	if IsShiftKeyDown() then
		if not guild then HB.print("Enemy players: " .. name .. " is in no guild") return end
		setKos(guild, guildKey(guild), not kos[guildKey(guild)])
	else
		setKos(name, HB.Norm(name), not kos[HB.Norm(name)])
	end
end

local function buildButton()
	button = HB.UI.Button(UIParent, "KOS +", 48, 18)
	button:Hide()
	button:SetScript("OnClick", onButton)
	button:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Kill on sight")
		GameTooltip:AddLine("Click: this player on the list or off it. Shift-click: the whole guild.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function onUnitTooltip(tip)
	if not (M.enabled and tip and tip.GetUnit) then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	if not ok or not unit then return end
	local name, guild = enemyOn(unit)
	local why = name and kosWhy(name, guild)
	if why then tip:AddLine(why == "guild" and ("Kill on sight: guild " .. guild) or "Kill on sight", 1, 0.2, 0.2) end
end

-- ---------------------------------------------------------------- window
local TABS = { { "nearby", "Nearby" }, { "hour", "Last hour" }, { "kos", "Kill on sight" }, { "ignored", "Ignored" } }

local function listed()
	local out = {}
	if tab == "ignored" or tab == "kos" then
		for key, name in pairs(tab == "kos" and kos or ignore) do
			out[#out + 1] = { key = key, name = name, ignored = tab == "ignored", kos = tab == "kos",
				guild = key:find("^guild:") and name or nil }
		end
		table.sort(out, function(a, b) return a.key < b.key end)
		return out
	end
	local now, limit = GetTime(), tab == "nearby" and NEARBY or HOUR
	for _, e in pairs(seen) do
		if now - e.at <= limit then out[#out + 1] = e end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

local function levelText(level)
	if level == -1 then return "??" end
	return level and tostring(level) or "?"
end

local function rowMenu(r)
	local e = r.entry
	if not e then return end
	local rows
	if e.kos then
		rows = { { text = "Off the kill-on-sight list", pick = function() setKos(e.name, e.key, false) end } }
	elseif e.ignored then
		rows = { { text = "Stop ignoring", pick = function() setIgnored(e.name, e.key, false) end } }
	else
		rows = { { text = "Ignore", pick = function() setIgnored(e.name, e.key, true) end } }
		if not kos[e.key] then
			rows[#rows + 1] = { text = "Kill on sight", pick = function() setKos(e.name, e.key, true) end }
		end
		local g = guildKey(e.guild)
		if g and not kos[g] then
			rows[#rows + 1] = { text = "Kill on sight: guild " .. e.guild, pick = function() setKos(e.guild, g, true) end }
		end
	end
	HB.UI.ShowMenu(r, rows, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", width = 180 })
end

local function row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win.content)
	r:SetSize(W - 2 * PAD - 12, ROW - 2)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	r:RegisterForClicks("RightButtonUp")
	S.Border(r)
	r.name = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.name:SetPoint("TOPLEFT", 6, -3)
	r.name:SetPoint("RIGHT", -6, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.info = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.info:SetPoint("BOTTOMLEFT", 6, 3)
	r.info:SetPoint("RIGHT", -6, 0)
	r.info:SetJustifyH("LEFT")
	r.info:SetWordWrap(false)
	r:SetScript("OnClick", rowMenu)
	win.rows[i] = r
	return r
end

local function redraw()
	if not (win and win:IsShown()) then return end
	local list, now = listed(), GetTime()
	for i, e in ipairs(list) do
		local r = row(i)
		r.entry = e
		local cr, cg, cb = S.ClassColor(e.class)
		local listOnly = e.ignored or e.kos
		local label = e.kos and e.guild and ("<" .. e.guild .. ">") or e.name
		r.name:SetText((cr and S.ColorText(cr, cg, cb, label) or label) .. (listOnly and "" or ("  " .. levelText(e.level))))
		local parts = {}
		local w, l = score(e.key)
		if w + l > 0 then parts[#parts + 1] = "won " .. w .. ", lost " .. l end
		if not listOnly then
			parts[#parts + 1] = kosWhy(e.name, e.guild) and "|cffff3333KOS|r" or nil
			parts[#parts + 1] = e.guild and ("<" .. e.guild .. ">") or nil
			parts[#parts + 1] = e.zone
			parts[#parts + 1] = HB.MinSec(now - e.at) .. " ago"
			parts[#parts + 1] = e.by and ("seen by " .. e.by) or nil
		end
		r.info:SetText(table.concat(parts, " - "))
		r:Show()
	end
	for i = #list + 1, #win.rows do win.rows[i].entry = nil win.rows[i]:Hide() end
	win.content:SetHeight(math.max(1, #list * ROW))
	for _, b in ipairs(win.tabs) do
		b.highlight = b.id == tab
		b:Paint()
	end
	win.empty:SetShown(#list == 0)
end

local redrawQueued = false
function queueRedraw()
	if redrawQueued or not (win and win:IsShown()) then return end
	redrawQueued = true
	C_Timer.After(0, function() redrawQueued = false redraw() end)
end

-- one redraw loop while the window shows; a show while its timer waits only redraws
local ticking = false
local function tick()
	ticking = win:IsShown()
	if not ticking then return end
	redraw()
	C_Timer.After(REDRAW, tick)
end

local function build()
	win = HB.Unlock.Window("HaploBoxEnemyWindow", { id = "enemies", title = "Enemy players",
		posKey = "enemiesPos", defaultPoint = { "CENTER", 260, 80 }, onShow = function() if ticking then redraw() else tick() end end })
	win.rows, win.tabs = {}, {}
	win:SetSize(W, 360)
	local x = PAD
	for _, t in ipairs(TABS) do
		local b = HB.UI.Button(win, t[2], 90, 22)
		b.id = t[1]
		b:SetPoint("TOPLEFT", x, -30)
		b:SetScript("OnClick", function() tab = t[1] redraw() end)
		win.tabs[#win.tabs + 1] = b
		x = x + 96
	end
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -58)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.empty = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.empty:SetPoint("TOPLEFT", PAD, -62)
	win.empty:SetText("Nobody listed. Right-click a player to ignore them or mark them kill on sight.")
end

local function toggle()
	if win:IsShown() then win:Hide() else win:Show() end
end

HB.Test.Enemies = function() return win, seen, marks, button, stats end

function M:OnEnable()
	if C_AddOns.IsAddOnLoaded("Spy") then
		HB.print("Enemy players: Spy is loaded, so HaploBox's enemy list stays off until Spy is disabled.")
		return
	end
	ignore = loadList("enemyIgnore", IGNORE_MAX, playerKey)
	kos = loadList("enemyKos", KOS_MAX, kosKey)
	HaploBoxDB.enemyIgnore, HaploBoxDB.enemyKos = ignore, kos
	stats = {}
	for key, s in pairs(type(HaploBoxCharDB.enemyStats) == "table" and HaploBoxCharDB.enemyStats or {}) do
		if size(stats) < STATS_MAX and type(s) == "table" and type(s.name) == "string" and HB.Norm(s.name) == key
			and HB.Finite(s.w, 0, COUNT_MAX) and HB.Finite(s.l, 0, COUNT_MAX) and HB.Finite(s.at) then
			stats[key] = { name = s.name, w = math.floor(s.w), l = math.floor(s.l), at = s.at }
		end
	end
	HaploBoxCharDB.enemyStats = stats
	toLeader = HB.LeaderQueue("enemies", RELAY_WAITING, RELAY_GAP)
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(u) plates[u] = true read(u) markPlate(u) end)
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(u)
		plates[u] = nil
		if marks[u] then marks[u]:Hide() end
	end)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", function() read("target") refreshButton() end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() read("focus") end)
	self:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() read("mouseover") end)
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(u)
		if plates[u] or TOKENS[u] then read(u) end
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", readAll)
	self:RegisterComm("Ep", onSighting)
	self:RegisterComm("Es", onCounts)
	self:RegisterEvent("PARTY_KILL", onPartyKill)
	self:RegisterEvent("PLAYER_DEAD", function() C_Timer.After(1, onDeath) end)   -- the recap is built after the event
	self:RegisterSlash("enemies", toggle, "- show or hide the enemy players seen")
	build()
	buildButton()
	local types = Enum and Enum.TooltipDataType
	if types and types.Unit and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnitTooltip)
	end
	self:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
	C_Timer.NewTicker(REREAD, readAll)
end
