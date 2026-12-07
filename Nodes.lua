-- Gathering nodes found by followers, shown on the leader's minimap (#5).
-- Not yet checked in the game: the minimap tooltip text, the zoom table and the
-- position maths are all "verify" items in docs/design-notes.md.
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
	default = false,
	defaults = {
		nodeShare = true,   -- followers: send gathering nodes I hover or gather to the leader
		nodeUnknown = false,  -- followers: also share minimap icons whose tooltip the client keeps secret, as "?"
		nodeUnknownShow = true,   -- leader: show those "?" markers
		nodeShow = true,   -- leader: show the team's gathering nodes on the minimap
		nodeHerbs = true,   -- leader: herbs among them
		nodeOre = true,   -- leader: ore among them
		nodeExpiry = "10",   -- leader: minutes a marker stays
	},
	options = {
		nodes = {
			{ "nodeShare", "toggle", "Send herbs and ore I hover on the minimap or gather to the leader", who = "followers",
				help = "Only what you yourself hover or gather. Not yet checked in the game." },
			{ "nodeUnknown", "toggle", "Also send minimap icons whose name the game hides, as \"?\"", who = "followers",
				help = "WoW Forever hides the name of minimap nodes from addons. This sends only where you hovered such an icon (a herb, ore, a chest...), never what it is. Off by default." },
			{ "nodeShow", "toggle", "Show the team's herbs and ore on my minimap", who = "leader" },
			{ "nodeUnknownShow", "toggle", "Unknown \"?\" icons", who = "leader" },
			{ "nodeHerbs", "toggle", "Herbs", who = "leader" },
			{ "nodeOre", "toggle", "Ore", who = "leader" },
			{ "nodeExpiry", "cycle", "Markers last", choices = { "5", "10", "20", "30" },
				text = { ["5"] = "5 min", ["10"] = "10 min", ["20"] = "20 min", ["30"] = "30 min" }, who = "leader" },
			{ "clearNodes", "action", "Clear the markers", run = function() HB.ClearNodeMarkers() end },
		},
	},
})

local MERGE = 0.003      -- map units: reports this close together are the same node
-- "?" markers (owner limits after seeing them in the game): wider merge, short life,
-- at most a few, gone when the leader gets there, and one per follower per 15 s
local U_MERGE, U_EXPIRY, U_MAX, U_ARRIVE, U_COOLDOWN = MERGE * 4, 120, 3, 25, 15
local MAX_MARKERS, MAX_TOMBS, MAX_QUEUE, MAX_NAMES = 100, 100, 10, 200
local FUTURE_SKEW = 60   -- seconds a report's time may lie ahead of ours
local DEDUPE = 60        -- seconds before the same observation is sent again

-- Minimap diameter in yards per zoom level (as in HereBeDragons). verify on Forever.
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

-- English Classic Era node names; more are learned from the player's own gathering.
local KNOWN = {}
for _, n in ipairs({ "Peacebloom", "Silverleaf", "Earthroot", "Mageroyal", "Briarthorn", "Stranglekelp",
	"Bruiseweed", "Wild Steelbloom", "Grave Moss", "Kingsblood", "Liferoot", "Fadeleaf", "Goldthorn",
	"Khadgar's Whisker", "Wintersbite", "Firebloom", "Purple Lotus", "Arthas' Tears", "Sungrass",
	"Blindweed", "Ghost Mushroom", "Gromsblood", "Golden Sansam", "Dreamfoil", "Mountain Silversage",
	"Plaguebloom", "Icecap", "Black Lotus" }) do KNOWN[n] = "h" end
