-- Own windows: one NPC dialog for gossip and quests, in place of the game's GossipFrame and
-- QuestFrame (Blizzard_UIPanels_Game, Mainline files as Camelot loads them). The gossip page:
-- the NPC's text, the quests it offers and those you can hand in, its options, its friendship.
-- Opened from the game's own events (the "event" kind of OwnWindows).
local HB = HaploBox
local OW = HB.OwnWindows

local W, H = 380, 520
local ICON = 16

local win, header, scroll, content, friend, goodbye
local rows = {}
local state = { page = nil, quest = nil, continuing = false }
local paint

-- blizzard: own-dialog
local GOSSIP_ROUTES = { frame = "CustomGossipFrameManager", events = { "GOSSIP_SHOW", "GOSSIP_CLOSED" } }
-- blizzard: own-dialog
local QUEST_ROUTES = { frame = "QuestFrame", events = { "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
	"QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_ITEM_UPDATE" } }

-- a quest's icon as the game's QuestUtil picks it from its classification (GetQuestIconOffer,
-- GetQuestIconActive): an atlas, or a file at 16x16
-- blizzard: own-dialog
local function questIcon(q, active)
	local c = C_QuestInfoSystem.GetQuestClassification(q.questID, q.questInfoID)
	local K = Enum.QuestClassification
	local campaign, calling, legendary = c == K.Campaign, c == K.Calling, c == K.Legendary
	local important, meta = c == K.Important, c == K.Meta
	local F = Enum.QuestFrequency
	local recurring = not meta and (q.frequency == F.Daily or q.frequency == F.Weekly or q.frequency == F.ResetByScheduler)
	if not active then
		if campaign then return "CampaignAvailableQuestIcon", true
		elseif legendary then return "legendaryavailablequesticon", true
		elseif calling then return "CampaignAvailableDailyQuestIcon", true
		elseif important then return "importantavailablequesticon", true
		elseif meta then return "Wrapperavailablequesticon", true
		elseif recurring then return "Recurringavailablequesticon", true
		elseif c == K.Recurring then return "Interface/GossipFrame/DailyActiveQuestIcon", false end
		return "Interface/GossipFrame/AvailableQuestIcon", false
	end
	if q.isComplete then
		if campaign then return "CampaignActiveQuestIcon", true
		elseif calling then return "CampaignActiveDailyQuestIcon", true
		elseif recurring then return "Recurringactivequesticon", true
		elseif legendary then return "legendaryactivequesticon", true
		elseif important then return "importantactivequesticon", true
		elseif meta then return "Wrapperactivequesticon", true end
		return "Interface/GossipFrame/ActiveQuestIcon", false
	end
	if campaign or calling then return "CampaignInProgressQuestIcon", true
	elseif recurring then return "RepeatableInProgressquesticon", true
	elseif legendary then return "legendaryInProgressquesticon", true
	elseif important then return "importantInProgressquesticon", true
	elseif meta then return "WrapperInProgressquesticon", true end
	return "SideInProgressquesticon", true
end

