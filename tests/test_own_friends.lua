-- Own windows: the friends window, HaploBox's window in place of the game's SocialUIFrame.

-- W.bn.friends[index] = { bnetAccountID, accountName, battleTag, isFavorite, note, gameAccountInfo = { isOnline,
-- characterName, clientProgram, gameAccountID, playerGuid }, accounts = { game accounts } }
local function friend(id, name, o)
	o = o or {}
	local game = { isOnline = o.online ~= false, characterName = o.char or name .. "char", clientProgram = o.online ~= false and "WoW" or "",
		gameAccountID = id * 10, playerGuid = "Player-" .. id, restriction = o.restriction }
	return { bnetAccountID = id, accountName = name, battleTag = name .. "#1", isFavorite = o.favorite == true,
		gameAccountInfo = game, accounts = o.accounts or { game } }
end

local function friendsGame(o)
	o = o or {}
	W.calls = {}
	local function call(s) W.calls[#W.calls + 1] = s end
	Enum.SocialUIPresenceType = { Unknown = 0, Online = 1, Offline = 2, Away = 3, Busy = 4, AppearOffline = 5 }
	Enum.TitleIconVersion = { Small = 0 }
	BattleNetFriendPartyInviteRestrictionType = { None = 0, NoGameAccounts = 1, Offline = 2 }
	local None = BattleNetFriendPartyInviteRestrictionType.None
	W.bn = { friends = o.friends or { friend(1, "Ann", { favorite = true }), friend(2, "Bob", { online = false }),
		friend(3, "Cid") }, connected = o.connected ~= false, self = Enum.SocialUIPresenceType.Online, refuse = false,
		disabled = false, searches = 0 }
	local function byIndex(i) return W.bn.friends[i] end
	C_BattleNet = {
		IsBattleNetFriendsListSupported = function() return true end,
		IsBattleNetFriendsListEnabled = function() return true end,
		SearchFriends = function()
			W.bn.searches = W.bn.searches + 1
			if W.bn.refuse then error("restricted") end
			local out = {}
			for i = 1, #W.bn.friends do out[#out + 1] = i end
			return out
		end,
		GetFriendAccountInfo = function(i) return byIndex(i) end,
		GetFriendNumGameAccounts = function(i) local f = byIndex(i) return f and #f.accounts or 0 end,
		GetFriendGameAccountInfo = function(i, k) local f = byIndex(i) return f and f.accounts[k] end,
		GetGameAccountInfoByID = function(id)
			for _, f in ipairs(W.bn.friends) do
				for _, g in ipairs(f.accounts) do if g.gameAccountID == id and g.isOnline then return g end end
			end
		end,
	}
	function BNGetNumFriends() return #W.bn.friends end
	function BNGetFriendIndex(id)
		if W.bn.staleIndex then return W.bn.staleIndex end
		for i, f in ipairs(W.bn.friends) do if f.bnetAccountID == id then return i end end
	end
	function BNConnected() return W.bn.connected end
	function BNet_GetBattleTagSelf() return "Me#1234" end
	function BNet_GetBattleTagComponents() return { prefix = "Me", tagSplitSymbol = "#", suffix = "1234" } end
	local plain = { WrapTextInColorCode = function(_, s) return s end }
	BATTLE_TAG_FONT_COLOR, BATTLE_TAG_SUFFIX_FONT_COLOR = plain, plain
	NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0, WrapTextInColorCode = plain.WrapTextInColorCode }
	HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1, WrapTextInColorCode = plain.WrapTextInColorCode }
	local function online(info) return info.gameAccountInfo.isOnline end
	FriendsListUtil = {
		BuildFriendNameDisplayText = function(info) return info.accountName end,
		BuildCharacterNameDisplayText = function(info) return online(info) and info.gameAccountInfo.characterName or "" end,
		BuildCharacterLevelDisplayText = function(info) return online(info) and "60" or "" end,
		BuildCharacterClassDisplayText = function(info) return online(info) and "Mage" or "" end,
		BuildLocationDisplayText = function(info) return online(info) and "Orgrimmar" or "Last online 2 days" end,
		IsPlayingDifferentWoWProject = function() return false end,
		IsPlayingWoW = function(g) return g.clientProgram == "WoW" end,
		GetGameAccountPartyInviteRestriction = function(g) return g.restriction or None end,
		GetBattleNetFriendPartyInviteRestriction = function(i)
			local f = byIndex(i)
			if not (f and online(f)) then return BattleNetFriendPartyInviteRestrictionType.Offline end
			return f.gameAccountInfo.restriction or None
		end,
		GetBattleNetFriendPartyInviteRestrictionText = function(r) return "restricted " .. r end,
		GetBattleNetFriendGameAccountInfoIfExactlyOneDirectInviteTargetExists = function(i)
			local f = byIndex(i)
			if f and #f.accounts == 1 and online(f) then return f.accounts[1] end
		end,
		HasMultipleGameAccounts = function(i) local f = byIndex(i) return f ~= nil and #f.accounts > 1 end,
		InviteOrRequestToJoin = function(guid, id) call("invite " .. guid .. " " .. id) end,
		GetFriendNameColorForFriendType = function() return "blue" end,
	}
	FriendsListSocialCardMixin = {
		HasNote = function(self) return self.elementData.accountInfo.note ~= nil end,
		BuildTooltip = function(self, tip)
			tip:SetText("tip " .. self.elementData.accountInfo.accountName .. " " .. self.elementData.friendIndex)
		end,
	}
	SocialUIUtil = {
		GetIconForPresenceType = function(t) return "presence" .. t end,
		GetLabelForPresenceType = function(t) return "label" .. tostring(t) end,
		GetPresenceTypeSelf = function() return W.bn.self end,
		GetPresenceTypeForBattleNetAccountInfo = function(info)
			if info.presenceError then error("presence") end
			return online(info) and Enum.SocialUIPresenceType.Online or Enum.SocialUIPresenceType.Offline
		end,
		SetBattleNetPresenceFromSocialUIPresence = function(t) call("presence " .. t) end,
	}
	C_SocialRestrictions = { IsFriendsDisabled = function() return W.bn.disabled end }
	C_Texture = { SetTitleIconTexture = function(tex, program) tex.program = program end }
	function UnitPopup_OpenMenu(which, ctx) call("menu " .. which .. " " .. ctx.name .. " " .. ctx.bnetIDAccount) end
	function CreateAtlasMarkup(a) return "{" .. a .. "}" end
	function GameTooltip_AddErrorLine(tip, text) tip:SetText(text) end
	function GameTooltip_AddNormalLine(tip, text) tip:SetText(text) end
	function GameTooltip_SetTitle(tip, text) tip:SetText(text) end
	SOCIAL_UI_FAVORITE_FRIENDS_LIST_HEADER, SOCIAL_UI_FRIENDS_LIST_HEADER = "Favorites (%d/%d)", "Friends (%d/%d)"
	SOCIAL_UI_BATTLE_NET_UNAVAILABLE_NOTICE, SOCIAL_TAB_UNAVAILABLE, SOCIAL_UI_FRIENDS_TAB_NAME = "Battle.net unavailable", "%s unavailable", "Friends"
	SOCIAL_UI_FRIENDS_LIST_PARTY_BUTTON_OFFLINE_TOOLTIP, TRAVEL_PASS_INVITE = "Offline", "Invite"
	SOCIAL_UI_PRESENCE_TYPE_DROPDOWN_TOOLTIP_FORMAT = "Status: %s"
	-- requests, ignores and blocks; W.bn.invites[i] = { inviteID, accountName, friendLevel, creationTimestamp }
	Enum.BattleNetFriendLevel = { RealID = 1, BattleTag = 2, Title = 3 }
	W.bn.invites = o.invites or { { inviteID = 101, accountName = "Eve", friendLevel = 2, creationTimestamp = 50 },
		{ inviteID = 102, accountName = "Fay", friendLevel = 3, creationTimestamp = 60 } }
	W.bn.ignores, W.bn.blocks = o.ignores or { "Gus", "Hal" }, o.blocks or { { 201, "Ida" } }
	W.bn.info = { battleTag = "Me#1234", realID = false }
	W.cvars = { pendingInviteInfoShown = false }
	W.target = nil   -- { name, human, friendly }
	W.legacy, W.titleFriends = false, false
	C_BattleNet.GetFriendInviteInfo = function(i) return W.bn.invites[i] end
	C_BattleNet.SetBlocked = function(id, on) call("block " .. id .. " " .. tostring(on)) end
	C_BattleNet.AreTitleFriendsEnabled = function() return W.titleFriends end
	C_BattleNet.SendTitleFriendInviteByName = function(n) call("title " .. n) end
	function BNGetNumFriendInvites() return #W.bn.invites end
	function BNAcceptFriendInvite(id) call("accept " .. id) end
	function BNDeclineFriendInvite(id) call("decline " .. id) end
	function BNSendFriendInvite(n) call("bninvite " .. n) end
	function BNGetInfo() return 1, W.bn.info.battleTag, 3, "", false, false, W.bn.info.realID end
	function BNFeaturesEnabledAndConnected() return W.bn.connected end
	function BNGetNumBlocked() return #W.bn.blocks end
	function BNGetBlockedInfo(i) local b = W.bn.blocks[i] if b then return b[1], b[2] end end
	C_FriendList = {
		GetNumIgnores = function() return #W.bn.ignores end,
		GetIgnoreName = function(i) return W.bn.ignores[i] end,
		DelIgnoreByIndex = function(i) call("unignore " .. i .. " " .. W.bn.ignores[i]) end,
		AddIgnore = function(n) call("ignore " .. n) end,
		AddFriend = function(n) call("friend " .. n) end,
		IsLegacyFriendSystemEnabled = function() return W.legacy end,
		GetFriendInfo = function() return nil end,
	}
	FriendsListUtil.GetRelativeTimeText = function(ts) return "t" .. ts end
	FriendsListUtil.CanAddFriendRequestSenderToBattleNetBlockList = function(i)
		local inv = W.bn.invites[i]
		return inv ~= nil and inv.friendLevel ~= Enum.BattleNetFriendLevel.Title
	end
	C_CVar.SetCVar = function(k, v) W.cvars[k] = v == "1" call("cvar " .. k) end
	function GetUnitName() return W.target and W.target.name end
	function UnitIsHumanPlayer() return W.target ~= nil and W.target.human end
	function UnitCanCooperate() return W.target ~= nil and W.target.friendly end
	NameUtil = { GetUnmodifiedUnitFullName = function() return W.target and W.target.name .. "-Realm" end }
	UIErrorsFrame.AddExternalErrorMessage = function(_, m) call("error " .. m) end
	BATTLENET_FONT_COLOR, FRIENDS_GRAY_COLOR = plain, plain
	SOCIAL_UI_FRIEND_REQUESTS_TAB_NAME, SOCIAL_UI_MENU_IGNORE_LIST_BUTTON_LABEL = "Requests", "Ignore List"
	SOCIAL_UI_FRIEND_REQUESTS_RECEIVED_HEADER, SOCIAL_UI_FRIEND_REQUESTS_CARD_TIMESTAMP_FORMAT = "Received (%d)", "sent %s"
	SOCIAL_UI_FRIEND_REQUESTS_CARD_REAL_ID_LABEL, SOCIAL_UI_FRIEND_REQUESTS_CARD_BATTLE_NET_LABEL = "Real ID", "Battle.net"
	SOCIAL_UI_FRIEND_REQUESTS_CARD_TITLE_LABEL, SOCIAL_UI_FRIEND_REQUESTS_REAL_ID_WARNING = "WoW", "Real ID warning"
	SOCIAL_UI_IGNORE_LIST_IGNORE_HEADER, SOCIAL_UI_IGNORE_LIST_BATTLE_NET_BLOCK_HEADER = "Ignored", "Blocked"
	SOCIAL_UI_IGNORE_LIST_REMOVE_BUTTON_LABEL, SOCIAL_UI_IGNORE_LIST_BLOCK_BUTTON_LABEL = "Remove", "Ignore Player"
	SOCIAL_UI_FRIENDS_LIST_ADD_FRIEND_BUTTON_LABEL, SOCIAL_UI_FRIEND_REQUESTS_ADD_FRIEND_BUTTON_LABEL = "Add Friend", "Add a Friend"
	BLOCK_INVITES, BLOCK_INVITES_CONFIRMATION = "Block Invites", "Block %s?"
	ADD_NEW_FRIEND, ENTER_CHARACTER_NAME_OR_BATTLETAG, SEND_REQUEST = "Add Friend", "Name or BattleTag", "Send"
	ADD_IGNORE_LABEL, ADDING_FRIENDS_DISABLED = "Ignore whom?", "Adding friends is disabled"
	BATTLENET_UNAVAILABLE, ERR_SYSTEM_DISABLED = "BN unavailable", "System disabled"
	-- Quick Join; W.sq.info[guid] = { canJoin, need = { tank, healer, damage }, members, queues }
	local function q(kind, name) return { queueData = { queueType = kind, name = name } } end
	W.q = q
	W.sq = { on = true, groups = { "Party-1", "Party-2" }, roles = { true, true, true }, join = true, info = {
		["Party-1"] = { canJoin = true, need = { true, true, true }, members = { { guid = "P11" }, { guid = "P12" } },
			queues = { q("lfg", "Deadmines") } },
		["Party-2"] = { canJoin = false, need = { false, false, true }, members = { { guid = "P21" } },
			queues = { q("pvp", "Arathi") } },
	} }
	W.inGroup = false
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
	C_SocialQueue = {
		IsSystemSupported = function() return true end,
		IsSystemEnabled = function() return W.sq.on end,
		GetAllGroups = function() return W.sq.groups end,
		GetGroupInfo = function(g)
			local i = W.sq.info[g]
			if i then return i.canJoin, #i.queues, i.need[1], i.need[2], i.need[3] end
		end,
		GetGroupMembers = function(g) local i = W.sq.info[g] return i and i.members end,
		GetGroupQueues = function(g) local i = W.sq.info[g] return i and i.queues end,
		RequestToJoin = function(g, t, h, d)
			call("join " .. g .. " " .. tostring(t) .. " " .. tostring(h) .. " " .. tostring(d))
			return W.sq.join
		end,
	}
	C_LFGList = { GetAvailableRoles = function() return W.sq.roles[1], W.sq.roles[2], W.sq.roles[3] end }
	function IsInGroup() return W.inGroup end
	function SocialQueueUtil_GetRelationshipInfo(guid) return "N" .. guid, "|cffc", "guild", "link:" .. guid end
	function SocialQueueUtil_GetQueueName(data) return data.name end
	function SocialQueueUtil_GetHeaderName(g) return "head " .. g end
	function SocialQueueUtil_HasRelationshipWithLeader() return true end
	function SocialQueueUtil_SetTooltip(tip, title, queues, canJoin)
		tip:SetText(title .. " " .. #queues .. " " .. tostring(canJoin))
	end
	function WillAcceptInviteRemoveQueues() return W.sq.removeQueues == true end
	function GetIconForRole(role, off) return role .. (off and "-off" or "") end
	LinkUtil = { SplitLink = function(l) return l, "text" end }
	function SetItemRef(link) call("whisper " .. link) end
	UIErrorsFrame.AddMessage = function(_, m) call("error " .. m) end
	SOCIAL_UI_QUICK_JOIN_TAB_NAME, JOIN_QUEUE, SIGN_UP, WHISPER = "Quick Join", "Join", "Sign Up", "Whisper"
	QUICK_JOIN_FAILED, QUICK_JOIN_ALREADY_IN_PARTY, QUICK_JOIN_ROLE_NOT_NEEDED = "Join failed", "In a party", "Not needed"
	YOUR_CLASS_MAY_NOT_PERFORM_ROLE, ACCEPTING_INVITE_WILL_REMOVE_QUEUE = "Not your class", "Leaves your queues"
	LFG_LIST_IN_QUOTES, PLAYER_LIST_DELIMITER, DISABLED_FONT_COLOR_CODE = "'%s'", ",", "|cgrey"
	FONT_COLOR_CODE_CLOSE, UNKNOWNOBJECT = "|r", "Unknown"
	ROLE_DESCRIPTION1, ROLE_DESCRIPTION2, ROLE_DESCRIPTION3 = "Damage", "Tank", "Healer"
	CreateFrame("Frame", "SocialUIFrame")
	SocialUIFrame.shown = false
end

local function gameSocial()
	if SocialUIFrame:IsShown() then SocialUIFrame:Hide() else SocialUIFrame:Show() end
end
local COMMANDS = { TOGGLESOCIAL = gameSocial }
local function press(key)
	local o = W.overrides and W.overrides[key]
	if o and o.button then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) return end
	local command = o and o.command or GetBindingAction(key)
	if COMMANDS[command] then COMMANDS[command]() end
