-- Profiles: named sets of HaploBox settings and frame positions.
-- The saved settings themselves (HaploBoxDB) are the profile "Default"; the others
-- live in HaploBoxDB.profiles.
-- Which one a character uses: its own pick, else the leader profile in the Main view
-- (a per-character choice the player makes with a button, never automatic), else the
-- profile of its team role, else Default. Some saved things belong to the account, not to a profile (ACCOUNT): every
-- profile reads and writes them in the same place.
local HB = HaploBox
local screenChanged
local P = {}
HB.Profiles = P

local DEFAULT = "Default"
P.DEFAULT = DEFAULT
-- "lead:<role>": the profile of a character of that role in the Main view; not set: the
-- leader profile
P.ROLES = { "leader", "lead:tank", "lead:healer", "lead:dps", "tank", "healer", "dps" }
local MAX_NAME = 32
local ACCOUNT = {
	profiles = true, profileFor = true, profilePin = true, profileView = true,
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

-- a profile other than Default: account things go to the saved settings themselves (the
-- only place outside Core.lua that writes a saved setting by its key)
local proxy = {
	__index = function(_, k) if ACCOUNT[k] then return HaploBoxDB[k] end end,
	__newindex = function(t, k, v) if ACCOUNT[k] then HaploBoxDB[k] = v else rawset(t, k, v) end end,   -- luacheck: ignore 122
}
local function tableOf(name)
	if name == DEFAULT then return root() end
	local t = store()[name]
	for k in pairs(ACCOUNT) do rawset(t, k, nil) end
	return setmetatable(t, proxy)
end

local function me() return HB.Norm(HB.UnitIdent("player")) end

-- ---------------------------------------------------------------- which profile
-- The Main view or the Follower view: each character's own choice (profileView), made
-- with a button and kept until the next press. HB.ToggleMainView in combat waits for
-- the end of combat (pending); IsMainView is always the view in use.
local pending   -- a press in combat: the view wanted when combat ends; nil: none

function P.IsMainView()
	local key = me()
	return key ~= nil and refs("profileView")[key] == "main"
end
function P.PendingView() return pending end

-- the profile this character should use, and why
local function wanted()
	local key = me()
	local pin = key and refs("profilePin")[key]
	if pin and exists(pin) then return pin, "picked" end
	local f = refs("profileFor")
	local function of(k) return exists(f[k]) and f[k] or DEFAULT end
	local role = HB.MyRole()
	local function leading() return role and exists(f["lead:" .. role]) and f["lead:" .. role] or of("leader") end
	if P.IsMainView() then return leading(), "main view" end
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
			local ok, err = pcall(HB.OptionEffects, k, HB.db[k], true)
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
	-- the first load: the Main view when this character leads or plays alone, once
	local key = me()
	if key and refs("profileView")[key] == nil then
		refs("profileView")[key] = (HB.IAmLeader() or not IsInGroup()) and "main" or "follower"
	end
	pending = nil
	local name, reason = wanted()
	local t = tableOf(name)
	HB.FillDefaults(t)
	HB.db, active, why, waiting, waitFor = t, name, reason, false, nil
	preview = nil
	useLayout(false)
end

-- Puts a view in use now (out of combat): unlock mode closes first (its preview would
-- hide the new layout), then the profile and layout of that view, then the parts hear.
local function applyView(main)
	local key = me()
	if not key then return end
	if HB.Unlock and HB.Unlock.IsActive() then HB.Unlock.Close() end
	refs("profileView")[key] = main and "main" or "follower"
	P.Check(true)
	HB.Notify("MainViewChanged", main)
	HB.print(main and "Main view" or "Follower view")
end

-- Switches when the wanted profile changed; in combat when combat ends.
function P.CombatEnded()  -- Core, before the parts
	if pending ~= nil then
		local target = pending
		pending = nil
		applyView(target)
	end
	if waiting then P.Check() end
	if layoutWaits then useLayout(true) end
end

-- byUser: the player's own action (a pick, a role's profile, a delete, accepted shared
-- profiles), which switches at once; any other switch waits while unlock mode is open.
function P.Check(byUser)
	if not HB.db or not HaploBoxDB then return end
	if holding > 0 then return end   -- in the middle of writing profiles: the writer checks after
	local name, reason = wanted()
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

