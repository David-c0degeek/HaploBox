-- Team quest state: each toon reports its quests to the leader as a whole snapshot;
-- the leader keeps one current report per toon.

local function reports() return sentMatching("^U|%d+|%d+|%d+|") end

local function asFollower(db)
	W.me = "Elya"
	party("Haplo", "Nyra")
	W.quests = { { title = "Wolves Across the Border", id = 33, objs = { { 1, 8 } } } }
	login(db or {}, standardTeam("Haplo"))
	advance(5)
end

-- a log of n quests with three objectives each
local function bigLog(n)
	W.quests = {}
	for i = 1, n do W.quests[i] = { title = "Q" .. i, id = 10000 + i, objs = { { 100, 100 }, { 100, 100 }, { 100, 100 } } } end
end

-- the pieces of each report sent: seq -> count
local function piecesBySeq()
	local by = {}
	for _, r in ipairs(reports()) do
		local s = r.msg:match("^U|%d+|(%d+)|")
		by[s] = (by[s] or 0) + 1
	end
	return by
end

local function asLeader()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	advance(5)
end

-- one report from a toon to the leader, in one piece
local function report(from, epoch, seq, text, at)
	addon(from or "Elya", "U|" .. (epoch or 5) .. "|" .. (seq or 1) .. "|" .. (at or GetServerTime()) .. "|1|1|" .. text, "WHISPER")
end

