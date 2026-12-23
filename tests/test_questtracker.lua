-- HaploBox's quest tracker: the watched quests, objectives and the team's progress.

local function setup(opts)
	opts = opts or {}
	ObjectiveTrackerFrame = CreateFrame("Frame")
	ObjectiveTrackerFrame:Show()
	W.me = opts.me or "Haplo"
	party(unpack(opts.party or { "Elya", "Nyra" }))
	W.quests = {
		{ title = "Kobold Camp", id = 33, objs = { { 3, 10 } } },
		{ title = "Wolves", id = 34, objs = { { 8, 8 } }, complete = true },
	}
	W.watched = opts.watched or { 33, 34 }
	login(opts.db or {}, opts.team or standardTeam("Haplo"))
	advance(1)
end

local function texts()
	local out = {}
	for _, b in ipairs(HB.Test.QuestTrackerLines()) do out[#out + 1] = b.text.text end
	return out
end

local function report(from, seq, body)
	addon(from, "U|5|" .. seq .. "|" .. GetServerTime() .. "|1|1|" .. body, "WHISPER")
end

test("the leader's tracker lists the watched quests, their objectives and each follower's progress", function()
	setup()
	report("Elya", 1, "#33:0:5/10#")
	report("Nyra", 1, "#34:1:8/8#")
	advance(1)
	local t = texts()
	eq(t[1], "Kobold Camp", "first quest")
	eq(t[2], "  3/10", "its objective")
	eq(t[3], "  Elya 5/10", "Elya's progress")
	local shown, C = HB.Test.QuestTrackerLines(), HB.Style.COLORS
	eq(shown[1].text.textColor[3], C.gold[3], "a quest's name in the style's gold")
	eq(shown[1].text.fontFlags, "", "plain on the tracker's own background")
	eq(shown[3].text.textColor[1], C.textDim[1], "a member's line in the style's dim grey")
	eq(t[4], "  Nyra -", "Nyra has a whole report without it")
	eq(t[5], "Wolves (done)", "done")
	eq(t[7], "  Elya -", "Elya without it")
	eq(t[8], "  Nyra |cff4ce64cdone|r", "Nyra's done")
	eq(HB.Test.QuestTracker():IsShown(), true, "shown")
	eq(HB.Test.QuestTracker().skip.height, 16, "Skip: the kit's height for a button in a row")
	eq(HB.Test.QuestTracker().header.points.TOPLEFT[2], 8, "the windows' edge space")
	local title = HB.Test.QuestTracker().header.title
	local r, g, b = HB.Style.Color("accent")
	eq(title.textColor[1] == r and title.textColor[2] == g and title.textColor[3] == b, true, "the title in the accent, as every window title")
	eq(title.fontFlags, nil, "and plain")
	eq(ObjectiveTrackerFrame:IsShown(), false, "the game's tracker hidden")
end)

test("a follower with no report yet is unknown", function()
	setup()
	advance(1)
	eq(texts()[3], "  Elya ?", "no report")
	eq(texts()[4], "  Nyra ?", "no report")
end)

test("a follower, the Follower view or nothing watched shows no tracker; alone in the Main view shows it", function()
	setup({ me = "Elya", party = { "Haplo", "Nyra" } })
	eq(HB.Test.QuestTracker():IsShown(), false, "follower")
	setup()
	setMainView(false)
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), false, "the leader in the Follower view")
	setup({ watched = {} })
	eq(HB.Test.QuestTracker():IsShown(), false, "nothing watched")
	setup({ party = {}, team = { leader = "Haplo", order = { "Haplo" }, roles = {} } })
	reloadUI(1)   -- a fresh login alone (the window state is not left from the logins above)
	eq(HB.Profiles.IsMainView(), true, "alone: the Main view at first")
	eq(HB.Test.QuestTracker():IsShown(), true, "alone")
	eq(texts()[3], "Wolves (done)", "no team line alone")
end)

