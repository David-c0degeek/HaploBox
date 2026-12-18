-- Escort readiness: before an escort (a quest that starts for the whole group), the
-- leader asks each follower whether it is on the same step, and prints one line with
-- every follower's answer. Display only: nothing is accepted or started here. The ask
-- and answers go through HB.TeamAsk (kind J):
--   J|?|<epoch>|<seq>|<questID>|<time>               leader -> group
--   J|<epoch>|<seq>|<questID>|<state>[|<missing>]     follower -> leader, addon whisper
-- States: ready,
-- pre (a prerequisite not turned in: missing), taken (in the log), done (turned in),
-- unknown. A check takes only fresh answers to itself, within a few seconds; a toon
-- with no such answer is unknown, never ready.
local HB = HaploBox

local M = HB.NewModule("escorts", {
	home = "quests",
	title = "Escort readiness",
	help = "Before an escort the leader sees whether each follower is on the same step: the quests before it turned in, the escort not taken yet, close by.",
	defaults = {},
})

local STATES = { ready = true, pre = true, taken = true, done = true, unknown = true }
local wire = HB.WireNumber

local title = HB.QuestTargets.Title
local last   -- the last check: { questID, group (its HB.LeadingKey), lines }

-- ---------------------------------------------------------------- follower
local turnedIn = HB.QuestTargets.TurnedIn   -- true, false, or nil when the game cannot say

local function stateFor(id)
	local index = HB.QuestTargets.LogIndex(id)
	if not index then return "unknown" end
	if index > 0 then return "taken" end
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

-- ---------------------------------------------------------------- leader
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

local ask = HB.TeamAsk("J", {
	epochKey = "escortEpoch", window = 3, name = "escort check",
	answer = function(_, payload)
		local id = wire(payload)
		if not id or id < 1 then return nil end
		local state, missing = stateFor(id)
		return id .. "|" .. state .. (missing and ("|" .. missing) or "")
	end,
	-- "<questID>|<state>[|<missing>]" for the quest asked about
	read = function(c, reply)
		local id, state, missing = reply:match("^(%d+)|(%a+)|(%d+)$")
		if not id then id, state = reply:match("^(%d+)|(%a+)$") end
		id = wire(id)
		if missing then
			missing = wire(missing)
			if not missing then return nil end
		end
		if id ~= c.data or not STATES[state] or (state == "pre") ~= (missing ~= nil) then return nil end
		return { state = state, missing = missing }
	end,
	done = function(c)
		local parts, lines = {}, {}
		for _, name in ipairs(HB.TeamMembersInGroup("any")) do
			local a = c.answers[HB.Norm(name)]
			local v = verdict(name, a)
			local text = v == "pre" and ("needs " .. title(a.missing)) or TEXT[v]
			parts[#parts + 1] = "|cffffff00" .. HB.ShortName(name) .. "|r " .. text
			lines[#lines + 1] = HB.ShortName(name) .. " " .. text
		end
		if #parts == 0 then return end
		last = { questID = c.data, group = c.group, lines = lines }
		HB.print("escort |cffffff00" .. title(c.data) .. "|r: " .. table.concat(parts, ", "))
	end,
})

-- Asks the followers about this escort; says so when only the leader of a readable group can.
local function check(id)
	if ask.Ask(tostring(id), id) == false then HB.print("escort check: only the leader asks, in a group whose names can be read") end
end

local E = {}
HB.Escorts = E
E.Check = check
-- the last check's answers for the quest, one "<name> <verdict>" line per follower, while
-- the lead it was asked under holds; nil otherwise
function E.Last(questID)
	if last and last.questID == questID and last.group == HB.LeadingKey() then return last.lines end
end

-- the leader opens an NPC's offer of a quest that starts for the whole group
local function onQuestDetail()
	if not HB.UnitIsNpc("questnpc") then return end
	local id = HB.Read("number", GetQuestID)
	if id and HB.QuestDB.StartsForGroup(id) == true then ask.Ask(tostring(id), id) end
end

local function escortWord(arg)
	local id = wire(arg and arg:match("^%s*(%d+)%s*$"))
	if not id or id < 1 then HB.print("escort check: /hb escort <questID>") return end
	check(id)
end

function M:OnEnable()
	ask.Enable(self)
	self:RegisterEvent("QUEST_DETAIL", onQuestDetail)
	self:RegisterSlash("escort", escortWord, "<questID> - ask the followers whether they are on the step for this escort")
end
