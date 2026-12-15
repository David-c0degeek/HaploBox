-- The guide window (setting part "guidewindow"): HaploBox's own movable window with the
-- guide's current step as directions: whom to talk to, what to take, do or hand in with
-- this toon's progress, and where (zone, coordinates, the distance while on that map),
-- then the steps after it. It reads the same steps as the quest log's Guide page and the
-- tracker (HB.Guide) and keeps none of its own. On the leader with the guide's team mode,
-- each team toon's answer about the current step follows (a follower shows only its own).
local HB = HaploBox

local M = HB.NewModule("guidewindow", {
	title = "Guide window",
	help = "A movable window with the guide's current step as directions: whom to talk to, what to do and where. Needs the Guides part. /hb guide window opens it.",
	default = false,
})

local W, PAD, LINE = 300, 8, 14
local NAV_H, ICON_W, BAR_H = 20, 18, 6
local NEXT = 3   -- the steps shown after the current one
local GREY, WHITE, BLUE = { 0.6, 0.6, 0.6 }, { 1, 1, 1 }, { 0.5, 0.8, 1 }
local ICON = { accept = "QuestNormal", turnin = "QuestTurnin", ["do"] = "bonusobjectives-title-icon" }
local win, ticker

-- where a step is done: "Inside <dungeon>"; else on a step to take or hand in, "Talk to
-- <name>" for an NPC, "Use <name>" for an object; nil when none of them, or the name is not known
local function whom(s)
	local place = s.place
	if s.dungeon then
		local name = HB.QuestDB.Name("dungeon", s.dungeon)
		return name and "Inside " .. name
	end
	if s.kind == "do" or not (place and place.id) then return nil end
	local name = HB.QuestDB.Name(place.kind, place.id)
	if not name then return nil end
	return (place.kind == "object" and "Use " or "Talk to ") .. name
end

-- "<zone> x, y", and the distance in yards while the player is on the step's map
local function whereText(place)
	if not place then return nil end
	local text = string.format("%s %.1f, %.1f", HB.Guide.MapName(place.map), place.x * 100, place.y * 100)
	local map, x, y = HB.Kit.PlayerMapPosition()
	if map ~= place.map then return text end
	local w, h = HB.MinimapMath.MapSize(map)
	if not w then return text end
	return text .. string.format("  (%d yd)", math.floor(math.sqrt(((place.x - x) * w) ^ 2 + ((place.y - y) * h) ^ 2) + 0.5))
end

-- the guide arrow's next move on the way, when the arrow part runs and shows one
local function nextMove()
	local move = HB.GuideArrow and HB.GuideArrow.NextMove()
	return move and ("Next: " .. move)
end

