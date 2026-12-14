-- Own windows: the friends window, HaploBox's window in place of the game's SocialUIFrame (the
-- friends window this client shows; Blizzard_SocialUI with Blizzard_FriendsFrame's list). A "keys"
-- window: the game's frame is never opened or closed from here, so its own openers (the Quick Join
-- button, slash commands, toasts) keep opening it. The Battle.net friends list follows
-- FriendsListSocialViewMixin: the game's search, the Favorites and Friends headers with their
-- counts, each card's text from the game's own builders (FriendsListUtil), its tooltip
-- (FriendsListSocialCardMixin:BuildTooltip), its right-click menu (UnitPopup) and party button;
-- the status bar sets Battle.net presence as SocialUIUtil does. Every action looks the friend up
-- again by its Battle.net account ID, so a list that changed under it never hits another friend.
-- Beside it, as the game's other tab and side window: the friend requests
-- (FriendRequestsListSocialViewMixin) and the ignore and Battle.net block lists
-- (SocialUIIgnoreListMixin), and adding a friend as AddFriendFrame_Show does, through
-- HaploBox's own questions rather than the game's popups. Requests are found again by invite
-- ID, and every request action and friend request checks the friends restrictions at the
-- moment it would send.
local HB = HaploBox

local W, H = 400, 560
local ROW = 38
local LEFT = 12

local win, list, requests, blocked, presence, battleTag, message, action, realId
local paint
local page = "friends"   -- the page shown, kept across openings
local pages, pageButtons = {}, {}
local blocking   -- the invite ID the block question asks about, while it is open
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

-- friends turned off (C_SocialRestrictions); unreadable counts as off
-- blizzard: own-friends
local function friendsDisabled() return HB.Call(C_SocialRestrictions.IsFriendsDisabled) ~= false end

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

-- the window's own gate: the game's Battle.net friends list is supported and on (SocialUI.lua's
-- Friends and Friend Requests tabs)
-- blizzard: own-friends
local function friendsListOn()
	return HB.Call(C_BattleNet.IsBattleNetFriendsListSupported) == true and HB.Call(C_BattleNet.IsBattleNetFriendsListEnabled) == true
end

-- Friend requests (FriendRequestsListTemplates.lua). An invite's record when readable with its ID.
-- blizzard: own-friends
local function readInvite(index)
	local info = try("table", C_BattleNet.GetFriendInviteInfo, index)
	local id = HB.ReadField(info, "inviteID", "number")
	if id then return info, id end
end

-- the invite with this ID now: its index and record, or nil when it is gone
local function findInvite(id)
	for index = 1, try("number", BNGetNumFriendInvites) or 0 do
		local info, again = readInvite(index)
		if again == id then return index, info end
	end
end

-- the Real ID notice is due (FriendRequestsListSocialViewMixin:ShouldShowRealIDWarning): not seen
-- yet, Real ID on and a Real ID invite waiting; an unreadable answer counts as due
-- blizzard: own-friends
local function realIdDue()
	if HB.Call(C_CVar.GetCVarBool, "pendingInviteInfoShown") == true then return false end
	local ok, _, _, _, _, _, _, isRealID = HB.PCall(BNGetInfo)
	if ok and HB.Readable(isRealID, "boolean") == false then return false end
	for index = 1, try("number", BNGetNumFriendInvites) or 0 do
		local info = readInvite(index)
		local level = info and HB.ReadField(info, "friendLevel", "number")
		if level == nil or level == Enum.BattleNetFriendLevel.RealID then return true end
	end
	return false
end

-- a request may be answered now: the list on and reachable, friends not turned off, no notice due
local function requestsOpen()
	return friendsListOn() and HB.Call(BNConnected) == true and not friendsDisabled() and not realIdDue()
end

-- the block question goes when its request can no longer be answered here; the add-friend
-- question when friends are turned off
local function settleQuestions()
	if blocking and not (shown() and page == "requests" and requestsOpen() and findInvite(blocking)) then
		blocking = nil
		HB.UI.HideAsk("friendsBlockInvite")
	end
	if friendsDisabled() then HB.UI.HideAsk("friendsAdd") end
