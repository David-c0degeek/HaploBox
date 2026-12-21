-- The guide recorder (part "guiderecorder"): what each toon sees while it plays, kept per
-- account (HaploBoxDB.guideRecords) as evidence for the facts build: who offers and who takes
-- each quest, where an objective's count rose, where each NPC and object was met and what
-- service its window showed. Only what was seen is kept, never what was not: an observation
-- never rules a quest out for anyone. No names, GUIDs or quest text are kept.
local HB = HaploBox

local M = HB.NewModule("guiderecorder", {
	title = "Guide recorder",
	help = "Keeps what your toons see while they play (quest givers and turn-ins, objective places, NPC and object places and services) for HaploBox's own quest facts. /hb recorder sums it up.",
	default = false,
	home = "quests",
})

local VERSION = 1
local POINTS = 8          -- places kept per NPC, object or objective, the most seen first
local NEAR = 0.01         -- map positions (0-1) closer than this are one place, as the facts build merges them
local KINDS = { Creature = "npcs", GameObject = "objects" }
local IDS = { Creature = true, GameObject = true }
-- the window an NPC's interaction opens, as the service names QuestFacts gives bits to
local SERVICES = { MERCHANT_SHOW = "VENDOR", TAXIMAP_OPENED = "FLIGHT_MASTER", TRAINER_SHOW = "TRAINER",
	BANKFRAME_OPENED = "BANKER", PET_STABLE_SHOW = "STABLEMASTER", AUCTION_HOUSE_SHOW = "AUCTIONEER",
	CONFIRM_BINDER = "INNKEEPER", BATTLEFIELDS_SHOW = "BATTLEMASTER" }

HB.Profiles.AccountKey("guideRecords")   -- the account's observations, not a profile setting
-- HaploBoxDB.guideRecords: { v, builds = { "1.60.1.71542", ... }, quests, npcs, objects }. Each
-- observed fact carries a stamp { time, build index } (the newest), so the facts build can tell
-- which build saw it. Saved data of another version is left as it is (nil here).
local function records()
	local r = HaploBoxDB.guideRecords
	if r ~= nil and not (type(r) == "table" and r.v == VERSION) then
		if type(r) == "table" and r.v ~= nil then return nil end
		r = nil
	end
	r = r or { v = VERSION }
	HaploBoxDB.guideRecords = r
	for _, kind in ipairs({ "builds", "quests", "npcs", "objects" }) do
		if type(r[kind]) ~= "table" then r[kind] = {} end
	end
	return r
end

local function field(t, key)
	if type(t[key]) ~= "table" then t[key] = {} end
	return t[key]
end

