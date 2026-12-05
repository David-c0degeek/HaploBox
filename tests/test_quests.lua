-- Abandoning a quest on the whole team.

local function quests()
	W.quests = {
		{ title = "Elwynn", header = true },
		{ title = "Kobold Camp Cleanup", id = 7 },
		{ title = "Wolves Across the Border", id = 33 },
	}
end

local function leaderAbandons(title)
	for _, q in ipairs(W.quests) do
		if q.title == title then C_QuestLog.SetSelectedQuest(q.id) end
	end
	C_QuestLog.SetAbandonQuest()
	C_QuestLog.AbandonQuest()
end

local function asLeader(db)
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	quests()
end

local function asFollower(db)
	W.me = "Elya"
	party("Haplo", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	quests()
end

test("the leader is asked; Yes asks the team, No does nothing", function()
	asLeader()
	leaderAbandons("Kobold Camp Cleanup")
	assert(W.popup and W.popup.text:find("Kobold Camp Cleanup"), "asked")
	clickPopup(2)
	advance(1)
	eq(#sentMatching("^Q|"), 0, "No: nothing sent")
	leaderAbandons("Wolves Across the Border")
	clickPopup(1)
	advance(1)
	local s = sentMatching("^Q|")
	eq(s[1] and s[1].msg, "Q|33|Wolves Across the Border", "Yes: sent to the group")
end)

test("no popup solo, with the setting off, or on a follower", function()
	quests()
	login({}, standardTeam("Haplo"))
	leaderAbandons("Kobold Camp Cleanup")
	eq(W.popup, nil, "solo")
	asLeader({ askAbandonQuests = false })
	leaderAbandons("Kobold Camp Cleanup")
	eq(W.popup, nil, "off")
	asFollower()
	leaderAbandons("Kobold Camp Cleanup")
	eq(W.popup, nil, "follower")
end)

test("a follower abandons the quest its leader names, and says so", function()
	asFollower()
	addon("Haplo", "Q|33|Wolves Across the Border", "PARTY")
	eq(W.abandoned and W.abandoned[1], "Wolves Across the Border", "abandoned")
	eq(W.popup, nil, "no popup on the follower")
	local r = sentMatching("^B|")
	eq(r[1].msg, "B|done|Wolves Across the Border", "answered")
	eq(r[1].channel, "WHISPER", "privately")
end)

test("a follower ignores anyone but its leader, and missing quests or the setting off", function()
	asFollower()
	addon("Nyra", "Q|33|Wolves Across the Border", "PARTY")
	eq(W.abandoned, nil, "not from a follower")
	addon("Haplo", "Q|99|Some Other Quest", "PARTY")
	eq(W.abandoned, nil, "not in the log")
	eq(sentMatching("^B|")[1].msg, "B|missing|Some Other Quest", "said")
	HB.db.followAbandonQuests = false
	addon("Haplo", "Q|33|Wolves Across the Border", "PARTY")
	eq(W.abandoned, nil, "turned off")
end)

test("the leader sees who abandoned it", function()
	asLeader()
	addon("Elya", "B|done|Wolves Across the Border", "WHISPER")
	addon("Nyra", "B|missing|Wolves Across the Border", "WHISPER")
	eq(printedMatching("Elya|r abandoned it"), 1, "done")
	eq(printedMatching("Nyra|r did not have it"), 1, "missing")
end)

test("a follower's quest log keeps its selection after the team abandon, also when it moved up", function()
	asFollower()
	C_QuestLog.SetSelectedQuest(33)   -- Wolves selected; Kobold (above it) goes
	addon("Haplo", "Q|7|Kobold Camp Cleanup", "PARTY")
	eq(W.abandoned and W.abandoned[1], "Kobold Camp Cleanup", "abandoned")
	eq(C_QuestLog.GetSelectedQuest(), 33, "the same quest is selected")
end)

test("a failed abandon puts the selection back too", function()
	asFollower()
	C_QuestLog.SetSelectedQuest(7)
	local abandonQuest = C_QuestLog.AbandonQuest
	C_QuestLog.AbandonQuest = function() error("refused") end
	addon("Haplo", "Q|33|Wolves Across the Border", "PARTY")
	eq(C_QuestLog.GetSelectedQuest(), 7, "Kobold still selected")
	eq(sentMatching("^B|")[1].msg, "B|failed|Wolves Across the Border", "reported as failed")
	C_QuestLog.AbandonQuest = abandonQuest
end)

test("two quests with the same title: the selected one stays selected, by its ID", function()
	asFollower()
	W.quests = {
		{ title = "Elwynn", header = true },
		{ title = "Wolves Across the Border", id = 33 },
		{ title = "Kobold Camp Cleanup", id = 7 },
		{ title = "Wolves Across the Border", id = 34 },
	}
	C_QuestLog.SetSelectedQuest(34)   -- the second Wolves
	addon("Haplo", "Q|7|Kobold Camp Cleanup", "PARTY")
	eq(C_QuestLog.GetSelectedQuest(), 34, "still quest 34")
end)

-- ---------------------------------------------------------------- sharing
local function shareLog(index)
	W.pushes = {}
	local saved = {}
	for _, k in ipairs({ "GetLogIndexForQuestID", "IsPushableQuest", "SetSelectedQuest" }) do saved[k] = C_QuestLog[k] end
	local savedPush = QuestLogPushQuest
	C_QuestLog.GetLogIndexForQuestID = function() return W.logIndex end
	C_QuestLog.IsPushableQuest = function() return true end
	C_QuestLog.SetSelectedQuest = function(id) W.selectedQuest = id end
	QuestLogPushQuest = function(...) W.pushes[#W.pushes + 1] = { n = select("#", ...), index = (...) } end
	W.logIndex = index
	return function()
		for k, v in pairs(saved) do C_QuestLog[k] = v end
		QuestLogPushQuest = savedPush
	end
end

test("a shared quest is pushed by its log index, looked up when it is shared", function()
	asLeader()
	local undo = shareLog(4)
	fire("QUEST_ACCEPTED", 33)
	W.logIndex = 6   -- the log moved before the share
	advance(1)
	eq(#W.pushes, 1, "pushed once")
	eq(W.pushes[1].index, 6, "the index now, not an older one")
	eq(W.selectedQuest, 33, "selected first, as the game's own share button")
	undo()
end)

test("no log index yet: tried again a second later, then pushed with it", function()
	asLeader()
	local undo = shareLog(nil)
	fire("QUEST_ACCEPTED", 33)
	advance(0.6)
	eq(#W.pushes, 0, "not yet")
	W.logIndex = 5
	advance(1.5)
	eq(#W.pushes, 1, "pushed on the retry")
	eq(W.pushes[1].index, 5, "with its index")
	undo()
end)

test("a follower tells the leader which quest it took; the leader prints one line per quest", function()
	asFollower()
	fire("QUEST_ACCEPTED", 33)
	advance(1)
	local got = sentMatching("^A|")
	eq(#got, 1, "reported once")
	eq(got[1].msg, "A|Wolves Across the Border", "with its title")
	eq(got[1].channel, "WHISPER", "by whisper")
	eq(got[1].target, "Haplo", "to the leader")
end)

test("the report is a setting, and the leader itself reports nothing", function()
	asFollower({ reportQuestAccepts = false, autoShareQuests = "off" })
	fire("QUEST_ACCEPTED", 33)
	advance(1)
	eq(#sentMatching("^A|"), 0, "off: nothing")
	asLeader()
	fire("QUEST_ACCEPTED", 33)
	advance(1)
	eq(#sentMatching("^A|"), 0, "the leader: nothing")
end)

test("the leader collects the reports into one line; someone outside the team is ignored", function()
	asLeader()
	addon("Elya", "A|Kernobee", "WHISPER")
	addon("Nyra", "A|Kernobee", "WHISPER")
	addon("Elya", "A|Kernobee", "WHISPER")
	addon("Stranger", "A|Kernobee", "WHISPER")
	eq(printedMatching("taken by"), 0, "waits for the others")
	advance(2.5)
	eq(printedMatching("Kernobee|r: taken by Elya, Nyra$"), 1, "one line, each name once")
end)

test("a report waits for the quest log and is dropped when the leader left the group meanwhile", function()
	asFollower()
	fire("QUEST_ACCEPTED", 33)
	party("Nyra")   -- the leader left before the report went out
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(#sentMatching("^A|"), 0, "nothing sent")
end)

test("the leader ignores a report whose title is not one clean field", function()
	asLeader()
	addon("Elya", "A|Bad|title", "WHISPER")
	advance(2.5)
	eq(printedMatching("taken by"), 0, "not printed")
end)
