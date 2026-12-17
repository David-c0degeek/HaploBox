-- Gathering nodes: followers' finds as markers on the leader's minimap, the skill a node
-- needs in its tooltip, remembered gathering places (minimap, world map, shared with the
-- team), sparkles on the node in front of the toon, a compass bar and a next-node arrow.
-- Not yet checked in the game: the minimap tooltip text is a "verify" item in
-- docs/design-notes.md. The zoom table and position maths are in MinimapMath.lua.
--
-- Only these observations count, all made by the player on a follower:
--   * hover:  the player moves the mouse over a node on the minimap and the game's
--             own tooltip names it. HaploBox only reads that tooltip; it never moves
--             the cursor, scans the minimap or reads pixels or memory. WoW Forever
--             marks that tooltip's text secret, so there it cannot be read.
--   * world:  the player moves the mouse over a node in the world and the game's
--             tooltip names it; marked where the player stood, so approximate.
--   * gather: the player gathers a node (Herb Gathering or Mining succeeds).
-- A report goes as an addon whisper to the current leader only. The leader shows a
-- marker "seen by <toon> <n> min ago" until it expires or someone gathers there. A
-- marker never claims that the node is there now; a missing report proves nothing.
local HB = HaploBox

-- Off by default: not yet checked in the game (owner).
local M = HB.NewModule("nodes", {
	title = "Gathering nodes",
	help = "Herbs and ore your followers point at show on the leader's minimap.",
	default = false,
	defaults = {
		nodeShare = true,   -- followers: send gathering nodes I hover or gather to the leader
		nodeUnknown = false,  -- followers: also share minimap icons whose tooltip the client keeps secret, as "?"
		nodeUnknownShow = true,   -- leader: show those "?" markers
		nodeShow = true,   -- leader: show the team's gathering nodes on the minimap
		nodeHerbs = true,   -- herbs among the markers and remembered places
		nodeOre = true,   -- ore among them
		nodeExpiry = "10",   -- leader: minutes a marker stays
		nodeSkill = true,   -- the skill a herb or ore needs, in its tooltip
		nodePlaces = true,   -- remember where the team gathered, share it with the team, show it
		nodePlacesMap = true,   -- the remembered places on the world map too
		nodeSparkles = true,   -- sparkles on the herb or ore in front of the toon
		nodeCompass = true,   -- the compass bar with the nearest remembered places
		nodeArrow = true,   -- an arrow to the nearest remembered place this toon can gather
		nodeFinderSwitch = false,   -- swap Find Herbs and Find Minerals while travelling
	},
	options = {
		nodes = {
			{ "nodeShare", "toggle", "Send herbs and ore I hover on the minimap or gather to the leader", who = "followers",
				help = "Only what you yourself hover or gather. Not yet checked in the game." },
			{ "nodeUnknown", "toggle", "Also send minimap icons whose name the game hides, as \"?\"", who = "followers",
				help = "WoW Forever hides the name of minimap nodes from addons. This sends only where you hovered such an icon (a herb, ore, a chest...), never what it is. Off by default." },
			{ "nodeShow", "toggle", "Show the team's herbs and ore on my minimap", who = "leader" },
			{ "nodeUnknownShow", "toggle", "Unknown \"?\" icons", who = "leader" },
			{ "nodeHerbs", "toggle", "Herbs" },
			{ "nodeOre", "toggle", "Ore" },
			{ "nodeExpiry", "cycle", "Markers last", choices = { "5", "10", "20", "30" },
				text = { ["5"] = "5 min", ["10"] = "10 min", ["20"] = "20 min", ["30"] = "30 min" }, who = "leader" },
			{ "nodeSkill", "toggle", "Show the skill a herb or ore needs in its tooltip",
				help = "Coloured as the game colours difficulty: red below it, then orange, yellow, green and grey." },
			{ "clearNodes", "action", "Clear the markers", run = function() HB.ClearNodeMarkers() end },
			{ "nodePlaces", "toggle", "Remember where the team gathers herbs and ore, and show it on my minimap",
				help = "Each herb or ore a team toon gathers is kept on every team toon in the group, never sent to anyone else." },
			{ "nodePlacesMap", "toggle", "Show the remembered places on the world map too" },
			{ "forgetPlaces", "action", "Forget the remembered places", run = function() HB.ForgetNodePlaces() end },
			{ "nodeSparkles", "toggle", "Sparkles on the herb or ore in front of me",
				help = "Turns on the game's interact key and its icons on objects while on (only until the game closes); your own settings come back when switched off." },
			{ "nodeCompass", "toggle", "Compass bar with the nearest remembered places",
				help = "A bar at the top of the screen: the directions and the remembered herbs and ore within 500 yards, the nearest brightest. Move it in unlock mode." },
			{ "nodeArrow", "toggle", "Arrow to the nearest remembered herb or ore I can gather",
				help = "Leaves out what this toon's Herbalism or Mining is too low for, and places the team gathered in the last 10 minutes. Move it in unlock mode or by dragging." },
			{ "nodeFinderSwitch", "toggle", "Swap Find Herbs and Find Minerals while travelling",
				help = "For a toon with both: every 5 seconds the minimap tracking swaps between them, which casts the finder (a global cooldown). It waits in combat, indoors, while standing still, flying a route, dead or casting. Off by default." },
		},
	},
})

HB.Profiles.AccountKey("gatherPlaces")   -- this client's remembered places, the same in every profile

local MERGE = 0.003      -- map units: reports this close together are the same node
local PLACES_MAP, PLACES_ALL = 300, 3000   -- remembered places kept per map, and in all
-- "?" markers (owner limits after seeing them in the game): wider merge, short life,
-- at most a few, gone when the leader gets there, and one per follower per 15 s
local U_MERGE, U_EXPIRY, U_MAX, U_ARRIVE, U_COOLDOWN = MERGE * 4, 120, 3, 25, 15
local MAX_MARKERS, MAX_TOMBS, MAX_QUEUE, MAX_NAMES = 100, 100, 10, 200
local FUTURE_SKEW = 60   -- seconds a report's time may lie ahead of ours
local DEDUPE = 60        -- seconds before the same observation is sent again

-- English Classic Era node names with the gathering skill each needs; more names are
-- learned from the player's own gathering (with no skill known).
local KNOWN, SKILL = {}, {}
for _, e in ipairs({
	{ "Peacebloom", 1 }, { "Silverleaf", 1 }, { "Earthroot", 15 }, { "Mageroyal", 50 }, { "Briarthorn", 70 },
	{ "Stranglekelp", 85 }, { "Bruiseweed", 100 }, { "Wild Steelbloom", 115 }, { "Grave Moss", 120 },
	{ "Kingsblood", 125 }, { "Liferoot", 150 }, { "Fadeleaf", 160 }, { "Goldthorn", 170 },
	{ "Khadgar's Whisker", 185 }, { "Wintersbite", 195 }, { "Firebloom", 205 }, { "Purple Lotus", 210 },
	{ "Arthas' Tears", 220 }, { "Sungrass", 230 }, { "Blindweed", 235 }, { "Ghost Mushroom", 245 },
	{ "Gromsblood", 250 }, { "Golden Sansam", 260 }, { "Dreamfoil", 270 }, { "Mountain Silversage", 280 },
	{ "Plaguebloom", 285 }, { "Icecap", 290 }, { "Black Lotus", 300 },
}) do KNOWN[e[1]], SKILL[e[1]] = "h", e[2] end
for _, e in ipairs({
	{ "Copper Vein", 1 }, { "Tin Vein", 65 }, { "Incendicite Mineral Vein", 65 }, { "Silver Vein", 75 },
	{ "Ooze Covered Silver Vein", 75 }, { "Lesser Bloodstone Deposit", 75 }, { "Iron Deposit", 125 },
	{ "Ooze Covered Iron Deposit", 125 }, { "Indurium Mineral Vein", 150 }, { "Gold Vein", 155 },
	{ "Ooze Covered Gold Vein", 155 }, { "Mithril Deposit", 175 }, { "Ooze Covered Mithril Deposit", 175 },
	{ "Truesilver Deposit", 230 }, { "Ooze Covered Truesilver Deposit", 230 }, { "Dark Iron Deposit", 230 },
	{ "Small Thorium Vein", 245 }, { "Ooze Covered Thorium Vein", 245 }, { "Rich Thorium Vein", 275 },
	{ "Ooze Covered Rich Thorium Vein", 275 },
}) do KNOWN[e[1]], SKILL[e[1]] = "o", e[2] end

