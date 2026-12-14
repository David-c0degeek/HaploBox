-- Own windows: the chat channels, HaploBox's window in place of the game's ChannelFrame
-- (Blizzard_Channels). A "panel" window: every opening of the game's channels window (its key,
-- the chat frame's channels button, a channel link) shows ours; Shift, or the Game window
-- button, keeps the game's, where voice chat and the community channels live.
-- The channel list as ChannelListMixin:Update (the chat system's channels under their headers),
-- a channel's right-click menu as its ShowDropdown, the roster of the channel picked as
-- ChannelRosterMixin and ChannelRosterButtonMixin with the game's roster menu, and a new channel
-- as CreateChannelPopup. The channel calls may answer with secret values: each value is checked
-- readable, and a channel without a readable name is left out.
local HB = HaploBox

local W, H = 520, 440
local LIST_W = 210
local TOP = -34
local GROUP, WORLD = "CHANNEL_CATEGORY_GROUP", "CHANNEL_CATEGORY_WORLD"

local win, list, roster, rosterName, rosterCount, newButton, form
local collapsed = {}   -- the headers folded, by category, for the session (ChannelListMixin's collapsedStates)
local picked           -- the channel picked: { name, category, id, pos }; its display index may move
local sent             -- the display index last handed to SetSelectedDisplayChannel
local paint, paintRoster

-- a game function's first result when readable and of this kind
local function read(kind, fn, ...) return HB.Readable(HB.Call(fn, ...), kind) end

local function shown() return win ~= nil and win:IsShown() end

-- a display channel as GetChannelDisplayInfo hands it, its values read; nil without a readable name
-- or header flag
-- blizzard: own-channels
local function channelInfo(id)
	local ok, name, header, _, number, count, active, category, channelType = HB.PCall(GetChannelDisplayInfo, id)
	name = ok and HB.Readable(name, "string")
	if not name then return nil end
	-- a row not known to be a header or a channel is left out
	local isHeader = HB.Readable(header, "boolean")
	if isHeader == nil and type(header) ~= "nil" then return nil end
	-- active, category and regional stay nil when they cannot be read: unknown, never a yes or a no
	local c = { id = id, name = name, header = isHeader == true, number = HB.Readable(number, "number"),
		count = HB.Readable(count, "number") or 0, active = HB.Readable(active, "boolean"),
		category = HB.Readable(category, "string"), channelType = HB.Readable(channelType, "number") }
	if c.number then
		c.regional = read("boolean", C_ChatInfo.IsChannelRegional, c.number)
		c.ruleset = read("number", C_ChatInfo.GetChannelRuleset, c.number)
	elseif type(number) == "nil" then
		c.regional = false   -- no channel number (a group channel): never regional, as the game's Setup
	end
	return c
end

-- every display channel and header, in the game's order (GetNumDisplayChannels)
-- blizzard: own-channels
local function channels()
	local out = {}
	for id = 1, read("number", GetNumDisplayChannels) or 0 do out[#out + 1] = channelInfo(id) end
	return out
end

-- ChannelButtonBaseMixin:IsActive, a regional channel only while the regional service is up:
-- true only when that can be read
-- blizzard: own-channels
local function isActive(c)
	if c.active ~= true then return false end
	if c.regional == false then return true end
	return c.regional == true and read("boolean", C_ChatInfo.IsRegionalServiceAvailable) == true
end

-- a channel row the game lets you pick (IsSelectableChannelButton: no header, enabled)
local function selectable(c) return not c.header and isActive(c) end

-- the menu's rules (ChannelListMixin:ShowDropdown, ChannelButtonBaseMixin:AllowedToLeave), each on
-- values read: Join only for a world channel you are read to be out of (not a regional one while its
-- service is down), Leave only for a channel read to be active, not a group's and not regional
local function canJoin(c) return not c.header and c.category == WORLD and c.active == false end
local function canLeave(c) return not c.header and c.category ~= nil and c.category ~= GROUP and c.regional == false and isActive(c) end

-- a header folds only with channels under it and a category to fold by
local function foldable(c) return c.header and c.count > 0 and c.category ~= nil end

-- the channel with this name and category now, when exactly one has them
local function find(name, category)
	local found
	for _, c in ipairs(channels()) do
		if not c.header and c.name == name and c.category == category then
			if found then return nil end
			found = c
		end
	end
	return found
end

local function current() return picked and find(picked.name, picked.category) end

-- the rows the list shows: a folded header's channels left out
local function shownRows()
	local out = {}
	for _, c in ipairs(channels()) do
		if c.header or not (c.category and collapsed[c.category]) then out[#out + 1] = c end
	end
	return out
end

-- the channel to pick after a rebuild (ChannelListMixin:Update, OnChannelLeft): the one picked
-- when it is still there, else its closest neighbour, forward first; nothing picked: the first
local function choose(rows)
	if picked then
		for _, c in ipairs(rows) do
			if not c.header and c.name == picked.name and c.category == picked.category then return c end
		end
	end
	local from = picked and picked.pos or 1
	for i = from, #rows do if selectable(rows[i]) then return rows[i] end end
	for i = math.min(from - 1, #rows), 1, -1 do if selectable(rows[i]) then return rows[i] end end
end

-- blizzard: own-channels
local function pick(c, rows)
	if not c then picked = nil return end
	local pos
	for i, r in ipairs(rows) do if r == c then pos = i end end
	picked = { name = c.name, category = c.category, id = c.id, pos = pos }
	if sent ~= c.id then
		sent = c.id
		HB.Call(SetSelectedDisplayChannel, c.id)
	end
end

paint = function()
	if not shown() then return end
	local rows = shownRows()
	pick(choose(rows), rows)
	local nodes = {}
	for _, c in ipairs(rows) do nodes[#nodes + 1] = { key = c.id, channel = c } end
	list:SetNodes(nodes)
	paintRoster()
end

-- a channel row's text (ChannelButtonMixin:Update): "number. name (members)", the members of a
-- group channel only
-- blizzard: own-channels
local function channelText(c)
	local count = (c.count > 0 and c.category == GROUP) and ("(%u)"):format(c.count) or ""
	local text = ("%s %s %s"):format(c.number and ("%u."):format(c.number) or "", c.name, count)
	return (isActive(c) and HIGHLIGHT_FONT_COLOR or DISABLED_FONT_COLOR):WrapTextInColorCode(text)
end

-- blizzard: own-channels
local function fillChannel(row, node)
	local c = node.channel
	row.channel = c
	row.pick:SetShown(not c.header and picked ~= nil and picked.id == c.id)
	if c.header then
		row.text:SetPoint("LEFT", 18, 0)
		row.text:SetText(NORMAL_FONT_COLOR:WrapTextInColorCode(c.name))
		row.fold:SetShown(foldable(c))
		row.fold:SetAtlas(collapsed[c.category] and "voicechat-channellist-category-plus" or "voicechat-channellist-category-minus")
	else
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetText(channelText(c))
		row.fold:Hide()
	end
end

-- the right-click menu (ShowDropdown); each choice checks the channel and its rule again when picked
-- blizzard: own-channels
local function channelMenu(row, c)
	local function act(rule, fn)
		return function()
			local now = find(c.name, c.category)
			if now and rule(now) then fn(now) end
		end
	end
	local items = {}
	if canJoin(c) then
		items[#items + 1] = { text = CHAT_JOIN, pick = act(canJoin, function(now) JoinPermanentChannel(now.name) end) }
	end
	if canLeave(c) then
		items[#items + 1] = { text = CHAT_LEAVE, pick = act(canLeave, function(now) LeaveChannelByName(now.name) end) }
	end
	if #items > 0 then HB.UI.ShowMenu(row, items) end
end

-- ChannelButtonHeaderMixin:OnClick folds a header with channels; ChannelButtonMixin:OnClick picks
-- an enabled channel, and its right button opens the menu. An inactive world channel (shown
-- grey) takes the right button only, for its Join.
local function clickChannel(row, button)
	local c = row.channel
	if c.header then
		if button == "LeftButton" and foldable(c) then
			collapsed[c.category] = not collapsed[c.category] or nil
			paint()
		end
		return
	end
	if selectable(c) then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		picked = { name = c.name, category = c.category }
		paint()
	end
	if button == "RightButton" then channelMenu(row, c) end
end

local function makeChannel(row)
	row.pick = row:CreateTexture(nil, "BACKGROUND")
	row.pick:SetAllPoints()
	row.pick:SetColorTexture(1, 0.82, 0, 0.15)
	row.fold = row:CreateTexture(nil, "ARTWORK")
	row.fold:SetSize(12, 12)
	row.fold:SetPoint("LEFT", 3, 0)
	row.text = HB.Style.Text(row, 12)
	row.text:SetPoint("RIGHT", -6, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", clickChannel)
end

-- the rank mark beside a member (ChannelRosterButtonMixin:GetMemberChannelRank, channelRankImages):
-- a guide or newcomer in a newcomer channel, else the owner or a moderator
local RANKS = {
	owner = { "Interface\\GroupFrame\\UI-Group-LeaderIcon" }, moderator = { "Interface\\GroupFrame\\UI-Group-AssistantIcon" },
	mentor = { "newplayerchat-chaticon-guide", true, 15, 13 }, newcomer = { "newplayerchat-chaticon-newcomer", true, 14, 14 },
}
-- blizzard: own-channels
local function rankOf(c, owner, moderator)
	if c.ruleset ~= nil and c.ruleset == Enum.ChatChannelRuleset.Mentor then
		local status = HB.Call(ChatFrameUtil.GetMentorChannelStatus,
			moderator and Enum.PlayerMentorshipStatus.Mentor or Enum.PlayerMentorshipStatus.Newcomer, Enum.ChatChannelRuleset.Mentor)
		if status == Enum.PlayerMentorshipStatus.Mentor then return "mentor" end
		if status == Enum.PlayerMentorshipStatus.Newcomer then return "newcomer" end
		return nil
	end
	return owner and "owner" or moderator and "moderator" or nil
end

-- a member of the channel as C_ChatInfo.GetChannelRosterInfo hands it, its values read; nil
-- without a readable name (the game has no details for it yet)
-- blizzard: own-channels
local function memberInfo(c, index)
	local ok, name, owner, moderator, guid = HB.PCall(C_ChatInfo.GetChannelRosterInfo, c.id, index)
	name = ok and HB.Readable(name, "string")
	if not name then return nil end
	local m = { raw = name, name = name, owner = HB.Readable(owner, "boolean") == true,
		moderator = HB.Readable(moderator, "boolean") == true, guid = HB.Readable(guid, "string") }
	if m.guid then
		if read("boolean", UnitTreatAsPlayerForDisplay, m.guid) then m.name = LFG_FOLLOWER_NAME_PREFIX:format(name) end
		m.location = PlayerLocation:CreateFromGUID(m.guid)
		m.connected = read("boolean", C_PlayerInfo.IsConnected, m.location)
		local okClass, _, class = HB.PCall(C_PlayerInfo.GetClass, m.location)
		m.class = okClass and HB.Readable(class, "string") or nil
	end
	return m
end

-- ChannelRosterButtonMixin:UpdateName: offline grey, else the class colour, else the friends' colour
-- blizzard: own-channels
local function memberColour(m)
	if m.connected == false then return DISABLED_FONT_COLOR:GetRGB() end
	local r, g, b = HB.Style.ClassColor(m.class)
	if r then return r, g, b end
	return FRIENDS_WOW_NAME_COLOR:GetRGB()
end

-- the name in a tooltip when it does not fit (ChannelRosterButtonMixin:OnEnter); a row that now
-- holds another member, or none, takes its tooltip with it
local function memberTip(row)
	if row.member and row.name:IsTruncated() then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(row.member.name, HIGHLIGHT_FONT_COLOR:GetRGB())
		GameTooltip:Show()
	elseif GameTooltip:IsOwned(row) then
		GameTooltip:Hide()
	end
end

local function leaveMember(row)
	row.hover = false
	if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function fillMember(row, node)
	local c = roster.channel
	local m = c and memberInfo(c, node.index)
	row.index, row.member = node.index, m
	row.name:SetText(m and m.name or "")
	if m then row.name:SetTextColor(memberColour(m)) end
	local rank = m and RANKS[rankOf(c, m.owner, m.moderator) or ""]
	row.rank:SetShown(rank ~= nil)
	if rank then
		if rank[2] then row.rank:SetAtlas(rank[1]) else row.rank:SetTexture(rank[1]) end
		row.rank:SetSize(rank[3] or 12, rank[4] or 12)
	end
	if row.hover then memberTip(row) end
end

-- the game's roster menu (ChannelRosterButtonMixin:HandleRightClick), for the member still at
-- this place in the channel still picked
-- blizzard: own-channels
local function memberMenu(row)
	local c, m = current(), row.member
	if not (c and m) then return end
	local now = memberInfo(c, row.index)
	if not (now and now.raw == m.raw and now.guid == m.guid) then return end
	local voice = C_VoiceChat and c.channelType and HB.Call(C_VoiceChat.GetChannelForChannelType, c.channelType)
	local context = { name = now.name, fromRosterFrame = true, owner = now.owner, moderator = now.moderator,
		channelName = c.name, category = c.category, channelType = c.channelType, guid = now.guid,
		isSelf = now.guid ~= nil and now.guid == read("string", UnitGUID, "player"), isOffline = now.connected == false,
		voiceChannel = voice, ownerFrame = row }
	local voiceID = HB.ReadField(voice, "channelID", "number")
	if voiceID and now.guid then context.voiceMemberID = HB.Call(C_VoiceChat.GetMemberID, voiceID, now.guid) end
	HB.PCall(UnitPopup_OpenMenu, "CHAT_ROSTER", context)
end

local function makeMember(row)
	row.rank = row:CreateTexture(nil, "ARTWORK")
	row.rank:SetPoint("LEFT", 4, 0)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("LEFT", 22, 0)
	row.name:SetPoint("RIGHT", -4, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row:RegisterForClicks("RightButtonUp")
	row:SetScript("OnClick", memberMenu)
	row:SetScript("OnEnter", function(self) self.hover = true memberTip(self) end)
	row:SetScript("OnLeave", leaveMember)
	row:SetScript("OnHide", leaveMember)
end

-- the roster of the channel picked (ChannelRosterMixin:UpdateFromTextChannelID): its members in
-- the server's order, each read as its row shows; the name when it has members, the count of a
-- group channel's
-- blizzard: own-channels
paintRoster = function()
	if not shown() then return end
	local c = current()
	local count = c and c.count or 0
	rosterName:SetText((c and count > 0) and c.name or "")
	rosterCount:SetText((c and count > 0 and c.category == GROUP) and ("(%d)"):format(count) or "")
	roster.channel = c
	local nodes = {}
	for i = 1, count do nodes[i] = { key = i, index = i } end
	roster:SetNodes(nodes)
end

-- a new channel (ChannelFrameMixin:TryCreateChannelFromPopup): joined in the main chat window;
-- a name the game refuses gets its notice there
-- blizzard: own-channels
local function create(name, password)
	local ok, zone = HB.PCall(JoinPermanentChannel, name, password, DEFAULT_CHAT_FRAME:GetID(), 1)
	if ok and not (issecretvalue and issecretvalue(zone)) and not zone then
		local info = ChatTypeInfo.CHANNEL
		DEFAULT_CHAT_FRAME:AddMessage(CHAT_INVALID_NAME_NOTICE, info.r, info.g, info.b, info.id)
	end
end

-- the new channel form (CreateChannelPopup): name and password, Enter joins, Tab moves, Esc closes
-- blizzard: own-channels
local function buildForm(w)
	form = CreateFrame("Frame", nil, w)
	form:SetSize(W - LIST_W - 34, 116)
	form:SetPoint("BOTTOMRIGHT", -14, 44)
	form:SetFrameLevel(w:GetFrameLevel() + 20)
	HB.Style.Border(form, "footer", "accent")
	form.title = HB.Style.Text(form, 12, "gold")
	form.title:SetPoint("TOPLEFT", 10, -8)
	form.title:SetText(CHANNEL_NEW_CHANNEL)
	local function field(label, y)
		local t = HB.Style.Text(form, 11)
		t:SetPoint("TOPLEFT", 10, y - 3)
		t:SetText(label)
		local e = HB.UI.Input(form, 160)
		e:SetPoint("TOPRIGHT", -10, y)
		e:SetMaxLetters(31)
		return e
	end
	form.name = field(CHANNEL_CHANNEL_NAME, -28)
	form.password = field(PASSWORD, -54)
	local function submit()
		create(form.name:GetText(), form.password:GetText())
		form:Hide()
	end
	form.ok = HB.UI.Button(form, OKAY, 80, 20)
	form.ok:SetPoint("BOTTOMRIGHT", -96, 8)
	form.ok:SetScript("OnClick", submit)
	form.cancel = HB.UI.Button(form, CANCEL, 80, 20)
	form.cancel:SetPoint("BOTTOMRIGHT", -10, 8)
	form.cancel:SetScript("OnClick", function() form:Hide() end)
	for _, e in ipairs({ form.name, form.password }) do
		e:SetScript("OnEnterPressed", submit)
		e:SetScript("OnEscapePressed", function() form:Hide() end)
		e:SetScript("OnTabPressed", function(self) (self == form.name and form.password or form.name):SetFocus() end)
	end
	form:SetScript("OnShow", function() form.name:SetFocus() end)
	form:SetScript("OnHide", function()
		form.name:SetText("")
		form.password:SetText("")
		form.name:ClearFocus()
		form.password:ClearFocus()
		PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
	end)
	form:Hide()
end

-- blizzard: own-channels
local function build(w)
	win = w
	list = HB.UI.TreeList(w, { rowHeight = 20, make = makeChannel, fill = fillChannel })
	list:SetPoint("TOPLEFT", 12, TOP)
	list:SetSize(LIST_W, H + TOP - 44)
	rosterName = HB.Style.Text(w, 13, "gold")
	rosterName:SetPoint("TOPLEFT", LIST_W + 30, TOP)
	rosterName:SetPoint("RIGHT", -60, 0)
	rosterName:SetJustifyH("LEFT")
	rosterName:SetWordWrap(false)
	rosterCount = HB.Style.Text(w, 13, "gold")
	rosterCount:SetPoint("TOPRIGHT", -16, TOP)
	roster = HB.UI.TreeList(w, { rowHeight = 18, make = makeMember, fill = fillMember })
	roster:SetPoint("TOPLEFT", LIST_W + 30, TOP - 22)
	roster:SetSize(W - LIST_W - 50, H + TOP - 22 - 44)
	newButton = HB.UI.Button(w, ADD, 100, 22)
	newButton:SetPoint("BOTTOMLEFT", 12, 12)
	newButton:SetScript("OnClick", function()
		if form:IsShown() then form:Hide() else
			form:Show()
			PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
		end
	end)
	buildForm(w)
	w:HookScript("OnHide", function() form:Hide() end)
end

-- each opening (ChannelFrameMixin:OnShow): the list and roster as they are now; the game's window
-- may have picked another channel meanwhile
local function refresh()
	sent = nil
	paint()
end

-- an event for the channel picked (UpdateChannelIfSelected, UpdateChannelByNameIfSelected,
-- UpdatePartyChannelIfSelected): its roster again
-- blizzard: own-channels
local function start(part)
	part:RegisterSlash("channels", function() HB.OwnWindows.Toggle("channels") end, "- the chat channels (own windows): show or hide")
	for _, e in ipairs({ "CHANNEL_UI_UPDATE", "CHANNEL_COUNT_UPDATE", "CHANNEL_LEFT" }) do
		part:RegisterEvent(e, function() paint() end)
	end
	for _, e in ipairs({ "MUTELIST_UPDATE", "IGNORELIST_UPDATE", "UNIT_CONNECTION" }) do
		part:RegisterEvent(e, function() paintRoster() end)
	end
	part:RegisterEvent("CHANNEL_ROSTER_UPDATE", function(id)
		if picked and HB.Readable(id, "number") == picked.id then paintRoster() end
	end)
	part:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE_USER", function(...)
		local name = HB.Readable((select(9, ...)), "string")
		if picked and name == picked.name then paintRoster() end
	end)
	local function party()
		local c = shown() and current()
		if c and c.channelType and read("boolean", C_ChatInfo.IsPartyChannelType, c.channelType) then paintRoster() end
	end
	part:RegisterEvent("PARTY_LEADER_CHANGED", party)
	part:RegisterEvent("GROUP_ROSTER_UPDATE", party)
end

-- blizzard: own-channels
HB.OwnWindows.Register({
	id = "channels", kind = "panel", settings = { "owChannels" }, frame = "ChannelFrame",
	title = "Chat Channels", name = "Channels", posKey = "owChannelsPos", size = { W, H },
	loaded = function() return ChannelFrame ~= nil end,
	load = function() return ChannelFrame ~= nil end,
	open = function() ShowUIPanel(ChannelFrame) end,
	start = start, build = build, refresh = refresh,
})

function HB.Test.Channels()
	return { list = list, roster = roster, name = rosterName, count = rosterCount, new = newButton, form = form }
end
