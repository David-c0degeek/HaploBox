-- HaploBox's quest tracker (setting teamTracker): the guide's current and next steps
-- (with the guides part on), the watched quests, their objectives and each follower's
-- progress, where setting trackerShowOn says (by default the Main view of the leader, or
-- a toon alone).
-- Hides Blizzard's quest tracker while it shows, or always (setting hideQuestTracker).
-- It moves by a drag on its header, and its close button or /hb tracker switches it off
-- and on.
local HB = HaploBox

local M = HB.NewModule("questtracker", {
	title = "Quest tracker",
	help = "HaploBox's quest tracker with the team's progress, in place of the game's.",
	defaults = {
		teamTracker = true,       -- HaploBox's tracker, with the team's progress
		hideQuestTracker = true,  -- hide Blizzard's quest tracker (objective tracker)
		trackerShowOn = "main",   -- where: the Main view, the leader only or every character
	},
	options = {
		quests = {
			{ "teamTracker", "toggle", "HaploBox quest tracker with the team's progress" },
			{ "trackerShowOn", "cycle", "Quest tracker shows on", choices = { "main", "leader", "all" },
				text = { main = "the Main view", leader = "the leader only", all = "every character" },
				help = "The Main view: characters you switched to the Main view, not a follower of the leader. The leader only: the character that leads now, in either view. Where it does not show, Blizzard's tracker stays hidden too; every character shows HaploBox's tracker everywhere. For Blizzard's tracker instead, switch off HaploBox's tracker and Hide Blizzard's quest tracker." },
			{ "hideQuestTracker", "toggle", "Hide Blizzard's quest tracker" },
		},
	},
})

-- the game's tracker is hidden while HaploBox's is on, or when asked
local function hideGame() return HB.db.hideQuestTracker or HB.db.teamTracker end

-- Hides Blizzard's quest tracker. On WoW Forever the objective tracker shows itself
-- again on updates, so an OnShow hook hides it each time. A protected tracker can only
-- be hidden or shown out of combat; that waits for PLAYER_REGEN_ENABLED. Never calls
-- the tracker's Update(): on Forever that runs Blizzard's layout and taints it.
local trackerHooked, trackerHidden = false, false
-- blizzard: quest-tracker
local function questTracker()
	return ObjectiveTrackerFrame
end

local function applyQuestTracker()
	if not M.enabled then return end
	local t = questTracker()
	if not t then return end
	local hide = hideGame() and true or false
	if not hide and not trackerHidden then return end  -- never touch a tracker we did not hide
	if InCombatLockdown() and t.IsProtected and t:IsProtected() then return end  -- PLAYER_REGEN_ENABLED
	if hide and not trackerHooked then
		t:HookScript("OnShow", function()
			if hideGame() then applyQuestTracker() end
		end)
		trackerHooked = true
	end
	if hide then
		if t:IsShown() then t:Hide() end
		trackerHidden = true
	else
		t:Show()
		trackerHidden = false
	end
end

-- ---------------------------------------------------------------- HaploBox's tracker
local setShown   -- HaploBox's tracker on or off (below)
local WIDTH, LINE, PAD, MAX_H, HEADER = 250, 14, 6, 420, 16
local TEXT_W = WIDTH - 2 * PAD - 10
local GREY, GREEN, YELLOW, BLUE = { 0.6, 0.6, 0.6 }, { 0.3, 0.9, 0.3 }, { 1, 0.82, 0 }, { 0.5, 0.8, 1 }
local SKIP_W, GUIDE_NEXT = 34, 3
local STEP_TEXT = { accept = "Take", ["do"] = "Do", turnin = "Hand in" }
local frame
local lines = {}   -- pooled line buttons of the list


