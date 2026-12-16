-- Enemy players: the enemy players this toon sees on nameplates, as its target, focus or
-- mouseover and casting, and those the team's followers see, in a nearby list (the last
-- minute) and a last-hour list, kept in memory only; an ignore list, saved for the account.
-- A follower sends each sighting to the leader by addon whisper, with the name, level,
-- class, guild and zone alone. Off by default; with Spy loaded it stays off.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("enemies", {
	title = "Enemy players",
	help = "Lists the enemy players the team sees, nearby and in the last hour, with an ignore list; /hb enemies.",
	default = false,
})

HB.Profiles.AccountKey("enemyIgnore")   -- the ignore list, the same in every profile

local NEARBY, HOUR = 60, 3600       -- seconds a sighting counts as nearby, and is kept
local SEEN_MAX, IGNORE_MAX = 200, 500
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

local function count()
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	return n
end

-- drops sightings older than an hour, then the oldest past SEEN_MAX
local function prune()
	local now = GetTime()
	for key, e in pairs(seen) do
		if now - e.at > HOUR then seen[key] = nil end
	end
	for _ = SEEN_MAX + 1, count() do
		local oldest
		for _, e in pairs(seen) do
			if not oldest or e.at < oldest.at then oldest = e end
		end
		seen[oldest.key] = nil
	end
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
	if note(name, level, class, guild, zone) then relay(name, level, class, guild, zone) end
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

-- ---------------------------------------------------------------- ignore list
local function setIgnored(name, key, on)
	if on then
		local n = 0
		for _ in pairs(ignore) do n = n + 1 end
		if n >= IGNORE_MAX then
			HB.print("Enemy players: the ignore list is full (" .. IGNORE_MAX .. ")")
			return
		end
		ignore[key], seen[key] = name, nil
	else
		ignore[key] = nil
	end
	queueRedraw()
end

-- the saved list with its names checked, at most IGNORE_MAX
local function loadIgnore()
	local saved = HaploBoxDB.enemyIgnore
	ignore = {}
	local n = 0
	if type(saved) == "table" then
		for key, name in pairs(saved) do
			if n < IGNORE_MAX and type(name) == "string" and #name <= FIELD_MAX and HB.Norm(name) == key then
				ignore[key], n = name, n + 1
			end
		end
	end
	HaploBoxDB.enemyIgnore = ignore
end

-- ---------------------------------------------------------------- window
local TABS = { { "nearby", "Nearby" }, { "hour", "Last hour" }, { "ignored", "Ignored" } }

local function listed()
	local out = {}
	if tab == "ignored" then
		for key, name in pairs(ignore) do out[#out + 1] = { key = key, name = name, ignored = true } end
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
	HB.UI.ShowMenu(r, { e.ignored
		and { text = "Stop ignoring", pick = function() setIgnored(e.name, e.key, false) end }
		or { text = "Ignore", pick = function() setIgnored(e.name, e.key, true) end } },
		{ point = "TOPLEFT", relativePoint = "BOTTOMLEFT", width = 120 })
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
		r.name:SetText((cr and S.ColorText(cr, cg, cb, e.name) or e.name) .. (e.ignored and "" or ("  " .. levelText(e.level))))
		local parts = {}
		if not e.ignored then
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
		x = x + 94
	end
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -58)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.empty = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.empty:SetPoint("TOPLEFT", PAD, -62)
	win.empty:SetText("Nobody listed. Right-click a player to ignore them.")
end

local function toggle()
	if win:IsShown() then win:Hide() else win:Show() end
end

HB.Test.Enemies = function() return win, seen end

function M:OnEnable()
	if C_AddOns.IsAddOnLoaded("Spy") then
		HB.print("Enemy players: Spy is loaded, so HaploBox's enemy list stays off until Spy is disabled.")
		return
	end
	loadIgnore()
	toLeader = HB.LeaderQueue("enemies", RELAY_WAITING, RELAY_GAP)
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(u) plates[u] = true read(u) end)
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(u) plates[u] = nil end)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", function() read("target") end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() read("focus") end)
	self:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() read("mouseover") end)
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(u)
		if plates[u] or TOKENS[u] then read(u) end
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", readAll)
	self:RegisterComm("Ep", onSighting)
	self:RegisterSlash("enemies", toggle, "- show or hide the enemy players seen")
	build()
	self:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
	C_Timer.NewTicker(REREAD, readAll)
end
