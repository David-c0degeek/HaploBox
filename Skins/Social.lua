-- The friends, social, raid and group finder windows and guild control. The battle.net bar's
-- art, the group finder's eye, role buttons, pictures and rows, and guild control's rank rows
-- keep the game's look.
local K = HaploBox.Skins

-- a window's controls, and its panel tabs when it lists them in Tabs
-- blizzard: skins-social
local function controls(f, c)
	K.Controls(f, c)
	for _, tab in ipairs(K.Find(f, "Tabs") or {}) do K.Tab(tab) end
end

-- blizzard: skins-social
K.Add("login", function()
	K.Panel(FriendsFrame)
	controls(FriendsFrame, {
		buttons = { "FriendsFrameBattlenetFrame.ContactsMenuButton", "FriendsFrameAddFriendButton",
			"FriendsFrameSendMessageButton", "FriendsTabHeader.BattlenetFrame.BroadcastFrame.UpdateButton",
			"FriendsTabHeader.BattlenetFrame.BroadcastFrame.CancelButton", "IgnoreListWindow.UnignorePlayerButton" },
		dropdowns = { "FriendsFrameStatusDropdown" },
		scrollbars = { "FriendsListFrame.ScrollBar", "IgnoreListWindow.ScrollBar" } })
	-- the raid list moves between this window and the friends window
	K.Panel(RaidParentFrame)
	controls(RaidParentFrame, {
		buttons = { "RaidFrameConvertToRaidButton", "RaidFrameRaidInfoButton", "RaidInfoExtendButton", "RaidInfoCancelButton" },
		scrollbars = { "RaidInfoFrame.ScrollBar", "RaidFrameNotInRaid.ScrollingDescriptionScrollBar" } })

	local social = SocialUIFrame
	K.Panel(social)
	local lists = { "FriendsList", "RecentAlliesList", "QuickJoinFrame", "FriendRequestsList" }
	local c = { buttons = { "BattleNetBar.ControlsContainer.BattleNetMenuButton", "BattleNetBroadcastFrame.UpdateButton",
		"BattleNetBroadcastFrame.CancelButton", "IgnoreListFrame.BlockButton", "IgnoreListFrame.UnblockButton" },
		dropdowns = { "BattleNetBar.ControlsContainer.OnlineStatusDropdown" }, edits = {}, scrollbars = { "IgnoreListFrame.ScrollBar" } }
	for _, list in ipairs(lists) do
		table.insert(c.buttons, list .. ".ActionButton")
		table.insert(c.dropdowns, list .. ".FilterBar.SearchFilterDropdown")
		table.insert(c.edits, list .. ".FilterBar.SearchBar")
		table.insert(c.scrollbars, list .. ".ScrollBar")
	end
	controls(social, c)
	-- its side tabs come from a pool, made again each time its tabs change
	K.Pool(social, "RefreshTabs", "socialTabPool", K.SideTab)
end)

-- the group finder: the frame holds the tabs, side tabs, close button and our backdrop; its
-- pages fill it, their art faded. The browse page's Bg key is its stone header strip (kept)
-- over the template's rock, which only its name still finds; a page's inset keeps its pictures
-- blizzard: skins-social
K.Add("Blizzard_GroupFinder_VanillaStyle", function()
	local f = LFGParentFrame
	if not K.Backdrop(f) then return end
	K.Close(LFGParentFrameCloseButton)
	for _, key in ipairs({ "Tab1", "Tab2", "Tab3" }) do K.Tab(K.Find(f, key)) end
	for _, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do K.SideTab(K.Find(f, key)) end
	local pages = {
		LFGListingFrame = { buttons = { "BackButton", "PostButton", "GroupRoleButtons.RolePollButton" },
			dropdowns = { "GroupRoleButtons.RoleDropdown", "ActivityView.PlayStyleDropdown", "ActivityView.VoiceChatDropdown" },
			scrollbars = { "ActivityView.ScrollBar" } },
		LFGBrowseFrame = { buttons = { "SendMessageButton", "GroupInviteButton" },
			dropdowns = { "CategoryDropdown", "ActivityDropdown" }, scrollbars = { "ScrollBar" } },
		LFGWhoListFrame = { edits = { "EditBox" }, dropdowns = { "FilterDropdown" }, scrollbars = { "ScrollBar" } },
	}
	for name, c in pairs(pages) do
		local page = _G[name]
		for _, path in ipairs({ "NineSlice", "TopTileStreaks", "Inset.NineSlice", "Inset.Bg" }) do K.Fade(K.Find(page, path)) end
		K.Title(K.Find(page, "TitleContainer.TitleText"))
		controls(page, c)
	end
	K.Fade(K.Find(LFGListingFrame, "Bg"))
	K.Fade(K.Find(LFGWhoListFrame, "Bg"))
	-- the rock: the one background texture of that name besides the strip; none faded when
	-- there are two
	local browse = LFGBrowseFrame
	local strip, rock = K.Find(browse, "Bg"), {}
	for _, r in ipairs(browse and { browse:GetRegions() } or {}) do
		if r ~= strip and HaploBox.Call(r.GetObjectType, r) == "Texture" and HaploBox.Call(r.GetDrawLayer, r) == "BACKGROUND"
			and HaploBox.Call(r.GetName, r) == "LFGBrowseFrameBg" then table.insert(rock, r) end
	end
	if #rock == 1 then K.Fade(rock[1]) end
end)

-- guild control: its top strip and divider have only global names; the rank rows' square
-- buttons, check boxes, permission boxes and the bank tab inset stay
-- blizzard: skins-social
K.Add("Blizzard_GuildControlUI", function()
	local f = GuildControlUI
	if not K.Panel(f) then return end
	K.Fade(GuildControlUITopBg)
	K.Fade(GuildControlUIHbar)
	K.Title(GuildControlUITitle)
	controls(f, { buttons = { "orderFrame.newButton", "orderFrame.dupButton", "discordFrame.channelButton" },
		dropdowns = { "dropdown", "bankTabFrame.dropdown", "rankPermFrame.dropdown", "discordFrame.serverDropdown",
			"discordFrame.channelDropdown" },
		scrollbars = { "bankTabFrame.inset.scrollFrame.ScrollBar" } })
end)

-- the chat channels window: its insets, buttons and both lists' scroll bars
-- blizzard: skins-social
K.Add("Blizzard_Channels", function()
	local f = ChannelFrame
	if not K.Panel(f) then return end
	K.Strip(K.Find(f, "LeftInset"))
	K.Strip(K.Find(f, "RightInset"))
	controls(f, { buttons = { "NewButton", "SettingsButton" }, scrollbars = { "ChannelList.ScrollBar", "ChannelRoster.ScrollBar" } })
end)