local function validName(s)
	return type(s) == "string" and #s > 0 and #s <= 40 and not s:find("[|\r\n]")
end

local function learned()
	if type(HB.db.nodeNames) ~= "table" then HB.db.nodeNames = {} end
	return HB.db.nodeNames
end

local function kindOf(name)
	if KNOWN[name] then return KNOWN[name] end
	local k = learned()[name]
	if (k == "h" or k == "o") and validName(name) then return k end
end

local now = HB.ServerTime

local function expirySeconds()
	return (tonumber(HB.db.nodeExpiry) or 10) * 60
end

-- ---------------------------------------------------------------- position maths
local MM = HB.MinimapMath
local playerPos, snapshot, mapToOffset, offsetToMap, onMap = MM.PlayerPos, MM.Snapshot, MM.ToOffset, MM.ToMap, MM.Inside

-- ---------------------------------------------------------------- follower: send
local queue, recent = {}, {}
local draining = false

-- a and b ({ x, y } on one map) within r (default MERGE) of each other
local function close(a, b, r)
	r = r or MERGE
	return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= r * r
end

local function near(a, b, r) return a.map == b.map and close(a, b, r) end

-- yards from the player at px, py to place r on a map of w by h yards, and how far north
-- and west it lies
local function yardsTo(r, px, py, w, h)
	local north, west = (py - r.y) * h, (px - r.x) * w
	return math.sqrt(north * north + west * west), north, west
end

-- Whether this toon may send a report to the leader now. Checked again at send time.
local function shareTarget()
	if not HB.db.nodeShare then return nil end
	if not IsInGroup() or IsInRaid() then return nil end
	if not HB.IsTeamName(HB.UnitIdent("player")) or HB.IAmLeader() then return nil end
	local leader = HB.Leader()
	if not leader or not HB.InGroup(leader) then return nil end
	return leader
end

local function itemName(item) return item:match("|([^|]+)$") or "?" end

local function drain()
	local item = table.remove(queue, 1)
	if not item then draining = false return end
	local leader = shareTarget()
	if leader then
		local name = itemName(item)
		-- "sent" only once the game took it; being queued in Core is not a send
		HB.Whisper(leader, item,
			function() HB.debug("node: sending " .. name .. " to " .. leader .. " failed or was dropped") end,
			function() HB.debug("node: sent " .. name .. " to " .. leader) end,
			function() return HB.Norm(shareTarget() or "") == HB.Norm(leader) end)
	else
		HB.debug("node: dropped " .. itemName(item) .. ", no leader to send to now")
	end
	C_Timer.After(1, drain)
end

