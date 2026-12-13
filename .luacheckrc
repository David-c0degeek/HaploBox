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
	HaploBox = { other_fields = true },
	HaploBoxDB = { other_fields = true },
	HaploBoxCharDB = { other_fields = true },
	HaploBoxTeam = { other_fields = true },
	HaploBoxItems = { other_fields = true },
	ClickCastFrames = { other_fields = true },
	-- the game's API, frames and constants
	"AbbreviateNumbers", "ACCEPT", "AcceptGroup", "AcceptQuest", "AcceptResurrect", "AnchorUtil",
	"ATTACHMENTS_MAX_RECEIVE", "BackdropTemplateMixin", "BankFrame", "BuyTrainerService",
	"C_ActionBar", "C_AddOns", "C_AuctionHouse", "C_Bank", "C_ChatInfo", "C_ClassColor",
	"C_ClickBindings", "C_Container", "C_CurrencyInfo", "C_CurveUtil", "C_CVar", "C_DamageMeter",
	"C_EditMode", "C_EquipmentSet", "C_GossipInfo", "C_Item", "C_KeyBindings", "C_Map", "C_Minimap",
	"C_MountJournal", "C_PartyInfo", "C_PetInfo", "C_PetJournal", "C_PvP", "C_QuestLog",
	"C_Reputation", "C_RestrictedActions", "C_Spell", "C_SpellBook", "C_StringUtil", "C_SummonInfo",
	"C_SuperTrack", "C_TaxiMap", "C_Timer", "C_Trainer", "C_Traits", "C_UnitAuras", "CANCEL",
	"CanExitVehicle", "CanGuildBankRepair", "CanMerchantRepair", "CHAT_FRAME_TEXTURES", "CHAT_FRAMES", "FCFTab_UpdateColors", "ModelSceneUtil", "PetHasSpellbook", "PET", "GetPetIcon", "SPELLBOOK_FILTER_PASSIVES", "SHOW_ALL_SPELL_RANKS", "SPELLBOOK_USE_FLYOUTS", "SPELL_PASSIVE", "SPELLBOOK_AVAILABLE_AT", "SPELLBOOK_TRAINABLE", "PAGE_NUMBER", "MacroFrameText", "ChatFrameUtil", "SEARCH", "PlayerSpellsUtil", "PlayerSpellsFrame_LoadUI", "PVP_RANK_0_NAME", "SecondsFormatterMixin", "SecondsFormatterConstants", "SecondsFormatter", "SECONDS_PER_DAY", "SEASON_ENDS_IN_TIME", "PVP_RANK_DETAIL_UNAVAILABLE", "PVP_RANK_NUMBER", "PVP_RANK_SEASON_RANKUP_DESCRIPTION", "PVP_RANK_SEASON_PROGRESS_NO_MAX", "PVP_RANK_SEASON_PROGRESS", "PVP_RANK_WEEKLY_CAP_INCREASE", "PVP_RANK_NEXT_REWARD", "PVP_RANK_REWARDS_VENDOR_HORDE", "PVP_RANK_REWARDS_VENDOR_ALLIANCE", "C_SeasonInfo", "GetCurrentArenaSeason", "EXPANSION_SEASON_NAME", "PVP_RANK_NUMBER_AND_TITLE", "PVP_RANK_CURRENT_PROGRESS", "GetStatisticsCategoryList", "GetCategoryInfo", "UNKNOWN", "GetCategoryNumAchievements", "GetStatistic", "GetAchievementInfo", "CurrencyTransferMenu", "CurrencyTransferMenuMixin", "BackpackTokenFrame", "GetNumWatchedTokens", "TOO_MANY_WATCHED_TOKENS", "GameTooltip_AddNormalLine", "GameTooltip_AddErrorLine", "CURRENCY_TRANSFER_LOSS", "ACCOUNT_LEVEL_CURRENCY", "ACCOUNT_TRANSFERRABLE_CURRENCY", "HandleModifiedItemClick", "RETRIEVING_DATA", "CURRENCY_TRANSFER_TOGGLE_BUTTON_LABEL", "TOKEN_DETAIL_SELECT_PROMPT", "CURRENCY_DETAIL_TOTAL_CAP_LABEL", "CURRENCY_DETAIL_WEEKLY_CAP_LABEL", "CURRENCY_TRANSFER_DISABLED_MAX_QUANTITY", "CURRENCY_TRANSFER_DISABLED_NO_VALID_SOURCES", "CURRENCY_TRANSFER_DISABLED_UNMET_REQUIREMENTS", "CURRENCY_TRANSFER_IN_PROGRESS", "ERR_CURRENCY_TRANSFER_DISABLED", "C_SkillInfo", "UnitDefenseSkill", "GetGlancingBlowChance", "GetGlancingBlowPenalty", "SKILL_DETAIL_SELECT_PROMPT", "WEAPON_SKILL_DETAIL_SAME_LEVEL_HEADER", "WEAPON_SKILL_DETAIL_SAME_LEVEL_RANGED", "WEAPON_SKILL_DETAIL_SAME_LEVEL", "WEAPON_SKILL_DETAIL_BOSS_HEADER", "WEAPON_SKILL_DETAIL_BOSS_RANGED", "WEAPON_SKILL_DETAIL_BOSS", "EmbeddedItemTooltip", "EmbeddedItemTooltip_Hide", "ReputationUtil", "GameTooltip_AddBlankLineToTooltip", "GameTooltip_AddHighlightLine", "HIGHLIGHT_FONT_COLOR", "C_MajorFactions", "BLUE_FONT_COLOR", "RENOWN_LEVEL_LABEL", "MAX_REPUTATION_REACTION", "GetText", "UnitSex", "BreakUpLargeNumbers", "UnitPVPName", "CharacterFrame", "C_GameRules", "G_GameMenuFrameContextKey", "AddonList", "AddonList_Update", "C_AddOnProfiler", "AddOnUtil", "AddOnPerformance", "CreateAtlasMarkup", "CreateSimpleTextureMarkup", "UpdateAddOnMemoryUsage", "GetAddOnMemoryUsage", "g_addonCategoriesCollapsed", "TimeManager_LoadUI", "StopwatchFrame", "TimeManager_ToggleTimeFormat", "TimeManager_ToggleLocalTime", "TimeManager_StartCheckingAlarm", "TimeManagerAlarmEnabledButton_OnClick", "Stopwatch_Toggle", "GameTime_GetFormattedTime", "GameTime_GetLocalTime", "GameTime_GetGameTime", "TimeManager_IsAlarmFiring", "TimeManager_TurnOffAlarm", "ToggleTimeManager",
	"ChatEdit_InsertLink", "ChatFrame1", "ChatTypeInfo", "CLASS_ICON_TCOORDS", "ClearCursor",
	"ClearItemButtonOverlay", "ClearOverrideBindings", "ClickTradeButton", "CloseAllBags",
	"ComboFrame", "CompactRaidFrameContainer", "CompactUnitFrame_SetUnit", "CompleteLFGRoleCheck",
	"CompleteQuest", "ConfirmAcceptQuest", "ConfirmLootRoll", "ConfirmLootSlot", "Constants",
	"ContainerFrameCombinedBags", "CooldownFrame_Set", "CopyTable", "CreateColor", "CreateFont",
	"CreateFrame", "CreateFromMixins", "CreateMacro", "CreateVector2D", "CursorHasItem",
	"CurveConstants", "CUSTOM_CLASS_COLORS", "date", "DECLINE", "DEFAULT_CHAT_FRAME",
	"DeleteCursorItem", "DeleteMacro", "EditModeManagerFrame", "Enum", "ERR_CHAT_PLAYER_NOT_FOUND_S",
	"ERR_INV_FULL", "EventRegistry", "FACTION_BAR_COLORS", "FAILED", "FindBaseSpellByID",
	"FocusFrame", "GameMenuFrame", "GameTime_GetTime", "GameTooltip", "GameTooltip_Hide",
	"GameTooltip_SetDefaultAnchor", "GameTooltip_SetTitle", "GameTooltipTextLeft1", "GetActionInfo",
	"GetActiveQuestID", "GetActiveTitle", "GetAvailableQuestInfo", "GetBinding", "GetBindingAction",
	"GetBindingKey", "GetBuildInfo", "GetComboPoints", "GetCorpseRecoveryDelay",
	"GetCurrentBindingSet", "GetCursorInfo", "GetCursorPosition", "geterrorhandler", "GetFramerate",
	"GetGuildBankMoney", "GetGuildBankWithdrawMoney", "GetInboxItem", "GetInboxItemLink",
	"GetInboxNumItems", "GetInstanceInfo", "GetInventoryItemCount", "GetInventoryItemDurability",
	"GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture", "GetInventorySlotInfo",
	"GetKeyRingSize", "GetLFGRoles", "GetLocale", "GetLootMethod", "GetLootSlotInfo", "GetMacroInfo",
	"GetMaxPlayerLevel", "UiMapPoint", "GetQuestLogRewardXP", "GetQuestLogRewardMoney", "GetMoneyString", "GetMinimapShape", "GetMinimapZoneText", "GetModifiedClick", "GetMoney",
	"GetMouseFoci", "GetNetStats", "GetNormalizedRealmName", "GetNumActiveQuests",
	"GetNumAvailableQuests", "GetNumBindings", "GetNumGroupMembers", "GetNumLootItems",
	"GetNumMacros", "GetNumQuestChoices", "GetNumRoutes", "GetNumShapeshiftForms",
	"GetNumTrainerServices", "GetPetActionCooldown", "GetPhysicalScreenSize", "GetPlayerFacing", "GetQuestDifficultyColor",
	"GetQuestID", "GetQuestMoneyToGet", "GetQuestReward", "GetRaidTargetIndex", "GetRealmName",
	"GetRepairAllCost", "GetServerTime", "GetShapeshiftFormCooldown", "GetShapeshiftFormInfo",
	"GetStringFromModifiers", "GetTaxiMapID", "GetTime", "GetTradePlayerItemInfo",
	"GetTradePlayerItemLink", "GetTradeTargetItemInfo", "GetTrainerServiceCost",
	"GetTrainerServiceInfo", "GetTrainerServiceSkillReq", "GetTrainerServiceTypeFilter",
	"GetUnitName", "GetXPExhaustion", "HaploBoxPartyFrame", "HaploBoxSettings", "HasNoReleaseAura",
	"HideUIPanel", "hooksecurefunc", "InCombatLockdown",
	"INTERRUPTED", "IsAltKeyDown", "IsBagOpen", "IsControlKeyDown", "IsEncounterSuppressingRelease",
	"IsFalling", "IsIndoors", "IsInGroup", "IsInInstance", "IsInRaid", "IsModifiedClick",
	"IsOutOfBounds", "IsQuestCompletable", "IsResting",
	"issecretvalue", "IsShiftKeyDown", "IsXPUserDisabled", "ITEM_QUALITY_COLORS", "ItemRefTooltip",
	"KeybindFrames_InQuickKeybindMode", "KEYRING", "LE_PARTY_CATEGORY_INSTANCE", "LEAVE_VEHICLE",
	"LibStub", "LootFrame", "LootSlot", "MapCanvasDataProviderMixin", "MAX_ACCOUNT_MACROS",
	"MAX_CHARACTER_MACROS", "MicroMenu", "Minimap", "MinimapCluster", "Mixin",
	"NameUtil", "NO", "NORMAL_FONT_COLOR", "NUM_BAG_SLOTS", "NUM_CONTAINER_FRAMES", "NumTaxiNodes",
	"ObjectiveTrackerFrame", "OpenAllBags", "PartyFrame", "PickupAction", "PickupBagFromSlot",
	"PickupMacro", "PickupPetAction", "PlaceAction", "PlayerCanTeleport", "PlayerCastingBarFrame",
	"PlayerSpellsFrame", "PlayerSpellsFrame_LoadUI", "PlayerSpellsUtil", "PlaySound", "PlaySoundFile",
	"PowerBarColor", "PutItemInBag", "PutKeyInKeyRing", "QuestFlagsPVP", "QuestFrame",
	"QuestGetAutoAccept", "QuestIsFromAdventureMap", "QuestLogPushQuest",
	"QuestMapFrame_OpenToQuestDetails", "QuickKeybindButtonTemplateMixin",
	"QuickKeybindFrame", "RAID_CLASS_COLORS", "RaidNotice_AddMessage", "RaidWarningFrame",
	"RegisterStateDriver", "RegisterUnitWatch", "ReloadUI", "RepairAllItems", "RepopMe",
	"RetrieveCorpse", "RolePollPopup", "SaveBindings", "SecureHandlerSetFrameRef",
	"SecureHandlerWrapScript", "SelectActiveQuest", "SelectAvailableQuest", "SELECTED_CHAT_FRAME",
	"SetBinding", "SetItemButtonCount", "SetItemButtonDesaturated", "SetItemButtonQuality",
	"SetLFGRoles", "SetLootMethod", "SetOverrideBinding", "SetOverrideBindingClick", "SetItemButtonTextureVertexColor", "SetItemButtonNormalTextureVertexColor", "SetItemButtonTexture", "GetInventoryItemBroken", "GetInventoryItemEquippedUnusable", "GetInventoryItemCooldown", "UnitHasRelicSlot", "GetInventoryItemQuality", "IsInventoryItemLocked", "PickupInventoryItem", "C_PaperDollInfo", "AutoEquipCursorItem", "UnitUsesAmmo", "SocketInventoryItem", "C_Secrets", "PaperDollStatTooltip",
	"PAPERDOLL_STATCATEGORIES", "PAPERDOLL_STATINFO", "STAT_CATEGORY_RESISTANCE", "UnitResistance", "STAT_FORMAT",
	"PaperDollFrame_FormatBonusValue", "PaperDollFrame_SetResistanceTooltips", "GetKnownTitles", "PLAYER_TITLE_NONE",
	"GetCurrentTitle", "GetNumTitles", "IsTitleKnown", "SetCurrentTitle", "PAPERDOLL_SIDEBARTAB_TITLES", "PAPERDOLL_SIDEBARTAB_STATS", "PAPERDOLL_SIDEBARTAB_EQUIPMENTMANAGER",
	"GetUIPanel", "C_ItemSocketInfo", "GameEvent",
	"MOUNTS", "MOUNT", "UNWRAP", "BINDING_NAME_DISMOUNT", "TOTAL_MOUNTS", "GRAY_FONT_COLOR", "GREEN_FONT_COLOR",
	"MacroFrame", "MOUNT_JOURNAL_STEADY_FLIGHT_ONLY", "NEW_CAPS", "MOUNT_UNWRAP_TOOLTIP", "MOUNT_SUMMON_TOOLTIP",
	"ERR_NO_RIDING_SKILL", "COLLECTIONS", "CollectionsJournal",
	"BATTLE_PET_UNFAVORITE", "BATTLE_PET_FAVORITE", "COLLECTED", "NOT_COLLECTED", "MOUNT_JOURNAL_FILTER_UNUSABLE",
	"LE_MOUNT_JOURNAL_FILTER_COLLECTED", "LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED", "LE_MOUNT_JOURNAL_FILTER_UNUSABLE",
	"MOUNT_JOURNAL_FILTER_TYPE", "CHECK_ALL", "UNCHECK_ALL", "SOURCES", "MountJournal", "FILTER",
	"PET_JOURNAL", "GetClassicExpansionLevel", "LE_EXPANSION_MISTS_OF_PANDARIA", "PET_DISMISS", "BATTLE_PET_SUMMON",
	"BATTLE_PETS_TOTAL_PETS", "LE_PET_JOURNAL_FILTER_COLLECTED", "LE_PET_JOURNAL_FILTER_NOT_COLLECTED",
	"BATTLE_PET_NOT_TRADABLE", "ITEM_UNIQUE", "PetJournal", "BATTLE_PETS_UNWRAP_TOOLTIP", "BATTLE_PETS_SUMMON_TOOLTIP",
	"PET_JOURNAL_CARD_NAME_DEFAULT", "C_ToyBox", "C_ToyBoxInfo", "TOTAL_TOYS", "GetNumExpansions",
	"PET_JOURNAL_FILTER_USABLE_ONLY", "EXPANSION_FILTER_TEXT", "ToyBox", "TOY_BOX", "PlayerHasToy",
	"C_ClassTalents", "GetNumSpecGroups", "PlayerUtil",
	"YELLOW_FONT_COLOR", "DISABLED_FONT_COLOR", "TALENTS", "UNSPENT_POINTS", "TALENT_BUTTON_TOOLTIP_RANK_FORMAT", "TALENT_BUTTON_TOOLTIP_NEXT_RANK", "TALENT_FRAME_GATE_TOOLTIP_FORMAT",
	"GetLootSlotType",
	"TEXTURE_ITEM_QUEST_BORDER",
	"GetLootSlotLink",
	"CursorUpdate",
	"IsFishingLoot",
	"CloseLoot",
	"REPAIR_ALL_ITEMS",
	"GUILDBANK_REPAIR",
	"GUILDBANK_REPAIR_PERSONAL",
	"GUILDBANK_REPAIR_INSUFFICIENT_FUNDS",
	"InRepairMode",
	"MAX_MERCHANT_CURRENCIES",
	"GetNumSpecializations",
	"LE_LOOT_FILTER_SPEC1",
	"LE_LOOT_FILTER_CLASS",
	"LE_LOOT_FILTER_BOE",
	"LE_LOOT_FILTER_ALL",
	"ITEM_BIND_ON_EQUIP",
	"ALL",
	"GetMerchantFilter",
	"SELL_ALL_JUNK_ITEMS_POPUP",
	"SetMerchantFilter",
	"REPAIR_AN_ITEM",
	"HideRepairCursor",
	"ShowRepairCursor",
	"SELL_ALL_JUNK_ITEMS",
	"TSM_API",
	"ResetSetMerchantFilter",
	"C_MerchantFrame", "GetMerchantItemLink", "GetMerchantItemCostInfo", "MAX_ITEM_COST", "GetMerchantItemCostItem", "GetMerchantItemMaxStack", "CONFIRM_HIGH_COST_ITEM", "LIMITED_CURRENCY_PURCHASE_FINAL", "LIMITED_CURRENCY_PURCHASE", "NORMAL_FONT_COLOR_CODE", "FONT_COLOR_CODE_CLOSE", "MERCHANT_HIGH_PRICE_COST", "CURRENCY_QUANTITY_TEMPLATE", "ITEM_QUANTITY_TEMPLATE", "LIST_DELIMITER", "CONFIRM_PURCHASE_NONREFUNDABLE_ITEM", "CONFIRM_PURCHASE_TOKEN_ITEM", "BuyMerchantItem", "StackSplitFrame", "StackSplitCancelButton_OnClick", "GetBuybackItemLink", "BuybackItem", "PickupMerchantItem", "ShowInspectCursor", "ShowBuybackSellCursor", "ResetCursor", "CanAffordMerchantItem", "SetCursor", "GetMerchantNumItems", "CurrencyContainerUtil", "SetItemButtonStock", "TEXTURE_ITEM_QUEST_BANG", "GetMerchantItemID", "C_Heirloom", "GetBuybackItemInfo", "MERCHANT_ITEMS_PER_PAGE", "BUYBACK_ITEMS_PER_PAGE", "MERCHANT_PAGE_NUMBER", "GetNumBuybackItems", "MERCHANT_BUYBACK", "MERCHANT", "BUYBACK", "CloseMerchant",
	"GameTooltip_ShowCompareItem", "GetQuestItemLink", "CURRENT_QUESTS", "IsActiveQuestTrivial", "AVAILABLE_QUESTS", "GetAvailableTitle", "GetQuestItemInfoLootType", "C_QuestOffer", "GetQuestItemInfo", "REWARD_FOLLOWER", "REWARD_COMPANION", "REWARD_TRADESKILL_SPELL", "REWARD_ABILITY", "REWARD_AURA", "REWARD_SPELL", "REWARD_UNLOCK", "REWARD_QUESTLINE_UNLOCK", "REWARD_QUESTLINE_REWARD", "REWARD_QUESTLINE_UNLOCK_PART", "REWARD_POSSIBLE_QUEST_REWARD", "IsCharacterNewlyBoosted", "C_Garrison", "GetNumQuestRewards", "GetRewardMoney", "GetRewardXP", "GetRewardSkillPoints", "GetRewardArtifactXP", "GetRewardHonor", "GetRewardTitle", "ARTIFACT_POWER", "REWARD_ITEMS_ONLY", "REWARD_CHOOSE", "REWARD_CHOICES", "REWARD_TITLE", "REWARD_ITEMS", "EXPERIENCE_COLON", "BONUS_SKILLPOINTS", "QUEST_REPUTATION_REWARD_TITLE", "WAR_MODE_BONUS", "PLUS_PERCENT_FORMAT", "HONOR", "QUEST_OBJECTIVES", "GetObjectiveText", "GetSuggestedGroupSize", "QUEST_SUGGESTED_GROUP_NUM", "GetNumQuestItems", "IsQuestItemHidden", "GetNumQuestCurrencies", "TURN_IN_ITEMS", "REQUIRED_MONEY", "CONFIRM_ACCEPT_PVP_QUEST", "DeclineQuest", "AcknowledgeAutoAcceptQuest", "QuestChooseRewardError", "CONFIRM_COMPLETE_EXPENSIVE_QUEST", "COMPLETE_QUEST", "CONTINUE", "QuestObjectiveTracker", "PlayAutoAcceptQuestSound",
	"C_QuestInfoSystem", "bit", "QUEST_PREPEND", "PLAY_MOVIE_PREPEND", "GOSSIP_OPTION_PREPEND", "PURE_RED_COLOR", "FACTION_ORANGE_COLOR", "FACTION_YELLOW_COLOR", "FACTION_GREEN_COLOR", "IGNORED_QUEST_DISPLAY", "TRIVIAL_QUEST_DISPLAY", "NORMAL_QUEST_DISPLAY", "GetGreetingText", "GetTitleText", "GetQuestText", "GetProgressText", "GetRewardText", "GOODBYE", "CustomGossipFrameManager", "GossipFrame", "CloseQuest",
	"PARENS_TEMPLATE", "TRAINER_REQ_LEVEL", "TRAINER_REQ_LEVEL_RED", "TRAINER_REQ_SKILL_RANK", "TRAINER_REQ_SKILL_RANK_RED", "GetTrainerServiceNumAbilityReq", "GetTrainerServiceAbilityReq", "TRAINER_REQ_ABILITY", "TRAINER_REQ_ABILITY_RED", "ITEM_SPELL_KNOWN", "REQUIRES_LABEL", "PLAYER_LIST_DELIMITER", "TRAINING_POINTS_ABBREV", "GetProfessions", "GetTrainerServiceStepIndex", "SelectTrainerService", "DARKYELLOW_FONT_COLOR", "IsTradeskillTrainer", "PROFESSION_CONFIRMATION2", "PROFESSION_CONFIRMATION1", "GetTrainerServiceSkillLine", "GetTrainerSelectionIndex", "SetTrainerServiceTypeFilter", "AVAILABLE", "UNAVAILABLE", "USED", "FILTERS", "CATEGORIZE", "TRAINING_POINTS", "GetTrainerTradeskillRankValues", "TRADESKILL_RANK_WITH_MODIFIER", "TRADESKILL_RANK", "SETTINGS", "TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS", "TRAIN", "CloseTrainer", "RegisterPlayerInteraction",
	"strcmputf8i", "TALENT_FRAME_SEARCH_PREVIEW_OVERFLOW_FORMAT", "TALENT_FRAME_SEARCH_NOT_ON_ACTIONBAR", "CLASS_TALENT_SEARCH_OPTION_HIDE_PASSIVES", "CLASS_TALENT_SEARCH_OPTION_SHOW_RANKS", "DUAL_SPEC_PRIMARY", "DUAL_SPEC_SECONDARY", "TALENT_SPEC_LOCKED", "TALENT_SPEC_ACTIVE",
	"TALENT_BUTTON_TOOLTIP_PURCHASE_INSTRUCTIONS", "TALENT_BUTTON_TOOLTIP_REFUND_INSTRUCTIONS", "TALENT_BUTTON_TOOLTIP_REFUND_INVALID_CONDITIONS_ERROR", "TALENT_BUTTON_TOOLTIP_REFUND_INVALID_LINKS_ERROR", "GENERIC_TRAIT_FRAME_EDGE_REQUIREMENTS_BUTTON_TOOLTIP", "TALENT_FRAME_CONFIG_OPERATION_TOO_FAST", "GENERIC_TRAIT_FRAME_INTERNAL_ERROR", "TALENT_FRAME_REFUND_INVALID_ERROR", "TALENT_FRAME_RESET_BUTTON_DROPDOWN_TITLE", "TALENT_FRAME_RESET_BUTTON_DROPDOWN_LEFT", "TALENT_FRAME_RESET_BUTTON_DROPDOWN_RIGHT", "TALENT_FRAME_RESET_BUTTON_DROPDOWN_ALL", "TALENT_FRAME_APPLY_BUTTON_TEXT", "TALENT_FRAME_DISCARD_CHANGES_BUTTON_TOOLTIP", "TALENT_FRAME_RESET",
	"GetInspectHonorData", "HONOR_LIFETIME", "HONOR_TODAY", "INSPECT_GUILD_FACTION", "INSPECT_GUILD_NUM_MEMBERS",
	"SetDoubleGuildTabardTextures", "HONORABLE_KILLS",
	"InspectFrame", "UnitEffectiveLevel", "C_SpecializationInfo", "GetSpecializationInfoByID", "EFFECTIVE_LEVEL_FORMAT",
	"PLAYER_LEVEL", "PLAYER_LEVEL_NO_SPEC", "VIEW_IN_DRESSUP_FRAME", "DressUpItemTransmogInfoList", "C_TransmogCollection",
	"ClearInspectPlayer", "EquipmentManager_EquipSet", "EquipmentManager_GetItemInfoByLocation", "EquipmentManager_UnequipItemInSlot",
	"EquipmentManager_EquipItemByLocation", "EquipmentManager_RunAction", "GetInventoryItemsForSlot", "ITEM_INVENTORY_LOCATION_PLAYER",
	"INVSLOTS_EQUIPABLE_IN_COMBAT", "ERR_CLIENT_LOCKED_OUT", "INVSLOT_AMMO", "EQUIPMENT_MANAGER_PLACE_IN_BAGS",
	"EQUIPMENT_MANAGER_IGNORE_SLOT", "EQUIPMENT_MANAGER_UNIGNORE_SLOT", "CONFIRM_SAVE_EQUIPMENT_SET", "CONFIRM_DELETE_EQUIPMENT_SET", "CONFIRM_OVERWRITE_EQUIPMENT_SET",
	"INVSLOT_FIRST_EQUIPPED", "INVSLOT_LAST_EQUIPPED", "GetLooseMacroIcons", "GetMacroIcons", "GetLooseMacroItemIcons",
	"GetMacroItemIcons", "EQUIPMENT_SETS_CANT_RENAME", "MAX_EQUIPMENT_SETS_PER_PLAYER", "EQUIPMENT_SETS_TOO_MANY",
	"RED_FONT_COLOR", "OKAY", "SetPortraitTexture",
	"SetRaidTargetIconTexture", "Settings", "SettingsPanel", "SharedTooltip_SetBackdropStyle",
	"ShowUIPanel", "SlashCmdList", "SOUNDKIT", "SpellIsTargeting", "SpellStopTargeting",
	"STANDARD_TEXT_FONT", "StaticPopup_FindVisible", "StaticPopup_ForEachShownDialog", "StaticPopup_Hide", "StaticPopup_Show", "BANK_BAG", "BANK_BAG_PURCHASE",
	"StaticPopup_Visible", "StatusTrackingBarManager", "StaticPopupSpecial_Hide", "strsplit", "TakeTaxiNode", "TargetFrame",
	"TAXI_CANCEL", "TAXI_CANCEL_DESCRIPTION", "TaxiGetNodeSlot", "TaxiNodeGetType", "TaxiNodeName",
	"TaxiRequestEarlyLanding", "time", "TimeManager_Toggle", "ToggleAllBags", "ToggleBag",
	"TooltipDataProcessor", "TradeFrame", "UIErrorsFrame", "UIParent",
	"UISpecialFrames", "UnitAffectingCombat", "UnitBuff", "UnitCastingDuration", "UnitCastingInfo",
	"UnitChannelDuration", "UnitChannelInfo", "UnitClass", "UnitClassification", "UnitDebuff",
	"UnitDetailedThreatSituation", "UnitExists", "UnitFactionGroup", "UnitGetIncomingHeals",
	"UnitGroupRolesAssigned", "UnitGUID", "UnitHealth", "UnitHealthMax", "UnitHealthMissing",
	"UnitHealthPercent", "UnitInParty", "UnitInRaid", "UnitInRange", "UnitIsConnected", "UnitIsDead",
	"UnitIsDeadOrGhost", "UnitIsGhost", "UnitIsGroupLeader", "UnitIsOtherPlayersPet", "UnitIsPlayer",
	"UnitIsUnit", "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPopup_OpenMenu", "UnitPower",
	"UnitPowerMax", "UnitPowerPercent", "UnitPowerType", "UnitRace",
	"UnitReaction", "UnitSetRole", "UnitThreatSituation", "UnitXP", "UnitXPMax", "UNKNOWNOBJECT",
	"UnregisterStateDriver", "UnregisterUnitWatch", "UpdateUIPanelPositions", "VehicleExit",
	"wipe", "WorldFrame", "WorldMapFrame", "WOW_PROJECT_CAMELOT", "WOW_PROJECT_ID",
	"YES",
}