-- an option's text with the game's prepends (GossipOptionButtonMixin:Setup)
-- blizzard: own-dialog
local function optionText(o)
	local F = Enum.GossipOptionRecFlags
	local flags = o.flags or 0
	local pre = {}
	if bit.band(flags, F.QuestLabelPrepend) ~= 0 then pre[#pre + 1] = QUEST_PREPEND end
	if bit.band(flags, F.PlayMovieLabelPrepend) ~= 0 then pre[#pre + 1] = PLAY_MOVIE_PREPEND end
	if #pre == 0 then return o.name end
	return GOSSIP_OPTION_PREPEND:format(table.concat(pre, " "), o.name)
end

-- the game's rule: no quests and one option it marks so: that option is chosen, nothing shows
-- (GossipFrameSharedMixin:HandleShow)
-- blizzard: own-dialog
local function soleOption()
	local G = C_GossipInfo
	if G.GetNumAvailableQuests() ~= 0 or G.GetNumActiveQuests() ~= 0 then return false end
	local options = G.GetOptions()
	local o = #options == 1 and options[1]
	if not (o and o.selectOptionWhenOnlyOption and not G.ForceGossip()) then return false end
	G.SelectOptionByIndex(o.orderIndex)
	return true
end

-- the friendship colour (NPCFriendshipStatusBarMixin:GetColorIndex, four colours)
local function colorIndex(rank, ranks)
	local n = 4
	if ranks < n then
		if rank == 1 then return 1 elseif rank == ranks then return n end
		return 3
	end
	local small, large = math.floor(ranks / n), math.ceil(ranks / n)
	local bigChunks = ranks % n
	local top = bigChunks * large
	if rank <= top then return math.ceil(rank / large) end
	return bigChunks + math.ceil((rank - top) / small)
end

-- blizzard: own-dialog
local function paintFriend()
	local f = C_GossipInfo.GetFriendshipReputation(0)
	local id = f and f.friendshipFactionID
	friend:SetShown(id ~= nil and id > 0)
	if not friend:IsShown() then return end
	local lo, hi, v = f.reactionThreshold, f.nextThreshold, f.standing
	if not hi then lo, hi, v = 0, 1, 1 end
	friend.icon:SetTexture(f.texture or "Interface\\Common\\friendship-heart")
	local c
	if f.overrideColor then
		c = f.overrideColor
	else
		local r = C_GossipInfo.GetFriendshipReputationRanks(id)
		c = colorIndex(r.currentLevel, r.maxLevel)
	end
	local color = ({ PURE_RED_COLOR, FACTION_ORANGE_COLOR, FACTION_YELLOW_COLOR, FACTION_GREEN_COLOR })[c]
	friend:SetMinMaxValues(lo, hi)
	friend:SetValue(v)
	if color then friend:SetStatusBarColor(color:GetRGB()) end
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, content)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetPoint("TOPLEFT", 0, -1)
	r.text = HB.Style.Text(r, 13)
	r.text:SetPoint("TOPLEFT", ICON + 6, 0)
	r.text:SetPoint("RIGHT")
	r.text:SetJustifyH("LEFT")
	-- a choice only from the page shown now: a closed window's rows do nothing
	r:SetScript("OnClick", function(self) if self.click and win:IsShown() then self.click() end end)
	r:SetScript("OnEnter", function(self)
		if not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
	return r
end

-- the rows top to bottom: { text, icon, atlas, grey, click, spellID } or { text } (plain text)
local function layout(items)
	local y = 0
	for i, it in ipairs(items) do
		local r = row(i)
		r:ClearAllPoints()
		r:SetPoint("LEFT", content, "LEFT", 0, 0)
		r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
		r:SetPoint("TOP", content, "TOP", 0, -y)
		r.click, r.spellID = it.click, it.spellID
		r:EnableMouse(it.click ~= nil)
		r.text:ClearAllPoints()
		r.text:SetPoint("TOPLEFT", it.click and (ICON + 6) or 0, 0)
		r.text:SetPoint("RIGHT")
		r.text:SetText(it.text)
		r.icon:SetShown(it.icon ~= nil)
		if it.atlas then
			r.icon:SetAtlas(it.icon, true)
		elseif it.icon then
			r.icon:SetSize(ICON, ICON)
			r.icon:SetTexture(it.icon)
		end
		if it.icon then r.icon:SetVertexColor(it.grey and 0.5 or 1, it.grey and 0.5 or 1, it.grey and 0.5 or 1) end
		local h = math.max((r.text:GetStringHeight() or 13) + 4, it.click and ICON + 2 or 0)
		r:SetHeight(h)
		r.item = it
		r:Show()
		y = y + h + (it.gap or 4)
	end
	for i = #items + 1, #rows do rows[i]:Hide() rows[i].item = nil end
	content:SetHeight(math.max(y, 1))
end

-- blizzard: own-dialog
local function questRow(q, active)
	local icon, atlas = questIcon(q, active)
	local fmt = q.isIgnored and IGNORED_QUEST_DISPLAY or q.isTrivial and TRIVIAL_QUEST_DISPLAY or NORMAL_QUEST_DISPLAY
	local G = C_GossipInfo
	return { text = fmt:format(q.title), icon = icon, atlas = atlas, grey = q.isIgnored or q.isTrivial,
		click = function()
			if active then G.SelectActiveQuest(q.questID) else G.SelectAvailableQuest(q.questID) end
		end }
end

-- the gossip page in the game's order (GossipFrameSharedMixin:Update): the text, the quests
-- offered, the quests to hand in, then the options by orderIndex
-- blizzard: own-dialog
local function gossipItems()
	local G = C_GossipInfo
	local items = { { text = G.GetText() or "", gap = 14 } }
	local available, active = G.GetAvailableQuests(), G.GetActiveQuests()
	for _, q in ipairs(available) do items[#items + 1] = questRow(q, false) end
	if #available > 0 then items[#items].gap = 12 end
	for _, q in ipairs(active) do items[#items + 1] = questRow(q, true) end
	if #active > 0 then items[#items].gap = 12 end
	local options = G.GetOptions()
	table.sort(options, function(a, b) return a.orderIndex < b.orderIndex end)
	for _, o in ipairs(options) do
		items[#items + 1] = { text = optionText(o), icon = o.overrideIconID or o.icon, spellID = o.spellID,
			click = function() G.SelectOptionByIndex(o.orderIndex) end }
	end
	return items
end

-- a quest page: its title and the game's text for that step
-- blizzard: own-dialog
local QUEST_TEXT = {
	QUEST_GREETING = function() return "", GetGreetingText() end,
	QUEST_DETAIL = function() return GetTitleText(), GetQuestText() end,
	QUEST_PROGRESS = function() return GetTitleText(), GetProgressText() end,
	QUEST_COMPLETE = function() return GetTitleText(), GetRewardText() end,
}

-- blizzard: own-dialog
paint = function()
	if not win then return end
	if state.page == "gossip" then
		header:SetText(UnitName("npc") or "")
		paintFriend()
		layout(gossipItems())
	else
		header:SetText(UnitName("questnpc") or "")
		friend:Hide()
		local title, text = QUEST_TEXT[state.quest]()
		local items = {}
		if title and title ~= "" then items[#items + 1] = { text = title, gap = 8 } end
		items[#items + 1] = { text = text or "" }
		layout(items)
	end
end

local function build(w)
	win = w
	header = HB.Style.Text(w, 14, "gold")
	header:SetPoint("TOPLEFT", 14, -34)
	friend = CreateFrame("StatusBar", nil, w)
	friend:SetSize(160, 12)
	friend:SetPoint("TOPRIGHT", -14, -36)
	friend:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	HB.Style.Border(friend)
	friend.icon = friend:CreateTexture(nil, "OVERLAY")
	friend.icon:SetSize(18, 18)
	friend.icon:SetPoint("RIGHT", friend, "LEFT", -2, 0)
	friend:EnableMouse(true)
	friend:SetScript("OnEnter", function(self) HB.FriendshipTooltip(self, 0, "ANCHOR_BOTTOMRIGHT") end)
	friend:SetScript("OnLeave", function() GameTooltip:Hide() end)
	friend:Hide()
	scroll = HB.UI.ScrollArea(w)
	scroll:SetPoint("TOPLEFT", 14, -58)
	scroll:SetPoint("BOTTOMRIGHT", -14, 44)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(W - 40, 1)
	scroll:SetScrollChild(content)
	goodbye = HB.UI.Button(w, GOODBYE, 110, 22)
	goodbye:SetPoint("BOTTOMRIGHT", -14, 12)
	goodbye:SetScript("OnClick", function() w:Hide() end)
end

local function shown() return win ~= nil and win:IsShown() end

-- ours answers the game's events only while it owns their route
local function owns() return OW.Owns("dialog") end

local function questPage(event)
	return function()
		if not owns() then return end
		state.page, state.quest = "quest", event
		OW.OpenSession("dialog")
	end
end

local function start(part)
	-- after the automatic choices (Quests.lua 10, Gossip.lua 20): one answer per GOSSIP_SHOW
	part:RegisterClaim("GOSSIP_SHOW", 90, function()
		if not owns() then return false end
		if soleOption() then return true end
		state.page = "gossip"
		OW.OpenSession("dialog")
		return true
	end)
	part:RegisterEvent("GOSSIP_CLOSED", function(continuing)
		-- the gossip page goes either way (as the game's hides); continuing: the talk goes on
		-- (a quest step may follow and opens its own page), so no closing sound
		if not (owns() and state.page == "gossip") then return end
		state.continuing = continuing == true
		OW.EndSession("dialog")
		state.continuing = false
	end)
	for event in pairs(QUEST_TEXT) do part:RegisterEvent(event, questPage(event)) end
	part:RegisterEvent("QUEST_FINISHED", function()
		if owns() and state.page == "quest" then OW.EndSession("dialog") end
	end)
	for _, e in ipairs({ "QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE" }) do
		part:RegisterEvent(e, function() if shown() then paint() end end)
	end
end

-- blizzard: own-dialog
OW.Register({
	id = "dialog", kind = "event", settings = { "owDialog" }, title = "NPC", name = "Dialog",
	posKey = "owDialogPos", size = { W, H },
	routes = { GOSSIP_ROUTES, QUEST_ROUTES },
	-- a game dialog open now (its own, or a texture kit's frame such as the guide)
	busy = function()
		local custom = CustomGossipFrameManager.customFrame
		return GossipFrame:IsShown() or QuestFrame:IsShown() or (custom ~= nil and custom:IsShown())
	end,
	ends = { "GOSSIP_CLOSED", "QUEST_FINISHED" },
	finish = function()
		if state.page == "gossip" then C_GossipInfo.CloseGossip() else CloseQuest() end
	end,
	opened = function(w) if not w:IsShown() then PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN) end end,
	ended = function()
		state.page = nil
		if not state.continuing then PlaySound(SOUNDKIT.IG_QUEST_LIST_CLOSE) end
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Dialog()
	return { header = header, rows = rows, friend = friend, goodbye = goodbye, state = state }
end
