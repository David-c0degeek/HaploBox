-- The guide window (setting part "guidewindow"): HaploBox's own movable window with the
-- guide's current step as a card: a small label for the kind of step, a headline saying what
-- or whom, the place (zone, coordinates, and while on that map the distance and the compass
-- direction), the way when the guide arrow names one, the quests and their objectives with
-- the counts in a column at the right, then the steps after it, numbered. It reads the same
-- steps as the quest log's Guide page and the tracker (HB.Guide) and keeps none of its own.
-- On the leader with the guide's team mode, each team toon's answer about the current step
-- follows (a follower shows only its own). Under each quest of the current step its objective
-- text and its tip (GuideTips.lua), and above the card buttons for the step's quest items
-- this toon can use now.
local HB = HaploBox

local M = HB.NewModule("guidewindow", {
	home = "quests",
	title = "Guide window",
	help = "A movable window with the guide's current step: what to do, whom to see and where, then the next steps. Needs the Guides part. /hb guide window opens it.",
	default = false,
})

local W, PAD, LINE = 300, HB.Style.INSET, 16
local NAV_H, ICON_W, BAR_H = 20, 18, 6
local LABEL_SIZE, LABEL_H = 10, 16   -- the kind label's font and its row
local HEAD_SIZE, HEAD_H = 15, 22     -- the headline's font and its least height
local COUNT_W, NAME_W = 56, 110      -- the right column: an objective's count, a next step's NPC
local NEAR = 5   -- within this many yards the place line names no direction
local ITEMS, ITEM_SIZE = 3, 24   -- item buttons at most, and their size
local NEXT = 3   -- the steps shown after the current one
local GREY, WHITE = HB.Style.COLORS.textDim, HB.Style.COLORS.text
-- the label over a step's headline, by its kind; a kind not listed reads STEP
local LABEL = { accept = "ACCEPT QUEST", turnin = "HAND IN", ["do"] = "OBJECTIVES", level = "LEVEL", dungeon = "DUNGEON",
	travel = "TRAVEL", flight = "FLIGHT PATH", bind = "BIND", hearth = "HEARTH",
	train = "LEARN", buy = "BUY", craft = "MAKE", gather = "GATHER", wait = "WAIT" }
-- before a finished objective
local DONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "
local ICON = { accept = "QuestNormal", turnin = "QuestTurnin", ["do"] = "bonusobjectives-title-icon" }
local win, ticker
local holder   -- the item buttons' frame, made with the first item to show

-- where a step is done: "Inside <dungeon>"; else on a step to take or hand in the name of
-- its NPC or object; nil when none of them, or the name is not known
local function whom(s)
	local place = s.place
	if s.dungeon then
		local name = HB.QuestDB.Name("dungeon", s.dungeon)
		return name and "Inside " .. name
	end
	if s.kind == "do" or s.kind == "gather" or not (place and place.id) then return nil end
	return HB.QuestDB.Name(place.kind, place.id)
end

