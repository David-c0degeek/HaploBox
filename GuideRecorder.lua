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
local function records()
	local r = HaploBoxDB.guideRecords
	if type(r) ~= "table" or r.v ~= VERSION then
		r = { v = VERSION }
		HaploBoxDB.guideRecords = r
	end
	for _, kind in ipairs({ "quests", "npcs", "objects" }) do
		if type(r[kind]) ~= "table" then r[kind] = {} end
	end
	return r
end

local function build()
	local version, number = GetBuildInfo()
	return tostring(version) .. "." .. tostring(number)
end

local function entry(kind, id)
	local all = records()[kind]
	local rec = type(all[id]) == "table" and all[id] or {}
	all[id] = rec
	rec.at, rec.build = time(), build()
	return rec
end

local function field(t, key)
	if type(t[key]) ~= "table" then t[key] = {} end
	return t[key]
end

-- the player's map and position on it (0-1); nil where the game gives none (instances)
local function where()
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	if map then return map, x, y end
end

-- adds a place to a list of { map, x, y, n }: a near one is walked to (a running mean) and
-- counted; past POINTS the least seen goes
local function place(list, map, x, y)
	for _, p in ipairs(list) do
		if type(p) == "table" and p[1] == map and math.abs(p[2] - x) < NEAR and math.abs(p[3] - y) < NEAR then
			p[4] = (tonumber(p[4]) or 1) + 1
			p[2], p[3] = p[2] + (x - p[2]) / p[4], p[3] + (y - p[3]) / p[4]
			return
		end
	end
	list[#list + 1] = { map, x, y, 1 }
	if #list > POINTS then
		table.sort(list, function(a, b) return (tonumber(a[4]) or 0) > (tonumber(b[4]) or 0) end)
		list[#list] = nil
	end
end

-- the NPC or object behind a window: its kind ("npcs", "objects") and ID, from a readable
-- GUID of that kind only (a player, a secret or no GUID gives nil)
local function who(unit)
	local guid = HB.Read("string", UnitGUID, unit)
	local id = guid and HB.NpcIDFromGUID(guid, IDS)
	if id then return KINDS[(strsplit("-", guid))], id end
end

-- where the NPC or object was met, and a service its window showed
local function met(kind, id, service)
	local rec = entry(kind, id)
	local map, x, y = where()
	if map then place(field(rec, "pts"), map, x, y) end
	if service and kind == "npcs" then field(rec, "services")[service] = time() end
end

-- this character as an observation: race, class, faction and level, each only when readable
local function context(what)
	local c = { what = what, at = time(), build = build() }
	c.race = HB.Readable(select(3, UnitRace("player")), "number")
	c.class = HB.Readable(select(3, UnitClass("player")), "number")
	c.faction = HB.Read("string", UnitFactionGroup, "player")
	c.level = HB.Read("number", UnitLevel, "player")
	return c
end

-- one context per kind of observation, race and class: the newest
local function observed(quest, what)
	local c = context(what)
	field(entry("quests", quest), "seen")[what .. ":" .. tostring(c.race) .. ":" .. tostring(c.class)] = c
end

local function questID()
	local id = HB.Read("number", GetQuestID)
	if id and id > 0 then return id end
end

local pendingTurnIn   -- { quest, kind, id }: the window that takes a quest, kept until the game says it was taken

local function onDetail()
	local quest = questID()
	if not quest then return end
	if HB.Read("boolean", UnitIsPlayer, "questnpc") == true then return observed(quest, "shared") end
	local kind, id = who("questnpc")
	if not kind then return end
	met(kind, id, kind == "npcs" and "QUEST_GIVER" or nil)
	field(field(entry("quests", quest), "starts"), kind)[id] = time()
	observed(quest, "offered")
end

local function onComplete()
	local quest = questID()
	local kind, id = who("questnpc")
	pendingTurnIn = quest and kind and { quest = quest, kind = kind, id = id } or nil
	if kind then met(kind, id) end
end

local function onTurnedIn(quest)
	local p = pendingTurnIn
	pendingTurnIn = nil
	if not (p and p.quest == quest) then return end
	field(field(entry("quests", quest), "ends"), p.kind)[p.id] = time()
	observed(quest, "turnedin")
end

-- Objective progress: per logged quest, each objective's type, amount needed and count as
-- last read. The first read of a quest (after login or accept) is only the baseline; a place
-- is kept when a count rises on the same objective (index, type and amount unchanged).
local progress = {}
local function readLog()
	local seen = {}
	local n = HB.Call(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, type(n) == "number" and n or 0 do
		local info = HB.Read("table", C_QuestLog.GetInfo, i)
		local header = info and info.isHeader
		local quest = info and not HB.secret(header) and not header and HB.ReadField(info, "questID", "number")
		if quest and quest > 0 and not seen[quest] then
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
							local goal = field(field(entry("quests", quest), "places"), k)
							goal.type, goal.need = kind, need
							place(field(goal, "pts"), map, x, y)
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

local function count(t)
	local n = 0
	for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
	return n
end

local function summary()
	local r = records()
	HB.print(("recorder: %d quests, %d NPCs, %d objects seen on this account"):format(count(r.quests), count(r.npcs), count(r.objects)))
end

HB.Test.GuideRecords = records

function M:OnEnable()
	progress, pendingTurnIn = {}, nil
	self:RegisterEvent("QUEST_DETAIL", onDetail)
	self:RegisterEvent("QUEST_COMPLETE", onComplete)
	self:RegisterEvent("QUEST_TURNED_IN", onTurnedIn)
	self:RegisterEvent("QUEST_LOG_UPDATE", logChanged)
	self:RegisterEvent("QUEST_REMOVED", function(quest) progress[quest] = nil end)
	self:RegisterEvent("GOSSIP_SHOW", function()
		local kind, id = who("npc")
		if kind then met(kind, id) end
	end)
	for event, service in pairs(SERVICES) do
		self:RegisterEvent(event, function()
			local kind, id = who("npc")
			if kind then met(kind, id, service) end
		end)
	end
	self:RegisterSlash("recorder", summary, "- what the guide recorder has seen on this account")
	logChanged()
end
