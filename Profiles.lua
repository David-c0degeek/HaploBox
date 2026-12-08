-- Profiles: named sets of HaploBox settings and frame positions.
-- The saved settings themselves (HaploBoxDB) are the profile "Default"; the others
-- live in HaploBoxDB.profiles.
-- Which one a character uses: its own pick, else the leader profile while it leads
-- or plays in the main (big) game window, else the profile of its team role, else
-- Default. Some saved things belong to the account, not to a profile (ACCOUNT): every
-- profile reads and writes them in the same place.
local HB = HaploBox
local P = {}
HB.Profiles = P

local DEFAULT = "Default"
P.DEFAULT = DEFAULT
-- "lead:<role>": the profile of a character of that role while it leads (or plays in
-- the main window); not set: the leader profile
P.ROLES = { "leader", "lead:tank", "lead:healer", "lead:dps", "tank", "healer", "dps" }
-- the main window: "biggest" (the default) is the team's biggest game window by
-- physical pixel area; a number is a fixed width (physical pixels); 0: never
P.WIDTHS = { "biggest", 0, 1280, 1600, 1920, 2560 }
local BIGGEST = "biggest"
local MAX_NAME = 32
local ACCOUNT = {
	profiles = true, profileFor = true, profilePin = true, mainWindowWidth = true,
	classCache = true, spellMacros = true, nodeNames = true, teamFrameView = true, layouts = true, layoutBackup = true,
	profileShareLastId = true, profileShareNewest = true, profileBackup = true, profilesSeeded = true,
	modules = true,   -- parts on or off: a part starts or stops only at a reload, so never with a profile
}

-- A part's setting that belongs to this toon (each toon is its own WoW account), not to
-- a profile: the same in every profile, never in a profile string. Call it while the
-- files load, before the saved settings are read.
function P.AccountKey(key) ACCOUNT[key] = true end

local active, why = DEFAULT, "no role"
local preview      -- unlock mode shows and edits this layout instead of the window's own
local layoutWaits  -- a layout change waits for the end of combat
local useLayout    -- (layouts, below)
local waiting = false  -- a switch waits: for the end of combat, or for unlock mode to close
local waitFor          -- "combat" or "unlock" while waiting
local holding = 0      -- > 0: profiles are being written; an automatic switch waits for the end

local function root() return HaploBoxDB end
local function store()
	local r = root()
	if type(r.profiles) ~= "table" then r.profiles = {} end
	return r.profiles
end
local function exists(name)
	return name == DEFAULT or (type(name) == "string" and type(store()[name]) == "table")
end
local function refs(key)
	local r = root()
	if type(r[key]) ~= "table" then r[key] = {} end
	return r[key]
end

-- a profile other than Default: account things go to the saved settings themselves
local proxy = {
	__index = function(_, k) if ACCOUNT[k] then return HaploBoxDB[k] end end,
	__newindex = function(t, k, v) if ACCOUNT[k] then HaploBoxDB[k] = v else rawset(t, k, v) end end,
}
local function tableOf(name)
	if name == DEFAULT then return root() end
	local t = store()[name]
	for k in pairs(ACCOUNT) do rawset(t, k, nil) end
	return setmetatable(t, proxy)
end

local function me() return HB.Norm(HB.UnitIdent("player")) end

-- ---------------------------------------------------------------- which profile
function P.MainWindowWidth()
	return tonumber(root().mainWindowWidth) or BIGGEST
end

-- this game window's physical pixel area, or nil
local function myArea()
	if not GetPhysicalScreenSize then return nil end
	local w, h = GetPhysicalScreenSize()
	if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return nil end
	return math.floor(w) * math.floor(h)
end
P.MyArea = myArea  -- sent with the stats (Core)

-- The other team members in my group who are online, by key; {} when there are none;
-- nil while the group is uncertain (a name the game does not know yet). In a party the
-- sizes come with the stats; in a raid with someone outside the team as V whispers
-- (Core), so a raid compares like a party.
local function present()
	local status = HB.GroupStatus()
	if status == "solo" then return {} end
	if status ~= "team" and status ~= "mixed" then return nil end
	local out = {}
	local mine = me()
	for _, u in ipairs(HB.GroupUnits()) do
		local ident = HB.UnitIdent(u)
		if ident and HB.IsTeamName(ident) and HB.Norm(ident) ~= mine
			and not (UnitIsConnected and UnitIsConnected(u) == false) then
			out[HB.Norm(ident)] = true
		end
	end
	return out
end

-- the areas the other team members reported (Core stats), kept only while they are
-- in my group and online; a rejoin is unknown until its next report
local areas = {}
-- An unsure roster (a raid, a name not known yet) drops nothing: the sizes come back
-- into use as they were once the group is readable; who left meanwhile goes then.
local function prune()
	local now = present()
	if not now then return end
	for k in pairs(areas) do if not now[k] then areas[k] = nil end end