test("the tracker shows where its choice says; where it does not, Blizzard's stays hidden too", function()
	setup({ db = { trackerShowOn = "leader", hideQuestTracker = false } })
	setMainView(false)
	eq(HB.Test.QuestTracker():IsShown(), true, "the leader only: the leader in the Follower view")
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), false, "the lead moved: gone")
	eq(ObjectiveTrackerFrame:IsShown(), false, "and no Blizzard tracker in its place")
	eq(HB.Profiles.IsMainView(), false, "the view stays")
	setup({ me = "Elya", party = { "Haplo", "Nyra" }, db = { trackerShowOn = "leader" } })
	setMainView(true)
	eq(HB.Test.QuestTracker():IsShown(), false, "a follower in the Main view: none")
	HB.SetOption("trackerShowOn", "all")
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), true, "every character: the follower too")
end)

test("the tracker follows a leader switch with the same profile and window", function()
	setup()
	eq(HB.Test.QuestTracker():IsShown(), true, "leader")
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), false, "a follower now")
end)

test("a long list scrolls: every quest gets its lines, the window stays bounded", function()
	W.quests = {}
	setup({ watched = {} })
	local ids = {}
	for i = 1, 30 do
		W.quests[i] = { title = "Q" .. i, id = 100 + i, objs = { { 0, 1 }, { 0, 2 } } }
		ids[i] = 100 + i
	end
	W.watched = ids
	fire("QUEST_WATCH_LIST_CHANGED")
	advance(1)
	local t = texts()
	eq(#t, 150, "five lines per quest")
	eq(t[146], "Q30", "the last quest is there")
	local f = HB.Test.QuestTracker()
	assert(f:GetHeight() <= 420, "bounded")
	local rows = HB.Test.QuestTrackerLines()
	local last = rows[#rows]
	eq(f.content:GetHeight(), last.top + last:GetHeight(), "the scroll child reaches the last row")
	assert(f.content:GetHeight() > f:GetHeight() - 12, "more than the viewport: it scrolls")
end)

test("a long objective and a full team with several counts wrap and stay readable", function()
	W.textHeight = function(text) return #text > 30 and 24 or 12 end
	setup({ party = { "Elya", "Nyra", "Ayla", "Zed" }, team = { leader = "Haplo", order = { "Haplo", "Elya", "Nyra", "Ayla", "Zed" }, roles = {} } })
	W.quests[1].objs = nil
	local getObjectives = C_QuestLog.GetQuestObjectives
	C_QuestLog.GetQuestObjectives = function(id)
		if id ~= 33 then return getObjectives(id) end
		return { { text = "Kobold Vermin slain in the Echo Ridge Mine: 3/10", finished = false },
			{ text = "Kobold Candles: 1/4", finished = false }, { text = "Gold Dust: 0/6", finished = false } }
	end
	for i, name in ipairs({ "Elya", "Nyra", "Ayla", "Zed" }) do report(name, 1, "#33:0:" .. i .. "/10,1/4,0/6#") end
	HB.Test.UpdateQuestTracker()
	advance(1)
	C_QuestLog.GetQuestObjectives = getObjectives
	W.textHeight = nil
	local rows = HB.Test.QuestTrackerLines()
	eq(rows[2].text.text, "  Kobold Vermin slain in the Echo Ridge Mine: 3/10", "the whole objective")
	eq(rows[2]:GetHeight(), 26, "wrapped onto two lines")
	eq(rows[3].top, rows[2].top + 26, "the next line below it")
	eq(rows[5].text.text, "  Elya 1/10 1/4 0/6", "each follower on its own line")
	eq(rows[8].text.text, "  Zed 4/10 1/4 0/6", "the last follower is there")
end)

test("left click super-tracks the quest, right click opens the log only out of combat", function()
	setup()
	local opened
	QuestMapFrame_OpenToQuestDetails = function(id) opened = id end
	local b = HB.Test.QuestTrackerLines()[1]
	b.scripts.OnClick(b, "LeftButton")
	eq(W.superTracked, 33, "super-tracked")
	W.combat = true
	b.scripts.OnClick(b, "RightButton")
	eq(opened, nil, "not in combat")
	eq(printedMatching("right click again after combat"), 1, "says to click again")
	W.combat = false
	b.scripts.OnClick(b, "RightButton")
	eq(opened, 33, "opened")
	QuestMapFrame_OpenToQuestDetails = nil
end)

test("switched off in settings: no tracker, the game's tracker back unless asked hidden", function()
	setup({ db = { hideQuestTracker = false } })
	eq(ObjectiveTrackerFrame:IsShown(), false, "hidden while HaploBox's shows")
	HB.SetOption("teamTracker", false)
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), false, "no tracker")
	eq(ObjectiveTrackerFrame:IsShown(), true, "the game's back")
end)