files["ActionBars.lua"] = { globals = { "SlashCmdList.HAPLOBOXKB", "SLASH_HAPLOBOXKB1" } }
files["Chat.lua"] = { globals = { "HaploBoxCharDB.chatHistory" } }
files["Guide.lua"] = { globals = { "HaploBoxCharDB.guidePoint", "HaploBoxCharDB.guideQuest", "HaploBoxCharDB.guideSkips" } }
files["ClickBind.lua"] = { globals = { "HaploBoxCharDB.clickBindHint" } }
files["ClickCast.lua"] = { globals = { "ClickCastFrames", "HaploBoxCharDB.clickBindings" } }
files["Core.lua"] = { globals = { "HaploBoxDB", "HaploBoxTeam", "HaploBoxCharDB", "HaploBoxTeam.leader", "SlashCmdList.HAPLOBOX", "SLASH_HAPLOBOX1", "SLASH_HAPLOBOX2", "BINDING_HEADER_HAPLOBOX", "BINDING_NAME_HAPLOBOX_ACCEPT", "BINDING_NAME_HAPLOBOX_CHEAPEST", "BINDING_NAME_HAPLOBOX_GATHER_MAP", "BINDING_NAME_HAPLOBOX_CHARACTER", "BINDING_NAME_HAPLOBOX_LEAD", "BINDING_NAME_HAPLOBOX_MAIN_VIEW", "BINDING_NAME_HAPLOBOX_ROLE_DPS", "BINDING_NAME_HAPLOBOX_ROLE_HEALER", "BINDING_NAME_HAPLOBOX_ROLE_TANK", "BINDING_NAME_HAPLOBOX_TAKE_LEAD", "BINDING_NAME_HAPLOBOX_TARGET_LEADER", "BINDING_NAME_HAPLOBOX_UNLOCK", "BINDING_NAME_HAPLOBOX_VIEW" } }
files["Flights.lua"] = { globals = { "HaploBoxDB.flightBase" } }
files["Items.lua"] = { globals = { "HaploBoxItems" } }
files["Lead.lua"] = { globals = { "HaploBoxTeam.leaderEpoch", "HaploBoxTeam.leaderEpochName" } }
files["Loadout.lua"] = { globals = { "HaploBoxCharDB.loadoutBackup" } }
files["Minimap.lua"] = { globals = { "GetMinimapShape" } }
files["QuestPins.lua"] = { globals = { "HaploBoxQuestMapPinMixin" } }
files["Team.lua"] = { globals = { "HaploBoxTeam.roles", "HaploBoxTeam.order", "HaploBoxTeam.sentWire" } }
files["Training.lua"] = { globals = { "HaploBoxCharDB.trainers" } }
files["UnitKit.lua"] = { globals = { "ClickCastFrames" } }
-- the tests: the stubs set the game's API as globals that every test file reads, so the
-- global checks are off there; every other check applies
files["tests"] = { ignore = { "11", "12", "13", "14" } }