for _, n in ipairs({ "Copper Vein", "Tin Vein", "Silver Vein", "Iron Deposit", "Gold Vein", "Mithril Deposit",
	"Truesilver Deposit", "Small Thorium Vein", "Rich Thorium Vein", "Dark Iron Deposit",
	"Incendicite Mineral Vein", "Lesser Bloodstone Deposit", "Indurium Mineral Vein",
	"Ooze Covered Silver Vein", "Ooze Covered Gold Vein", "Ooze Covered Iron Deposit",
	"Ooze Covered Mithril Deposit", "Ooze Covered Truesilver Deposit", "Ooze Covered Thorium Vein",
	"Ooze Covered Rich Thorium Vein" }) do KNOWN[n] = "o" end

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
local sizes = {}  -- map sizes do not change
local function mapSize(mapID)
	if sizes[mapID] then return sizes[mapID][1], sizes[mapID][2] end
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
	local ok1, _, tl = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
	local ok2, _, br = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
	if not (ok1 and ok2 and tl and br) then return end
	local w, h = math.abs(tl.y - br.y), math.abs(tl.x - br.x)  -- world y runs along map x
	if w > 0 and h > 0 then
		sizes[mapID] = { w, h }
		return w, h
	end
end

-- The player's map, position (0..1) and the map's size in yards, or nil.
local function playerPos()
	if IsInInstance and IsInInstance() then return end
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID then return end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos or not pos.x or not pos.y or (pos.x == 0 and pos.y == 0) then return end
	local w, h = mapSize(mapID)
	if not w then return end
	return mapID, pos.x, pos.y, w, h
end

-- Yards per minimap pixel, and the facing to rotate by (0 when the minimap is fixed).
local function minimapScale()
	if not (Minimap and Minimap.GetZoom) then return end
	local width = Minimap:GetWidth()
	if not width or width <= 0 then return end
	local yards
	if C_Minimap and C_Minimap.GetViewRadius then
		local r = C_Minimap.GetViewRadius()
		yards = type(r) == "number" and r > 0 and r * 2 or nil
	else
		local zoom = Minimap:GetZoom() or 0
		-- indoor or outdoor zoom, as HereBeDragons reads it: whichever CVar the
		-- current zoom matches; IsIndoors only when both match
		local out, inside = tonumber(HB.CVar("minimapZoom")), tonumber(HB.CVar("minimapInsideZoom"))
		local indoors
		if out ~= inside and (out == zoom or inside == zoom) then
			indoors = inside == zoom
		else
			indoors = IsIndoors and IsIndoors() or false
		end
		yards = (indoors and INDOOR or OUTDOOR)[zoom]
	end
	if not yards then return end
	local facing = 0
	if HB.CVar("rotateMinimap") == "1" then
		facing = GetPlayerFacing and GetPlayerFacing()
		if not facing then return end
	end
	return yards / width, facing, width
end

-- Screen offset on the minimap (pixels, y up) to a map position.
local function offsetToMap(sx, sy)
	local mapID, px, py, w, h = playerPos()
	if not mapID then return end
	local ypp, f = minimapScale()
	if not ypp then return end
	local c, s = math.cos(f), math.sin(f)
	local east = (sx * c - sy * s) * ypp
	local north = (sx * s + sy * c) * ypp
	return mapID, px + east / w, py - north / h
end

-- Where the player and the minimap are now, read once per refresh.
local function snapshot()
	local m, px, py, w, h = playerPos()
	if not m then return end
	local ypp, f, width = minimapScale()
	if not ypp then return end
	return { map = m, px = px, py = py, w = w, h = h, ypp = ypp, c = math.cos(f), s = math.sin(f), radius = width / 2 }
end

-- A map position to a minimap offset in pixels, or nil when off this map.
local function mapToOffset(mapID, x, y, snap)
	snap = snap or snapshot()
	if not snap or snap.map ~= mapID then return end
	local east, north = (x - snap.px) * snap.w, (snap.py - y) * snap.h
	return (east * snap.c + north * snap.s) / snap.ypp, (-east * snap.s + north * snap.c) / snap.ypp
end

-- ---------------------------------------------------------------- follower: send
local queue, recent = {}, {}
local draining = false