end

-- a card's texts as the game's local builders: the request's age, the name in its colour, its kind
-- blizzard: own-friends
local function requestTexts(info)
	local stamp = HB.ReadField(info, "creationTimestamp", "number")
	local age = stamp and stamp > 0 and HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(
		SOCIAL_UI_FRIEND_REQUESTS_CARD_TIMESTAMP_FORMAT:format(try("string", FriendsListUtil.GetRelativeTimeText, stamp) or "")) or ""
	local level = HB.ReadField(info, "friendLevel", "number")
	local color = level == Enum.BattleNetFriendLevel.Title and NORMAL_FONT_COLOR or BATTLENET_FONT_COLOR
	local name = color:WrapTextInColorCode(HB.ReadField(info, "accountName", "string") or "")
	local kinds = { [Enum.BattleNetFriendLevel.RealID] = SOCIAL_UI_FRIEND_REQUESTS_CARD_REAL_ID_LABEL,
		[Enum.BattleNetFriendLevel.BattleTag] = SOCIAL_UI_FRIEND_REQUESTS_CARD_BATTLE_NET_LABEL,
		[Enum.BattleNetFriendLevel.Title] = SOCIAL_UI_FRIEND_REQUESTS_CARD_TITLE_LABEL }
	return age, name, FRIENDS_GRAY_COLOR:WrapTextInColorCode(level and kinds[level] or "")
end

