-- The guide recorder (part "guiderecorder"): what each toon sees while it plays, kept per
-- account (HaploBoxDB.guideRecords) as evidence for the facts build: who offers and who takes
-- each quest, where an objective's count rose, where each NPC and object was met and what
-- service its window showed, and the ground walked on foot. Only what was seen is kept, never
-- what was not: an observation never rules a quest out for anyone. No names, GUIDs or quest
-- text are kept.
local HB = HaploBox

local M = HB.NewModule("guiderecorder", {
	title = "Guide recorder",
	help = "Keeps what your toons see while they play (quest givers and turn-ins, objective places, NPC and object places and services) for HaploBox's own quest facts. /hb recorder sums it up.",
	default = false,
	home = "quests",
})

local VERSION = 1
-- account-wide counts (quests, NPCs, objects, walked cells); per quest: observations, givers or
-- turn-ins per side and kind, objective identities; places per NPC, object or objective (the
-- most seen first). Every one full is under 1 MB saved.
local CAPS = { quests = 340, npcs = 550, objects = 300, cells = 4000, seen = 3, givers = 2, goals = 4, places = 3 }
local MAX_BUILDS = 255
local NEAR = 0.01         -- map positions (0-1) closer than this are one place, as the facts build merges them
local KINDS = { Creature = "npcs", GameObject = "objects" }
-- Walked ground: CELL-yard cells of world yards per continent, cell floor(x / CELL):floor(y /
-- CELL) (world x runs north, world y west). A cell walked into or out of keeps one number:
-- the directions the player was seen to step out of it on foot into a neighbour, as bits (0:
-- none yet; the union over every visit), + 256 x the index in builds of the build it was last
-- walked in + 65536 x the day of that (time() / 86400): the last visit, not the build each
-- direction was seen in. A way is never taken as walkable both ways, nor between cells that
-- were only both visited.
local CELL, DIRS = HB.WalkGraph.CELL, HB.WalkGraph.DIRS
local DAY = 86400
local IDS = { Creature = true, GameObject = true }
-- the window an NPC's interaction opens, as the service names QuestFacts gives bits to
local SERVICES = { MERCHANT_SHOW = "VENDOR", TAXIMAP_OPENED = "FLIGHT_MASTER", TRAINER_SHOW = "TRAINER",
	BANKFRAME_OPENED = "BANKER", PET_STABLE_SHOW = "STABLEMASTER", AUCTION_HOUSE_SHOW = "AUCTIONEER",
	CONFIRM_BINDER = "INNKEEPER", BATTLEFIELDS_SHOW = "BATTLEMASTER" }

HB.Profiles.AccountKey("guideRecords")   -- the account's observations, not a profile setting
-- HaploBoxDB.guideRecords: { v, builds = { "1.60.1.71542", ... }, quests, npcs, objects, cells }. Each
-- observed fact carries a stamp, the day (days since 1970) x 256 + the index in builds of the
-- build that saw it (the newest), so the facts build can tell which build saw it; a place is
-- one text "map x y n stamp" (x, y 0-1 to 3 places, n the times seen); an objective's places
-- are quests[id].goals["index:type:amount"]; a record's last is the day it was last seen. Saved data of another version is left as it is (nil here).
local function records()
	local r = HaploBoxDB.guideRecords
	if r ~= nil and not (type(r) == "table" and r.v == VERSION) then
		if type(r) == "table" and r.v ~= nil then return nil end
		r = nil
	end
	r = r or { v = VERSION }
	HaploBoxDB.guideRecords = r
	for _, kind in ipairs({ "builds", "quests", "npcs", "objects", "cells" }) do
		if type(r[kind]) ~= "table" then r[kind] = {} end
	end
	return r
end

local function today() return math.floor(time() / DAY) end

local function field(t, key)
	if type(t[key]) ~= "table" then t[key] = {} end
	return t[key]
end

-- Caps: at most CAPS[kind] quests, NPCs, objects and walked cells per account (together well
-- under 1 MB saved); past one, the least recently seen tenth goes (a record's last, a cell's day).
local counts = {}   -- kind -> entries kept, worked out once per session
local walked, pruned = 0, 0   -- changes to the walked cells, and the cap prunings among them (HB.GuideRecords.Walked)
local function count(t)
	local n = 0
	for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
	return n
end

