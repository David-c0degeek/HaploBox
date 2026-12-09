-- Escort readiness: before an escort (a quest that starts for the whole group), the
-- leader asks each follower whether it is on the same step, and prints one line with
-- every follower's answer. Display only: nothing is accepted or started here.
--   J|?|<epoch>|<seq>|<questID>|<time>               leader -> group
--   J|<epoch>|<seq>|<questID>|<state>[|<missing>]     follower -> leader, addon whisper
-- epoch grows with every login of the leader, seq with every check. States: ready,
-- pre (a prerequisite not turned in: missing), taken (in the log), done (turned in),
-- unknown. A check takes only fresh answers to itself, within a few seconds; a toon
-- with no such answer is unknown, never ready.
local HB = HaploBox

local M = HB.NewModule("escorts", {
	title = "Escort readiness",
	help = "Before an escort the leader sees whether each follower is on the same step: the quests before it turned in, the escort not taken yet, close by.",
	defaults = {},
})

local WINDOW = 3   -- seconds the leader waits for answers
local PAST = 10    -- an ask older than this is not answered
local AHEAD = 5    -- nor one dated this far ahead
local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local STATES = { ready = true, pre = true, taken = true, done = true, unknown = true }

-- a whole number from text of at most 10 digits, or nil
local function wire(s)
	local n = type(s) == "string" and #s <= 10 and tonumber(s:match("^%d+$"))
	return n and n < 2 ^ 31 and n or nil
end

local function title(id)
	local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
	return ok and HB.Str(t) or ("quest " .. id)
end

-- ---------------------------------------------------------------- follower
local answered = {}   -- "leader|epoch|seq" -> true

-- true, false, or nil when the game cannot say
local function turnedIn(id)
	local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
	if ok and type(done) == "boolean" then return done end
end

local function stateFor(id)
	local okLog, index = pcall(C_QuestLog.GetLogIndexForQuestID, id)
	if not okLog then return "unknown" end
	if type(index) == "number" and index > 0 then return "taken" end
	local done = turnedIn(id)
	if done == nil then return "unknown" end
	if done then return "done" end
	local pre = HB.QuestDB.Prerequisites(id)
	if not pre then return "unknown" end
	for _, q in ipairs(pre.all) do
		local d = turnedIn(q)
		if d == nil then return "unknown" end
		if not d then return "pre", q end
	end
	if #pre.any > 0 then
		local unsure = false
		for _, q in ipairs(pre.any) do
			local d = turnedIn(q)
			if d then return "ready" end
			if d == nil then unsure = true end
		end
		if unsure then return "unknown" end
		return "pre", pre.any[1]
	end
	return "ready"
end

local function onAsk(sender, e, s, id, at, channel)
	if not (GROUP_CHANNELS[channel] and HB.IsLeaderName(sender) and HB.InGroup(sender) and not HB.IAmLeader()) then return end
	local now = HB.ServerTime()
	if at > now + AHEAD or now - at > PAST then return end
	local key = HB.Norm(sender) .. "|" .. e .. "|" .. s
	if answered[key] then return end
	answered[key] = true
	local state, missing = stateFor(id)
	HB.Whisper(sender, "J|" .. e .. "|" .. s .. "|" .. id .. "|" .. state .. (missing and ("|" .. missing) or ""))
end

-- ---------------------------------------------------------------- leader
local epoch, seq = 0, 0
-- the open check: { epoch, seq, id, at (time asked), group (HB.LeadingKey when asked),
-- open (the ask went out), answers = { [name key] = { state, missing } } }; it ends when
-- the leadership or the group changes
local check
local leading = HB.LeadingKey

local TEXT = {
	ready = "ready", taken = "already has it", done = "already did it",
	unknown = "unknown", far = "too far", ["no answer"] = "unknown (no answer)",
}

-- ready only with a fresh "ready" and the follower in range; unreadable range is unknown
local function verdict(name, a)
	if not a then return "no answer" end
	if a.state ~= "ready" then return a.state end
	local u = HB.GroupUnit(name)
	local ok, inRange, checked = false, nil, nil
	if u then ok, inRange, checked = pcall(UnitInRange, u) end
	-- the game may hide the answer (secret) in combat
	if not ok or HB.secret(inRange) or HB.secret(checked) then return "unknown" end
	if checked ~= true or type(inRange) ~= "boolean" then return "unknown" end
	return inRange and "ready" or "far"
