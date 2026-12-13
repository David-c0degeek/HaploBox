-- Escort readiness: the leader asks, each follower answers for itself, fresh, once.

local ESCORT, BEFORE, OTHER = 309, 308, 307

local function db()
	questieDB({ [ESCORT] = 2, [BEFORE] = 8, [OTHER] = 8 }, nil, { [ESCORT] = { preQuestSingle = { BEFORE } } })
end

local function asFollower()
	W.me = "Elya"
	party("Haplo", "Nyra")
	db()
	login({}, standardTeam("Haplo"))
end

local function ask(e, s, id, at, from, channel)
	addon(from or "Haplo", "J|?|" .. (e or 50) .. "|" .. (s or 1) .. "|" .. (id or ESCORT) .. "|" .. (at or GetServerTime()), channel or "PARTY")
end

local function answers() return sentMatching("^J|%d") end

test("a follower answers its leader's ask once: ready, needs the quest before, has it, did it", function()
	asFollower()
	W.questsDone = { [BEFORE] = true }
	ask(50, 1)
	ask(50, 1)
	eq(#answers(), 1, "once per ask")
	eq(answers()[1].msg, "J|50|1|309|ready", "ready")
	eq(answers()[1].target, "Haplo", "to the leader by whisper")
	W.questsDone = {}
	ask(50, 2)
	eq(answers()[2].msg, "J|50|2|309|pre|308", "needs the quest before")
	W.quests = { { title = "Protecting the Shipment", id = ESCORT } }
	ask(50, 3)
	eq(answers()[3].msg, "J|50|3|309|taken", "already has it")
	W.quests = {}
	W.questsDone = { [ESCORT] = true }
	ask(50, 4)
	eq(answers()[4].msg, "J|50|4|309|done", "already did it")
	questieDB({})
	W.questsDone = {}
	ask(50, 5)
	eq(answers()[5].msg, "J|50|5|309|unknown", "no record: unknown")
end)

test("every quest of a prerequisite group must be done; a prerequisite of another shape is unknown", function()
	asFollower()
	questieDB({ [ESCORT] = 2 }, nil, { [ESCORT] = { preQuestGroup = { BEFORE, OTHER } } })
	W.questsDone = { [BEFORE] = true }
	ask(50, 1)
	eq(answers()[1].msg, "J|50|1|309|pre|307", "one of the group missing")
	W.questsDone = { [BEFORE] = true, [OTHER] = true }
	ask(50, 2)
	eq(answers()[2].msg, "J|50|2|309|ready", "all done")
	questieDB({ [ESCORT] = 2 }, nil, { [ESCORT] = { preQuestSingle = { -5 } } })
	ask(50, 3)
	eq(answers()[3].msg, "J|50|3|309|unknown", "not a quest ID: unknown")
	questieDB({ [ESCORT] = 2 }, nil, { [ESCORT] = { preQuestSingle = { [2] = BEFORE } } })
	ask(50, 4)
	eq(answers()[4].msg, "J|50|4|309|unknown", "a list with a gap: unknown")
end)

test("a follower answers only the stored leader, on the group channel, a fresh ask", function()
	asFollower()
	ask(50, 1, nil, nil, "Nyra")
	ask(50, 2, nil, nil, "Haplo", "WHISPER")
	ask(50, 3, nil, GetServerTime() - 20)
	ask(50, 4, nil, GetServerTime() + 20)
	eq(#answers(), 0, "none answered")
end)

local function asLeader()
	party("Elya", "Nyra")
	db()
	login({}, standardTeam("Haplo"))
end

local function myAsk()
	local m = sentMatching("^J|%?|")
	local e, s = m[#m].msg:match("^J|%?|(%d+)|(%d+)|")
	return e, s
end

local function answer(from, e, s, rest, id)
	addon(from, "J|" .. e .. "|" .. s .. "|" .. (id or ESCORT) .. "|" .. rest, "WHISPER")
end

test("the leader asks on an escort offer and prints each follower's state; no answer is unknown", function()
	asLeader()
	W.questnpc, W.questFromNpc = "Miran", true
	GetQuestID = function() return ESCORT end
	fire("QUEST_DETAIL")
	local e, s = myAsk()
	assert(e, "asked")
	answer("Elya", e, s, "ready")
	advance(3)
	eq(printedMatching("Elya|r ready, |cffffff00Nyra|r unknown %(no answer%)$"), 1, "Elya ready, Nyra unknown")
end)

test("a late answer, one for an older ask or another quest, or a malformed one is unknown; out of range is too far", function()
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e, s = myAsk()
	answer("Elya", e, s - 1, "ready")
	answer("Elya", e, s, "ready", OTHER)
	answer("Nyra", e, s, "pre")
	advance(3)
	answer("Elya", e, s, "ready")
	eq(printedMatching("Elya|r unknown %(no answer%), |cffffff00Nyra|r unknown %(no answer%)$"), 1, "all unknown")
	SlashCmdList.HAPLOBOX("escort 309")
	e, s = myAsk()
	local inRange = UnitInRange
	UnitInRange = function(u) return u ~= "party1", true end
	answer("Elya", e, s, "ready")
	answer("Nyra", e, s, "pre|308")
	advance(3)
	UnitInRange = inRange
	eq(printedMatching("Elya|r too far, |cffffff00Nyra|r needs quest 308$"), 1, "far and needs")
end)

test("a follower ready on one check that does not answer the next is unknown", function()
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e, s = myAsk()
	answer("Elya", e, s, "ready")
	advance(3)
	SlashCmdList.HAPLOBOX("escort 309")
	advance(3)
	eq(printedMatching("Elya|r unknown %(no answer%)"), 1, "not ready from before")
end)

test("after a leader /reload in the same second, an old answer does not count for the new check", function()
	local realTime = GetServerTime
	GetServerTime = function() return 7000000 end
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e1, s1 = myAsk()
	reloadUI(1)
	SlashCmdList.HAPLOBOX("escort 309")
	local e2, s2 = myAsk()
	assert(tonumber(e2) > tonumber(e1), "the epoch grew within the same second")
	eq(s2, s1, "the same check number again")
	answer("Elya", e1, s1, "ready")   -- from the check before the reload
	answer("Nyra", e2, s2, "ready")
	advance(3)
	GetServerTime = realTime
	eq(printedMatching("Elya|r unknown %(no answer%), |cffffff00Nyra|r ready$"), 1, "old ignored, current taken")
end)

test("a check ends when the group changes, even back to the same names", function()
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e, s = myAsk()
	answer("Elya", e, s, "ready")
	party()
	fire("GROUP_ROSTER_UPDATE")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	answer("Nyra", e, s, "ready")
	advance(3)
	eq(printedMatching("escort"), 0, "nothing printed for the old group")
end)

test("a check ends when leading passes to a follower and back, with no change of names", function()
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e, s = myAsk()
	answer("Elya", e, s, "ready")
	addon("Elya", "H|" .. ((HaploBoxTeam.leaderEpoch or 0) + 10) .. "|" .. HB.Test.RosterHash({ "Elya", "Haplo", "Nyra" }), "PARTY")
	eq(HaploBoxTeam.leader, "Elya", "Elya leads")
	HB.TakeLead()
	eq(HaploBoxTeam.leader, "Haplo", "Haplo leads again")
	answer("Nyra", e, s, "ready")
	advance(3)
	eq(printedMatching("^escort"), 0, "nothing printed for the old leadership")
	eq(printedMatching("ready"), 0, "no ready from before")
end)

test("an ask held up so long the followers would refuse it is not sent", function()
	asLeader()
	advance(10)
	for i = 1, 25 do HB.SendGroup("Z|" .. i) end
	SlashCmdList.HAPLOBOX("escort 309")
	advance(30)
	eq(#sentMatching("^J|%?|"), 0, "not sent")
	eq(printedMatching("the ask did not go out"), 1, "said so")
end)

test("range the game hides (secret) or does not check is unknown", function()
	asLeader()
	SlashCmdList.HAPLOBOX("escort 309")
	local e, s = myAsk()
	local inRange = UnitInRange
	W.secrets = { [77] = true }
	UnitInRange = function(u) if u == "party1" then return 77, true end return true, false end
	answer("Elya", e, s, "ready")
	answer("Nyra", e, s, "ready")
	advance(3)
	UnitInRange = inRange
	W.secrets = nil
	eq(printedMatching("Elya|r unknown, |cffffff00Nyra|r unknown$"), 1, "both unknown")
end)

test("the answer window opens when the ask goes out, not when it is queued", function()
	asLeader()
	W.sendResults = { 3, 3, 3, 3 }   -- throttled four times (about 4 s), then sent
	SlashCmdList.HAPLOBOX("escort 309")
	eq(#sentMatching("^J|%?|"), 0, "still waiting")
	advance(4.5)
	local e, s = myAsk()
	answer("Elya", e, s, "ready")
	answer("Nyra", e, s, "ready")
	advance(3)
	eq(printedMatching("Elya|r ready, |cffffff00Nyra|r ready$"), 1, "answers counted")
end)

test("switched off: no ask, no answer", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	db()
	login({ modules = { escorts = false } }, standardTeam("Haplo"))
	ask(50, 1)
	eq(#answers(), 0, "no answer")
end)

test("the escort check still starts while HaploBox's NPC dialog answers the quest", function()
	party("Elya", "Nyra")
	db()
	for _, n in ipairs({ "QuestFrame", "GossipFrame", "CustomGossipFrameManager" }) do
		_G[n] = CreateFrame("Frame", n)
		_G[n]:Hide()
	end
	login({ modules = { ownwindows = true }, owDialog = true }, standardTeam("Haplo"))
	advance(0.1)
	W.questnpc, W.questFromNpc = "Miran", true
	GetQuestID = function() return ESCORT end
	fire("QUEST_DETAIL")
	eq(HB.Test.OwnWindow("dialog"):IsShown(), true, "the dialog shows the escort's details")
	assert(myAsk(), "and the leader still asks")
end)