-- Where a part shows, by its choice setting: "main" by the part's own Main view rule,
-- "leader" only on the character that leads now (either view), "all" on every character.
function HB.ShownOn(key, mainRule)
	local where = HB.db[key]
	if where == "leader" then return HB.IAmLeader() end
	if where == "all" then return true end
	return mainRule()
end

-- The button: the other view; in combat the press waits for the end of combat, and a
-- second press in combat takes it back.
function HB.ToggleMainView()
	local current = pending
	if current == nil then current = P.IsMainView() end
	local target = not current
	if InCombatLockdown() then
		if target == P.IsMainView() then
			pending = nil
			HB.print("staying in " .. (target and "Main view" or "Follower view"))
		else
			pending = target
			HB.print((target and "Main view" or "Follower view") .. " after combat")
		end
		return
	end
	pending = nil
	applyView(target)
end

-- the screen size or UI scale: the layout in use is fitted again
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function() screenChanged() end)
for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
	pcall(events.RegisterEvent, events, e)
end

-- ---------------------------------------------------------------- what a profile holds
-- Only these, each checked: the settings (as the settings window sets them), the
-- sounds and the frame positions and sizes. Unknown keys and bad
-- values are left out; a value left out is the default.
local POINTS = {}
for p in ("TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT"):gmatch("%S+") do POINTS[p] = true end

local finite = HB.Finite
local function point(p)
	if type(p) ~= "table" or not POINTS[p[1]] or not POINTS[p[2]] then return nil end
	local x, y = finite(p[3], -10000, 10000), finite(p[4], -10000, 10000)
	if x and y then return { p[1], p[2], x, y } end
end
local function size(v) return finite(v, 1, 4000) end
-- a meter window's size bounds: Meters resizes within them, import keeps only values inside
P.METER = { minW = 120, maxW = 500, minRows = 3, maxRows = 20 }
-- the minimap's size bounds (a square)
P.MINIMAP = { min = 120, max = 360 }
-- the enemy players window's size bounds: { width, height }; ENEMIES_SMALL: its small form
P.ENEMIES = { min = { 320, 140 }, max = { 700, 900 } }
P.ENEMIES_SMALL = { min = { 160, 60 }, max = { 700, 900 } }
local function sizeIn(bounds)
	return function(v)
		if type(v) ~= "table" then return nil end
		local w = finite(v[1], bounds.min[1], bounds.max[1])
		local h = finite(v[2], bounds.min[2], bounds.max[2])
		if w and h then return { w, h } end
	end