-- the requests under the game's header, in its order
-- blizzard: own-friends
local function requestNodes()
	local cards = {}
	for index = 1, try("number", BNGetNumFriendInvites) or 0 do
		local info, id = readInvite(index)
		if info then cards[#cards + 1] = { key = "i" .. id, id = id, info = info } end
	end
	return { { key = "received", text = SOCIAL_UI_FRIEND_REQUESTS_RECEIVED_HEADER:format(#cards), children = cards } }
end

-- a card's tooltip (FriendsListSocialCardMixin's request card): its three lines, from the request now
-- blizzard: own-friends
local function requestTip(row)
	if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
	local _, info = nil, nil
	if row.node and row.node.id then _, info = findInvite(row.node.id) end
	if not info then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local age, name, kind = requestTexts(info)
	GameTooltip_AddNormalLine(GameTooltip, age)
	GameTooltip_AddNormalLine(GameTooltip, name)
	GameTooltip_AddNormalLine(GameTooltip, kind)
	GameTooltip:Show()
end

-- Accept as FriendRequestsListSocialCardAcceptButtonMixin, for the request shown, if it may be
-- answered now
-- blizzard: own-friends
local function acceptRequest(button)
	local id = button:GetParent().node.id
	blocking = nil
	HB.UI.HideAsk("friendsBlockInvite")
	if findInvite(id) and requestsOpen() then
		BNAcceptFriendInvite(id)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
	paint()
end

-- Block invites as the decline menu's: our question (CONFIRM_BLOCK_INVITES' text); its answer
-- blocks and declines only that request, still waiting, still answerable and still one the game
-- lets you block
-- blizzard: own-friends
local function askBlock(id)
	local index, info = findInvite(id)
	if not (index and requestsOpen()) then return paint() end
	blocking = id
	-- each question clears only its own tracking: a newer one for another request replaces it
	local function done(blockID) if blocking == blockID then blocking = nil end end
	HB.UI.Ask({ id = "friendsBlockInvite", data = id,
		text = BLOCK_INVITES_CONFIRMATION:format(HB.ReadField(info, "accountName", "string") or UNKNOWN),
		accept = function(blockID)
			done(blockID)
			local now = shown() and page == "requests" and findInvite(blockID)
			if now and requestsOpen() and try("boolean", FriendsListUtil.CanAddFriendRequestSenderToBattleNetBlockList, now) then
				C_BattleNet.SetBlocked(blockID, true)
				BNDeclineFriendInvite(blockID)
			end
		end,
		decline = done, dismiss = done })
end

-- the decline menu as FriendRequestsListSocialCardDeclineButtonMixin: Decline, and Block invites
-- where the game offers it (the report stays the game's)
-- blizzard: own-friends
local function declineMenu(button)
	local id = button:GetParent().node.id
	local index = findInvite(id)
	if not (index and requestsOpen()) then return paint() end
	local items = { { text = DECLINE, pick = function()
		blocking = nil
		HB.UI.HideAsk("friendsBlockInvite")
		if findInvite(id) and requestsOpen() then BNDeclineFriendInvite(id) end
	end } }
	if try("boolean", FriendsListUtil.CanAddFriendRequestSenderToBattleNetBlockList, index) then
		items[#items + 1] = { text = BLOCK_INVITES, pick = function() askBlock(id) end }
	end
	HB.UI.ShowMenu(button, items, { point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT" })
end

local function fillRequest(row, node)
	row.node = node
	local card = node.info ~= nil
	row.accept:SetShown(card)
	row.decline:SetShown(card)
	if card then
		local age, name, kind = requestTexts(node.info)
		row.name:SetText(name)
		row.detail:SetText(kind .. "  " .. age)
	else
		row.name:SetText(node.text)
		row.detail:SetText("")
	end
	if row.hover then requestTip(row) end
end

local function makeRequest(row)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("TOPLEFT", 4, -4)
	row.name:SetPoint("RIGHT", -140, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = HB.Style.Text(row, 11, "textDim")
	row.detail:SetPoint("TOPLEFT", 4, -20)
	row.detail:SetPoint("RIGHT", -140, 0)
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)
	row.decline = HB.UI.Button(row, DECLINE, 64, 20)
	row.decline:SetPoint("RIGHT", -4, 0)
	row.decline:SetScript("OnClick", declineMenu)
	row.accept = HB.UI.Button(row, ACCEPT, 64, 20)
	row.accept:SetPoint("RIGHT", row.decline, "LEFT", -4, 0)
	row.accept:SetScript("OnClick", acceptRequest)
	row:SetScript("OnEnter", function(self) self.hover = true requestTip(self) end)
	row:SetScript("OnLeave", leave)
	row:SetScript("OnHide", leave)
end

-- The ignore and Battle.net block lists (SocialUIIgnoreListMixin:RefreshDataProvider): each
-- header only with names under it; an entry without a readable name or block ID is left out
-- blizzard: own-friends
local function blockedNodes()
	local ignores, blocks = {}, {}
	for index = 1, try("number", C_FriendList.GetNumIgnores) or 0 do
		local name = try("string", C_FriendList.GetIgnoreName, index)
		if name then ignores[#ignores + 1] = { key = "ig" .. index, kind = "ignore", name = name } end
	end
	for index = 1, try("number", BNGetNumBlocked) or 0 do
		local ok, id, name = HB.PCall(BNGetBlockedInfo, index)
		id = ok and HB.Readable(id, "number")
		if id then blocks[#blocks + 1] = { key = "bl" .. id, kind = "block", id = id, name = HB.Readable(name, "string") or UNKNOWN } end
	end
	local nodes = {}
	if #ignores > 0 then nodes[#nodes + 1] = { key = "ignores", text = SOCIAL_UI_IGNORE_LIST_IGNORE_HEADER, children = ignores } end
	if #blocks > 0 then nodes[#nodes + 1] = { key = "blocks", text = SOCIAL_UI_IGNORE_LIST_BATTLE_NET_BLOCK_HEADER, children = blocks } end
	return nodes
end

-- Remove as SocialUIIgnoreListMixin:UnblockSelected, for the entry shown: an ignore found again by
-- its name, a block by its ID
-- blizzard: own-friends
local function unblock(button)
	local node = button:GetParent().node
	if node.kind == "ignore" then
		for index = 1, try("number", C_FriendList.GetNumIgnores) or 0 do
			if try("string", C_FriendList.GetIgnoreName, index) == node.name then
				C_FriendList.DelIgnoreByIndex(index)
				PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
				return
			end
		end
	else
		for index = 1, try("number", BNGetNumBlocked) or 0 do
			local ok, id = HB.PCall(BNGetBlockedInfo, index)
			if ok and HB.Readable(id, "number") == node.id then
				C_BattleNet.SetBlocked(node.id, false)
				PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
				return
			end
		end
	end
	paint()
end

local function fillBlocked(row, node)
	row.node = node
	row.name:SetText(node.children and node.text or node.name)
	row.remove:SetShown(node.children == nil)
end

local function makeBlocked(row)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("LEFT", 4, 0)
	row.name:SetPoint("RIGHT", -90, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.remove = HB.UI.Button(row, SOCIAL_UI_IGNORE_LIST_REMOVE_BUTTON_LABEL, 80, 20)
	row.remove:SetPoint("RIGHT", -4, 0)
	row.remove:SetScript("OnClick", unblock)
end

-- Adding a friend's answer as AddFriendFrame_Accept, checked again when it is sent
-- blizzard: own-friends
local function sendFriendRequest(name)
	if friendsDisabled() then return end
	local ok, _, tag, _, _, _, _, isRealID = HB.PCall(BNGetInfo)
	tag, isRealID = ok and HB.Readable(tag, "string"), ok and HB.Readable(isRealID, "boolean")
	local battleNetName = (isRealID and name:find("@", 1, true)) or (tag and name:find("#", 1, true))
	if battleNetName and HB.Call(BNConnected) == true then
		BNSendFriendInvite(name, "")
	elseif HB.Call(C_BattleNet.AreTitleFriendsEnabled) == true then
		C_BattleNet.SendTitleFriendInviteByName(name)
	elseif HB.Call(C_FriendList.IsLegacyFriendSystemEnabled) == true then
		C_FriendList.AddFriend(name)
	else
		UIErrorsFrame:AddExternalErrorMessage(ERR_SYSTEM_DISABLED)
	end
end

-- Add Friend as AddFriendFrame_Show: a friendly player you target is added at once (with the old
-- friends list on); else HaploBox's question for a name or BattleTag
-- blizzard: own-friends
local function addFriend()
	if friendsDisabled() then return end
	local name = HB.Readable(GetUnitName("target", true), "string")
	if name and HB.Call(UnitIsHumanPlayer, "target") == true and HB.Call(UnitCanCooperate, "player", "target") == true
		and HB.Call(C_FriendList.IsLegacyFriendSystemEnabled) == true and HB.Call(C_FriendList.GetFriendInfo, name) == nil then
		C_FriendList.AddFriend(name)
		PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
		return
	end
	local ok, _, tag, _, _, _, _, isRealID = HB.PCall(BNGetInfo)
	local battleNet = ok and (HB.Readable(tag, "string") or HB.Readable(isRealID, "boolean")) and HB.Call(BNFeaturesEnabledAndConnected) == true
	if not battleNet and HB.Call(C_FriendList.IsLegacyFriendSystemEnabled) ~= true then
		UIErrorsFrame:AddExternalErrorMessage(BATTLENET_UNAVAILABLE)
		return
	end
	HB.UI.Ask({ id = "friendsAdd", text = ADD_NEW_FRIEND .. "\n" .. ENTER_CHARACTER_NAME_OR_BATTLETAG, input = 255,
		acceptText = SEND_REQUEST, declineText = CANCEL, accept = function(_, text) sendFriendRequest(text) end })
end

-- Ignore as SocialUIIgnoreListMixin:BlockPlayer: a friendly player you target at once; else
-- HaploBox's question for a name (ADD_IGNORE's text and length)
-- blizzard: own-friends
local function ignorePlayer()
	if HB.Call(UnitCanCooperate, "player", "target") == true and HB.Call(UnitIsHumanPlayer, "target") == true then
		local name = HB.Readable(HB.Call(NameUtil.GetUnmodifiedUnitFullName, "target"), "string")
		if name then
			C_FriendList.AddIgnore(name)
			PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
			return
		end
	end
	HB.UI.Ask({ id = "friendsIgnore", text = ADD_IGNORE_LABEL, input = 77,
		accept = function(_, text) C_FriendList.AddIgnore(text) end })
end

-- the page shown, or why it has nothing: friends turned off (SocialUIContactsFrameInitializeAADC,
-- per tab), Battle.net not reachable, the game refusing the search for now; the Real ID notice in
-- place of the requests while it is due
-- blizzard: own-friends
function paint()
	-- without the game's friends list (SocialUI.lua's tab gates) only the Ignore List is offered
	local listOn = friendsListOn()
	if not listOn then page = "blocked" end
	settleQuestions()
	if not shown() then return end
	paintBar()
	for key, f in pairs(pages) do f:SetShown(key == page) end
	local count = try("number", BNGetNumFriendInvites) or 0
	for key, b in pairs(pageButtons) do
		b:SetText(key == "requests" and count > 0 and b.caption .. " (" .. count .. ")" or b.caption)
		b:SetEnabled(key == "blocked" or listOn)
		b.highlight = key == page
		b:Paint()
	end
	local why
	if page == "blocked" then
		blocked:SetNodes(blockedNodes())
	elseif friendsDisabled() then
		why = SOCIAL_TAB_UNAVAILABLE:format(page == "friends" and SOCIAL_UI_FRIENDS_TAB_NAME or SOCIAL_UI_FRIEND_REQUESTS_TAB_NAME)
	elseif HB.Call(BNConnected) ~= true then
		why = SOCIAL_UI_BATTLE_NET_UNAVAILABLE_NOTICE
	elseif page == "friends" then
		local nodes = friendNodes()
		if nodes then list:SetNodes(nodes) else why = "The friends list cannot be read right now." end
	end
	local notice = page == "requests" and not why and realIdDue()
	realId:SetShown(notice)
	if page == "requests" and not why and not notice then requests:SetNodes(requestNodes()) end
	list:SetShown(page == "friends" and not why)
	requests:SetShown(page == "requests" and not why and not notice)
	message:SetText(why or "")
	message:SetShown(why ~= nil)
	if page == "blocked" then
		action:SetText(SOCIAL_UI_IGNORE_LIST_BLOCK_BUTTON_LABEL)
		action:SetEnabled(true)
	else
		action:SetText(page == "friends" and SOCIAL_UI_FRIENDS_LIST_ADD_FRIEND_BUTTON_LABEL or SOCIAL_UI_FRIEND_REQUESTS_ADD_FRIEND_BUTTON_LABEL)
		action:SetEnabled(not friendsDisabled())
	end
end

local function showPage(key)
	if page == key then return end
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
	page = key
	paint()
end

-- blizzard: own-friends
local function build(w)
	win = w
	presence = CreateFrame("Button", nil, w)
	presence:SetSize(22, 22)
	presence:SetPoint("TOPLEFT", LEFT, -34)
	presence.icon = presence:CreateTexture(nil, "ARTWORK")
	presence.icon:SetAllPoints()
	presence:SetScript("OnClick", presenceMenu)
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
	-- Add Friend on the friends and requests pages (SocialUIAddFriendButtonMixin, greyed with its
	-- reason while friends are turned off); Ignore on the blocked page
	action = HB.UI.Button(w, "", 120, 22)
	action:SetPoint("TOPRIGHT", -14, -34)
	action:SetMotionScriptsWhileDisabled(true)
	action:SetScript("OnClick", function() if page == "blocked" then ignorePlayer() else addFriend() end end)
	action:HookScript("OnEnter", function(self)
		if self:IsEnabled() then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_AddErrorLine(GameTooltip, ADDING_FRIENDS_DISABLED)
		GameTooltip:Show()
	end)
	action:HookScript("OnLeave", leave)
	action:SetScript("OnHide", leave)
	local height = H - 64 - 44
	for _, key in ipairs({ "friends", "requests", "blocked" }) do
		pages[key] = CreateFrame("Frame", nil, w)
		pages[key]:SetPoint("TOPLEFT", LEFT, -64)
		pages[key]:SetSize(W - LEFT - 14, height)
	end
	list = HB.UI.TreeList(pages.friends, { rowHeight = ROW, make = makeRow, fill = fill, collapsed = collapsed })
	requests = HB.UI.TreeList(pages.requests, { rowHeight = ROW, make = makeRequest, fill = fillRequest })
	blocked = HB.UI.TreeList(pages.blocked, { rowHeight = 26, make = makeBlocked, fill = fillBlocked })
	for _, l in ipairs({ list, requests, blocked }) do
		l:SetPoint("TOPLEFT")
		l:SetSize(W - LEFT - 14, height)
	end
	-- the Real ID notice (FriendRequestsListRealIDWarningMixin) and its Continue
	realId = CreateFrame("Frame", nil, pages.requests)
	realId:SetAllPoints()
	realId.text = HB.Style.Text(realId, 12)
	realId.text:SetPoint("TOP", 0, -20)
	realId.text:SetWidth(W - 60)
	realId.text:SetText(SOCIAL_UI_FRIEND_REQUESTS_REAL_ID_WARNING)
	realId.continue = HB.UI.Button(realId, CONTINUE, 120, 22)
	realId.continue:SetPoint("TOP", realId.text, "BOTTOM", 0, -16)
	realId.continue:SetScript("OnClick", function()
		C_CVar.SetCVar("pendingInviteInfoShown", "1")
		paint()
	end)
	message = HB.Style.Text(w, 13, "gold")
	message:SetPoint("TOP", 0, -100)
	message:SetWidth(W - 40)
	message:Hide()
	local labels = { friends = SOCIAL_UI_FRIENDS_TAB_NAME, requests = SOCIAL_UI_FRIEND_REQUESTS_TAB_NAME,
		blocked = SOCIAL_UI_MENU_IGNORE_LIST_BUTTON_LABEL }
	local bw = math.floor((W - 2 * LEFT - 8) / 3)
	for k, key in ipairs({ "friends", "requests", "blocked" }) do
		local b = HB.UI.Button(w, labels[key], bw, 22)
		b.caption = labels[key]
		b:SetPoint("BOTTOMLEFT", LEFT + (k - 1) * (bw + 4), 12)
		b:SetScript("OnClick", function() showPage(key) end)
		pageButtons[key] = b
	end
	w:HookScript("OnHide", settleQuestions)
end

-- blizzard: own-friends
local function start(part)
	part:RegisterSlash("friends", function() HB.OwnWindows.Toggle("friends") end, "- the friends window (own windows): show or hide")
	for _, e in ipairs({ "BN_FRIEND_LIST_SIZE_CHANGED", "BN_FRIEND_INFO_CHANGED", "BN_CONNECTED", "BN_DISCONNECTED",
		"BN_INFO_CHANGED", "PLAYER_FLAGS_CHANGED", "BATTLE_NET_FRIEND_TAG_ENABLED_STATUS_UPDATED", "BN_FRIEND_INVITE_ADDED",
		"BN_FRIEND_INVITE_LIST_INITIALIZED", "BN_FRIEND_INVITE_REMOVED", "IGNORELIST_UPDATE", "BN_BLOCK_LIST_UPDATED" }) do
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
	tabOn = friendsListOn,
	-- the friends-list key opens the friends page; the social key the page last shown
	tabOf = function() return page == "friends" and "friends" or page end,
	select = function(_, tab)
		if tab == "friends" then page = "friends" end
		paint()   -- already shown: the page changes in place
	end,
	start = start, build = build, refresh = paint,
})

function HB.Test.Friends()
	return { list = list, requests = requests, blocked = blocked, presence = presence, battleTag = battleTag, message = message,
		action = action, realId = realId, pages = pageButtons }
end
