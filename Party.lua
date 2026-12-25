-- HaploBox party frame: one row per team member with health, power and follow status,
-- plus an info strip (level, XP, free bag slots, team buffs, gold) and a team total footer.
-- Rows are secure unit buttons: left-click targets the member, and [@mouseover]
-- macros work on them. Secure attributes and visibility only change out of combat.
-- Health values may be secret on this client: they go straight into StatusBars and
-- FontStrings, never into Lua arithmetic or comparisons.
local HB = HaploBox

local M = HB.NewModule("teamframe", {
	title = "Team frame",
	help = "One row per team member: health, power, follow status, level, bags and gold; a group member outside the team gets a row with what the game shows of it.",
	defaults = {
		teamFrame           = "auto", -- team frame on this toon: "auto" (only if it is the leader), "show" or "hide"
		partyFrameSolo      = false,  -- also show it when not in a group
		partyScale          = 1,
		teamClassColors     = true,   -- team frame: names and health bars in class colours
		teamShowXP          = true,   -- team frame: level and XP bar
		teamShowGold        = true,   -- team frame: gold per toon and the team total
		teamShowBags        = true,   -- team frame: free bag slots per toon and the team total
		teamShowAmmo        = true,   -- team frame: ammo left, for toons with a bow, gun or crossbow
		teamShowShards      = true,   -- team frame: a warlock's soul shards
		teamShowBuffs       = true,   -- team frame: buffs from the group (a minute or longer) with timers
		teamShowFollow      = true,   -- team frame: the follow box beside each row (leader, who it follows)
		teamShowFocus       = true,   -- team frame: each toon's focus above its health bar
		teamShowHealthText  = true,   -- team frame: health percent in the health bar (main rows)
		teamShowPower       = true,   -- team frame: power bar
		teamShowPartyLead   = true,   -- team frame: the game's party leader crown
		teamShowRez         = true,   -- team frame: the game's resurrection icon on the health bar
		teamHealPrediction  = true,   -- team frame: incoming heals on the health bars (the client's)
		teamCastBars        = true,   -- team frame: slim cast and channel bar on the health bars
		teamHeader          = true,   -- party rows from the game's secure group header
		teamFrameView            = "role", -- team frame on this account: "main", "mini" (Mini Heal: big health tiles), "simple" (small name and health rows) or "role" (main in the Main view; in the Follower view Mini Heal on the healer, simple on a dps follower)
		teamMiniRow         = false,  -- Mini Heal: members side by side instead of a column
		teamMiniDeficit     = true,   -- Mini Heal: missing health ("-1200") instead of percent
		teamMiniAggro       = true,   -- Mini Heal: red edge on a member with aggro
		teamMiniPets        = true,   -- Mini Heal: pets as their own tiles after the members
		teamMiniNames       = false,  -- Mini Heal: names on the tiles (off: health only)
		teamHideBlizzard    = true,   -- hide Blizzard's party and raid frames while the team frame shows them
		teamRaid            = true,   -- in a raid: the whole raid, five to a column by group (off: the team's rows)
		teamRaidSample      = false,  -- unlock mode outside a raid: ten sample raid tiles to place and size
		teamShowHots        = true,   -- team frame: heal-over-time icons on the health bars
		teamHotNames        = "",     -- HoT names, comma separated; empty = the built-in list
		teamBuffOverview    = true,   -- separate window: the buff watch
		teamWatchList       = "",     -- the buff watch also watches these: names or spell IDs, "<N" below level N
		teamAuraShowOn      = "all",  -- where the buffs and debuffs windows show
		teamDebuffOverview  = false,  -- separate window: every member's debuffs
	},
	options = {
		buffwatch = {
			{ "teamBuffOverview", "toggle", "Window: the buff watch (buffs each member should have, missing in red)" },
			{ "teamWatchList", "text", "The buff watch also watches",
				help = "Buff names as the game shows them, or spell IDs, comma separated; add <N for members below level N. Well Fed, and Well-Rested below 60, are watched without this; an entry of the same name replaces one." },
			{ "teamWatchSend", "action", "Send to the team", run = function() HB.SendWatchToTeam() end,
				help = "The leader sends the list above and each member's switches to the team members in the group; each asks before it takes them." },
			{ "teamWatchUndo", "action", "Undo the buff watch received", run = function() HB.UndoReceivedWatch() end,
				help = "Puts back the list and switches the last accepted buff watch replaced; what you changed since stays." },
			{ "teamWatchSwitches", "custom", "Buffs watched per member", build = function(...) return HB.WatchSwitches(...) end },
		},
		frame = {
			{ "teamFrame", "cycle", "Show the team frame", choices = { "auto", "show", "hide" },
				text = { auto = "Automatic", show = "Always", hide = "Never" },
				help = "Automatic: shown on the team leader, and while the view is by role also on the healer (Mini Heal) and on a dps follower (Simple). Also /hb frame auto|show|hide." },
			{ "teamFrameView", "cycle", "View", choices = { "role", "main", "mini", "simple" }, text = { role = "by role", main = "main", mini = "Mini Heal", simple = "Simple" },
				help = "Mini Heal: one big health tile per member, the healer frame. Simple: small name and health rows (target, buff, right click for trade or whisper). By role: the main view in this character's Main view; in the Follower view Mini Heal when this character's team role is healer, Simple on a dps follower, else main; with Show on 'auto' the frame then shows on the healer and the dps followers too. Click to target, [@mouseover] heals work. Also a key binding and /hb frame main|mini|simple|role." },
			{ "teamHideBlizzard", "toggle", "Hide Blizzard's party and raid frames while the team frame shows them",
				help = "The raid manager (markers, ready check, leader tools) always stays." },
			{ "teamRaid", "toggle", "Raid frames",
				help = "In a raid the team frame shows the whole raid, five to a column in group order, as Mini Heal tiles. Off: only the team's rows, as in a party." },
			{ "teamRaidSample", "toggle", "Unlock mode: show a sample raid",
				help = "Needs Raid frames. While unlock mode is open and you are in no raid, the team frame shows ten sample raid tiles, so the raid frames can be placed and sized without a raid. It shrinks and moves in from the screen's edge as a full raid of forty would." },
			{ "partyScale", "scale", "Scale", range = { 0.5, 2 },
				help = "Kept with the frame's place in this view's layout: the Main view and each role's Follower view can each have their own." },
			{ "partyFrameSolo", "toggle", "Also show it when not in a group" },
			{ "teamClassColors", "toggle", "Class colours" },
			{ heading = "Main view", "teamShowXP", "toggle", "Level and XP bar" },
			{ "teamShowGold", "toggle", "Gold per character and team total" },
			{ "teamShowBags", "toggle", "Free bag slots per character and team total" },
			{ "teamShowAmmo", "toggle", "Ammo left (characters with a bow, gun or crossbow)",
				help = "Shown after the bag slots. Amber at the low mark, red when out." },
			{ "teamShowShards", "toggle", "Soul shards (warlocks)",
				help = "Shown after the ammo: the shards in the warlock's bags, as it reports them. Red at none." },
			{ "teamShowBuffs", "toggle", "Group buffs with timers" },
			{ "teamShowFollow", "toggle", "Follow box: the leader, and whom each one follows",
				help = "Mini Heal and Simple have no box: a small mark beside the health text warns of a member who is paused or not following. No mark is no warning, not a confirmed follow." },
			{ "teamShowFocus", "toggle", "Focus target above the health bar" },
			{ "teamShowHealthText", "toggle", "Health percent in the health bar" },
			{ "teamShowPower", "toggle", "Power bar" },
			{ "teamShowPartyLead", "toggle", "The game's party leader crown" },
			{ "teamShowRez", "toggle", "Resurrection icon on a member someone is resurrecting",
				help = "Large, on the middle of the health bar, in every view; the health text stays. It shows what the game reports for a group member: not who casts it, and not a soulstone or a spirit healer." },
			{ heading = "Health bars", "teamHealPrediction", "toggle", "Incoming heals on the health bars",
				help = "The game's own numbers: heals on their way from anyone, also in combat." },
			{ "teamCastBars", "toggle", "Cast and channel bar on the health bars" },
			{ "teamShowHots", "toggle", "Heal-over-time icons on the health bars" },
			{ "teamHotNames", "text", "Heal-over-time spells",
				help = "Spell names, comma separated. Empty: Renew, Rejuvenation, Regrowth, Lifebloom, Wild Growth, Riptide." },
			{ heading = "Team windows", "teamDebuffOverview", "toggle", "Window: every member's debuffs" },
			{ "teamAuraShowOn", "cycle", "Buffs and debuffs windows show on", choices = { "main", "leader", "all" },
				text = { main = "the Main view", leader = "the leader only", all = "every character" },
				help = "The Main view: characters you switched to the Main view. The leader only: the character that leads now, in either view." },
			{ heading = "Mini Heal", "teamMiniRow", "toggle", "Members in a row" },
			{ "teamMiniDeficit", "toggle", "Missing health instead of percent" },
			{ "teamMiniAggro", "toggle", "Red edge on a member with aggro" },
			{ "teamMiniPets", "toggle", "Pets as their own tiles" },
			{ "teamMiniNames", "toggle", "Names on the tiles" },
			{ heading = "Layout", "reset", "action", "Reset position and size", run = function() HB.ResetPartyPosition() end },
		},
		advanced = {
			{ "teamHeader", "toggle", "Secure team rows in a party (turn off if the team frame misbehaves)",
				help = "On: the game keeps each row on its character, also in combat. Off: the older rows, which dim and show ? when the group changes in combat." },
		},
	},
})

local BOX_W, GAP = 56, 3  -- row width and height are in the layout (teamW, teamRowH)
local MEDIA = "Interface\\AddOns\\HaploBox\\Media\\"

local C = HB.Style.COLORS  -- colours from the style kit (Style.lua)
local BAG_ICON = "Interface\\Buttons\\Button-Backpack-Up"
local GEAR_ICON = "Interface\\Icons\\INV_Misc_Gear_01"
local SKULL_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local FOOT_H = 22
local XP_H = 9                 -- XP bar height (with the percentage inside)
local BUFF_SIZE, BUFF_STEP = 20, 22
local BUFF_MIN_DURATION = 60   -- only buffs of a minute or longer: skips procs, stances, aspects and auras
local BUFF_WARN = 120          -- red border and timer from 2 minutes left

local secret = HB.secret
local container, rows = nil, {}
-- the raid layout (see createRaid): its header, its 40 rows, and whether it shows now
local MAX_RAID = 40
local raidHeader      -- the raid header frame; false: no template on this client
local raidKids = {}
local raidActive = false
local fitRaid   -- (below, with the frame's position)

-- Extra row displays (Indicators.lua and later files) plug in here instead of
-- growing this file. Each list holds functions called with the row:
--   create: once, after the row is built      size: after every resize (out of combat)
--   refresh: full update                       clear: the row is stale or its unit changed
--   enable: once, called with the team frame module when it starts (no row): timers and callbacks of the add-ons
-- HB.AddRowEvent(event, fn) calls fn(row, ...) for unit events of a shown row.
-- Hooks only add textures and status bars; they never touch the secure row itself.
HB.RowHooks = { create = {}, size = {}, refresh = {}, clear = {}, enable = {} }
local function runHooks(list, r, ...)
	for _, fn in ipairs(HB.RowHooks[list]) do
		local ok, err = pcall(fn, r, ...)
		if not ok then HB.ReportError("row hook " .. list, err) end
	end
end
local unitRow = {}          -- unit token -> row
local pendingLayout = false
local displayPrefix         -- shared first word of all team names, hidden in the rows

-- ---------------------------------------------------------------- team
-- Team names in display order: HaploBoxTeam.order, else leader, tank, healer, dps.
function HB.TeamOrder()
	local team, out, seen = HaploBoxTeam or {}, {}, {}
	local function add(n)
		local k = HB.Norm(n)
		if k and not seen[k] then seen[k] = true out[#out + 1] = n end
	end
	if type(team.order) == "table" and #team.order > 0 then
		for _, n in ipairs(team.order) do add(n) end
	else
		add(HB.Leader())
		local rank = {}
		for i, role in ipairs(HB.ROLES) do rank[role] = i end
		local names = {}
		for n in pairs(team.roles or {}) do names[#names + 1] = n end
		table.sort(names, function(a, b)
			local ra, rb = rank[team.roles[a]] or #HB.ROLES + 1, rank[team.roles[b]] or #HB.ROLES + 1
			if ra ~= rb then return ra < rb end
			return a < b
		end)
		for _, n in ipairs(names) do add(n) end
	end
	-- anyone with a role but missing from the order goes at the end
	add(HB.Leader())
	local extra = {}
	for n in pairs(team.roles or {}) do extra[#extra + 1] = n end
	table.sort(extra)
	for _, n in ipairs(extra) do add(n) end
	-- group members who are not in the team list (a swapped-in toon) come last, with rows
	-- that show what the game gives and no team data
	if IsInGroup() and not IsInRaid() then
		add(HB.UnitIdent("player"))
		for _, u in ipairs(HB.PartyUnits()) do add(HB.UnitIdent(u)) end
	end
	return out
end

local function unitForName(name)
	local key = HB.Norm(name)
	if not key then return nil end
	if HB.Norm(HB.UnitIdent("player")) == key then return "player" end
	return HB.GroupUnit(name)   -- party1-4, or raid1-N in a raid
end

local function sharedPrefix(names)
	local first
	for _, n in ipairs(names) do
		local w = n:match("^(%S+)%s+%S")
		if not w then return nil end
		if first and first ~= w then return nil end
		first = w
	end
	return #names > 1 and first or nil
end

function HB.TeamDisplayName(name)
	if type(name) ~= "string" then return "" end   -- a unit whose name the game does not give
	if displayPrefix then
		local rest = name:match("^" .. displayPrefix:gsub("(%W)", "%%%1") .. "%s+(.+)$")
		if rest then return rest end
	end
	return (HB.ShortName(name))
end

-- ---------------------------------------------------------------- sizes
local MIN_W, MAX_W, MIN_H, MAX_H = 150, 500, 28, 70
local MINI_MIN_W = 90
local TILE_MAX_W, TILE_MAX_H = 900, 200   -- Mini Heal and simple tiles may grow much bigger than main rows
local TILE_TEXT_H = 46   -- tile height the tile text was drawn for; taller tiles scale it up
local SIMPLE_MIN_H = 18
-- Main, Mini Heal or Simple view. "applied" is the layout the rows have now; HB.db.teamFrameView
-- is the one asked for. They differ only while a change waits for the end of combat,
-- so updates in combat keep drawing the layout the rows really have.
local appliedView = "main"
-- mini(): a tile view (Mini Heal or Simple share the tile layout); simple(): the small
-- rows for the dps followers (names always, no pets); healer(): Mini Heal itself
local function mini() return appliedView ~= "main" end
local function simple() return appliedView == "simple" end
local function healer() return appliedView == "mini" end
function HB.AppliedView() return appliedView end
-- The view the role asks for, whatever the window: Mini Heal on the team's healer
-- (also when leading), Simple on a dps follower, main for everyone else. It also
-- decides whether "auto" shows the frame on this toon.
local function roleView()
	local me = HB.UnitIdent("player")
	local role = me and HB.RoleOf(me)
	if role == "healer" then return "mini" end
	if role == "dps" and not HB.IAmLeader() then return "simple" end
	return "main"
end
-- The view the settings ask for now: "role" is the main view in this character's Main
-- view (see /hb view) and roleView() in the Follower view.
local PREVIEW_VIEW = { main = "main", tank = "main", healer = "mini", dps = "simple" }
function HB.WantedView()
	local v = HB.db.teamFrameView
	if v == "role" then
		-- unlock mode showing another view's layout: that view
		local shown = HB.Profiles and HB.Profiles.PreviewLayout()
		if shown then return PREVIEW_VIEW[shown] end
		if HB.Profiles and HB.Profiles.IsMainView() then return "main" end
		return roleView()
	end
	if v == "mini" or v == "simple" then return v end
	return "main"
end
local function horizontal() return healer() and HB.db.teamMiniRow and true or false end
local function dim(v, lo, hi, default)
	return HB.Clamp(HB.Finite(v) or default, lo, hi)
end
local function sizeKeys()
	if raidActive then return "teamRaidW", "teamRaidH" end
	if simple() then return "teamSimpleW", "teamSimpleH" end
	if mini() then return "teamMiniW", "teamMiniH" end
	return "teamW", "teamRowH"
end
local function rowW()
	if raidActive then return dim(HB.layout.teamRaidW, MINI_MIN_W, TILE_MAX_W, 90) end
	if simple() then return dim(HB.layout.teamSimpleW, MINI_MIN_W, TILE_MAX_W, 140) end
	if mini() then return dim(HB.layout.teamMiniW, MINI_MIN_W, TILE_MAX_W, 180) end
	return dim(HB.layout.teamW, MIN_W, MAX_W, 250)
end
local function rowH()
	if raidActive then return dim(HB.layout.teamRaidH, SIMPLE_MIN_H, TILE_MAX_H, 36) end
	if simple() then return dim(HB.layout.teamSimpleH, SIMPLE_MIN_H, TILE_MAX_H, 24) end
	if mini() then return dim(HB.layout.teamMiniH, MIN_H, TILE_MAX_H, 46) end
	return dim(HB.layout.teamRowH, MIN_H, MAX_H, 38)
end
-- the follow box and the gap before it
local function boxW() return (mini() or not HB.db.teamShowFollow) and 0 or BOX_W + GAP end
-- the info strip below the bars: XP bar, then a line with free bag slots and gold
local function showTotals() return not mini() and (HB.db.teamShowGold or HB.db.teamShowBags) end
-- the counts on the left of the line: bag slots, ammo, soul shards, and supplies while that part runs
local function showCounts()
	local supplies = HB.GetModule("supplies")
	return HB.db.teamShowBags or HB.db.teamShowAmmo or HB.db.teamShowShards or (HB.db.teamShowSupplies and supplies and supplies.enabled) and true or false
end
local function showLine() return showTotals() or (not mini() and showCounts()) or HB.db.teamShowBuffs end
local function lineH() return HB.db.teamShowBuffs and (BUFF_SIZE + 3) or 15 end
local function stripH()
	if mini() then return 0 end
	return (HB.db.teamShowXP and (XP_H + 3) or 0) + (showLine() and lineH() or 0)
end
local function fullH() return rowH() + stripH() end

local FormatMoney = HB.FormatMoney

-- ---------------------------------------------------------------- class colours
local function classFileFor(r) return HB.ClassOf(r.name, r.unit) end

local classColor = HB.Style.ClassColor

local function tileBar(parent, color)
	local health = HB.Kit.Bar(parent, color, C.healthBg)
	-- Follow the fill texture without reading the unit's health in Lua.
	local fill = health:GetStatusBarTexture()
	local stripe = HB.Kit.Solid(health, "ARTWORK", color)
	stripe:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	stripe:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	stripe:SetWidth(2)
	health.stripe = stripe
	return health
end

local function paintTile(health, cr, cg, cb)
	health:SetStatusBarColor(cr * 0.65, cg * 0.65, cb * 0.65)
	health.back:SetColorTexture(HB.Style.Color("footer"))
	health.stripe:SetColorTexture(cr, cg, cb, 1)
end

local function updateColors(r)
	if r.stale then return end
	local cr, cg, cb
	if HB.db.teamClassColors then cr, cg, cb = classColor(classFileFor(r)) end
	if not cr then cr, cg, cb = C.health[1], C.health[2], C.health[3] end
	if mini() then
		paintTile(r.health, cr, cg, cb)
		r.nameText:SetTextColor(HB.Style.Color("text"))
		return
	end
	r.health:SetStatusBarColor(cr, cg, cb)
	r.health.back:SetColorTexture(cr * 0.28, cg * 0.28, cb * 0.28, 0.9)
	if HB.db.teamClassColors then
		r.nameText:SetTextColor(math.min(1, cr * 1.1 + 0.08), math.min(1, cg * 1.1 + 0.08), math.min(1, cb * 1.1 + 0.08))
	else
		r.nameText:SetTextColor(HB.Style.Color("accent"))
	end
end

-- ---------------------------------------------------------------- rows
local Kit = HB.Kit
local solid, bar = Kit.Solid, Kit.Bar

-- Name and health text: their font objects, scaled up on a tile taller than the one
-- they were drawn for (h 0: main rows, the plain font objects).
local function tileText(r, h)
	local k = math.min(h / TILE_TEXT_H, 3)
	for fs, name in pairs({ [r.nameText] = "GameFontNormal", [r.pctText] = "GameFontHighlightSmall" }) do
		local base = k > 1 and HB.Style.FontObject(name) or nil
		local size = base and select(2, base:GetFont())
		if size then HB.Style.SetFont(fs, math.floor(size * k + 0.5), "OUTLINE")
		else HB.Style.UseFontObject(fs, "HaploBox" .. name) end
	end
end

-- Sizes and anchors that depend on the row size. Out of combat only (rows are secure).
local function sizeRow(r)
	local W, H, FH = rowW(), rowH(), fullH()
	local small = mini()
	r:SetSize(W + boxW(), FH)
	r.bg:SetSize(W, FH)
	r.focusMaxW = math.floor(W * 0.45)
	r.health.stripe:SetShown(small)
	r.health:ClearAllPoints()
	r.nameText:ClearAllPoints()
	if small then
		-- Mini Heal: the health bar fills the tile in the class colour; the name only on request
		r.health:SetPoint("TOPLEFT", 1, -1)
		r.health:SetSize(W - 2, H - 2)
		r.nameText:SetParent(r.health)
		if simple() then r.nameText:SetPoint("LEFT", r.health, "LEFT", 4, 0)
		else r.nameText:SetPoint("TOPLEFT", r.health, "TOPLEFT", 4, -2) end  -- HoT icons sit at the bottom
		r.nameText:SetWidth(math.floor(W * 0.65))
	else
		r.health:SetPoint("TOPLEFT", 6, -19)
		r.nameText:SetParent(r)
		r.nameText:SetPoint("TOPLEFT", 6, -4)
		r.nameText:SetWidth(math.floor(W * 0.45))
	end
	r.nameText:SetDrawLayer("OVERLAY")
	tileText(r, small and H or 0)
	r.nameText:SetShown(not small or simple() or raidActive or HB.db.teamMiniNames and true or false)
	r.power:SetShown(not small and HB.db.teamShowPower and true or false)
	r.focusText:SetShown(not small and HB.db.teamShowFocus and true or false)
	r.focusIcon:SetShown(not small and HB.db.teamShowFocus and true or false)
	r.box:SetShown(boxW() > 0)
	local barH = math.max(6, H - 25)
	if not small then r.health:SetSize(W - 12, barH) end
	-- the resurrection icon: a square on the bar's middle, as large as stays inside the row
	-- (the info strip below it not counted) and no wider than the bar
	local middle = small and H / 2 or 19 + barH / 2
	local side = math.floor(math.min(small and W - 2 or W - 12, 2 * math.min(middle, H - middle)))
	r.rez:SetSize(side, side)
	r.power:SetSize(W - 12, math.max(3, math.floor(barH / 3)))
	r.rested:SetSize(W - 12, XP_H)
	r.rested:SetShown(not small and HB.db.teamShowXP and true or false)
	local mid = lineH() / 2
	r.bagIcon:ClearAllPoints()
	r.bagIcon:SetPoint("LEFT", r, "BOTTOMLEFT", 6, mid)
	r.moneyText:ClearAllPoints()
	r.moneyText:SetPoint("RIGHT", r, "BOTTOMLEFT", W - 6, mid)
	r.buffMax = math.max(1, math.floor((W - 120) / BUFF_STEP))
	r.moneyText:SetShown(not small and HB.db.teamShowGold and true or false)
	r.bagIcon:SetShown(not small and HB.db.teamShowBags and true or false)
	r.bagText:SetShown(not small and showCounts())
	r.box:ClearAllPoints()
	r.box:SetPoint("TOPLEFT", r, "TOPLEFT", W + GAP, 0)
	r.box:SetSize(BOX_W, FH)
	r.box.label:SetShown(FH >= 32)
	r.followMark:ClearAllPoints()
	-- a Simple row keeps the first place beside the text for the pet mark
	r.followMark:SetPoint("RIGHT", r.pctText, "LEFT", simple() and -18 or -3, 0)
	runHooks("size", r)
end

-- existing: a button the group header made (decorated here); plain: a row for a team
-- member outside the group, which has nothing to click
local function createRow(i, existing, plain)
	local r = existing or CreateFrame("Button", (plain and "HaploBoxAwayRow" or "HaploBoxPartyRow") .. i, container,
		not plain and "SecureUnitButtonTemplate" or nil)  -- blizzard: secure-templates
	r.awayRow = plain or nil
	if not plain then Kit.UnitButton(r) end

	r.bg = solid(r, "BACKGROUND", C.rowBg)
	r.bg:SetPoint("TOPLEFT")

	r.nameText = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	r.nameText:SetPoint("TOPLEFT", 6, -4)
	r.nameText:SetJustifyH("LEFT")

	-- focus: crosshair + name, top right of the bar area
	r.focusText = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.focusText:SetJustifyH("RIGHT")
	r.focusText:SetWordWrap(false)
	r.focusText:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
	r.focusIcon = r:CreateTexture(nil, "OVERLAY")
	r.focusIcon:SetSize(11, 11)
	r.focusIcon:SetTexture(MEDIA .. "focus")
	r.focusIcon:SetVertexColor(C.gold[1], C.gold[2], C.gold[3])

	r.health = tileBar(r, C.health)
	r.health:SetPoint("TOPLEFT", 6, -19)
	r.focusText:SetPoint("BOTTOMRIGHT", r.health, "TOPRIGHT", 0, 3)
	r.focusIcon:SetPoint("RIGHT", r.focusText, "LEFT", -3, 0)

	-- someone is resurrecting this member: the game's icon over the middle of the bar (sizeRow sizes it)
	r.rez = r.health:CreateTexture(nil, "OVERLAY")
	r.rez:SetAtlas("RaidFrame-Icon-Rez")
	r.rez:SetPoint("CENTER", r.health, "CENTER")
	r.rez:Hide()

	-- health percent sits inside the health bar, right side
	r.pctText = r.health:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.pctText:SetPoint("RIGHT", r.health, "RIGHT", -3, 0)
	r.pctText:SetJustifyH("RIGHT")
	r.pctText:SetShadowOffset(1, -1)
	-- tile views have no follow box: a small one beside the health text, for a warning only
	r.followMark = solid(r.health, "OVERLAY", C.unknown)
	r.followMark:SetSize(12, 12)
	r.followMark:Hide()
	r.followMark.icon = r.health:CreateTexture(nil, "OVERLAY", nil, 1)
	r.followMark.icon:SetSize(10, 10)
	r.followMark.icon:SetPoint("CENTER", r.followMark)
	r.followMark.icon:Hide()

	r.power = bar(r, C.power, C.powerBg)
	r.power:SetPoint("TOPLEFT", r.health, "BOTTOMLEFT", 0, -3)

	-- info strip: XP bar (rested XP shows as a lighter bar behind it), bags left, gold right
	r.rested = bar(r, C.rested, C.xpBg)
	r.rested:SetPoint("TOPLEFT", r.power, "BOTTOMLEFT", 0, -2)
	r.xp = bar(r.rested, C.xp, { 0, 0, 0, 0 })
	r.xp:SetAllPoints(r.rested)
	r.xp:SetFrameLevel(r.rested:GetFrameLevel() + 1)
	r.xpText = r.xp:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.xpText:SetPoint("CENTER", r.rested, "CENTER", 0, 0)
	HB.Style.SetFont(r.xpText, 8, "OUTLINE")
	r.bagIcon = r:CreateTexture(nil, "OVERLAY")
	r.bagIcon:SetSize(12, 12)
	r.bagIcon:SetTexture(BAG_ICON)
	-- team buffs, centred on the bottom line; created when needed
	r.buffs = {}
	r.buffMore = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.bagText = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.bagText:SetPoint("LEFT", r.bagIcon, "RIGHT", 3, 0)
	r.moneyText = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.moneyText:SetJustifyH("RIGHT")

	local box = CreateFrame("Frame", nil, r)
	box.bg = solid(box, "BACKGROUND", C.unknown)
	box.bg:SetAllPoints()
	box.icon = box:CreateTexture(nil, "ARTWORK")
	box.icon:SetSize(16, 16)
	box.icon:SetPoint("TOP", 0, -4)
	box.label = box:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	box.label:SetPoint("BOTTOM", 0, 4)
	HB.Style.SetFont(box.label, 9, "")
	r.box = box
	-- aggro: a red edge around the health tile (Mini Heal)
	r.aggro = {}
	for side, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 2 },
		{ "TOPLEFT", "BOTTOMLEFT", 2, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 2, 0 } }) do
		local t = solid(r.health, "OVERLAY", C.aggro)
		t:SetPoint(pt[1], r.health, pt[1])
		t:SetPoint(pt[2], r.health, pt[2])
		if pt[3] > 0 then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
		t:Hide()
		r.aggro[side] = t
	end
	runHooks("create", r)
	sizeRow(r)
	return r
end

local function setBox(r, c, icon, label)
	local b = r.box
	b.bg:SetColorTexture(c[1], c[2], c[3], c[4])
	if icon then b.icon:SetTexture(MEDIA .. icon) b.icon:Show() else b.icon:Hide() end
	b.label:SetText(label)
	-- not on raid tiles: the raid takes the tile layout in every view
	local warn = (c == C.paused or c == C.broken) and mini() and not raidActive and HB.db.teamShowFollow and true or false
	local m = r.followMark
	m:SetShown(warn)
	m.icon:SetShown(warn)
	if warn then
		m:SetColorTexture(c[1], c[2], c[3])
		m.icon:SetTexture(MEDIA .. icon)
	end
end

-- Walks the follow chain from a toon: true when it ends at the leader (or at
-- someone outside the team we know nothing about), false when a toon on the way
-- has stopped following. Following the healer while the healer stopped = paused.
local function chainMoving(target)
	local seen = {}
	for _ = 1, 10 do
		local k = HB.Norm(target)
		if not k or seen[k] then return true end
		seen[k] = true
		if HB.IsLeaderName(target) then return true end
		local st = HB.followState[k]
		if st == "X" then return false end
		if st ~= "S" then return true end
		target = HB.followTarget[k]
		if not target then return true end
	end
	return true
end

local function shortLabel(name)
	local n = HB.TeamDisplayName(name or "?")
	if #n > 9 then n = n:sub(1, 9) end
	return "> " .. n:upper()
end

-- ---------------------------------------------------------------- stale rows
-- Rows are bound to unit tokens (party1, ...), and that binding can only change out of
-- combat. When the group changes in combat, a row whose token now points at someone
-- else is shown as stale (dim, "?", no bars) until the layout runs after combat.
-- Every update below leaves a stale row alone, so the warning stays up.
local function showStale(r)
	r.rez:Hide()
	r.nameText:SetText(HB.Style.DimText("?"))
	r.health:SetMinMaxValues(0, 1) r.health:SetValue(0)
	r.pctText:SetText("")
	r.power:SetMinMaxValues(0, 1) r.power:SetValue(0)
	r.rested:SetAlpha(0)
	r.xpText:SetText("")
	for _, b in ipairs(r.buffs) do b:Hide() end
	r.buffMore:Hide()
	r.focusText:SetText("")
	r.focusIcon:SetAlpha(0)
	r.bagText:SetText("")
	r.bagIcon:SetAlpha(0)
	r.moneyText:SetText("")
	setBox(r, C.unknown, nil, "?")
	r:SetAlpha(0.35)
	runHooks("clear", r)
end

local bindKid  -- header rows: label from the unit the game bound (below)
local function markStaleRows()
	for _, r in ipairs(rows) do
		if r.headerChild then
			-- the game rebinds header rows itself; only the label is redrawn here
			if r:IsShown() then bindKid(r, r:GetAttribute("unit")) end
		elseif r:IsShown() and r.unit and not r.stale and HB.Norm(HB.UnitIdent(r.unit)) ~= HB.Norm(r.name) then
			r.stale = true
			showStale(r)
		end
	end
end

-- ---------------------------------------------------------------- updates
local function updateHealth(r)
	if r.stale then return end
	-- switched off: the text stays empty, so the pet mark left of it sits at the bar's end
	local text = (mini() or HB.db.teamShowHealthText) and r.pctText or nil
	if not text then r.pctText:SetText("") end
	Kit.PaintHealth(r.health, text, r.unit, mini() and HB.db.teamMiniDeficit)
	if r.rez then   -- a member's row; a pet's tile has none
		-- blizzard: incoming-resurrection
		r.rez:SetShown(HB.db.teamShowRez and r.unit ~= nil and HB.Call(UnitHasIncomingResurrection, r.unit) == true)
	end
end

local function updatePower(r)
	if r.stale then return end
	Kit.PaintPower(r.power, r.unit, 0.8)
end

local function updateStatus(r)
	if r.stale then return end
	if not HB.IsTeamName(r.name) then setBox(r, C.unknown, nil, "") return end   -- follows no one we know of
	if HB.IsLeaderName(r.name) then setBox(r, C.lead, "crown", "LEADER") return end
	if not r.unit then setBox(r, C.unknown, nil, "AWAY") return end
	local k = HB.Norm(r.name)
	local st, target = HB.followState[k], HB.followTarget[k]
	if st == "X" then setBox(r, C.broken, "link-broken", "BROKEN") return end
	if st ~= "S" then setBox(r, C.unknown, nil, "?") return end
	if not target then setBox(r, C.ok, "link", "FOLLOW") return end   -- target not known
	local icon, label
	if HB.IsLeaderName(target) then icon, label = "crown", "> LEAD"
	elseif HB.TeamHealer and HB.Norm(HB.TeamHealer() or "") == HB.Norm(target) then icon, label = "cross", "> HEAL"
	else icon, label = "link", shortLabel(target) end
	if chainMoving(target) then
		setBox(r, HB.IsLeaderName(target) and C.ok or C.chain, icon, label)
	else
		setBox(r, C.paused, "pause", label)
	end
end

-- Aggro: threat 2 (has aggro, others close) or 3 (tanking). Unknown or secret: no edge.
local function updateAggro(r)
	if not r.aggro then return end
	local show = false
	if mini() and HB.db.teamMiniAggro and r.unit and not r.stale then
		local ok, s = pcall(UnitThreatSituation, r.unit)
		show = ok and type(s) == "number" and not secret(s) and s >= 2
	end
	for _, t in ipairs(r.aggro) do t:SetShown(show) end
end

-- The game's pet token for any spelling of it: playerpet -> pet, party1pet -> partypet1,
-- raid7pet -> raidpet7 (the pet header binds the first form, events may use either).
local function petToken(u)
	if type(u) ~= "string" then return nil end
	if u == "playerpet" then return "pet" end
	local kind, n = u:match("^(%a+)(%d+)pet$")
	if kind == "party" or kind == "raid" then return kind .. "pet" .. n end
	return u
end

-- unit: whose range counts (a pet tile fades with its owner); the row's own by default
local function updateRange(r, unit)
	if r.stale then return end
	Kit.PaintRange(r, unit or r.unit)
end

local function updateFocus(r)
	if r.stale then return end
	if not HB.IsTeamName(r.name) then   -- the focus comes from each toon's own reports
		r.focusText:SetText("")
		r.focusIcon:SetAlpha(0)
		return
	end
	local f = HB.focus and HB.focus[HB.Norm(r.name)]
	-- size the text to its content so the crosshair sits right before the name
	r.focusText:SetWidth(0)
	r.focusText:SetText(f and HB.TeamDisplayName(f) or HB.Style.DimText("-"))
	local w = r.focusText.GetUnboundedStringWidth and r.focusText:GetUnboundedStringWidth() or r.focusText:GetStringWidth()
	if type(w) ~= "number" or secret(w) then w = r.focusMaxW or 100 end
	r.focusText:SetWidth(math.min(math.ceil(w) + 2, r.focusMaxW or 100))
	r.focusIcon:SetAlpha(f and 1 or 0.35)
end

-- Level, XP, bags and gold come from the toon itself (HB.stats). A toon without
-- HaploBox, or one that has not reported yet, shows a dash.
-- the colour of a count that runs out: red at none, amber at the low mark or under it
local function countColor(n, low)
	if n == 0 then return "|cffff5544" elseif n <= low then return "|cffffaa33" end
	return "|cffdddddd"
end
local function bagColor(free) return countColor(free, 5) end

local AMMO_ICON = "|TInterface\\Icons\\INV_Ammo_Arrow_02:11:11:0:0:64:64:5:59:5:59|t"
local SHARD_ICON = "|TInterface\\Icons\\INV_Misc_Gem_Amethyst_02:11:11:0:0:64:64:5:59:5:59|t"
local function ammoColor(n) return countColor(n, tonumber(HB.db.ammoLow) or 200) end

local updateBuffs
local function updateStats(r)
	if r.stale then return end
	if not HB.IsTeamName(r.name) then
		-- someone outside the team: its level from the game, none of the team's own reports
		-- (an old report under that name included), and its buffs get the whole line
		local lvl = HB.db.teamShowXP and r.unit and HB.Call(UnitLevel, r.unit)
		if type(lvl) ~= "number" or secret(lvl) or lvl <= 0 then lvl = nil end
		r.nameText:SetText((lvl and ("|cffffdc78" .. lvl .. "|r ") or "") .. HB.TeamDisplayName(r.name))
		r.rested:SetAlpha(0)
		r.xpText:SetText("")
		r.bagText:SetText("")
		r.bagIcon:SetAlpha(0)
		r.moneyText:SetText("")
		r.countsShown = false
		if r.lineLeft ~= 6 or r.lineRight ~= 6 then
			r.lineLeft, r.lineRight = 6, 6
			updateBuffs(r)
		end
		return
	end
	local s = HB.stats and HB.stats[HB.Norm(r.name)]
	local lvl = HB.db.teamShowXP and s and s.lvl
	r.nameText:SetText((lvl and ("|cffffdc78" .. lvl .. "|r ") or "") .. HB.TeamDisplayName(r.name))
	if s and s.xpMax and s.xpMax > 0 and s.xp then
		r.rested:SetMinMaxValues(0, s.xpMax)
		r.rested:SetValue(math.min(s.xpMax, s.xp + (s.rest or 0)))
		r.xp:SetMinMaxValues(0, s.xpMax)
		r.xp:SetValue(s.xp)
		r.xpText:SetText(math.floor(s.xp / s.xpMax * 100) .. "%")
		r.rested:SetAlpha(1)
	else
		r.rested:SetAlpha(0)  -- max level or unknown: keep the space, hide the bar
		r.xpText:SetText("")
	end
	-- ammo after the bag count, only for a toon that reports some (a bow, gun or crossbow)
	local ammo = HB.db.teamShowAmmo and s and s.ammo
	local ammoText = ammo and (AMMO_ICON .. ammoColor(ammo) .. ammo .. "|r") or ""
	-- a warlock's soul shards after that
	local shards = HB.db.teamShowShards and s and s.shards
	if shards then
		ammoText = ammoText .. (ammoText ~= "" and "  " or "") .. SHARD_ICON .. countColor(shards, 0) .. shards .. "|r"
	end
	r.moneyText:SetText(s and s.copper and FormatMoney(s.copper, true) or HB.Style.DimText("-"))
	local function line(extra)
		local tail = ammoText .. ((extra ~= "" and ammoText ~= "") and "  " or "") .. extra
		local some = tail ~= ""
		if not HB.db.teamShowBags then
			r.bagText:SetText(tail)  -- the text is shown for these counts alone; the bag icon is hidden
		elseif s and s.free then
			r.bagText:SetText(bagColor(s.free) .. s.free .. "|r" .. (some and "  " or "") .. tail)
			r.bagIcon:SetAlpha(1)
		else
			r.bagText:SetText(HB.Style.DimText("-") .. (some and "  " or "") .. tail)
			r.bagIcon:SetAlpha(0.35)
		end
	end
	-- conjured water, food and healthstones after that (Supplies.lua), when that part
	-- runs: all of them when they fit before the gold, else only the low ones, else none
	local leftX = 6 + 13 + 3
	local moneyW = r.moneyText:IsShown() and (r.moneyText:GetStringWidth() or 0) + 8 or 0
	local room = rowW() - 6 - moneyW - leftX
	line("")
	if HB.SupplyText then
		for _, short in ipairs({ false, true }) do
			local extra = HB.SupplyText(r.name, s, short, r.unit)
			if extra ~= "" then
				line(extra)
				if (r.bagText:GetStringWidth() or 0) <= room then break end
				line("")
			end
		end
	end
	local textW = r.bagText:IsShown() and (r.bagText:GetStringWidth() or 0) or 0
	local lineLeft, lineRight = leftX + textW, moneyW + 6
	local counts = (ammo or shards) and true or false
	if counts ~= (r.countsShown or false) or lineLeft ~= r.lineLeft or lineRight ~= r.lineRight then
		r.countsShown = counts
		r.lineLeft, r.lineRight = lineLeft, lineRight
		updateBuffs(r)  -- the counts on the left and the gold on the right take room from the buffs
	end
end

-- ---------------------------------------------------------------- buffs
-- Buffs are read straight from the unit (no messages needed). Only buffs cast by a
-- group member and lasting a minute or more are shown. On clients with secret
-- values the aura data can be hidden in combat: then the last good list stays.
local function buffButton(r, i)
	local b = r.buffs[i]
	if b then return b end
	b = CreateFrame("Frame", nil, r)
	b:SetSize(BUFF_SIZE, BUFF_SIZE)
	b:EnableMouse(false)  -- clicks go through to the row (target the toon)
	b.border = solid(b, "BACKGROUND", C.border)
	b.border:SetPoint("TOPLEFT", -1, 1)
	b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.time = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.time:SetPoint("BOTTOM", 0, 1)
	HB.Style.SetFont(b.time, 9, "OUTLINE")
	r.buffs[i] = b
	return b
end

local fromGroup = HB.FromGroup

-- the long buffs from the group on u, soonest gone first; nil when the client does not say
local function readBuffs(u)
	local all = HB.ReadAuras(u, "HELPFUL")
	if not all then return nil end
	local list = {}
	for _, a in ipairs(all) do
		if type(a.duration) == "number" and a.duration >= BUFF_MIN_DURATION and fromGroup(a.source) then
			list[#list + 1] = { icon = a.icon, expires = a.expires }
		end
	end
	return list
end

local function timeLeft(expires) return expires - GetTime() end

local function fmtTime(left)
	if left >= 3600 then return math.floor(left / 3600) .. "h" end
	if left >= 60 then return math.floor(left / 60) .. "m" end
	return math.max(0, math.floor(left)) .. "s"
end

local function updateBuffTimers(r)
	for _, b in ipairs(r.buffs) do
		if b:IsShown() then
			local left = b.expires and timeLeft(b.expires)
			local warn = left and left <= BUFF_WARN
			b.time:SetText(left and fmtTime(left) or "")
			b.time:SetTextColor(1, warn and 0.35 or 1, warn and 0.3 or 1)
			if warn then b.border:SetColorTexture(1, 0.35, 0.3, 1) else b.border:SetColorTexture(HB.Style.Color("border")) end
		end
	end
end

function updateBuffs(r)
	if r.stale then return end
	local show = HB.db.teamShowBuffs and not mini() and r.unit and UnitExists(r.unit)
	local list = {}
	if show then
		local res = readBuffs(r.unit)
		-- hidden right now: keep the last good list, laid out again in the room there is now,
		-- but only while the same character is behind the same unit (a list never moves
		-- to someone else)
		local who = HB.UnitIdent(r.unit)
		who = type(who) == "string" and not secret(who) and HB.Norm(who) or nil
		if res then
			r.lastBuffs = { unit = r.unit, who = who, list = res }
			list = res
		else
			local c = r.lastBuffs
			list = (c and who and c.who == who and c.unit == r.unit) and c.list or {}
		end
	end
	-- the buffs sit centred between the counts on the left and the gold on the right
	local max = r.buffMax or 5
	if r.lineLeft then
		local half = math.min(rowW() / 2 - r.lineLeft, rowW() / 2 - (r.lineRight or 0)) - 4
		max = math.min(max, math.max(0, math.floor((2 * half + 2) / BUFF_STEP)))
	end
	local n = #list
	local shown = n > max and math.max(0, max - 1) or n
	local width = shown * BUFF_STEP - 2 + (n > shown and 20 or 0)
	local x = rowW() / 2 - width / 2
	local y = lineH() / 2
	for i = 1, math.max(shown, #r.buffs) do
		local b = i <= shown and buffButton(r, i) or r.buffs[i]
		if i <= shown then
			b.tex:SetTexture(list[i].icon)
			b.expires = list[i].expires
			b:ClearAllPoints()
			b:SetPoint("LEFT", r, "BOTTOMLEFT", x + (i - 1) * BUFF_STEP, y)
			b:Show()
		elseif b then
			b:Hide()
		end
	end
	if n > shown and max > 0 then  -- no room at all: no "+n" either
		r.buffMore:ClearAllPoints()
		r.buffMore:SetPoint("LEFT", r, "BOTTOMLEFT", x + shown * BUFF_STEP, y)
		r.buffMore:SetText("+" .. (n - shown))
		r.buffMore:Show()
	else
		r.buffMore:Hide()
	end
	updateBuffTimers(r)
end

local function updateFooter()
	local ft = container and container.footer
	if not ft or not ft:IsShown() then return end
	local copper, free, slots, known, total = 0, 0, 0, 0, 0
	local seen = {}   -- a member who joins in combat has its secure row and its AWAY row until combat ends
	for _, r in ipairs(rows) do
		local key = r:IsShown() and HB.IsTeamName(r.name) and HB.Norm(r.name)
		if key and not seen[key] then
			seen[key] = true
			total = total + 1
			local s = HB.stats and HB.stats[HB.Norm(r.name)]
			if s and (s.copper or s.free) then
				known = known + 1
				copper = copper + (s.copper or 0)
				free, slots = free + (s.free or 0), slots + (s.slots or 0)
			end
		end
	end
	ft.bagIcon:SetShown(HB.db.teamShowBags and true or false)
	ft.bagText:SetShown(HB.db.teamShowBags and true or false)
	ft.bagText:SetText(bagColor(free) .. free .. "|r" .. HB.Style.DimText(" / " .. slots .. " free"))
	ft.moneyText:SetShown(HB.db.teamShowGold and true or false)
	ft.moneyText:SetText(FormatMoney(copper, false))
	ft.known:SetText(known < total and HB.Style.DimText(known .. " of " .. total) or "")
end

local function updateRow(r)
	updateColors(r) updateHealth(r) updatePower(r) updateStatus(r) updateFocus(r) updateStats(r) updateBuffs(r) updateRange(r)
	updateAggro(r)
	if r.stale then return end
	runHooks("refresh", r)
end

-- Shown rows in team order, for displays outside this file (aura overviews).
function HB.ShownRows()
	local out = {}
	if not (container and container:IsShown()) then return out end
	for _, r in ipairs(rows) do if r:IsShown() then out[#out + 1] = r end end
	return out
end

local function refreshPartyFrame()
	for _, r in ipairs(rows) do if r:IsShown() then updateRow(r) end end
	updateFooter()
end

local function onStats(key)
	for _, r in ipairs(rows) do
		if r:IsShown() and HB.Norm(r.name) == key then updateStats(r) end
	end
	updateFooter()
end

function HB.OnFocusChanged()
	for _, r in ipairs(rows) do if r:IsShown() then updateFocus(r) end end
end

function HB.OnFollowStateChanged()
	for _, r in ipairs(rows) do if r:IsShown() then updateStatus(r) end end
end

-- ---------------------------------------------------------------- handle, lock and resize
local function shownRows()
	local n = 0
	for _, r in ipairs(rows) do if r:IsShown() then n = n + 1 end end
	return n
end

-- Pet tiles (Mini Heal): the game's pet header shows one per team member's pet, after
-- the members: at the end of a row, under a column.
local petHeader     -- the pet header once its five tiles exist; false: none on this client
local petKids = {}   -- the pet header's five tiles
local petTile = {}   -- pet unit -> tile
local function petSize()
	local W, H = rowW(), rowH()
	if horizontal() then return math.floor(W * 0.6), H end
	return W, math.floor(H * 0.6)
end
local function shownPets()
	local n = 0
	if not (petHeader and petHeader:IsShown()) then return 0 end
	for _, p in ipairs(petKids) do if p:IsShown() then n = n + 1 end end
	return n
end

-- the raid's columns and rows of tiles: five to a column, in the header's order
local function raidGrid()
	local n = math.max(1, shownRows())
	return math.min(8, math.ceil(n / 5)), math.min(5, n)
end

local function sizeContainer()
	if raidActive then
		local cols, down = raidGrid()
		local W, H = rowW(), fullH()
		container.footer:Hide()
		container:SetSize(cols * (W + GAP) - GAP, down * (H + GAP) - GAP)
		for _, r in ipairs(rows) do sizeRow(r) end   -- the header places them
		fitRaid()
		return
	end
	local n = math.max(1, shownRows())
	local W, FH = rowW() + boxW(), fullH()
	local across = horizontal()
	local rowsH = across and FH or (n * (FH + GAP) - GAP)
	local ft = container.footer
	ft:SetShown(showTotals() and true or false)
	-- pets out now; one summoned in combat sits past the edge until the next layout
	local pets, pw, ph = shownPets(), petSize()
	container:SetSize(across and (n * (W + GAP) - GAP + pets * (pw + GAP)) or W,
		rowsH + (across and 0 or pets * (ph + GAP)) + (ft:IsShown() and (GAP + FOOT_H) or 0))
	local i = 0
	for _, r in ipairs(rows) do
		if r.headerChild then
			sizeRow(r)  -- the header places its own rows
			if r:IsShown() then i = i + 1 end
		elseif r:IsShown() then
			sizeRow(r)
			r:ClearAllPoints()
			if across then r:SetPoint("TOPLEFT", container, "TOPLEFT", i * (W + GAP), 0)
			else r:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -i * (FH + GAP)) end
			i = i + 1
		end
	end
	ft:ClearAllPoints()
	ft:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(rowsH + GAP))
	ft:SetSize(W, FOOT_H)
	updateFooter()
end

local function createFooter()
	local ft = CreateFrame("Frame", nil, container)
	ft:EnableMouse(true)
	ft:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and HB.ToggleQuickSettings then HB.ToggleQuickSettings(self) end
	end)
	solid(ft, "BACKGROUND", C.footer):SetAllPoints()
	local line = solid(ft, "BORDER", C.gold)
	line:SetPoint("TOPLEFT") line:SetPoint("TOPRIGHT") line:SetHeight(1)
	local label = ft:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	label:SetPoint("LEFT", 8, 0)
	label:SetText("TEAM")
	label:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
	ft.bagIcon = ft:CreateTexture(nil, "OVERLAY")
	ft.bagIcon:SetSize(13, 13)
	ft.bagIcon:SetTexture(BAG_ICON)
	ft.bagIcon:SetPoint("LEFT", label, "RIGHT", 10, 0)
	ft.bagText = ft:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	ft.bagText:SetPoint("LEFT", ft.bagIcon, "RIGHT", 3, 0)
	ft.moneyText = ft:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	ft.moneyText:SetPoint("RIGHT", -8, 0)
	ft.known = ft:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	ft.known:SetPoint("RIGHT", ft.moneyText, "LEFT", -8, 0)
	container.footer = ft
end

local STRIP_BUTTON_W, VIEW_MIN_W = 84, 36
local function updateStrip()
	local send, view = container.sendButton, container.viewButton
	send:SetText(HB.IAmLeader() and "Send team" or "Lead team")
	-- the room left of the gear (16 wide, 2 from the right edge, 4 apart, 2 spare)
	local room = (container:GetWidth() or 0) - 24
	-- the enemy window's button, only while that part runs; dimmed while the window is hidden
	local enemies, last = container.enemiesButton, container.gearButton
	enemies:SetShown(HB.EnemyWindow ~= nil)
	if HB.EnemyWindow then
		local on = HB.EnemyWindow.Shown()
		enemies.icon:SetDesaturated(not on)
		enemies:SetAlpha(on and 1 or 0.5)
		room, last = room - 20, enemies
	end
	send:ClearAllPoints()
	send:SetPoint("RIGHT", last, "LEFT", -4, 0)
	-- Mini Heal, or a frame too narrow for both: no Send team. The team action stays
	-- in the full settings and /hb team.
	local withSend = not mini() and room >= STRIP_BUTTON_W + 4 + VIEW_MIN_W
	send:SetShown(withSend)
	if withSend then room = room - STRIP_BUTTON_W - 4 end
	local main, full = HB.Profiles.IsMainView(), room >= STRIP_BUTTON_W
	view:SetText(full and (main and "Main view" or "Follower view") or (main and "Main" or "Follow"))
	view:SetWidth(math.max(VIEW_MIN_W, math.min(STRIP_BUTTON_W, room)))
	view:ClearAllPoints()
	view:SetPoint("RIGHT", withSend and send or last, "LEFT", -4, 0)
end

-- A small icon button with a tooltip on the strip. Never on the secure rows.
local function iconButton(parent, texture, title, text, click)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(16, 16)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture(texture)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon = icon
	b:SetHighlightTexture(texture)
	b:SetScript("OnClick", click)
	b:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	return b
end

-- A slim strip above the frame with the view, Send team, the enemy window's button and
-- the gear. Moving and resizing are in unlock mode (/hb unlock).
local function createChrome()
	local h = CreateFrame("Frame", nil, container)
	h:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 0, 2)
	h:SetPoint("BOTTOMRIGHT", container, "TOPRIGHT", 0, 2)
	h:SetHeight(18)
	local gear = iconButton(h, GEAR_ICON, "Team frame settings",
		"Quick settings for this WoW account (not sent to the team). Right-click the TEAM line or type /hb quick too.",
		function(self) if HB.ToggleQuickSettings then HB.ToggleQuickSettings(self) end end)
	gear:SetPoint("RIGHT", -2, 0)
	container.gearButton = gear
	container.enemiesButton = iconButton(h, SKULL_ICON, "Enemy players",
		"Shows or hides the window with the enemy players seen. Each view keeps its own choice. /hb enemies too.",
		function() HB.EnemyWindow.Toggle() end)
	container.enemiesButton:SetPoint("RIGHT", gear, "LEFT", -4, 0)
	-- Send team: the same as "Make this toon the leader" (and /hb team in a party)
	local send = HB.UI.Button(h, "", STRIP_BUTTON_W, HB.UI.SLIM_H)
	send.label:SetFontObject("HaploBoxGameFontHighlightSmall")
	send:SetScript("OnClick", function() HB.MakeMeLeader() end)
	send:HookScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(HB.IAmLeader() and "Make this group the team and send it to every toon"
			or "Make this toon the leader and send the team")
		GameTooltip:Show()
	end)
	send:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	container.sendButton = send
	-- this character's Main view / Follower view (its profile and layout): one press swaps
	local view = HB.UI.Button(h, "", STRIP_BUTTON_W, HB.UI.SLIM_H)
	view.label:SetFontObject("HaploBoxGameFontHighlightSmall")
	view:SetScript("OnClick", function() HB.ToggleMainView() end)
	view:HookScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Swap this character between the Main view and the Follower view")
		GameTooltip:Show()
	end)
	view:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	container.viewButton = view
	container.handle = h
	updateStrip()