end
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
	ufPlayerPos = corner, ufPetPos = corner, ufTargetPos = corner, ufTargetTargetPos = corner, ufFocusPos = corner,
	buffsPos = corner, debuffsPos = corner, xpBarPos = corner, repBarPos = corner, ufResourcesPos = corner,
	cbPlayerPos = corner, cbTargetPos = corner, cbFocusPos = corner,
	abPosmain = corner, abPosbottomleft = corner, abPosbottomright = corner, abPosright = corner, abPosleft = corner, abPosbar5 = corner, abPosbar6 = corner, abPosbar7 = corner, abPosstance = corner, abPospet = corner, abPosvehicle = corner,
	minimapPos = corner, minimapSize = function(v) return finite(v, P.MINIMAP.min, P.MINIMAP.max) end,
	decursePos = corner, meterPos1 = corner, meterPos2 = corner, meterPos3 = corner, bagsPos = corner, bankPos = corner, itemSearchPos = corner, cheapestPos = corner, loadoutPos = corner, trainingRanksPos = corner, chatCopyPos = corner, errorsPos = corner, errorsCounterPos = corner, flightBarPos = corner, wmPos = corner, nodeCompassPos = corner, nodeArrowPos = corner,
	teamBuffsPos = corner, teamDebuffsPos = corner, bagBarPos = corner, questTrackerPos = corner, guideWindowPos = corner, guideArrowPos = corner,
	enemiesPos = corner, enemiesSize = sizeIn(P.ENEMIES), enemiesSmallSize = sizeIn(P.ENEMIES_SMALL),
	enemiesShown = function(v) if type(v) == "boolean" then return v end end,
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
-- Frame positions and sizes belong to the view, not to a profile: each toon keeps one
-- layout for the Main view and one per role for the Follower view, the same in
-- every profile (HaploBoxDB.layouts). HB.layout is the one in use. Positions are in
-- UIParent units of the screen the layout was last used on (screen = { w, h }); used
-- on another screen size, a layout is fitted once (each position keeps its distance to
-- its nearest screen anchor, see moveCorners; sizes stay).
P.LAYOUTS = { "main", "tank", "healer", "dps" }
local LAYOUT_OK = { main = true, tank = true, healer = true, dps = true }

