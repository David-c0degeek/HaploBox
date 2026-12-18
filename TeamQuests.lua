-- Team quest state: each toon tells the leader its quests, their objectives and the
-- quests it turned in lately; the leader keeps one report per toon for the quest
-- tracker, the map pins and the guides. A report is a whole snapshot, never a delta:
--   U|?                                              leader -> group: report now
--   U|<epoch>|<seq>|<capturedAt>|<i>|<n>|<piece>     toon -> leader, addon whisper
-- epoch grows with every login of the character, seq with every report; capturedAt is
-- the server time the snapshot was taken. The text is
--   <flags>#<quests>#<recent turn-ins>
-- flags "p" (partial: some quests left out, so a missing quest is not known); quests
-- "<id>:<c>:<objectives>" joined by ";", c 1, 0 or ? (not readable), objectives
-- "<have>/<need>" joined by "," or ? (not readable); turn-ins: the last quest IDs this
-- login turned in, joined by "," (recent only: a missing ID does not mean not done).
-- Not readiness: an escort check asks for a fresh reply of its own.
local HB = HaploBox

local M = HB.NewModule("teamquests", {
	home = "quests",
	title = "Team quest state",
	help = "Each toon tells the leader its quests and their progress, for the leader's quest views.",
	defaults = {},
})

local BURST = 1        -- seconds after the last quest event before a report goes
local CAP = 3          -- seconds between two reports at least
local REFRESH = 60     -- a report at least this often while grouped with the leader
local LIFE = 150       -- seconds a report counts from its capture
local MAX_AGE = 30     -- a report older than this when it arrives is dropped
local FUTURE = 5       -- a report dated this far ahead is dropped
local SWEEP = 30       -- how often the leader drops expired reports
local PIECES = 6       -- most pieces in one report
local TURN_INS = 20    -- recent turn-ins kept
local MAX_QUESTS = 40  -- most quests in a report
local MAX_OBJECTIVES = 10   -- most objectives of one quest

local function whole(n) return type(n) == "number" and n >= 0 and n < 2 ^ 31 and n == math.floor(n) end
local wire = HB.WireNumber

-- ---------------------------------------------------------------- every toon: report
local epoch, seq = 0, 0
local turnIns = {}      -- quest IDs turned in this login, oldest first
local gen = 0           -- grows when the leader or the group changes
local ctxKey            -- the leader and group the bookkeeping below belongs to
local lastText          -- the last text the game took for this leader
local lastAt = -math.huge
local inFlight, again, force = false, false, false
local timerToken = 0

-- "leader@group" and the leader while this toon reports to a team leader in a group
-- whose names can all be read; nil otherwise
local function context()
	local leader = HB.Leader()
	if not leader or HB.IAmLeader() or not HB.TeamMemberHere(leader) then return nil end
	local key = HB.GroupKey()
	if not key then return nil end
	return HB.Norm(leader) .. "@" .. key, leader
end

local schedule   -- below
local function checkContext()
	local k = context()
	if k == ctxKey then return end
	ctxKey, gen = k, gen + 1
	lastText, inFlight, again = nil, false, false
	if k then schedule(true) end
end

