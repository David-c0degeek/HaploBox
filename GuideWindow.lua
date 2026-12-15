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

local W, PAD, LINE, SKIP_W = 300, 8, 14, 48
local NEXT = 3   -- the steps shown after the current one
local YELLOW, GREY, WHITE, BLUE = { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }, { 1, 1, 1 }, { 0.5, 0.8, 1 }
local win, ticker

-- whom a step's place belongs to: "Talk to <name>" for an NPC, "Use <name>" for an object;
-- nil when the place has no NPC or object, or its name is not known
local function whom(place)
	if not (place and place.id) then return nil end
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

-- the direction lines of a step: { text, colour, indent }
local VERB = { accept = "Accept: ", turnin = "Hand in: " }
local function directions(s)
	local out = {}
	local function add(text, colour, indent) out[#out + 1] = { text, colour, indent } end
	local talk = s.kind ~= "do" and whom(s.place)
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
	local n, y = 0, 0
	local function add(text, colour, indent, narrow)
		n = n + 1
		local fs = win.lines[n]
		if not fs then
			fs = HB.Style.Text(win.content, 11)
			fs:SetJustifyH("LEFT")
			win.lines[n] = fs
		end
		fs:SetWidth((narrow and width - SKIP_W - 4 or width) - (indent and 10 or 0))
		fs:SetText(text)
		fs:SetTextColor(unpack(colour))
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", indent and 10 or 0, -y)
		fs:Show()
		local top = y
		y = y + math.max(LINE, math.ceil(fs:GetStringHeight() or 0) + 2)
		return fs, top
	end
	win.skip:Hide()
	win.where = nil
	local s = steps[1]
	if not s then
		add("No guide steps", GREY)
	else
		local _, top = add(HB.Guide.Text(s), YELLOW, false, true)
		win.skip.step = s
		win.skip:ClearAllPoints()
		win.skip:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", 0, -top)
		win.skip:Show()
		for _, d in ipairs(directions(s)) do add(d[1], d[2], d[3]) end
		local where = whereText(s.place)
		if where then win.where = add(where, BLUE) end
		local waiting = HB.Guide.WaitingText()
		-- a newer ask runs: the names are from the last one, so the window says it asks
		if type(HB.Guide.Waiting()) == "table" and not HB.Guide.TeamStates() then waiting = "Asking the team" end
		if waiting then add(waiting, GREY) end
		for _, t in ipairs(HB.Guide.TeamStates() or {}) do add(teamLine(t, s), WHITE, true) end
		if steps[2] then add("Then:", GREY) end
		for i = 2, math.min(#steps, 1 + NEXT) do add(HB.Guide.Text(steps[i]), GREY, true) end
	end
	for i = n + 1, #win.lines do win.lines[i]:Hide() end
	win.content:SetHeight(y)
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
end

local function build()
	if win then return end
	win = HB.Unlock.Window("HaploBoxGuideWindow", { id = "guidewindow", title = "Guide",
		posKey = "guideWindowPos", defaultPoint = { "RIGHT", -260, 120 }, onShow = function()
			if not ticker then ticker = C_Timer.NewTicker(1, tick) end
			draw()
		end })
	win:SetSize(W, 240)
	win.lines = {}
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -30)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.skip = HB.UI.Button(win.content, "Skip", SKIP_W, LINE)
	win.skip:SetScript("OnClick", function(self) if self.step then HB.Guide.Skip(self.step) end end)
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