test("the part off: no tracker and the game's tracker untouched", function()
	setup({ db = { modules = { questtracker = false } } })
	eq(HB.Test.QuestTracker(), nil, "never built")
	eq(ObjectiveTrackerFrame:IsShown(), true, "the game's untouched")
end)

test("the header drags the tracker outside unlock mode and keeps the place; unlock mode leaves it to its mover", function()
	setup()
	local f = HB.Test.QuestTracker()
	f.GetLeft = function() return 100 end
	f.GetBottom = function() return 200 end
	f.GetWidth = function() return 250 end
	f.GetHeight = function() return 150 end
	local h = f.header
	h.scripts.OnDragStart(h)
	h.scripts.OnDragStop(h)
	eq(HB.layout.questTrackerPos[1] .. "," .. HB.layout.questTrackerPos[2], "100,350", "top-left corner saved")
	HB.layout.questTrackerPos = nil
	HB.Unlock.Open()
	h.scripts.OnDragStart(h)
	eq(f.dragLayout, nil, "unlock mode: the header does not move it")
	h.scripts.OnDragStop(h)
	eq(HB.layout.questTrackerPos, nil, "nothing saved")
	HB.Unlock.Close()
end)

test("the header sits above the list: the window is the list, the header and the padding", function()
	setup()
	local f = HB.Test.QuestTracker()
	eq(f:GetHeight(), f.content:GetHeight() + 2 * HB.Style.INSET + 16, "list, padding and header")
end)

test("the close button and /hb tracker switch the tracker off and on; the game's tracker follows its setting", function()
	setup({ db = { hideQuestTracker = false } })
	local f = HB.Test.QuestTracker()
	f.header.close.scripts.OnClick(f.header.close)
	advance(1)
	eq(HB.db.teamTracker, false, "off, saved")
	eq(f:IsShown(), false, "hidden")
	eq(ObjectiveTrackerFrame:IsShown(), true, "the game's tracker back")
	eq(printedMatching("/hb tracker"), 1, "says how to bring it back")
	SlashCmdList.HAPLOBOX("tracker")
	advance(1)
	eq(HB.db.teamTracker, true, "on again")
	eq(f:IsShown(), true, "shown")
	eq(ObjectiveTrackerFrame:IsShown(), false, "the game's hidden again")
	setup({ db = { hideQuestTracker = true } })
	SlashCmdList.HAPLOBOX("tracker")
	advance(1)
	eq(HB.Test.QuestTracker():IsShown(), false, "off")
	eq(ObjectiveTrackerFrame:IsShown(), false, "the game's stays hidden as set")
	eq(printedMatching("stays hidden"), 1, "and says so")
end)

local function guideSteps(steps)
	HB.Guide.Steps = function() return steps end
	HB.Test.UpdateQuestTracker()
	advance(0)
	return HB.Test.QuestTracker(), HB.Test.QuestTrackerLines()
end

test("Skip has a row of its own height: the row after it starts under it", function()
	setup({ db = { modules = { guides = true } } })
	local f, rows = guideSteps({ { kind = "do", titles = { "Bear Hides" }, quests = { 35 } }, { kind = "do", titles = { "The Letter" }, quests = { 36 } } })
	eq(rows[1].text.text, "Guide", "the heading")
	assert(f.skip:IsShown(), "Skip on the current step")
	eq(f.skip.point[5], -rows[2].top, "at the top of its step's row")
	eq(rows[2].height, 16, "the row as high as the button")
	eq(rows[3].top, rows[2].top + 16, "the next row under it")
end)

test("Skip on the last row: the tracker's content is as high as the button reaches", function()
	setup({ db = { modules = { guides = true } }, watched = {} })
	local f = guideSteps({ { kind = "do", titles = { "Bear Hides" }, quests = { 35 } } })
	assert(f.skip:IsShown(), "Skip on the only step")
	eq(f.content.height >= 16 - f.skip.point[5], true, "the content holds the whole button")
end)