local function questEntry(id)
	local okC, c = pcall(C_QuestLog.IsComplete, id)
	c = okC and (c == true and "1" or c == false and "0") or "?"
	local okO, list = pcall(C_QuestLog.GetQuestObjectives, id)
	local objs = "?"
	if okO and type(list) == "table" then
		local parts = #list <= MAX_OBJECTIVES and {} or nil
		for _, o in ipairs(parts and list or {}) do
			local have, need = type(o) == "table" and o.numFulfilled, type(o) == "table" and o.numRequired
			if not (whole(have) and whole(need)) then parts = nil break end
			parts[#parts + 1] = have .. "/" .. need
		end
		objs = parts and table.concat(parts, ",") or "?"
	end
	return id .. ":" .. c .. ":" .. objs
end

-- the snapshot as text, fitted into PIECES pieces after head
local function snapshot(head)
	local quests, partial = {}, false
	local ok, n = pcall(C_QuestLog.GetNumQuestLogEntries)
	n = ok and whole(n) and n or nil
	if not n then partial = true end
	for i = 1, n or 0 do
		local okInfo, info = pcall(C_QuestLog.GetInfo, i)
		if not (okInfo and type(info) == "table") then
			partial = true
		elseif not info.isHeader then
			if whole(info.questID) and info.questID > 0 and #quests < MAX_QUESTS then
				quests[#quests + 1] = questEntry(info.questID)
			else
				partial = true
			end
		end
	end
	local turned = table.concat(turnIns, ",")
	local function text() return (partial and "p" or "") .. "#" .. table.concat(quests, ";") .. "#" .. turned end
	if HB.SplitText(head, text(), PIECES) then return text() end
	turned = ""
	while not HB.SplitText(head, text(), PIECES) and #quests > 0 do
		quests[#quests] = nil
		partial = true
	end
	return text()
end

local function sendNow()
	checkContext()
	local k, leader = context()
	if not k then return end
	if inFlight then again = true return end
	local wait = lastAt + CAP - GetTime()
	if wait > 0 then schedule(force, wait) return end
	local capturedAt = HB.ServerTime()
	local head = "U|" .. epoch .. "|" .. (seq + 1) .. "|" .. capturedAt
	local text = snapshot(head)
	if text == lastText and not force then return end
	seq, force, inFlight, lastAt = seq + 1, false, true, GetTime()
	local g = gen
	local function settle(taken)
		if g ~= gen then return end
		inFlight = false
		if taken then lastText = text end
		if again then
			again = false
			schedule(false)
		end
	end
	HB.SendText(leader, head, text, function() settle(false) end, function() settle(true) end,
		{ limit = PIECES, paced = true, check = function() return g == gen and context() == k end })
end

-- a report after delay (default BURST); forced: even when nothing changed
schedule = function(forced, delay)
	if forced then force = true end
	timerToken = timerToken + 1
	local t = timerToken
	C_Timer.After(math.max(delay or BURST, lastAt + CAP - GetTime(), 0), function()
		if t == timerToken then sendNow() end
	end)
end

local function onQuestEvent() if context() then schedule(false) end end

local function onTurnedIn(questID)
	if whole(questID) then
		turnIns[#turnIns + 1] = questID
		while #turnIns > TURN_INS do table.remove(turnIns, 1) end
	end
	onQuestEvent()
end

local function onUnitQuestLog(unit) if unit == "player" then onQuestEvent() end end

-- ---------------------------------------------------------------- leader: reports
local reports = {}      -- name key -> report
local lastTaken = {}    -- name key -> { epoch, seq } of the newest report taken this login
local incoming
local leaderKey         -- this toon as leader with its group, or nil

local function newAssembler() incoming = HB.NewAssembler({ pieces = PIECES, idle = 20, life = MAX_AGE, keep = 8 }) end
newAssembler()

local function drop(key)
	local r = reports[key]
	if not r then return end
	reports[key] = nil
	HB.Notify("TeamQuestsChanged", r.name)
end

-- the report parsed from text, or nil when any part is malformed
local function parse(text)
	local flags, quests, turned = text:match("^([^#]*)#([^#]*)#([^#]*)$")
	if not flags or (flags ~= "" and flags ~= "p") then return nil end
	local r = { partial = flags == "p", quests = {}, recentTurnIns = {} }
	local count = 0
	if quests ~= "" then
		for item in (quests .. ";"):gmatch("([^;]*);") do
			local idText, c, objs = item:match("^(%d+):([01?]):(.*)$")
			local id = wire(idText)
			count = count + 1
			if not id or id < 1 or count > MAX_QUESTS or r.quests[id] then return nil end
			local q = {}
			if c ~= "?" then q.complete = c == "1" end
			if objs ~= "?" then
				q.objectives = {}
				if objs ~= "" then
					for part in (objs .. ","):gmatch("([^,]*),") do
						local have, need = part:match("^(%d+)/(%d+)$")
						have, need = wire(have), wire(need)
						if not (have and need) or #q.objectives >= MAX_OBJECTIVES then return nil end
						q.objectives[#q.objectives + 1] = { have = have, need = need }
					end
				end
			end
			r.quests[id] = q
		end
	end
	if turned ~= "" then
		local n = 0
		for part in (turned .. ","):gmatch("([^,]*),") do
			local id = wire(part)
			n = n + 1
			if not id or id < 1 or n > TURN_INS then return nil end
			r.recentTurnIns[id] = true
		end
	end
	return r
end

local function take(sender, key, e, s, at, text)
	local last = lastTaken[key]
	if last and (e < last.epoch or (e == last.epoch and s <= last.seq)) then return end
	local now = HB.ServerTime()
	if at > now + FUTURE or now - at > MAX_AGE then return end
	local r = parse(text)
	if not r then return end
	lastTaken[key] = { epoch = e, seq = s }
	r.name, r.at = sender, at
	reports[key] = r
	HB.Notify("TeamQuestsChanged", sender)
end

-- The leader's reports belong to one group: when this toon stops leading or the group
-- changes (also to unreadable names), every report and every half-received one goes,
-- and a leader of a readable group asks for fresh ones.
local function checkLeader()
	local key = HB.LeadingKey()
	if key == leaderKey then return end
	leaderKey = key
	newAssembler()
	for k in pairs(reports) do drop(k) end
	if key then HB.SendGroup("U|?") end
end

local function onReport(sender, msg)
	local e, s, at, i, n, piece = msg:match("^U|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
	e, s, at = wire(e), wire(s), wire(at)
	if not (e and s and at and e > 0 and s > 0) then return end
	checkLeader()
	if not (leaderKey and HB.TeamMemberHere(sender)) then return end
	local key = HB.Norm(sender)
	local text = incoming:Add(key .. ":" .. e .. ":" .. s .. ":" .. at, i, n, piece)
	if text then take(sender, key, e, s, at, text) end
end

local function onMessage(sender, msg, channel)
	if msg == "U|?" then
		if HB.LeaderAsks(sender, channel) then
			checkContext()
			if context() then schedule(true, 0) end
		end
		return
	end
	if channel == "WHISPER" then onReport(sender, msg) end
end

local function onGroupChanged()
	checkContext()
	checkLeader()
end

local function sweep()
	C_Timer.After(SWEEP, function()
		local now = HB.ServerTime()
		for k, r in pairs(reports) do
			if now - r.at > LIFE then drop(k) end
		end
		onGroupChanged()
		if context() and GetTime() - lastAt >= REFRESH then schedule(true) end
		sweep()
	end)
end

local T = {}
HB.TeamQuests = T

-- The leader's latest report from a toon: { name, at, partial, quests = { [questID] =
-- { complete = true, false or nil, objectives = { { have, need }, ... } or nil } },
-- recentTurnIns = { [questID] = true } }, or nil when there is none that is current.
-- Reports change as a whole (callback "TeamQuestsChanged" with the toon's name).
local function get(name)
	if not leaderKey or HB.LeadingKey() ~= leaderKey then return nil end
	local r = name and reports[HB.Norm(name)]
	if not (r and HB.TeamMemberHere(r.name)) then return nil end
	if HB.ServerTime() - r.at > LIFE then return nil end
	return r
end

-- What a toon's report says about one quest: kind, the report's entry and whether it was
-- turned in a moment ago. kind: nil (no current report), "done" (complete or just turned
-- in), "unknown" (not in a partial report), "none" (not on it) or "on" (the entry holds
-- its objectives).
function T.State(name, questID)
	local r = get(name)
	if not r then return nil end
	local q, turned = r.quests[questID], r.recentTurnIns[questID] == true
	if turned or (q and q.complete) then return "done", q, turned end
	if not q then return r.partial and "unknown" or "none", nil, false end
	return "on", q, false
end

-- A follower's objectives as have/need,
-- "done", "-" (not on it) or "?" (not known)
function T.Progress(name, questID)
	local kind, q = T.State(name, questID)
	if kind == "done" then return "|cff4ce64cdone|r" end
	if kind == "none" then return "-" end
	if kind ~= "on" or not q.objectives then return "?" end
	local parts = {}
	for _, o in ipairs(q.objectives) do parts[#parts + 1] = o.have .. "/" .. o.need end
	return (#parts > 0 and table.concat(parts, " ") or "?")
end

function T.Line(name, questID)
	return HB.ShortName(name) .. " " .. T.Progress(name, questID)
end

HB.Test.TeamQuestsReport = get

function M:OnEnable()
	epoch = HB.LoginEpoch("questEpoch")
	self:RegisterComm("U", onMessage)
	for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do self:RegisterEvent(e, onQuestEvent) end
	self:RegisterEvent("QUEST_TURNED_IN", onTurnedIn)
	self:RegisterEvent("UNIT_QUEST_LOG_CHANGED", onUnitQuestLog)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", onGroupChanged)
	self:RegisterEvent("PARTY_LEADER_CHANGED", onGroupChanged)
	C_Timer.After(0, onGroupChanged)
	sweep()
end
