-- Settings for the lint stage of tests/run.py (luacheck, https://github.com/lunarmodules/luacheck).
-- Every check runs, globals included. A game name the code reads goes in read_globals. A
-- global the code writes is a defect unless it is a SavedVariable, a binding or slash name,
-- or a contract another addon or a template reads; it is then allowed only in the file that
-- owns it (files[...] below), and stays read-only everywhere else.
std = "lua51"
max_line_length = false
ignore = {
	"212/self",   -- methods and script handlers that do not use self
	"212/_.*",    -- an argument whose name starts with _ is unused on purpose
	"122/HaploBox",   -- every module adds its parts to the addon table
}

-- HaploBox's own globals: the addon table and the SavedVariables, read anywhere; a field is
-- written only by the file that owns it
read_globals = {
	"C_VignetteInfo", "GetCameraZoom", "UnitIsVisible", "IsMounted", "CompactUnitFrame_UpdateCenterStatusIcon", "IsFishingLoot", "GetLootSourceInfo", "GetFileIDFromPath", "UnitIsInInteractRange", "GetGuildInfo", "IsInGuild", "GetNumGuildMembers", "GetGuildRosterInfo", "GetZoneText", "UnitIsEnemy",
	HaploBox = { other_fields = true },
	HaploBoxDB = { other_fields = true },
	HaploBoxCharDB = { other_fields = true },
	HaploBoxTeam = { other_fields = true },
	HaploBoxItems = { other_fields = true },
	ClickCastFrames = { other_fields = true },
	-- the game's API, frames and constants
	"AbbreviateNumbers", "ACCEPT", "AcceptGroup", "AcceptQuest", "AcceptResurrect", "AnchorUtil",
	"ATTACHMENTS_MAX_RECEIVE", "BackdropTemplateMixin", "BankFrame", "BuyTrainerService",
	"C_ActionBar", "C_AddOns", "C_AuctionHouse", "C_Bank", "C_Calendar", "C_ChatInfo", "C_ClassColor",
	"C_ClickBindings", "C_Container", "C_CurrencyInfo", "C_CurveUtil", "C_CVar", "C_DamageMeter", "C_DateAndTime", "C_DeathRecap",
	"C_EditMode", "C_EquipmentSet", "C_GossipInfo", "C_InputInterfaceStyle", "C_Item", "C_KeyBindings", "C_Map", "C_Minimap",
	"C_MountJournal", "C_NamePlate", "C_PartyInfo", "C_PetInfo", "C_PetJournal", "C_PvP", "C_QuestLog",
	"C_Reputation", "C_RestrictedActions", "C_SkillInfo", "C_Spell", "C_SpellActivationOverlay", "C_SpellBook", "C_StringUtil", "C_SummonInfo",
	"C_SuperTrack", "C_TaxiMap", "C_Timer", "C_Trainer", "C_TradeSkillUI", "C_Traits", "C_UnitAuras", "CANCEL",
	"CanExitVehicle", "CanGuildBankRepair", "CanMerchantRepair", "CHAT_FRAME_TEXTURES", "CHAT_FRAMES", "FCFTab_UpdateColors", "PET", "PlayerSpellsUtil", "PlayerSpellsFrame_LoadUI", "GetText", "CharacterFrame", "ToggleTimeManager",
	"ChatEdit_InsertLink", "ChatFrame1", "ChatFrameUtil", "ChatTypeInfo", "CLASS_ICON_TCOORDS", "ClearCursor",
	"ClearItemButtonOverlay", "ClearOverrideBindings", "ClickTradeButton",
	"ComboFrame", "CompactRaidFrameContainer", "CompactUnitFrame_SetUnit", "CompleteLFGRoleCheck",
	"CompleteQuest", "ConfirmAcceptQuest", "ConfirmLootRoll", "ConfirmLootSlot", "Constants", "ContainerFrame_AllowedToOpenBags",
	"ContainerFrameCombinedBags", "CooldownFrame_Set", "CopyTable", "CreateColor", "CreateFont",
	"CreateFrame", "CreateFromMixins", "CreateMacro", "CreateVector2D", "CursorHasItem",
	"CurveConstants", "CUSTOM_CLASS_COLORS", "date", "DECLINE", "DEFAULT_CHAT_FRAME",
	"DeleteCursorItem", "DeleteMacro", "EditModeManagerFrame", "Enum", "ERR_CHAT_PLAYER_NOT_FOUND_S",
	"ERR_INV_FULL", "EventRegistry", "FACTION_BAR_COLORS", "FAILED", "FindBaseSpellByID",
	"FocusFrame", "GameMenuFrame", "GameTime_GetTime", "GameTooltip", "GameTooltip_Hide",
	"GameTooltip_SetDefaultAnchor", "GameTooltip_SetTitle", "GameTooltipTextLeft1", "GetActionInfo",
	"GetActiveQuestID", "GetActiveTitle", "GetAvailableQuestInfo", "GetBinding", "GetBindingAction",
	"GetBindingKey", "GetBuildInfo", "GetComboPoints", "GetCorpseRecoveryDelay",
	"GetCurrentBindingSet", "GetCursorInfo", "GetCursorPosition", "geterrorhandler", "seterrorhandler", "debugstack", "debuglocals", "GetCallstackHeight", "GetErrorCallstackHeight", "GetFramerate", "debugprofilestop", "issecurevariable", "CVarCallbackRegistry", "UIPanelWindows", "RightManagedFrameContainer",
	"GetGuildBankMoney", "GetGuildBankWithdrawMoney", "GetInboxItem", "GetInboxItemLink",
	"GetInboxNumItems", "GetInstanceInfo", "GetInventoryItemCount", "GetInventoryItemDurability",
	"GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture", "GetInventorySlotInfo",
	"GetKeyRingSize", "GetLFGRoles", "GetLocale", "GetLootMethod", "GetLootSlotInfo", "GetMacroInfo",
	"GetMaxPlayerLevel", "MapUtil", "UiMapPoint", "GetQuestLogRewardXP", "GetQuestLogRewardMoney", "GetQuestLogQuestText", "GetQuestLogSpecialItemInfo", "GetUnitSpeed", "GetMoneyString", "GetMinimapShape", "GetMinimapZoneText", "GetModifiedClick", "GetMoney",
	"GetMouseFoci", "GetNetStats", "GetNormalizedRealmName", "GetNumActiveQuests",
	"GetNumAvailableQuests", "GetNumBindings", "GetNumGroupMembers", "GetNumLootItems",
	"GetNumMacros", "GetNumQuestChoices", "GetNumRoutes", "GetNumShapeshiftForms",
	"GetNumTrainerServices", "GetPetActionCooldown", "GetPhysicalScreenSize", "GetPlayerFacing", "GetProfessionInfo", "GetProfessions", "GetQuestDifficultyColor", "QuestDifficultyColors",
	"GetQuestID", "GetQuestMoneyToGet", "GetQuestReward", "GetRaidTargetIndex", "GetRealmName",
	"GetRepairAllCost", "GetServerTime", "GetShapeshiftFormCooldown", "GetShapeshiftFormInfo",
	"GetStringFromModifiers", "GetTaxiMapID", "GetTime", "GetTradePlayerItemInfo",
	"GetTradePlayerItemLink", "GetTradeTargetItemInfo", "GetTrainerServiceCost",
	"GetTrainerServiceInfo", "GetTrainerServiceSkillReq", "GetTrainerServiceTypeFilter",
	"GetUnitName", "GetXPExhaustion", "HaploBoxPartyFrame", "HaploBoxSettings", "HasNoReleaseAura", "HasPetUI",
	"HideUIPanel", "hooksecurefunc", "InCombatLockdown",
	"INTERRUPTED", "IsAltKeyDown", "IsControlKeyDown", "IsEncounterSuppressingRelease",
	"IsFalling", "IsFlying", "IsIndoors", "IsInGroup", "IsInInstance", "IsInRaid", "IsModifiedClick",
	"IsOutOfBounds", "IsQuestCompletable", "IsResting",
	"issecretvalue", "ItemButtonUtil", "IsShiftKeyDown", "IsSwimming", "IsXPUserDisabled", "ITEM_QUALITY_COLORS", "ItemRefTooltip",
	"KeybindFrames_InQuickKeybindMode", "KEYRING", "LE_PARTY_CATEGORY_INSTANCE", "LEAVE_VEHICLE",
	"LibStub", "LootFrame", "LootSlot", "CloseLoot", "MapCanvasDataProviderMixin", "MAX_ACCOUNT_MACROS",
	"MAX_CHARACTER_MACROS", "MicroMenu", "Minimap", "MinimapCluster", "Mixin",
	"NameUtil", "NO", "NORMAL_FONT_COLOR", "NUM_BAG_SLOTS", "NUM_CONTAINER_FRAMES", "NumTaxiNodes",
	"ObjectiveTrackerFrame", "PartyFrame", "PickupAction", "PickupBagFromSlot",
	"PickupMacro", "PickupPetAction", "PlaceAction", "PlayerCanTeleport", "PlayerCastingBarFrame",
	"PlayerSpellsFrame", "PlaySound", "PlaySoundFile",
	"PowerBarColor", "PutItemInBag", "PutKeyInKeyRing", "QuestFlagsPVP", "QuestFrame",
	"QuestGetAutoAccept", "QuestIsFromAdventureMap", "QuestLogPushQuest",
	"QuestMapFrame_OpenToQuestDetails", "QuestLogQuests_Update", "QuestScrollFrame", "Menu", "QuestMapFrame", "QuestMapFrameOverrides", "QuestMapFrame_ShowQuestDetails", "QuickKeybindButtonTemplateMixin",
	"QuickKeybindFrame", "RAID_CLASS_COLORS", "RaidNotice_AddMessage", "RaidWarningFrame",
	"RegisterStateDriver", "RegisterUnitWatch", "ReloadUI", "RepairAllItems", "RepopMe",
	"RetrieveCorpse", "RolePollPopup", "SaveBindings", "SecureHandlerSetFrameRef",
	"SecureHandlerWrapScript", "SelectActiveQuest", "SelectAvailableQuest", "SELECTED_CHAT_FRAME",
	"SetBinding", "SetItemButtonCount", "SetItemButtonDesaturated", "SetItemButtonQuality",
	"SetLFGRoles", "SetLootMethod", "SetOverrideBindingClick", "SetItemButtonTexture",
	"GRAY_FONT_COLOR",
	"MacroFrame", "MacroFrameTab1", "MacroFrameTab2", "MacroFrameTextBackground", "MacroFrameScrollFrame",
	"TradeFrameTradeButton", "TradeFrameCancelButton",
	"CharacterModelScene", "PaperDollFrame", "PetPaperDollFrameExpBar", "ReputationFrame", "SkillsFrame", "TokenFrame",
	"PVPRankFrame", "StatisticsFrame", "MerchantFrame", "MerchantFrameTab1", "MerchantFrameTab2", "GuildRegistrarFrameEditBox", "TabardFrame",
	"TabardFrameEmblemTopRight", "TabardFrameEmblemBottomRight", "TabardFrameEmblemTopLeft", "TabardFrameEmblemBottomLeft",
	"TabardFrameCustomizationBorder", "AuctionHouseFrame", "FriendsFrame", "RaidParentFrame", "DressUpFrameCancelButton", "DressUpFrameResetButton", "HelpFrame", "ClickBindingFrame", "ItemSocketingFrame", "ItemUpgradeFrame", "AchievementFrame",
	"AchievementFrameCloseButton", "TransmogFrame", "ProfessionsFrame", "InspectRecipeFrame", "QuestLogPopupDetailFrame", "GossipFrame", "InspectFrame", "InspectPaperDollFrame", "ItemTextFrame", "ItemTextScrollFrame", "ItemTextPageText", "ClassTrainerFrame", "ClassTrainerStatusBar", "PetStableFrame", "ChannelFrame", "TimeManagerFrame", "TimeManagerGlobe", "GuildBankFrame", "CalendarFrame", "CalendarMonthBackground", "CalendarYearBackground", "CalendarMonthName", "CalendarCloseButton", "CalendarViewHolidayFrame", "CalendarViewRaidFrame", "CalendarViewEventFrame", "CalendarCreateEventFrame", "CalendarMassInviteFrame", "CalendarEventPickerFrame", "CalendarTexturePickerFrame", "LegacySystemFrame", "ProfessionsCustomerOrdersFrame", "LFGParentFrame",
	"LFGParentFrameCloseButton", "LFGListingFrame", "LFGWhoListFrame", "LFGBrowseFrame", "GuildControlUI", "GuildControlUITopBg",
	"GuildControlUIHbar", "GuildControlUITitle", "CommunitiesGuildLogFrame", "CommunitiesGuildLogFrameTitle",
	"CommunitiesGuildLogFrameCloseButton", "MailFrame", "OpenMailFrame", "InboxFrame", "MailFrameTab1", "MailFrameTab2", "SendMailFrame", "SendMailErrorCoin",
	"SendMailMoneyInset", "SendMailMoneyBg", "SendMailMoney", "OpenMailLetterButton", "OpenMailMoneyButton",
	"CompactRaidFrameManager", "CompactRaidFrameManagerLeaveInstanceGroupButton", "CompactRaidFrameManagerLeavePartyButton", "CollectionsJournal",
	"MountJournal",
	"PetJournal",
	"ToyBox",
	"DressUpFrame",
	"QUEST_OBJECTIVE_COMPLETED_FONT_COLOR",
	"QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND",
	"QuestTextContrast",
	"QuestInfo_Display",
	"NONE",
	"SocialUIFrame",
	"WHISPER",
	"ADD",
	"CommunitiesFrame",
	"TaxiFrame",
	"GetMaterialTextColors",
	"ALL",
	"bit",
	"FILTERS",
	"SetPortraitTexture",
	"SetRaidTargetIconTexture", "Settings", "SetUnitCursorTexture", "SettingsPanel", "SharedTooltip_SetBackdropStyle",
	"ShowUIPanel", "SlashCmdList", "SOUNDKIT", "SpellIsTargeting", "SpellStopTargeting",
	"STANDARD_TEXT_FONT", "StaticPopup_FindVisible", "StaticPopup_ForEachShownDialog", "StaticPopup_Hide", "BANK_BAG", "BANK_BAG_PURCHASE",
	"StaticPopup_Visible", "StatusTrackingBarManager", "StaticPopupSpecial_Hide", "strsplit", "TakeTaxiNode", "TargetFrame",
	"TAXI_CANCEL", "TAXI_CANCEL_DESCRIPTION", "TaxiGetNodeSlot", "TaxiNodeGetType", "TaxiNodeName",
	"TaxiRequestEarlyLanding", "time",
	"TooltipDataProcessor", "TradeFrame", "UIErrorsFrame", "UIParent",
	"UISpecialFrames", "UnitAffectingCombat", "UnitBuff", "UnitCastingDuration", "UnitCastingInfo",
	"UnitChannelDuration", "UnitChannelInfo", "UnitClass", "UnitClassification", "UnitCreatureType", "UnitDebuff",
	"UnitDetailedThreatSituation", "UnitExists", "UnitFactionGroup", "UnitGetIncomingHeals", "UnitHasIncomingResurrection",
	"UnitGroupRolesAssigned", "UnitGUID", "UnitHealth", "UnitHealthMax", "UnitHealthMissing",
	"UnitHealthPercent", "UnitInParty", "UnitInRaid", "UnitInRange", "UnitIsConnected", "UnitIsDead",
	"UnitIsDeadOrGhost", "UnitIsGameObject", "UnitIsGhost", "UnitIsGroupLeader", "UnitIsOtherPlayersPet", "UnitIsPlayer",
	"UnitIsUnit", "UnitLevel", "UnitName", "UnitOnTaxi", "UnitInVehicle", "UnitPopup_OpenMenu", "UnitPower",
	"UnitPowerMax", "UnitPowerPercent", "UnitPowerType", "UnitRace",
	"UnitReaction", "UnitSetRole", "UnitThreatSituation", "UnitXP", "UnitXPMax", "UNKNOWNOBJECT",
	"UnregisterStateDriver", "UnregisterUnitWatch", "UpdateUIPanelPositions", "VehicleExit",
	"wipe", "WorldFrame", "WorldMapFrame", "WOW_PROJECT_CAMELOT", "WOW_PROJECT_ID",
	"YES",
}

files["ActionBars.lua"] = { globals = { "SlashCmdList.HAPLOBOXKB", "SLASH_HAPLOBOXKB1" } }
files["Chat.lua"] = { globals = { "HaploBoxCharDB.chatHistory", "ChatTypeInfo" } }
files["ProfessionRecords.lua"] = { globals = { "HaploBoxCharDB.profRecords" } }
files["Guide.lua"] = { globals = { "HaploBoxCharDB.guidePoint", "HaploBoxCharDB.guideQuest", "HaploBoxCharDB.guideSkips", "HaploBoxCharDB.guidePick", "HaploBoxCharDB.guideOff" } }
files["RouteGuide.lua"] = { globals = { "HaploBoxCharDB.guideRoute" } }
files["ClickBind.lua"] = { globals = { "HaploBoxCharDB.clickBindHint" } }
files["ClickCast.lua"] = { globals = { "ClickCastFrames", "HaploBoxCharDB.clickBindings" } }
files["Core.lua"] = { globals = { "HaploBoxDB", "HaploBoxTeam", "HaploBoxCharDB", "HaploBoxTeam.leader", "SlashCmdList.HAPLOBOX", "SLASH_HAPLOBOX1", "SLASH_HAPLOBOX2", "BINDING_HEADER_HAPLOBOX", "BINDING_NAME_HAPLOBOX_ACCEPT", "BINDING_NAME_HAPLOBOX_CHEAPEST", "BINDING_NAME_HAPLOBOX_GATHER_MAP", "BINDING_NAME_HAPLOBOX_GUIDE_ARROW", "BINDING_NAME_HAPLOBOX_LEAD", "BINDING_NAME_HAPLOBOX_MAIN_VIEW", "BINDING_NAME_HAPLOBOX_ROLE_DPS", "BINDING_NAME_HAPLOBOX_ROLE_HEALER", "BINDING_NAME_HAPLOBOX_ROLE_TANK", "BINDING_NAME_HAPLOBOX_STREAMER", "BINDING_NAME_HAPLOBOX_STREAMER_TEAM", "BINDING_NAME_HAPLOBOX_TAKE_LEAD", "BINDING_NAME_HAPLOBOX_TARGET_LEADER", "BINDING_NAME_HAPLOBOX_UNLOCK", "BINDING_NAME_HAPLOBOX_VIEW" } }
files["EnemyPlayers.lua"] = { globals = { "HaploBoxDB.enemyIgnore", "HaploBoxDB.enemyKos", "HaploBoxCharDB.enemyStats" } }
files["Errors.lua"] = { globals = { "HaploBoxDB.errors" } }
files["Flights.lua"] = { globals = { "HaploBoxDB.flightBase" } }
files["GuideArrow.lua"] = { globals = { "HaploBoxDB.guideCrossings", "HaploBoxDB.guidePaths" } }
files["GuideRecorder.lua"] = { globals = { "HaploBoxDB.guideRecords" } }
files["Items.lua"] = { globals = { "HaploBoxItems" } }
files["Lead.lua"] = { globals = { "HaploBoxTeam.leaderEpoch", "HaploBoxTeam.leaderEpochName" } }
files["InteractGlow.lua"] = { globals = { "HaploBoxDB.glowContainers" } }
files["Loadout.lua"] = { globals = { "HaploBoxCharDB.loadoutBackup" } }
files["Minimap.lua"] = { globals = { "GetMinimapShape" } }
files["Nodes.lua"] = { globals = { "HaploBoxDB.gatherPlaces", "HaploBoxNodeMapPinMixin" } }
files["Options.lua"] = { read_globals = { "BINDING_NAME_HAPLOBOX_STREAMER", "BINDING_NAME_HAPLOBOX_STREAMER_TEAM" } }
files["QuestPins.lua"] = { globals = { "HaploBoxQuestMapPinMixin" } }
files["Team.lua"] = { globals = { "HaploBoxTeam.roles", "HaploBoxTeam.order", "HaploBoxTeam.sentWire" } }
files["Training.lua"] = { globals = { "HaploBoxCharDB.trainers" } }
files["TrainingRanks.lua"] = { globals = { "HaploBoxCharDB.ranksKept" } }
files["UnitKit.lua"] = { globals = { "ClickCastFrames" } }
-- the tests: the stubs set the game's API as globals that every test file reads, so the
-- global checks are off there; every other check applies
files["tests"] = { ignore = { "11", "12", "13", "14" } }
