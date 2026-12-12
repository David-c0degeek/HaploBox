-- Game windows in the HaploBox look (WindowSkin.lua), in groups, each with its own
-- switch that applies at once. A window of a load-on-demand addon is skinned when its addon
-- has loaded, never loaded by us; one that loads in combat is skinned when combat ends.
-- The quest group keeps the parchment the game prints quest text on; the quest log beside
-- the world map is part of the map window, skinned with the map in the map group.
local HB = HaploBox

-- the game's art per window template (WindowSkin specs), with the window's buttons, close
-- button and scroll bars
local PANEL_ART = { "NineSlice", "Bg", "TopTileStreaks" }
local KEEP_BG = { "NineSlice", "TopTileStreaks" }   -- the window's Bg is a parchment its text sits on
local INSET = { "Inset.NineSlice", "Inset.Bg" }
local TITLE = "TitleContainer.TitleText"

-- a base spec with what more is given laid over it
local function with(spec, more)
	for k, v in pairs(more or {}) do spec[k] = v end
	return spec
end
-- a window spec: the panel art, its inset and title, its close button, and what more is given
local function panel(more, art)
	return with({ art = art or PANEL_ART, extra = INSET, title = TITLE, close = "CloseButton" }, more)
end
-- a dialog spec (DialogBorderDarkTemplate or the game menu's border, DialogHeaderTemplate): its
-- border faded whole, its header's metal, the header text as its title, and what more is given
local function dialog(close, more)
	return with({ art = { "Border" }, extra = { "Header.LeftBG", "Header.RightBG", "Header.CenterBG" },
		title = "Header.Text", close = close }, more)
end
-- blizzard: window-look
local QUEST = panel({ buttons = {
	"QuestFrameAcceptButton", "QuestFrameDeclineButton", "QuestFrameCompleteQuestButton",
	"QuestFrameGoodbyeButton", "QuestFrameCompleteButton", "QuestFrameGreetingGoodbyeButton" },
	scrollbars = { "QuestDetailScrollFrame.ScrollBar", "QuestRewardScrollFrame.ScrollBar",
		"QuestProgressScrollFrame.ScrollBar", "QuestGreetingScrollFrame.ScrollBar" } })
local GOSSIP = panel({ buttons = { "GreetingPanel.GoodbyeButton" }, scrollbars = { "GreetingPanel.ScrollBar" } })
-- a quest opened from the log: its Bg is the quest parchment (QuestFramePanelTemplate)
local QUEST_POPUP = panel({ buttons = { "AbandonButton", "TrackButton", "ShareButton" },
	scrollbars = { "ScrollFrame.ScrollBar" } }, KEEP_BG)
local LEGACY = { art = PANEL_ART, title = TITLE, close = "CloseButton" }

-- blizzard: window-look
local TRADE = {
	MailFrame = panel({ buttons = { "OpenAllMail", "SendMailCancelButton", "SendMailMailButton" }, tabs = { "Tabs" },
		scrollbars = { "SendMailScrollFrame.ScrollBar" } }),
	OpenMailFrame = panel({ buttons = { "OpenMailReportSpamButton", "OpenMailCancelButton", "OpenMailDeleteButton",
		"OpenMailReplyButton" }, scrollbars = { "ScrollFrame.ScrollBar" } }),
	MerchantFrame = panel({ tabs = { "Tabs" } }),
	TradeFrame = panel({ buttons = { "TradeFrameTradeButton", "TradeFrameCancelButton" } }),
	PetitionFrame = panel({ buttons = { "PetitionFrameCancelButton", "PetitionFrameSignButton",
		"PetitionFrameRequestButton", "PetitionFrameRenameButton" }, scrollbars = { "ScrollBar" } }, KEEP_BG),
	GuildRegistrarFrame = panel({ buttons = { "GuildRegistrarFrameGoodbyeButton", "GuildRegistrarFrameCancelButton",
		"GuildRegistrarFramePurchaseButton" }, scrollbars = { "ScrollBar" } }, KEEP_BG),
	TabardFrame = panel({ buttons = { "TabardFrameAcceptButton", "TabardFrameCancelButton" } }),
	ItemTextFrame = panel({ scrollbars = { "ItemTextScrollFrame.ScrollBar" } }),
	-- no inset: the bank panel's own edge, and the tiled backdrop under it
	BankFrame = { art = PANEL_ART, extra = { "Background", "BankPanel.NineSlice" }, title = TITLE, close = "CloseButton",
		buttons = { "BankFramePurchaseButton", "BankPanel.MoneyFrame.WithdrawButton", "BankPanel.MoneyFrame.DepositButton" } },
	PetStableFrame = { art = PANEL_ART, title = TITLE, close = "CloseButton", buttons = { "purchaseButton" } },
	-- the flight master's window (BasicFrameTemplateWithInset): its InsetBg is the route map
	-- (SetTaxiMap draws on it), so it stays with the nodes and lines
	TaxiFrame = { art = { "Bg", "TitleBg", "TopTileStreaks", "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner",
		"BotRightCorner", "BottomBorder", "LeftBorder", "RightBorder" },
		extra = { "InsetBorderTopLeft", "InsetBorderTopRight", "InsetBorderBottomLeft", "InsetBorderBottomRight",
			"InsetBorderTop", "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight" },
		title = "TitleText", close = "CloseButton" },
	-- the guild bank (BasicFrameTemplate under its own vault art, whose edges have only global
	-- names); the slot backdrops, the black fill behind them, the guild's emblem and portrait,
	-- the bank tab icons, the money frame's thin edge and the icon popup stay
	GuildBankFrame = { art = { "Bg", "TitleBg", "TopTileStreaks", "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner",
		"BotRightCorner", "BottomBorder", "LeftBorder", "RightBorder" },
		globalextra = { "GuildBankFrameBottomLeftOuter", "GuildBankFrameBottomLeftInner", "GuildBankFrameBottomRightOuter", "GuildBankFrameBottomRightInner",
			"GuildBankFrameTopRightOuter", "GuildBankFrameTopRightInner", "GuildBankFrameTopLeftOuter", "GuildBankFrameTopLeftInner",
			"GuildBankFrameLeftOuter", "GuildBankFrameLeftInner", "GuildBankFrameRightOuter", "GuildBankFrameRightInner",
			"GuildBankFrameTopOuter", "GuildBankFrameTopInner", "GuildBankFrameBottomOuter", "GuildBankFrameBottomInner" },
		extra = { "RedMarbleBG", "TabTitleBG", "TabTitleBGLeft", "TabTitleBGRight", "TabLimitBG", "TabLimitBGLeft",
			"TabLimitBGRight" },
		title = "TitleText", close = "CloseButton",
		tabs = { "GuildBankFrameTab1", "GuildBankFrameTab2", "GuildBankFrameTab3", "GuildBankFrameTab4" },
		buttons = { "DepositButton", "WithdrawButton", "BuyInfo.PurchaseButton", "Info.SaveButton" },
		scrollbars = { "Log.ScrollBar", "Info.ScrollFrame.ScrollBar" }, searchboxes = { "GuildItemSearchBox" } },
	-- its tabs, search bar, sell and buy buttons, duration drop-downs and list scroll bars; the money,
	-- price inputs, item display, list rows and token frames stay
	AuctionHouseFrame = panel({ tabs = { "BuyTab", "SellTab", "AuctionsTab", "AuctionsFrame.AuctionsTab",
		"AuctionsFrame.BidsTab" },
		searchboxes = { "SearchBar.SearchBox" }, squares = { "SearchBar.FavoritesSearchButton" },
		dropdowns = { "SearchBar.FilterButton", "ItemSellFrame.Duration.Dropdown", "CommoditiesSellFrame.Duration.Dropdown" },
		buttons = { "SearchBar.SearchButton", "ItemSellFrame.PostButton", "CommoditiesSellFrame.PostButton",
			"ItemSellFrame.QuantityInput.MaxButton", "CommoditiesSellFrame.QuantityInput.MaxButton",
			"CommoditiesBuyFrame.BuyButton", "CommoditiesBuyFrame.BackButton", "ItemBuyFrame.BackButton",
			"ItemBuyFrame.BidFrame.BidButton", "ItemBuyFrame.BuyoutFrame.BuyoutButton", "AuctionsFrame.CancelAuctionButton",
			"AuctionsFrame.BidFrame.BidButton", "AuctionsFrame.BuyoutFrame.BuyoutButton" },
		scrollbars = { "CategoriesList.ScrollBar", "BrowseResultsFrame.ItemList.ScrollBar", "ItemBuyFrame.ItemList.ScrollBar",
			"CommoditiesBuyFrame.ItemList.ScrollBar", "ItemSellList.ScrollBar", "CommoditiesSellList.ScrollBar",
			"AuctionsFrame.AllAuctionsList.ScrollBar", "AuctionsFrame.BidsList.ScrollBar", "AuctionsFrame.ItemList.ScrollBar" } }),
}

-- blizzard: window-look
local SOCIAL = {
	FriendsFrame = panel({ dropdowns = { "FriendsFrameStatusDropdown" }, squares = { "FriendsFrameBattlenetFrame.ContactsMenuButton" },
		buttons = { "FriendsFrameAddFriendButton", "FriendsFrameSendMessageButton",
		"FriendsTabHeader.BattlenetFrame.BroadcastFrame.UpdateButton", "FriendsTabHeader.BattlenetFrame.BroadcastFrame.CancelButton",
		"IgnoreListWindow.UnignorePlayerButton" }, tabs = { "Tabs" },
		scrollbars = { "FriendsListFrame.ScrollBar", "IgnoreListWindow.ScrollBar" } }),
	-- the raid list moves between this window and the friends window: its controls listed here only
	RaidParentFrame = panel({ buttons = { "RaidFrameConvertToRaidButton", "RaidFrameRaidInfoButton", "RaidInfoExtendButton",
		"RaidInfoCancelButton" }, tabs = { "Tabs" },
		scrollbars = { "RaidInfoFrame.ScrollBar", "RaidFrameNotInRaid.ScrollingDescriptionScrollBar" } }),
	ChannelFrame = panel({ extra = { "Inset.NineSlice", "Inset.Bg", "LeftInset.NineSlice", "LeftInset.Bg",
		"RightInset.NineSlice", "RightInset.Bg" }, buttons = { "NewButton", "SettingsButton" },
		scrollbars = { "ChannelList.ScrollBar", "ChannelRoster.ScrollBar" } }),
	-- Forever's friends window: its tabs' lists, the broadcast and block-list buttons, its
	-- drop-downs and its side tabs (from a pool, made again when its tabs change); the
	-- battle.net bar's art keeps the game's look
	SocialUIFrame = { art = PANEL_ART, title = TITLE, close = "CloseButton",
		dropdowns = { "BattleNetBar.ControlsContainer.OnlineStatusDropdown", "FriendsList.FilterBar.SearchFilterDropdown",
			"RecentAlliesList.FilterBar.SearchFilterDropdown", "QuickJoinFrame.FilterBar.SearchFilterDropdown",
			"FriendRequestsList.FilterBar.SearchFilterDropdown" },
		pools = { { "socialTabPool", "sidetab" } }, squares = { "BattleNetBar.ControlsContainer.BattleNetMenuButton" },
		searchboxes = { "FriendsList.FilterBar.SearchBar", "RecentAlliesList.FilterBar.SearchBar",
			"QuickJoinFrame.FilterBar.SearchBar", "FriendRequestsList.FilterBar.SearchBar" },
		buttons = { "FriendsList.ActionButton", "RecentAlliesList.ActionButton", "QuickJoinFrame.ActionButton",
			"FriendRequestsList.ActionButton", "BattleNetBroadcastFrame.UpdateButton", "BattleNetBroadcastFrame.CancelButton",
			"IgnoreListFrame.BlockButton", "IgnoreListFrame.UnblockButton" },
		scrollbars = { "FriendsList.ScrollBar", "RecentAlliesList.ScrollBar", "QuickJoinFrame.ScrollBar",
			"FriendRequestsList.ScrollBar", "IgnoreListFrame.ScrollBar" } },
	-- its club finder and tabard art keep the game's look
	CommunitiesFrame = panel({ dropdowns = { "StreamDropdown", "CommunitiesListDropdown", "GuildMemberListDropdown" },
		righttabs = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" },
		maxmin = "MaximizeMinimizeFrame", buttons = { "InviteButton", "GuildLogButton", "CommunitiesControlFrame.GuildControlButton",
		"CommunitiesControlFrame.GuildRecruitmentButton", "InvitationFrame.AcceptButton", "InvitationFrame.DeclineButton",
		"GuildMemberDetailFrame.RemoveButton", "GuildMemberDetailFrame.GroupInviteButton" },
		scrollbars = { "CommunitiesList.ScrollBar", "MemberList.ScrollBar", "Chat.ScrollBar", "ApplicantList.ScrollBar",
			"GuildBenefitsFrame.Perks.ScrollBar", "GuildBenefitsFrame.Rewards.ScrollBar", "GuildDetailsFrame.News.ScrollBar" } }),
	-- the vanilla group finder: the frame holds the tabs, side tabs and close button and our one
	-- backdrop; its three pages fill it, bare, their own art faded. The browse page's Bg key is
	-- its stone header strip (kept, as the who list's) over the template's rock, which only its
	-- name still finds. The eye, role buttons, inset pictures and rows keep the game's look
	LFGParentFrame = { art = {}, close = "LFGParentFrameCloseButton", tabs = { "Tab1", "Tab2", "Tab3" },
		sidetabs = { "ListingTab", "BrowsingTab", "WhoListingTab" } },
	LFGListingFrame = panel({ bare = true, buttons = { "BackButton", "PostButton", "GroupRoleButtons.RolePollButton" },
		dropdowns = { "GroupRoleButtons.RoleDropdown", "ActivityView.PlayStyleDropdown", "ActivityView.VoiceChatDropdown" },
		scrollbars = { "ActivityView.ScrollBar" } }),
	LFGBrowseFrame = panel({ bare = true, shadowed = { { "", "BACKGROUND", "LFGBrowseFrameBg" } },
		buttons = { "SendMessageButton", "GroupInviteButton" }, dropdowns = { "CategoryDropdown", "ActivityDropdown" },
		scrollbars = { "ScrollBar" } }, { "NineSlice", "TopTileStreaks" }),
	LFGWhoListFrame = panel({ bare = true, searchboxes = { "EditBox" }, dropdowns = { "FilterDropdown" },
		scrollbars = { "ScrollBar" } }),
	-- the guild log (TranslucentFrameTemplate): its title and Close button have only global names
	-- (the X shares that name and loses it, so it keeps the game's look); the log's black box stays
	CommunitiesGuildLogFrame = { art = { "Bg", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
		"TopBorder", "BottomBorder", "LeftBorder", "RightBorder" },
		title = "CommunitiesGuildLogFrameTitle", buttons = { "CommunitiesGuildLogFrameCloseButton" },
		scrollbars = { "Container.ScrollFrame.ScrollBar" } },
	-- guild control (TranslucentFrameTemplate): its top strip and divider have only global names;
	-- the rank rows' square buttons, check boxes, permission boxes and the bank tab inset stay
	GuildControlUI = { art = { "Bg", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
		"TopBorder", "BottomBorder", "LeftBorder", "RightBorder" },
		globalextra = { "GuildControlUITopBg", "GuildControlUIHbar" }, title = "GuildControlUITitle", close = "CloseButton",
		dropdowns = { "dropdown", "bankTabFrame.dropdown", "rankPermFrame.dropdown", "discordFrame.serverDropdown",
			"discordFrame.channelDropdown" },
		buttons = { "orderFrame.newButton", "orderFrame.dupButton", "discordFrame.channelButton" },
		scrollbars = { "bankTabFrame.inset.scrollFrame.ScrollBar" } },
}

-- blizzard: window-look
local SYSTEM = {
	-- the model's backdrop stays
	DressUpFrame = panel({ buttons = { "DressUpFrameCancelButton", "DressUpFrameResetButton", "LinkButton" },
		scrollbars = { "SetSelectionPanel.ScrollBar" } }),
	AddonList = panel({ dropdowns = { "Dropdown" }, searchboxes = { "SearchBox" }, buttons = { "EnableAllButton", "DisableAllButton", "OkayButton", "CancelButton" },
		scrollbars = { "ScrollBar" } }),
	-- its buttons come from a pool, made again each time it opens
	GameMenuFrame = dialog(nil, { pools = { { "buttonPool", "button" } } }),
	-- the macro window: its text box backdrop and the icon picker keep the game's look
	MacroFrame = panel({ buttons = { "MacroEditButton", "MacroCancelButton", "MacroSaveButton", "MacroDeleteButton",
		"MacroNewButton", "MacroExitButton" }, tabs = { "MacroFrameTab1", "MacroFrameTab2" },
		scrollbars = { "MacroFrameScrollFrame.ScrollBar", "MacroSelector.ScrollBar" } }),
	-- the calendar: its frame art has only global names; the weekday headers, the day grid and the
	-- month arrows keep the game's look
	CalendarFrame = { art = {},
		globalart = { "CalendarFrameTopLeftTexture", "CalendarFrameTopMiddleTexture", "CalendarFrameTopRightTexture",
			"CalendarFrameLeftTopTexture", "CalendarFrameLeftMiddleTexture", "CalendarFrameLeftBottomTexture",
			"CalendarFrameRightTopTexture", "CalendarFrameRightMiddleTexture", "CalendarFrameRightBottomTexture",
			"CalendarFrameBottomLeftTexture", "CalendarFrameBottomMiddleTexture", "CalendarFrameBottomRightTexture",
			"CalendarMonthBackground", "CalendarYearBackground" },
		title = "CalendarMonthName", close = "CalendarCloseButton", dropdowns = { "FilterButton" } },
	-- the calendar's dialogs: their button bars' metal and the collars round their buttons have
	-- only global names; the holiday picture, the description boxes, the invite rows and the
	-- check boxes stay
	CalendarViewHolidayFrame = dialog("CalendarViewHolidayCloseButton"),
	CalendarViewRaidFrame = dialog("CalendarViewRaidCloseButton"),
	CalendarViewEventFrame = dialog("CalendarViewEventCloseButton", { buttons = { "CalendarViewEventAcceptButton",
		"CalendarViewEventTentativeButton", "CalendarViewEventDeclineButton", "CalendarViewEventRemoveButton" },
		scrollbars = { "CalendarViewEventDescriptionContainer.ScrollBar", "CalendarViewEventInviteList.ScrollBar" } }),
	CalendarCreateEventFrame = dialog("CalendarCreateEventCloseButton", {
		globalextra = { "CalendarCreateEventFrameButtonBackground", "CalendarCreateEventMassInviteButtonBorder",
			"CalendarCreateEventRaidInviteButtonBorder", "CalendarCreateEventCreateButtonBorder" },
		dropdowns = { "EventTypeDropdown", "HourDropdown", "MinuteDropdown", "AMPMDropdown", "DifficultyOptionDropdown",
			"CommunityDropdown" },
		searchboxes = { "CalendarCreateEventTitleEdit", "CalendarCreateEventInviteEdit" },
		buttons = { "CalendarCreateEventInviteButton", "CalendarCreateEventMassInviteButton",
			"CalendarCreateEventRaidInviteButton", "CalendarCreateEventCreateButton" },
		scrollbars = { "CalendarCreateEventDescriptionContainer.ScrollBar", "CalendarCreateEventInviteList.ScrollBar" } }),
	CalendarMassInviteFrame = dialog("CalendarMassInviteCloseButton", { dropdowns = { "CommunityDropdown", "RankDropdown" },
		searchboxes = { "CalendarMassInviteMinLevelEdit", "CalendarMassInviteMaxLevelEdit" },
		buttons = { "CalendarMassInviteAcceptButton" } }),
	CalendarEventPickerFrame = dialog(nil, {
		globalextra = { "CalendarEventPickerFrameButtonBackground", "CalendarEventPickerCloseButtonBorder" },
		buttons = { "CalendarEventPickerCloseButton" }, scrollbars = { "ScrollBar" } }),
	CalendarTexturePickerFrame = dialog(nil, {
		globalextra = { "CalendarTexturePickerFrameButtonBackground", "CalendarTexturePickerCancelButtonBorder",
			"CalendarTexturePickerAcceptButtonBorder" },
		buttons = { "CalendarTexturePickerCancelButton", "CalendarTexturePickerAcceptButton" }, scrollbars = { "ScrollBar" } }),
	-- the clock: its alarm drop-downs and message box; the globe and check boxes stay
	TimeManagerFrame = panel({ dropdowns = { "AlarmTimeFrame.HourDropdown", "AlarmTimeFrame.MinuteDropdown",
		"AlarmTimeFrame.AMPMDropdown" }, searchboxes = { "TimeManagerAlarmMessageEditBox" } }),
	-- the click-binding window: its list backdrop, portraits and tutorial keep the game's look
	ClickBindingFrame = panel({ buttons = { "SaveButton", "AddBindingButton", "ResetButton" },
		dropdowns = { "MouseoverCastKeyDropdown" }, scrollbars = { "ScrollBar" } }),
	-- the loot window (a flat panel Edit Mode moves; its Bg is a frame): no inset or streaks; the
	-- item cards stay
	LootFrame = { art = { "NineSlice", "Bg" }, title = TITLE, close = "ClosePanelButton", scrollbars = { "ScrollBar" } },
	-- the help window: no inset; its browser stays
	HelpFrame = { art = PANEL_ART, title = TITLE, close = "CloseButton" },
	-- the settings (key bindings too): its title sits on the edge frame, so the edge's pieces are
	-- faded one by one; the inner divider and the category and setting rows stay
	SettingsPanel = { art = { "NineSlice.TopLeftCorner", "NineSlice.TopRightCorner", "NineSlice.BottomLeftCorner", "NineSlice.BottomRightCorner",
		"NineSlice.TopEdge", "NineSlice.BottomEdge", "NineSlice.LeftEdge", "NineSlice.RightEdge", "Bg" },
		title = "NineSlice.Text", close = "ClosePanelButton", minitabs = { "GameTab", "AddOnsTab" },
		buttons = { "CloseButton", "ApplyButton", "Container.SettingsList.Header.DefaultsButton" }, searchboxes = { "SearchBox" },
		scrollbars = { "CategoryList.ScrollBar", "Container.SettingsList.ScrollBar" } },
}
-- blizzard: window-look
local CHARACTER = {
	-- the character window: its edge, the two panes' backdrops (unnamed textures) and its mode
	-- side tabs; the portrait, the stat header stone, the class art, slots, model and pages stay
	CharacterFrame = { art = { "NineSlice" }, unnamed = { { "LeftPaneHost", "BACKGROUND" }, { "RightPaneHost", "BACKGROUND" } },
		title = TITLE, close = "CloseButton", sidetabs = { "ModeTabs.CharacterTab", "ModeTabs.ReputationTab",
			"ModeTabs.SkillsTab", "ModeTabs.PvPTab", "ModeTabs.CurrencyTab", "ModeTabs.StatisticsTab" } },
	-- the achievement window: its wood edge (a backdrop), rock and metal; the header banner above
	-- it, the category parchment, the gold-edged content panels and the rows keep the game's look
	AchievementFrame = { art = { "Background" },
		globalart = { "AchievementFrameMetalBorderLeft", "AchievementFrameMetalBorderRight", "AchievementFrameMetalBorderBottom",
			"AchievementFrameMetalBorderTop", "AchievementFrameMetalBorderTopLeft", "AchievementFrameMetalBorderTopRight",
			"AchievementFrameMetalBorderBottomLeft", "AchievementFrameMetalBorderBottomRight", "AchievementFrameWoodBorderTopLeft",
			"AchievementFrameWoodBorderTopRight", "AchievementFrameWoodBorderBottomLeft", "AchievementFrameWoodBorderBottomRight" },
		extra = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
			"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "HeaderDetails.TopTileStreaks" },
		close = "AchievementFrameCloseButton", tabs = { "Tab1", "Tab2", "Tab3" }, buttons = { "HeaderDetails.Back" },
		dropdowns = { "HeaderDetails.Filters.FilterDropdown" }, searchboxes = { "HeaderDetails.Filters.SearchBox" },
		scrollbars = { "Categories.ScrollBar", "AchievementFrameAchievements.ScrollBar", "AchievementFrameStats.ScrollBar" } },
	-- inspecting someone: its side tabs and View button; the item slots, model and pages stay
	InspectFrame = panel({ sidetabs = { "ModeTabs.CharacterTab", "ModeTabs.PvPTab", "ModeTabs.GuildTab" },
		buttons = { "InspectPaperDollFrame.ViewButton" } }),
	-- gem sockets: its Apply button and scroll bar; the parchment and sockets stay
	ItemSocketingFrame = panel({ buttons = { "SocketingContainer.ApplySocketsButton" },
		scrollbars = { "ItemSocketingScrollFrame.ScrollBar" } }),
	-- item upgrades: its button and level drop-down; the upgrade panels and their effects stay
	ItemUpgradeFrame = panel({ buttons = { "UpgradeButton" }, dropdowns = { "ItemInfo.Dropdown" } }),
}
-- blizzard: window-look
local COLLECTIONS = {
	-- mounts, pets, toys, heirlooms and appearances: the side tabs and each page's search, filters,
	-- list and main button; the pages' insets, models, collection and spell buttons stay
	CollectionsJournal = panel({ sidetabs = { "TabContainer.MountsTab", "TabContainer.PetsTab", "TabContainer.ToysTab",
		"TabContainer.HeirloomsTab", "TabContainer.WardrobeTab" },
		buttons = { "MountJournal.MountButton", "PetJournal.SummonButton" },
		searchboxes = { "MountJournal.searchBox", "PetJournal.searchBox", "ToyBox.searchBox", "HeirloomsJournal.SearchBox",
			"WardrobeCollectionFrame.SearchBox" },
		dropdowns = { "MountJournal.FilterDropdown", "PetJournal.FilterDropdown", "ToyBox.FilterDropdown",
			"HeirloomsJournal.FilterDropdown", "HeirloomsJournal.ClassDropdown", "WardrobeCollectionFrame.FilterButton",
			"WardrobeCollectionFrame.ClassDropdown", "WardrobeCollectionFrame.ItemsCollectionFrame.WeaponDropdown" },
		tabs = { "WardrobeCollectionFrame.ItemsTab", "WardrobeCollectionFrame.SetsTab" },
		scrollbars = { "MountJournal.ScrollBar", "PetJournal.ScrollBar",
			"WardrobeCollectionFrame.SetsCollectionFrame.ListContainer.ScrollBar" } }),
	-- the transmogrifier: the wardrobe's tabs (pooled; their selected bar stays), the red buttons,
	-- search boxes, filters and the outfit list; backgrounds, preview, slots and rows stay
	TransmogFrame = panel({ pools = { { "WardrobeCollection.TabHeaders.tabPool", "tab" } },
		buttons = { "OutfitCollection.SaveOutfitButton", "WardrobeCollection.TabContent.CustomSetsFrame.NewCustomSetButton",
			"WardrobeCollection.TabContent.SituationsFrame.DefaultsButton",
			"WardrobeCollection.TabContent.SituationsFrame.ApplyButton" },
		searchboxes = { "WardrobeCollection.TabContent.ItemsFrame.SearchBox", "WardrobeCollection.TabContent.SetsFrame.SearchBox" },
		dropdowns = { "WardrobeCollection.TabContent.ItemsFrame.FilterButton", "WardrobeCollection.TabContent.ItemsFrame.WeaponDropdown", "WardrobeCollection.TabContent.ItemsFrame.WeaponSheatheDropdown", "WardrobeCollection.TabContent.SetsFrame.FilterButton" },
		scrollbars = { "OutfitCollection.OutfitList.ScrollBar" } }),
}
-- blizzard: window-look
-- the world map with its quest log, one window: applied to the map itself, so ours sits under
-- its canvas (its border frame is HIGH strata and would cover the map); the map canvas, the
-- portrait, the quest detail parchment and the legend and campaign pages stay
local MAP = {
	WorldMapFrame = { art = { "BorderFrame.NineSlice", "BorderFrame.Bg", "BorderFrame.TopTileStreaks" },
		extra = { "BorderFrame.InsetBorderTop", "QuestLog.QuestsFrame.ScrollFrame.Background", "QuestLog.QuestsFrame.ScrollFrame.BorderFrame.Border",
			"QuestLog.QuestsFrame.ScrollFrame.BorderFrame.TopDetail", "QuestLog.QuestsFrame.DetailsFrame.BorderFrame.Border",
			"QuestLog.QuestsFrame.DetailsFrame.BorderFrame.TopDetail" },
		title = "BorderFrame.TitleContainer.TitleText", close = "BorderFrame.CloseButton",
		maxmin = "BorderFrame.MaximizeMinimizeFrame",
		sidetabs = { "QuestLog.QuestsTab", "QuestLog.EventsTab", "QuestLog.MapLegendTab" },
		buttons = { "QuestLog.QuestsFrame.DetailsFrame.BackFrame.BackButton", "QuestLog.QuestsFrame.DetailsFrame.AbandonButton",
			"QuestLog.QuestsFrame.DetailsFrame.ShareButton", "QuestLog.QuestsFrame.DetailsFrame.TrackButton" },
		searchboxes = { "QuestLog.QuestsFrame.ScrollFrame.SearchBox" },
		scrollbars = { "QuestLog.QuestsFrame.ScrollFrame.ScrollBar", "QuestLog.QuestsFrame.DetailsFrame.ScrollFrame.ScrollBar" } },
}
-- blizzard: window-look
local SPELLS = {
	-- the window, spellbook and talents tab bars (pooled tab buttons), the max/min button, both
	-- search boxes, the loadout drop-down and the talent buttons; the book and tree art, spell and
	-- talent buttons, spec panels and the arrow-only drop-downs stay
	PlayerSpellsFrame = panel({ maxmin = "MaximizeMinimizeButton",
		pools = { { "TabSystem.tabPool", "tab" }, { "SpellBookFrame.CategoryTabSystem.tabPool", "tab" },
			{ "TalentsFrame.TabSystem.tabPool", "tab" } },
		searchboxes = { "SpellBookFrame.SearchBox", "TalentsFrame.SearchBox" },
		dropdowns = { "TalentsFrame.LoadSystem.Dropdown" },
		buttons = { "TalentsFrame.ApplyButton", "TalentsFrame.InspectCopyButton", "TalentsFrame.ActiveSpec.ActivateButton" } }),
}
-- blizzard: window-look
local PROFESSIONS = {
	-- the class trainer; the vendor part's Train all button beside Train is ours already
	ClassTrainerFrame = panel({ buttons = { "TrainButton" }, dropdowns = { "FilterDropdown" }, scrollbars = { "ScrollBar" } }),
	-- the profession window: its side tabs and the recipe page's buttons, filter, search and
	-- list; the page art, gear slots, reagents and rank bar stay
	ProfessionsFrame = panel({ sidetabs = { "ProfessionsOverviewTab", "Professions1Tab", "Professions2Tab",
		"Professions3Tab", "Professions4Tab", "Professions5Tab", "Professions6Tab", "Professions7Tab" },
		buttons = { "CraftingPage.CreateButton", "CraftingPage.CreateAllButton", "CraftingPage.ViewGuildCraftersButton" },
		dropdowns = { "CraftingPage.RecipeList.FilterDropdown" },
		searchboxes = { "CraftingPage.RecipeList.SearchBox", "CraftingPage.MinimizedSearchBox" },
		scrollbars = { "CraftingPage.RecipeList.ScrollBar" } }),
	-- the browse and my-orders tabs, the browse search bar, the order form's buttons and drop-downs and
	-- the lists' scroll bars; money, the form's reagent and output art, rows and the listings panel stay
	ProfessionsCustomerOrdersFrame = panel({ tabs = { "BrowseTab", "OrdersTab" },
		squares = { "BrowseOrders.SearchBar.FavoritesSearchButton" }, searchboxes = { "BrowseOrders.SearchBar.SearchBox" },
		dropdowns = { "BrowseOrders.SearchBar.FilterDropdown", "Form.OrderRecipientDropdown",
			"Form.PaymentContainer.DurationDropdown" },
		buttons = { "BrowseOrders.SearchBar.SearchButton", "Form.BackButton", "Form.PaymentContainer.ListOrderButton",
			"Form.PaymentContainer.CancelOrderButton", "Form.CurrentListings.CloseButton" },
		scrollbars = { "BrowseOrders.CategoryList.ScrollBar", "BrowseOrders.RecipeList.ScrollBar",
			"MyOrdersPage.OrderList.ScrollBar", "Form.CurrentListings.OrderList.ScrollBar" } }),
	-- a recipe linked by another player: the window and its close button; the schematic stays
	InspectRecipeFrame = panel({}),
}

-- the bags part parks the bank while its own window shows it: on now, or on at this load
-- (at login this part may enable before it), or switched on to apply at the next /reload
local function bagsOwnBank()
	local bags = HB.GetModule("bags")
	return bags ~= nil and (bags.enabled or HB.IsModuleOn("bags"))
end

-- TradeSkillMaster's own auction window parks the game's off screen at a tiny scale without hiding it
-- (its Move.lua: OFF_SCREEN_SCALE 0.001) and sets the saved scale back for its "Blizzard UI" mode:
-- true parked, false shown, nil unreadable
local PARKED_SCALE = 0.01
local function parkedOffScreen(frame)
	local scale = HB.Readable(HB.Call(frame.GetScale, frame), "number")
	if scale == nil then return nil end
	return scale < PARKED_SCALE
end

-- group -> its switch and its windows (frame name -> spec, addon when load-on-demand, skip when
-- another part owns it, parked when it can be parked off screen while shown)
-- blizzard: window-look
local GROUPS = {
	quest = { setting = "windowLookQuest", windows = {
		QuestFrame = { spec = QUEST }, GossipFrame = { spec = GOSSIP }, QuestLogPopupDetailFrame = { spec = QUEST_POPUP },
		LegacySystemFrame = { spec = LEGACY, addon = "Blizzard_LegacySystem" },
	} },
	trade = { setting = "windowLookTrade", windows = {
		MailFrame = { spec = TRADE.MailFrame }, OpenMailFrame = { spec = TRADE.OpenMailFrame },
		MerchantFrame = { spec = TRADE.MerchantFrame }, TradeFrame = { spec = TRADE.TradeFrame },
		PetitionFrame = { spec = TRADE.PetitionFrame }, GuildRegistrarFrame = { spec = TRADE.GuildRegistrarFrame },
		TabardFrame = { spec = TRADE.TabardFrame }, ItemTextFrame = { spec = TRADE.ItemTextFrame },
		BankFrame = { spec = TRADE.BankFrame, skip = bagsOwnBank }, PetStableFrame = { spec = TRADE.PetStableFrame },
		TaxiFrame = { spec = TRADE.TaxiFrame },
		GuildBankFrame = { spec = TRADE.GuildBankFrame, addon = "Blizzard_GuildBankUI" },
		AuctionHouseFrame = { spec = TRADE.AuctionHouseFrame, addon = "Blizzard_AuctionHouseUI", parked = parkedOffScreen },
	} },
	social = { setting = "windowLookSocial", windows = {
		FriendsFrame = { spec = SOCIAL.FriendsFrame }, SocialUIFrame = { spec = SOCIAL.SocialUIFrame },
		RaidParentFrame = { spec = SOCIAL.RaidParentFrame },
		ChannelFrame = { spec = SOCIAL.ChannelFrame, addon = "Blizzard_Channels" },
		CommunitiesFrame = { spec = SOCIAL.CommunitiesFrame, addon = "Blizzard_Communities" },
		CommunitiesGuildLogFrame = { spec = SOCIAL.CommunitiesGuildLogFrame, addon = "Blizzard_Communities" },
		GuildControlUI = { spec = SOCIAL.GuildControlUI, addon = "Blizzard_GuildControlUI" },
		LFGParentFrame = { spec = SOCIAL.LFGParentFrame, addon = "Blizzard_GroupFinder_VanillaStyle" },
		LFGListingFrame = { spec = SOCIAL.LFGListingFrame, addon = "Blizzard_GroupFinder_VanillaStyle" },
		LFGBrowseFrame = { spec = SOCIAL.LFGBrowseFrame, addon = "Blizzard_GroupFinder_VanillaStyle" },
		LFGWhoListFrame = { spec = SOCIAL.LFGWhoListFrame, addon = "Blizzard_GroupFinder_VanillaStyle" },
	} },
	system = { setting = "windowLookSystem", windows = {
		DressUpFrame = { spec = SYSTEM.DressUpFrame }, AddonList = { spec = SYSTEM.AddonList },
		GameMenuFrame = { spec = SYSTEM.GameMenuFrame }, LootFrame = { spec = SYSTEM.LootFrame },
		HelpFrame = { spec = SYSTEM.HelpFrame }, SettingsPanel = { spec = SYSTEM.SettingsPanel },
		MacroFrame = { spec = SYSTEM.MacroFrame, addon = "Blizzard_MacroUI" },
		TimeManagerFrame = { spec = SYSTEM.TimeManagerFrame, addon = "Blizzard_TimeManager" },
		CalendarFrame = { spec = SYSTEM.CalendarFrame, addon = "Blizzard_Calendar" },
		CalendarViewHolidayFrame = { spec = SYSTEM.CalendarViewHolidayFrame, addon = "Blizzard_Calendar" },
		CalendarViewRaidFrame = { spec = SYSTEM.CalendarViewRaidFrame, addon = "Blizzard_Calendar" },
		CalendarViewEventFrame = { spec = SYSTEM.CalendarViewEventFrame, addon = "Blizzard_Calendar" },
		CalendarCreateEventFrame = { spec = SYSTEM.CalendarCreateEventFrame, addon = "Blizzard_Calendar" },
		CalendarMassInviteFrame = { spec = SYSTEM.CalendarMassInviteFrame, addon = "Blizzard_Calendar" },
		CalendarEventPickerFrame = { spec = SYSTEM.CalendarEventPickerFrame, addon = "Blizzard_Calendar" },
		CalendarTexturePickerFrame = { spec = SYSTEM.CalendarTexturePickerFrame, addon = "Blizzard_Calendar" },
		ClickBindingFrame = { spec = SYSTEM.ClickBindingFrame, addon = "Blizzard_ClickBindingUI" },
	} },
	character = { setting = "windowLookCharacter", windows = {
		CharacterFrame = { spec = CHARACTER.CharacterFrame },
		InspectFrame = { spec = CHARACTER.InspectFrame, addon = "Blizzard_InspectUI" },
		ItemSocketingFrame = { spec = CHARACTER.ItemSocketingFrame, addon = "Blizzard_ItemSocketingUI" },
		ItemUpgradeFrame = { spec = CHARACTER.ItemUpgradeFrame, addon = "Blizzard_ItemUpgradeUI" },
		AchievementFrame = { spec = CHARACTER.AchievementFrame, addon = "Blizzard_AchievementUI" },
	} },
	collections = { setting = "windowLookCollections", windows = {
		CollectionsJournal = { spec = COLLECTIONS.CollectionsJournal, addon = "Blizzard_Collections" },
		TransmogFrame = { spec = COLLECTIONS.TransmogFrame, addon = "Blizzard_Transmog" },
	} },
	map = { setting = "windowLookMap", windows = {
		WorldMapFrame = { spec = MAP.WorldMapFrame },
	} },
	spells = { setting = "windowLookSpells", windows = {
		PlayerSpellsFrame = { spec = SPELLS.PlayerSpellsFrame, addon = "Blizzard_PlayerSpells" },
	} },
	professions = { setting = "windowLookProfessions", windows = {
		ClassTrainerFrame = { spec = PROFESSIONS.ClassTrainerFrame, addon = "Blizzard_TrainerUI" },
		ProfessionsFrame = { spec = PROFESSIONS.ProfessionsFrame, addon = "Blizzard_Professions" },
		InspectRecipeFrame = { spec = PROFESSIONS.InspectRecipeFrame, addon = "Blizzard_Professions" },
		ProfessionsCustomerOrdersFrame = { spec = PROFESSIONS.ProfessionsCustomerOrdersFrame,
			addon = "Blizzard_ProfessionsCustomerOrders" },
	} },
}

local M = HB.NewModule("windowlook", { title = "Window look", default = false,
	help = "Game windows in the HaploBox look, each group on its own switch.",
	defaults = { windowLookQuest = false, windowLookTrade = false, windowLookSocial = false, windowLookSystem = false,
		windowLookProfessions = false, windowLookCharacter = false, windowLookCollections = false,
		windowLookSpells = false, windowLookMap = false },
	options = {
		screen = {
			{ "windowLookQuest", "toggle", "Window look: quest windows",
				help = "The quest and gossip dialogs, a quest opened from the quest log and the Legacy window. The quest log beside the world map goes with the map's switch." },
			{ "windowLookMap", "toggle", "Window look: world map and quest log",
				help = "The world map's frame with the quest log beside it, as one window. The map itself and the parchment a quest's text is printed on keep the game's look." },
			{ "windowLookTrade", "toggle", "Window look: merchants, mail, trade and the bank",
				help = "The merchant, mailbox, a mail opened, trade, bank (while the bags part is off), stable, tabard, guild charter, book, flight master and guild bank windows, and the auction house while the game's window is the one shown (not behind TradeSkillMaster's own). The parchment letters and books are printed on stays." },
			{ "windowLookSocial", "toggle", "Window look: friends, guild and communities, chat channels, raid",
				help = "The friends list, the guild and communities window, the guild log, guild control, the group finder, the chat channels window and the raid window." },
			{ "windowLookSystem", "toggle", "Window look: dressing room, add-on list, game menu and tools",
				help = "The dressing room, the add-on list, the game menu, the macro window, the clock, the calendar with its event dialogs, the click-binding window, the loot window, the help window and the settings." },
			{ "windowLookProfessions", "toggle", "Window look: trainers and professions",
				help = "The class trainer, the profession window, customer orders and a recipe linked by another player." },
			{ "windowLookCharacter", "toggle", "Window look: character, inspect and item windows",
				help = "The character window, inspecting another player, gem socketing, item upgrades and achievements (the banner above the achievement window keeps the game's look)." },
			{ "windowLookSpells", "toggle", "Window look: spellbook and talents",
				help = "The spellbook and talents window: its tabs, search boxes and buttons (it is protected, so it changes only out of combat). The book and the talent trees keep the game's art." },
			{ "windowLookCollections", "toggle", "Window look: collections",
				help = "The collections window (mounts, pets, toys, heirlooms and appearances; it is protected, so it changes only out of combat) and the transmogrifier's window." },
		},
	},
})

local function loaded(addon) return HB.Readable(HB.Call(C_AddOns.IsAddOnLoaded, addon), "boolean") == true end  -- blizzard: window-look

local function allowed(name) return HB.db[GROUPS[name].setting] == true end

local specs = {}   -- frame name -> its spec with allowed, made once
local waiting = {} -- frame name -> true while its addon's load in combat waits for the end of combat
local parking = {} -- frame -> its last parked reading ("unknown" when unreadable), once watched

local skin

local function parkedState(frame, def)
	local now = def.parked(frame)
	if now == nil then return "unknown" end
	return now
end

-- a window that can be parked: its scale watched, so parking (or a scale it cannot read) puts it
-- back in the game's look and coming back paints it again; a repeated scale of the same state does nothing
local function watchParking(groupName, frameName, frame, def)
	-- blizzard: window-look
	hooksecurefunc(frame, "SetScale", function()
		local now = parkedState(frame, def)
		if now == parking[frame] then return end
		parking[frame] = now
		if waiting[frameName] or not allowed(groupName) then return end
		skin(groupName, frameName, def)
	end)
end

-- blizzard: window-look
skin = function(groupName, frameName, def)
	local frame = _G[frameName]
	if type(frame) ~= "table" then return end
	if def.parked then
		if parking[frame] == nil then watchParking(groupName, frameName, frame, def) end
		parking[frame] = parkedState(frame, def)
		if parking[frame] ~= false then
			HB.WindowSkin.Remove(frame)
			return
		end
	end
	local spec = specs[frameName]
	if not spec then
		spec = setmetatable({ allowed = function()
			return allowed(groupName) and not (def.skip and def.skip()) and not (def.parked and def.parked(frame) ~= false)
		end }, { __index = def.spec })
		specs[frameName] = spec
	end
	HB.WindowSkin.Apply(frame, spec)
end

local function skinGroup(groupName)
	for frameName, def in pairs(GROUPS[groupName].windows) do
		if not waiting[frameName] and (not def.addon or loaded(def.addon)) then skin(groupName, frameName, def) end
	end
end

local function skinAll()
	for groupName in pairs(GROUPS) do
		if allowed(groupName) then skinGroup(groupName) end
	end
end

-- a group switched: its windows in our look at once, or back in the game's
-- blizzard: window-look
local function switched(key)
	for groupName, group in pairs(GROUPS) do
		if key == group.setting then
			if allowed(groupName) then
				skinGroup(groupName)
			else
				for frameName in pairs(group.windows) do HB.WindowSkin.Remove(_G[frameName]) end
			end
		end
	end
end

-- a load-on-demand addon loaded: its windows, after combat when it loads in combat
local function addonLoaded(addon)
	for groupName, group in pairs(GROUPS) do
		for frameName, def in pairs(group.windows) do
			if def.addon == addon then
				local function now()
					waiting[frameName] = nil
					if allowed(groupName) then skin(groupName, frameName, def) end
				end
				if InCombatLockdown() then
					waiting[frameName] = true
					HB.AfterCombat("windowlook:" .. frameName, now)
				else
					now()
				end
			end
		end
	end
end

function M:OnEnable()
	skinAll()
	self:RegisterEvent("ADDON_LOADED", addonLoaded)
	self:RegisterCallback("StyleChanged", skinAll)
	self:RegisterCallback("SettingChanged", switched)
end