-- the direction lines of a step: { text, colour, indented }
local VERB = { accept = "Accept: ", turnin = "Hand in: " }
local function directions(s)
	local out = {}
	local function add(text, colour, indent) out[#out + 1] = { text, colour, indent } end
	local talk = whom(s)
	if talk then add(talk, WHITE) end
	for i, id in ipairs(s.quests) do
		if s.kind == "do" then
			add(s.titles[i], WHITE)
			for _, o in ipairs(HB.QuestTargets.Objectives(id)) do add(o.text, o.finished and GREY or WHITE, true) end
		else
			add(VERB[s.kind] .. s.titles[i] .. (s.escort and " (escort)" or ""), WHITE, true)
		end
	end
	return out
end

-- a do step's share of finished objectives over its quests; nil for another step, with no
-- objectives, or when a quest's list was not read whole
local function progress(s)
	if s.kind ~= "do" then return nil end
	local done, all = 0, 0
	for _, id in ipairs(s.quests) do
		local objs, whole = HB.QuestTargets.Objectives(id)
		if not whole then return nil end
		for _, o in ipairs(objs) do
			all = all + 1
			if o.finished then done = done + 1 end
		end
	end
	if all > 0 then return done / all end
end

-- the navigation row's text: the current step's zone and the steps left
local function navText(steps)
	local s = steps[1]
	if not s then return "" end
	local zone = s.place and HB.Guide.MapName(s.place.map)
	local count = #steps == 1 and "1 step" or (#steps .. " steps")
	return zone and (zone .. "  (" .. count .. ")") or count
end

-- a team toon's line about the current step s: its name in class colour, then its answer;
-- behind on a do step: its objectives from its quest report
local ANSWER = { done = "|cff4ce64cdone|r", cannot = "cannot take it", unknown = "not known", [false] = "no answer" }
local BEHIND = { accept = "to take", turnin = "to hand in" }
local function teamLine(t, s)
	local who = HB.Style.ClassText(HB.ClassOf(t.name), HB.ShortName(t.name)) .. ": "
	if t.state ~= "behind" then return who .. ANSWER[t.state or false] end
	if s.kind ~= "do" then return who .. BEHIND[s.kind] end
	local parts = {}
	for _, id in ipairs(s.quests) do parts[#parts + 1] = HB.TeamQuests.Line(t.name, id):match("^%S+ (.*)$") end
	return who .. table.concat(parts, ", ")
end

-- blizzard: guide-window
local function draw()
	if not (win and win:IsShown()) then return end
	local steps = HB.Guide.Steps()
	local width = W - 2 * PAD - 10
	local text = win.text
	text:Start()
	local function add(s, colour, indent) return (text:Add(s, colour, indent, width - indent)) end
	local s = steps[1]
	win.nav:SetText(navText(steps))
	win.back:SetEnabled(HB.Guide.CanUndo())
	win.forward:SetEnabled(s ~= nil and not s.leader)   -- the leader's step is not this toon's to skip
	win.where, win.move = nil, nil
	win.band:Hide()
	win.icon:Hide()
	win.bar:Hide()
	if not s then
		add("No guide steps", GREY, 0)
	else
		-- the current step: a band with its kind's icon, where, then whom and what
		local where = whereText(s.place)
		if where then win.where = add(where, BLUE, ICON_W) end
		local moveText = nextMove()
		if moveText then win.move = add(moveText, BLUE, ICON_W) end
		local dirs = directions(s)
		for _, d in ipairs(dirs) do add(d[1], d[2], ICON_W + (d[3] and 10 or 0)) end
		if not where and #dirs == 0 then add(HB.Guide.Text(s), WHITE, ICON_W) end
		win.icon:SetAtlas(ICON[s.kind])
		win.icon:Show()
		win.band:SetColorTexture(HB.Style.Color("accent"))   -- the accent can change: set on each draw
		win.band:SetHeight(text.y + 2)
		win.band:Show()
		text.y = text.y + 4
		local share = progress(s)
		if share then
			win.bar:SetPoint("TOPLEFT", 0, -text.y)
			win.bar:SetStatusBarColor(HB.Style.Color("accent"))
			win.bar:SetValue(share)
			win.bar:Show()
			text.y = text.y + BAR_H + 4
		end
		local waiting = HB.Guide.WaitingText()
		-- a newer ask runs: the names are from the last one, so the window says it asks
		if type(HB.Guide.Waiting()) == "table" and not HB.Guide.TeamStates() then waiting = "Asking the team" end
		if waiting then add(waiting, GREY, 0) end
		for _, t in ipairs(HB.Guide.TeamStates() or {}) do add(teamLine(t, s), WHITE, 10) end
		if steps[2] then add("Then:", GREY, 0) end
		for i = 2, math.min(#steps, 1 + NEXT) do add(HB.Guide.Text(steps[i]), GREY, 10) end
	end
	win.content:SetHeight(text:End())
	win.scroll:UpdateBar()
end

-- many changes in one frame (quest log updates come in bursts) draw once
local drawPending = false
local function update()
	if drawPending then return end
	drawPending = true
	C_Timer.After(0, function()
		drawPending = false
		draw()
	end)
end

-- the distance changes as the player moves: the place line only, while the window shows
local function tick()
	local s = HB.Guide.Steps()[1]
	if win.where and s then win.where:SetText(whereText(s.place) or "") end
	local moveText = nextMove()
	if (moveText ~= nil) ~= (win.move ~= nil) then update()   -- a move line comes or goes: lay out again
	elseif moveText then win.move:SetText(moveText) end
end

local function build()
	if win then return end
	win = HB.Unlock.Window("HaploBoxGuideWindow", { id = "guidewindow", title = "Guide",
		posKey = "guideWindowPos", defaultPoint = { "RIGHT", -260, 120 }, onShow = function()
			if not ticker then ticker = C_Timer.NewTicker(1, tick) end
			draw()
		end })
	win:SetSize(W, 260)
	-- the navigation row: undo the last skip, the zone and the steps left, skip the step
	local function navButton(text, tip, click)
		local b = HB.UI.Button(win, text, NAV_H, NAV_H)
		b:SetScript("OnClick", click)
		b:HookScript("OnEnter", function(self)   -- hooked: the button keeps its hover look
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tip)
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		return b
	end
	win.back = navButton("<", "Undo last skip", function() HB.Guide.UndoSkip() end)
	win.back:SetPoint("TOPLEFT", PAD, -28)
	win.forward = navButton(">", "Skip step", function()
		local s = HB.Guide.Steps()[1]
		if s then HB.Guide.Skip(s) end
	end)
	win.forward:SetPoint("TOPRIGHT", -PAD, -28)
	win.nav = HB.Style.Text(win, 11)
	win.nav:SetPoint("LEFT", win.back, "RIGHT", 6, 0)
	win.nav:SetPoint("RIGHT", win.forward, "LEFT", -6, 0)
	win.nav:SetJustifyH("CENTER")
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -28 - NAV_H - 6)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.text = HB.UI.TextLines(win.content, 11, LINE)
	win.lines = win.text.lines
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	-- the current step's band, its kind's icon and its objectives' bar
	win.band = win.content:CreateTexture(nil, "BACKGROUND")
	win.band:SetPoint("TOPLEFT", 0, 2)
	win.band:SetPoint("RIGHT")
	win.band:SetAlpha(0.15)
	win.icon = win.content:CreateTexture(nil, "ARTWORK")
	win.icon:SetSize(ICON_W - 2, ICON_W - 2)
	win.icon:SetPoint("TOPLEFT", 0, 0)
	win.bar = CreateFrame("StatusBar", nil, win.content)
	win.bar:SetSize(W - 2 * PAD - 12, BAR_H)
	win.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	win.bar:SetMinMaxValues(0, 1)
	win.bar.bg = win.bar:CreateTexture(nil, "BACKGROUND")
	win.bar.bg:SetAllPoints()
	win.bar.bg:SetColorTexture(0, 0, 0, 0.5)
	win:HookScript("OnHide", function()
		if ticker then ticker:Cancel() end
		ticker = nil
	end)
end

-- Opens or closes the window; it needs the Guides part.
function M.Toggle()
	local guides = HB.GetModule("guides")
	if not (M.enabled and guides and guides.enabled) then
		HB.print("the guide window needs the Guides and Guide window parts")
		return
	end
	build()
	win:SetShown(not win:IsShown())
end
HB.GuideWindow = M

function HB.Test.GuideWindow() return win, ticker end

function M:OnEnable()
	self:RegisterCallback("GuideChanged", update)
	self:RegisterEvent("QUEST_LOG_UPDATE", update)
	self:RegisterCallback("TeamQuestsChanged", update)
	self:RegisterCallback("ProfileChanged", function() if win then HB.Unlock.PlaceWindow(win) end end)
end