-- the watched quest IDs, in the game's order
local function watched()
	local out = {}
	local n = HB.Call(C_QuestLog.GetNumQuestWatches)
	for i = 1, type(n) == "number" and n or 0 do
		local id = HB.Call(C_QuestLog.GetQuestIDForQuestWatchIndex, i)
		if type(id) == "number" and id > 0 then out[#out + 1] = id end
	end
	return out
end

-- one follower's state for a quest, from its report to the leader
local function teamPart(name, id)
	local r = HB.TeamQuests.Get(name)
	local who = HB.ShortName(name) .. " "
	if not r then return who .. "?" end
	local q = r.quests[id]
	if r.recentTurnIns[id] or (q and q.complete) then return who .. "|cff4ce64cdone|r" end
	if not q then return who .. (r.partial and "?" or "-") end
	if not q.objectives then return who .. "?" end
	local parts = {}
	for _, o in ipairs(q.objectives) do parts[#parts + 1] = o.have .. "/" .. o.need end
	return who .. (#parts > 0 and table.concat(parts, " ") or "?")
end

local function onLineClick(self, button)
	local id = self.questID
	if not id then return end
	if button == "RightButton" then
		if InCombatLockdown() then HB.print("the quest log cannot open in combat: right click again after combat") return end
		HB.Call(QuestMapFrame_OpenToQuestDetails, id)
	else
		HB.Call(C_SuperTrack.SetSuperTrackedQuestID, id)
	end
end

local function line(i)
	local b = lines[i]
	if b then return b end
	b = CreateFrame("Button", nil, frame.content)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", onLineClick)
	b.text = HB.Style.Text(b, 11)
	b.text:SetPoint("TOPLEFT", 0, -1)
	b.text:SetWidth(TEXT_W)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(true)   -- a long objective or progress line wraps; its height places the next
	lines[i] = b
	return b
end

-- by trackerShowOn; in the Main view a follower (the stored leader is someone else) never shows it
local function mainRule()
	local leader = HB.Leader()
	return HB.Profiles.IsMainView() and not (leader and not HB.IAmLeader())
end
local function shown()
	return M.enabled and HB.db.teamTracker and HB.ShownOn("trackerShowOn", mainRule)
end

-- the guide's steps, when the guides part is on
local function guideSteps()
	local g = HB.GetModule("guides")
	return g and g.enabled and HB.Guide.Steps() or {}
end

local function draw()
	if not frame then return end
	local ids = shown() and watched() or {}
	local guide = shown() and guideSteps() or {}
	frame.skip:Hide()
	if #ids == 0 and #guide == 0 then frame:Hide() return end
	local n, y = 0, 0
	-- narrow: room for the Skip button right of the line
	local function add(text, colour, questID, indent, narrow)
		n = n + 1
		local b = line(n)
		b.questID = questID
		local w = narrow and TEXT_W - SKIP_W - 4 or TEXT_W
		b.text:SetWidth(w)
		b.text:SetText((indent and "  " or "") .. text)
		b.text:SetTextColor(unpack(colour))
		local h = math.max(LINE, math.ceil(b.text:GetStringHeight() or 0) + 2)
		b:SetSize(w, h)   -- narrowed, the row's click area ends where Skip starts
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 0, -y)
		b.top = y
		y = y + h
		b:Show()
		return b
	end
	-- the guide: the current step with Skip, then the next few
	if #guide > 0 then add("Guide", BLUE) end
	for i = 1, math.min(#guide, 1 + GUIDE_NEXT) do
		local s = guide[i]
		local inLog = s.kind ~= "accept" and s.questID or nil
		local text = STEP_TEXT[s.kind] .. ": " .. table.concat(s.titles, ", ") .. (s.escort and " (escort)" or "")
		local b = add(text, i == 1 and YELLOW or GREY, inLog, i > 1, i == 1)
		local waiting = i == 1 and HB.Guide.Waiting()
		if waiting == "asking" then
			add("Asking the team", GREY, nil, true)
		elseif waiting and #waiting > 0 then
			add("Waiting for: " .. table.concat(waiting, ", "), GREY, nil, true)
		end
		if i == 1 then
			frame.skip.step = s
			frame.skip:ClearAllPoints()
			frame.skip:SetPoint("TOPRIGHT", frame.content, "TOPRIGHT", 0, -b.top)
			frame.skip:Show()
		end
	end
	-- the team's progress needs the team quest reports part
	local reports = HB.GetModule("teamquests")
	local team = reports and reports.enabled and HB.TeamMembersInGroup("any") or {}
	for _, id in ipairs(ids) do
		local title = HB.QuestTargets.Title(id)
		local done = HB.Call(C_QuestLog.IsComplete, id) == true
		add(title .. (done and " (done)" or ""), done and GREEN or YELLOW, id)
		local objs = HB.Call(C_QuestLog.GetQuestObjectives, id)
		for _, o in ipairs(type(objs) == "table" and objs or {}) do
			if type(o) == "table" then
				local text = HB.Str(o.text) or ((o.numFulfilled or 0) .. "/" .. (o.numRequired or 0))
				add(text, o.finished and GREY or { 1, 1, 1 }, nil, true)
			end
		end
		for _, name in ipairs(team) do add(teamPart(name, id), GREY, nil, true) end
	end
	for i = n + 1, #lines do lines[i]:Hide() end
	frame.content:SetHeight(y)
	frame:SetHeight(math.min(MAX_H, y + 2 * PAD + HEADER))
	frame.scroll:UpdateBar()
	frame:Show()
end

-- many changes in one frame redraw once
local drawPending = false
local function update()
	if drawPending then return end
	drawPending = true
	C_Timer.After(0, function()
		drawPending = false
		draw()
	end)
end
HB.Test.UpdateQuestTracker = update

local function buildFrame()
	lines = {}
	frame = CreateFrame("Frame", "HaploBoxQuestTracker", UIParent)
	frame.posKey, frame.defaultPoint = "questTrackerPos", { "TOPRIGHT", -40, -260 }
	frame:SetSize(WIDTH, LINE + 2 * PAD)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	HB.Style.Border(frame, nil, "border")
	-- the header: a drag moves the tracker (unlock mode too), x switches it off
	local header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT", PAD, -PAD)
	header:SetPoint("TOPRIGHT", -PAD, -PAD)
	header:SetHeight(HEADER)
	header:EnableMouse(true)
	header.title = HB.Style.Text(header, 11, YELLOW)
	header.title:SetPoint("LEFT")
	header.title:SetText("Quests")
	header.close = HB.UI.Button(header, "x", HEADER, HEADER)
	header.close:SetPoint("RIGHT")
	header.close:SetScript("OnClick", function() setShown(false) end)
	frame.header = header
	HB.Unlock.DragBy(header, frame, "questtracker")
	frame.scroll = HB.UI.ScrollArea(frame)
	frame.scroll:SetPoint("TOPLEFT", PAD, -PAD - HEADER)
	frame.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	frame.content = CreateFrame("Frame", nil, frame.scroll)
	frame.content:SetSize(TEXT_W, 1)
	frame.scroll:SetScrollChild(frame.content)
	frame.skip = HB.UI.Button(frame.content, "Skip", SKIP_W, LINE)
	frame.skip:SetScript("OnClick", function(self) if self.step then HB.Guide.Skip(self.step) end end)
	frame.skip:Hide()
	frame:Hide()
	HB.Unlock.PlaceWindow(frame)
	HB.Unlock.Register("questtracker", HB.Unlock.CornerElement("Quest tracker", "questTrackerPos", function() return frame end))
end

function HB.Test.QuestTrackerLines()
	local out = {}
	for _, b in ipairs(lines) do if b:IsShown() then out[#out + 1] = b end end
	return out
end
function HB.Test.QuestTracker() return frame end

-- HaploBox's tracker on or off (setting teamTracker), from its close button or /hb tracker
function setShown(on)
	HB.SetOption("teamTracker", on)
	local game = on and "" or (HB.db.hideQuestTracker and "; the game's tracker stays hidden (Settings)"
		or "; the game's tracker is back" .. (InCombatLockdown() and " after combat" or ""))
	HB.print("quest tracker " .. (on and "on" or "off: |cffffff00/hb tracker|r brings it back") .. game)
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if (key == "hideQuestTracker" or key == "teamTracker" or key == "trackerShowOn") and not switching then
			applyQuestTracker()
			update()
		end
	end)
	self:RegisterSlash("tracker", function() setShown(not HB.db.teamTracker) end, "- switch HaploBox's quest tracker off or on")
	self:RegisterEvent("PLAYER_LOGIN", function()
		applyQuestTracker()
		C_Timer.After(3, applyQuestTracker)  -- some clients build the tracker late
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() applyQuestTracker() end)
	self:RegisterCallback("ProfileChanged", function()
		applyQuestTracker()
		HB.Unlock.PlaceWindow(frame)
		update()
	end)
	for _, e in ipairs({ "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED" }) do
		self:RegisterEvent(e, update)
	end
	self:RegisterCallback("TeamQuestsChanged", update)
	self:RegisterCallback("TeamChanged", update)   -- the leader changed
	self:RegisterCallback("GuideChanged", update)
	self:RegisterCallback("MainViewChanged", update)
	buildFrame()
	update()
end
