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
