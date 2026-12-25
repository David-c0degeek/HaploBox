-- The guide window (setting part "guidewindow"): HaploBox's own movable window with the
-- guide's current step as directions: whom to talk to, what to take, do or hand in with
-- this toon's progress, and where (zone, coordinates, the distance while on that map),
-- then the steps after it. It reads the same steps as the quest log's Guide page and the
-- tracker (HB.Guide) and keeps none of its own. On the leader with the guide's team mode,
-- each team toon's answer about the current step follows (a follower shows only its own).
-- Under each quest of the current step its objective text and its tip (GuideTips.lua),
-- and above the steps buttons for the step's quest items this toon can use now.
local HB = HaploBox

local M = HB.NewModule("guidewindow", {
	home = "quests",
	title = "Guide window",
	help = "A movable window with the guide's current step as directions: whom to talk to, what to do and where. Needs the Guides part. /hb guide window opens it.",
	default = false,
})

local W, PAD, LINE = 300, HB.Style.INSET, 14
local NAV_H, ICON_W, BAR_H = 20, 18, 6
local ITEMS, ITEM_SIZE = 3, 24   -- item buttons at most, and their size
local NEXT = 3   -- the steps shown after the current one
local GREY, WHITE, BLUE = HB.Style.COLORS.textDim, HB.Style.COLORS.text, HB.Style.COLORS.info
local ICON = { accept = "QuestNormal", turnin = "QuestTurnin", ["do"] = "bonusobjectives-title-icon" }
local win, ticker
local holder   -- the item buttons' frame, made with the first item to show

-- where a step is done: "Inside <dungeon>"; else on a step to take or hand in, "Talk to
-- <name>" for an NPC, "Use <name>" for an object; nil when none of them, or the name is not known
local function whom(s)
	local place = s.place
	if s.dungeon then
		local name = HB.QuestDB.Name("dungeon", s.dungeon)
		return name and "Inside " .. name
	end
	if s.kind == "do" or s.kind == "gather" or not (place and place.id) then return nil end
	local name = HB.QuestDB.Name(place.kind, place.id)
	if not name then return nil end
	return (place.kind == "object" and "Use " or "Talk to ") .. name
end

-- "<zone> x, y", and the distance in yards while the player is on the step's map
local function whereText(place)
	if not place then return nil end
	local text = string.format("%s %.1f, %.1f", HB.Guide.MapName(place.map), place.x * 100, place.y * 100)
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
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

-- a quest's objective text, then its tip, as direction lines
local function aboutQuest(add, id)
	for _, line in ipairs(questText(id)) do add(line, GREY, true) end
	local tip = HB.GuideTips[id]
	if tip then add("Tip: " .. tip, HB.Style.COLORS.gold, true) end
end

-- the direction lines of a step: { text, colour, indented }
local VERB = { accept = "Accept: ", turnin = "Hand in: " }
local function directions(s)
	local out = {}
	local function add(text, colour, indent) out[#out + 1] = { text, colour, indent } end
	local talk = whom(s)
	if talk then add(talk, WHITE) end
	if s.profession then
		add(HB.Guide.Text(s), WHITE)
		for _, line in ipairs(HB.ProfessionGuide.Lines(s)) do add(line, GREY, true) end
	elseif s.route and #s.quests == 0 then   -- a route's step that is not a quest's: its own line
		add(HB.Guide.Text(s), WHITE)
	end
	for i, id in ipairs(s.quests) do
		if s.kind == "do" then
			add(HB.Guide.QuestTitle(s, i), WHITE)
			aboutQuest(add, id)
			for _, o in ipairs(HB.QuestTargets.Objectives(id)) do add(o.text, o.finished and GREY or WHITE, true) end
		else
			add(VERB[s.kind] .. HB.Guide.QuestTitle(s, i) .. (s.escort and " (escort)" or ""), WHITE, true)
			if s.kind == "accept" then
				if HB.QuestDB.Native() and HB.QuestTargets.Eligible(id) == nil then
					add("not sure this character can take it", GREY, true)
				end
				aboutQuest(add, id)
			end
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
	local text = win.text
	text:Start()
	local function add(s, colour, indent) return (text:Add(s, colour, indent, width - indent)) end
	local s = steps[1]
	win.nav:SetText(navText(steps))
	win.back:SetEnabled(HB.Guide.CanUndo())
	win.forward:SetEnabled(s ~= nil and HB.Guide.CanSkip(s))
	win.where, win.move = nil, nil
	win.band:Hide()
	win.icon:Hide()
	win.bar:Hide()
	if HB.QuestDB.Native() and not (s and (s.profession or s.route)) then add("HaploBox facts: class limits and quest gates are not known yet", GREY, 0) end
	if not s then
		add(HB.Guide.Off() and "Guide off: /hb guide on" or "No guide steps", GREY, 0)
	else
		-- the current step: a band with its kind's icon, where, then whom and what
		local where = whereText(s.place)
		if where then win.where = add(where, BLUE, ICON_W) end
		local moveText = nextMove()
		if moveText then win.move = add(moveText, BLUE, ICON_W) end
		local dirs = directions(s)
		for _, d in ipairs(dirs) do add(d[1], d[2], ICON_W + (d[3] and 10 or 0)) end
		if not where and #dirs == 0 then add(HB.Guide.Text(s), WHITE, ICON_W) end
		win.icon:SetAtlas(ICON[s.kind] or ICON["do"])   -- a profession's step has no icon of its own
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
		local waiting, states = HB.Guide.Waiting(), HB.Guide.TeamStates()
		if states then
			if #waiting > 0 then add("Waiting for " .. #waiting .. " of " .. (#states + 1), GREY, 0) end
			for _, t in ipairs(states) do add(teamLine(t, s), WHITE, 10) end
		elseif waiting then
			add("Asking the team", GREY, 0)
		end
		if steps[2] then add("Then:", GREY, 0) end
		for i = 2, math.min(#steps, 1 + NEXT) do add(HB.Guide.Text(steps[i]), GREY, 10) end
	end
	win.content:SetHeight(text:End())
	win.scroll:UpdateBar()
	syncItems()
end

-- many changes in one frame (quest log updates come in bursts) draw once
local update = HB.NextFrame(draw)

-- the distance changes as the player moves: the place line only, while the window shows
local function tick()
	local s = HB.Guide.Steps()[1]
	if win.where and s then win.where:SetText(whereText(s.place) or "") end
	local moveText = nextMove()
	if (moveText ~= nil) ~= (win.move ~= nil) then update()   -- a move line comes or goes: lay out again
	elseif moveText then win.move:SetText(moveText) end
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
	win.nav = HB.Style.Text(win, 11, nil, true)
	win.nav:SetPoint("LEFT", win.back, "RIGHT", 6, 0)
	win.nav:SetPoint("RIGHT", win.forward, "LEFT", -6, 0)
	win.nav:SetJustifyH("CENTER")
	-- the item buttons' place, between the navigation row and the steps; it does not scroll
	win.strip = CreateFrame("Frame", nil, win)
	win.strip:SetPoint("TOPLEFT", PAD, -28 - NAV_H - 4)
	win.strip:SetSize(W - 2 * PAD, ITEM_SIZE)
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