-- "<zone> x, y", with named in front the place's NPC or object when its name is known; while
-- the player is on the step's map also the distance in yards and, past NEAR, the compass
-- direction (a map's x grows east, its y south)
local COMPASS = { [0] = "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
local function whereText(place, named)
	if not place then return nil end
	local text = string.format("%s %d, %d", HB.Guide.MapName(place.map), math.floor(place.x * 100 + 0.5), math.floor(place.y * 100 + 0.5))
	local name = named and place.id and HB.QuestDB.Name(place.kind, place.id)
	if name then text = name .. " - " .. text end
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	if map ~= place.map then return text end
	local w, h = HB.MinimapMath.MapSize(map)
	if not w then return text end
	local east, south = (place.x - x) * w, (place.y - y) * h
	local yards = math.sqrt(east ^ 2 + south ^ 2)
	text = text .. string.format(" - %d yd", math.floor(yards + 0.5))
	if yards <= NEAR then return text end
	return text .. " " .. COMPASS[math.floor(math.deg(math.atan2(east, -south)) / 45 + 0.5) % 8]
end

-- the guide arrow's next move on the way, when the arrow part runs and names a hop, a flight
-- or a zone to cross; its bare "straight" adds nothing to the place line
local function wayText()
	if not HB.GuideArrow then return nil end
	local move, bare = HB.GuideArrow.NextMove()
	return move and not bare and ("Way: " .. move) or nil
end

-- a quest's objective text: the game's for a quest in the log, else the quest facts'; {} for none
-- blizzard: guide-window
local function questText(id)
	local index = HB.QuestTargets.LogIndex(id)
	if index and index > 0 then
		local ok, _, objectives = HB.PCall(GetQuestLogQuestText, index)
		objectives = ok and HB.Readable(objectives, "string")
		if objectives and objectives ~= "" then return { objectives } end
	end
	local details = HB.QuestDB.Details(id)
	return details and details.text or {}
end

-- a quest's objective text, then its tip, as detail lines
local function aboutQuest(add, id)
	for _, line in ipairs(questText(id)) do add(line, GREY) end
	local tip = HB.GuideTips[id]
	if tip then add("Tip: " .. tip, HB.Style.COLORS.gold) end
end

local function questLine(s, i) return HB.Guide.QuestTitle(s, i) .. (s.escort and s.kind ~= "do" and " (escort)" or "") end

-- a step's headline: a profession's or a route's own step by its title; else whom to see
-- (the label says what for); else its one quest, or how many quests wait there.
-- Second: the headline does not name the place's NPC or object. Third: it is the one quest.
local function headline(s)
	if s.profession or #s.quests == 0 then return s.title or HB.Guide.Text(s), true end
	local who = whom(s)
	if who then return who, false end
	if #s.quests > 1 then return #s.quests .. " quests here", true end
	return questLine(s, 1), true, true
end

-- the lines under a step's place: { text, colour, right }; right is a count for the column
-- at the right. single: the headline is the one quest already. accent: the colour of a
-- quest to take or hand in.
local function details(s, single, accent)
	local out = {}
	local function add(text, colour, right) out[#out + 1] = { text, colour, right } end
	if s.profession then
		if s.why then add(s.why, WHITE) end
		for _, line in ipairs(HB.ProfessionGuide.Lines(s)) do add(line, GREY) end
	end
	for i, id in ipairs(s.quests) do
		if not single then add(questLine(s, i), s.kind == "do" and WHITE or accent) end
		if s.kind == "do" then
			aboutQuest(add, id)
			for _, o in ipairs(HB.QuestTargets.Objectives(id)) do
				-- "Wolf Pelt: 3/10": the count goes to the column; a line that is only a count stays whole
				local what, count = o.text:match("^(.-):?%s*(%d+/%d+)$")
				if not what or what == "" then what, count = o.text, nil end
				add((o.finished and DONE or "") .. what, o.finished and GREY or WHITE, count)
			end
		elseif s.kind == "accept" then
			if HB.QuestDB.Native() and HB.QuestTargets.Eligible(id) == nil then add("not sure this character can take it", GREY) end
			aboutQuest(add, id)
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

-- the navigation row's texts: the profession, the route or the zone of the current step; and
-- a route's step number of its whole, else the steps left
local function navText(steps)
	local s = steps[1]
	if not s then return "", "" end
	local title = s.profession or s.route and HB.RouteGuide.Name(s.route) or s.place and HB.Guide.MapName(s.place.map) or ""
	if s.route and s.index and s.total then return title, ("Step %d of %d"):format(s.index, s.total) end
	return title, #steps .. " left"
end

-- a team toon's line about the current step s: its name in class colour, then its answer;
-- behind on a do step: its objectives from its quest report
local ANSWER = { done = "|cff4ce64cdone|r", cannot = "cannot take it", unknown = "not known", [false] = "no answer" }
local BEHIND = { accept = "to take", turnin = "to hand in" }
local function teamLine(t, s)
	local who = HB.Style.ClassText(HB.ClassOf(t.name), HB.TeamDisplayName(t.name)) .. ": "
	if t.state ~= "behind" then return who .. ANSWER[t.state or false] end
	if s.kind ~= "do" then return who .. BEHIND[s.kind] end
	local parts = {}
	for _, id in ipairs(s.quests) do parts[#parts + 1] = HB.TeamQuests.Progress(t.name, id) end
	return who .. table.concat(parts, ", ")
end

-- the step's quest items this toon can use now, at most ITEMS, each once: the game's quest
-- item, then the ones the quest facts name
-- blizzard: guide-window
local function stepItems(s)
	local out, seen = {}, {}
	local count = C_Item and C_Item.GetItemCount
	local function add(id)
		if not id or seen[id] or #out >= ITEMS then return end
		seen[id] = true
		if HB.ItemSpell(id) and (HB.Read("number", count, id) or 0) > 0 then out[#out + 1] = id end
	end
	for _, quest in ipairs(s and s.quests or {}) do
		local index = HB.QuestTargets.LogIndex(quest)
		if index and index > 0 then
			local link = HB.Call(GetQuestLogSpecialItemInfo, index)
			add(type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil)
		end
		for _, id in ipairs(HB.QuestDB.Items(quest) or {}) do add(id) end
	end
	return out
end

-- an item button: a secure button, so a click uses the item, also in combat
-- blizzard: guide-window
local function itemButton(i)
	local b = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")  -- blizzard: secure-templates
	b:SetSize(ITEM_SIZE, ITEM_SIZE)
	b:SetPoint("TOPLEFT", (i - 1) * (ITEM_SIZE + 4), 0)
	-- both edges: the button acts on the one the game's "cast on key down" setting picks
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "item")
	HB.Style.Border(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.count = HB.Style.Text(b, 10)
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:SetScript("OnEnter", function(self)
		if not (GameTooltip and self.itemID) then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	return b
end

-- The item buttons over the window's item strip. They are secure: a secure child or anchor
-- would make the window itself protected in combat, so they sit on UIParent, placed at the
-- strip's screen position at the window's scale. Changed out of combat only; in combat they
-- stay as they are until it ends.
local function syncItems()
	if not win then return end
	if InCombatLockdown() then
		HB.AfterCombat("guideItems", syncItems)
		return
	end
	local list = win:IsShown() and stepItems(HB.Guide.Steps()[1]) or {}
	if #list > 0 and not holder then
		holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(ITEMS * (ITEM_SIZE + 4), ITEM_SIZE)
		holder.buttons = {}
		for i = 1, ITEMS do holder.buttons[i] = itemButton(i) end
	end
	local shown = #list > 0
	if shown ~= (win.itemsShown or false) then
		win.itemsShown = shown
		win.scroll:SetPoint("TOPLEFT", PAD, -28 - NAV_H - 6 - (shown and ITEM_SIZE + 6 or 0))
	end
	if not holder then return end
	for i, b in ipairs(holder.buttons) do
		local id = list[i]
		b.itemID = id
		if id then
			b:SetAttribute("item", "item:" .. id)
			b.icon:SetTexture(HB.Call(C_Item and C_Item.GetItemIconByID, id))
			local n = HB.Read("number", C_Item.GetItemCount, id) or 0
			b.count:SetText(n > 1 and n or "")
		end
		b:SetShown(id ~= nil)
	end
	if not shown then
		holder:Hide()
		return
	end
	holder:SetScale(win:GetEffectiveScale() / UIParent:GetEffectiveScale())
	holder:SetFrameStrata(win:GetFrameStrata())
	holder:SetFrameLevel(win:GetFrameLevel() + 5)
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", win.strip:GetLeft(), win.strip:GetTop())
	holder:Show()
end

-- blizzard: guide-window
local function draw()
	if not (win and win:IsShown()) then return end
	local steps = HB.Guide.Steps()
	local width = W - 2 * PAD - 10
	local text, right = win.text, win.right
	text:Start()
	right:Start()
	-- a line at x; with a text for the right column of that width, it stands at the line's
	-- top and the row is as high as the taller of the two
	local function add(str, colour, x, rightText, rightWidth)
		local fs, top = text:Add(str, colour, x, width - x - (rightText and rightWidth + 6 or 0))
		if rightText then
			right.y = top
			right:Add(rightText, colour, width - rightWidth, rightWidth):SetJustifyH("RIGHT")
			text.y = math.max(text.y, right.y)
		end
		return fs
	end
	local s = steps[1]
	local title, count = navText(steps)
	win.nav:SetText(title)
	win.count:SetText(count)
	win.back:SetEnabled(HB.Guide.CanUndo())
	win.forward:SetEnabled(s ~= nil and HB.Guide.CanSkip(s))
	win.where, win.move = nil, nil
	for _, part in ipairs({ win.icon, win.bar, win.label, win.head, win.rule }) do part:Hide() end
	if HB.QuestDB.Native() and not (s and (s.profession or s.route)) then add("HaploBox facts: class limits and quest gates are not known yet", GREY, 0) end
	if not s then
		add(HB.Guide.Off() and "Guide off: /hb guide on" or "No guide steps", GREY, 0)
	else
		-- the current step's card: the kind's icon and label, the headline, where, the way, the details
		local accent = { HB.Style.Color("accent") }   -- the accent can change: read on each draw
		local top = text.y
		win.icon:SetAtlas(ICON[s.kind] or ICON["do"])   -- a profession's step has no icon of its own
		win.icon:SetPoint("TOPLEFT", 0, -top)
		win.icon:Show()
		win.label:SetText(LABEL[s.kind] or "STEP")
		win.label:SetTextColor(accent[1], accent[2], accent[3])
		win.label:SetPoint("TOPLEFT", ICON_W, -top - 2)
		win.label:Show()
		local head, unnamed, single = headline(s)
		win.head:SetWidth(width)
		win.head:SetText(head)
		win.head:SetPoint("TOPLEFT", 0, -top - LABEL_H)
		win.head:Show()
		text.y = top + LABEL_H + math.max(HEAD_H, math.ceil(win.head:GetStringHeight() or 0) + 2)
		local where = whereText(s.place, unnamed)
		if where then win.where = add(where, GREY, 0) end
		local way = wayText()
		if way then win.move = add(way, GREY, 0) end
		text.y = text.y + 6
		for _, d in ipairs(details(s, single, accent)) do add(d[1], d[2], 0, d[3], COUNT_W) end
		text.y = text.y + 4
		local share = progress(s)
		if share then
			win.bar:SetPoint("TOPLEFT", 0, -text.y)
			win.bar:SetStatusBarColor(accent[1], accent[2], accent[3])
			win.bar:SetValue(share)
			win.bar:Show()
			text.y = text.y + BAR_H + 4
		end
		local waiting, states = HB.Guide.Waiting(), HB.Guide.TeamStates()
		if states then
			if #waiting > 0 then add("Waiting for " .. #waiting .. " of " .. (#states + 1), GREY, 0) end
			for _, t in ipairs(states) do add(teamLine(t, s), WHITE, 10) end
		elseif waiting then
			add("Asking the team", GREY, 0)
		end
		if steps[2] then
			text.y = text.y + 2
			win.rule:SetPoint("TOPLEFT", 0, -text.y)
			win.rule:Show()
			text.y = text.y + 6
		end
		for i = 2, math.min(#steps, 1 + NEXT) do
			local n = steps[i]
			-- under a profession's header its own steps need no name in front
			local what = n.profession and n.profession == s.profession and n.title or HB.Guide.Text(n)
			-- a route's step by its number in the route, as the row at the top counts
			add((n.route and n.index or i) .. "  " .. what, GREY, 0, not n.dungeon and whom(n) or nil, NAME_W)
		end
	end
	right:End()
	win.content:SetHeight(text:End())
	win.scroll:UpdateBar()
	syncItems()
end

-- many changes in one frame (quest log updates come in bursts) draw once
local update = HB.NextFrame(draw)

-- the distance changes as the player moves: the place line only, while the window shows
local function tick()
	local s = HB.Guide.Steps()[1]
	-- a line's new text in place; one that now wraps otherwise moves the lines under it: lay out again
	local function set(fs, text)
		local was = fs:GetStringHeight()
		fs:SetText(text)
		if fs:GetStringHeight() ~= was then update() end
	end
	if win.where and s then set(win.where, whereText(s.place, (select(2, headline(s)))) or "") end
	local way = wayText()
	if (way ~= nil) ~= (win.move ~= nil) then update()   -- a way line comes or goes: lay out again
	elseif way then set(win.move, way) end
	-- the window may have been dragged or moved in unlock mode: the item buttons follow
	if not InCombatLockdown() then syncItems() end
end

local function build()
	if win then return end
	win = HB.Unlock.Window("HaploBoxGuideWindow", { id = "guidewindow", title = "Guide",
		posKey = "guideWindowPos", defaultPoint = { "RIGHT", -260, 120 }, onShow = function()
			if not ticker then ticker = C_Timer.NewTicker(1, tick) end
			draw()
		end })
	win:SetSize(W, 260)
	-- the navigation row: what the guide follows; at the right undo the last skip, the steps left, skip the step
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
	win.forward = navButton(">", "Skip step", function()
		local s = HB.Guide.Steps()[1]
		if s then HB.Guide.Skip(s) end
	end)
	win.forward:SetPoint("TOPRIGHT", -PAD, -28)
	win.back = navButton("<", "Undo last skip", function() HB.Guide.UndoSkip() end)
	win.back:SetPoint("RIGHT", win.forward, "LEFT", -(COUNT_W + 34), 0)
	-- between the two: a route's step number, else the steps left
	win.count = HB.Style.Text(win, 11, "textDim", true)
	win.count:SetPoint("LEFT", win.back, "RIGHT", 2, 0)
	win.count:SetPoint("RIGHT", win.forward, "LEFT", -2, 0)
	win.count:SetJustifyH("CENTER")
	-- at the left: what the guide follows
	win.nav = HB.Style.Text(win, 12, nil, true)
	win.nav:SetPoint("LEFT", win, "TOPLEFT", PAD, -28 - NAV_H / 2)
	win.nav:SetPoint("RIGHT", win.back, "LEFT", -6, 0)
	win.nav:SetJustifyH("LEFT")
	win.nav:SetWordWrap(false)
	-- the item buttons' place, between the navigation row and the steps; it does not scroll
	win.strip = CreateFrame("Frame", nil, win)
	win.strip:SetPoint("TOPLEFT", PAD, -28 - NAV_H - 4)
	win.strip:SetSize(W - 2 * PAD, ITEM_SIZE)
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -28 - NAV_H - 6)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.text = HB.UI.TextLines(win.content, 11, LINE)
	win.right = HB.UI.TextLines(win.content, 11, LINE)   -- the column at the right, placed line by line
	win.lines = win.text.lines
	win.content:SetSize(W - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	-- the current step's icon, label and headline, its objectives' bar; the rule over the next steps
	win.icon = win.content:CreateTexture(nil, "ARTWORK")
	win.icon:SetSize(ICON_W - 4, ICON_W - 4)
	win.label = HB.Style.Text(win.content, LABEL_SIZE, nil, true)
	win.head = HB.Style.Text(win.content, HEAD_SIZE, nil, true)
	win.head:SetJustifyH("LEFT")
	win.rule = win.content:CreateTexture(nil, "ARTWORK")
	win.rule:SetColorTexture(unpack(GREY))
	win.rule:SetAlpha(0.3)
	win.rule:SetPoint("RIGHT")
	win.rule:SetHeight(1)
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
		syncItems()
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

function HB.Test.GuideWindow() return win, ticker, holder end

function M:OnEnable()
	self:RegisterCallback("GuideChanged", update)
	self:RegisterEvent("QUEST_LOG_UPDATE", update)
	self:RegisterCallback("TeamQuestsChanged", update)
	-- the item buttons: an item's data loads late, and items come, go and are used up
	self:RegisterCallback("ItemInfoLoaded", update)
	self:RegisterEvent("BAG_UPDATE_DELAYED", update)
	self:RegisterCallback("ProfileChanged", function() if win then HB.Unlock.PlaceWindow(win) end end)
end