local function near(a, b, r)
	r = r or MERGE
	return a.map == b.map and (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= r * r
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

function HB.ClearNodeQueue() wipe(queue) end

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
	local n = part:match("^%s*(.-)%s*$")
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
	if type(GetMouseFocus) == "function" then
		local ok, f = pcall(GetMouseFocus)
		if ok and (f == nil or type(f) == "table") then return "ok", f end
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

local unknownHover
local lastUnknown
-- Is an offset from the minimap centre on the visible map: inside the circle on a round
-- minimap, anywhere in the frame on a square one (GetMinimapShape, the contract minimap
-- addons share; HaploBox's own minimap answers "SQUARE").
local function onMap(sx, sy, half)
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		return math.abs(sx) <= half and math.abs(sy) <= half
	end
	return sx * sx + sy * sy <= half * half
end

-- The cursor's offset from the minimap centre, when it is on the visible minimap; nil
-- and a debug reason otherwise.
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
unknownHover = function()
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

-- an error in a tooltip hook would otherwise vanish without a trace
local function safeTooltip()
	local ok, err = pcall(onTooltip)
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
		if mapID then report("g", p.name, p.kind, mapID, x, y) end
	elseif pendingCast and a == pendingCast.guid then  -- failed or interrupted
		pendingCast = nil
	end
end

-- ---------------------------------------------------------------- leader: markers
local markers, tombs = {}, {}
local pins = {}
local refresh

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

local function pin(i)
	if pins[i] then return pins[i] end
	local p = CreateFrame("Frame", nil, Minimap)
	p:SetSize(12, 12)
	p.icon = p:CreateTexture(nil, "OVERLAY")
	p.icon:SetAllPoints()
	p:EnableMouse(true)
	p:SetScript("OnEnter", pinTooltip)
	p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pins[i] = p
	return p
end

local ICON = { h = "Interface\\Icons\\INV_Misc_Flower_02", o = "Interface\\Icons\\INV_Ore_Copper_01",
	u = "Interface\\Icons\\INV_Misc_QuestionMark" }

local updater  -- made in OnEnable
local elapsed = 0

function refresh()
	prune()
	local used = 0
	local snap = HB.IAmLeader() and Minimap and #markers > 0 and snapshot()
	if snap then
		-- the leader went to look: a "?" within 25 yards is gone (also while hidden)
		for i = #markers, 1, -1 do
			local m = markers[i]
			if m.kind == "u" and m.map == snap.map then
				local dx, dy = (m.x - snap.px) * snap.w, (m.y - snap.py) * snap.h
				if dx * dx + dy * dy <= U_ARRIVE * U_ARRIVE then table.remove(markers, i) end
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
					p:ClearAllPoints()
					p:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
					p:Show()
				end
			end
		end
	end
	for i = used + 1, #pins do pins[i]:Hide() pins[i].marker = nil end
	updater:SetShown(#markers > 0)
end

function HB.Test.NodePinsShown()
	local out = {}
	for _, p in ipairs(pins) do if p:IsShown() then out[#out + 1] = p end end
	return out
end
HB.Test.NodePinTooltip = pinTooltip


local function nodesCommand(rest)
	if (rest or ""):lower() == "clear" then
		clearMarkers()
		HB.print("gathering markers cleared")
		return
	end
	prune()
	HB.print(#markers .. " gathering markers from the team. Sharing on this toon: "
		.. (HB.db.nodeShare and "on" or "off") .. ", showing: " .. (HB.db.nodeShow and "on" or "off")
		.. ". /hb nodes clear removes them. Not yet checked in the game.")
end

function M:OnEnable()
	self:RegisterComm("N", onNodeReport)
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
		if elapsed < 0.1 then return end
		elapsed = 0
		refresh()
	end)
	if GameTooltip then
		pcall(GameTooltip.HookScript, GameTooltip, "OnShow", safeTooltip)
		pcall(GameTooltip.HookScript, GameTooltip, "OnUpdate", onTooltipUpdate)
		pcall(hooksecurefunc, GameTooltip, "SetText", safeTooltip)
	end
	HB.RefreshNodePins, HB.ClearNodeMarkers = refresh, clearMarkers
	self:RegisterCallback("ProfileChanged", refresh)
end
