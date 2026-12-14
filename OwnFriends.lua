-- Own windows: the friends window, HaploBox's window in place of the game's SocialUIFrame (the
-- friends window this client shows; Blizzard_SocialUI with Blizzard_FriendsFrame's list). A "keys"
-- window: the game's frame is never opened or closed from here, so its own openers (the Quick Join
-- button, slash commands, toasts) keep opening it. The Battle.net friends list follows
-- FriendsListSocialViewMixin: the game's search, the Favorites and Friends headers with their
-- counts, each card's text from the game's own builders (FriendsListUtil), its tooltip
-- (FriendsListSocialCardMixin:BuildTooltip), its right-click menu (UnitPopup) and party button;
-- the status bar sets Battle.net presence as SocialUIUtil does. Every action looks the friend up
-- again by its Battle.net account ID, so a list that changed under it never hits another friend.
local HB = HaploBox

local W, H = 400, 560
local ROW = 38
local LEFT = 12

local win, list, presence, battleTag, message
local paint
-- collapsed headers, kept for the session as the game's view keeps them
local collapsed = {}

local function shown() return win ~= nil and win:IsShown() end

-- a game helper's first result when it runs without an error and that result is readable and
-- of this kind ("string", "number", "boolean", "table"); else nil
local function try(kind, fn, ...)
	local ok, v = HB.PCall(fn, ...)
	if ok then return HB.Readable(v, kind) end
end

-- a friend's record from the game, when readable: the account record with its game account
-- blizzard: own-friends
local function readFriend(index)
	local info = try("table", C_BattleNet.GetFriendAccountInfo, index)
	local id = info and HB.ReadField(info, "bnetAccountID", "number")
	local game = info and HB.ReadField(info, "gameAccountInfo", "table")
	if id and game then return info, id, game end
end

-- the friend with this Battle.net account ID now: its index and record, or nil when it is gone
-- or its record cannot be read (the list may have changed since it was shown)
-- blizzard: own-friends
local function resolve(id)
	local index = try("number", BNGetFriendIndex, id)
	if not index then return nil end
	local info, again, game = readFriend(index)
	if again == id then return index, info, game end
end

-- The list as FriendsListSocialViewMixin:GenerateDataProvider and InsertFriendsIntoDataProvider:
-- the game's search with nothing filtered, then the Favorites and Friends headers (each only
-- with friends) with online/total, the friends in the game's index order. nil when the game
-- refuses the search (it is restricted at times).
-- blizzard: own-friends
local SEARCH = { searchText = "", isOnline = false, isOffline = false, isDND = false, isAFK = false, isInQueue = false,
	isAvailableForQueue = false, tags = {} }
