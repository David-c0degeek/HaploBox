-- The team in the game's quest log beside the world map, on the leader: each follower's
-- state on a quest at the right of its row where the row leaves room for it, and in the
-- row's tooltip always (with the last escort check); the row's menu shares the quest with
-- the team, abandons it on the team and checks escort readiness. Reads the followers'
-- quest reports (the team quest state part). With the guides part on, on every toon: a
-- Guide page of the log with the guide's steps.
local HB = HaploBox

local M = HB.NewModule("questlog", {
	home = "quests",
	title = "Team in the quest log",
	help = "The leader's quest log shows each follower's state on every quest: + done, objectives done of all, - not on it, ? not known yet. Hover a quest for each follower's objectives.",
	default = false,
})

local GAP = 4
local marks = setmetatable({}, { __mode = "k" })   -- the game's quest row -> our mark on it

-- the followers the leader has reports from; none on a follower or without the reports part
local function on(id)
	local m = HB.GetModule(id)
	return m ~= nil and m.enabled
end

local function followers()
	if not (on("teamquests") and HB.IAmLeader()) then return {} end
	return HB.TeamMembersInGroup("any")
end

-- a follower's state on a quest in a few letters: its initial in class colour, then + done,
-- objectives finished of all, - not on it, ? not known
local function token(name, questID)
	local kind, q = HB.TeamQuests.State(name, questID)
	local state = "?"
	if kind == "done" then
		state = "+"
	elseif kind == "none" then
		state = "-"
	elseif kind == "on" and q.objectives and #q.objectives > 0 then
		local done = 0
		for _, o in ipairs(q.objectives) do
			if o.have >= o.need then done = done + 1 end
		end
		state = done .. "/" .. #q.objectives
	end
	local initial = HB.ShortName(name):match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
	return HB.Style.ClassText(HB.ClassOf(name), initial) .. state
end

local function number(obj, method) return HB.Read("number", obj[method], obj) end

-- The x offset from the row's right edge where a mark of that width ends, or nil when the
-- row has no room: the title must be one line and the mark fits between its end and the
-- leftmost native piece shown right of it. Anything unreadable, a piece of the row's template
-- included, means no room.
-- blizzard: quest-log-team
local PIECES = { "TagText", "TagTexture", "StorylineTexture", "Checkbox" }
-- blizzard: quest-log-team
local function room(row, width)
	local text = HB.ReadField(row, "Text", "table")
	if not text or number(text, "GetNumLines") ~= 1 then return nil end
	local left, used, right = number(text, "GetLeft"), number(text, "GetStringWidth"), number(row, "GetRight")
	if not (left and used and right) then return nil end
	local edge
	for _, key in ipairs(PIECES) do
		local piece = HB.ReadField(row, key, "table")
		if not piece then return nil end
		local shown = HB.Call(piece.IsShown, piece)
		if shown == true then
			local l = number(piece, "GetLeft")
			if not l then return nil end
			edge = math.min(edge or l, l)
		elseif shown ~= false then
			return nil
		end
	end
	if not edge or edge - GAP - width < left + used + GAP then return nil end
	return edge - GAP - right
end