end

local function finish(c)
	if check ~= c then return end
	check = nil
	if leading() ~= c.group then return end
	local parts = {}
	for _, name in ipairs(HB.TeamMembersInGroup("any")) do
		local a = c.answers[HB.Norm(name)]
		local v = verdict(name, a)
		local text = v == "pre" and ("needs " .. title(a.missing)) or TEXT[v]
		parts[#parts + 1] = "|cffffff00" .. HB.ShortName(name) .. "|r " .. text
	end
	if #parts == 0 then return end
	HB.print("escort |cffffff00" .. title(c.id) .. "|r: " .. table.concat(parts, ", "))
end

-- the window opens when the ask actually goes out; a check that ended meanwhile is not sent
local function startCheck(id)
	local group = leading()
	if not group then return false end
	seq = seq + 1
	local c = { epoch = epoch, seq = seq, id = id, at = HB.ServerTime(), group = group, answers = {} }
	check = c
	HB.SendGroupChecked("J|?|" .. epoch .. "|" .. seq .. "|" .. id .. "|" .. c.at, nil,
		function()
			c.open = true
			C_Timer.After(WINDOW, function() finish(c) end)
		end,
		-- an ask the followers would find too old is not sent
		function() return check == c and leading() == c.group and HB.ServerTime() - c.at < PAST end,
		function()
			if check == c then check = nil end
			HB.print("escort check: the ask did not go out")
		end)
	return true
end

local function onGroupChanged()
	if check and leading() ~= check.group then check = nil end
end

local function onAnswer(sender, e, s, id, state, missing)
	local c = check
	if not (c and c.open and e == c.epoch and s == c.seq and id == c.id and HB.TeamMemberHere(sender)) then return end
	if leading() ~= c.group then
		check = nil
		return
	end
	if not STATES[state] or (state == "pre") ~= (missing ~= nil) then return end
	local key = HB.Norm(sender)
	if not c.answers[key] then c.answers[key] = { state = state, missing = missing } end
end

local function onMessage(sender, msg, channel)
	local e, s, id, at = msg:match("^J|%?|(%d+)|(%d+)|(%d+)|(%d+)$")
	if e then
		e, s, id, at = wire(e), wire(s), wire(id), wire(at)
		if e and s and id and at and id > 0 then onAsk(sender, e, s, id, at, channel) end
		return
	end
	if channel ~= "WHISPER" then return end
	local rest
	e, s, id, rest = msg:match("^J|(%d+)|(%d+)|(%d+)|(.+)$")
	if not e then return end
	local state, missing = rest:match("^(%a+)|(%d+)$")
	if not state then state = rest:match("^(%a+)$") end
	e, s, id = wire(e), wire(s), wire(id)
	if missing then
		missing = wire(missing)
		if not missing then return end
	end
	if e and s and id and state then onAnswer(sender, e, s, id, state, missing) end
end

-- the leader opens an NPC's offer of a quest that starts for the whole group
local function onQuestDetail()
	if not (UnitExists("questnpc") and not UnitIsPlayer("questnpc")) then return end
	local id = GetQuestID and GetQuestID()
	if HB.QuestDB.StartsForGroup(id) == true then startCheck(id) end
end

local function escortWord(arg)
	local id = wire(arg and arg:match("^%s*(%d+)%s*$"))
	if not id or id < 1 then HB.print("escort check: /hb escort <questID>") return end
	if not startCheck(id) then HB.print("escort check: only the leader asks, in a group whose names can be read") end
end

function M:OnEnable()
	epoch = HB.LoginEpoch("escortEpoch")
	self:RegisterComm("J", onMessage)
	self:RegisterEvent("QUEST_DETAIL", onQuestDetail)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", onGroupChanged)
	self:RegisterEvent("PARTY_LEADER_CHANGED", onGroupChanged)
	self:RegisterSlash("escort", escortWord, "<questID> - ask the followers whether they are on the step for this escort")
end