end

local function start(o, db)
	friendsGame(o)
	liveShowHide()
	W.combat, W.shift = false, false
	W.bindings = { TOGGLESOCIAL = { "O" }, TOGGLEFRIENDSTAB = { "F" } }
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owFriends == nil then db.owFriends = true end
	login(db)
	HB.layout.owFriendsPos = { 100, 700 }
end

local function ours() return HB.Test.OwnWindow("friends") end
local function ui() return HB.Test.Friends() end
local function calls() return table.concat(W.calls, "|") end
local function open() press("O") W.calls = {} end
-- the rows' first lines, top to bottom
local function lines()
	local out = {}
	for _, item in ipairs(ui().list.flat) do out[#out + 1] = item.node.text or item.node.info.accountName end
	return table.concat(out, " | ")
end
local function rowOf(name)
	for _, row in ipairs(ui().list.rows) do
		if row:IsShown() and row.node and row.node.info and row.node.info.accountName == name then return row end
	end
end
local function tipText()
	return GameTooltip.text
end
local function page(key) local b = ui().pages[key] b.scripts.OnClick(b) end
local function names(l)
	local out = {}
	for _, item in ipairs(l.flat) do out[#out + 1] = item.node.text or (item.node.info and item.node.info.accountName) or item.node.name end
	return table.concat(out, " | ")
end
local function rowIn(l, name)
	for _, row in ipairs(l.rows) do
		local n = row.node and (row.node.name or (row.node.info and row.node.info.accountName))
		if row:IsShown() and n == name then return row end
	end
end
local function click(b) b.scripts.OnClick(b) end
local function typeIn(box, s)
	box:SetText(s)
	for _, fn in ipairs(box.hooks and box.hooks.OnTextChanged or {}) do fn(box, true) end
end
local function asking()
	advance(0.1)   -- a question shows once the frame after the last one has passed
	local a = HB.Test.UIAsking()
	return a and a.q
end

test("friends: off (the default): the social key stays the game's", function()
	friendsGame()
	W.bindings = { TOGGLESOCIAL = { "O" } }
	login({ modules = { ownwindows = true } })
	eq(W.overrides and W.overrides.O, nil, "O not taken")
	press("O")
	eq(SocialUIFrame:IsShown(), true, "the game's friends window")
	eq(ours(), nil, "ours never built")
end)

test("friends: the social key opens ours; the list under the game's headers in its order", function()
	start({ friends = { friend(1, "Ann", { favorite = true }), friend(2, "Bob", { online = false }), friend(3, "Cid"),
		friend(4, "Dee", { favorite = true, online = false }) } })
	press("O")
	eq(ours():IsShown(), true, "ours")
	eq(SocialUIFrame:IsShown(), false, "the game's untouched")
	eq(lines(), "Favorites (1/2) | Ann | Dee | Friends (1/2) | Bob | Cid", "favorites first, each in the game's index order, with online/total")
	local header = ui().list.rows[1]
	header.scripts.OnClick(header, "LeftButton")
	eq(lines(), "Favorites (1/2) | Friends (1/2) | Bob | Cid", "a title folds its friends")
	press("O")
	press("O")
	eq(lines(), "Favorites (1/2) | Friends (1/2) | Bob | Cid", "still folded when opened again")
	SlashCmdList.HAPLOBOX("friends")
	eq(ours():IsShown(), false, "/hb friends closes it")
	eq(W.overrides.F and W.overrides.F.button ~= nil, true, "the friends-list key is ours too")
	press("F")
	eq(ours():IsShown(), true, "and opens it")
	eq(W.overrides["SHIFT-O"] and W.overrides["SHIFT-O"].command, "TOGGLESOCIAL", "Shift with the social key: the game's")
	SocialUIFrame:Show()
	HB.OwnWindows.BindKeys()
	eq(W.overrides.O, nil, "the game's window shown: its keys are the game's")
end)

test("friends: each card from the game's own builders; an unreadable record left out", function()
	start()
	W.secrets = { [W.bn.friends[3]] = true }
	open()
	eq(lines(), "Favorites (1/1) | Ann | Friends (0/1) | Bob", "Cid's record cannot be read: left out")
	W.secrets = { [W.bn.friends[3].gameAccountInfo] = true }
	fire("BN_FRIEND_INFO_CHANGED")
	eq(lines(), "Favorites (1/1) | Ann | Friends (0/1) | Bob", "nor his game record")
	W.secrets = {}
	local ann, bob = rowOf("Ann"), rowOf("Bob")
	eq(ann.name:GetText(), "Ann {friends-icon-favorites}", "the friend's name with the favourite star")
	eq(ann.detail:GetText(), "Annchar 60 Mage Orgrimmar", "the character and where")
	eq(bob.detail:GetText(), "Last online 2 days", "offline: when last seen")
	eq(ann.presence.atlas, "presence1", "online")
	eq(bob.presence.atlas, "presence2", "offline")
	eq(ann.game:IsShown(), true, "the game's icon")
	eq(ann.game.program, "WoW", "for the game played")
	eq(bob.game:IsShown(), false, "offline: no game icon")
	eq(ann.party:IsEnabled(), true, "online: can invite")
	eq(bob.party:IsEnabled(), false, "offline: cannot")
	W.secrets = { Annchar = true, WoW = true }   -- a builder's text and a nested field the game keeps secret
	W.bn.friends[3].presenceError = true   -- and a helper that errors
	fire("BN_FRIEND_INFO_CHANGED")
	ann = rowOf("Ann")
	eq(ann.detail:GetText(), "60 Mage Orgrimmar", "the secret text left out")
	eq(ann.game:IsShown(), false, "no game icon from a secret client")
	eq(rowOf("Cid").name:GetText(), "Cid", "the rest of the list still paints")
	W.secrets = {}
end)

test("friends: why there is no list", function()
	start()
	W.bn.refuse = true
	open()
	eq(ui().message:GetText(), "The friends list cannot be read right now.", "the game refused the search")
	eq(ui().list:IsShown(), false, "no list")
	W.bn.refuse, W.bn.connected = false, false
	fire("BN_DISCONNECTED")
	eq(ui().message:GetText(), "Battle.net unavailable", "Battle.net down")
	eq(ui().battleTag:GetText(), "Battle.net unavailable", "and in the bar")
	W.bn.connected, W.bn.disabled = true, true
	fire("BN_CONNECTED")
	eq(ui().message:GetText(), "Friends unavailable", "friends turned off, as the game's text")
	W.bn.disabled = false
	fire("BN_FRIEND_INFO_CHANGED")
	eq(ui().list:IsShown(), true, "the list back")
	eq(ui().battleTag:GetText(), "Me#1234", "your BattleTag")
end)

test("friends: the tooltip is the game's own, refreshed when a row takes another friend", function()
	start()
	open()
	local row = rowOf("Ann")
	row.scripts.OnEnter(row)
	eq(tipText(), "tip Ann 1", "the game's card tooltip for that friend")
	table.remove(W.bn.friends, 1)
	fire("BN_FRIEND_LIST_SIZE_CHANGED")
	eq(GameTooltip:IsOwned(row) and tipText() ~= "tip Ann 1", true, "the row under the mouse shows its new friend's")
	row.scripts.OnLeave(row)
	eq(GameTooltip:IsShown(), false, "gone with the mouse")
end)

test("friends: the tooltip is for the friend shown, though the list moved before a repaint", function()
	start()
	open()
	local row = rowOf("Cid")
	W.bn.friends = { W.bn.friends[3], W.bn.friends[1], W.bn.friends[2] }   -- no event yet
	row.scripts.OnEnter(row)
	eq(tipText(), "tip Cid 1", "Cid's record at Cid's index now")
	row.scripts.OnLeave(row)
	table.remove(W.bn.friends, 1)   -- Cid gone, still no event
	row.scripts.OnEnter(row)
	eq(GameTooltip:IsOwned(row) and GameTooltip:IsShown(), false, "a friend gone: no tooltip")
end)

test("friends: the right-click menu goes to the friend shown, wherever the list moved it", function()
	start()
	open()
	local row = rowOf("Cid")
	W.bn.friends = { W.bn.friends[3], W.bn.friends[1], W.bn.friends[2] }   -- reordered under the open window
	row.scripts.OnClick(row, "RightButton")
	eq(calls(), "menu BN_FRIEND Cid 3", "Cid's menu, from Cid's record now")
	W.calls = {}
	local bob = rowOf("Bob")
	bob.scripts.OnClick(bob, "RightButton")
	eq(calls(), "menu BN_FRIEND_OFFLINE Bob 2", "an offline friend's menu")
	W.calls = {}
	table.remove(W.bn.friends, 1)   -- Cid gone
	row.scripts.OnClick(row, "RightButton")
	eq(calls(), "", "a friend gone gets no menu")
	W.bn.staleIndex = 1   -- the game's index answer points at someone else
	row.scripts.OnClick(row, "RightButton")
	eq(calls(), "", "an index holding another friend gets no menu")
	W.bn.staleIndex = nil
end)

test("friends: the invite button invites the friend shown, checked again at the click", function()
	start()
	open()
	local cid = rowOf("Cid")
	W.bn.friends = { W.bn.friends[3], W.bn.friends[1], W.bn.friends[2] }
	cid.party.scripts.OnClick(cid.party)
	eq(calls(), "invite Player-3 30", "Cid, though the list moved")
	W.calls = {}
	local ann = rowOf("Ann")
	W.bn.friends[2].gameAccountInfo.restriction = 2   -- Ann can no longer be invited
	ann.party.scripts.OnClick(ann.party)
	eq(calls(), "", "restricted since: nothing sent")
	fire("BN_FRIEND_INFO_CHANGED")
	eq(ann.party:IsEnabled(), false, "and its button greys")
	ann.party.scripts.OnEnter(ann.party)
	eq(tipText(), "restricted 2", "with the game's reason")
	ann.party.scripts.OnLeave(ann.party)
	local bob = rowOf("Bob")
	bob.party.scripts.OnEnter(bob.party)
	eq(tipText(), "Offline", "offline: the game's offline text")
	bob.party.scripts.OnLeave(bob.party)
	eq(GameTooltip:IsShown(), false, "gone with the mouse")
end)

test("friends: several game accounts: a menu, each checked again when chosen", function()
	local a = { isOnline = true, characterName = "Ann1", clientProgram = "WoW", gameAccountID = 11, playerGuid = "Player-11" }
	local b = { isOnline = true, characterName = "Ann2", clientProgram = "WoW", gameAccountID = 12, playerGuid = "Player-12" }
	local f = friend(1, "Ann")
	f.accounts = { a, b }
	start({ friends = { f, friend(2, "Bob") } })
	open()
	local row = rowOf("Ann")
	row.party.scripts.OnClick(row.party)
	local m = HaploBoxMenu
	eq(m.items[1].title, "Invite", "the game's title")
	eq(m.items[2].text .. "," .. m.items[3].text, "Ann1,Ann2", "each game account")
	m.items[2].pick()
	eq(calls(), "invite Player-11 11", "the one chosen")
	W.calls = {}
	a.isOnline = false   -- logged out while the menu is open
	m.items[2].pick()
	eq(calls(), "", "logged out: nothing sent")
	b.restriction = 2
	m.items[3].pick()
	eq(calls(), "", "restricted: nothing sent")
	b.restriction = nil
	b.clientProgram = "App"   -- now on the Battle.net app
	m.items[3].pick()
	eq(calls(), "", "not in WoW: nothing sent")
	b.clientProgram = "WoW"
	f.accounts = { a }   -- that game account now belongs to someone else
	W.bn.friends[2].accounts = { b }
	m.items[3].pick()
	eq(calls(), "", "no longer Ann's: nothing sent")
	f.accounts = { a, b }
	W.bn.friends = { friend(2, "Bob") }   -- Ann gone
	m.items[3].pick()
	eq(calls(), "", "the friend gone: nothing sent")
	HB.UI.CloseMenus()
end)

test("friends: your presence, set as the game's menu sets it", function()
	start()
	open()
	local p = ui().presence
	eq(p.icon.atlas, "presence1", "online")
	p.scripts.OnClick(p)
	local m = HaploBoxMenu
	eq(#m.items, 4, "online, away, busy, appear offline")
	eq(m.items[4].text, "{presence5} label5", "each with the game's icon and label")
	eq(m.items[1].current, true, "the current one marked")
	m.items[1].pick()
	eq(calls(), "", "the current one: nothing")
	m.items[2].pick()
	eq(calls(), "presence 3", "away, through the game's helper")
	HB.UI.CloseMenus()
	W.bn.self = Enum.SocialUIPresenceType.Away
	fire("PLAYER_FLAGS_CHANGED")
	eq(p.icon.atlas, "presence3", "the bar follows")
end)

test("friends: hidden, the game's updates paint nothing", function()
	start()
	open()
	press("O")
	local before = W.bn.searches
	fire("BN_FRIEND_INFO_CHANGED")
	eq(W.bn.searches, before, "no search while closed")
end)

test("friends: the pages; the request count on its button; the friends-list key opens Friends", function()
	start()
	open()
	eq(ui().pages.requests:GetText(), "Requests (2)", "two requests waiting")
	page("blocked")
	eq(ui().blocked:IsShown(), true, "the blocked list")
	eq(ui().list:IsShown(), false, "not the friends")
	eq(ui().action:GetText(), "Ignore Player", "its button")
	press("O")
	press("O")
	eq(ui().blocked:IsShown(), true, "the social key: the page last shown")
	press("F")
	eq(ui().list:IsShown(), true, "the friends-list key: Friends")
	eq(ui().action:GetText(), "Add Friend", "Add Friend there")
end)

test("friends: requests as the game lists them; accept and decline the request shown", function()
	start()
	open()
	page("requests")
	local r = ui().requests
	eq(names(r), "Received (2) | Eve | Fay", "the header with the count, then each request")
	local eve = rowIn(r, "Eve")
	eq(eve.name:GetText(), "Eve", "the name")
	eq(eve.detail:GetText(), "Battle.net  sent t50", "its kind and age")
	eve.scripts.OnEnter(eve)
	eq(tipText(), "Battle.net", "the tooltip's lines as the card's (the stub keeps the last)")
	eve.scripts.OnLeave(eve)
	W.bn.invites = { W.bn.invites[2], W.bn.invites[1] }   -- reordered, no event
	click(eve.accept)
	eq(calls(), "accept 101", "Eve's request, by its ID")
	W.calls = {}
	eve = rowIn(r, "Eve")   -- the repaint after Accept moved her
	W.bn.invites = { W.bn.invites[1] }   -- Eve's gone, no event
	click(eve.accept)
	eq(calls(), "", "a request gone: nothing sent")
	local fay = rowIn(r, "Fay")
	click(fay.decline)
	local m = HaploBoxMenu
	eq(#m.items, 1, "a WoW friend's request: Decline only, as the game's")
	m.items[1].pick()
	eq(calls(), "decline 102", "declined")
	W.calls = {}
	fay = rowIn(r, "Fay")
	click(fay.decline)
	W.bn.invites = {}   -- gone while the menu was open
	HaploBoxMenu.items[1].pick()
	eq(calls(), "", "a request gone: no decline")
end)

test("friends: block invites asks first; the answer acts only while the request can still be answered", function()
	start()
	open()
	page("requests")
	local eve = rowIn(ui().requests, "Eve")
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	eq(asking().text, "Block Eve?", "our question, the game's text")
	HB.Test.Answer(true)
	eq(calls(), "block 101 true|decline 101", "blocked and declined")
	W.calls = {}
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	W.bn.invites[1].friendLevel = 3   -- now a request the game will not let you block
	HB.Test.Answer(true)
	eq(calls(), "", "no longer blockable: nothing sent")
	W.bn.invites[1].friendLevel = 2
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	W.bn.disabled = true
	fire("BN_FRIEND_INFO_CHANGED")
	eq(asking(), nil, "friends turned off: the question goes")
	W.bn.disabled = false
	fire("BN_FRIEND_INFO_CHANGED")
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	table.remove(W.bn.invites, 1)
	fire("BN_FRIEND_INVITE_REMOVED")
	eq(asking(), nil, "the request gone: the question goes")
	W.bn.invites = { { inviteID = 101, accountName = "Eve", friendLevel = 2, creationTimestamp = 50 } }
	fire("BN_FRIEND_INVITE_ADDED")
	eve = rowIn(ui().requests, "Eve")
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	page("friends")
	eq(asking(), nil, "another page: the question goes")
	page("requests")
	click(eve.decline)
	HaploBoxMenu.items[2].pick()
	W.bn.disabled = true   -- no event: the answer itself checks
	HB.Test.Answer(true)
	eq(calls(), "", "answered after friends were turned off: nothing sent")
	W.bn.disabled = false
	W.bn.invites = { { inviteID = 101, accountName = "Eve", friendLevel = 2, creationTimestamp = 50 },
		{ inviteID = 103, accountName = "Rin", friendLevel = 2, creationTimestamp = 70 } }
	fire("BN_FRIEND_INVITE_ADDED")
	click(rowIn(ui().requests, "Eve").decline)
	HaploBoxMenu.items[2].pick()
	click(rowIn(ui().requests, "Rin").decline)
	HaploBoxMenu.items[2].pick()
	eq(asking().text, "Block Rin?", "Rin's question replaces Eve's")
	page("friends")
	eq(asking(), nil, "and still goes with the page")
end)

test("friends: a late block answer from another page sends nothing", function()
	start()
	open()
	page("requests")
	click(rowIn(ui().requests, "Eve").decline)
	HaploBoxMenu.items[2].pick()
	eq(asking() ~= nil, true, "the question")
	local q = HB.Test.UIAsking().q
	page("friends")
	q.accept(q.data)   -- a callback that arrives anyway
	eq(calls(), "", "not on the requests page: nothing sent")
end)

test("friends: without the game's friends list only the Ignore List is offered", function()
	start()
	open()
	page("requests")
	C_BattleNet.IsBattleNetFriendsListEnabled = function() return false end
	fire("BN_INFO_CHANGED")
	eq(ui().blocked:IsShown(), true, "falls back to the Ignore List")
	eq(ui().pages.requests:IsEnabled(), false, "Requests off")
	eq(ui().pages.friends:IsEnabled(), false, "Friends off")
	page("requests")
	eq(ui().blocked:IsShown(), true, "a click does not open it")
	click(rowIn(ui().blocked, "Gus").remove)
	eq(calls(), "unignore 1 Gus", "the Ignore List still works")
	C_BattleNet.IsBattleNetFriendsListEnabled = function() return true end
	fire("BN_INFO_CHANGED")
	eq(ui().pages.requests:IsEnabled(), true, "back on")
end)

test("friends: the Real ID notice comes before Real ID requests, and is checked at Accept", function()
	start({ invites = { { inviteID = 101, accountName = "Eve", friendLevel = 1, creationTimestamp = 50 } } })
	W.bn.info.realID = true
	open()
	page("requests")
	eq(ui().realId:IsShown(), true, "the notice")
	eq(ui().requests:IsShown(), false, "in place of the requests")
	click(ui().realId.continue)
	eq(W.cvars.pendingInviteInfoShown, true, "Continue: seen, as the game's CVar")
	eq(ui().requests:IsShown(), true, "the requests")
	local eve = rowIn(ui().requests, "Eve")
	W.cvars.pendingInviteInfoShown = false   -- due again before the click (reset elsewhere)
	W.calls = {}
	click(eve.accept)
	eq(calls(), "", "the notice due: nothing accepted")
	eq(ui().realId:IsShown(), true, "the notice shows")
	W.bn.invites[1].friendLevel = 9
	W.secrets = { [9] = true }   -- a kind the game will not let us read
	W.bn.info.realID = true
	fire("BN_FRIEND_INVITE_ADDED")
	eq(ui().realId:IsShown(), true, "an unreadable kind counts as Real ID")
	W.secrets = {}
end)

test("friends: Add Friend as the game's: a friendly target at once, else our question, sent as the game sends", function()
	start()
	open()
	W.legacy = true
	W.target = { name = "Kim", human = true, friendly = true }
	click(ui().action)
	eq(calls(), "friend Kim", "the target added at once")
	W.calls, W.target = {}, nil
	click(ui().action)
	eq(asking().input, 255, "our question for a name or BattleTag")
	local q = _G.HaploBoxQuestion
	typeIn(q.input, "Lee#1")
	HB.Test.Answer(true)
	eq(calls(), "bninvite Lee#1", "a BattleTag: a Battle.net request")
	W.calls = {}
	click(ui().action)
	typeIn(q.input, "Lee")
	HB.Test.Answer(true)
	eq(calls(), "friend Lee", "a name, with the old list: added")
	W.calls, W.legacy, W.titleFriends = {}, false, true
	click(ui().action)
	typeIn(q.input, "Mo")
	HB.Test.Answer(true)
	eq(calls(), "title Mo", "with title friends: the game's title request")
	W.calls, W.titleFriends = {}, false
	click(ui().action)
	typeIn(q.input, "Mo")
	HB.Test.Answer(true)
	eq(calls(), "error System disabled", "neither: the game's message")
	W.calls = {}
	W.bn.connected = false
	click(ui().action)
	eq(calls(), "error BN unavailable", "no Battle.net and no old list: the game's message, no question")
end)

test("friends: Add Friend checks the restriction when it sends; the question goes when friends turn off", function()
	start()
	open()
	click(ui().action)
	eq(asking() ~= nil, true, "the question")
	W.bn.disabled = true
	fire("BN_FRIEND_INFO_CHANGED")
	eq(asking(), nil, "friends turned off: the question goes")
	eq(ui().action:IsEnabled(), false, "and the button greys")
	ui().action.hooks.OnEnter[1](ui().action)
	eq(tipText(), "Adding friends is disabled", "with the game's reason")
	W.bn.disabled = false
	fire("BN_FRIEND_INFO_CHANGED")
	click(ui().action)
	local q = _G.HaploBoxQuestion
	typeIn(q.input, "Lee#1")
	W.bn.disabled = true   -- no event before the answer
	HB.Test.Answer(true)
	eq(calls(), "", "turned off before the answer: nothing sent")
end)

test("friends: the ignore and block lists; remove the entry shown; usable with friends turned off", function()
	start()
	open()
	page("blocked")
	local b = ui().blocked
	eq(names(b), "Ignored | Gus | Hal | Blocked | Ida", "the game's headers, each with its names")
	W.bn.disabled = true
	fire("IGNORELIST_UPDATE")
	local hal = rowIn(b, "Hal")
	W.bn.ignores = { "Zoe", "Gus", "Hal" }   -- changed, no event
	click(hal.remove)
	eq(calls(), "unignore 3 Hal", "Hal, found again by name, with friends turned off")
	W.calls = {}
	local ida = rowIn(b, "Ida")
	W.bn.blocks = { { 300, "Jo" }, { 201, "Ida" } }
	click(ida.remove)
	eq(calls(), "block 201 false", "Ida, by her block ID")
	W.calls = {}
	W.bn.blocks = { { 300, "Jo" } }
	click(ida.remove)
	eq(calls(), "", "gone (others still blocked): nothing")
	W.target = { name = "Kim", human = true, friendly = true }
	click(ui().action)
	eq(calls(), "ignore Kim-Realm", "a friendly target ignored at once")
	W.calls, W.target = {}, nil
	click(ui().action)
	eq(asking().input, 77, "else our question, the game's length")
	typeIn(_G.HaploBoxQuestion.input, "Zed")
	HB.Test.Answer(true)
	eq(calls(), "ignore Zed", "ignored")
	W.bn.ignores, W.bn.blocks = {}, {}
	fire("IGNORELIST_UPDATE")
	eq(names(b), "", "nothing ignored or blocked: no headers")
end)

local function groupRow(guid)
	for _, row in ipairs(ui().groups.rows) do
		if row:IsShown() and row.node and row.node.guid == guid then return row end
	end
end
local function role(r) return ui().roles[r] end
local function joinReady()
	start()
	open()
	page("quickjoin")
	local row = groupRow("Party-1")
	row.scripts.OnClick(row, "LeftButton")
	click(role("TANK"))
	click(role("HEALER"))
	W.calls = {}
end

test("friends: Quick Join lists the groups as the game's, with their count", function()
	start()
	W.sq.info["Party-1"].queues = { W.q("lfg", "Deadmines"), W.q("lfg", "Stockade"), W.q("pvp", "Arathi"), W.q("lfg", "Maraudon") }
	open()
	eq(ui().pages.quickjoin:GetText(), "Quick Join (2)", "the page with how many groups")
	page("quickjoin")
	eq(ui().groups:IsShown(), true, "the groups")
	local one, two = groupRow("Party-1"), groupRow("Party-2")
	eq(one.members:GetText(), "|cffcNP11,|r\n|cffcNP12|r", "the members in their relationship colours")
	eq(one.queues:GetText(), "Deadmines,\nStockade,\n|cffcccccc+2|r", "three lines, the rest counted")
	eq(one.icon.desaturated, false, "joinable: the icon in colour")
	eq(two.members:GetText(), "|cgreyNP21|r", "not joinable: grey")
	eq(two.queues:GetText(), "|cgreyArathi|r", "its queues too")
	eq(two.icon.desaturated, true, "and its icon")
	W.sq.info["Party-2"].queues = { W.q("lfglist", "Keys") }
	W.sq.info["Party-2"].canJoin = true
	fire("SOCIAL_QUEUE_UPDATE")
	eq(groupRow("Party-2").queues:GetText(), "'Keys'", "a premade group's name in quotes")
	eq(groupRow("Party-2").icon.atlas, "socialqueuing-icon-group", "with the group icon")
	one = groupRow("Party-1")
	one.scripts.OnEnter(one)
	eq(tipText(), "head Party-1 4 true", "the game's tooltip, read now")
end)

test("friends: Quick Join's count follows the queue without repainting the friends list", function()
	start()
	open()
	local searches = W.bn.searches
	W.sq.groups = { "Party-1" }
	fire("SOCIAL_QUEUE_UPDATE")
	eq(ui().pages.quickjoin:GetText(), "Quick Join (1)", "the count")
	eq(W.bn.searches, searches, "the friends list not read again")
end)

test("friends: without the social queue Quick Join is not offered", function()
	start()
	open()
	page("quickjoin")
	W.sq.on = false
	fire("SOCIAL_UI_SOCIAL_QUEUE_SYSTEM_STATUS_UPDATED")
	eq(ui().list:IsShown(), true, "back to the friends list")
	eq(ui().pages.quickjoin:IsEnabled(), false, "Quick Join off")
	page("quickjoin")
	eq(ui().list:IsShown(), true, "a click does not open it")
	W.sq.on = true
	fire("SOCIAL_UI_SOCIAL_QUEUE_SYSTEM_STATUS_UPDATED")
	eq(ui().pages.quickjoin:IsEnabled(), true, "back on")
end)

test("friends: Join asks with the roles picked, once a joinable group is picked", function()
	start()
	open()
	page("quickjoin")
	eq(ui().action:GetText(), "Join", "the game's Join")
	eq(ui().action:IsEnabled(), false, "nothing picked: off")
	local two = groupRow("Party-2")
	W.sounds = {}
	two.scripts.OnClick(two, "LeftButton")
	eq(two.sel:IsShown(), false, "a group that cannot be joined is not picked")
	eq(#W.sounds, 0, "nor clicks")
	local one = groupRow("Party-1")
	one.scripts.OnClick(one, "LeftButton")
	eq(groupRow("Party-1").sel:IsShown(), true, "picked")
	eq(ui().action:IsEnabled(), false, "no role: off")
	click(role("TANK"))
	eq(role("TANK").check:IsShown(), true, "the tank role ticked")
	eq(ui().action:IsEnabled(), true, "on")
	click(ui().action)
	eq(calls(), "join Party-1 true false false", "asked to join as tank")
	W.calls = {}
	W.sq.join = false
	click(ui().action)
	eq(calls(), "join Party-1 true false false|error Join failed", "the game's message when it fails")
end)

test("friends: the role buttons as the game's: your class, and what the group needs", function()
	start()
	W.sq.roles = { true, false, true }
	W.sq.info["Party-1"].need = { false, true, true }
	open()
	page("quickjoin")
	eq(role("HEALER"):IsEnabled(), false, "a role your class cannot take")
	eq(role("HEALER").icon.atlas, "HEALER-off", "shown off")
	eq(role("TANK"):IsEnabled(), true, "nothing picked: the rest on")
	local one = groupRow("Party-1")
	one.scripts.OnClick(one, "LeftButton")
	eq(role("TANK"):IsEnabled(), false, "a role the group does not need")
	role("TANK").scripts.OnEnter(role("TANK"))
	eq(tipText() .. " / " .. GameTooltip.lines[#GameTooltip.lines], "Tank / Not needed", "the role's text with the game's reason")
	eq(ui().warning:IsShown(), false, "no queue to lose: no warning")
	W.sq.removeQueues = true
	fire("SOCIAL_QUEUE_UPDATE")
	eq(ui().warning:IsShown(), true, "joining would leave your queues: the game's warning")
end)

test("friends: Join reads the group again when clicked, with no event between", function()
	joinReady()
	W.inGroup = true
	click(ui().action)
	eq(calls(), "", "joined a group meanwhile: nothing")
	W.inGroup = false
	W.sq.groups = { "Party-2" }
	click(ui().action)
	eq(calls(), "", "the group gone: nothing")
	W.sq.groups = { "Party-1", "Party-2" }
	W.sq.info["Party-1"].canJoin = false
	click(ui().action)
	eq(calls(), "", "can no longer be joined: nothing")
	W.sq.info["Party-1"].canJoin = true
	W.sq.info["Party-1"].need = { false, true, true }
	click(ui().action)
	eq(calls(), "join Party-1 false true false", "a role no longer needed is left out")
	W.calls = {}
	W.sq.info["Party-1"].need = { false, false, true }
	click(ui().action)
	eq(calls(), "", "none of the picked roles needed: nothing")
	W.sq.info["Party-1"].need = { true, true, true }
	W.sq.roles = { false, true, true }
	click(ui().action)
	eq(calls(), "join Party-1 false true false", "a role your class can no longer take is left out")
	W.calls = {}
	W.sq.roles = { true, true, true }
	W.sq.info["Party-1"].queues = { W.q("lfg", "Deadmines"), W.q("lfglist", "Keys") }
	click(ui().action)
	eq(calls(), "", "a premade listing among its queues now: nothing")
	local odd = W.q("lfg", "Deadmines")
	W.secrets = { lfg = true }
	W.sq.info["Party-1"].queues = { odd }
	click(ui().action)
	eq(calls(), "", "a queue whose kind cannot be read: nothing")
	W.secrets = {}
	W.sq.info["Party-1"].queues = { W.q("lfg", "Deadmines") }
	local getQueues = C_SocialQueue.GetGroupQueues
	C_SocialQueue.GetGroupQueues = function() return nil end
	click(ui().action)
	eq(calls(), "", "its queues refused: nothing")
	C_SocialQueue.GetGroupQueues = function() error("restricted") end
	click(ui().action)
	eq(calls(), "", "the queue list errors: nothing")
	C_SocialQueue.GetGroupQueues = function() return {} end
	click(ui().action)
	eq(calls(), "", "fewer queues than the group has: nothing")
	C_SocialQueue.GetGroupQueues = getQueues
	W.sq.on = false
	click(ui().action)
	eq(calls(), "", "the social queue off: nothing")
end)

test("friends: a premade group signs up in the game's window; in a group Join is off", function()
	start()
	W.sq.info["Party-1"].queues = { W.q("lfg", "Deadmines"), W.q("lfglist", "Keys") }
	open()
	page("quickjoin")
	local one = groupRow("Party-1")
	one.scripts.OnClick(one, "LeftButton")
	click(role("TANK"))
	eq(ui().action:GetText(), "Join", "the label from the first queue, as the game's")
	eq(ui().action:IsEnabled(), false, "a premade listing among its queues: not from here")
	ui().action.hooks.OnEnter[1](ui().action)
	eq(tipText(), "Sign up to this group in the game's Quick Join.", "it says where")
	W.sq.info["Party-1"].queues = { W.q("lfglist", "Keys") }
	fire("LFG_LIST_SEARCH_RESULT_UPDATED")
	eq(ui().action:GetText(), "Sign Up", "a premade first: the game's Sign Up")
	local odd = W.q("lfg", "Deadmines")
	W.secrets = { lfg = true }
	W.sq.info["Party-1"].queues = { odd }
	fire("SOCIAL_QUEUE_UPDATE")
	eq(ui().action:IsEnabled(), false, "a queue whose kind cannot be read: off")
	ui().action.hooks.OnEnter[1](ui().action)
	eq(tipText(), "This group's queues cannot be read right now.", "and says so")
	W.secrets = {}
	local getQueues = C_SocialQueue.GetGroupQueues
	C_SocialQueue.GetGroupQueues = function() return nil end
	fire("SOCIAL_QUEUE_UPDATE")
	eq(ui().action:IsEnabled(), false, "its queue list refused: off")
	C_SocialQueue.GetGroupQueues = getQueues
	W.sq.info["Party-1"].queues = { W.q("lfg", "Deadmines") }
	W.inGroup = true
	fire("GROUP_JOINED")
	eq(ui().action:IsEnabled(), false, "in a group: off")
	ui().action.hooks.OnEnter[1](ui().action)
	eq(tipText(), "In a party", "with the game's reason")
end)

test("friends: Quick Join's pick goes with its group and when the window closes; Whisper", function()
	joinReady()
	W.sq.groups = { "Party-2" }
	fire("SOCIAL_QUEUE_UPDATE")
	eq(ui().action:IsEnabled(), false, "the picked group left the list: nothing picked")
	W.sq.groups = { "Party-1", "Party-2" }
	fire("SOCIAL_QUEUE_UPDATE")
	eq(groupRow("Party-1").sel:IsShown(), false, "and it stays unpicked")
	local one = groupRow("Party-1")
	one.scripts.OnClick(one, "LeftButton")
	eq(ui().action:IsEnabled(), true, "picked again (the roles kept)")
	press("O")
	press("O")
	eq(ui().action:IsEnabled(), false, "opened again: nothing picked, as the game's")
	one = groupRow("Party-1")
	one.scripts.OnClick(one, "RightButton")
	eq(HaploBoxMenu.items[1].title, "NP11", "the first member's name")
	HaploBoxMenu.items[2].pick()
	eq(calls(), "whisper link:P11", "Whisper through the member's link")
end)