local function friendNodes()
	local ok, found = HB.PCall(C_BattleNet.SearchFriends, SEARCH)
	found = ok and HB.Readable(found, "table")
	if not found then return nil end
	local wanted = {}
	for _, i in ipairs(found) do
		i = HB.Readable(i, "number")
		if i then wanted[i] = true end
	end
	local favorites = { key = "favorites", collapsible = true, children = {}, header = SOCIAL_UI_FAVORITE_FRIENDS_LIST_HEADER, online = 0 }
	local friends = { key = "friends", collapsible = true, children = {}, header = SOCIAL_UI_FRIENDS_LIST_HEADER, online = 0 }
	for index = 1, try("number", BNGetNumFriends) or 0 do
		local info, id, game = nil, nil, nil
		if wanted[index] then info, id, game = readFriend(index) end
		if info then
			local group = HB.ReadField(info, "isFavorite", "boolean") and favorites or friends
			group.children[#group.children + 1] = { key = "f" .. id, id = id, index = index, info = info, game = game }
			if HB.ReadField(game, "isOnline", "boolean") then group.online = group.online + 1 end
		end
	end
	local nodes = {}
	for _, group in ipairs({ favorites, friends }) do
		if #group.children > 0 then
			group.text = group.header:format(group.online, #group.children)
			nodes[#nodes + 1] = group
		end
	end
	return nodes
end

-- a card's tooltip: the game's own (FriendsListSocialCardMixin:BuildTooltip) on our row
-- blizzard: own-friends
local function cardTip(row)
	if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
	local index, info = nil, nil
	if row.node and row.node.id then index, info = resolve(row.node.id) end
	if not index then return end   -- a title, or a friend the list no longer holds where shown
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local card = setmetatable({ elementData = { accountInfo = info, friendIndex = index } },
		{ __index = FriendsListSocialCardMixin })
	if HB.PCall(FriendsListSocialCardMixin.BuildTooltip, card, GameTooltip) then GameTooltip:Show() else GameTooltip:Hide() end
end

-- the right-click menu as FriendsListSocialCardMixin:OpenMenu, from the friend as it is now
-- blizzard: own-friends
local function openMenu(row)
	local index, info, game = resolve(row.node.id)
	if not index then return paint() end
	local context = { battleTag = HB.ReadField(info, "battleTag", "string"), bnetIDAccount = row.node.id, friendsList = true,
		name = HB.ReadField(info, "accountName", "string"), titleColor = try("table", FriendsListUtil.GetFriendNameColorForFriendType, info),
		hasMainTitleDivider = true, ownerFrame = row }
	HB.PCall(UnitPopup_OpenMenu, HB.ReadField(game, "isOnline", "boolean") and "BN_FRIEND" or "BN_FRIEND_OFFLINE", context)
end

-- a game account of this friend that may be invited now: found again among the friend's
-- accounts, read again by its ID and still free of any invite restriction
-- blizzard: own-friends
local function invitable(index, gameAccountID)
	local found = false
	for k = 1, try("number", C_BattleNet.GetFriendNumGameAccounts, index) or 0 do
		local g = try("table", C_BattleNet.GetFriendGameAccountInfo, index, k)
		if g and HB.ReadField(g, "gameAccountID", "number") == gameAccountID then found = true end
	end
	if not found then return nil end
	local g = try("table", C_BattleNet.GetGameAccountInfoByID, gameAccountID)
	local guid = g and HB.ReadField(g, "playerGuid", "string")
	if not (guid and try("boolean", FriendsListUtil.IsPlayingWoW, g)
		and try("number", FriendsListUtil.GetGameAccountPartyInviteRestriction, g) == BattleNetFriendPartyInviteRestrictionType.None) then
		return nil
	end
	return guid
end

-- invite (or ask to join) one game account of the friend, checked again at the click
-- blizzard: own-friends
local function inviteAccount(id, gameAccountID)
	local index = resolve(id)
	local guid = index and invitable(index, gameAccountID)
	if guid then FriendsListUtil.InviteOrRequestToJoin(guid, gameAccountID) end
end

-- the party button as FriendsListSocialCardPartyButtonMixin:TryInviteFriend: the one target
-- there is, else a menu of the friend's game accounts (each checked again when chosen)
-- blizzard: own-friends
local function partyClick(button)
	local row = button:GetParent()
	local id = row.node and row.node.id
	local index = id and resolve(id)
	if not index then return paint() end
	local target = try("table", FriendsListUtil.GetBattleNetFriendGameAccountInfoIfExactlyOneDirectInviteTargetExists, index)
	local gameAccountID = target and HB.ReadField(target, "gameAccountID", "number")
	if gameAccountID then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		inviteAccount(id, gameAccountID)
		return
	end
	if not try("boolean", FriendsListUtil.HasMultipleGameAccounts, index) then return end
	local items = { { title = TRAVEL_PASS_INVITE } }
	for k = 1, try("number", C_BattleNet.GetFriendNumGameAccounts, index) or 0 do
		local g = try("table", C_BattleNet.GetFriendGameAccountInfo, index, k)
		local gid = g and HB.ReadField(g, "gameAccountID", "number")
		if gid then
			local name = HB.ReadField(g, "characterName", "string") or UNKNOWN
			items[#items + 1] = { text = name, disabled = invitable(index, gid) == nil,
				value = gid, pick = function() inviteAccount(id, gid) end }
		end
	end
	HB.UI.ShowMenu(button, items, { point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT" })
end

-- a card as FriendsListSocialCardMixin: the presence icon, the friend's name (and favorite
-- star), the character and where; the game icon; the party button enabled while online with
-- no invite restriction (FriendsListSocialCardPartyButtonMixin:RefreshEnabledState)
-- blizzard: own-friends
local function fillCard(row, node)
	local info, game = node.info, node.game
	local online = HB.ReadField(game, "isOnline", "boolean") == true
	local kind = try("number", SocialUIUtil.GetPresenceTypeForBattleNetAccountInfo, info)
	row.presence:SetAtlas(kind and try("string", SocialUIUtil.GetIconForPresenceType, kind))
	local name = try("string", FriendsListUtil.BuildFriendNameDisplayText, info) or ""
	if HB.ReadField(info, "isFavorite", "boolean") then
		name = name .. " " .. CreateAtlasMarkup(online and "friends-icon-favorites" or "friends-icon-favorites-dis", 12, 12)
	end
	row.name:SetText(name)
	local parts = {}
	for _, build in ipairs({ FriendsListUtil.BuildCharacterNameDisplayText, FriendsListUtil.BuildCharacterLevelDisplayText,
		FriendsListUtil.BuildCharacterClassDisplayText }) do
		local s = try("string", build, info)
		if s and s ~= "" then parts[#parts + 1] = s end
	end
	local where = try("string", FriendsListUtil.BuildLocationDisplayText, info)
	if where and where ~= "" then parts[#parts + 1] = where end
	row.detail:SetText(table.concat(parts, " "))
	local program = HB.ReadField(game, "clientProgram", "string")
	row.game:SetShown(online and program ~= nil and program ~= "")
	if row.game:IsShown() then
		HB.PCall(C_Texture.SetTitleIconTexture, row.game, program, Enum.TitleIconVersion.Small, HB.ReadField(game, "subIcon", "number"))
		row.game:SetAlpha(try("boolean", FriendsListUtil.IsPlayingDifferentWoWProject, game) and 0.6 or 1)
	end
	local restriction = try("number", FriendsListUtil.GetBattleNetFriendPartyInviteRestriction, node.index)
	row.party:SetEnabled(online and restriction == BattleNetFriendPartyInviteRestrictionType.None)
	row.party.icon:SetAtlas(row.party:IsEnabled() and "friends-icon-friendsAvailable" or "friends-icon-friendsAvailable-dis")
	row.party.restriction = online and restriction or nil
end

local function fillHeader(row, node)
	row.name:SetText(node.text)
	row.presence:SetAtlas(collapsed[node.key] and "friendslist-categorybutton-arrow-right" or "friendslist-categorybutton-arrow-down")
	row.detail:SetText("")
	row.game:Hide()
	row.party:Hide()
end

local function fill(row, node)
	row.node = node
	if node.children then fillHeader(row, node) else row.party:Show() fillCard(row, node) end
	if row.hover then cardTip(row) end   -- the row under the mouse now holds another entry
end

-- the mouse left a row or widget, or it went (the list changed, the window closed): its
-- tooltip goes with it
local function leave(f)
	f.hover = false
	if GameTooltip:IsOwned(f) then GameTooltip:Hide() end
end

-- the party button's tooltip: why it cannot invite (FriendsListUtil's restriction text)
-- blizzard: own-friends
local function partyTip(button)
	button.hover = true
	local row = button:GetParent()
	local online = row.node and row.node.game and HB.ReadField(row.node.game, "isOnline", "boolean")
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	if not online then
		GameTooltip_AddErrorLine(GameTooltip, SOCIAL_UI_FRIENDS_LIST_PARTY_BUTTON_OFFLINE_TOOLTIP, true)
	elseif button.restriction ~= BattleNetFriendPartyInviteRestrictionType.None then
		GameTooltip_AddErrorLine(GameTooltip, try("string", FriendsListUtil.GetBattleNetFriendPartyInviteRestrictionText, button.restriction) or "", true)
	else
		GameTooltip_SetTitle(GameTooltip, TRAVEL_PASS_INVITE)
	end
	GameTooltip:Show()
end

local function makeRow(row)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.presence = row:CreateTexture(nil, "ARTWORK")
	row.presence:SetSize(14, 14)
	row.presence:SetPoint("TOPLEFT", 4, -4)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("TOPLEFT", 22, -4)
	row.name:SetPoint("RIGHT", -60, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = HB.Style.Text(row, 11, "textDim")
	row.detail:SetPoint("TOPLEFT", 22, -20)
	row.detail:SetPoint("RIGHT", -60, 0)
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)
	row.game = row:CreateTexture(nil, "ARTWORK")
	row.game:SetSize(24, 24)
	row.game:SetPoint("RIGHT", -32, 0)
	row.party = CreateFrame("Button", nil, row)
	row.party:SetSize(24, 24)
	row.party:SetPoint("RIGHT", -4, 0)
	row.party.icon = row.party:CreateTexture(nil, "ARTWORK")
	row.party.icon:SetAllPoints()
	row.party:SetMotionScriptsWhileDisabled(true)
	row.party:SetScript("OnClick", partyClick)
	row.party:SetScript("OnEnter", partyTip)
	row.party:SetScript("OnLeave", leave)
	row.party:SetScript("OnHide", leave)
	row:SetScript("OnClick", function(self, button)
		local node = self.node
		if not node then return end
		if node.children then
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			list:Toggle(node.key)
		elseif button == "RightButton" then
			openMenu(self)
		end
	end)
	row:SetScript("OnEnter", function(self) self.hover = true cardTip(self) end)
	row:SetScript("OnLeave", leave)
	row:SetScript("OnHide", leave)
end

-- your own Battle.net presence and BattleTag (the status bar of SocialUITemplates)
-- blizzard: own-friends
local function paintBar()
	local self = try("number", SocialUIUtil.GetPresenceTypeSelf)
	presence.type = self
	presence.icon:SetAtlas(self and try("string", SocialUIUtil.GetIconForPresenceType, self))
	if HB.Call(BNConnected) then
		local tag = try("string", BNet_GetBattleTagSelf)
		local parts = tag and try("table", BNet_GetBattleTagComponents, tag)
		local function part(key) return HB.ReadField(parts, key, "string") or "" end
		battleTag:SetText(parts and (BATTLE_TAG_FONT_COLOR:WrapTextInColorCode(part("prefix"))
			.. BATTLE_TAG_SUFFIX_FONT_COLOR:WrapTextInColorCode(part("tagSplitSymbol") .. part("suffix"))) or "")
	else
		battleTag:SetText(NORMAL_FONT_COLOR:WrapTextInColorCode(SOCIAL_UI_BATTLE_NET_UNAVAILABLE_NOTICE))
	end
end

-- the presence menu as SocialUIOnlineStatusDropdownMixin: the game's four, each set as
-- SocialUIUtil.SetBattleNetPresenceFromSocialUIPresence does, from the click
-- blizzard: own-friends
local PRESENCES = { "Online", "Away", "Busy", "AppearOffline" }
local function presenceMenu(button)
	local items = {}
	for _, name in ipairs(PRESENCES) do
		local kind = Enum.SocialUIPresenceType[name]
		items[#items + 1] = { text = CreateAtlasMarkup(SocialUIUtil.GetIconForPresenceType(kind), 14, 14) .. " "
			.. SocialUIUtil.GetLabelForPresenceType(kind),
			value = kind, current = presence.type == kind,
			pick = function()
				if presence.type == kind then return end
				presence.type = kind
				SocialUIUtil.SetBattleNetPresenceFromSocialUIPresence(kind)
			end }
	end
	HB.UI.ShowMenu(button, items)
end

-- the list, or why there is none: friends turned off (SocialUIContactsFrameInitializeAADC),
-- Battle.net not reachable, the game refusing the search for now
-- blizzard: own-friends
function paint()
	if not shown() then return end
	paintBar()
	local why
	if HB.Call(C_SocialRestrictions.IsFriendsDisabled) then why = SOCIAL_TAB_UNAVAILABLE:format(SOCIAL_UI_FRIENDS_TAB_NAME)
	elseif not HB.Call(BNConnected) then why = SOCIAL_UI_BATTLE_NET_UNAVAILABLE_NOTICE end
	local nodes = not why and friendNodes()
	if not why and not nodes then why = "The friends list cannot be read right now." end
	message:SetText(why or "")
	message:SetShown(why ~= nil)
	list:SetShown(why == nil)
	list:SetNodes(nodes or {})
end

local function build(w)
	win = w
	presence = CreateFrame("Button", nil, w)
	presence:SetSize(22, 22)
	presence:SetPoint("TOPLEFT", LEFT, -34)
	presence.icon = presence:CreateTexture(nil, "ARTWORK")
	presence.icon:SetAllPoints()
	presence:SetScript("OnClick", presenceMenu)
	-- blizzard: own-friends
	presence:SetScript("OnEnter", function(self)
		self.hover = true
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_AddNormalLine(GameTooltip, SOCIAL_UI_PRESENCE_TYPE_DROPDOWN_TOOLTIP_FORMAT:format(
			HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(self.type and try("string", SocialUIUtil.GetLabelForPresenceType, self.type) or "")))
		GameTooltip:Show()
	end)
	presence:SetScript("OnLeave", leave)
	presence:SetScript("OnHide", leave)
	battleTag = HB.Style.Text(w, 13)
	battleTag:SetPoint("LEFT", presence, "RIGHT", 8, 0)
	list = HB.UI.TreeList(w, { rowHeight = ROW, make = makeRow, fill = fill, collapsed = collapsed })
	list:SetPoint("TOPLEFT", LEFT, -64)
	list:SetSize(W - LEFT - 14, H - 64 - 14)
	message = HB.Style.Text(w, 13, "gold")
	message:SetPoint("TOP", 0, -100)
	message:SetWidth(W - 40)
	message:Hide()
end

-- blizzard: own-friends
local function start(part)
	part:RegisterSlash("friends", function() HB.OwnWindows.Toggle("friends") end, "- the friends window (own windows): show or hide")
	for _, e in ipairs({ "BN_FRIEND_LIST_SIZE_CHANGED", "BN_FRIEND_INFO_CHANGED", "BN_CONNECTED", "BN_DISCONNECTED",
		"BN_INFO_CHANGED", "PLAYER_FLAGS_CHANGED", "BATTLE_NET_FRIEND_TAG_ENABLED_STATUS_UPDATED" }) do
		part:RegisterEvent(e, paint)
	end
end

-- blizzard: own-friends
HB.OwnWindows.Register({
	id = "friends", kind = "keys", settings = { "owFriends" }, frame = "SocialUIFrame",
	title = SOCIAL_UI_FRIENDS_TAB_NAME, name = "Friends", posKey = "owFriendsPos", size = { W, H },
	loaded = function() return SocialUIFrame ~= nil end,
	load = function() return SocialUIFrame ~= nil end,
	bindings = { TOGGLESOCIAL = "last", TOGGLEFRIENDSTAB = "friends" },
	-- the game's own friends list: on while its system is supported and enabled (SocialUI.lua's Friends tab)
	tabOn = function()
		return HB.Call(C_BattleNet.IsBattleNetFriendsListSupported) == true and HB.Call(C_BattleNet.IsBattleNetFriendsListEnabled) == true
	end,
	tabOf = function() return "friends" end,
	select = function() end,
	start = start, build = build, refresh = paint,
})

function HB.Test.Friends()
	return { list = list, presence = presence, battleTag = battleTag, message = message }
end