local function report(src, name, kind, mapID, x, y)
	if not shareTarget() then return end
	local t = now()
	local obs = { map = mapID, x = x, y = y }
	for i = #recent, 1, -1 do
		local r = recent[i]
		if t - r.t > DEDUPE then
			table.remove(recent, i)
		elseif r.name == name and r.src == src and near(r, obs) then
			HB.debug("node: " .. name .. " here was already queued within a minute")
			return
		end
	end
	recent[#recent + 1] = { name = name, src = src, map = mapID, x = x, y = y, t = t }
	local msg = string.format("N|%s|%d|%d|%d|%s|%d|%s", kind, mapID,
		math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5), src, t, name)
	queue[#queue + 1] = msg
	HB.debug(string.format("node: queued %s at %.3f, %.3f (map %d)", name, x, y, mapID))
	while #queue > MAX_QUEUE do table.remove(queue, 1) end
	if not draining then
		draining = true
		drain()
	end
	return true
end

local function clearNodeQueue() wipe(queue) end

-- hover: the game's minimap tooltip, while the player's own cursor is on it
local function stripEscapes(s)
	return (s:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- debug lines for minimap hovers that were dropped: each reason at most every 5
-- seconds (the details after it do not count as a new reason)
local lastWhy = {}
local function why(reason, detail)
	if lastWhy[reason] and GetTime() - lastWhy[reason] < 5 then return end
	lastWhy[reason] = GetTime()
	HB.debug("minimap hover: " .. reason .. (detail or ""))
end

-- WoW Forever puts a marker before each name ("▾ Silverleaf"); only these markers
-- and spaces are removed, so learned names keep every letter
local MARKERS = { "\226\150\190", "\226\150\188", "\226\150\184", "\226\150\186", "\226\128\162", "\194\183" }
local function cleanName(part)
	local n = HB.Trim(part)
	local again = true
	while again do
		again = false
		for _, m in ipairs(MARKERS) do
			if n:sub(1, #m) == m then
				n = n:sub(#m + 1):match("^%s*(.-)$")
				again = true
			end
		end
	end
	return n
end
HB.Test.NodeCleanName = cleanName

local function knownNames(line)
	local names = {}
	for part in stripEscapes(line):gmatch("[^\n]+") do
		local n = cleanName(part)
		local k = kindOf(n)
		if k then names[#names + 1] = { n, k } end
	end
	return names
end

-- The frame under the mouse: "ok", frame (nil is a real answer: the world), or nil
-- when this client cannot tell (no API, an error, or an odd answer).
local function mouseFocus()
	if type(GetMouseFoci) == "function" then
		local ok, t = pcall(GetMouseFoci)
		if ok and type(t) == "table" then return "ok", t[1] end
	end
end

-- the minimap itself, or a pin or button on it (up to five parents up)
local function onMinimapFrame(f)
	for _ = 1, 6 do
		if f == nil then return false end
		if f == Minimap then return true end
		if type(f) ~= "table" or type(f.GetParent) ~= "function" then return false end
		local ok, p = pcall(f.GetParent, f)
		if not ok then return false end
		f = p
	end
	return false
end

local function frameName(f)
	local ok, n = pcall(f.GetName, f)
	return ok and type(n) == "string" and n or "a frame"
end

-- A node hovered in the world: reported at the player's own position, and each
-- name at most every 30 seconds, so walking while hovering leaves no trail.
local WORLD_COOLDOWN = 30
local worldSent = {}
local function worldHover(names, label)
	if not shareTarget() then why("not sharing now (setting, group or leader)", label) return end
	local mapID, px, py = playerPos()
	if not mapID then why("no map position here", label) return end
	local t = GetTime()
	for _, e in ipairs(names) do
		if worldSent[e[1]] and t - worldSent[e[1]] < WORLD_COOLDOWN then
			why("hovered in the world again within 30 seconds", label)
		elseif report("w", e[1], e[2], mapID, px, py) then
			worldSent[e[1]] = t
		end
	end
end

local lastUnknown
-- The cursor's offset from the minimap centre, when it is on the visible minimap; nil
-- and a debug reason otherwise.
-- blizzard: minimap-frame
local function minimapOffset(fromMinimap, label)
	if not fromMinimap then
		local ok, visible = pcall(Minimap.IsVisible, Minimap)
		if not (ok and visible) then why("the minimap is hidden", label) return end
	end
	if not GetCursorPosition then why("no cursor position", label) return end
	local cx, cy = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local mx, my = Minimap:GetCenter()
	if not (cx and mx and scale and scale > 0) then why("no cursor or minimap position", label) return end
	local sx, sy = cx / scale - mx, cy / scale - my
	if not fromMinimap then
		local r = (Minimap:GetWidth() or 0) / 2
		if not onMap(sx, sy, r) then  -- a corner of the frame, outside a round map
			why("the cursor is outside the visible minimap", string.format(" (dx %d, dy %d, half width %d)", sx, sy, r) .. label)
			return
		end
	end
	return sx, sy
end

-- A minimap icon whose tooltip text the client keeps secret (owner opt-in,
-- nodeUnknown): reported as "?" with kind "u" at the hovered spot, nothing else.
local function unknownHover()
	local label = " (unknown icon)"
	-- always the visible round minimap under the cursor, whoever owns the tooltip
	local sx, sy = minimapOffset(false, label)
	if not sx then return end
	if not shareTarget() then why("not sharing now (setting, group or leader)", label) return end
	if lastUnknown and now() - lastUnknown < U_COOLDOWN then why("another ? within 15 seconds", label) return end
	local mapID, x, y = offsetToMap(sx, sy)
	if not mapID or x < 0 or x > 1 or y < 0 or y > 1 then why("no map position here", label) return end
	if report("h", "?", "u", mapID, x, y) then
		lastUnknown = now()  -- only once a report was queued
		HB.debug("node: unknown minimap icon reported")
	end
end

local function onTooltip()
	if not (GameTooltip and Minimap) then return end
	local owner = GameTooltip:GetOwner()
	-- upstream clients own the tooltip by the minimap; WoW Forever anchors it to
	-- UIParent, so that only counts while the cursor is really on the minimap
	local fromMinimap = owner == Minimap
	if not fromMinimap and owner ~= nil and owner ~= UIParent then return end
	local line = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
	if line == nil then return end
	if HB.secret(line) then
		-- never matched, cached, joined or sent: only whether it is secret is used.
		-- On the minimap (owner or frame under the mouse; without a focus API the
		-- world cannot be told apart, so nothing) it can be shared as "something here"
		local status, focus = mouseFocus()
		if not (fromMinimap or (status and onMinimapFrame(focus))) then return end
		if not HB.db.nodeUnknown then
			why("the minimap tooltip is secret on this client: hover nodes in the world instead")
			return
		end
		unknownHover()
		return
	end
	if type(line) ~= "string" then return end
	local names = knownNames(line)
	if #names == 0 then
		-- a UIParent tooltip without a node name is any other tooltip: say nothing
		if fromMinimap then why("no known herb or ore in ", "\"" .. stripEscapes(line):sub(1, 40) .. "\"") end
		return
	end
	local label = " (" .. names[1][1] .. ")"
	if not fromMinimap then
		-- the frame under the mouse, where the client can tell: a node in the world
		-- (reported where the player stands), the minimap or a pin on it, or neither
		local status, focus = mouseFocus()
		if status and (focus == nil or focus == WorldFrame) then worldHover(names, label) return end
		if status and not onMinimapFrame(focus) then
			why("the mouse is over another frame", " (" .. frameName(focus) .. ")" .. label)
			return
		end
		-- WoW Forever's Minimap:IsMouseOver() answers false even with the cursor on
		-- the minimap, so it is not asked: the visible round minimap under the cursor
		-- decides (the circle check)
	end
	local sx, sy = minimapOffset(fromMinimap, label)
	if not sx then return end
	if not shareTarget() then why("not sharing now (setting, group or leader)", label) return end
	local mapID, x, y = offsetToMap(sx, sy)
	if not mapID or x < 0 or x > 1 or y < 0 or y > 1 then why("no map position here", label) return end
	for _, e in ipairs(names) do report("h", e[1], e[2], mapID, x, y) end
end

-- ---------------------------------------------------------------- skill line
local SKILL_LINE = { h = { 182, "Herbalism" }, o = { 186, "Mining" } }   -- skill line ID, name if unreadable

-- name and rank (with bonuses) of this toon's gathering skill, rank 0 without it; nil
-- when the client gives no readable answer
local function mySkill(kind)
	local id, fallback = SKILL_LINE[kind][1], SKILL_LINE[kind][2]
	local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, id)   -- blizzard: node-skill
	if not ok or HB.secret(info) then return nil end
	if info == nil then return fallback, 0 end
	local rank, bonus, name = info.rank, info.modifier, info.name
	if HB.secret(rank) or HB.secret(bonus) or type(rank) ~= "number" then return nil end
	if HB.secret(name) or type(name) ~= "string" then name = fallback end
	return name, rank + (type(bonus) == "number" and bonus or 0)
end

-- the requirement in the game's difficulty colours: below it, then orange up to 25 above,
-- yellow to 50, green to 100, grey past that
local function skillText(name, kind)
	local skill, rank = mySkill(kind)
	if not skill then return nil end
	local need = SKILL[name]
	local over = rank - need
	local key = over < 0 and "impossible" or over < 25 and "verydifficult" or over < 50 and "difficult"
		or over < 100 and "standard" or "trivial"
	local c = QuestDifficultyColors[key]   -- blizzard: node-skill
	return HB.Style.ColorText(c.r, c.g, c.b, (over < 0 and "Requires " or "") .. skill .. " " .. need)
end

-- One line at the tooltip's end for the known nodes its title names. The tooltip's text
-- can change in place, so the line added last stays ours while it is still the last line
-- with our text: rewritten, or blanked and kept for the next node; after the tooltip was
-- cleared it is added again.
local added
local function skillLine()
	local want
	local owner = GameTooltip:GetOwner()
	local title = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
	if HB.db.nodeSkill and (owner == nil or owner == UIParent or owner == Minimap) and not HB.secret(title)
		and type(title) == "string" then
		local parts, names = {}, knownNames(title)
		for _, e in ipairs(names) do
			local text = SKILL[e[1]] and skillText(e[1], e[2])
			if text then parts[#parts + 1] = (#names > 1 and (e[1] .. ": ") or "") .. text end
		end
		want = parts[1] and table.concat(parts, ", ") or nil
	end
	local n = GameTooltip:NumLines()
	local last = n and n > 1 and _G["GameTooltipTextLeft" .. n]   -- blizzard: tooltip-style
	local lastText = last and last:GetText()
	if added and not HB.secret(lastText) and lastText == added then
		want = want or ""
		if want == added then return end
		last:SetText(want)
	elseif want then
		GameTooltip:AddLine(want)
	else
		added = nil
		return
	end
	added = want
	GameTooltip:Show()
end

-- an error in a tooltip hook would otherwise vanish without a trace
local function safeTooltip()
	local ok, err = pcall(onTooltip)
	if not ok then why("error ", tostring(err):sub(1, 120)) end
	ok, err = pcall(skillLine)
	if not ok then why("error ", tostring(err):sub(1, 120)) end
end

-- WoW Forever changes the shown minimap tooltip's text without calling SetText or
-- showing it again, so the shown tooltip is also read every 0.2 seconds; the same
-- text and owner is looked at again after a second at most
local lastRun, lastKey, lastKeyAt = 0, nil, 0
local function onTooltipUpdate()
	local t = GetTime()
	if t - lastRun < 0.2 then return end
	lastRun = t
	local line = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
	if line == nil then return end
	local key
	if HB.secret(line) then
		-- the text is never used: the owner and the cursor (in 8 px steps) only
		local cx, cy
		if GetCursorPosition then cx, cy = GetCursorPosition() end
		key = "secret|" .. tostring(GameTooltip:GetOwner()) .. "|" .. math.floor((cx or 0) / 8) .. "|" .. math.floor((cy or 0) / 8)
	elseif type(line) == "string" then
		key = line .. "|" .. tostring(GameTooltip:GetOwner())
	else
		return
	end
	if key == lastKey and t - lastKeyAt < 1 then return end
	lastKey, lastKeyAt = key, t
	safeTooltip()
end

-- ---------------------------------------------------------------- remembered places
-- Every herb or ore a team toon gathers, kept per map on each team toon in the group: a
-- gather proves a node grows there, a hover does not. Saved as
-- HaploBoxDB.gatherPlaces[mapID] = { { name, kind, x, y, count, t }, ... }.
local placeEpoch = 0   -- goes up when sharing stops, so whispers queued before are dropped
local refresh, refreshWorldMap

local function places()
	if type(HaploBoxDB.gatherPlaces) ~= "table" then HaploBoxDB.gatherPlaces = {} end
	return HaploBoxDB.gatherPlaces
end

local function validPlace(r)
	return type(r) == "table" and validName(r.name) and (r.kind == "h" or r.kind == "o")
		and type(r.x) == "number" and r.x >= 0 and r.x <= 1 and type(r.y) == "number" and r.y >= 0 and r.y <= 1
		and type(r.count) == "number" and r.count >= 1 and type(r.t) == "number"
end
local function validMap(id) return type(id) == "number" and id >= 1 and id <= 100000 and id % 1 == 0 end

-- drops the oldest place of one map, or of all of them
local function dropOldest(list)
	local oldest
	for i, r in ipairs(list) do if not oldest or r.t < list[oldest].t then oldest = i end end
	if oldest then table.remove(list, oldest) end
end
local function dropOldestOfAll(db)
	local from
	for id, list in pairs(db) do
		for _, r in ipairs(list) do if not from or r.t < from[2] then from = { id, r.t } end end
	end
	if from then dropOldest(db[from[1]]) end
end

local function countAll(db)
	local n = 0
	for _, list in pairs(db) do n = n + #list end
	return n
end

local function remember(name, kind, mapID, x, y)
	local db = places()
	local list = db[mapID] or {}
	db[mapID] = list
	local t, here = now(), { x = x, y = y }
	for _, r in ipairs(list) do
		if r.name == name and close(r, here) then
			r.count, r.t = r.count + 1, math.max(r.t, t)
			return
		end
	end
	list[#list + 1] = { name = name, kind = kind, x = x, y = y, count = 1, t = t }
	if #list > PLACES_MAP then dropOldest(list) end
	if countAll(db) > PLACES_ALL then dropOldestOfAll(db) end
end

-- the saved places as they may be, at most the caps
local function cleanPlaces()
	local db, clean = places(), {}
	for id, list in pairs(db) do
		if validMap(id) and type(list) == "table" then
			local keep = {}
			for _, r in ipairs(list) do if validPlace(r) then keep[#keep + 1] = r end end
			while #keep > PLACES_MAP do dropOldest(keep) end
			if keep[1] then clean[id] = keep end
		end
	end
	while countAll(clean) > PLACES_ALL do dropOldestOfAll(clean) end
	HaploBoxDB.gatherPlaces = clean
end

-- this toon's own gather: kept, and whispered to each team member in the group; each
-- whisper is checked again when it goes out
local function gathered(name, kind, mapID, x, y)
	if not HB.db.nodePlaces then return end
	remember(name, kind, mapID, x, y)
	refresh()
	refreshWorldMap()
	if not HB.IsTeamName(HB.UnitIdent("player")) then return end
	local epoch = placeEpoch
	local msg = string.format("Np|%s|%d|%d|%d|%s", kind, mapID, math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5), name)
	for _, to in ipairs(HB.TeamMembersInGroup("any")) do
		HB.Whisper(to, msg, nil, nil, function()
			return HB.db.nodePlaces and epoch == placeEpoch and HB.IsTeamName(HB.UnitIdent("player")) and HB.TeamMemberHere(to)
		end)
	end
end

local function onPlace(sender, msg)
	if not HB.db.nodePlaces or #msg > 120 or not HB.FromTeamHere(sender) then return end
	local kind, mapID, x, y, name = msg:match("^Np|([ho])|(%d+)|(%d+)|(%d+)|([^|\r\n]+)$")
	if not kind or not validName(name) then return end
	local known = kindOf(name)   -- a name this toon has not learned keeps the sender's kind
	if known and known ~= kind then return end
	mapID, x, y = tonumber(mapID), tonumber(x), tonumber(y)
	if not validMap(mapID) or x > 10000 or y > 10000 then return end
	remember(name, kind, mapID, x / 10000, y / 10000)
	refresh()
	refreshWorldMap()
end

function HB.ForgetNodePlaces()
	HaploBoxDB.gatherPlaces = {}
	refresh()
	refreshWorldMap()
end
function HB.Test.NodePlaces() return places() end

-- gather: the player's own Herb Gathering or Mining cast, matched by cast GUID
local GATHER = {}
local spellName = HB.SpellName
local function gatherKind(id)
	local n = id and spellName(id)
	if not n then return end
	if GATHER.h == nil then GATHER.h, GATHER.o = spellName(2366) or false, spellName(2575) or false end
	if n == GATHER.h then return "h" end
	if n == GATHER.o then return "o" end
end

local pendingCast
local function onCast(event, unit, a, b, c)
	if unit ~= "player" then return end
	if event == "UNIT_SPELLCAST_SENT" then
		local target, guid, id = a, b, c
		local kind = gatherKind(id)
		pendingCast = (kind and validName(target) and guid) and { guid = guid, name = target, kind = kind } or nil
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local guid = a
		local p = pendingCast
		if not p or p.guid ~= guid then return end
		pendingCast = nil
		local names = learned()
		if not KNOWN[p.name] and not names[p.name] then
			local count = 0
			for _ in pairs(names) do count = count + 1 end
			if count < MAX_NAMES then names[p.name] = p.kind end
		end
		local mapID, x, y = playerPos()
		if mapID then
			report("g", p.name, p.kind, mapID, x, y)
			gathered(p.name, p.kind, mapID, x, y)
		end
	elseif pendingCast and a == pendingCast.guid then  -- failed or interrupted
		pendingCast = nil
	end
end

-- ---------------------------------------------------------------- leader: markers
local markers, tombs = {}, {}
local pins, placePins = {}, {}

local function prune()
	local t, limit = now(), expirySeconds()
	for i = #markers, 1, -1 do
		local m = markers[i]
		if t - m.t > (m.kind == "u" and math.min(limit, U_EXPIRY) or limit) then table.remove(markers, i) end
	end
	for i = #tombs, 1, -1 do if t - tombs[i].t > limit then table.remove(tombs, i) end end
	table.sort(markers, function(p, q) return p.t > q.t end)
	while #markers > MAX_MARKERS do table.remove(markers) end
	table.sort(tombs, function(p, q) return p.t > q.t end)
	while #tombs > MAX_TOMBS do table.remove(tombs) end
end

local function onNodeReport(sender, msg)
	-- kept while hidden too, so a gather seen meanwhile still removes its marker
	local function drop(reason) HB.debug("node report from " .. sender .. " ignored: " .. reason) end
	if #msg > 120 then drop("too long") return end
	if not HB.IAmLeader() then drop("I am not the leader") return end
	if not HB.InGroup(sender) then drop("not in my group") return end
	local kind, mapID, x, y, src, t, name = msg:match("^N|([hou])|(%d+)|(%d+)|(%d+)|([hgw])|(%d+)|([^|\r\n]+)$")
	if not kind or not validName(name) then HB.debug("node report from " .. sender .. " ignored: bad format") return end
	-- an unknown icon is only ever "?", seen on the minimap: never named, never gathered
	if (kind == "u") ~= (name == "?") or (kind == "u" and src ~= "h") then drop("bad unknown report") return end
	mapID, x, y, t = tonumber(mapID), tonumber(x), tonumber(y), tonumber(t)
	if mapID < 1 or mapID > 100000 or x > 10000 or y > 10000 then drop("bad map or position") return end
	local age = now() - t
	if age > (kind == "u" and math.min(expirySeconds(), U_EXPIRY) or expirySeconds()) or age < -FUTURE_SKEW then
		drop("too old or in the future (age " .. age .. " s)")
		return
	end
	local obs = { map = mapID, x = x / 10000, y = y / 10000, name = name, kind = kind, t = t, by = sender, src = src }
	if src == "g" then
		for i = #markers, 1, -1 do
			local m = markers[i]
			if ((m.name == name and near(m, obs)) or (m.kind == "u" and near(m, obs, U_MERGE))) and m.t <= t then
				table.remove(markers, i)
			end
		end
		local merged = false
		for _, tb in ipairs(tombs) do
			if tb.name == name and near(tb, obs) then tb.t = math.max(tb.t, t) merged = true end
		end
		if not merged then tombs[#tombs + 1] = obs end
		HB.debug("node: " .. name .. " gathered by " .. sender)
	elseif kind == "u" then
		for _, tb in ipairs(tombs) do
			if near(tb, obs, U_MERGE) and tb.t >= t then drop("? was gathered after this sighting") return end
		end
		local merged = false
		for _, m in ipairs(markers) do
			if near(m, obs, U_MERGE) then
				if m.kind ~= "u" then HB.debug("node: ? from " .. sender .. ": " .. m.name .. " is known there") return end
				if t > m.t then m.t, m.by = t, sender end
				merged = true
			end
		end
		if not merged then markers[#markers + 1] = obs end
		prune()
		-- at most a few "?" at once: the newest stay (prune sorted newest first)
		local count = 0
		for i = 1, #markers do
			if markers[i] and markers[i].kind == "u" then count = count + 1 end
		end
		for i = #markers, 1, -1 do
			if count <= U_MAX then break end
			if markers[i].kind == "u" then table.remove(markers, i) count = count - 1 end
		end
		HB.debug("node: ? from " .. sender .. (merged and " merged" or " stored") .. " (" .. #markers .. " markers)")
		refresh()
		return
	else
		for _, tb in ipairs(tombs) do
			if tb.name == name and near(tb, obs) and tb.t >= t then  -- gathered after this was seen
				drop(name .. " was gathered after this sighting")
				return
			end
		end
		-- an accepted named sighting replaces an unknown one there
		for i = #markers, 1, -1 do
			if markers[i].kind == "u" and near(markers[i], obs, U_MERGE) then table.remove(markers, i) end
		end
		local merged = false
		for _, m in ipairs(markers) do
			if m.name == name and near(m, obs) then
				if t > m.t then m.t, m.by = t, sender end
				-- an exact sighting makes it exact, with its own place; a later rough
				-- one only refreshes the age and keeps the exact place
				if src ~= "w" and m.src == "w" then m.x, m.y = obs.x, obs.y end
				if src ~= "w" then m.src = src end
				merged = true
			end
		end
		if not merged then markers[#markers + 1] = obs end
		prune()
		HB.debug("node: " .. name .. " from " .. sender .. (merged and " merged" or " stored") .. " (" .. #markers .. " markers)")
		refresh()
		return
	end
	prune()
	refresh()
end

function HB.Test.NodeMarkers() return markers end
local function clearMarkers() wipe(markers) wipe(tombs) refresh() end

local function shown(m)
	if m.kind == "u" then return HB.db.nodeUnknownShow end
	if m.kind == "h" then return HB.db.nodeHerbs end
	return HB.db.nodeOre
end

local function pinTooltip(pin)
	local m = pin.marker
	if not m or not GameTooltip then return end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	local mins = math.max(0, math.floor((now() - m.t) / 60))
	local who = HB.ShortName(m.by)
	if m.kind == "u" then
		GameTooltip:SetText("? something on the minimap")
		GameTooltip:AddLine("seen by " .. who .. " " .. (mins == 0 and "just now" or (mins .. " min ago"))
			.. ": a herb, ore, chest...? May be gone", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
		return
	end
	GameTooltip:SetText(m.name)
	GameTooltip:AddLine("seen by " .. who .. " "
		.. (mins == 0 and "just now" or (mins .. " min ago")) .. ", may be gone", 0.8, 0.8, 0.8)
	if m.src == "w" then
		GameTooltip:AddLine("near here: where " .. who .. " stood, not the node itself", 0.8, 0.8, 0.8)
	end
	GameTooltip:Show()
end

local function placeTooltip(p)
	local r = p.place
	if not r or not GameTooltip then return end
	GameTooltip:SetOwner(p, "ANCHOR_RIGHT")
	GameTooltip:SetText(r.name)
	GameTooltip:AddLine("gathered here " .. r.count .. (r.count == 1 and " time" or " times") .. ", last "
		.. date("%Y-%m-%d", r.t), 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

local function pinFrom(pool, i, size, tip)
	if pool[i] then return pool[i] end
	local p = CreateFrame("Frame", nil, Minimap)
	p:SetSize(size, size)
	p.icon = HB.Style.Unsnapped(p:CreateTexture(nil, "OVERLAY"))   -- moves smoothly with the minimap
	p.icon:SetAllPoints()
	p:EnableMouse(true)
	p:SetScript("OnEnter", tip)
	p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pool[i] = p
	return p
end
local function pin(i) return pinFrom(pins, i, 12, pinTooltip) end
local function placePin(i)
	local p = pinFrom(placePins, i, 9, placeTooltip)
	p:SetAlpha(0.6)
	return p
end

local function kindShown(kind) return (kind == "h" and HB.db.nodeHerbs) or (kind == "o" and HB.db.nodeOre) end

-- a live marker drawn for the same node
local function underMarker(r, mapID)
	if not HB.db.nodeShow then return false end
	for _, m in ipairs(markers) do
		if m.map == mapID and m.name == r.name and shown(m) and close(m, r) then
			return true
		end
	end
	return false
end

-- one pin per place or marker in the minimap circle
local function place(p, sx, sy, mapPos)
	p.mapPos = mapPos
	p:ClearAllPoints()
	p:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
	p:EnableMouse(not (HB.MinimapClickThrough and HB.MinimapClickThrough()))   -- the gatherer map is click-through
	p:Show()
end

local ICON = { h = "Interface\\Icons\\INV_Misc_Flower_02", o = "Interface\\Icons\\INV_Ore_Copper_01",
	u = "Interface\\Icons\\INV_Misc_QuestionMark" }

local updater  -- made in OnEnable
local elapsed = 0

function refresh()
	prune()
	local used = 0
	local leading = HB.IAmLeader() and #markers > 0
	local here = HB.db.nodePlaces and next(places()) ~= nil
	local snap = Minimap and (leading or here) and snapshot()   -- blizzard: minimap-frame
	if snap and leading then
		-- the leader went to look: a "?" within 25 yards is gone (also while hidden)
		for i = #markers, 1, -1 do
			local m = markers[i]
			if m.kind == "u" and m.map == snap.map then
				if yardsTo(m, snap.px, snap.py, snap.w, snap.h) <= U_ARRIVE then table.remove(markers, i) end
			end
		end
	end
	if snap and HB.db.nodeShow then
		local radius = snap.radius
		for _, m in ipairs(markers) do
			if shown(m) then
				local sx, sy = mapToOffset(m.map, m.x, m.y, snap)
				if sx and onMap(sx, sy, radius) then
					used = used + 1
					local p = pin(used)
					p.marker = m
					p.icon:SetTexture(ICON[m.kind])
					place(p, sx, sy, { map = m.map, x = m.x, y = m.y })
				end
			end
		end
	end
	local usedPlaces, list = 0, snap and HB.db.nodePlaces and places()[snap.map]
	for _, r in ipairs(list or {}) do
		if kindShown(r.kind) and not underMarker(r, snap.map) then
			local sx, sy = mapToOffset(snap.map, r.x, r.y, snap)
			if sx and onMap(sx, sy, snap.radius) then
				usedPlaces = usedPlaces + 1
				local p = placePin(usedPlaces)
				p.place = r
				p.icon:SetTexture(ICON[r.kind])
				place(p, sx, sy, { map = snap.map, x = r.x, y = r.y })
			end
		end
	end
	for i = used + 1, #pins do pins[i]:Hide() pins[i].marker, pins[i].mapPos = nil, nil end
	for i = usedPlaces + 1, #placePins do placePins[i]:Hide() placePins[i].place, placePins[i].mapPos = nil, nil end
	updater:SetShown(#markers > 0 or (type(list) == "table" and list[1] ~= nil))
end

-- ---------------------------------------------------------------- world map
local MAP_TEMPLATE = "HaploBoxNodeMapPinTemplate"   -- Nodes.xml
local MAP_PLACES = 300   -- pins on one map at most
local mapProvider, onWorldMap, mapDrawn = nil, nil, {}

local function hideOwnTip(f) if GameTooltip and GameTooltip:GetOwner() == f then GameTooltip:Hide() end end

-- the pin's hover, which the map canvas calls for a pin with mouse motion on; clicks reach
-- the map. The level sets it above the zone's explored-area art, as the quest pins.
HaploBoxNodeMapPinMixin = {
	OnMouseEnter = placeTooltip,
	OnMouseLeave = hideOwnTip,
	OnLoad = function(self) self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI") end,
}

-- blizzard: map-canvas-pins
local function makeMapProvider()
	local p = CreateFromMixins(MapCanvasDataProviderMixin)
	function p:RemoveAllData()
		for _, f in ipairs(mapDrawn) do hideOwnTip(f) end
		mapDrawn = {}
		local map = self:GetMap()
		if map then map:RemoveAllPinsByTemplate(MAP_TEMPLATE) end
	end
	function p:RefreshAllData()
		self:RemoveAllData()
		local map = self:GetMap()
		local id = map and map:GetMapID()
		for _, r in ipairs(id and places()[id] or {}) do
			if #mapDrawn >= MAP_PLACES then return end
			if kindShown(r.kind) then
				local f = map:AcquirePin(MAP_TEMPLATE)
				f.place = r
				f.icon:SetTexture(ICON[r.kind])
				f:SetPosition(r.x, r.y)
				mapDrawn[#mapDrawn + 1] = f
			end
		end
	end
	return p
end

-- the provider is on the world map while both switches are on; the map loads on demand,
-- so it is added once the map is there
local function placeMapProvider()
	local want = HB.db.nodePlaces and HB.db.nodePlacesMap and HB.WorldMapCanvas() or nil
	if onWorldMap and onWorldMap ~= want then
		onWorldMap:RemoveDataProvider(mapProvider)
		onWorldMap = nil
	end
	if want and not onWorldMap then
		mapProvider = mapProvider or makeMapProvider()
		want:AddDataProvider(mapProvider)
		onWorldMap = want
		mapProvider:RefreshAllData()   -- adding a provider does not draw it
	end
end

function refreshWorldMap()
	if onWorldMap and onWorldMap:IsShown() then mapProvider:RefreshAllData() end
end

-- ---------------------------------------------------------------- sparkles
-- The herb or ore in front of the toon is the game's soft-interact target. While these
-- CVars hold, the game gives that object an interact nameplate, and the sparkle sits on
-- it. They are set as temporary values, which the game never saves and clears or
-- replaces at every UI load (Blizzard_Gamepad's input mode setup).
-- blizzard: soft-interact-sparkle
local SPARKLE_CVARS = { SoftTargetInteract = "3", SoftTargetIconGameObject = "1" }
local SPARKLE_TINT = { h = { 0.45, 1, 0.45 }, o = { 1, 0.82, 0.35 } }
local STAR_SPOTS = { { -9, 3 }, { 9, -3 }, { 0, 11 } }
local heldCVars = {}   -- name -> its value before ours, while our temporary value is on
local platesShown = {}   -- nameplate tokens the game shows now
local sparkle, probe

-- The gamepad mode keeps temporary values of its own in these CVars, so none are held
-- then; its values give objects their interact plates too.
-- blizzard: soft-interact-sparkle
local function gamepadMode()
	local types = Enum and Enum.InputDeviceInterfaceType
	local style = C_InputInterfaceStyle and HB.Call(C_InputInterfaceStyle.GetCurrentStyle)
	return types ~= nil and style ~= nil and style == types.Gamepad
end

-- blizzard: soft-interact-sparkle
local function holdCVars()
	if not HB.db.nodeSparkles or gamepadMode() then return end
	for name, want in pairs(SPARKLE_CVARS) do
		local was = heldCVars[name] == nil and C_CVar.GetCVar(name)
		if was then
			heldCVars[name] = was
			C_CVar.SetTempCVar(name, want)
		end
	end
end

-- Only a value still ours goes; what lay under it comes back, the gamepad mode's
-- temporary value included.
-- blizzard: soft-interact-sparkle
local function giveBackCVars()
	for name, was in pairs(heldCVars) do
		if C_CVar.GetCVar(name) == SPARKLE_CVARS[name] then
			C_CVar.RemoveTempCVar(name)
			if C_CVar.GetCVar(name) ~= was then C_CVar.SetTempCVar(name, was) end
		end
	end
	heldCVars = {}
end

local function makeSparkle()
	sparkle = CreateFrame("Frame", nil, UIParent)
	sparkle:SetSize(40, 40)
	sparkle:Hide()
	sparkle.stars = {}
	for i, at in ipairs(STAR_SPOTS) do
		local t = sparkle:CreateTexture(nil, "OVERLAY")
		t:SetTexture("Interface\\Cooldown\\star4")
		t:SetBlendMode("ADD")
		t:SetPoint("CENTER", sparkle, "CENTER", at[1], at[2])
		sparkle.stars[i] = t
	end
	probe = sparkle:CreateTexture()
	probe:Hide()
	local clock = 0
	sparkle:SetScript("OnUpdate", function(_, dt)
		clock = clock + (dt or 0)
		for i, t in ipairs(sparkle.stars) do
			local phase = (clock * 1.5 + i / #STAR_SPOTS) % 1
			t:SetAlpha(math.sin(phase * math.pi))
			t:SetSize(12 + 14 * phase, 12 + 14 * phase)
		end
	end)
end

-- the shown plate whose unit is the soft-interact object; a secret answer is not it
-- blizzard: soft-interact-sparkle
local function softObject()
	for token in pairs(platesShown) do
		if HB.Call(UnitIsUnit, token, "softinteract") == true and HB.Call(UnitIsGameObject, token) == true then
			return token
		end
	end
end

local function pathKind(v)
	if type(v) ~= "string" or HB.secret(v) then return nil end
	v = v:lower()
	if v:find("herb", 1, true) then return "h" end
	if v:find("mine", 1, true) or v:find("mining", 1, true) then return "o" end
end

-- what the game's interact icon for the object shows, else its name
-- blizzard: soft-interact-sparkle
local function objectKind(token)
	if HB.Call(SetUnitCursorTexture, probe, token, nil, true, true) == true then
		local kind = pathKind(probe:GetTexture()) or pathKind(probe:GetAtlas())
		if kind then return kind end
	end
	local name = HB.Call(GetUnitName, token, false)
	return type(name) == "string" and kindOf(name) or nil
end

-- blizzard: soft-interact-sparkle
local function updateSparkle()
	if not (HB.db.nodeSparkles or sparkle) then return end
	if not sparkle then makeSparkle() end
	local token = HB.db.nodeSparkles and softObject()
	local kind = token and objectKind(token)
	local plate = kind and kindShown(kind) and HB.Call(C_NamePlate.GetNamePlateForUnit, token)
	if not (plate and HB.Skins.AnchorSafe(plate)) then
		sparkle:Hide()
		return
	end
	for _, t in ipairs(sparkle.stars) do t:SetVertexColor(unpack(SPARKLE_TINT[kind])) end
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "CENTER", 0, 0)
	sparkle:Show()
end

function HB.Test.NodeSparkle() return sparkle end

-- ---------------------------------------------------------------- compass bar
local COMPASS_W, COMPASS_H = 400, 24
local COMPASS_RANGE = 500   -- yards
local COMPASS_MAX = 12   -- places on the bar at most, the nearest
local COMPASS_VIEW = math.pi / 2   -- the turn from the middle to either end
local COMPASS_FAR = 0.35   -- a place's alpha at the range's edge
local COMPASS_TICK = 0.05
local compass

-- x from the middle for a turn; counter-clockwise (left) is negative
local function compassX(turn) return -turn / COMPASS_VIEW * COMPASS_W / 2 end

local function putOnCompass(region, turn)
	if math.abs(turn) > COMPASS_VIEW then
		region:Hide()
		return
	end
	region:ClearAllPoints()
	region:SetPoint("CENTER", compass, "CENTER", compassX(turn), 0)
	region:Show()
end

-- An unreadable position or facing leaves the bar invisible but running, so it shows
-- again as soon as they can be read.
local function drawCompass()
	local map, px, py, w, h = MM.PlayerPos()
	local facing = map and MM.Facing()
	if not facing then
		compass:SetAlpha(0)
		return
	end
	compass:SetAlpha(1)
	for _, m in ipairs(compass.marks) do
		putOnCompass(m, MM.TurnTo(0, 0, math.cos(m.bearing), math.sin(m.bearing), facing))
	end
	local inRange = {}
	for _, r in ipairs(places()[map] or {}) do
		if kindShown(r.kind) then
			local d, north, west = yardsTo(r, px, py, w, h)
			if d <= COMPASS_RANGE then inRange[#inRange + 1] = { kind = r.kind, d = d, north = north, west = west } end
		end
	end
	table.sort(inRange, function(a, b) return a.d < b.d end)
	for i = 1, math.max(COMPASS_MAX, #compass.icons) do
		local p, t = i <= COMPASS_MAX and inRange[i], compass.icons[i]
		if p then
			if not t then
				t = compass:CreateTexture(nil, "ARTWORK")
				t:SetSize(14, 14)
				compass.icons[i] = t
			end
			t:SetTexture(ICON[p.kind])
			t:SetAlpha(1 - (1 - COMPASS_FAR) * p.d / COMPASS_RANGE)
			putOnCompass(t, MM.TurnTo(0, 0, p.north, p.west, facing))
		elseif t then
			t:Hide()
		end
	end
end

local function buildCompass()
	compass = CreateFrame("Frame", "HaploBoxNodeCompass", UIParent)
	compass.posKey, compass.defaultPoint = "nodeCompassPos", { "TOP", 0, -8 }
	compass:SetSize(COMPASS_W, COMPASS_H)
	compass:SetFrameStrata("MEDIUM")
	compass:EnableMouse(false)
	local bg = compass:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.5)
	HB.Style.Border(compass, nil, "border")
	compass.marks, compass.icons = {}, {}
	for k = 0, 7 do
		local m
		if k % 2 == 0 then
			m = HB.Style.Text(compass, 12, k == 0 and "gold" or nil)
			m:SetText(({ "N", "W", "S", "E" })[k / 2 + 1])
		else
			m = compass:CreateTexture(nil, "ARTWORK")
			m:SetColorTexture(1, 1, 1, 0.5)
			m:SetSize(1, 6)
		end
		m.bearing = k * math.pi / 4
		compass.marks[#compass.marks + 1] = m
	end
	local since = 0
	compass:SetScript("OnUpdate", function(_, dt)
		since = since + (dt or 0)
		if since < COMPASS_TICK then return end
		since = 0
		drawCompass()
	end)
	compass:Hide()
	HB.Unlock.PlaceWindow(compass)
	HB.Unlock.Register("nodecompass", HB.Unlock.CornerElement("Compass bar", "nodeCompassPos", function() return compass end, {
		apply = function()
			HB.Unlock.PlaceWindow(compass)
			if compass:IsShown() then drawCompass() end
		end,
	}))
end

local function placeCompass()
	compass:SetShown(HB.db.nodeCompass == true)
	if compass:IsShown() then drawCompass() end
end

function HB.Test.NodeCompass() return compass end

-- ---------------------------------------------------------------- next-node arrow
local ARROW_TICK = 0.1
local ARROW_REGROW = 10 * 60   -- seconds a place the team gathered is left out
local nodeArrow, arrowTicker

-- The nearest remembered place on the player's map this toon can gather: its skill read
-- once per kind; an unreadable skill leaves that kind out until it can be read.
local function arrowTarget(map, px, py, w, h)
	local rank, best, bestD = {}, nil, nil
	local cutoff = now() - ARROW_REGROW
	for _, r in ipairs(places()[map] or {}) do
		if kindShown(r.kind) and (r.t or 0) <= cutoff then
			if rank[r.kind] == nil then
				local _, have = mySkill(r.kind)
				rank[r.kind] = have or false
			end
			local have = rank[r.kind]
			if have and have > 0 and have >= (SKILL[r.name] or 0) then
				local d, north, west = yardsTo(r, px, py, w, h)
				if not bestD or d < bestD then best, bestD = { r = r, north = north, west = west }, d end
			end
		end
	end
	return best, bestD
end

local function updateArrow()
	local map, px, py, w, h = MM.PlayerPos()
	local target, yards
	if map then target, yards = arrowTarget(map, px, py, w, h) end
	if not target then
		nodeArrow:Hide()
		return
	end
	if not nodeArrow:IsShown() then
		nodeArrow:Show()
		HB.Unlock.PlaceWindow(nodeArrow)
	end
	local facing = MM.Facing()
	nodeArrow.where:SetText(target.r.name)
	HB.UI.PaintArrow(nodeArrow, yards, facing and MM.TurnTo(0, 0, target.north, target.west, facing), true)
end

-- the ticker runs while the switch is on, shown or not, so a place that becomes a target
-- needs no event
local function placeArrow()
	if HB.db.nodeArrow then
		if not arrowTicker then arrowTicker = C_Timer.NewTicker(ARROW_TICK, updateArrow) end
		updateArrow()
	else
		if arrowTicker then arrowTicker:Cancel() end
		arrowTicker = nil
		nodeArrow:Hide()
	end
end

function HB.Test.NodeArrow() return nodeArrow, arrowTicker end

local function shownOf(pool)
	local out = {}
	for _, p in ipairs(pool) do if p:IsShown() then out[#out + 1] = p end end
	return out
end
function HB.Test.NodePinsShown() return shownOf(pins) end
function HB.Test.NodePlacePinsShown() return shownOf(placePins) end
HB.Test.NodePlaceTooltip = placeTooltip
HB.Test.NodePinTooltip = pinTooltip
function HB.Test.NodePinsUpdater() return updater end

local function nodesCommand(rest)
	if (rest or ""):lower() == "clear" then
		clearMarkers()
		HB.print("gathering markers cleared")
		return
	end
	prune()
	HB.print(countAll(places()) .. " remembered gathering places, " .. #markers .. " gathering markers from the team. Sharing on this toon: "
		.. (HB.db.nodeShare and "on" or "off") .. ", showing: " .. (HB.db.nodeShow and "on" or "off")
		.. ". /hb nodes clear removes them. Not yet checked in the game.")
end

-- ---------------------------------------------------------------- finder switch
-- While the toon travels with both finders, the minimap tracking swaps between them every
-- FINDER_EVERY seconds. Each swap casts the finder (a global cooldown), so it waits in
-- combat, indoors, while standing, on a taxi, dead or casting.
local FINDER = { 2383, 2580 }   -- Find Herbs, Find Minerals
local FINDER_EVERY = 5
local finderTicker

-- the tracking indexes of the two finders and which of them (1, 2) is on; nil without both
-- blizzard: finder-switch
local function finders()
	local count = HB.Readable(HB.Call(HB.ReadField(C_Minimap, "GetNumTrackingTypes", "function")), "number")
	local info = HB.ReadField(C_Minimap, "GetTrackingInfo", "function")
	if not (count and info) then return nil end
	local at, active = {}, nil
	for i = 1, count do
		local t = HB.Readable(HB.Call(info, i), "table")
		local spell = HB.ReadField(t, "spellID", "number")
		for k, id in ipairs(FINDER) do
			if spell == id then
				at[k] = i
				if HB.ReadField(t, "active", "boolean") then active = k end
			end
		end
	end
	if not (at[1] and at[2]) then return nil end
	return at, active
end

-- a cast or channel under way; its name may be secret, so only its presence is read
local function casting(fn)
	local ok, name = pcall(fn, "player")
	return not ok or type(name) ~= "nil"
end

-- true when a swap must wait; a state the client does not give counts as waiting
local function finderWaits()
	local speed = HB.Read("number", GetUnitSpeed, "player")
	return InCombatLockdown() or HB.Read("boolean", UnitAffectingCombat, "player") ~= false
		or HB.Read("boolean", IsIndoors) ~= false or not (speed and speed > 0)
		or HB.Read("boolean", UnitOnTaxi, "player") ~= false or HB.Read("boolean", UnitIsDeadOrGhost, "player") ~= false
		or casting(UnitCastingInfo) or casting(UnitChannelInfo)
end

local function switchFinder()
	if not HB.db.nodeFinderSwitch or finderWaits() then return end
	local at, active = finders()
	local set = HB.ReadField(C_Minimap, "SetTracking", "function")
	if at and set then HB.Call(set, at[active == 1 and 2 or 1], true) end
end

local function placeFinder()
	if HB.db.nodeFinderSwitch and not finderTicker then
		finderTicker = C_Timer.NewTicker(FINDER_EVERY, switchFinder)
	elseif not HB.db.nodeFinderSwitch and finderTicker then
		finderTicker:Cancel()
		finderTicker = nil
	end
end

function M:OnEnable()
	buildCompass()
	nodeArrow = HB.UI.Arrow("HaploBoxNodeArrow", "nodeArrowPos", -200, "nodearrow", "Next node arrow")   -- under the guide arrow
	self:RegisterCallback("SettingChanged", function(key, value, switching)
		if key == "nodeShare" and not value then clearNodeQueue() end
		if key == "nodePlaces" and not value then placeEpoch = placeEpoch + 1 end
		if key == "nodeSparkles" then
			if value then holdCVars() else giveBackCVars() end
		end
		if key:match("^node") and not switching then
			HB.RefreshNodePins()
			placeMapProvider()
			refreshWorldMap()
			updateSparkle()
			placeCompass()
			placeArrow()
			placeFinder()
		end
	end)
	placeFinder()
	-- blizzard: soft-interact-sparkle
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(token)
		platesShown[token] = true
		updateSparkle()
	end)
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(token)
		platesShown[token] = nil
		updateSparkle()
	end)
	self:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED", updateSparkle)
	-- after the game's own setup of these CVars at VARIABLES_LOADED
	self:RegisterEvent("PLAYER_LOGIN", holdCVars)
	-- an input mode change hands the CVars to the game's own transition; held again on
	-- the next frame, after its handlers
	self:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION", function()
		heldCVars = {}
		C_Timer.After(0, holdCVars)
	end)
	self:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then placeMapProvider() end end)
	self:RegisterComm("N", onNodeReport)
	self:RegisterComm("Np", onPlace)
	cleanPlaces()
	self:RegisterSlash("nodes", nodesCommand, "[clear] - gathering nodes the followers found (not yet checked in the game)")
	for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED_QUIET" }) do
		self:RegisterEvent(e, function(...) onCast(e, ...) end)
	end
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE" }) do
		self:RegisterEvent(e, function() refresh() end)
	end
	updater = CreateFrame("Frame")
	updater:Hide()
	updater:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + (dt or 0)
		if elapsed < 0.1 then
			MM.Follow(pins)
			MM.Follow(placePins)
			return
		end
		elapsed = 0
		refresh()
	end)
	if GameTooltip then
		pcall(GameTooltip.HookScript, GameTooltip, "OnShow", safeTooltip)
		pcall(GameTooltip.HookScript, GameTooltip, "OnUpdate", onTooltipUpdate)
		pcall(hooksecurefunc, GameTooltip, "SetText", safeTooltip)
	end
	HB.RefreshNodePins, HB.ClearNodeMarkers = refresh, clearMarkers
	self:RegisterCallback("ProfileChanged", function()
		refresh()
		placeMapProvider()
		refreshWorldMap()
		updateSparkle()
		HB.Unlock.PlaceWindow(compass)
		placeCompass()
		HB.Unlock.PlaceWindow(nodeArrow)
		placeArrow()
	end)
	placeMapProvider()
	placeCompass()
	placeArrow()
end
