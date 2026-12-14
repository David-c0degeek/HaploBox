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

local win, list, roster, rosterName, rosterCount, retrieving, newButton, form
local collapsed = {}   -- the headers folded, by category, for the session (ChannelListMixin's collapsedStates)
local picked           -- the channel picked: { name, category, id, club, stream, pos }; its display index may move
local sent             -- the display index last handed to SetSelectedDisplayChannel
local focused          -- the community last focused (FocusMembers and the presence subscription)
local hooked           -- the communities window's OnShow hook is in place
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

-- a club or stream ID as C_Club hands it (a number or a string), when readable
local function clubKey(t, key) return HB.ReadField(t, key, "number") or HB.ReadField(t, key, "string") end

-- the subscribed communities with their streams (ChannelListMixin:Update): each club a header
-- (its streams' count, folded by its ID) and its streams under it, in the game's club order
-- (CommunitiesUtil.SortClubs, on our readable copies); a club or stream that cannot be read is
-- left out, and a club without a stream, as the game's. The game's PredictFavorites is not called
-- (it writes the communities window's pending favourites): the order is the server's.
-- blizzard: own-channels
local function communities()
	local clubs = {}
	for _, info in ipairs(read("table", C_Club.GetSubscribedClubs) or {}) do
		local id, name = clubKey(info, "clubId"), HB.ReadField(info, "name", "string")
		if id and name then
			clubs[#clubs + 1] = { clubId = id, name = name, clubType = HB.ReadField(info, "clubType", "number"),
				favoriteTimeStamp = HB.ReadField(info, "favoriteTimeStamp", "number"), joinTime = HB.ReadField(info, "joinTime", "number") }
		end
	end
	HB.PCall(CommunitiesUtil.SortClubs, clubs)
	local out = {}
	for _, club in ipairs(clubs) do
		local streams = {}
		for _, s in ipairs(read("table", C_Club.GetStreams, club.clubId) or {}) do
			local id, name = clubKey(s, "streamId"), HB.ReadField(s, "name", "string")
			if id and name then
				streams[#streams + 1] = { key = "stream " .. club.clubId .. " " .. id, name = name, club = club.clubId, stream = id, category = club.clubId, count = 0,
					active = true, regional = false, channelType = Enum.ChatChannelType.Communities }
			end
		end
		if #streams > 0 then
			out[#out + 1] = { key = "club " .. club.clubId, name = club.name, header = true, category = club.clubId,
				count = #streams, active = true }
			for _, s in ipairs(streams) do out[#out + 1] = s end
		end
	end
	return out
end

-- every display channel and header in the game's order: the group channels, the communities,
-- then the rest (ChannelListMixin:Update)
-- blizzard: own-channels
local function channels()
	local out = {}
	local n = read("number", GetNumDisplayChannels) or 0
	local groups = math.min(read("number", GetNumGroupChannels) or 0, n)
	for id = 1, groups do out[#out + 1] = channelInfo(id) end
	for _, c in ipairs(communities()) do out[#out + 1] = c end
	for id = groups + 1, n do out[#out + 1] = channelInfo(id) end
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

-- the same channel: a stream by its club and stream, a chat channel by its name and category
local function same(a, b)
	if a.club or b.club then return a.club == b.club and a.stream == b.stream end
	return a.name == b.name and a.category == b.category
end

-- this channel as it is now, when exactly one row is it
local function find(c)
	local found
	for _, r in ipairs(channels()) do
		if not r.header and same(r, c) then
			if found then return nil end
			found = r
		end
	end
	return found
end

local function current() return picked and find(picked) end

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
			if not c.header and same(c, picked) then return c end
		end
	end
	local from = picked and picked.pos or 1
	for i = from, #rows do if selectable(rows[i]) then return rows[i] end end
	for i = math.min(from - 1, #rows), 1, -1 do if selectable(rows[i]) then return rows[i] end end
end

-- the community whose members and presence the window follows (ChannelFrameMixin:SetFocusedClub);
-- the game keeps one presence subscription, so each call sets it again
-- blizzard: own-channels
local function focus(club)
	if focused ~= nil and focused ~= club then HB.Call(C_Club.UnfocusMembers, focused) end
	focused = club
	if club ~= nil then
		HB.Call(C_Club.FocusMembers, club)
		HB.Call(C_Club.SetClubPresenceSubscription, club)
	end
end

-- the community the game's channels or communities window showing now follows: known (its club,
-- or none) or not (a value that cannot be read, a call that fails)
-- blizzard: own-channels
local function otherClub()
	local ok, v
	if ChannelFrame and ChannelFrame:IsShown() then
		ok, v = true, ChannelFrame.focusedClubId
	else
		ok, v = HB.PCall(CommunitiesFrame.GetSelectedClubId, CommunitiesFrame)
	end
	if not ok then return false end
	if type(v) == "nil" then return true, nil end
	local club = HB.Readable(v, "number") or HB.Readable(v, "string")
	return club ~= nil, club
end

-- ours closed: our members' focus and the subscription go, as nothing else follows a community.
-- When the game's channels or communities window showing now (Shift, the combat fallback, the
-- communities window opening over ours) follows another community, it holds the subscription:
-- only our members' focus goes; the same community, or one that cannot be told, keeps both.
-- blizzard: own-channels
local function release()
	if focused == nil then return end
	local known, club = true, nil
	if (ChannelFrame and ChannelFrame:IsShown()) or (CommunitiesFrame and CommunitiesFrame:IsShown()) then
		known, club = otherClub()
	end
	if known and club ~= focused then HB.Call(C_Club.UnfocusMembers, focused) end
	if known and club == nil then HB.Call(C_Club.ClearClubPresenceSubscription) end
	focused = nil
end

-- blizzard: own-channels
local function pick(c, rows)
	if not c then picked = nil return end
	local pos
	for i, r in ipairs(rows) do if r == c then pos = i end end
	picked = { name = c.name, category = c.category, id = c.id, club = c.club, stream = c.stream, pos = pos }
	-- a stream picked by a rebuild, as by a click, follows its community
	if c.club ~= nil and c.club ~= focused then focus(c.club) end
	-- the game tells the chat system only of a chat channel (ChannelSupportsText)
	if not c.club and sent ~= c.id then
		sent = c.id
		HB.Call(SetSelectedDisplayChannel, c.id)
	end
end

paint = function()
	if not shown() then return end
	local rows = shownRows()
	pick(choose(rows), rows)
	local nodes = {}
	for _, c in ipairs(rows) do nodes[#nodes + 1] = { key = c.key or c.id, channel = c } end
	list:SetNodes(nodes)
	paintRoster()
end

-- a channel row's text (ChannelButtonMixin:Update): "number. name (members)", the members of a
-- group channel only; a community stream (voice, no text in the game's sense) by its name
-- blizzard: own-channels
local function channelText(c)
	if c.club then return HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(c.name) end
	local count = (c.count > 0 and c.category == GROUP) and ("(%u)"):format(c.count) or ""
	local text = ("%s %s %s"):format(c.number and ("%u."):format(c.number) or "", c.name, count)
	return (isActive(c) and HIGHLIGHT_FONT_COLOR or DISABLED_FONT_COLOR):WrapTextInColorCode(text)
end

-- blizzard: own-channels
local function fillChannel(row, node)
	local c = node.channel
	row.channel = c
	row.pick:SetShown(not c.header and picked ~= nil and same(picked, c))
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
			local now = find(c)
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
-- an enabled channel, and its right button opens the menu (a community stream, ChannelButtonCommunityMixin,
-- first focuses its club and has no menu). An inactive world channel (shown grey) takes the right
-- button only, for its Join.
local function clickChannel(row, button)
	local c = row.channel
	if c.header then
		if button == "LeftButton" and foldable(c) then
			collapsed[c.category] = not collapsed[c.category] or nil
			paint()
		end
		return
	end
	if c.club then focus(c.club) end
	if selectable(c) then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		picked = { name = c.name, category = c.category, club = c.club, stream = c.stream }
		paint()
	end
	if button == "RightButton" and not c.club then channelMenu(row, c) end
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

-- where a member is and its class; online as C_PlayerInfo.IsConnected tells it, unless its row
-- already knows (a community member's presence)
-- blizzard: own-channels
local function located(m, presenceKnown)
	if not m.guid then return m end
	m.location = PlayerLocation:CreateFromGUID(m.guid)
	if not presenceKnown then m.connected = read("boolean", C_PlayerInfo.IsConnected, m.location) end
	local ok, _, class = HB.PCall(C_PlayerInfo.GetClass, m.location)
	m.class = ok and HB.Readable(class, "string") or nil
	return m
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
	if m.guid and read("boolean", UnitTreatAsPlayerForDisplay, m.guid) then m.name = LFG_FOLLOWER_NAME_PREFIX:format(name) end
	return located(m)
end

-- a community member as C_Club.GetMemberInfo hands it, its values read; nil when it cannot be read
-- blizzard: own-channels
local function clubMember(club, id)
	local info = read("table", C_Club.GetMemberInfo, club, id)
	if not info then return nil end
	return { memberId = id, name = HB.ReadField(info, "name", "string"), guid = HB.ReadField(info, "guid", "string"),
		role = HB.ReadField(info, "role", "number"), presence = HB.ReadField(info, "presence", "number"),
		level = HB.ReadField(info, "level", "number"), guildRankOrder = HB.ReadField(info, "guildRankOrder", "number"),
		classID = HB.ReadField(info, "classID", "number"), timerunningSeasonID = HB.ReadField(info, "timerunningSeasonID", "number") }
end

-- a community stream's members (CommunitiesUtil.GetAndSortMemberInfo): our readable copies,
-- sorted by the game's CommunitiesUtil.SortMemberInfo (a sort that fails keeps the order it reached)
-- blizzard: own-channels
local function streamMembers(c)
	local out = {}
	for _, id in ipairs(read("table", C_Club.GetClubMembers, c.club, c.stream) or {}) do
		id = HB.Readable(id, "number")
		out[#out + 1] = id and clubMember(c.club, id) or nil
	end
	HB.PCall(CommunitiesUtil.SortMemberInfo, c.club, out)
	return out
end

-- a community member as its row shows it (UpdateCommunityStreamChannelRosterEntry): the owner or
-- leader and the moderators marked, offline by its presence; nil without a readable name
-- blizzard: own-channels
local function streamMember(info)
	if not info.name then return nil end
	local name = info.name
	if info.timerunningSeasonID and TimerunningUtil then name = HB.Call(TimerunningUtil.AddTinyIcon, name) or name end
	local roles = Enum.ClubRoleIdentifier
	local m = { raw = info.name, name = name, memberId = info.memberId, guid = info.guid,
		owner = info.role ~= nil and (info.role == roles.Owner or info.role == roles.Leader),
		moderator = info.role ~= nil and info.role == roles.Moderator }
	if info.presence ~= nil then m.connected = info.presence ~= Enum.ClubMemberPresence.Offline end
	return located(m, true)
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

-- the member at this place in the roster as it is now
local function memberAt(c, index)
	if not c then return nil end
	if not c.club then return memberInfo(c, index) end
	local info = roster.members and roster.members[index]
	return info and streamMember(info)
end

local function fillMember(row, node)
	local c = roster.channel
	local m = memberAt(c, node.index)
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
	local now
	if c.club then
		local listed
		for _, id in ipairs(read("table", C_Club.GetClubMembers, c.club, c.stream) or {}) do
			if HB.Readable(id, "number") == m.memberId then listed = true end
		end
		local info = listed and clubMember(c.club, m.memberId)
		now = info and streamMember(info)
	else
		now = memberInfo(c, row.index)
	end
	if not (now and now.raw == m.raw and now.guid == m.guid) then return end
	local voice
	if c.club then
		voice = C_VoiceChat and HB.Call(C_VoiceChat.GetChannelForCommunityStream, c.club, c.stream)
	else
		voice = C_VoiceChat and c.channelType and HB.Call(C_VoiceChat.GetChannelForChannelType, c.channelType)
	end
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
-- group channel's. A community stream's (UpdateFromCommunityStream): its members, sorted, and a
-- waiting note in place of the list until the game has them (the game's spinner).
-- blizzard: own-channels
paintRoster = function()
	if not shown() then return end
	local c = current()
	local count = c and c.count or 0
	local waiting = false
	roster.members = nil
	if c and c.club then
		waiting = read("boolean", C_Club.AreMembersReady, c.club) ~= true
		roster.members = streamMembers(c)
		count = #roster.members
	end
	retrieving:SetShown(waiting)
	roster:SetShown(not waiting)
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
	retrieving = HB.Style.Text(w, 12, "gold")
	retrieving:SetPoint("CENTER", roster, "CENTER")
	retrieving:SetText(RETRIEVING_DATA)
	retrieving:Hide()
	newButton = HB.UI.Button(w, ADD, 100, 22)
	newButton:SetPoint("BOTTOMLEFT", 12, 12)
	newButton:SetScript("OnClick", function()
		if form:IsShown() then form:Hide() else
			form:Show()
			PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
		end
	end)
	buildForm(w)
	w:HookScript("OnHide", function()
		form:Hide()
		release()
	end)
end

-- each opening (ChannelFrameMixin:OnShow): the communities window closes (the two share one
-- presence subscription), the list and roster as they are now (the game's window may have picked
-- another channel meanwhile), and a picked stream's community focused
-- blizzard: own-channels
local function refresh()
	if CommunitiesFrame and CommunitiesFrame:IsShown() then HB.PCall(HideUIPanel, CommunitiesFrame) end
	sent = nil
	paint()
	if picked and picked.club then focus(picked.club) end
end

-- the game's channels window opened while ours already shows: its OnShow took the presence
-- subscription and its OnHide cleared it, so ours sets its own again
-- blizzard: own-channels
local function redirected(_, w)
	if w:IsShown() and focused ~= nil then focus(focused) end
end

-- the communities window showing closes ours, as its OnShow closes the game's channels window
-- blizzard: own-channels
local function hookCommunities()
	if hooked or not CommunitiesFrame then return end
	hooked = true
	CommunitiesFrame:HookScript("OnShow", function() if shown() then win:Hide() end end)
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
	for _, e in ipairs({ "CLUB_ADDED", "CLUB_REMOVED", "CLUB_STREAMS_LOADED", "CLUB_STREAM_ADDED", "CLUB_STREAM_REMOVED" }) do
		part:RegisterEvent(e, function() paint() end)
	end
	-- UpdateCommunityChannelIfSelected
	local function club(id)
		if picked and picked.club ~= nil and (HB.Readable(id, "number") or HB.Readable(id, "string")) == picked.club then paintRoster() end
	end
	for _, e in ipairs({ "CLUB_MEMBER_UPDATED", "CLUB_MEMBERS_UPDATED", "CLUB_MEMBER_PRESENCE_UPDATED", "CLUB_MEMBER_ROLE_UPDATED" }) do
		part:RegisterEvent(e, club)
	end
	hookCommunities()
	part:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_Communities" then hookCommunities() end end)
end

-- blizzard: own-channels
HB.OwnWindows.Register({
	id = "channels", kind = "panel", settings = { "owChannels" }, frame = "ChannelFrame",
	title = "Chat Channels", name = "Channels", posKey = "owChannelsPos", size = { W, H },
	loaded = function() return ChannelFrame ~= nil end,
	load = function() return ChannelFrame ~= nil end,
	open = function() ShowUIPanel(ChannelFrame) end,
	start = start, build = build, refresh = refresh, redirected = redirected,
})

function HB.Test.Channels()
	return { list = list, roster = roster, name = rosterName, count = rosterCount, retrieving = retrieving, new = newButton, form = form }
end