end
function P.OnStats(name, s) P.TakeArea(name, type(s) == "table" and s.win or nil) end
-- a member's window area (nil: unknown), from its stats or its V whisper (Core)
-- explicit: the member said its size is unknown (V|), which counts even while the
-- roster cannot be read; a stats message without a size never clears one then
function P.TakeArea(name, area, explicit)
	local k = HB.Norm(name)
	if not k or k == HB.Norm(HB.UnitIdent("player")) then return end
	local now = present()
	local u = HB.GroupUnit(name)
	local offline = u and UnitIsConnected and UnitIsConnected(u) == false
	if offline or (now and not now[k]) then area = nil end   -- left, offline or not on the team
	-- an unsure roster (Core takes stats from group members only): a size is kept, a
	-- report without one changes nothing; prune() sorts out who left once it is readable
	if not now and area == nil and not offline and not explicit then return end
	if area == areas[k] then return end   -- most stats carry no new size
	areas[k] = area
	P.Check()
end

-- Is this the main window, and why: "main", "alone" (no other team member in the
-- group: the only window), "not", "tie" (an equal biggest: none is the main window),
-- "waiting" (a member has not reported yet), "unknown" (a raid or an uncertain group:
-- no comparison), "off", or "width" / "narrow" for a fixed width.
function P.MainWindowState()
	local setting = P.MainWindowWidth()
	if setting ~= BIGGEST then
		if setting <= 0 then return "off" end
		local w = GetPhysicalScreenSize and GetPhysicalScreenSize()
		return (type(w) == "number" and w >= setting) and "width" or "narrow"
	end
	local others = present()
	if not others then return "unknown" end
	if next(others) == nil then return "alone" end
	local mine = myArea()
	if not mine then return "unknown" end
	local missing, tie = false, false
	for k in pairs(others) do
		local a = areas[k]
		if not a then missing = true
		elseif a > mine then return "not"
		elseif a == mine then tie = true end
	end
	if tie then return "tie" end
	if missing then return "waiting" end
	return "main"
end

-- "kept": the state is unknown for a moment (a name not known yet, the party turning
-- into a raid) and this window was the main window just before: it stays so for at
-- most KEEP seconds, never across a change of the setting.
local KEEP = 30
local known, unknownSince   -- the last answer from a known state; when unknown began
local function state()
	local st = P.MainWindowState()
	if st ~= "unknown" then
		known, unknownSince = (st == "main" or st == "alone" or st == "width"), nil
		return st
	end
	if P.MainWindowWidth() ~= BIGGEST or not known then return st end
	local now = GetTime()
	if not unknownSince then
		unknownSince = now
		C_Timer.After(KEEP + 0.5, function() P.Check() end)   -- look again when it runs out
	end
	if now - unknownSince <= KEEP then return "kept" end
	return st
end
P.MainWindowReason = state
function P.IsMainWindow()
	local st = state()
	return st == "main" or st == "alone" or st == "width" or st == "kept"
end
local lastMain  -- the last answer: the parts hear when it changes
local function mainChanged()
	local now = P.IsMainWindow()
	if now ~= lastMain then
		lastMain = now
		HB.Notify("MainWindowChanged", now)
	end
end

-- the profile this character should use, and why
function P.Wanted()
	local key = me()
	local pin = key and refs("profilePin")[key]
	if pin and exists(pin) then return pin, "picked" end
	local f = refs("profileFor")
	local function of(k) return exists(f[k]) and f[k] or DEFAULT end
	local role = HB.MyRole()
	local function leading() return role and exists(f["lead:" .. role]) and f["lead:" .. role] or of("leader") end
	if HB.IAmLeader() then return leading(), "leader" end
	if P.IsMainWindow() then return leading(), "main window" end
	if role then return of(role), role end
	return DEFAULT, "no role"
end

function P.Active() return active, why end
function P.Picked() local key = me() return key and refs("profilePin")[key] end
function P.For(role) return refs("profileFor")[role] end
function P.Waiting() return waiting end
function HB.Test.ProfilesWaitingFor() return waiting and waitFor or nil end
-- "after combat" or "after unlock mode", for what a waiting switch waits for
function P.WaitText() return waitFor == "unlock" and "after unlock mode" or "after combat" end