-- The standard Main layout: where a new Main layout starts and what a reset in it goes
-- back to (the owner's own, 2026-12-10), saved on a STANDARD_SCREEN of UIParent units
-- and fitted from there like any layout. A key it lacks starts at the frame's default.
local STANDARD_SCREEN = { 1595.76, 1181.54 }
local STANDARD = {
	abPosbar5 = { 1107.17, 608.77, 2, 1 }, abPosbar6 = { 1107.17, 644.77, 2, 1 },
	abPosbar7 = { 1072.88, 150, 1, 0 }, abPosstance = { 570.88, 172, 1, 0 },
	teamBuffsPos = { 1345.21, 164.3, 2, 0 }, decursePos = { 40, 310.77, 0, 0 }, decurseSize = "80",
	minimapPos = { 1369.76, 1177.54, 2, 2 }, minimapSize = 197,
	bagsPos = { 822.8, 557.16, 1, 1 }, bankPos = { 96.02, 1044.56, 0, 2 },
	cheapestPos = { 564.73, 966.77, 0, 2 }, loadoutPos = { 667.88, 1045.54, 1, 2 },
	meterPos1 = { 1307.39, 524.14, 2, 1 }, meterW1 = 282, meterRows1 = 11,
	meterDock2 = { to = 1, side = "below", off = 0 }, meterW2 = 283, meterRows2 = 10,
}
local standardLayout   -- the standard, checked and fitted to the screen now (below)

local function layoutSet(kind)
	local all = root().layouts
	if type(all) ~= "table" then all = {} root().layouts = all end
	if type(all[kind]) ~= "table" then all[kind] = kind == "main" and standardLayout() or {} end
	return all[kind]
end

-- the layout this character uses: the Main view's, else my role's (no role: damage)
local function ownLayout()
	if P.IsMainView() then return "main" end
	local role = HB.MyRole()
	return LAYOUT_OK[role] and role ~= "main" and role or "dps"
end
function P.LayoutKind() return preview or ownLayout() end
P.OwnLayout = ownLayout
function P.PreviewLayout() return preview end

-- Every corner keeps its distance to the nearest anchor of the screen it was saved on:
-- left, centre or right (p[3]: 0, 1, 2) and bottom, middle or top (p[4]), the anchor the
-- corner lies nearest to (by quarters of the screen), chosen the first time it is moved to another size and kept
-- after, so a move is a translation (exact both ways). Frame sizes stay in UIParent
-- units, so a bar placed beside the centred bars stays beside them on any window size.
-- Point-anchored positions and meter dock offsets already move with their anchors.
local CORNERS = {}   -- every layout key checked as a corner
for k, fn in pairs(LAYOUT) do if fn == corner then CORNERS[#CORNERS + 1] = k end end
local function nearest(v, extent)
	if v < extent / 4 then return 0 elseif v > extent * 3 / 4 then return 2 end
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
				p[3], p[4] = fw and nearest(p[1], fw) or 0, fh and nearest(p[2], fh) or 0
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
local function cleanLayout(src, own)
	local out = {}
	if type(src) ~= "table" then return out end
	for k, fn in pairs(LAYOUT) do
		if src[k] ~= nil then out[k] = (own and fn == corner) and corner(src[k], 1e300) or fn(src[k]) end
	end
	return out
end

function standardLayout()
	local set = cleanLayout(STANDARD)
	local w, h = HB.ScreenSize()
	if w then moveCorners(set, STANDARD_SCREEN[1], STANDARD_SCREEN[2], w, h) end
	set.screen = w and { w, h } or { STANDARD_SCREEN[1], STANDARD_SCREEN[2] }
	return set
end

-- Puts these keys of the layout in use back where it starts: the standard's value in
-- the Main layout, none (the frame's default) in the others.
function P.ResetLayout(keys)
	local std = P.LayoutKind() == "main" and standardLayout() or {}
	for _, k in ipairs(keys) do HB.layout[k] = std[k] end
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
function screenChanged()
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
	return cleanLayout(set, true)
end

-- replaces a layout with content in this screen's units (nil: empty, every frame at its start)
function P.PutLayout(kind, content)
	if not LAYOUT_OK[kind] then return end
	local set = layoutSet(kind)
	for k in pairs(set) do set[k] = nil end
	for k, v in pairs(cleanLayout(content, true)) do set[k] = v end
	fit(set)
	if set == HB.layout then redraw() end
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
			local v = HB.SoundValue(src.sounds[k])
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

-- Runs fn while profiles are written: no automatic switch comes in between (one that
-- waits is looked at by the caller afterwards). Errors are raised again after.
function P.Hold(fn, ...)
	holding = holding + 1
	local ok, a, b = pcall(fn, ...)
	holding = holding - 1
	if not ok then error(a, 0) end
	return a, b
end

-- puts content in place of a profile's settings (account things stay)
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

-- The profile the received buff watch's list went to follows a renamed profile (new) and
-- is forgotten with a deleted one (new nil), or when a profile takes its name.
local function rekeyWatch(old, new)
	local w = root().watchBackup
	if type(w) ~= "table" then return end
	if new and w.profile == new then w.profile = nil end
	if w.profile == old then w.profile = new end
end

-- The received-profiles undo record follows a renamed profile (new) and forgets a
-- deleted one (new nil). A stale record under the new name is dropped either way.
local function rekeyBackup(old, new)
	if old == new then return end
	rekeyWatch(old, new)
	local b = root().profileBackup
	if type(b) ~= "table" then return end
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

-- back to the defaults: settings, sounds and positions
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
local LAYOUT_PREFIX = "HBL2:"
function P.EncodeLayout(content)
	local out = {}
	flatten(cleanLayout(content, true), "", out)
	table.sort(out)
	return LAYOUT_PREFIX .. table.concat(out, ";")
end
function P.DecodeLayout(text)
	local t, err = unflatten(text, LAYOUT_PREFIX)
	if not t then return nil, err end
	return cleanLayout(t)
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

-- One profile setting of a profile not in use, by the profile's name (Default too); nil
-- when there is no such profile. SetSetting writes only a value the setting's own check
-- keeps as it is, never an account or layout key; true when written. The profile in use
-- goes through HB.SetOption.
function P.Setting(name, key)
	if exists(name) then return tableOf(name)[key] end
end
function P.SetSetting(name, key, value)
	if name == active or not exists(name) or ACCOUNT[key] or LAYOUT[key] then return false end
	local default = HB.DEFAULTS[key]
	if default == nil or type(value) ~= type(default) or HB.CheckOption(key, value) ~= value then return false end
	tableOf(name)[key] = value
	return true
end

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
		rekeyWatch(name, nil)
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
HB.Test.CleanLayout = cleanLayout