test("a follower reports its quests to the leader once per burst, and not again unchanged", function()
	asFollower()   -- the login report went out (login clears what was sent)
	W.quests[1].objs = { { 2, 8 } }
	fire("QUEST_LOG_UPDATE")
	fire("QUEST_LOG_UPDATE")
	fire("UNIT_QUEST_LOG_CHANGED", "player")
	advance(0.5)
	eq(#reports(), 0, "waits for the burst to end")
	advance(3)
	local r = reports()
	eq(#r, 1, "one report for the burst")
	eq(r[1].target, "Haplo", "to the leader")
	assert(r[1].msg:find("|1|1|#33:0:2/8#$"), r[1].msg)
	fire("QUEST_LOG_UPDATE")
	advance(5)
	eq(#reports(), 1, "unchanged: not sent again")
end)

test("a follower refreshes its report about every minute, and answers only its leader's request", function()
	asFollower()
	advance(95)
	eq(#reports(), 1, "refreshed though unchanged")
	addon("Nyra", "U|?", "PARTY")
	advance(5)
	eq(#reports(), 1, "not for another member")
	addon("Haplo", "U|?", "PARTY")
	advance(4)
	eq(#reports(), 2, "the leader's request: sent")
end)

test("turn-ins of this login go with the report; an unreadable value is sent as unknown", function()
	asFollower()
	fire("QUEST_TURNED_IN", 7)
	W.quests[2] = { title = "Kobolds", id = 40 }
	C_QuestLog.GetQuestObjectives = function(id) if id == 40 then error("not now") end return {} end
	fire("QUEST_LOG_UPDATE")
	advance(5)
	local r = reports()
	assert(r[#r].msg:find("#33:0:;40:0:%?#7$"), r[#r].msg)
end)

test("a report goes only while the leader and every group name are known; a send from before a change is dropped", function()
	W.me = "Elya"
	party("Haplo", "Unknown")
	W.quests = { { title = "Wolves Across the Border", id = 33, objs = { { 1, 8 } } } }
	login({}, standardTeam("Haplo"))
	advance(5)
	eq(#reports(), 0, "a name not read yet: nothing")
	party("Haplo", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#reports(), 1, "then sent")
	party()
	fire("GROUP_ROSTER_UPDATE")
	party("Haplo", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#reports(), 2, "left and back: a fresh report, the old one not counted")
end)

test("a /reload in the same server second still reports with a newer epoch", function()
	asFollower()
	addon("Haplo", "U|?", "PARTY")
	advance(4)
	local e1 = tonumber(reports()[1].msg:match("^U|(%d+)|"))
	local realTime = GetServerTime
	GetServerTime = function() return 7000000 end
	HaploBoxCharDB.questEpoch = 7000000
	reloadUI(5)
	local r = reports()
	local e2 = tonumber(r[#r].msg:match("^U|(%d+)|"))
	eq(e2, 7000001, "saved epoch + 1")
	assert(e2 > e1, "newer")
	GetServerTime = realTime
end)

test("the leader keeps each toon's newest report and drops older, late, future and malformed ones", function()
	asLeader()
	report("Elya", 5, 2, "#33:0:1/8;40:1:#7")
	local r = HB.Test.TeamQuestsReport("Elya")
	eq(r.quests[33].objectives[1].have, 1, "objective")
	eq(r.quests[33].objectives[1].need, 8, "objective need")
	eq(r.quests[33].complete, false, "not complete")
	eq(r.quests[40].complete, true, "complete")
	eq(#r.quests[40].objectives, 0, "no objectives")
	eq(r.recentTurnIns[7], true, "turn-in")
	eq(r.partial, false, "whole")
	report("Elya", 5, 1, "#33:0:5/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "older seq ignored")
	report("Elya", 4, 9, "#33:0:5/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "older epoch ignored")
	report("Elya", 5, 3, "#33:0:5/8#", GetServerTime() - 40)
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "taken long ago: dropped")
	report("Elya", 5, 4, "#33:0:5/8#", GetServerTime() + 30)
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "from the future: dropped")
	report("Elya", 5, 5, "#33:x:5/8#")
	report("Elya", 5, 6, "#33:0:5-8#")
	report("Elya", 5, 7, "q#33:0:5/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "malformed: the old report stays")
	report("Elya", 6, 1, "p#33:?:?#")
	r = HB.Test.TeamQuestsReport("Elya")
	eq(r.quests[33].complete, nil, "unknown complete")
	eq(r.quests[33].objectives, nil, "unknown objectives")
	eq(r.partial, true, "partial")
	report("Elya", 5, 99, "#33:0:8/8#")
	eq(HB.Test.TeamQuestsReport("Elya").partial, true, "an old login's late report does not come back")
end)

test("one quest from a report: on it, done, turned in, not on it, or not known from a partial report", function()
	asLeader()
	report("Elya", 5, 2, "#33:0:1/8;40:1:#7")
	local TQ = HB.TeamQuests
	local kind, q = TQ.State("Elya", 33)
	eq(kind, "on", "on it")
	eq(q.objectives[1].need, 8, "with its objectives")
	eq((TQ.State("Elya", 40)), "done", "complete")
	local k7, _, turned = TQ.State("Elya", 7)
	eq(k7, "done", "turned in")
	eq(turned, true, "a moment ago")
	eq((TQ.State("Elya", 99)), "none", "not on it")
	eq(TQ.State("Nyra", 33), nil, "no report")
	report("Elya", 5, 3, "p#33:0:1/8#")
	eq((TQ.State("Elya", 99)), "unknown", "a partial report says nothing of a missing quest")
end)

test("the leader puts pieces together and takes reports only from team members in the group", function()
	asLeader()
	local at = GetServerTime()
	addon("Elya", "U|5|1|" .. at .. "|2|2|1/8#", "WHISPER")
	addon("Elya", "U|5|1|" .. at .. "|1|2|#33:0:", "WHISPER")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 1, "two pieces")
	report("Mallory", 5, 1, "#33:0:1/8#")
	eq(HB.Test.TeamQuestsReport("Mallory"), nil, "outsider ignored")
end)

test("a report expires, and goes when the toon leaves the group; the leader asks after a change", function()
	local changed = {}
	HB.NewModule("probe", { home = "advanced", OnEnable = function(self)
		self:RegisterCallback("TeamQuestsChanged", function(name) changed[#changed + 1] = name end)
	end })
	asLeader()
	report("Elya", 5, 1, "#33:0:1/8#")
	report("Nyra", 5, 1, "#33:0:2/8#")
	changed = {}
	advance(155)
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "expired")
	advance(30)                -- the next sweep drops it
	eq(table.concat(changed, ","):find("Elya") ~= nil, true, "expiry is announced")
	report("Nyra", 5, 2, "#33:0:2/8#")
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.TeamQuestsReport("Nyra"), nil, "left the group")
	eq(changed[#changed], "Nyra", "leaving is announced")
end)

test("the leader asks the team for reports after a /reload", function()
	asLeader()
	reloadUI(5)
	eq(#sentMatching("^U|%?$"), 1, "asked")
end)

test("switched off: no report sent, none taken", function()
	asFollower({ modules = { teamquests = false } })
	eq(#reports(), 0, "nothing sent")
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({ modules = { teamquests = false } }, standardTeam("Haplo"))
	advance(5)
	report("Elya", 5, 1, "#33:0:1/8#")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "nothing taken")
	eq(#sentMatching("^U|%?$"), 0, "nothing asked")
end)

test("a log row that cannot be read, or a log too long for one report, makes the report partial", function()
	asFollower()
	W.quests[2] = { title = "Kobolds", id = 40 }
	local getInfo = C_QuestLog.GetInfo
	C_QuestLog.GetInfo = function(i) if i == 2 then return nil end return getInfo(i) end
	fire("QUEST_LOG_UPDATE")
	advance(5)
	local r = reports()
	assert(r[#r].msg:find("|p#33:0:1/8#$"), r[#r].msg)
	C_QuestLog.GetInfo = getInfo
	bigLog(45)
	fire("QUEST_LOG_UPDATE")
	advance(5)
	local last = reports()[#reports()].msg
	local n = tonumber(last:match("^U|%d+|%d+|%d+|%d+|(%d+)|"))
	assert(n <= 6, "at most six pieces")
	assert(reports()[#reports() - n + 1].msg:find("|1|" .. n .. "|p#"), "partial")
end)

test("a report cut off by a failed piece is not counted; the next one goes whole", function()
	asFollower()
	bigLog(15)
	W.sendResults = { 0, 11 }   -- the second piece is refused (addon message lockdown)
	fire("QUEST_LOG_UPDATE")
	advance(5)
	addon("Haplo", "U|?", "PARTY")
	advance(5)
	local by, whole = piecesBySeq(), 0
	for _, count in pairs(by) do if count >= 3 then whole = whole + 1 end end
	eq(whole, 1, "a later report went whole")
end)

test("a report still going out when the toon leaves and comes back is dropped; a fresh one follows", function()
	asFollower()
	bigLog(15)
	W.sendResults = { 0, 3, 3, 3 }   -- the second piece waits for the game
	fire("QUEST_LOG_UPDATE")
	advance(1.2)
	local firstSeq = reports()[1].msg:match("^U|%d+|(%d+)|")
	party()
	fire("GROUP_ROSTER_UPDATE")
	party("Haplo", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	local by = piecesBySeq()
	eq(by[firstSeq], 1, "the old report stopped after its first piece")
	local fresh = 0
	for s, count in pairs(by) do if s ~= firstSeq and count >= 3 then fresh = fresh + 1 end end
	eq(fresh, 1, "a fresh report went whole")
end)

test("reports come only by whisper and requests only on the group channel; headers must agree and be sane", function()
	asLeader()
	addon("Elya", "U|5|1|" .. GetServerTime() .. "|1|1|#33:0:1/8#", "PARTY")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "a report on the group channel is ignored")
	local old, now = GetServerTime() - 40, GetServerTime()
	addon("Elya", "U|5|1|" .. old .. "|1|2|#33:0:", "WHISPER")
	addon("Elya", "U|5|1|" .. now .. "|2|2|1/8#", "WHISPER")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "pieces of different captures do not join")
	addon("Elya", "U|" .. string.rep("9", 100) .. "|1|" .. now .. "|1|1|#33:0:1/8#", "WHISPER")
	report("Elya", 5, 2, "#33:0:2/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 2, "a huge epoch is ignored, not remembered")
	report("Elya", 5, 3, "#33:0:" .. string.rep("1/8,", 11) .. "1/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 2, "too many objectives: dropped")
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Haplo", "U|?", "WHISPER")
	advance(5)
	eq(#reports(), 0, "a request by whisper is ignored")
end)

test("the leader takes and shows reports only while every group name can be read", function()
	asLeader()
	report("Elya", 5, 1, "#33:0:1/8#")
	party("Elya", "Unknown")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "names not read: nothing shown")
	report("Elya", 5, 2, "#33:0:2/8#")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "nor taken")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.TeamQuestsReport("Elya"), nil, "the old report does not come back")
	report("Elya", 5, 3, "#33:0:3/8#")
	eq(HB.Test.TeamQuestsReport("Elya").quests[33].objectives[1].have, 3, "a fresh one is taken")
end)