function P.List()
	local out, rest = { DEFAULT }, {}
	for n in pairs(store()) do rest[#rest + 1] = n end
	table.sort(rest)
	for _, n in ipairs(rest) do out[#out + 1] = n end
	return out
end

-- ---------------------------------------------------------------- switching
-- Everything that draws from the settings draws again: each part redraws on ProfileChanged.
local function redraw()
	if HB.Style then HB.Style.Apply() end
	HB.Notify("StyleChanged")
	HB.Notify("ProfileChanged", active)
	if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
end

-- the settings' values now, to see afterwards which ones changed
local function values()
	local out = {}
	for k, default in pairs(HB.DEFAULTS) do
		if type(default) ~= "table" then out[k] = HB.db[k] end
	end
	return out
end

-- After the settings in use changed: each changed setting does what it does when set
-- by hand, then everything draws again.
local function settle(before)
	for k, default in pairs(HB.DEFAULTS) do
		if type(default) ~= "table" and HB.db[k] ~= before[k] then
			local ok, err = pcall(HB.OptionEffects, k, HB.db[k])
			if not ok then HB.print(k .. ": " .. tostring(err)) end
		end
	end
	redraw()
end

local function use(name, reason)
	if HB.Unlock and HB.Unlock.IsActive() then HB.Unlock.Close() end
	local before = values()
	local t = tableOf(name)
	HB.FillDefaults(t)
	HB.db, active, why = t, name, reason
	useLayout(false)   -- the window may have changed with the profile
	settle(before)
	HB.print("profile |cffffff00" .. name .. "|r (" .. reason .. ")")
end

-- The first time: a profile per role (Leader, Tank, Healer, Damage), each a copy of
-- Default, given to its role unless the role has one. Nothing looks different until
-- one of them is changed. A name that is already there is kept and used.
local STARTERS = { { "Leader", "leader" }, { "Tank", "tank" }, { "Healer", "healer" }, { "Damage", "dps" } }
local function seed()
	local r = root()
	if r.profilesSeeded then return end
	r.profilesSeeded = true
	for _, s in ipairs(STARTERS) do
		local name = P.Find(s[1])
		if not name then
			name = s[1]
			store()[name] = P.Clean(r)
		end
		if refs("profileFor")[s[2]] == nil then refs("profileFor")[s[2]] = name end
	end
end

-- At load, before any part starts: the profile the parts' settings come from (their
-- switches are the toon's own, the same in every profile).
function P.Start()
	seed()
	local name, reason = P.Wanted()
	local t = tableOf(name)
	HB.FillDefaults(t)
	HB.db, active, why, waiting, waitFor = t, name, reason, false, nil
	lastMain = P.IsMainWindow()
	preview = nil
	useLayout(false)
end

-- Switches when the wanted profile changed; in combat when combat ends.
function P.CombatEnded()  -- Core, before the parts
	if waiting then P.Check() end
	if layoutWaits then useLayout(true) end
end

-- byUser: the player's own action (a pick, a role's profile, a delete, accepted shared
-- profiles), which switches at once; any other switch waits while unlock mode is open.
function P.Check(byUser)
	if not HB.db or not HaploBoxDB then return end
	if holding > 0 then return end   -- in the middle of writing profiles: the writer checks after
	mainChanged()
	local name, reason = P.Wanted()
	if name == active then
		why, waiting, waitFor = reason, false, nil
		-- the same profile in another window (a swap): the window's layout; in unlock mode
		-- the layout being edited stays until it closes
		if not (HB.Unlock and HB.Unlock.IsActive()) then useLayout(true) end
		-- the settings show why this profile is on, the window sizes and what waits:
		-- redrawn once for a burst of checks
		if HB.RefreshSettingsViewsSoon then HB.RefreshSettingsViewsSoon() end
		return
	end
	if InCombatLockdown() then
		waiting, waitFor = true, "combat"
		if HB.RefreshSettingsViewsSoon then HB.RefreshSettingsViewsSoon() end   -- shows what waits
		return
	end
	if not byUser and HB.Unlock and HB.Unlock.IsActive() then
		waiting, waitFor = true, "unlock"   -- Unlock.Close looks again
		if HB.RefreshSettingsViewsSoon then HB.RefreshSettingsViewsSoon() end
		return
	end
	waiting, waitFor = false, nil   -- before use(): its Unlock.Close finds nothing waiting
	use(name, reason)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
	-- names: only the player's and the group's (not every nameplate or target)
	if event == "UNIT_NAME_UPDATE" and not (type(unit) == "string"
		and (unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$"))) then
		return
	end
	-- gone offline: forgotten at once, also while another name is unknown
	if event == "UNIT_CONNECTION" and type(unit) == "string" and UnitIsConnected and UnitIsConnected(unit) == false then
		local k = HB.Norm(HB.UnitIdent(unit))
		if k then areas[k] = nil end
	end
	prune()
	if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then P.ScreenChanged() end
	P.Check()
end)
for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", "UNIT_NAME_UPDATE" }) do
	pcall(events.RegisterEvent, events, e)
end

-- ---------------------------------------------------------------- what a profile holds
-- Only these, each checked: the settings (as the settings window sets them), the
-- sounds, the part switches and the frame positions and sizes. Unknown keys and bad
-- values are left out; a value left out is the default.
local POINTS = {}
for p in ("TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT"):gmatch("%S+") do POINTS[p] = true end

local finite = HB.Finite
local function point(p)
	if type(p) ~= "table" or not POINTS[p[1]] or not POINTS[p[2]] then return nil end
	local x, y = finite(p[3], -10000, 10000), finite(p[4], -10000, 10000)
	if x and y then return { p[1], p[2], x, y } end
end
local function frac(p)
	if type(p) ~= "table" then return nil end
	local x, y = finite(p.x, 0, 1), finite(p.y, 0, 1)
	if x and y then return { x = x, y = y } end
end
local function size(v) return finite(v, 1, 4000) end
-- a meter window's size bounds: Meters resizes within them, import keeps only values inside
P.METER = { minW = 120, maxW = 500, minRows = 3, maxRows = 20 }
-- the minimap's size bounds (a square)
P.MINIMAP = { min = 120, max = 360 }
local function meterW(v) return finite(v, P.METER.minW, P.METER.maxW) end
local function meterRows(v)
	v = finite(v, P.METER.minRows, P.METER.maxRows)
	return v and v == math.floor(v) and v or nil
end
-- a meter window docked to another: { to = another window 1-3, side, off }
local DOCK_SIDES = { right = true, left = true, below = true, above = true }
local function meterDock(i)
	return function(v)
		if type(v) ~= "table" then return nil end
		local to, off = finite(v.to, 1, 3), finite(v.off, -10000, 10000)
		if not to or to ~= math.floor(to) or to == i or not DOCK_SIDES[v.side] or not off then return nil end
		return { to = to, side = v.side, off = off }
	end
end
-- { left, top } in UIParent units (the decurse bar, the meter windows), with the two
-- anchors it keeps its distance to once moved to another screen size; lim: the
-- largest size allowed (imports: 10000; the toon's own saved values: any finite number)
local function zoneOk(z) return z == 0 or z == 1 or z == 2 end
local function corner(p, lim)
	if type(p) ~= "table" then return nil end
	lim = lim or 10000
	local l, t = finite(p[1], -lim, lim), finite(p[2], -lim, lim)
	if not (l and t) then return nil end
		if zoneOk(p[3]) and zoneOk(p[4]) then return { l, t, p[3], p[4] } end
	return { l, t }
end
-- a setting kept in the layout: of its default's type, then the setting's own check
local function option(key)
	return function(v)
		local default = HB.DEFAULTS[key]
		if default ~= nil and type(v) == type(default) then return HB.CheckOption(key, v) end
	end
end
local LAYOUT = {
	partyPos = point, leadPos = point,
	ufPlayerPos = corner, ufTargetPos = corner, ufTargetTargetPos = corner, ufFocusPos = corner,
	buffsPos = corner, debuffsPos = corner, xpBarPos = corner, repBarPos = corner, ufResourcesPos = corner,
	cbPlayerPos = corner, cbTargetPos = corner, cbFocusPos = corner,
	abPosmain = corner, abPosbottomleft = corner, abPosbottomright = corner, abPosright = corner, abPosleft = corner, abPosbar5 = corner, abPosbar6 = corner, abPosbar7 = corner, abPosstance = corner, abPospet = corner, abPosvehicle = corner,
	minimapPos = corner, minimapSize = function(v) return finite(v, P.MINIMAP.min, P.MINIMAP.max) end,
	decursePos = corner, meterPos1 = corner, meterPos2 = corner, meterPos3 = corner, bagsPos = corner, bankPos = corner, itemSearchPos = corner, cheapestPos = corner, loadoutPos = corner, flightBarPos = corner, wmPos = corner,
	auraPos = function(v)
		if type(v) ~= "table" then return nil end
		local out = { buffs = frac(v.buffs), debuffs = frac(v.debuffs) }
		if out.buffs or out.debuffs then return out end
	end,
	meterW1 = meterW, meterW2 = meterW, meterW3 = meterW,
	meterRows1 = meterRows, meterRows2 = meterRows, meterRows3 = meterRows,
	meterDock1 = meterDock(1), meterDock2 = meterDock(2), meterDock3 = meterDock(3),
	teamW = size, teamRowH = size, teamMiniW = size, teamMiniH = size, teamSimpleW = size, teamSimpleH = size, teamRaidW = size, teamRaidH = size,
	-- settings that belong to the layout (read with HB.Option), checked as settings
	partyScale = option("partyScale"), decurseSize = option("decurseSize"), decurseVertical = option("decurseVertical"),
}

-- true for a value kept in the layouts, not in a profile (a setting among them is read
-- with HB.Option and written with HB.SetOption like any other)
function P.InLayout(key) return LAYOUT[key] ~= nil end

-- a saved position or size of this toon, checked as an import checks it but with no
-- size limit on corners (the screen can be wider than an import allows): the clean value, or nil
function P.CheckLayout(key, value)
	local check = LAYOUT[key]
	if not check or value == nil then return nil end
	if check == corner then return corner(value, 1e300) end
	return check(value)
end

-- ---------------------------------------------------------------- layouts
-- Frame positions and sizes belong to the window, not to a profile: each toon keeps one
-- layout for the main (big) window and one per role for small windows, the same in
-- every profile (HaploBoxDB.layouts). HB.layout is the one in use. Positions are in
-- UIParent units of the screen the layout was last used on (screen = { w, h }); used
-- on another screen size, a layout is fitted once (each position keeps its distance to
-- its nearest screen anchor, see moveCorners; sizes stay).
P.LAYOUTS = { "main", "tank", "healer", "dps" }
local LAYOUT_OK = { main = true, tank = true, healer = true, dps = true }
local function layoutSet(kind)
	local all = root().layouts
	if type(all) ~= "table" then all = {} root().layouts = all end
	if type(all[kind]) ~= "table" then all[kind] = {} end
	return all[kind]
end

-- the layout this window uses: the main window's, else my role's (no role: damage)
local function ownLayout()
	if P.IsMainWindow() then return "main" end
	local role = HB.MyRole()
	return LAYOUT_OK[role] and role ~= "main" and role or "dps"
end
function P.LayoutKind() return preview or ownLayout() end
P.OwnLayout = ownLayout
function P.PreviewLayout() return preview end

-- Every corner keeps its distance to the nearest anchor of the screen it was saved on:
-- left, centre or right (p[3]: 0, 1, 2) and bottom, middle or top (p[4]), by the third
-- of the screen it lies in, chosen the first time it is moved to another size and kept
-- after, so a move is a translation (exact both ways). Frame sizes stay in UIParent
-- units, so a bar placed beside the centred bars stays beside them on any window size.
-- Point-anchored positions and meter dock offsets already move with their anchors.
local CORNERS = {}   -- every layout key checked as a corner
for k, fn in pairs(LAYOUT) do if fn == corner then CORNERS[#CORNERS + 1] = k end end
local function third(v, extent)
	if v < extent / 3 then return 0 elseif v > extent * 2 / 3 then return 2 end
	return 1
end
local function anchor(zone, extent) return extent and zone * extent / 2 or 0 end
-- in place, from a fw x fh screen to a tw x th one; no size: the reference (the offsets
-- from the anchors, the same at any screen size)
local function moveCorners(c, fw, fh, tw, th)
	for _, k in ipairs(CORNERS) do
		local p = c[k]
		if type(p) == "table" then
			if not (zoneOk(p[3]) and zoneOk(p[4])) then
				p[3], p[4] = fw and third(p[1], fw) or 0, fh and third(p[2], fh) or 0
			end
			p[1] = p[1] - anchor(p[3], fw) + anchor(p[3], tw)
			p[2] = p[2] - anchor(p[4], fh) + anchor(p[4], th)
		end
	end
end
function P.ToReference(c, w, h) moveCorners(c, w, h) end
function P.FromReference(c, w, h) moveCorners(c, nil, nil, w, h) end

-- a fresh, checked copy of a layout's positions and sizes (no screen stamp); own: this
-- toon's own values, whose corners may lie past what a received layout may hold
function P.CleanLayout(src, own)
	local out = {}
	if type(src) ~= "table" then return out end
	for k, fn in pairs(LAYOUT) do
		if src[k] ~= nil then out[k] = (own and fn == corner) and corner(src[k], 1e300) or fn(src[k]) end
	end
	return out
end

-- fits a layout to the screen now and stamps it
local function fit(set)
	local w, h = HB.ScreenSize()
	if not w then return end
	local s = set.screen
	if type(s) == "table" and finite(s[1], 1) and finite(s[2], 1) and (s[1] ~= w or s[2] ~= h) then
		moveCorners(set, s[1], s[2], w, h)
	end
	set.screen = { w, h }
end

-- Puts the wanted layout in use; a change redraws every frame (after combat).
-- Returns true when the layout in use changed.
function useLayout(redrawNow)
	local set = layoutSet(P.LayoutKind())
	if InCombatLockdown() then
		-- frames move after combat; until then a frame that asks reads the new one
		if HB.layout ~= set then HB.layout, layoutWaits = set, true end
		return false
	end
	fit(set)
	if HB.layout == set and not layoutWaits then return false end
	layoutWaits = false
	HB.layout = set
	if redrawNow then redraw() end
	return true
end

-- the screen size or UI scale changed: the layout in use is fitted again
function P.ScreenChanged()
	if not HB.layout then return end
	if InCombatLockdown() then layoutWaits = true return end
	local w, h = HB.ScreenSize()
	local s = HB.layout.screen
	if not w or (type(s) == "table" and s[1] == w and s[2] == h) then return end
	-- steps and drags in unlock mode hold coordinates of the old size: it closes first
	if HB.Unlock and HB.Unlock.IsActive() then HB.Unlock.Close() end
	local before = HB.layout.screen
	fit(HB.layout)
	local now = HB.layout.screen
	if before and now and (before[1] ~= now[1] or before[2] ~= now[2]) then redraw() end
end

-- unlock mode: show and edit another layout (nil: this window's own again)
function P.SetPreviewLayout(kind)
	if kind ~= nil and not LAYOUT_OK[kind] then return nil end
	if InCombatLockdown() and kind ~= nil then return nil end
	preview = kind   -- in combat (unlock mode closes): back to the window's own, frames after combat
	useLayout(true)
	return P.LayoutKind()
end

-- a layout's content in this screen's units, comparable between calls (for undo)
function P.LayoutContent(kind)
	if not LAYOUT_OK[kind] then return nil end
	local set = layoutSet(kind)
	fit(set)
	return P.CleanLayout(set, true)
end

-- replaces a layout with content in this screen's units (nil: empty, every frame at its start)
function P.PutLayout(kind, content)
	if not LAYOUT_OK[kind] then return end
	local set = layoutSet(kind)
	for k in pairs(set) do set[k] = nil end
	for k, v in pairs(P.CleanLayout(content, true)) do set[k] = v end
	fit(set)
	if set == HB.layout then redraw() end
end

local function sound(v)
	if v == false then return false end
	if type(v) == "number" then return finite(v, 1, 1e8) and math.floor(v) or nil end
	if type(v) == "string" then
		v = v:gsub("|", ""):sub(1, 100)
		if v ~= "" then return v end
	end
end

local function setting(k, v, default)
	if type(v) ~= type(default) then return nil end
	return HB.CheckOption(k, v)
end

-- a fresh, checked copy of a profile's content
function P.Clean(src)
	local out = {}
	if type(src) ~= "table" then return out end
	for k, default in pairs(HB.DEFAULTS) do
		if type(default) ~= "table" and not ACCOUNT[k] and not LAYOUT[k] and src[k] ~= nil then
			local v = setting(k, src[k], default)
			if v ~= nil then out[k] = v end
		end
	end
	if type(src.sounds) == "table" then
		out.sounds = {}
		for k in pairs(HB.DEFAULTS.sounds) do
			local v = sound(src.sounds[k])
			if v ~= nil then out.sounds[k] = v end
		end
	end
	return out
end

-- ---------------------------------------------------------------- changing profiles
local function cleanName(s)
	if type(s) ~= "string" then return nil end
	s = HB.Trim((s:gsub("[|%c]", "")))
	if s == "" or #s > MAX_NAME then return nil end
	return s
end
local BAD_NAME = "a name of 1 to " .. MAX_NAME .. " letters"

local RESERVED = { [DEFAULT:lower()] = true, auto = true, list = true, send = true, undo = true }  -- /hb profile words
local function taken(name, except)
	if RESERVED[name:lower()] then return true end
	for n in pairs(store()) do
		if n ~= except and n:lower() == name:lower() then return true end
	end
	return false
end

local function views() if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end end

-- puts content in place of a profile's settings (account things stay)
-- Runs fn while profiles are written: no automatic switch comes in between (one that
-- waits is looked at by the caller afterwards). Errors are raised again after.
function P.Hold(fn, ...)
	holding = holding + 1
	local ok, a, b = pcall(fn, ...)
	holding = holding - 1
	if not ok then error(a, 0) end
	return a, b
end

local function replace(name, content)
	local isActive = name == active
	-- unlock mode closes on the profile as it was, before anything is written
	if isActive and HB.Unlock and HB.Unlock.IsActive() then P.Hold(HB.Unlock.Close) end
	local before = isActive and values()
	local t = tableOf(name)
	for k in pairs(t) do
		if not ACCOUNT[k] then t[k] = nil end
	end
	for k, v in pairs(content) do
		if not ACCOUNT[k] then t[k] = v end
	end
	if before then
		HB.FillDefaults(t)
		settle(before)
		HB.print("profile |cffffff00" .. name .. "|r changed")
	end
	if waiting then P.Check() end   -- a switch that waited for unlock mode (inside P.Hold: the caller's)
end

-- The received-profiles undo record follows a renamed profile (new) and forgets a
-- deleted one (new nil). A stale record under the new name is dropped either way.
local function rekeyBackup(old, new)
	local b = root().profileBackup
	if type(b) ~= "table" or old == new then return end
	if type(b.profiles) == "table" then
		local e = b.profiles[old]
		b.profiles[old] = nil
		if new then b.profiles[new] = e end   -- a stale record under the new name goes
	end
	if type(b.roles) == "table" then
		for role, e in pairs(b.roles) do
			if type(e) ~= "table" then
				b.roles[role] = nil
			else
				-- stale references to the new name (no such profile until now) go first
				if new and e.wrote == new then e.wrote = nil end
				if new and e.before == new then e.before = false end
				if e.wrote == old then e.wrote = new end
				if e.before == old then e.before = new or false end
				if e.wrote == nil then b.roles[role] = nil end
			end
		end
	end
	local function empty(t) return type(t) ~= "table" or next(t) == nil end
	if empty(b.profiles) and empty(b.roles) then root().profileBackup = nil end
end

-- Each returns the profile's name, or nil and why not.
function P.New(name, from)
	if InCombatLockdown() then return nil, "not in combat" end
	name = cleanName(name)
	if not name then return nil, BAD_NAME end
	if taken(name) then return nil, "that name is taken" end
	from = from or active
	if not exists(from) then return nil, "no profile " .. tostring(from) end
	store()[name] = P.Clean(tableOf(from))
	views()
	return name
end

function P.Rename(old, new)
	if InCombatLockdown() then return nil, "not in combat" end
	if old == DEFAULT then return nil, "Default keeps its name" end
	if not exists(old) then return nil, "no profile " .. tostring(old) end
	new = cleanName(new)
	if not new then return nil, BAD_NAME end
	if taken(new, old) then return nil, "that name is taken" end
	if new == old then return new end   -- the same name: nothing to do
	rekeyBackup(old, new)   -- first: an error there leaves the profile as it was
	local s = store()
	s[old], s[new] = nil, s[old]
	for _, key in ipairs({ "profileFor", "profilePin" }) do
		for k, v in pairs(refs(key)) do if v == old then refs(key)[k] = new end end
	end
	if active == old then active = new end
	views()
	return new
end

function P.Delete(name)
	if InCombatLockdown() then return nil, "not in combat" end
	if name == DEFAULT then return nil, "Default cannot be deleted" end
	if not exists(name) then return nil, "no profile " .. tostring(name) end
	rekeyBackup(name, nil)
	store()[name] = nil
	for _, key in ipairs({ "profileFor", "profilePin" }) do
		for k, v in pairs(refs(key)) do if v == name then refs(key)[k] = nil end end
	end
	P.Check(true)
	views()
	return name
end

-- back to the defaults: settings, sounds, part switches and positions
function P.Reset(name)
	if InCombatLockdown() then return nil, "not in combat" end
	name = name or active
	if not exists(name) then return nil, "no profile " .. tostring(name) end
	replace(name, {})
	views()
	return name
end

-- the active profile becomes a copy of another
function P.CopyFrom(src)
	if InCombatLockdown() then return nil, "not in combat" end
	if not exists(src) then return nil, "no profile " .. tostring(src) end
	if src == active then return nil, "that is the profile in use" end
	replace(active, P.Clean(tableOf(src)))
	views()
	return active
end

-- this character's own pick (nil: automatic)
function P.Pick(name)
	if name ~= nil and not exists(name) then return nil, "no profile " .. tostring(name) end
	local key = me()
	if not key then return nil, "no character name yet" end
	refs("profilePin")[key] = name
	P.Check(true)
	return name or "automatic"
end

-- the profile of a role (P.ROLES; nil: not set, so Default or, for lead:<role>, the leader profile)
function P.Assign(role, name)
	local isRole = false
	for _, r in ipairs(P.ROLES) do if r == role then isRole = true end end
	if not isRole then return nil, "no role " .. tostring(role) end
	if name ~= nil and not exists(name) then return nil, "no profile " .. tostring(name) end
	refs("profileFor")[role] = name
	P.Check(true)
	return name or "not set"
end

function P.SetMainWindowWidth(w)
	for _, x in ipairs(P.WIDTHS) do
		if x == w then
			root().mainWindowWidth = (w ~= BIGGEST) and w or nil
			known, unknownSince = nil, nil   -- a new setting starts fresh
			P.Check(true)
			return w
		end
	end
	return nil, "must be biggest, or a width: 0, 1280, 1600, 1920, 2560"
end

-- ---------------------------------------------------------------- profile strings
-- "HB1:" then path=type:value entries, sorted, separated by ";"; paths and values
-- are percent-escaped, so the text has letters, digits and _ - % . : = ; only.
local PREFIX = "HB1:"
local MAX_TEXT = 16384
local MAX_ENTRIES = 500

local function esc(s)
	return (tostring(s):gsub("[^%w_%-]", function(c) return ("%%%02X"):format(c:byte()) end))
end
local function unesc(s)
	return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function flatten(t, prefix, out)
	for k, v in pairs(t) do
		local path = prefix .. esc(k)
		if type(v) == "table" then
			flatten(v, path .. ".", out)
		elseif type(v) == "boolean" then
			out[#out + 1] = path .. "=b:" .. (v and "1" or "0")
		elseif type(v) == "number" then
			out[#out + 1] = path .. "=n:" .. esc(("%.10g"):format(v))
		else
			out[#out + 1] = path .. "=s:" .. esc(v)
		end
	end
end

-- checked content as a profile string; values equal to the default are left out
-- (an import fills them in again)
function P.Encode(content)
	local c = P.Clean(content)
	for k, default in pairs(HB.DEFAULTS) do
		if type(default) ~= "table" and c[k] == default then c[k] = nil end
	end
	if c.sounds then
		for k, v in pairs(c.sounds) do if HB.DEFAULTS.sounds[k] == v then c.sounds[k] = nil end end
		if next(c.sounds) == nil then c.sounds = nil end
	end
	local out = {}
	flatten(c, "", out)
	table.sort(out)
	return PREFIX .. table.concat(out, ";")
end

function P.Export(name)
	name = name or active
	if not exists(name) then return nil, "no profile " .. tostring(name) end
	return P.Encode(tableOf(name))
end

-- a string of flattened entries back into a table (unchecked), or nil and why
local function unflatten(text, prefix)
	if type(text) ~= "string" then return nil, "not a profile string" end
	if #text > MAX_TEXT then return nil, "too long" end
	text = text:gsub("%s", "")
	if text:sub(1, #prefix) ~= prefix then return nil, "not a HaploBox profile string" end
	local t, n = {}, 0
	for entry in text:sub(#prefix + 1):gmatch("[^;]+") do
		n = n + 1
		if n > MAX_ENTRIES then return nil, "too long" end
		local path, kind, raw = entry:match("^([%w_%-%%%.]+)=([bns]):([%w_%-%%]*)$")
		if not path then return nil, "damaged" end
		local v = unesc(raw)
		if kind == "b" then
			if v ~= "1" and v ~= "0" then return nil, "damaged" end
			v = v == "1"
		elseif kind == "n" then
			v = tonumber(v)
			if not v then return nil, "damaged" end
		end
		local parts = {}
		for p in path:gmatch("[^%.]+") do parts[#parts + 1] = unesc(p) end
		if #parts == 0 or #parts > 3 then return nil, "damaged" end
		local node = t
		for i = 1, #parts - 1 do
			local k = tonumber(parts[i]) or parts[i]
			if type(node[k]) ~= "table" then node[k] = {} end
			node = node[k]
		end
		node[tonumber(parts[#parts]) or parts[#parts]] = v
	end
	return t
end

-- a profile string back into checked content
function P.Decode(text)
	local t, err = unflatten(text, PREFIX)
	if not t then return nil, err end
	return P.Clean(t)
end

-- A layout's checked content as a string (for sending and comparing): equal layouts
-- give equal strings.
local LAYOUT_PREFIX = "HBL2:"   -- 2: corners as offsets from their anchors (1 held fractions)
function P.EncodeLayout(content)
	local out = {}
	flatten(P.CleanLayout(content, true), "", out)
	table.sort(out)
	return LAYOUT_PREFIX .. table.concat(out, ";")
end
function P.DecodeLayout(text)
	local t, err = unflatten(text, LAYOUT_PREFIX)
	if not t then return nil, err end
	return P.CleanLayout(t)
end

-- a layout as offsets from the screen anchors in a string: the same for the same layout at any screen
-- size (to see whether it changed since)
function P.LayoutString(kind)
	local c, w, h = P.LayoutContent(kind), HB.ScreenSize()
	if not (c and w) then return nil end
	P.ToReference(c, w, h)
	return P.EncodeLayout(c)
end

function P.Import(text, name)
	if InCombatLockdown() then return nil, "not in combat" end
	local content, err = P.Decode(text)
	if not content then return nil, err end
	name = cleanName(name)
	if not name then return nil, BAD_NAME end
	if taken(name) then return nil, "that name is taken" end
	store()[name] = content
	views()
	return name
end

-- ---------------------------------------------------------------- for sending profiles
P.Escape, P.Unescape = esc, unesc

-- a name a new profile may have (not Default, auto, list, send or undo)
function P.FreeName(name)
	return type(name) == "string" and cleanName(name) == name and not RESERVED[name:lower()]
end

-- a profile's checked content (fresh tables), or nil (no such profile, or Default)
function P.Content(name)
	if name ~= DEFAULT and exists(name) then return P.Clean(tableOf(name)) end
end

-- puts content in as profile name (not Default); nil content removes it
function P.Put(name, content)
	if name == DEFAULT or not P.FreeName(name) then return end
	if content == nil then
		store()[name] = nil
	elseif exists(name) then
		replace(name, content)
	else
		for k in pairs(ACCOUNT) do content[k] = nil end
		store()[name] = content
	end
	views()
end

-- the existing profile with this name in any case, or nil
function P.Find(name)
	if type(name) ~= "string" then return nil end
	if name:lower() == DEFAULT:lower() then return DEFAULT end
	for n in pairs(store()) do if n:lower() == name:lower() then return n end end
end

-- a role assignment as is (P.Check afterwards)
function P.SetFor(role, name) refs("profileFor")[role] = name end

-- true when a pick or a role assignment names the profile
function P.Used(name)
	for _, key in ipairs({ "profileFor", "profilePin" }) do
		for _, v in pairs(refs(key)) do if v == name then return true end end
	end
	return false
end

-- ---------------------------------------------------------------- /hb profile
function P.Slash(rest)
	local word = (rest or ""):match("^(.-)%s*$")
	local lower = word:lower()
	local cmd, arg = lower:match("^(%S+)%s*(.-)$")
	if P.Find(word) and not RESERVED[lower] then cmd = nil end  -- a profile's own name: pick it
	if cmd == "undo" and arg ~= "" then HB.print("/hb profile undo takes no name") return end
	if cmd == "send" or cmd == "undo" then
		local fn = cmd == "send" and HB.SendProfilesToTeam or HB.UndoReceivedProfiles
		if not (fn and HB.GetModule("profileshare") and HB.GetModule("profileshare").enabled) then
			HB.print("profile sharing is switched off")
		elseif cmd == "send" and arg ~= "" then
			fn(P.Find(word:match("^%S+%s+(.+)$")) or arg)
		else
			fn()
		end
		return
	end
	if word == "" or word == "list" then
		local name, reason = P.Active()
		HB.print("profile: |cffffff00" .. name .. "|r (" .. reason .. (waiting and (", another " .. P.WaitText()) or "") .. ")")
		HB.print("profiles: " .. table.concat(P.List(), ", "))
		return
	end
	local name, err
	if word:lower() == "auto" then
		name, err = P.Pick(nil)
	else
		for _, n in ipairs(P.List()) do if n:lower() == word:lower() then word = n end end
		name, err = P.Pick(word)
	end
	if not name then HB.print(err) return end
	HB.print("this character's profile: " .. name)
end