end

-- ---------------------------------------------------------------- layout (out of combat only)
local unlockPreview = false

local function wanted()
	local mode = HB.db.teamFrame
	if mode == "hide" then return false end
	-- "auto": the leader, and the healer when the view follows the role (the healer frame)
	-- by role: the healer frame, and the simple rows on a dps follower
	local healerFrame = HB.db.teamFrameView == "role" and roleView() ~= "main"
	if mode ~= "show" and not HB.IAmLeader() and not healerFrame then return false end
	if not IsInGroup() and not HB.db.partyFrameSolo then return false end
	return #HB.TeamOrder() > 0
end

-- ---------------------------------------------------------------- secure group header
-- In a party the rows come from a SecureGroupHeaderTemplate header. The game rebinds
-- its rows in combat, and each row's label is drawn from the unit the game bound, so
-- a row cannot show one character and click another. The header lists only the
-- accepted team (nameList). Raids, clients without the template and the
-- "Secure team rows" setting turned off use the direct rows below.
local MAX_PARTY = 5
local header        -- the header once its five rows exist; false: no template on this client
local hframe        -- the header frame, made once
local kids = {}     -- the header's five rows
local slots = {}    -- direct rows (raids and the fallback)
local awayRows = {} -- team members outside the group: nothing to click

-- Every clickable row made so far (header rows and direct rows), for parts that
-- decorate rows and start after some were made.
function HB.AllPartyRows()
	local out = {}
	for _, r in ipairs(kids) do out[#out + 1] = r end
	for _, r in ipairs(slots) do out[#out + 1] = r end
	for _, r in ipairs(raidKids) do out[#out + 1] = r end
	return out
end

function bindKid(r, unit)
	for u, row in pairs(unitRow) do if row == r then unitRow[u] = nil end end
	local name = unit and HB.UnitIdent(unit) or nil
	if r.name ~= name or r.unit ~= unit then runHooks("clear", r) end
	r.unit, r.name, r.stale = unit, name, nil
	if unit then unitRow[unit] = r end
	r.nameText:SetText(name and HB.TeamDisplayName(name) or "")
	r:SetAlpha(1)
	if unit and r:IsShown() then updateRow(r) end
end

-- A secure group header under the team frame, or nil when this client has none.
local function newHeader(name, attrs)
	local ok, h = pcall(CreateFrame, "Frame", name, container, "SecureGroupHeaderTemplate")  -- blizzard: secure-templates
	if not ok or not h then
		HB.debug("team frame: no SecureGroupHeaderTemplate, direct rows")
		return nil
	end
	attrs.template, attrs.templateType = "SecureUnitButtonTemplate", "Button"  -- blizzard: secure-templates
	for k, v in pairs(attrs) do h:SetAttribute(k, v) end
	h:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
	return h
end

-- Makes all n rows of a header now, out of combat, so the game never has to make one in
-- combat (a row it made then could not be set up). Called with the container shown: a
-- header only makes rows while it is visible. False when it did not make them all; the
-- next layout tries again.
local function fillHeader(h, n, into)
	h:SetAttribute("startingIndex", -(n - 1))
	h:Show()
	h:SetAttribute("startingIndex", 1)
	for i = 1, n do
		local c = h:GetAttribute("child" .. i)
		if not c then
			HB.debug("team frame: a header made " .. (i - 1) .. " of " .. n .. " rows, direct rows for now")
			h:Hide()
			wipe(into)
			return false
		end
		into[i] = c
	end
	for i, c in ipairs(into) do
		createRow(i, c)
		c.headerChild = true
		c:SetScript("OnAttributeChanged", function(self, key, value)
			if key == "unit" then bindKid(self, value) end
		end)
	end
	return true
end

local function createHeader()
	if header ~= nil then return header end
	if not hframe then
		hframe = newHeader("HaploBoxHeader", {
			showPlayer = true, showParty = true, showRaid = false, showSolo = true,
			sortMethod = "NAMELIST", nameList = "", point = "TOP", yOffset = -GAP,
			unitsPerColumn = MAX_PARTY, maxColumns = 1,
		})
		if not hframe then header = false return false end
	end
	if not fillHeader(hframe, MAX_PARTY, kids) then return false end
	header = hframe
	return header
end

-- In a raid (the Raid frames setting): one header for the whole raid, five to a column in
-- group order, like the raid frames of unit frame addons. Its 40 rows are made at once.

local function createRaid()
	if #raidKids == MAX_RAID then return raidHeader end
	if raidHeader == false then return false end
	if not raidHeader then
		raidHeader = newHeader("HaploBoxRaidHeader", {
			showPlayer = true, showParty = false, showRaid = true, showSolo = false,
			groupFilter = "1,2,3,4,5,6,7,8", groupBy = "GROUP", groupingOrder = "1,2,3,4,5,6,7,8",
			sortMethod = "INDEX", point = "TOP", yOffset = -GAP,
			unitsPerColumn = 5, maxColumns = 8, columnAnchorPoint = "LEFT", columnSpacing = GAP,
		}) or false
		if not raidHeader then return false end
	end
	if not fillHeader(raidHeader, MAX_RAID, raidKids) then return false end
	return raidHeader
end

-- the owner of a pet token: pet -> player, partypet1 -> party1, raidpet7 -> raid7
local function petOwner(u)
	if u == "pet" then return "player" end
	if type(u) ~= "string" then return nil end
	local kind, n = u:match("^(%a+)pet(%d+)$")
	if kind then return kind .. n end
end
local function updatePetTile(p)
	updateHealth(p)
	updateRange(p, petOwner(p.unit))  -- pets stay close to their owners: the owner's range
	local u = p.unit
	local n = u and UnitExists(u) and UnitName(u)
	p.nameText:SetText(type(n) == "string" and not secret(n) and n or "")
end
local function bindPet(p, unit)
	for u, t in pairs(petTile) do if t == p then petTile[u] = nil end end
	p.unit = unit
	if unit then petTile[unit] = p end
	updatePetTile(p)
end
local function sizePet(p)
	p:SetSize(petSize())
end
local function createPetTile(p)
	Kit.UnitButton(p)
	p.bg = solid(p, "BACKGROUND", C.rowBg)
	p.bg:SetAllPoints()
	p.health = tileBar(p, C.pet)
	paintTile(p.health, HB.Style.Color("pet"))
	p.health:SetPoint("TOPLEFT", 1, -1)
	p.health:SetPoint("BOTTOMRIGHT", -1, 1)
	-- pets have no class colour: the name tells them apart
	p.nameText = p.health:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	p.nameText:SetPoint("LEFT", 3, 0)
	HB.Style.SetFont(p.nameText, 9, "OUTLINE")
	p.pctText = p.health:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	p.pctText:SetPoint("RIGHT", -2, 0)
	HB.Style.SetFont(p.pctText, 9, "OUTLINE")
	p:SetScript("OnAttributeChanged", function(self, key, value)
		if key == "unit" then bindPet(self, value) end
	end)
	sizePet(p)
end
-- Out of combat, with the member header made. Like the member header, all five tiles
-- are made now so the game never has to make one in combat.
local function createPetHeader()
	if petHeader ~= nil then return petHeader end
	local ok, h = pcall(CreateFrame, "Frame", "HaploBoxPetHeader", container, "SecureGroupPetHeaderTemplate")  -- blizzard: secure-templates
	if not ok or not h then petHeader = false return false end
	for k, v in pairs({
		template = "SecureUnitButtonTemplate", templateType = "Button",  -- blizzard: secure-templates
		showPlayer = true, showParty = true, showRaid = false, showSolo = true,
		nameList = "", point = "TOP", yOffset = -GAP,
		unitsPerColumn = MAX_PARTY, maxColumns = 1,
	}) do h:SetAttribute(k, v) end
	h:SetAttribute("startingIndex", -(MAX_PARTY - 1))
	h:Show()
	h:SetAttribute("startingIndex", 1)
	for i = 1, MAX_PARTY do
		local c = h:GetAttribute("child" .. i)
		if not c then h:Hide() wipe(petKids) petHeader = false return false end
		petKids[i] = c
	end
	for _, c in ipairs(petKids) do createPetTile(c) end
	petHeader = h
	return h
end

local function hidePets()
	if not petHeader then return end
	if UnregisterStateDriver then UnregisterStateDriver(petHeader, "visibility") end
	petHeader:Hide()
	for _, p in ipairs(petKids) do bindPet(p, nil) end
end

-- The pets of the team members (owner names, the member header's list) after the
-- members: anchored to the member header's far edge, which the game moves itself when
-- someone joins in combat. Team members outside the group (away rows) come first.
local function layoutPets(nameList, awayN)
	if not (healer() and HB.db.teamMiniPets) or not createPetHeader() then hidePets() return end
	local across = horizontal()
	local point = across and "LEFT" or "TOP"
	if petHeader:GetAttribute("point") ~= point then
		for _, c in ipairs(petKids) do c:ClearAllPoints() end
	end
	petHeader:SetAttribute("point", point)
	petHeader:SetAttribute("xOffset", across and GAP or 0)
	petHeader:SetAttribute("yOffset", across and 0 or -GAP)
	for _, p in ipairs(petKids) do sizePet(p) end
	petHeader:ClearAllPoints()
	if across then
		petHeader:SetPoint("TOPLEFT", header, "TOPRIGHT", GAP + awayN * (rowW() + GAP), 0)
	else
		petHeader:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(GAP + awayN * (fullH() + GAP)))
	end
	if RegisterStateDriver then RegisterStateDriver(petHeader, "visibility", "[group:raid] hide; show") end
	petHeader:SetAttribute("nameList", nameList)
	for _, p in ipairs(petKids) do bindPet(p, p:IsShown() and p:GetAttribute("unit") or nil) end
end

local function hideSlots()
	for _, r in ipairs(slots) do
		if r.name or r.unit then runHooks("clear", r) end
		r.name, r.unit = nil, nil
		r:Hide()
		r:SetAttribute("unit", nil)
	end
end

local function layoutHeader(names)
	hideSlots()
	wipe(rows)
	wipe(unitRow)
	-- the name list holds the whole team and the group members outside it: the game shows
	-- the ones in the group, so a team member who joins in combat gets a secure row at once
	-- (its AWAY row stays until combat ends); someone outside the team who joins in combat
	-- is in the list only from the layout after combat
	local list, away = {}, {}
	for _, n in ipairs(names) do
		list[#list + 1] = HB.HeaderName(n)
		if not unitForName(n) then away[#away + 1] = n end
	end
	for _, c in ipairs(kids) do rows[#rows + 1] = c end
	if RegisterStateDriver then RegisterStateDriver(header, "visibility", "[group:raid] hide; show") end
	header:SetAttribute("nameList", table.concat(list, ","))
	for _, c in ipairs(kids) do bindKid(c, c:IsShown() and c:GetAttribute("unit") or nil) end
	for i, n in ipairs(away) do
		local r = awayRows[i] or createRow(i, nil, true)
		awayRows[i] = r
		if r.name ~= n then runHooks("clear", r) end
		r.name, r.unit, r.stale = n, nil, nil
		r.nameText:SetText(HB.TeamDisplayName(n))
		r:Show()
		rows[#rows + 1] = r
	end
	for i = #away + 1, #awayRows do
		local r = awayRows[i]
		if r.name then runHooks("clear", r) end
		r.name = nil
		r:Hide()
	end
	layoutPets(table.concat(list, ","), #away)
end

local function hideHeader()
	if not header then return end
	if UnregisterStateDriver then UnregisterStateDriver(header, "visibility") end
	header:Hide()
	hidePets()
	for _, c in ipairs(kids) do bindKid(c, nil) end
	for _, r in ipairs(awayRows) do
		if r.name then runHooks("clear", r) end
		r.name = nil
		r:Hide()
	end
end

local function hideRaid()
	raidActive = false
	if #raidKids < MAX_RAID then return end
	if UnregisterStateDriver then UnregisterStateDriver(raidHeader, "visibility") end
	raidHeader:Hide()
	for _, c in ipairs(raidKids) do bindKid(c, nil) end
end

local function layoutRaid()
	hideSlots()
	hideHeader()
	wipe(rows)
	wipe(unitRow)
	for _, c in ipairs(raidKids) do rows[#rows + 1] = c end
	if RegisterStateDriver then RegisterStateDriver(raidHeader, "visibility", "[group:raid] show; hide") end
	for _, c in ipairs(raidKids) do bindKid(c, c:IsShown() and c:GetAttribute("unit") or nil) end
	raidActive = true
end

function HB.Test.TeamHeaderActive() return header and header:IsShown() and HB.db.teamHeader ~= false or false end

-- Position is stored as the top-left corner in UIParent units (so it fits another
-- screen like every other frame's), so resizing grows right and down.
-- f: the frame placed
local function toOwn(f) return (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1) end
-- the full eight by five raid at the current raid tile size, in the frame's own units
local function raidFootprint() return 8 * (rowW() + GAP) - GAP, 5 * (fullH() + GAP) - GAP end

-- In the raid layout the whole eight by five raid must stay on the screen from the frame's
-- place, also when the raid fills up in combat (all 40 rows exist already): the applied
-- place moves in from the edges; the saved one stays.
local function keepRaidOnScreen(f)
	local l, t = f:GetLeft(), f:GetTop()
	local uw, uh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	if not l or not t or uw <= 0 or uh <= 0 then return end
	local k = toOwn(f)   -- UIParent units to the frame's own
	local fw, fh = raidFootprint()
	local nl = math.max(0, math.min(l, uw * k - fw))
	local nt = math.min(uh * k, math.max(t, fh))
	if nl == l and nt == t then return end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", nl, nt)
end

local function applyPosition(f)
	f = f or container
	local p = HB.layout.partyPos
	f:ClearAllPoints()
	if p then f:SetPoint(p[1], UIParent, p[2], p[3] * toOwn(f), p[4] * toOwn(f))
	else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -200) end
	if raidActive then keepRaidOnScreen(f) end
end

-- A whole raid can be wider or taller than the screen at the frame's scale or a big saved
-- tile size: the frame then shrinks for the raid (the saved scale and size stay).
fitRaid = function(f)
	f = f or container
	local s = HB.Option("partyScale") or 1
	local fw, fh = raidFootprint()
	local uw, uh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	if uw > 0 then s = math.min(s, uw / fw) end
	if uh > 0 then s = math.min(s, uh / fh) end
	f:SetScale(s)
	applyPosition(f)
end

-- ---------------------------------------------------------------- sample raid
-- Unlock mode outside a raid (the "sample raid" setting): ten raid tiles to place and size
-- the raid frames by. A plain frame of its own with plain tiles: no header, no unit, and
-- the team frame's container keeps its scale, place and size (it is only out of sight
-- under the sample), so combat can remove the sample at any moment.
local SAMPLE_MAX = 4000   -- every sample member's full health
local SAMPLE = {   -- name (the role, as a raid tile has no role mark), class, share of health left
	{ "Tank", "WARRIOR", 1 }, { "Offtank", "DRUID", 0.8 }, { "Healer", "PRIEST", 1 }, { "Healer", "PALADIN", 1 },
	{ "Healer", "SHAMAN", 0.45, text = Kit.OFFLINE }, { "Mage", "MAGE", 1 }, { "Warlock", "WARLOCK", 0.6 },
	{ "Hunter", "HUNTER", 1 }, { "Rogue", "ROGUE", 0, text = Kit.DEAD }, { "Warrior", "WARRIOR", 1 },
}
local SAMPLE_COLS = math.ceil(#SAMPLE / 5)
local sample           -- the sample's frame, once made; its tiles in sample.tiles
local sampleShown = false

-- fn(...) with the raid layout's state (tile view, raid tile sizes), which is put back
-- whether fn returns or raises
local function asRaid(fn, ...)
	local view, raid = appliedView, raidActive
	appliedView, raidActive = "mini", true
	local ok, err = HB.PCall(fn, ...)
	appliedView, raidActive = view, raid
	if not ok then error(err, 0) end
end

-- the tiles at the raid tile size in columns of five, and the frame fitted and placed as a
-- full raid's would be
local function sizeSample()
	asRaid(function()
		local W, H = rowW(), fullH()
		sample:SetSize(SAMPLE_COLS * (W + GAP) - GAP, 5 * (H + GAP) - GAP)
		for i, r in ipairs(sample.tiles) do
			sizeRow(r)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", sample, "TOPLEFT", math.floor((i - 1) / 5) * (W + GAP), -((i - 1) % 5) * (H + GAP))
		end
		fitRaid(sample)
	end)
end

local function showSample()
	if not sample then
		sample = CreateFrame("Frame", "HaploBoxRaidSample", UIParent)
		-- the team's rows are out of sight, not gone: nothing reaches them through the sample
		-- or anywhere else on their frame meanwhile
		sample.shield = CreateFrame("Frame", nil, UIParent)
		sample.shield:EnableMouse(true)
		sample.tiles = {}
		asRaid(function()
			for i, def in ipairs(SAMPLE) do
				local r = createRow(i, CreateFrame("Button", nil, sample), true)
				r.nameText:SetText(def[1])
				r.nameText:SetTextColor(HB.Style.Color("text"))
				r.health:SetMinMaxValues(0, SAMPLE_MAX)
				sample.tiles[i] = r
			end
		end)
	end
	-- by the settings of now: class colours, and health as what is missing or as a percent
	for i, r in ipairs(sample.tiles) do
		local def = SAMPLE[i]
		local cr, cg, cb = classColor(def[2])
		if not (cr and HB.db.teamClassColors) then cr, cg, cb = C.health[1], C.health[2], C.health[3] end
		paintTile(r.health, cr, cg, cb)
		local left = math.floor(def[3] * SAMPLE_MAX)
		r.health:SetValue(def.text and 0 or left)
		r.pctText:SetText(def.text or Kit.HealthText(left, SAMPLE_MAX, HB.db.teamMiniDeficit))
	end
	local strata, level = container:GetFrameStrata(), container:GetFrameLevel()
	sample.shield:SetAllPoints(container)
	sample.shield:SetFrameStrata(strata)
	sample.shield:SetFrameLevel(level + 15)
	sample.shield:Show()
	sample:SetFrameStrata(strata)
	sample:SetFrameLevel(level + 20)
	HB.Style.Border(sample, "bg", "border")
	sampleShown = true
	sizeSample()
	container:SetAlpha(0)
	sample:Show()
end

-- fn() in the state of the layout on the screen: the raid's while the sample shows
local function inShownLayout(fn)
	if sampleShown then asRaid(fn) else fn() end
end

-- only what combat allows: the sample and its shield are plain, and alpha is free on any frame
local function hideSample()
	if not sampleShown then return end
	sampleShown = false
	sample:Hide()
	sample.shield:Hide()
	container:SetAlpha(1)
end

local function layoutTeam()
	if not container then return end
	if InCombatLockdown() then
		pendingLayout = true
		markStaleRows()
		return
	end
	pendingLayout = false
	appliedView = HB.WantedView()
	container:SetScale(HB.Option("partyScale") or 1)
	applyPosition()   -- the saved place is in UIParent units: the same spot at any scale
	HB.Style.Border(container, "bg", "border")  -- the edge stays one screen pixel at any scale
	if not wanted() then
		hideRaid()
		-- unlock mode shows the frame where it will be, also when it is hidden now
		if unlockPreview then sizeContainer() container:Show() else container:Hide() end
		return
	end
	local names = HB.TeamOrder()
	displayPrefix = sharedPrefix(names)
	local hasTeam = false
	for _, n in ipairs(names) do hasTeam = hasTeam or HB.IsTeamName(n) end
	if HB.db.teamRaid ~= false and IsInRaid() then
		appliedView = "mini"   -- raid rows are named tiles of their own size in every view
		raidActive = true
		if #raidKids < MAX_RAID then container:Show() end  -- the header makes rows only while visible
		if createRaid() then
			layoutRaid()
			sizeContainer()
			updateStrip()
			container:Show()
			refreshPartyFrame()
			return
		end
		appliedView = HB.WantedView()   -- no raid header: the team's rows as before
	end
	hideRaid()
	local useHeader = HB.db.teamHeader ~= false and not IsInRaid() and hasTeam
	if useHeader and not header then container:Show() end  -- the header makes rows only while visible
	if useHeader and createHeader() then
		local across = horizontal()
		local point = across and "LEFT" or "TOP"
		-- the header re-anchors only on its own point: a child keeps an anchor from the
		-- other direction (a diagonal staircase) unless it is cleared first
		if header:GetAttribute("point") ~= point then
			for _, c in ipairs(kids) do c:ClearAllPoints() end
		end
		header:SetAttribute("point", point)
		header:SetAttribute("xOffset", across and GAP or 0)
		header:SetAttribute("yOffset", across and 0 or -GAP)
		for _, c in ipairs(kids) do sizeRow(c) end  -- the header sizes itself from them
		layoutHeader(names)
		sizeContainer()
		updateStrip()
		container:Show()
		refreshPartyFrame()
		return
	end
	hideHeader()
	wipe(rows)
	wipe(unitRow)
	-- a team member outside the group gets a plain row: a secure row without a unit
	-- would pass a nil unit to its click actions (the game then uses the target)
	-- secure rows stay a dense list (slots 1..n); roster order lives in rows
	local secureN, awayN = 0, 0
	for i, name in ipairs(names) do
		local unit = unitForName(name)
		if unit then
			secureN = secureN + 1
			local r = slots[secureN] or createRow(secureN)
			slots[secureN] = r
			rows[i] = r
			if r.name ~= name or r.unit ~= unit then runHooks("clear", r) end
			r.name = name
			r.stale = nil
			r.unit = unit
			r:SetAttribute("unit", r.unit)
			r.nameText:SetText(HB.TeamDisplayName(name))
			unitRow[r.unit] = r
			r:Show()
		else
			awayN = awayN + 1
			local r = awayRows[awayN] or createRow(awayN, nil, true)
			awayRows[awayN] = r
			if r.name ~= name then runHooks("clear", r) end
			r.name, r.unit, r.stale = name, nil, nil
			r.nameText:SetText(HB.TeamDisplayName(name))
			r:Show()
			rows[i] = r
		end
	end
	for i = awayN + 1, #awayRows do
		local r = awayRows[i]
		if r.name then runHooks("clear", r) end
		r.name = nil
		r:Hide()
	end
	for i = secureN + 1, #slots do
		local r = slots[i]
		if r.name or r.unit then runHooks("clear", r) end
		r.name, r.unit, r.stale = nil, nil, nil
		r:Hide()
		r:SetAttribute("unit", nil)
	end
	sizeContainer()
	updateStrip()
	container:Show()
	refreshPartyFrame()
end

function HB.LayoutPartyFrame()
	hideSample()
	layoutTeam()
	if container and unlockPreview and HB.db.teamRaidSample and HB.db.teamRaid ~= false
		and not IsInRaid() and not InCombatLockdown() then
		showSample()
	end
end

-- Blizzard's party frames (PartyFrame; the raid-style CompactPartyFrame is its child) and,
-- in the raid layout, its raid frames (CompactRaidFrameContainer, never the raid manager
-- with the markers and leader tools) step aside while the team frame shows them, and
-- come back when it does not: parked, so the game's own logic stays (HB.Kit.ParkBlizzard).
local function blizzardWanted() return HB.db.teamHideBlizzard ~= false and container:IsShown() end
local function redrawParty(pf) if not Kit.IsParked(pf) and pf.UpdatePartyFrames then pf:UpdatePartyFrames() end end
-- blizzard: party-raid-park
local function applyBlizzardParty()
	if not container then return end
	Kit.ParkBlizzard(PartyFrame, function() return blizzardWanted() and wanted() end, redrawParty)
	Kit.ParkBlizzard(CompactRaidFrameContainer, function() return blizzardWanted() and raidActive and wanted() end)
end


function HB.ResetPartyPosition()
	if InCombatLockdown() then HB.print("not in combat") return end
	HB.Profiles.ResetLayout({ "partyPos", "teamW", "teamRowH", "teamMiniW", "teamMiniH",
		"teamSimpleW", "teamSimpleH", "teamRaidW", "teamRaidH" })
	applyPosition()
	HB.LayoutPartyFrame()
end

-- ---------------------------------------------------------------- unlock mode
-- Moved and resized in unlock mode.
local sizing  -- the sizes before a resize drag, to put back when it is cancelled
M.unlock = {
	title = "Team frame",
	frame = function() return sampleShown and sample or container end,
	place = function(left, top)
		if not container then return end
		HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", left, top }
		if sampleShown then sizeSample() else applyPosition() end
	end,
	reset = function() HB.ResetPartyPosition() end,
	keys = { "partyPos", "teamW", "teamRowH", "teamMiniW", "teamMiniH", "teamSimpleW", "teamSimpleH", "teamRaidW", "teamRaidH" },
	apply = function()
		if container and not InCombatLockdown() then applyPosition() end
		HB.LayoutPartyFrame()
	end,
	preview = function(on)
		unlockPreview = on
		if not on then hideSample() end   -- before the layout, which waits while combat lasts
		HB.LayoutPartyFrame()
	end,
	resize = {
		start = function()
			inShownLayout(function()
				local wKey, hKey = sizeKeys()
				-- the corner moves by every tile along the frame: across a row in a row, down a column
				local n = math.max(1, shownRows())
				local nW, nH = horizontal() and n or 1, horizontal() and 1 or n
				if sampleShown then nW, nH = SAMPLE_COLS, 5 elseif raidActive then nW, nH = raidGrid() end
				sizing = { wKey = wKey, hKey = hKey, w = rowW(), h = rowH(), oldW = HB.layout[wKey], oldH = HB.layout[hKey],
					nW = nW, nH = nH }
			end)
		end,
		-- dx, dy: how far the corner moved, in UIParent units (y up)
		drag = function(dx, dy)
			if InCombatLockdown() or not sizing or not container then return end
			inShownLayout(function()
				local k = toOwn(sampleShown and sample or container)
				local maxW, maxH = mini() and TILE_MAX_W or MAX_W, mini() and TILE_MAX_H or MAX_H
				HB.layout[sizing.wKey] = math.floor(math.min(maxW, math.max(mini() and MINI_MIN_W or MIN_W, sizing.w + dx * k / sizing.nW)) + 0.5)
				HB.layout[sizing.hKey] = math.floor(math.min(maxH, math.max(simple() and SIMPLE_MIN_H or MIN_H, sizing.h - dy * k / sizing.nH)) + 0.5)
				if sampleShown then sizeSample() else sizeContainer() end
			end)
		end,
		stop = function() sizing = nil end,
		cancel = function()
			if not sizing then return end
			HB.layout[sizing.wKey], HB.layout[sizing.hKey] = sizing.oldW, sizing.oldH
			sizing = nil
			HB.LayoutPartyFrame()  -- waits for the end of combat when needed
		end,
	},
}

-- ---------------------------------------------------------------- events
local rowEvents = {}  -- event -> hook functions (HB.AddRowEvent)
local onEvent
-- Call it while the files load: the module registers every row event once when it
-- starts, so a later call would not be heard.
function HB.AddRowEvent(event, fn)
	assert(not M.enabled, "HB.AddRowEvent after the team frame started")
	rowEvents[event] = rowEvents[event] or {}
	table.insert(rowEvents[event], fn)
end
local unitEvents = {
	UNIT_HEALTH = updateHealth, UNIT_MAXHEALTH = updateHealth, UNIT_CONNECTION = updateRow,
	UNIT_POWER_UPDATE = updatePower, UNIT_POWER_FREQUENT = updatePower,
	UNIT_MAXPOWER = updatePower, UNIT_DISPLAYPOWER = updatePower,
	UNIT_FLAGS = updateHealth, INCOMING_RESURRECT_CHANGED = updateHealth,
	UNIT_AURA = updateBuffs,
	UNIT_THREAT_SITUATION_UPDATE = updateAggro,
}

-- a burst of roster events in one frame lays the frame out once, on the next frame
local layoutSoon = HB.NextFrame(function() HB.LayoutPartyFrame() end)

function onEvent(event, arg1, ...)
	if event == "PLAYER_LOGIN" then
		container = CreateFrame("Frame", "HaploBoxPartyFrame", UIParent)
		-- the kit's dark background behind the rows fills the gaps between rows and boxes
		HB.Style.Border(container, "bg", "border")
		container:SetMovable(true)
		container:SetClampedToScreen(true)
		applyPosition()
		createFooter()
		createChrome()
		HB.LayoutPartyFrame()
		local tick = false
		C_Timer.NewTicker(0.5, function()
			if not container:IsShown() then return end
			tick = not tick
			for _, p in ipairs(petKids) do if p:IsShown() then updatePetTile(p) end end
			for _, r in ipairs(rows) do
				if r:IsShown() then
					updateRange(r) updateHealth(r)
					if tick then updateBuffTimers(r) end  -- once a second
				end
			end
		end)
		return
	end
	if not container then return end
	-- pet tiles: the game shows and binds them; a swap on the same token, or a change
	-- on the pet itself, is drawn here; out of combat the frame then fits the pets
	if event == "UNIT_PET" then
		for _, p in ipairs(petKids) do if p:IsShown() then pcall(updatePetTile, p) end end
		if InCombatLockdown() then
			pendingLayout = true   -- the frame fits the pets after combat
		else
			C_Timer.After(0, function()
				if not InCombatLockdown() and container:IsShown() then sizeContainer() end
			end)
		end
		return
	end
	local pet = petTile[petToken(arg1)]
	if pet then
		if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_NAME_UPDATE" or event == "UNIT_CONNECTION" then
			pcall(updatePetTile, pet)
		end
		return
	end
	local fn = unitEvents[event]
	local extra = rowEvents[event]
	if extra then
		local r = arg1 and unitRow[arg1]
		if r and r:IsShown() and not r.stale then
			for _, h in ipairs(extra) do
				local ok, err = pcall(h, r, arg1, ...)
				if not ok then HB.ReportError(event, err) end
			end
		end
		if not fn then return end
	end
	if fn then
		local r = arg1 and unitRow[arg1]
		if r and r:IsShown() then
			local ok, err = pcall(fn, r)
			if not ok then HB.ReportError(event, err) end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingLayout then HB.LayoutPartyFrame() end
	elseif event ~= "UNIT_NAME_UPDATE" or HB.IsGroupUnit(arg1) then
		-- GROUP_ROSTER_UPDATE, PLAYER_ENTERING_WORLD, a group member's name. In combat the call only
		-- marks moved rows stale (cheap, and needed at once); out of combat the layout waits a frame.
		if InCombatLockdown() then
			HB.LayoutPartyFrame()
		else
			markStaleRows()   -- until the layout, a row whose unit is someone else now shows stale
			layoutSoon()
		end
	end
end

-- the settings that lay the team frame out again
local FRAME_KEYS = {
	teamFrame = true, partyFrameSolo = true, partyScale = true,
	teamClassColors = true, teamShowXP = true, teamShowGold = true, teamShowBags = true, teamShowBuffs = true,
	teamShowAmmo = true, teamFrameView = true, teamHeader = true, teamHealPrediction = true, teamCastBars = true, teamShowHots = true,
	teamHotNames = true, teamBuffOverview = true, teamDebuffOverview = true, teamAuraShowOn = true,
	teamMiniRow = true, teamMiniDeficit = true, teamMiniAggro = true, teamMiniPets = true, teamMiniNames = true, teamHideBlizzard = true, teamRaid = true,
	teamRaidSample = true, teamShowSupplies = true, teamShowPets = true, teamShowFollow = true, teamShowFocus = true, teamShowHealthText = true,
	teamShowPower = true, teamShowPartyLead = true, teamShowRez = true, teamShowShards = true,
}

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if FRAME_KEYS[key] and not switching then HB.LayoutPartyFrame() end
	end)
	self:RegisterCallback("StyleChanged", function() refreshPartyFrame() end)
	self:RegisterCallback("EnemyWindowChanged", function() if container then updateStrip() end end)
	self:RegisterCallback("ProfileChanged", function() HB.LayoutPartyFrame() end)  -- the view can follow the role
	self:RegisterCallback("MainViewChanged", function() HB.LayoutPartyFrame() end)
	self:RegisterCallback("StatsChanged", function(name) onStats(HB.Norm(name)) end)
	local events = {}
	for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UNIT_NAME_UPDATE", "UNIT_PET" }) do
		events[e] = true
	end
	for e in pairs(unitEvents) do events[e] = true end
	for e in pairs(rowEvents) do events[e] = true end
	for e in pairs(events) do self:RegisterEvent(e, function(...) onEvent(e, ...) end) end
	runHooks("enable", M)
	hooksecurefunc(HB, "LayoutPartyFrame", applyBlizzardParty)   -- every path, also the early returns
	HB.Unlock.Register("teamframe", M.unlock)
end
HB.Test.RefreshPartyFrame = refreshPartyFrame
HB.Test.PartyStatsChanged = onStats