local function prune(list, n, age)
	local keys = {}
	for key in pairs(list) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b)
		local x, y = age(list[a]), age(list[b])
		if x ~= y then return x < y end
		return tostring(a) < tostring(b)
	end)
	for i = 1, n do list[keys[i]] = nil end
end

local function lastSeen(rec) return type(rec) == "table" and tonumber(rec.last) or 0 end
local function stampAge(s) return tonumber(s) or 0 end
local function goalAge(g)
	local newest = 0
	for _, p in ipairs(type(g) == "table" and g or {}) do
		newest = math.max(newest, tonumber(tostring(p):match("(%d+)$")) or 0)
	end
	return newest
end

-- list, made room in for key when key is new: past n entries the oldest by age go
local function room(list, key, n, age)
	local have = count(list)
	if list[key] == nil and have >= n then prune(list, have - n + 1, age) end
	return list
end

local function cellDay(v) return tonumber(v) and math.floor(v / 65536) or 0 end

-- counts a new walked cell; past the cap the least recently walked tenth of all continents' goes
local function newCell(r)
	if not counts.cells then
		counts.cells = 0
		for _, list in pairs(r.cells) do counts.cells = counts.cells + count(list) end
	end
	counts.cells = counts.cells + 1
	if counts.cells <= CAPS.cells then return end
	local all = {}
	for c, list in pairs(r.cells) do
		for key, v in pairs(type(list) == "table" and list or {}) do all[#all + 1] = { c, key, cellDay(v) } end
	end
	table.sort(all, function(a, b)
		if a[3] ~= b[3] then return a[3] < b[3] end
		return tostring(a[1]) .. a[2] < tostring(b[1]) .. b[2]
	end)
	local drop = counts.cells - math.floor(CAPS.cells * 0.9)
	for i = 1, drop do r.cells[all[i][1]][all[i][2]] = nil end
	counts.cells = counts.cells - drop
	pruned = pruned + 1
end

-- the record of an NPC, object or quest, made when new (making room past the cap), marked seen now
local function entry(r, kind, id)
	if type(r[kind][id]) ~= "table" then
		counts[kind] = (counts[kind] or count(r[kind])) + 1
		if counts[kind] > CAPS[kind] then
			local drop = counts[kind] - math.floor(CAPS[kind] * 0.9)
			prune(r[kind], drop, lastSeen)
			counts[kind] = counts[kind] - drop
		end
		r[kind][id] = {}
		HB.QuestFacts.Changed()   -- the facts' lists of IDs change, and a pruned record's facts go
	end
	r[kind][id].last = today()
	return r[kind][id]
end

-- the index of this build in r.builds, added when new; nil once MAX_BUILDS builds are
-- known (a cell keeps its build index in one byte), and then nothing more is recorded
local function buildIndex(r)
	local version, number = GetBuildInfo()
	local b = tostring(version) .. "." .. tostring(number)
	for i, known in ipairs(r.builds) do if known == b then return i end end
	if #r.builds >= MAX_BUILDS then return nil end
	r.builds[#r.builds + 1] = b
	return #r.builds
end

local function stamp(r) return today() * 256 + buildIndex(r) end

local function id(v)
	v = HB.Readable(v, "number")
	return v and HB.QuestDB.IsID(v) and v or nil
end

-- the player's map and position on it (0-1); nil where the game gives none (instances)
local function where()
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	if map then return map, x, y end
end

local function fraction(v) v = HB.Finite(v) return v and v >= 0 and v <= 1 end

-- whether s is a stamp of a build in r.builds
local function stamped(r, s) return id(s) and id(s % 256) and s % 256 <= #r.builds end

-- a saved place as { map, x, y, n, stamp } when this file wrote it so, else nil
local function readPlace(r, p)
	local map, x, y, n, s = tostring(p):match("^(%d+) ([%d.]+) ([%d.]+) (%d+) (%d+)$")
	map, x, y, n, s = tonumber(map), tonumber(x), tonumber(y), tonumber(n), tonumber(s)
	if id(map) and fraction(x) and fraction(y) and id(n) and stamped(r, s) then return { map, x, y, n, s } end
end

-- For the facts (QuestFacts.lua), also while the recorder is off: this account's records,
-- read only (nil when none or of another version), and Stamped and Place above.
HB.GuideRecords = {
	Saved = function()
		local r = HaploBoxDB.guideRecords
		return type(r) == "table" and r.v == VERSION and type(r.builds) == "table" and r or nil
	end,
	Stamped = stamped,
	Place = readPlace,
	-- rises whenever a walked cell is added, gains a direction or goes; and whenever cells go
	Walked = function() return walked, pruned end,
}

-- adds a place to a list of places (texts): a near one seen in the same build is walked to (a
-- running mean), counted and stamped, so each place comes from one build; a damaged one is
-- dropped; past CAPS.places the least seen goes
local function place(r, list, map, x, y)
	local s, kept = stamp(r), {}
	for _, p in ipairs(list) do kept[#kept + 1] = readPlace(r, p) end
	local near, added
	for _, p in ipairs(kept) do
		if p[1] == map and p[5] % 256 == s % 256 and math.abs(p[2] - x) < NEAR and math.abs(p[3] - y) < NEAR then near = p break end
	end
	if near then
		near[4] = math.min(near[4] + 1, 999)   -- keeps its text short; the mean barely moves past it
		near[2], near[3], near[5] = near[2] + (x - near[2]) / near[4], near[3] + (y - near[3]) / near[4], s
	else
		added = { map, x, y, 1, s }
		kept[#kept + 1] = added
	end
	table.sort(kept, function(a, b) return a[4] > b[4] end)
	for i = #list, 1, -1 do list[i] = nil end
	for i = 1, math.min(#kept, CAPS.places) do
		local p = kept[i]
		list[i] = ("%d %.3f %.3f %d %d"):format(p[1], p[2], p[3], p[4], p[5])
		if p == added then HB.QuestFacts.Changed() end   -- a new place kept
	end
end

-- the NPC or object behind a window: its kind ("npcs", "objects") and ID, from a readable
-- GUID of that kind only (a player, a secret or no GUID gives nil)
local function who(unit)
	local guid = HB.Read("string", UnitGUID, unit)
	local n = guid and id(HB.NpcIDFromGUID(guid, IDS))
	if n then return KINDS[(strsplit("-", guid))], n end
end

-- where the NPC or object was met, and a service its window showed
local function met(r, kind, n, service)
	local rec = entry(r, kind, n)
	local map, x, y = where()
	if map then place(r, field(rec, "pts"), map, x, y) end
	if service and kind == "npcs" then
		local services = field(rec, "services")
		if not stamped(r, services[service]) then HB.QuestFacts.Changed() end
		services[service] = stamp(r)
	end
end

-- this character as an observation of a quest: seen["kind:race:class:faction:level"] = stamp,
-- kind offered, shared, accepted or turnedin, each other part only when readable (else empty)
local function observed(r, quest, what)
	local faction = HB.Read("string", UnitFactionGroup, "player")
	local label = table.concat({ what, HB.Readable(select(3, UnitRace("player")), "number") or "",
		HB.Readable(select(3, UnitClass("player")), "number") or "",
		(faction == "Alliance" or faction == "Horde") and faction or "", HB.Read("number", UnitLevel, "player") or "" }, ":")
	room(field(entry(r, "quests", quest), "seen"), label, CAPS.seen, stampAge)[label] = stamp(r)
end

-- /hb recorder probe: chat lines for checking in the game what the recorder relies on: the
-- quest events in their order with the kind of the window's unit (never its GUID), a move with
-- the player's own speed 0 or one its speed does not allow, and the jump after a loading screen
local probing = false
local SHOWN = { Creature = true, GameObject = true, Player = true, Vehicle = true, Pet = true }
local function guidKind(unit)
	local ok, raw = HB.PCall(UnitGUID, unit)
	if not ok then return "error" end
	if raw == nil then return "none" end
	if HB.secret(raw) then return "secret" end
	if type(raw) ~= "string" then return "invalid" end
	local kind = strsplit("-", raw)
	return SHOWN[kind] and kind or "other"
end
local function questLabel(v) return tostring(id(v) or "hidden or none") end
local function flag(v) if v == nil then return "unknown" end return tostring(v) end
-- line: a function giving the text, called only while probing
local function probe(line) if probing then HB.print("probe: " .. line()) end end

local pendingTurnIn   -- { quest, kind, id }: the window that takes a quest, kept until the game says it was taken

local function onDetail()
	probe(function() return "QUEST_DETAIL quest " .. questLabel(HB.Call(GetQuestID)) .. ", questnpc " .. guidKind("questnpc") end)
	pendingTurnIn = nil
	local r, quest = records(), id(HB.Call(GetQuestID))
	if not quest then return end
	if HB.Read("boolean", UnitIsPlayer, "questnpc") == true then return observed(r, quest, "shared") end
	local kind, n = who("questnpc")
	if not kind then return end
	met(r, kind, n, kind == "npcs" and "QUEST_GIVER" or nil)
	local givers = field(field(entry(r, "quests", quest), "starts"), kind)
	if not stamped(r, givers[n]) then HB.QuestFacts.Changed() end
	room(givers, n, CAPS.givers, stampAge)[n] = stamp(r)
	observed(r, quest, "offered")
end

local function onComplete()
	probe(function() return "QUEST_COMPLETE quest " .. questLabel(HB.Call(GetQuestID)) .. ", questnpc " .. guidKind("questnpc") end)
	local r, quest = records(), id(HB.Call(GetQuestID))
	local kind, n = who("questnpc")
	pendingTurnIn = quest and kind and { quest = quest, kind = kind, id = n } or nil
	if kind then met(r, kind, n) end
end

local function onTurnedIn(quest)
	probe(function()
		return "QUEST_TURNED_IN quest " .. questLabel(quest) .. (pendingTurnIn and (", window of quest " .. pendingTurnIn.quest) or ", no window")
	end)
	quest = id(quest)
	local p = pendingTurnIn
	pendingTurnIn = nil
	if not quest then return end
	local r = records()
	if p and p.quest == quest then
		local ends = field(field(entry(r, "quests", quest), "ends"), p.kind)
		if not stamped(r, ends[p.id]) then HB.QuestFacts.Changed() end
		room(ends, p.id, CAPS.givers, stampAge)[p.id] = stamp(r)
	end
	observed(r, quest, "turnedin")
end

-- Objective progress: per logged quest, each objective's type, amount needed and count as
-- last read. The first read of a quest (after login, accept or a read the client hid) is only
-- the baseline; a place is kept when a count rises on the same objective, under that
-- objective's own identity (index, type and amount), so a changed objective starts its own list.
local progress = {}
local function readLog()
	local r = records()
	local seen = {}
	local n = HB.Call(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, type(n) == "number" and n or 0 do
		local info = HB.Read("table", C_QuestLog.GetInfo, i)
		local header = info and info.isHeader
		local quest = info and not HB.secret(header) and not header and id(HB.ReadField(info, "questID", "number"))
		if quest and not seen[quest] then
			seen[quest] = true
			local rows = HB.Read("table", C_QuestLog.GetQuestObjectives, quest) or {}
			local before, now = progress[quest], {}
			for k, row in ipairs(rows) do
				local kind = HB.ReadField(row, "type", "string")
				local have, need = HB.ReadField(row, "numFulfilled", "number"), HB.ReadField(row, "numRequired", "number")
				if kind and have and need then
					now[k] = { kind, need, have }
					local was = before and before[k]
					if was and was[1] == kind and was[2] == need and have > was[3] then
						local map, x, y = where()
						if map then
							local key = k .. ":" .. kind .. ":" .. need
							place(r, field(room(field(entry(r, "quests", quest), "goals"), key, CAPS.goals, goalAge), key), map, x, y)
						end
					end
				end
			end
			progress[quest] = now
		end
	end
	for quest in pairs(progress) do if not seen[quest] then progress[quest] = nil end end
end

local logChanged = HB.NextFrame(readLog)

local function onAccepted(quest)
	probe(function() return "QUEST_ACCEPTED quest " .. questLabel(quest) end)
	quest = id(quest)
	if not quest then return end
	progress[quest], pendingTurnIn = nil, nil
	observed(records(), quest, "accepted")
end

-- the pending turn-in stays: a hand-in may remove the quest before the game says it was taken
local function onRemoved(quest)
	probe(function() return "QUEST_REMOVED quest " .. questLabel(quest) end)
	quest = id(quest)
	if quest then progress[quest] = nil end
end


local last, jumped   -- the last on-foot sample { c, x, y, at, speed }; the one before a loading screen
local function sample()
	local map, mx, my = where()
	local c, x, y
	if map then c, x, y = HB.MinimapMath.WorldPos(map, mx, my) end
	if not c then last = nil return end
	local now = GetTime()
	if jumped then
		local from = jumped
		probe(function()
			return from.c == c and ("after the loading screen: %.0f yd from before"):format(math.sqrt((x - from.x) ^ 2 + (y - from.y) ^ 2))
				or "after the loading screen: another continent"
		end)
		jumped = nil
	end
	if not HB.MinimapMath.OnFoot() then last = nil return end
	local fits, speed = HB.MinimapMath.Walked(last, c, x, y, now)
	local yards = last and last.c == c and math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2)
	if yards and yards > 1 and (fits ~= true or speed == 0) then
		local dt = now - last.at
		probe(function()
			return ("moved %.1f yd in %.1f s, own speed %s, flying %s, swimming %s, taxi %s, vehicle %s"):format(yards, dt, flag(speed),
				flag(HB.Read("boolean", IsFlying)), flag(HB.Read("boolean", IsSwimming)), flag(HB.Read("boolean", UnitOnTaxi, "player")),
				flag(HB.Read("boolean", UnitInVehicle, "player")))
		end)
	end
	if fits == true and speed > 0 then
		local ax, ay, bx, by = math.floor(last.x / CELL), math.floor(last.y / CELL), math.floor(x / CELL), math.floor(y / CELL)
		local bit = DIRS[(bx - ax) .. ":" .. (by - ay)]
		if bit then
			local r = records()
			local cells, b, day = field(r.cells, c), buildIndex(r), today()
			local function walkedIn(key, add)
				local v = cells[key]
				if v == nil then newCell(r) end
				local old = HB.QuestDB.IsID(v) and v % 256 or 0
				local mask = old
				if add and not HB.QuestDB.HasBit(mask, add) then mask = mask + add end
				if v == nil or mask ~= old then walked = walked + 1 end   -- a new cell (and any cap pruning) or direction
				cells[key] = mask + 256 * b + 65536 * day
			end
			walkedIn(ax .. ":" .. ay, bit)
			walkedIn(bx .. ":" .. by)
		end
	end
	last = last or {}   -- one table, filled again each sample
	last.c, last.x, last.y, last.at, last.speed = c, x, y, now, speed
end

local function summary()
	local r = records()
	if not r then return HB.print("recorder: the saved records are of another version; nothing is recorded") end
	if not buildIndex(r) then return HB.print("recorder: the records name " .. MAX_BUILDS .. " game builds already; nothing more is recorded") end
	local cells = 0
	for _, list in pairs(r.cells) do cells = cells + count(list) end
	HB.print(("recorder: %d quests, %d NPCs, %d objects seen, %d cells walked on this account"):format(count(r.quests), count(r.npcs),
		count(r.objects), cells))
end

local function slash(rest)
	if rest == "export" then
		summary()
		HB.print("recorder export: log out or /reload so the game writes the records, then give the facts build this account's file WTF\\Account\\<account>\\SavedVariables\\HaploBox.lua: python tools/guide_facts.py --eglink <clone> --fqdb <clone> --records <file> (one --records per account)")
	elseif rest == "probe" then
		probing = not probing
		HB.print("recorder probe " .. (probing and "on: quest windows, rides and loading screens print here" or "off"))
	else
		summary()
	end
end

local sampler
HB.Test.GuideRecords = records
HB.Test.GuideRecorderCaps = CAPS
function HB.Test.GuideRecorderSample() sample() end

function M:OnEnable()
	self:RegisterSlash("recorder", slash, "- what the guide recorder has seen on this account; export - how to give it to the facts build; probe - chat lines for checking it in the game")
	local r = records()
	if not (r and buildIndex(r)) then return end
	progress, pendingTurnIn, counts = {}, nil, {}
	self:RegisterEvent("QUEST_DETAIL", onDetail)
	self:RegisterEvent("QUEST_COMPLETE", onComplete)
	self:RegisterEvent("QUEST_TURNED_IN", onTurnedIn)
	self:RegisterEvent("QUEST_ACCEPTED", onAccepted)
	self:RegisterEvent("QUEST_REMOVED", onRemoved)
	self:RegisterEvent("QUEST_LOG_UPDATE", logChanged)
	local function loaded()
		jumped, last = last and { c = last.c, x = last.x, y = last.y } or jumped, nil
		probe(function() return "loading screen" end)
	end
	self:RegisterEvent("LOADING_SCREEN_DISABLED", loaded)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", loaded)
	self:RegisterEvent("PLAYER_DEAD", loaded)
	local function window(service)
		return function()
			local kind, n = who("npc")
			if kind then met(records(), kind, n, service) end
		end
	end
	self:RegisterEvent("GOSSIP_SHOW", window(nil))
	for event, service in pairs(SERVICES) do self:RegisterEvent(event, window(service)) end
	sampler = sampler or C_Timer.NewTicker(1, sample)
	logChanged()
end
