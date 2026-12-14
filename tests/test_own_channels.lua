-- Own windows: the chat channels as HaploBox's window, taking over the game's ChannelFrame (a UI panel).

-- a display channel as GetChannelDisplayInfo hands it
local function chan(name, number, category, o)
	o = o or {}
	return { name = name, number = number, category = category, count = o.count or 0, active = o.active ~= false,
		channelType = o.channelType or 0 }
end
local function head(name, category, count) return { name = name, header = true, category = category, count = count or 1, active = true } end
local GROUP, WORLD, CUSTOM = "CHANNEL_CATEGORY_GROUP", "CHANNEL_CATEGORY_WORLD", "CHANNEL_CATEGORY_CUSTOM"
local function member(name, o)
	o = o or {}
	return { name = name, owner = o.owner, moderator = o.moderator, guid = o.guid or ("Player-" .. name) }
end

local function channelsGame()
	W.calls, W.chat = {}, {}
	local function call(s) W.calls[#W.calls + 1] = s end
	W.ch = { list = { head("Party", GROUP, 1), chan("Party", nil, GROUP, { count = 3, channelType = 1 }),
		head("Global Channels", WORLD, 3), chan("General", 1, WORLD), chan("Trade", 2, WORLD, { active = false }),
		chan("Services", 3, WORLD),
		head("Custom Channels", CUSTOM, 1), chan("mybox", 4, CUSTOM) },
		roster = {}, regional = {}, rulesets = {}, connected = {}, class = {}, followers = {}, up = true, zone = 1 }
	local function at(i) return W.ch.list[i] end
	function GetNumDisplayChannels() return #W.ch.list end
	function GetChannelDisplayInfo(i)
		local c = at(i)
		local members = c and not c.header and W.ch.roster[c.name]
		-- a value the client would mark secret: c.hide = { field = true }
		local function v(k, x) if c.hide and c.hide[k] then W.secrets = W.secrets or {} W.secrets["secret-" .. k] = true return "secret-" .. k end return x end
		if c then return c.name, v("header", c.header == true), false, c.number, members and #members or c.count, v("active", c.active), v("category", c.category), c.channelType end
	end
	function SetSelectedDisplayChannel(i) call("select " .. tostring(i)) end
	function GetNumGroupChannels() return 2 end
	-- the communities: W.clubs.list = { ClubInfo }, streams[clubId] = { ClubStreamInfo },
	-- members[clubId .. "/" .. streamId] = { memberId }, info[memberId] = ClubMemberInfo; W.sub: who holds
	-- the one presence subscription
	W.clubs, W.sub = { list = {}, streams = {}, members = {}, info = {}, ready = {} }, nil
	C_Club = {
		GetSubscribedClubs = function()
			local out = {}
			for i, c in ipairs(W.clubs.list) do out[i] = c end
			return out
		end,
		GetStreams = function(id) return W.clubs.streams[id] or {} end,
		GetClubMembers = function(id, stream) return W.clubs.members[id .. "/" .. stream] or {} end,
		GetMemberInfo = function(_, m) return W.clubs.info[m] end,
		AreMembersReady = function(id) return W.clubs.ready[id] ~= false end,
		FocusMembers = function(id) call("focus " .. id) end,
		UnfocusMembers = function(id) call("unfocus " .. id) end,
		SetClubPresenceSubscription = function(id) call("sub " .. id) W.sub = id end,
		ClearClubPresenceSubscription = function() call("clear") W.sub = nil end,
	}
	-- the game's sorters, here plain orders the tests can tell apart: clubs by name backwards, members by name
	CommunitiesUtil = {
		SortClubs = function(clubs) table.sort(clubs, function(a, b) return a.name > b.name end) end,
		SortMemberInfo = function(_, members) table.sort(members, function(a, b) return a.name < b.name end) return members end,
	}
	Enum.ClubRoleIdentifier = { Owner = 1, Leader = 2, Moderator = 3, Member = 4 }
	Enum.ClubMemberPresence = { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 }
	Enum.ChatChannelType = { None = 0, Custom = 1, PrivateParty = 2, PublicParty = 3, Communities = 4 }
	C_VoiceChat = { GetChannelForCommunityStream = function(club, stream) return { channelID = 900, club = club, stream = stream } end,
		GetChannelForChannelType = function() return nil end, GetMemberID = function() return 5 end }
	RETRIEVING_DATA = "Retrieving data"
	CommunitiesFrame = nil
	function JoinPermanentChannel(name, password, frame, voice)
		call("join " .. tostring(name) .. " " .. tostring(password) .. " " .. tostring(frame) .. " " .. tostring(voice))
		return W.ch.zone
	end
	function LeaveChannelByName(name) call("leave " .. name) end
	C_ChatInfo.GetChannelRosterInfo = function(id, i)
		local m = (W.ch.roster[(at(id) or {}).name or ""] or {})[i]
		if m then return m.name, m.owner == true, m.moderator == true, m.guid end
	end
	C_ChatInfo.IsChannelRegional = function(n)
		if W.ch.regional[n] == "secret" then W.secrets = W.secrets or {} W.secrets["secret-regional"] = true return "secret-regional" end
		return W.ch.regional[n] == true
	end
	C_ChatInfo.GetChannelRuleset = function(n) return W.ch.rulesets[n] or 0 end
	C_ChatInfo.IsRegionalServiceAvailable = function() return W.ch.up end
	C_ChatInfo.IsPartyChannelType = function(t) return t == 1 end
	PlayerLocation = { CreateFromGUID = function(_, guid) return { guid = guid } end }
	C_PlayerInfo = C_PlayerInfo or {}
	C_PlayerInfo.IsConnected = function(loc) return W.ch.connected[loc.guid] end
	C_PlayerInfo.GetClass = function(loc) return nil, W.ch.class[loc.guid] end
	function UnitTreatAsPlayerForDisplay(guid) return W.ch.followers[guid] == true end
	function UnitPopup_OpenMenu(which, context) W.popup = { which = which, context = context } end
	W.popup = nil
	Enum.ChatChannelRuleset = { None = 0, Mentor = 1 }
	Enum.PlayerMentorshipStatus = { None = 0, Newcomer = 1, Mentor = 2 }
	ChatFrameUtil = { GetMentorChannelStatus = function(status) return W.ch.mentorAs or status end }
	DEFAULT_CHAT_FRAME = { GetID = function() return 1 end,
		AddMessage = function(_, text, r, _, _, id) W.chat[#W.chat + 1] = text .. " " .. r .. " " .. id end }
	ChatTypeInfo = { CHANNEL = { r = 1, g = 0.75, b = 0.75, id = 17 } }
	local function colour(tag, r, g, b)
		return { r = r, g = g, b = b, GetRGB = function(self) return self.r, self.g, self.b end,
			WrapTextInColorCode = function(_, s) return tag .. s end }
	end
	HIGHLIGHT_FONT_COLOR, DISABLED_FONT_COLOR = colour("[on]", 1, 1, 1), colour("[off]", 0.5, 0.5, 0.5)
	NORMAL_FONT_COLOR, FRIENDS_WOW_NAME_COLOR = colour("[head]", 1, 0.82, 0), colour("", 0.996, 0.882, 0.361)
	CHAT_JOIN, CHAT_LEAVE, ADD, CHANNEL_NEW_CHANNEL, CHANNEL_CHANNEL_NAME = "Join", "Leave", "Add", "New Channel", "Channel Name"
	PASSWORD, OKAY, CANCEL, CHAT_INVALID_NAME_NOTICE, LFG_FOLLOWER_NAME_PREFIX = "Password", "Okay", "Cancel", "Invalid channel name", "Follower: %s"
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, SOUNDKIT.U_CHAT_SCROLL_BUTTON = 856, 1115
	-- the game's channels window: a UI panel the game opens with ShowUIPanel; HideUIPanel closes it out of combat
	-- its own OnShow takes the presence subscription for a community it has picked (W.nativeClub),
	-- its OnHide clears it (ChannelFrameMixin:OnShow and OnHide)
	local f = CreateFrame("Frame", "ChannelFrame", UIParent)
	f.shown = false
	function f:Show()
		if self.shown then return end
		self.shown = true
		if W.nativeClub then W.sub, self.focusedClubId = W.nativeClub, W.nativeClub end
		for _, fn in ipairs((self.hooks or {}).OnShow or {}) do fn(self) end
	end
	function ShowUIPanel(p) p:Show() end
	function HideUIPanel(p)
		if W.combat or not p.shown then return end
		p.shown = false
		if p == ChannelFrame and W.nativeClub then W.sub, p.focusedClubId = nil, nil end
		if p == CommunitiesFrame then W.sub = nil end
	end
	function ToggleChannelFrame() if ChannelFrame.shown then HideUIPanel(ChannelFrame) else ShowUIPanel(ChannelFrame) end end
end

local function start(db)
	channelsGame()
	liveShowHide()
	W.shift, W.combat = false, false
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owChannels == nil then db.owChannels = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("channels") end
local function ui() return HB.Test.Channels() end
local function calls() return table.concat(W.calls, "|") end
local function click(b, ...) b.scripts.OnClick(b, ...) end
-- the channel list's rows as shown, a mark on the one picked
local function rows()
	local out = {}
	for _, r in ipairs(ui().list.rows) do
		if r:IsShown() then out[#out + 1] = (r.pick:IsShown() and "*" or "") .. r.text:GetText() end
	end
	return table.concat(out, ", ")
end
local function row(name)
	for _, r in ipairs(ui().list.rows) do if r:IsShown() and r.channel and r.channel.name == name and not r.channel.header then return r end end
end
local function headRow(name)
	for _, r in ipairs(ui().list.rows) do if r:IsShown() and r.channel and r.channel.name == name and r.channel.header then return r end end
end
local function members()
	local out = {}
	for _, r in ipairs(ui().roster.rows) do if r:IsShown() then out[#out + 1] = r.name:GetText() end end
	return table.concat(out, ", ")
end
local function menu(r)
	if HaploBoxMenu then HaploBoxMenu:Hide() end
	click(r, "RightButton")
	local out = {}
	for _, it in ipairs(HaploBoxMenu and HaploBoxMenu:IsShown() and HaploBoxMenu.items or {}) do out[#out + 1] = it.text end
	return table.concat(out, ", ")
end

test("channels: off (the default): the game's window", function()
	channelsGame()
	login({ modules = { ownwindows = true } })
	ToggleChannelFrame()
	eq(ChannelFrame.shown, true, "the game's")
	eq(ours(), nil, "ours never built")
end)

test("channels: the game's openings show ours, Shift the game's", function()
	start()
	ToggleChannelFrame()
	eq(ChannelFrame.shown, false, "the game's closed")
	eq(ours():IsShown(), true, "ours")
	SlashCmdList.HAPLOBOX("channels")
	eq(ours():IsShown(), false, "/hb channels closes it")
	SlashCmdList.HAPLOBOX("channels")
	eq(ours():IsShown(), true, "and opens it, through the game's opener")
	ours():Hide()
	W.shift = true
	ToggleChannelFrame()
	eq(ChannelFrame.shown, true, "Shift: the game's")
end)

test("channels: the list as the game's: headers, numbers, group counts, grey when not active; the first channel picked", function()
	start()
	W.ch.roster.General = { member("Ann"), member("Bob") }
	ToggleChannelFrame()
	eq(rows(), "[head]Party, *[on] Party (3), [head]Global Channels, [on]1. General , [off]2. Trade , [on]3. Services , "
		.. "[head]Custom Channels, [on]4. mybox ", "the game's order and text")
	eq(calls(), "select 2", "the game told which channel is picked")
	eq(ui().name:GetText(), "Party", "the roster's title")
	eq(ui().count:GetText(), "(3)", "a group channel's count")
	eq(headRow("Party").fold:IsShown(), true, "a header with channels can fold")
	eq(headRow("Party").fold.atlas, "voicechat-channellist-category-minus", "open")
	click(row("General"), "LeftButton")
	ours():Hide()
	W.calls = {}
	ToggleChannelFrame()
	eq(calls(), "select 4", "each opening tells the game again: its own window may have picked another meanwhile")
end)

test("channels: a regional channel is grey and cannot be picked while the regional service is down", function()
	start()
	W.ch.regional[3] = true
	W.ch.up = false
	ToggleChannelFrame()
	eq(row("Services").text:GetText(), "[off]3. Services ", "grey")
	W.calls = {}
	click(row("Services"), "LeftButton")
	eq(calls(), "", "not picked")
	eq(menu(row("Services")), "", "no Leave either")
	W.ch.up = true
	fire("CHANNEL_UI_UPDATE")
	eq(row("Services").text:GetText(), "[on]3. Services ", "back when it is up")
	eq(menu(row("Services")), "", "a regional channel cannot be left")
end)

test("channels: a header folds its channels, and only with channels", function()
	start()
	W.ch.list[7].count = 0
	ToggleChannelFrame()
	click(headRow("Global Channels"), "LeftButton")
	eq(rows(), "[head]Party, *[on] Party (3), [head]Global Channels, [head]Custom Channels, [on]4. mybox ", "folded")
	eq(headRow("Global Channels").fold.atlas, "voicechat-channellist-category-plus", "marked folded")
	click(headRow("Global Channels"), "RightButton")
	eq(headRow("Global Channels").fold.atlas, "voicechat-channellist-category-plus", "the right button does not fold")
	eq(headRow("Custom Channels").fold:IsShown(), false, "a header without channels shows no fold")
	click(headRow("Custom Channels"), "LeftButton")
	eq(rows():find("mybox") ~= nil, true, "and does not fold")
	click(headRow("Global Channels"), "LeftButton")
	eq(rows():find("General") ~= nil, true, "unfolded")
end)

test("channels: the channel picked stays picked when one is joined ahead of it", function()
	start()
	W.ch.roster.General = { member("Ann"), member("Bob") }
	W.ch.roster.Party = { member("Cid") }
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	eq(members(), "Ann, Bob", "its roster")
	W.calls = {}
	table.insert(W.ch.list, 4, chan("LocalDefense", 5, WORLD))
	fire("CHANNEL_UI_UPDATE")
	eq(rows():find("%*%[on%]1%. General") ~= nil, true, "the same channel picked, at its new place")
	eq(calls(), "select 5", "the game told its new index")
	eq(members(), "Ann, Bob", "its roster, not the channel now at its old index")
	W.calls = {}
	fire("CHANNEL_UI_UPDATE")
	eq(calls(), "", "the game is told only of a change")
end)

test("channels: when the channel picked goes, the next one is picked, else the one before", function()
	start()
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	table.remove(W.ch.list, 4)
	fire("CHANNEL_LEFT", 1, "General")
	eq(rows():find("%*%[on%]3%. Services") ~= nil, true, "the next selectable one (Trade is not active)")
	click(row("mybox"), "LeftButton")
	table.remove(W.ch.list, #W.ch.list)
	fire("CHANNEL_LEFT", 4, "mybox")
	eq(rows():find("%*%[on%]3%. Services") ~= nil, true, "the last one gone: the one before")
end)

test("channels: Join and Leave on a channel's menu, as the game's, checked again at the click", function()
	start()
	ToggleChannelFrame()
	table.insert(W.ch.list, 1, chan("Other", 9, CUSTOM))
	menu(row("General"))
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "leave General", "the menu is for the channel clicked, though the list moved under it as it was picked")
	table.remove(W.ch.list, 1)
	fire("CHANNEL_UI_UPDATE")
	eq(menu(row("Trade")), "Join", "a world channel you are not in")
	eq(menu(row("General")), "Leave", "an active one")
	eq(menu(row("Party")), "", "a group channel cannot be left")
	eq(menu(row("mybox")), "Leave", "a custom one")
	menu(row("Trade"))
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "join Trade nil nil nil", "joined by name, as the game's")
	menu(row("General"))
	table.insert(W.ch.list, 1, chan("Other", 9, CUSTOM))
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "leave General", "the channel moved: still found by its name")
	fire("CHANNEL_UI_UPDATE")
	eq(menu(row("General")), "Leave", "its menu after the list moved")
	W.ch.list[5].active = false
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "no longer in it: nothing")
	menu(row("mybox"))
	table.remove(W.ch.list, #W.ch.list)
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "gone: nothing")
	menu(row("Services"))
	table.insert(W.ch.list, chan("Services", 7, WORLD))
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "two by that name: nothing")
end)

test("channels: the roster as the game's: names, colours and marks", function()
	start()
	W.ch.roster.General = { member("Ann", { owner = true }), member("Bob", { moderator = true }), member("Cid"), member("Dan"),
		member("Eve") }
	W.ch.class["Player-Ann"] = "MAGE"
	W.ch.connected["Player-Cid"] = false
	W.ch.followers["Player-Dan"] = true
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	eq(members(), "Ann, Bob, Cid, Follower: Dan, Eve", "the server's order, a follower marked")
	eq(ui().name:GetText(), "General", "the channel's name")
	eq(ui().count:GetText(), "", "no count outside a group channel")
	local r = ui().roster.rows
	eq(r[1].name.textColor[1], 0.25, "a class colour")
	eq(r[3].name.textColor[1], 0.5, "offline grey")
	eq(r[5].name.textColor[1], 0.996, "else the friends' colour")
	eq(r[1].rank.texture, "Interface\\GroupFrame\\UI-Group-LeaderIcon", "the owner")
	eq(r[2].rank.texture, "Interface\\GroupFrame\\UI-Group-AssistantIcon", "a moderator")
	eq(r[3].rank:IsShown(), false, "no mark")
	W.ch.rulesets[1] = Enum.ChatChannelRuleset.Mentor
	fire("CHANNEL_UI_UPDATE")
	eq(r[1].rank.atlas, "newplayerchat-chaticon-newcomer", "a newcomer channel: newcomers")
	eq(r[2].rank.atlas, "newplayerchat-chaticon-guide", "and guides, not the owner")
	W.ch.mentorAs = Enum.PlayerMentorshipStatus.None
	fire("CHANNEL_UI_UPDATE")
	eq(r[2].rank:IsShown(), false, "no status: no mark")
end)

test("channels: a member the game cannot read yet shows blank, without a menu", function()
	start()
	W.ch.roster.General = { member("Ann"), { name = "secretname" }, member("Cid") }
	W.secrets = { secretname = true }
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	eq(members(), "Ann, , Cid", "blank in its place")
	click(ui().roster.rows[2], "RightButton")
	eq(W.popup, nil, "no menu")
	W.secrets = nil
end)

test("channels: a channel whose name cannot be read is left out", function()
	start()
	W.ch.list[6].name = "hidden"
	W.secrets = { hidden = true }
	ToggleChannelFrame()
	eq(rows():find("3%.") == nil, true, "left out")
	W.secrets = nil
end)

test("channels: the game's roster menu on a member, for that member only", function()
	start()
	W.ch.roster.mybox = { member("Ann", { moderator = true }), member("Bob") }
	W.ch.connected["Player-Bob"] = false
	ToggleChannelFrame()
	click(row("mybox"), "LeftButton")
	local r = ui().roster.rows
	click(r[2], "RightButton")
	local c = W.popup.context
	eq(W.popup.which, "CHAT_ROSTER", "the game's roster menu")
	eq(c.name .. " " .. c.channelName .. " " .. c.category .. " " .. c.guid, "Bob mybox CHANNEL_CATEGORY_CUSTOM Player-Bob", "its member and channel")
	eq(tostring(c.fromRosterFrame) .. tostring(c.owner) .. tostring(c.moderator) .. tostring(c.isOffline) .. tostring(c.isSelf),
		"truefalsefalsetruefalse", "as the game's roster row tells it")
	eq(c.ownerFrame, r[2], "anchored at the row")
	W.popup = nil
	W.ch.roster.mybox = { member("Bob"), member("Ann") }
	click(r[2], "RightButton")
	eq(W.popup, nil, "another member there now: nothing")
end)

test("channels: a long name in full on hover", function()
	start()
	W.ch.roster.General = { member("Annabellethelong") }
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	local r = ui().roster.rows[1]
	r.scripts.OnEnter(r)
	eq(GameTooltip.owner == r, false, "fits: no tooltip")
	r.name.IsTruncated = function() return true end
	r.scripts.OnEnter(r)
	eq(GameTooltip.owner, r, "cut short: its tooltip")
end)

test("channels: the roster follows the game's events for the channel picked only", function()
	start()
	W.ch.roster.General = { member("Ann") }
	W.ch.roster.Party = { member("Cid") }
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	W.ch.roster.General = { member("Ann"), member("Bob") }
	fire("CHANNEL_ROSTER_UPDATE", 2, 1)
	eq(members(), "Ann", "another channel's update")
	fire("CHANNEL_ROSTER_UPDATE", 4, 2)
	eq(members(), "Ann, Bob", "its own")
	W.ch.roster.General = { member("Bob") }
	fire("CHAT_MSG_CHANNEL_NOTICE_USER", "", "", "", "", "", "", "", "", "Trade")
	eq(members(), "Ann, Bob", "a notice for another channel")
	fire("CHAT_MSG_CHANNEL_NOTICE_USER", "", "", "", "", "", "", "", "", "General")
	eq(members(), "Bob", "its own notice")
	W.ch.roster.General = { member("Eve") }
	fire("GROUP_ROSTER_UPDATE")
	eq(members(), "Bob", "a group change: not a group channel")
	click(row("Party"), "LeftButton")
	W.ch.roster.Party = { member("Cid"), member("Dan") }
	fire("PARTY_LEADER_CHANGED")
	eq(members(), "Cid, Dan", "the group channel picked")
end)

test("channels: a new channel from Add, as the game's popup; a name refused says so", function()
	start()
	ToggleChannelFrame()
	local f = ui().form
	click(ui().new)
	eq(f:IsShown(), true, "the form")
	eq(f.name.focused, true, "the name to type")
	f.name:SetText("mybox2")
	f.password:SetText("pw")
	W.calls = {}
	f.name.scripts.OnEnterPressed(f.name)
	eq(calls(), "join mybox2 pw 1 1", "joined in the main chat window")
	eq(f:IsShown(), false, "the form closes")
	eq(#W.chat, 0, "no notice")
	click(ui().new)
	eq(f.name:GetText(), "", "a fresh form")
	f.name:SetText("bad name")
	W.ch.zone = nil
	click(f.ok)
	eq(W.chat[1], "Invalid channel name 1 17", "the game's notice in the channel colour")
	click(ui().new)
	f.name:SetText("x")
	f.name.scripts.OnEscapePressed(f.name)
	eq(f:IsShown(), false, "Esc closes it")
	W.calls = {}
	click(ui().new)
	click(f.cancel)
	eq(calls(), "", "Cancel joins nothing")
	click(ui().new)
	ours():Hide()
	eq(f:IsShown(), false, "closes with the window")
end)

test("channels: a channel value that cannot be read allows no Join or Leave, and is not picked", function()
	start()
	ToggleChannelFrame()
	W.ch.list[4].hide = { active = true }
	W.ch.list[2].hide = { category = true }
	W.ch.list[8].hide = { category = true }
	fire("CHANNEL_UI_UPDATE")
	eq(row("General").text:GetText(), "[off]1. General ", "unknown activity shows grey")
	eq(menu(row("General")), "", "no Join for a channel that may be joined already")
	W.calls = {}
	click(row("General"), "LeftButton")
	eq(calls(), "", "not picked")
	eq(menu(row("Party")), "", "no Leave for a channel whose category is unknown")
	eq(menu(row("mybox")), "", "nor for a custom one")
	W.ch.list[4].hide, W.ch.list[8].hide = nil, nil
	fire("CHANNEL_UI_UPDATE")
	menu(row("General"))
	W.ch.list[4].hide = { active = true }
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "readable when offered, unreadable at the click: nothing")
	W.ch.list[5].hide = { active = true }
	W.ch.list[4].hide = nil
	fire("CHANNEL_UI_UPDATE")
	eq(menu(row("Trade")), "", "a world channel read neither in nor out: no Join")
	W.ch.list[5].hide = nil
	fire("CHANNEL_UI_UPDATE")
	menu(row("Trade"))
	W.ch.list[5].hide = { category = true }
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "Join: the category unreadable at the click")
	W.secrets = nil
end)

test("channels: a header whose category cannot be read does not fold", function()
	start()
	W.ch.list[3].hide = { category = true }
	ToggleChannelFrame()
	eq(headRow("Global Channels").fold:IsShown(), false, "no fold mark")
	click(headRow("Global Channels"), "LeftButton")
	eq(rows():find("General") ~= nil, true, "nothing folds, nothing breaks")
	W.secrets = nil
end)

test("channels: a member's tooltip follows the row when the roster changes under the mouse", function()
	start()
	W.ch.roster.General = { member("Annabellethelong") }
	ToggleChannelFrame()
	click(row("General"), "LeftButton")
	local r = ui().roster.rows[1]
	r.name.IsTruncated = function() return true end
	r.scripts.OnEnter(r)
	eq(GameTooltipTextLeft1.text or GameTooltip.text, "Annabellethelong", "its name")
	W.ch.roster.General = { member("Bobbobbobbobbob") }
	fire("CHANNEL_UI_UPDATE")
	eq(GameTooltip.owner, r, "still its tooltip")
	eq(GameTooltipTextLeft1.text or GameTooltip.text, "Bobbobbobbobbob", "the member now in the row")
	r.name.IsTruncated = function() return false end
	fire("CHANNEL_UI_UPDATE")
	eq(GameTooltip:IsShown(), false, "fits now: gone")
	r.name.IsTruncated = function() return true end
	r.scripts.OnEnter(r)
	ours():Hide()
	eq(GameTooltip:IsShown(), false, "gone with the window")
end)

test("channels: a channel whose regional flag cannot be read is grey, not picked and cannot be left", function()
	start()
	W.ch.regional[4] = "secret"
	ToggleChannelFrame()
	eq(row("mybox").text:GetText(), "[off]4. mybox ", "grey")
	W.calls = {}
	click(row("mybox"), "LeftButton")
	eq(calls(), "", "not picked")
	eq(menu(row("mybox")), "", "no Leave")
	W.secrets = nil
end)

test("channels: a row not known to be a header or a channel is left out, never picked", function()
	start()
	W.ch.list[1].hide = { header = true }
	ToggleChannelFrame()
	eq(calls(), "select 2", "the Party channel picked, not its header")
	eq(headRow("Party"), nil, "the row left out")
	eq(rows():sub(1, 15), "*[on] Party (3)", "the list starts at the channel")
	W.secrets = nil
end)

-- the communities: Beta (20) with two streams, Alpha (10) without any, and one whose name cannot be read
local function clubsGame()
	W.clubs.list = { { clubId = 10, name = "Alpha", clubType = 1 }, { clubId = 20, name = "Beta", clubType = 1 },
		{ clubId = 30, name = "hiddenclub", clubType = 1 } }
	W.secrets = { hiddenclub = true }
	W.clubs.streams[20] = { { streamId = "1", name = "Lounge" }, { streamId = "2", name = "Officers" } }
	W.clubs.streams[30] = { { streamId = "1", name = "Secret" } }
	W.clubs.members["20/1"] = { 101, 102, 103, 104 }
	W.clubs.info = { [101] = { memberId = 101, name = "Zed", guid = "Player-Zed", role = 2, presence = 1 },
		[102] = { memberId = 102, name = "Amy", guid = "Player-Amy", role = 3, presence = 3 },
		[103] = { memberId = 103, name = "Moe", guid = "Player-Moe", role = 4, presence = 1 },
		[104] = { memberId = 104, name = "Ivy", guid = "Player-Ivy", role = 1, presence = 1, timerunningSeasonID = 1 } }
	TimerunningUtil = { AddTinyIcon = function(name) return "@" .. name end }
end

test("channels: the communities between the group channels and the rest, in the game's club order", function()
	start()
	clubsGame()
	ToggleChannelFrame()
	eq(rows(), "[head]Party, *[on] Party (3), [head]Beta, [on]Lounge, [on]Officers, [head]Global Channels, [on]1. General , "
		.. "[off]2. Trade , [on]3. Services , [head]Custom Channels, [on]4. mybox ",
		"a community and its streams; one without streams and one that cannot be read left out")
	eq(menu(row("Lounge")), "", "a stream has no channel menu, as the game's")
	click(headRow("Beta"), "LeftButton")
	eq(rows():find("Lounge") == nil, true, "a community folds")
	W.secrets = nil
end)

test("channels: a stream picked: its members sorted as the game's, its community focused, no chat channel picked", function()
	start()
	clubsGame()
	ToggleChannelFrame()
	W.calls = {}
	W.clubs.ready[20] = false
	click(row("Lounge"), "LeftButton")
	eq(calls(), "focus 20|sub 20", "focused and subscribed; the chat system not told")
	eq(ui().retrieving:IsShown(), true, "waiting for the members")
	eq(ui().roster:IsShown(), false, "no list yet")
	W.clubs.ready[20] = nil
	fire("CLUB_MEMBERS_UPDATED", 10)
	eq(ui().retrieving:IsShown(), true, "another community's update")
	fire("CLUB_MEMBERS_UPDATED", 20)
	eq(ui().retrieving:IsShown(), false, "its members came")
	eq(members(), "Amy, @Ivy, Moe, Zed", "sorted by the game's helper; a timerunner marked")
	eq(ui().name:GetText(), "Lounge", "the stream's name")
	eq(ui().count:GetText(), "", "no count")
	local r = ui().roster.rows
	eq(r[1].name.textColor[1], 0.5, "offline by its presence")
	eq(r[1].rank.texture, "Interface\\GroupFrame\\UI-Group-AssistantIcon", "a moderator")
	eq(r[2].rank.texture, "Interface\\GroupFrame\\UI-Group-LeaderIcon", "the owner")
	eq(r[4].rank.texture, "Interface\\GroupFrame\\UI-Group-LeaderIcon", "the leader")
	eq(r[3].rank:IsShown(), false, "a member")
	W.calls = {}
	click(row("General"), "LeftButton")
	eq(calls(), "select 4", "a chat channel picked: the game told; the focus stays, as the game's")
	W.clubs.info[103].name = "Moses"
	fire("CLUB_MEMBER_UPDATED", 20, 103)
	eq(members(), "", "the roster is the chat channel's now")
	W.secrets = nil
end)

test("channels: a community member's menu, as the game's roster row sends it, for that member only", function()
	start()
	clubsGame()
	ToggleChannelFrame()
	click(row("Lounge"), "LeftButton")
	local r = ui().roster.rows
	click(r[3], "RightButton")
	local c = W.popup.context
	eq(c.name .. " " .. c.channelName .. " " .. c.category .. " " .. c.channelType .. " " .. c.guid, "Moe Lounge 20 4 Player-Moe",
		"the member, the stream, its community and the communities' channel type")
	eq(c.voiceChannel.club .. "/" .. c.voiceChannel.stream, "20/1", "the stream's voice channel")
	eq(c.voiceMemberID, 5, "its voice member")
	W.popup = nil
	W.clubs.info[103].name = "Moses"
	click(r[3], "RightButton")
	eq(W.popup, nil, "the member changed: nothing")
	W.clubs.info[103].name = "Moe"
	click(r[3], "RightButton")
	eq(W.popup ~= nil, true, "the same member again: its menu")
	W.popup = nil
	W.clubs.members["20/1"] = { 101, 102, 104 }
	click(r[3], "RightButton")
	eq(W.popup, nil, "the member left the stream: nothing")
	W.secrets = nil
end)

test("channels: a new stream or community shows at once", function()
	start()
	clubsGame()
	ToggleChannelFrame()
	W.clubs.streams[10] = { { streamId = "1", name = "Hall" } }
	fire("CLUB_STREAM_ADDED", 10, "1")
	eq(rows():find("%[head%]Beta, %[on%]Lounge, %[on%]Officers, %[head%]Alpha, %[on%]Hall, %[head%]Global") ~= nil, true,
		"Alpha with its stream, in the game's club order")
	click(row("Lounge"), "LeftButton")
	W.calls = {}
	click(row("Hall"), "LeftButton")
	eq(calls(), "unfocus 20|focus 10|sub 10", "another community: the first one's members unfocused")
	click(row("Lounge"), "LeftButton")
	W.calls = {}
	W.clubs.streams[20] = nil
	fire("CLUB_STREAM_REMOVED", 20, "1")
	eq(rows():find("%[head%]Alpha, %*%[on%]Hall") ~= nil, true, "the stream gone: the next one picked")
	eq(calls(), "unfocus 20|focus 10|sub 10", "and its community followed")
	W.secrets = nil
end)

test("channels: closing ours gives up the community focus, unless the game's window took it", function()
	start()
	clubsGame()
	ToggleChannelFrame()
	click(row("Lounge"), "LeftButton")
	W.calls = {}
	ours():Hide()
	eq(calls(), "unfocus 20|clear", "given up")
	eq(W.sub, nil, "nobody holds it")
	ToggleChannelFrame()
	eq(W.sub, 20, "each opening focuses the stream picked")
	W.nativeClub = 30
	W.shift = true
	W.calls = {}
	ToggleChannelFrame()
	eq(ours():IsShown(), false, "Shift: the game's window")
	eq(W.sub, 30, "the game's window holds it; ours did not clear it")
	eq(calls(), "unfocus 20", "our community's members unfocused, as the game's window follows another")
	W.shift = false
	HideUIPanel(ChannelFrame)
	ToggleChannelFrame()
	W.nativeClub, W.shift, W.calls = 20, true, {}
	ToggleChannelFrame()
	eq(calls(), "", "the game's window follows the same community: nothing given up")
	W.nativeClub = 30
	W.shift = false
	HideUIPanel(ChannelFrame)
	ToggleChannelFrame()
	eq(W.sub, 20, "ours again")
	ours():Hide()
	W.combat = true
	ToggleChannelFrame()
	eq(W.sub, 30, "in combat the game's window shows and keeps it")
	W.combat = false
	W.secrets = nil
end)

test("channels: the game's window opened while ours shows leaves ours the focus, a chat channel picked or not", function()
	start()
	clubsGame()
	W.nativeClub = 30
	ToggleChannelFrame()
	click(row("Lounge"), "LeftButton")
	ShowUIPanel(ChannelFrame)
	eq(ours():IsShown(), true, "ours still")
	eq(W.sub, 20, "its subscription back after the game's window took and cleared it")
	click(row("General"), "LeftButton")
	ShowUIPanel(ChannelFrame)
	eq(W.sub, 20, "a chat channel picked: the community focused last keeps it")
	W.shift, W.calls = true, {}
	ToggleChannelFrame()
	eq(calls(), "unfocus 20", "handed to the game's window following another community")
	W.shift = false
	HideUIPanel(ChannelFrame)
	ToggleChannelFrame()
	ShowUIPanel(ChannelFrame)
	eq(W.sub, nil, "opened again on a chat channel: no community of ours to set again")
	click(row("Lounge"), "LeftButton")
	W.nativeClub, W.shift, W.calls = 50, true, {}
	W.secrets[50] = true
	ToggleChannelFrame()
	eq(calls(), "", "the game's window follows a community that cannot be read: ours left focused")
	W.shift = false
	HideUIPanel(ChannelFrame)
	W.nativeClub = nil
	ToggleChannelFrame()
	W.shift, W.calls = true, {}
	ToggleChannelFrame()
	eq(calls(), "unfocus 20|clear", "the game's window follows no community: ours given up")
	eq(W.sub, nil, "nobody holds it")
	W.secrets = nil
end)

test("channels: ours and the communities window never show together", function()
	start()
	clubsGame()
	local function communitiesFrame()
		local f = CreateFrame("Frame", "CommunitiesFrame", UIParent)
		f.shown = false
		function f:Show()
			if self.shown then return end
			self.shown = true
			W.sub = 40
			for _, fn in ipairs((self.hooks or {}).OnShow or {}) do fn(self) end
		end
		function f:GetSelectedClubId()
			if W.commClub == "boom" then error("no club") end
			return W.commClub or 40
		end
		return f
	end
	communitiesFrame()
	fire("ADDON_LOADED", "Blizzard_Communities")
	ToggleChannelFrame()
	click(row("Lounge"), "LeftButton")
	W.calls = {}
	ShowUIPanel(CommunitiesFrame)
	eq(ours():IsShown(), false, "the communities window closes ours")
	eq(W.sub, 40, "and keeps its subscription")
	eq(calls(), "unfocus 20", "our community's members unfocused")
	for _, club in ipairs({ "c20", "boom" }) do
		ToggleChannelFrame()
		W.secrets = { hiddenclub = true, c20 = true }
		W.commClub, W.calls = club, {}
		ShowUIPanel(CommunitiesFrame)
		eq(calls(), "", "the communities window's club cannot be told (" .. club .. "): ours left focused")
	end
	W.commClub = nil
	ToggleChannelFrame()
	eq(CommunitiesFrame.shown, false, "ours closes the communities window")
	eq(W.sub, 20, "and takes the subscription")
	W.secrets = nil
end)
