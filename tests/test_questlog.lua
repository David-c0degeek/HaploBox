-- The team in the game's quest log: each follower's state at the right of a quest row
-- where the row leaves room, and in the row's tooltip.

local rows

-- a native piece right of the title: shown or not, its left edge (nil: unreadable)
local function piece(shown, left)
	local p = CreateFrame("Frame")
	p.shown = shown
	p.GetLeft = function() return left end
	return p
end

-- a quest row of the game's log: the title starts at 31 and is width wide; the track box at 270
local function row(questID, opts)
	opts = opts or {}
	local r = CreateFrame("Button")
	r.questID = questID
	r.GetRight = function() return 300 end
	r.HasAnySecretAspect = function() return false end   -- as every game frame
	r.Text = r:CreateFontString()
	r.Text.GetNumLines = function() return opts.lines or 1 end
	r.Text.GetLeft = function() return 31 end
	r.Text.GetStringWidth = function() return opts.width or 100 end
	r.TagText = piece(opts.tag ~= nil, opts.tag)
	r.TagTexture = piece(false)
	r.StorylineTexture = piece(false)
	r.Checkbox = piece(true, 270)
	return r
end

local function show(list)
	rows = list
	QuestLogQuests_Update()
end

local function setup(opts)
	opts = opts or {}
	W.me = opts.me or "Haplo"
	party(unpack(opts.party or { "Elya", "Nyra" }))
	QuestScrollFrame = CreateFrame("ScrollFrame")
	QuestScrollFrame.titleFramePool = { EnumerateActive = function()
		local i = 0
		return function() i = i + 1 return rows[i] end
	end }
	rows = {}
	function QuestLogQuests_Update() end
	local db = opts.db or { modules = { questlog = true } }
	login(db, standardTeam("Haplo"))
	advance(1)
end

local function report(from, seq, body)
	addon(from, "U|5|" .. seq .. "|" .. GetServerTime() .. "|1|1|" .. body, "WHISPER")
end

local function mark(r) return HB.Test.QuestLogMarks[r] end
local function shownText(r)
	local m = mark(r)
	return m and m:IsShown() and m.text or nil
end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

test("the leader's quest log shows each follower's state on a quest row", function()
	setup()
	report("Elya", 1, "#33:0:5/10,2/2#")
	report("Nyra", 1, "#34:1:8/8#")
	advance(1)
	local a, b, c = row(33), row(34), row(35)
	show({ a, b, c })
	eq(plain(shownText(a)), "E1/2 N-", "Elya on it with one of two objectives done, Nyra not on it")
	eq(plain(shownText(b)), "E- N+", "Nyra done")
	eq(plain(shownText(c)), "E- N-", "neither on it")
	eq(mark(a).point[1], "TOPRIGHT", "at the row's right")
	eq(mark(a).point[4], 270 - 4 - 300, "ends left of the track box")
end)

test("a follower without a report is unknown", function()
	setup()
	local a = row(33)
	show({ a })
	eq(plain(shownText(a)), "E? N?", "no reports yet")
end)

test("a row the game reuses for another quest gets that quest's marks; a released row none", function()
	setup()
	report("Elya", 1, "#33:1:5/5#")
	advance(1)
	local a, b = row(33), row(34)
	show({ a, b })
	eq(plain(shownText(a)), "E+ N?", "first layout")
	a.questID = 34
	show({ a })
	eq(plain(shownText(a)), "E- N?", "reused for quest 34")
	eq(shownText(b), nil, "released: its mark hidden")
end)

test("no mark where the row has no room; the tooltip still lists the team", function()
	setup()
	report("Elya", 1, "#33:0:1/4#")
	advance(1)
	local tagged = row(33, { tag = 150, width = 150 })
	local wrapped = row(33, { lines = 2 })
	local unreadable = row(33, { tag = false })
	unreadable.TagText.GetLeft = function() return nil end
	local secret = row(33)
	secret.HasAnySecretAspect = function() return true end
	show({ tagged, wrapped, unreadable, secret })
	eq(shownText(tagged), nil, "a long title before a tag")
	eq(shownText(wrapped), nil, "a title on two lines")
	eq(shownText(unreadable), nil, "a shown tag whose place cannot be read")
	eq(mark(secret), nil, "a row with a secret aspect gets nothing")
	GameTooltip.lines = {}
	fireRegistry("QuestMapLogTitleButton.OnEnter", tagged, 33)
	local all = table.concat(GameTooltip.lines, "\n")
	assert(all:find("Elya 1/4", 1, true), "Elya's objectives in the tooltip: " .. all)
	assert(all:find("Nyra ?", 1, true), "Nyra unknown in the tooltip: " .. all)
end)

test("a follower's quest log shows no team; nor the leader's without the reports part", function()
	setup({ me = "Elya", party = { "Haplo", "Nyra" } })
	local a = row(33)
	show({ a })
	eq(mark(a), nil, "follower: no mark")
	GameTooltip.lines = {}
	fireRegistry("QuestMapLogTitleButton.OnEnter", a, 33)
	eq(#GameTooltip.lines, 0, "follower: no tooltip lines")
	setup({ db = { modules = { questlog = true, teamquests = false } } })
	local b = row(33)
	show({ b })
	eq(mark(b), nil, "no reports part: no mark")
end)

test("a report that changes redraws the shown log; a new row in combat waits for its end", function()
	setup()
	local a = row(33)
	show({ a })
	QuestScrollFrame.shown = true
	report("Elya", 1, "#33:1:5/5#")
	advance(2)
	eq(plain(shownText(a)), "E+ N?", "redrawn on the new report")
	W.combat = true
	local b = row(34)
	show({ a, b })
	eq(mark(b), nil, "made in combat: waits")
	eq(plain(shownText(a)), "E+ N?", "an existing mark still drawn")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(plain(shownText(b)), "E- N?", "drawn after combat")
end)

test("the part writes nothing on the game's row", function()
	setup()
	local a = row(33)
	local before = {}
	for k, v in pairs(a) do before[k] = v end
	show({ a })
	for k, v in pairs(a) do
		if k ~= "children" and k ~= "regions" then eq(before[k], v, "row field " .. tostring(k)) end
	end
end)

test("a template piece that cannot be read leaves the row without a mark", function()
	setup()
	local secretTag = row(33, { tag = 150 })
	W.secrets = { [secretTag.TagText] = true }
	local missing = row(33)
	missing.StorylineTexture = nil
	show({ secretTag, missing })
	eq(shownText(secretTag), nil, "a secret tag: not placed by the track box")
	eq(shownText(missing), nil, "a missing piece of the row")
	W.secrets = nil
end)

test("a new font refits the marks of the shown log", function()
	setup()
	local a = row(33, { tag = 160 })
	show({ a })
	assert(shownText(a), "fits at first")
	W.textWidth = function() return 35 end
	HB.SetOption("styleFont", "game")
	eq(shownText(a), nil, "wider now: it would run over the title")
	W.textWidth = nil
end)

test("switched off, the quest log is the game's", function()
	setup({ db = { modules = { questlog = false } } })
	local a = row(33)
	show({ a })
	eq(mark(a), nil, "no mark")
end)
