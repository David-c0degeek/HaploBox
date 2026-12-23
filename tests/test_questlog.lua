-- The team in the game's quest log: each follower's state at the right of a quest row
-- where the row leaves room, and in the row's tooltip.

local rows
local menus = {}   -- Menu.ModifyMenu callbacks by tag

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
	Menu = { ModifyMenu = function(tag, fn) menus[tag] = fn end }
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

-- ---------------------------------------------------------------- the row menu
local function openMenu(r)
	local items = {}
	local root = {
		CreateDivider = function() items[#items + 1] = { divider = true } end,
		CreateButton = function(_, text, fn)
			local b = { text = text, fn = fn, enabled = true }
			function b:SetEnabled(v) self.enabled = v end
			items[#items + 1] = b
			return b
		end,
	}
	menus.MENU_QUEST_MAP_LOG_TITLE(r, root, {})
	return items
end
local function item(items, text)
	for _, b in ipairs(items) do if b.text == text then return b end end
end

local function menuSetup(opts)
	W.quests = { { title = "Kobold Camp", id = 33 } }
	setup(opts)
end

test("the row menu on the leader: share only when a follower lacks the quest; escort check only for a group start", function()
	menuSetup()
	report("Elya", 1, "#33:0:1/4#")
	report("Nyra", 1, "#33:0:0/4#")
	advance(1)
	local items = openMenu(row(33))
	assert(items[1].divider, "a divider first")
	eq(item(items, "Share with the team").enabled, false, "every follower has it")
	assert(item(items, "Abandon on the team"), "abandon offered")
	eq(item(items, "Check escort readiness"), nil, "not a group start")
	report("Nyra", 2, "##")
	advance(1)
	local share = item(openMenu(row(33)), "Share with the team")
	eq(share.enabled, true, "Nyra lacks it")
	W.pushes = {}
	share.fn()
	eq(#W.pushes, 1, "shared")
	questieDB({ [33] = 2 })
	local check = item(openMenu(row(33)), "Check escort readiness")
	assert(check, "a group start: the check offered")
	check.fn()
	advance(1)
	eq(#sentMatching("^J|%?|"), 1, "the followers asked")
end)

test("the row menu is the game's own on a follower, and without the parts", function()
	menuSetup({ me = "Elya", party = { "Haplo", "Nyra" } })
	eq(#openMenu(row(33)), 0, "follower: nothing added")
end)

test("without the quests and escorts parts the row menu is the game's own", function()
	menuSetup({ db = { modules = { questlog = true, quests = false, escorts = false } } })
	questieDB({ [33] = 2 })
	eq(#openMenu(row(33)), 0, "nothing added")
end)

test("an escort check's answers show in the row's tooltip while the lead holds", function()
	menuSetup()
	questieDB({ [33] = 2 })
	item(openMenu(row(33)), "Check escort readiness").fn()
	advance(1)
	local s = sentMatching("^J|%?|")[1].msg
	local e, seq = s:match("^J|%?|(%d+)|(%d+)|")
	addon("Elya", "J|" .. e .. "|" .. seq .. "|33|taken", "WHISPER")
	advance(4)
	GameTooltip.lines = {}
	fireRegistry("QuestMapLogTitleButton.OnEnter", row(33), 33)
	local all = table.concat(GameTooltip.lines, "\n")
	assert(all:find("Escort check: Elya already has it, Nyra unknown", 1, true), all)
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(1)
	eq(HB.Escorts.Last(33), nil, "the lead moved: gone")
end)

-- ---------------------------------------------------------------- abandon on the team
local function abandonVia(setupFn)
	menuSetup()
	if setupFn then setupFn() end
	item(openMenu(row(33)), "Abandon on the team").fn()
end

test("abandon on the team: one question naming the quest and its items; No does nothing", function()
	W.abandonItems = { 5960 }
	C_Item.GetItemNameByID = function(id) return id == 5960 and "Sealed Letter" or nil end
	abandonVia()
	assert(W.popup and W.popup.text:find("Kobold Camp", 1, true), "names the quest")
	assert(W.popup.text:find("every follower", 1, true), "names the team")
	assert(W.popup.text:find("Items lost: Sealed Letter", 1, true), "names the items")
	clickPopup(2)
	advance(2)
	eq(#W.quests, 1, "No: still in the log")
	eq(#sentMatching("^Q|"), 0, "No: nobody asked")
end)

test("abandon on the team: Yes abandons here, then asks the team once the quest is gone", function()
	abandonVia()
	clickPopup(1)
	eq(W.popup, nil, "no second question from the game's abandon hook")
	eq(#sentMatching("^Q|"), 0, "not before the check")
	advance(2)
	local s = sentMatching("^Q|")
	eq(#s, 1, "asked once")
	eq(s[1].msg, "Q|33|Kobold Camp", "the quest")
end)

test("abandon on the team: no ask unless the quest is verified gone under the same lead", function()
	local abandonQuest, logIndex, setAbandon = C_QuestLog.AbandonQuest, C_QuestLog.GetLogIndexForQuestID, C_QuestLog.SetAbandonQuest
	-- still in the log
	abandonVia(function() C_QuestLog.AbandonQuest = function() end end)
	clickPopup(1)
	advance(2)
	eq(#sentMatching("^Q|"), 0, "still in the log: nobody asked")
	C_QuestLog.AbandonQuest = abandonQuest
	-- unreadable afterwards
	abandonVia()
	clickPopup(1)
	C_QuestLog.GetLogIndexForQuestID = function() error("refused") end
	advance(2)
	eq(#sentMatching("^Q|"), 0, "unreadable: nobody asked")
	C_QuestLog.GetLogIndexForQuestID = logIndex
	-- gone before Yes
	abandonVia()
	W.quests = {}
	clickPopup(1)
	advance(2)
	eq(#sentMatching("^Q|"), 0, "not in the log at Yes: nobody asked")
	-- another quest set to abandon
	abandonVia(function()
		W.quests[2] = { title = "Wolves", id = 34 }
		C_QuestLog.SetAbandonQuest = function() W.abandonSel = 34 end
	end)
	clickPopup(1)
	advance(2)
	eq(#W.quests, 2, "nothing abandoned")
	eq(#sentMatching("^Q|"), 0, "a mismatched selection: nobody asked")
	C_QuestLog.SetAbandonQuest = setAbandon
	-- the lead moves before the send
	abandonVia()
	clickPopup(1)
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(2)
	eq(#sentMatching("^Q|"), 0, "lead moved: nobody asked")
	-- the group changes before the send
	abandonVia()
	clickPopup(1)
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	advance(2)
	eq(#sentMatching("^Q|"), 0, "group changed: nobody asked")
end)

test("abandon on the team: no question when the items it takes away cannot be read; the selection is put back, none included", function()
	C_QuestLog.GetAbandonQuestItems = function() error("refused") end
	abandonVia(function() W.questSel = 0 end)
	eq(W.popup, nil, "no question")
	eq(#W.quests, 1, "nothing abandoned")
	eq(W.questSel, 0, "the empty selection put back")
	assert(printedMatching("cannot be read") > 0, "says why")
	C_QuestLog.GetAbandonQuestItems = function() return "items" end
	abandonVia()
	eq(W.popup, nil, "a list that is not one: no question")
	C_QuestLog.GetAbandonQuestItems = function() return W.abandonItems end
	local setAbandon = C_QuestLog.SetAbandonQuest
	abandonVia(function() C_QuestLog.SetAbandonQuest = function() W.abandonSel = 34 end end)
	eq(W.popup, nil, "another quest set to abandon: no question")
	C_QuestLog.SetAbandonQuest = setAbandon
	abandonVia(function() W.questSel = 0 end)
	assert(W.popup, "no item list at all: nothing lost, asked")
	eq(W.questSel, 0, "selection put back after the read")
	clickPopup(2)
	eq(W.questSel, 0, "No leaves it as it was")
end)

test("a row menu left open acts only under the lead it was offered in", function()
	menuSetup()
	report("Elya", 1, "#33:0:1/4#")
	report("Nyra", 1, "##")
	advance(1)
	questieDB({ [33] = 2 })
	local items = openMenu(row(33))
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(1)
	W.pushes = {}
	item(items, "Share with the team").fn()
	eq(#W.pushes, 0, "share: not pushed")
	item(items, "Abandon on the team").fn()
	eq(W.popup, nil, "abandon: not asked")
	item(items, "Check escort readiness").fn()
	advance(1)
	eq(#sentMatching("^J|%?|"), 0, "escort: nobody asked")
end)

test("share: checked again at the click", function()
	menuSetup()
	report("Elya", 1, "#33:0:1/4#")
	report("Nyra", 1, "##")
	advance(1)
	local share = item(openMenu(row(33)), "Share with the team")
	eq(share.enabled, true, "Nyra lacks it")
	report("Nyra", 2, "#33:0:0/4#")
	advance(1)
	W.pushes = {}
	share.fn()
	eq(#W.pushes, 0, "every follower has it now: not pushed")
end)

test("abandon on the team: a lead change while the question is open asks nobody and abandons nothing", function()
	abandonVia()
	SlashCmdList.HAPLOBOX("leader Elya")
	clickPopup(1)
	advance(2)
	eq(#W.quests, 1, "nothing abandoned")
	eq(#sentMatching("^Q|"), 0, "nobody asked")
end)

-- ---------------------------------------------------------------- the Guide page
local function guideLog(opts)
	opts = opts or {}
	QuestMapFrame = CreateFrame("Frame")
	QuestMapFrame.HasAnySecretAspect = function() return false end
	QuestMapFrame.QuestsFrame = CreateFrame("Frame", nil, QuestMapFrame)
	QuestMapFrame.QuestsFrame.HasAnySecretAspect = function() return opts.secret == true end
	QuestMapFrame.QuestsFrame.shown = true
	QuestMapFrame.QuestsFrame.frameLevel = 300
	QuestMapFrame.QuestsFrame.ScrollFrame = CreateFrame("ScrollFrame", nil, QuestMapFrame.QuestsFrame)
	QuestMapFrame.QuestsFrame.ScrollFrame.HasAnySecretAspect = function() return opts.scrollSecret == true end
	QuestMapFrame.ContentsAnchor = CreateFrame("Frame", nil, QuestMapFrame)
	QuestMapFrame.ContentsAnchor.HasAnySecretAspect = function() return opts.contentsSecret == true end
	QuestMapFrame.DetailsFrame = CreateFrame("Frame", nil, QuestMapFrame)
	QuestMapFrameOverrides = { GetQuestsTabAnchorOffset = function() return 5, -28 end }
	W.detailsShown = 0
	function QuestMapFrame_ShowQuestDetails(questID)
		QuestMapFrame.DetailsFrame.questID = questID
		W.detailsShown = W.detailsShown + 1
	end
	function QuestMapFrame_OpenToQuestDetails(questID) QuestMapFrame_ShowQuestDetails(questID) end
	W.combat = opts.combat
	setup({ db = opts.db or { modules = { questlog = true, guides = true } } })
	HB.Guide.Steps = function() return opts.steps or {
		{ kind = "accept", titles = { "Kobold Camp", "Wolves" }, quests = { 33, 34 } },
		{ kind = "do", titles = { "Bear Hides" }, quests = { 35 } },
		{ kind = "turnin", titles = { "The Letter" }, quests = { 36 }, escort = true },
	} end
	HB.Guide.Waiting = function() return opts.waiting end
	return HB.Test.QuestLogGuide()
end
local function click(tab) tab.customMouseUpHandler(tab, "LeftButton", true) end
local function pageText(page)
	local out = {}
	for _, fs in ipairs(page.lines) do if fs:IsShown() then out[#out + 1] = fs.text end end
	return table.concat(out, "|")
end

test("the Guide tab shows the guide's steps over the list; the Quests tab brings the list back", function()
	local page, tabs = guideLog({ waiting = { "Elya", "Nyra" } })
	assert(page and tabs, "the tabs and the page are there")
	eq(tabs.quests.point[2], QuestMapFrame, "the Quests tab where the game's hidden one sits")
	eq(tabs.quests.point[4] .. "," .. tabs.quests.point[5], "5,-28", "at the game's offset")
	eq(page:IsShown(), false, "the list first")
	eq(tabs.quests.checked, true, "Quests checked")
	click(tabs.guide)
	eq(page:IsShown(), true, "the page")
	eq(tabs.guide.checked, true, "Guide checked")
	eq(page.frameLevel, 420, "above the list's own children and the details' children")
	eq(page.points.TOPLEFT[2], QuestMapFrame.QuestsFrame.ScrollFrame, "under the list's search row")
	eq(page.points.BOTTOMRIGHT[2], QuestMapFrame.ContentsAnchor, "over the list's scrollbar strip too")
	eq(pageText(page), "Guide|Take: Kobold Camp, Wolves|Waiting for: Elya, Nyra|Do: Bear Hides|Hand in: The Letter (escort)", "the steps")
	eq(page.lines[1].fontFlags, "", "plain on the page's own background")
	assert(page.skip:IsShown(), "Skip on the current step")
	eq(page.skip.height, 16, "the kit's height for a button in a row")
	eq(page.skip.point[5], page.lines[2].point[3], "at the top of its step's row")
	eq(page.lines[3].point[3] <= page.skip.point[5] - 16, true, "the row after it starts under it")
	local skipped
	HB.Guide.Skip = function(st) skipped = st end
	page.skip.scripts.OnClick(page.skip)
	eq(skipped and skipped.quests[1], 33, "Skip skips the current step")
	click(tabs.quests)
	eq(page:IsShown(), false, "the list again")
	eq(QuestMapFrame.QuestsFrame.shown, true, "the game's list never hidden by HaploBox")
	eq(QuestMapFrame.displayMode, nil, "no display mode written")
end)

test("the Guide page: asking the team, and no steps", function()
	local page, tabs = guideLog({ waiting = "asking", steps = {} })
	click(tabs.guide)
	eq(pageText(page), "Guide|No guide steps", "no steps")
	eq(page.skip:IsShown(), false, "no Skip")
	HB.Guide.Steps = function() return { { kind = "do", titles = { "Bear Hides" }, quests = { 35 } } } end
	HB.Notify("GuideChanged")
	eq(pageText(page), "Guide|Do: Bear Hides|Asking the team", "redrawn on a guide change")
end)

test("an opened quest's details close the Guide page; the same details shown again do not", function()
	local page, tabs = guideLog()
	QuestMapFrame_ShowQuestDetails(33)
	click(tabs.guide)
	QuestMapFrame_ShowQuestDetails(33)   -- the game's refresh of the open details
	eq(page:IsShown(), true, "a refresh keeps the page")
	QuestMapFrame_ShowQuestDetails(34)
	eq(page:IsShown(), false, "another quest opened: its details")
	eq(tabs.quests.checked, true, "Quests checked")
	QuestMapFrame.DetailsFrame.questID = nil   -- the details closed
	click(tabs.guide)
	QuestMapFrame_ShowQuestDetails(34)
	eq(page:IsShown(), false, "a quest opened from the map closes the page")
	click(tabs.guide)
	QuestMapFrame_ShowQuestDetails(34)
	eq(page:IsShown(), true, "a refresh of the open details keeps it")
	QuestMapFrame_OpenToQuestDetails(34)
	eq(page:IsShown(), false, "the same quest opened by name (a tracker): its details")
end)

test("the Guide page is opaque, also after a style change", function()
	local page = guideLog()
	eq(page.hbBorder.bg.color[4], 1, "no game text shows through")
	HB.Notify("StyleChanged")
	eq(page.hbBorder.bg.color[4], 1, "still after a style change")
end)

test("the log closed on the Guide page opens on the list", function()
	local page, tabs = guideLog()
	click(tabs.guide)
	page:Hide()
	page.scripts.OnHide(page)
	eq(tabs.quests.checked, true, "Quests checked")
	eq(page:IsShown(), false, "the list next time")
end)

test("no Window button on the Guide page without the guide window part", function()
	eq(guideLog().window, nil, "no button")
end)

test("the Guide page's Window button opens the guide window", function()
	local page = guideLog({ db = { modules = { questlog = true, guides = true, guidewindow = true } } })
	page.window.scripts.OnClick(page.window)
	local win = HB.Test.GuideWindow()
	eq(win and win:IsShown(), true, "the window opens")
end)

test("no Guide tabs without the guides part", function()
	eq(guideLog({ db = { modules = { questlog = true } } }), nil, "")
end)

test("no Guide tabs without the questlog part", function()
	eq(guideLog({ db = { modules = { guides = true } } }), nil, "")
end)

test("no Guide tabs on a list with a secret aspect", function()
	eq(guideLog({ secret = true }), nil, "")
end)

test("no Guide tabs on a contents anchor with a secret aspect", function()
	eq(guideLog({ contentsSecret = true }), nil, "no page, no tabs")
end)

test("no Guide tabs on a list scroll frame with a secret aspect", function()
	eq(guideLog({ scrollSecret = true }), nil, "no page, no tabs")
end)

test("the Guide tabs wait for the end of combat", function()
	eq(guideLog({ combat = true }), nil, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	assert(HB.Test.QuestLogGuide(), "built after combat")
end)

test("the Guide page's picker: a zone and a level band, each back to the default", function()
	local page, tabs = guideLog()
	HB.Guide.Zones = function() return { { map = 1431, name = "Duskwood" } } end
	click(tabs.guide)
	eq(page.zone.label.text, "Current zone", "the default zone")
	eq(page.levels.label.text, "Your level", "the default band")
	local function choose(d, value)
		d.scripts.OnClick(d)
		for _, r in ipairs(HB.UI.OpenMenu().rows) do
			if r.shown ~= false and r.value == value then r.scripts.OnClick(r) return end
		end
		error("no choice " .. tostring(value))
	end
	choose(page.zone, 1431)
	eq(HB.Guide.Pick().map, 1431, "the zone picked")
	eq(page.zone.label.text, "Duskwood", "shown")
	choose(page.levels, 6)
	eq(HB.Guide.Pick().min .. "-" .. HB.Guide.Pick().max .. " " .. HB.Guide.Pick().map, "6-10 1431", "the band picked, the zone kept")
	eq(page.levels.label.text, "6-10", "shown")
	choose(page.levels, -1)
	eq(HB.Guide.Pick().any == true and HB.Guide.Pick().min == nil, true, "any level: no band")
	eq(page.levels.label.text, "Any level", "shown")
	choose(page.zone, 0)
	eq(page.levels.label.text, "Any level", "kept when the zone changes")
	choose(page.levels, 0)
	eq(HB.Guide.Pick(), nil, "both back to the default")
	eq(page.off.text, "Off", "the guide on")
	eq(page.off.height, 22, "the kit's button height")
	HB.Guide.Steps = function() return {} end   -- as the guide gives them while off
	page.off.scripts.OnClick(page.off)
	eq(HB.Guide.Off(), true, "a click switches it off")
	eq(page.off.text, "On", "")
	eq(page.lines[2].text, "Guide off", "the page says so")
	page.off.scripts.OnClick(page.off)
	eq(HB.Guide.Off(), false, "and on")
end)

test("the Guide page's picker: a dungeon from the Dungeons menu, back to a zone", function()
	local page, tabs = guideLog()
	HB.Guide.Zones = function() return { { map = 1431, name = "Duskwood" } } end
	HB.QuestDB.Dungeons = function() return { { id = 717, area = 717, name = "The Stockade", areas = { [717] = true }, entrances = {} } } end
	click(tabs.guide)
	page.zone.scripts.OnClick(page.zone)
	local menu
	for _, r in ipairs(HB.UI.OpenMenu().rows) do if r:IsShown() and r.item and r.item.text == "Dungeons" then menu = r.item.submenu end end
	assert(menu, "a Dungeons menu")
	menu[1].pick(menu[1].value)
	eq(HB.Guide.Pick().dungeon .. " " .. tostring(HB.Guide.Pick().map), "717 nil", "the dungeon picked")
	eq(page.zone.label.text, "The Stockade", "shown")
	page.zone.scripts.OnClick(page.zone)   -- the open menu closes
	if not HB.UI.OpenMenu() then page.zone.scripts.OnClick(page.zone) end
	for _, r in ipairs(HB.UI.OpenMenu().rows) do
		if r:IsShown() and r.value == 1431 then r.scripts.OnClick(r) end
	end
	eq(HB.Guide.Pick().map .. " " .. tostring(HB.Guide.Pick().dungeon), "1431 nil", "a zone again")
end)

test("the Guide page's picker: a profession from the Professions menu, its step on the page, back to a zone", function()
	GetProfessions = function() return 1 end
	GetProfessionInfo = function() return "Skinning", 1, 20, 75, 1, 0, 393 end
	local page, tabs = guideLog({ db = { modules = { questlog = true, guides = true, professionguide = true } }, steps = {
		{ kind = "wait", profession = "Skinning", titles = { "Reach level 20" }, title = "Reach level 20", quests = {} } } })
	HB.Guide.Zones = function() return { { map = 1431, name = "Duskwood" } } end
	click(tabs.guide)
	eq(pageText(page), "Guide|Skinning: Reach level 20", "the step as one line")
	eq(page.skip:IsShown(), false, "nothing to skip to")
	page.zone.scripts.OnClick(page.zone)
	local menu
	for _, r in ipairs(HB.UI.OpenMenu().rows) do if r:IsShown() and r.item and r.item.text == "Professions" then menu = r.item.submenu end end
	assert(menu, "a Professions menu")
	eq(menu[1].text .. "," .. menu[2].text, "My professions,Skinning", "the toon's own")
	menu[2].pick(menu[2].value)
	eq(HB.Guide.Pick().profession, 393, "picked")
	eq(page.zone.label.text, "Skinning", "shown")
	menu[1].pick(menu[1].value)
	eq(HB.Guide.Pick().profession, 0, "all of them")
	eq(page.zone.label.text, "My professions", "shown")
	page.zone.scripts.OnClick(page.zone)
	if not HB.UI.OpenMenu() then page.zone.scripts.OnClick(page.zone) end
	for _, r in ipairs(HB.UI.OpenMenu().rows) do
		if r:IsShown() and r.value == 1431 then r.scripts.OnClick(r) end
	end
	eq(HB.Guide.Pick().map .. " " .. tostring(HB.Guide.Pick().profession), "1431 nil", "a zone again")
end)

test("the Guide page's picker says why it offers no dungeon: no list from QuestieDB, or an empty one", function()
	local page, tabs = guideLog()
	HB.Guide.Zones = function() return {} end
	local function dungeonRow()
		page.zone.scripts.OnClick(page.zone)
		local found
		for _, r in ipairs(HB.UI.OpenMenu().rows) do
			if r:IsShown() and r.item and r.item.text:find("^Dungeons") then found = r.item end
		end
		page.zone.scripts.OnClick(page.zone)   -- closed again
		return found
	end
	HB.QuestDB.Dungeons = function() return nil end
	click(tabs.guide)
	local found = dungeonRow()
	eq(found.text .. " " .. tostring(found.disabled), "Dungeons: QuestieDB's dungeon list not found true", "no list")
	HB.QuestDB.Dungeons = function() return {} end
	HB.Notify("GuideChanged")
	found = dungeonRow()
	eq(found.text .. " " .. tostring(found.disabled), "Dungeons: QuestieDB's dungeon list not found true", "an empty list")
end)

test("a long zone list goes in submenus, so every zone can be reached; the last band ends at the level cap", function()
	GetMaxPlayerLevel = function() return 62 end
	local page, tabs = guideLog()
	local zones = {}
	for i = 1, 50 do zones[i] = { map = 2000 + i, name = string.format("Zone %02d", i) } end
	HB.Guide.Zones = function() return zones end
	click(tabs.guide)
	page.zone.scripts.OnClick(page.zone)
	local shown = {}
	for _, r in ipairs(HB.UI.OpenMenu().rows) do if r:IsShown() then shown[#shown + 1] = r end end
	eq(#shown, 6, "the default, four parts and the dungeons row")
	eq(shown[5].item.text, "Zone 46 - Zone 50", "the last part")
	local last = shown[5].item.submenu[5]
	last.pick(last.value)
	eq(HB.Guide.Pick().map, 2050, "the last zone picked")
	page.levels.scripts.OnClick(page.levels)
	for _, r in ipairs(HB.UI.OpenMenu().rows) do
		if r.shown ~= false and r.value == 61 then r.scripts.OnClick(r) break end
	end
	eq(HB.Guide.Pick().min .. "-" .. HB.Guide.Pick().max, "61-62", "saved as shown")
	eq(page.levels.label.text, "61-62", "")
end)

test("switched off, the quest log is the game's", function()
	setup({ db = { modules = { questlog = false } } })
	local a = row(33)
	show({ a })
	eq(mark(a), nil, "no mark")
end)

test("the guide's two map tabs use the skin and keep their selection", function()
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		local f = create(kind, name, parent, template)
		if template == "LargeSideTabButtonTemplate" then
			f.HasAnySecretAspect = function() return false end
			f.Background = f:CreateTexture()
		end
		return f
	end
	local page, tabs = guideLog({ db = { modules = { questlog = true, guides = true, skins = true } } })
	CreateFrame = create
	eq(tabs.quests.Background.alpha, 0, "quest tab")
	eq(tabs.guide.Background.alpha, 0, "guide tab")
	click(tabs.guide)
	eq(tabs.guide.checked, true, "selection retained")
	eq(page:IsShown(), true, "guide opens")
end)

test("Skip on the last row: the page's content is as high as the button reaches", function()
	local page, tabs = guideLog({ steps = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 } } } })
	click(tabs.guide)
	assert(page.skip:IsShown(), "Skip on the only step")
	eq(page.content.height >= 16 - page.skip.point[5], true, "the content holds the whole button")
end)