local pass
-- blizzard: quest-log-team
local function draw(row, names)
	local questID = HB.ReadField(row, "questID", "number")
	if not (questID and questID > 0 and HB.Skins.AnchorSafe(row)) then return end
	local mark = marks[row]
	if not mark then
		if InCombatLockdown() then HB.AfterCombat(M, pass) return end
		mark = HB.Style.Text(row, 10)
		mark:Hide()
		marks[row] = mark
	end
	local parts = {}
	for _, name in ipairs(names) do parts[#parts + 1] = token(name, questID) end
	mark:SetText(table.concat(parts, " "))
	local x = room(row, mark:GetStringWidth())
	if not x then return end
	mark:ClearAllPoints()
	mark:SetPoint("TOPRIGHT", row, "TOPRIGHT", x, -8)   -- level with the title's first line
	mark:Show()
end

-- Every mark hidden, then drawn again on the rows the log shows now: the game reuses its
-- rows for other quests on each layout.
-- blizzard: quest-log-team
pass = function()
	for _, mark in pairs(marks) do mark:Hide() end
	local names = followers()
	if #names == 0 then return end
	local pool = HB.ReadField(QuestScrollFrame, "titleFramePool", "table")
	local active = pool and HB.ReadField(pool, "EnumerateActive", "function")
	if not active then return end
	for row in active(pool) do draw(row, names) end
end

-- blizzard: quest-log-team
local function redraw()
	if HB.Call(QuestScrollFrame.IsVisible, QuestScrollFrame) == true then pass() end
end

-- blizzard: quest-log-team
local function onEnter(_, _, questID)
	local names = followers()
	if #names == 0 or type(questID) ~= "number" then return end
	GameTooltip:AddLine(" ")
	for _, name in ipairs(names) do GameTooltip:AddLine(HB.TeamQuests.Line(name, questID), 0.8, 0.8, 0.8) end
	local escort = on("escorts") and HB.Escorts.Last(questID)
	if escort then
		GameTooltip:AddLine("Escort check: " .. table.concat(escort, ", "), 1, 0.82, 0, true)
	end
	GameTooltip:Show()
end

-- a follower whose current report says it is not on the quest
local function lacking(names, questID)
	for _, name in ipairs(names) do
		if HB.TeamQuests.State(name, questID) == "none" then return true end
	end
	return false
end

-- The team's actions on a quest row's menu, on the leader.
-- blizzard: quest-log-team
local function teamMenu(owner, root)
	local questID = HB.ReadField(owner, "questID", "number")
	local names, key = followers(), HB.LeadingKey()
	if not (HB.QuestDB.IsID(questID) and #names > 0 and key) then return end
	-- a menu left open acts only while the lead it was offered in holds
	local function still() return HB.LeadingKey() == key end
	local quests, escort = on("quests"), on("escorts") and HB.QuestDB.StartsForGroup(questID) == true
	if not (quests or escort) then return end
	root:CreateDivider()
	if quests then
		local share = root:CreateButton("Share with the team", function()
			if still() and lacking(followers(), questID) then
				HB.Quests.Share(questID)
			else
				HB.print("|cffffaa00not shared:|r the lead or the team changed, or every follower has it now")
			end
		end)
		share:SetEnabled(lacking(names, questID))
		root:CreateButton("Abandon on the team", function() HB.Quests.AbandonOnTeam(questID, key) end)
	end
	if escort then
		root:CreateButton("Check escort readiness", function()
			if still() then HB.Escorts.Check(questID) else HB.print("escort check: the lead or the group changed") end
		end)
	end
end

-- ---------------------------------------------------------------- the Guide page
-- Camelot hides the log's own side tabs; HaploBox puts two of its own in their place: Quests
-- (the list, the game's view, never switched by HaploBox) and Guide, a page of HaploBox's
-- over the list and the details. Only HaploBox's own frames are shown or hidden here.
local NEXT = 10                                  -- the steps after the current one on the page
local PAGE_LEVEL = 120   -- over the list: above its own children (the scrollbar) and the details'
                         -- children (fixed frame levels 50 and 100)
local YELLOW, GREY, BLUE = HB.Style.COLORS.gold, HB.Style.COLORS.textDim, HB.Style.COLORS.info
local SKIP_W, LINE, PAD = 48, 14, HB.Style.INSET
local BAND, PICKER_H = 5, 26   -- the picker's level bands; its row's height
local ZONES_PER_MENU = 15       -- HaploBox's menu does not scroll: longer zone lists go in submenus
local tabs, page
local ANY = -1   -- the level choice of every level (the pick's any)
local detail   -- the quest the game's details showed when the page opened

-- blizzard: quest-log-team
local function drawPage()
	if not (page and page:IsShown()) then return end
	local steps = on("guides") and HB.Guide.Steps() or {}
	local width = (HB.Read("number", page.GetWidth, page) or 0) - 2 * PAD - 10   -- laid out once shown
	page.content:SetWidth(width)
	local text = page.text
	text:Start()
	local function add(s, colour, indent, narrow)
		local _, top = text:Add(s, colour, indent and 10 or 0, (narrow and width - SKIP_W - 4 or width) - (indent and 10 or 0))
		return top
	end
	local pick = HB.Guide.Pick() or {}
	page.zones, page.dungeons = HB.Guide.Zones(), HB.QuestDB.Dungeons()   -- nil: the quest facts have no list
	local zoneText = { [0] = "Current zone" }   -- a dungeon's value is its id negated
	for _, z in ipairs(page.zones) do zoneText[z.map] = z.name end
	for _, d in ipairs(page.dungeons or {}) do zoneText[-d.id] = d.name end
	-- a profession's value is "p" and its skill line, 0 for all of the toon's
	page.professions = on("professionguide") and HB.ProfessionGuide.Mine() or {}
	zoneText.p0 = "My professions"
	if pick.profession and pick.profession ~= 0 then zoneText["p" .. pick.profession] = HB.ProfessionGuide.Name(pick.profession) end
	-- a route's value is "r" and its key; the toon's own route first
	page.routes = on("routeguide") and HB.RouteGuide.Routes() or {}
	local mine = on("routeguide") and HB.RouteGuide.Default(false)
	table.sort(page.routes, function(a, b)
		if (a.key == mine) ~= (b.key == mine) then return a.key == mine end
		return a.key < b.key
	end)
	for _, r in ipairs(page.routes) do
		r.name = r.key:gsub("(%u%l+)$", " %1") .. (r.hours and (" (about " .. r.hours .. " hours)") or "")
		zoneText["r" .. r.key] = r.name
	end
	page.zone.choiceText = zoneText
	-- a picked dungeon the quest facts do not know shows as the zone the guide then uses
	page.zone:SetValue(pick.route and "r" .. pick.route or pick.profession and "p" .. pick.profession or pick.dungeon and zoneText[-pick.dungeon] and -pick.dungeon or pick.map or 0)
	page.levels:SetValue(pick.any and ANY or pick.min or 0)
	page.off:SetText(HB.Guide.Off() and "On" or "Off")
	page.skip:Hide()
	add("Guide", BLUE)
	if #steps == 0 then add(HB.Guide.Off() and "Guide off" or "No guide steps", GREY) end
	for i = 1, math.min(#steps, 1 + NEXT) do
		local skippable = i == 1 and HB.Guide.CanSkip(steps[1])
		local top = add(HB.Guide.Text(steps[i]), i == 1 and YELLOW or GREY, i > 1, skippable)
		if skippable then
			page.skip.step = steps[1]
			page.skip:ClearAllPoints()
			page.skip:SetPoint("TOPRIGHT", page.content, "TOPRIGHT", 0, -top)
			page.skip:Show()
			text.y = math.max(text.y, top + HB.UI.SLIM_H)   -- the row is as high as the button
			local waiting = HB.Guide.WaitingText()
			if waiting then add(waiting, GREY, true) end
		end
	end
	page.content:SetHeight(text:End())
	page.scroll:UpdateBar()
end

-- the Guide page shown or the list (the page hidden); the tabs say which
-- blizzard: quest-log-team
local function showGuide(shown)
	if not page then return end
	if shown then detail = HB.ReadField(QuestMapFrame.DetailsFrame, "questID", "number") end
	page:SetShown(shown)
	tabs.quests:SetChecked(not shown)
	tabs.guide:SetChecked(shown)
	drawPage()
end

-- blizzard: quest-log-team
local function buildGuide()
	if page then return end
	if InCombatLockdown() then HB.AfterCombat("questlogGuide", buildGuide) return end
	local list = HB.ReadField(QuestMapFrame, "QuestsFrame", "table")
	local scroll = list and HB.ReadField(list, "ScrollFrame", "table")
	local contents = HB.ReadField(QuestMapFrame, "ContentsAnchor", "table")
	if not (scroll and contents and HB.Skins.AnchorSafe(QuestMapFrame) and HB.Skins.AnchorSafe(list)
		and HB.Skins.AnchorSafe(scroll) and HB.Skins.AnchorSafe(contents)) then return end
	local x, y = QuestMapFrameOverrides.GetQuestsTabAnchorOffset()
	tabs = {}
	tabs.quests = CreateFrame("Frame", nil, QuestMapFrame, "LargeSideTabButtonTemplate")
	tabs.quests:SetPoint("TOPLEFT", QuestMapFrame, "TOPRIGHT", x, y)
	tabs.guide = CreateFrame("Frame", nil, QuestMapFrame, "LargeSideTabButtonTemplate")
	tabs.guide:SetPoint("TOP", tabs.quests, "BOTTOM", 0, -3)
	for key, t in pairs(tabs) do
		local icon = key == "quests" and "questlog-tab-icon-quest" or "questlog-tab-icon-maplegend"
		t.activeAtlas, t.inactiveAtlas = icon, icon .. "-inactive"
		if on("skins") then HB.Skins.SideTab(t) end
		t.tooltipText = key == "quests" and "Quests" or "Guide"
		t:SetCustomOnMouseUpHandler(function(_, button, upInside)
			if button == "LeftButton" and upInside then showGuide(key == "guide") end
		end)
	end
	page = CreateFrame("Frame", nil, QuestMapFrame)
	-- under the list's search row, which can draw over a frame of any level; the list ends
	-- short of the log's right edge, its scrollbar sits in that strip
	page:SetPoint("TOPLEFT", scroll)
	page:SetPoint("BOTTOMRIGHT", contents)
	page:SetFrameLevel((HB.Read("number", list.GetFrameLevel, list) or 0) + PAGE_LEVEL)
	page:EnableMouse(true)
	page:EnableMouseWheel(true)
	HB.Style.Border(page, "bgSolid", "border")
	page:SetScript("OnHide", function() showGuide(false) end)   -- the log closed: the list next time
	-- the picker: a zone and a level band, each with the guide's default first
	local bandHigh = {}   -- a band's first level -> its last, as shown
	local function pickWith(field)
		return function(v)
			local p = HB.Guide.Pick() or {}
			p.profession, p.route = nil, nil   -- a zone or a level range: the quest guide again
			if type(v) == "string" and v:sub(1, 1) == "r" then
				p = { route = v:sub(2) }
			elseif type(v) == "string" then
				p = { profession = tonumber(v:sub(2)) }
			elseif field == "map" then   -- a zone, a dungeon (its id negated) or the current zone
				p.map, p.dungeon = v > 0 and v or nil, v < 0 and -v or nil
			else
				p.any = v == ANY or nil
				p.min, p.max = v > 0 and v or nil, bandHigh[v]
			end
			HB.Guide.SetPick(p)
		end
	end
	local pickZone = pickWith("map")
	page.zone = HB.UI.Dropdown(page, 112, {}, {}, pickZone)
	page.zone:SetPoint("TOPLEFT", PAD, -PAD)
	page.zone:SetScript("OnClick", function(self)
		local function item(map, name)
			return { text = name, value = map, current = map == self.value, pick = pickZone }
		end
		local items = { item(0, "Current zone") }
		local zones = page.zones or {}
		for i = 1, #zones, ZONES_PER_MENU do
			local part = {}
			for j = i, math.min(i + ZONES_PER_MENU - 1, #zones) do part[#part + 1] = item(zones[j].map, zones[j].name) end
			if #zones <= ZONES_PER_MENU then
				for _, it in ipairs(part) do items[#items + 1] = it end
			else
				items[#items + 1] = { text = part[1].text .. " - " .. part[#part].text, submenu = part }
			end
		end
		local dungeons = {}
		for _, d in ipairs(page.dungeons or {}) do dungeons[#dungeons + 1] = item(-d.id, d.name) end
		if #dungeons == 0 then
			items[#items + 1] = { text = HB.QuestDB.Native() and "Dungeons: not in HaploBox's quest facts yet"
				or "Dungeons: QuestieDB's dungeon list not found", disabled = true }
		else
			items[#items + 1] = { text = "Dungeons", submenu = dungeons }
		end
		if #page.professions > 0 then
			local mine = { item("p0", "My professions") }
			for _, p in ipairs(page.professions) do mine[#mine + 1] = item("p" .. p.line, p.name) end
			items[#items + 1] = { text = "Professions", submenu = mine }
		end
		if #(page.routes or {}) > 0 then
			local routes = {}
			for _, r in ipairs(page.routes) do routes[#routes + 1] = item("r" .. r.key, r.name) end
			items[#items + 1] = { text = "Levelling routes", submenu = routes }
		end
		HB.UI.ShowMenu(self, items, { width = self:GetWidth() or 160 })
	end)
	local top = HB.Read("number", GetMaxPlayerLevel) or 60
	local bands, bandText = { 0, ANY }, { [0] = "Your level", [ANY] = "Any level" }
	for low = 1, top, BAND do
		bands[#bands + 1] = low
		bandHigh[low] = math.min(low + BAND - 1, top)
		bandText[low] = low .. "-" .. bandHigh[low]
	end
	page.levels = HB.UI.Dropdown(page, 76, bands, bandText, pickWith("levels"))
	page.levels:SetPoint("LEFT", page.zone, "RIGHT", 6, 0)
	page.off = HB.UI.Button(page, "Off", 34)   -- the guide on this character
	page.off:SetPoint("LEFT", page.levels, "RIGHT", 6, 0)
	page.off:SetScript("OnClick", function() HB.Guide.SetOff(not HB.Guide.Off()) end)
	if HB.IsModuleOn("guidewindow") then   -- enabled after this part (load order)
		page.window = HB.UI.Button(page, "Window", 58)
		page.window:SetPoint("LEFT", page.off, "RIGHT", 6, 0)
		page.window:SetScript("OnClick", function() HB.GuideWindow.Toggle() end)
	end
	page.scroll = HB.UI.ScrollArea(page)
	page.scroll:SetPoint("TOPLEFT", PAD, -PAD - PICKER_H)
	page.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	page.content = CreateFrame("Frame", nil, page.scroll)
	page.content:SetHeight(1)
	page.scroll:SetScrollChild(page.content)
	page.text = HB.UI.TextLines(page.content, 11, LINE)
	page.lines = page.text.lines
	page.skip = HB.UI.Button(page.content, "Skip", SKIP_W, HB.UI.SLIM_H)
	page.skip:SetScript("OnClick", function(self) if self.step then HB.Guide.Skip(self.step) end end)
	page:Hide()
	showGuide(false)
end

-- An opened quest's details close the page: another quest's details, or any quest opened
-- by name (QuestMapFrame_OpenToQuestDetails); the game showing the same details again does not.
-- blizzard: quest-log-team
local function onDetails(questID)
	if page and page:IsShown() and questID ~= detail then showGuide(false) end
end
-- blizzard: quest-log-team
local function onOpenDetails()
	if page and page:IsShown() then showGuide(false) end
end

function HB.Test.QuestLogGuide() return page, tabs end

HB.Test.QuestLogMarks = marks

function M:OnEnable()
	-- blizzard: quest-log-team
	if type(QuestLogQuests_Update) ~= "function" or type(QuestScrollFrame) ~= "table"
		or type(Menu) ~= "table" or type(Menu.ModifyMenu) ~= "function" then
		HB.print("the quest log has changed: the team is not shown in it")
		return
	end
	self:RegisterCallback("TeamQuestsChanged", redraw)
	self:RegisterCallback("TeamChanged", redraw)
	self:RegisterCallback("StyleChanged", redraw)   -- a new font changes a mark's width
	hooksecurefunc("QuestLogQuests_Update", pass)   -- blizzard: quest-log-team
	EventRegistry:RegisterCallback("QuestMapLogTitleButton.OnEnter", onEnter, M)   -- blizzard: quest-log-team
	Menu.ModifyMenu("MENU_QUEST_MAP_LOG_TITLE", teamMenu)   -- blizzard: quest-log-team
	if not HB.IsModuleOn("guides") then return end   -- the guides part starts after this one
	-- blizzard: quest-log-team
	if type(QuestMapFrame) ~= "table" or type(QuestMapFrame_ShowQuestDetails) ~= "function"
		or type(QuestMapFrame_OpenToQuestDetails) ~= "function"
		or type(QuestMapFrameOverrides) ~= "table" or type(QuestMapFrameOverrides.GetQuestsTabAnchorOffset) ~= "function" then
		HB.print("the quest log has changed: the guide is not shown in it")
		return
	end
	self:RegisterCallback("GuideChanged", drawPage)
	hooksecurefunc("QuestMapFrame_ShowQuestDetails", onDetails)   -- blizzard: quest-log-team
	hooksecurefunc("QuestMapFrame_OpenToQuestDetails", onOpenDetails)   -- blizzard: quest-log-team
	buildGuide()
end