local function buildIndex(r)
	local version, number = GetBuildInfo()
	local b = tostring(version) .. "." .. tostring(number)
	for i, known in ipairs(r.builds) do if known == b then return i end end
	r.builds[#r.builds + 1] = b
	return #r.builds
end

local function stamp(r) return { time(), buildIndex(r) } end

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

-- a saved place as this file writes it: map, x and y 0-1, a count, a time and a known build
local function whole(r, p)
	return type(p) == "table" and id(p[1]) and fraction(p[2]) and fraction(p[3]) and id(p[4]) and id(p[5])
		and id(p[6]) and p[6] <= #r.builds
end

-- adds a place to a list of { map, x, y, n, time, build }: a near one seen in the same build
-- is walked to (a running mean), counted and stamped, so each place comes from one build; a
-- damaged one is dropped; past POINTS the least seen goes
local function place(r, list, map, x, y)
	for i = #list, 1, -1 do
		if not whole(r, list[i]) then table.remove(list, i) end
	end
	local s = stamp(r)
	for _, p in ipairs(list) do
		if p[1] == map and p[6] == s[2] and math.abs(p[2] - x) < NEAR and math.abs(p[3] - y) < NEAR then
			p[4] = p[4] + 1
			p[2], p[3] = p[2] + (x - p[2]) / p[4], p[3] + (y - p[3]) / p[4]
			p[5], p[6] = s[1], s[2]
			return
		end
	end
	list[#list + 1] = { map, x, y, 1, s[1], s[2] }
	if #list > POINTS then
		table.sort(list, function(a, b) return a[4] > b[4] end)
		list[#list] = nil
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
	local rec = field(r[kind], n)
	local map, x, y = where()
	if map then place(r, field(rec, "pts"), map, x, y) end
	if service and kind == "npcs" then field(rec, "services")[service] = stamp(r) end
end

-- this character as an observation of a quest (offered, shared, accepted, turnedin): race ID,
-- class ID, faction and level, each only when readable; the newest per kind, race and class
local function observed(r, quest, what)
	local s = stamp(r)
	local c = { what = what, at = s[1], b = s[2] }
	c.race = HB.Readable(select(3, UnitRace("player")), "number")
	c.class = HB.Readable(select(3, UnitClass("player")), "number")
	c.faction = HB.Read("string", UnitFactionGroup, "player")
	c.level = HB.Read("number", UnitLevel, "player")
	field(field(r.quests, quest), "seen")[what .. ":" .. tostring(c.race) .. ":" .. tostring(c.class)] = c
end

local pendingTurnIn   -- { quest, kind, id }: the window that takes a quest, kept until the game says it was taken

local function onDetail()
	pendingTurnIn = nil
	local r, quest = records(), id(HB.Call(GetQuestID))
	if not quest then return end
	if HB.Read("boolean", UnitIsPlayer, "questnpc") == true then return observed(r, quest, "shared") end
	local kind, n = who("questnpc")
	if not kind then return end
	met(r, kind, n, kind == "npcs" and "QUEST_GIVER" or nil)
	field(field(field(r.quests, quest), "starts"), kind)[n] = stamp(r)
	observed(r, quest, "offered")
end

local function onComplete()
	local r, quest = records(), id(HB.Call(GetQuestID))
	local kind, n = who("questnpc")
	pendingTurnIn = quest and kind and { quest = quest, kind = kind, id = n } or nil
	if kind then met(r, kind, n) end
end

local function onTurnedIn(quest)
	quest = id(quest)
	local p = pendingTurnIn
	pendingTurnIn = nil
	if not quest then return end
	local r = records()
	if p and p.quest == quest then field(field(field(r.quests, quest), "ends"), p.kind)[p.id] = stamp(r) end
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
							local goal = field(field(field(r.quests, quest), "goals"), k .. ":" .. kind .. ":" .. need)
							goal.index, goal.type, goal.need = k, kind, need
							place(r, field(goal, "pts"), map, x, y)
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
	quest = id(quest)
	if not quest then return end
	progress[quest], pendingTurnIn = nil, nil
	observed(records(), quest, "accepted")
end

-- the pending turn-in stays: a hand-in may remove the quest before the game says it was taken
local function onRemoved(quest)
	quest = id(quest)
	if quest then progress[quest] = nil end
end

local function count(t)
	local n = 0
	for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
	return n
end

local function summary()
	local r = records()
	if not r then return HB.print("recorder: the saved records are of another version; nothing is recorded") end
	HB.print(("recorder: %d quests, %d NPCs, %d objects seen on this account"):format(count(r.quests), count(r.npcs), count(r.objects)))
end

HB.Test.GuideRecords = records

function M:OnEnable()
	self:RegisterSlash("recorder", summary, "- what the guide recorder has seen on this account")
	if not records() then return end
	progress, pendingTurnIn = {}, nil
	self:RegisterEvent("QUEST_DETAIL", onDetail)
	self:RegisterEvent("QUEST_COMPLETE", onComplete)
	self:RegisterEvent("QUEST_TURNED_IN", onTurnedIn)
	self:RegisterEvent("QUEST_ACCEPTED", onAccepted)
	self:RegisterEvent("QUEST_REMOVED", onRemoved)
	self:RegisterEvent("QUEST_LOG_UPDATE", logChanged)
	local function window(service)
		return function()
			local kind, n = who("npc")
			if kind then met(records(), kind, n, service) end
		end
	end
	self:RegisterEvent("GOSSIP_SHOW", window(nil))
	for event, service in pairs(SERVICES) do self:RegisterEvent(event, window(service)) end
	logChanged()
end
