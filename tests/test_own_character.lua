-- Own windows: the character window as HaploBox's window, its reputation tab first.

-- The game's character window (Camelot): a UI panel whose page is activeSubframe, switched by
-- ShowSubFrame; ToggleCharacter as the game's. calls: the stock opener's calls.
local calls
local function characterFrame()
	calls = {}
	local f = CreateFrame("Frame", "CharacterFrame", UIParent)
	f.shown = false
	PaperDollFrame = CreateFrame("Frame", "PaperDollFrame", f)
	ReputationFrame = CreateFrame("Frame", "ReputationFrame", f)
	SkillsFrame = CreateFrame("Frame", "SkillsFrame", f)
	TokenFrame = CreateFrame("Frame", "TokenFrame", f)
	PVPRankFrame = CreateFrame("Frame", "PVPRankFrame", f)
	StatisticsFrame = CreateFrame("Frame", "StatisticsFrame", f)
	function f:ShowSubFrame(name) self.activeSubframe = name end
	-- W.touched: every opening or closing of the game's window, ours or the game's own
	W.touched = 0
	function ShowUIPanel(p) if p == f then W.touched = W.touched + 1 end p:Show() end
	function HideUIPanel(p)
		if p == f then W.touched = W.touched + 1 end
		if not W.combat and not (p == f and W.panelStays) then p:Hide() end
	end
	W.ruleOff = false
	Enum.GameRule = { CharacterPanelDisabled = 7 }
	C_GameRules = { IsGameRuleActive = function() return W.ruleOff end }
	function ToggleCharacter(tab, onlyShow)
		calls[#calls + 1] = tab
		W.touched = W.touched + 1
		if C_GameRules.IsGameRuleActive(Enum.GameRule.CharacterPanelDisabled) then return end
		if f:IsShown() then
			if f.activeSubframe == tab then
				if not onlyShow then HideUIPanel(f) end
			else
				f:ShowSubFrame(tab)
			end
		else
			f:ShowSubFrame(tab)
			ShowUIPanel(f)
		end
	end
end

-- The game's faction list: headers fold the factions under them (GetFactionDataByIndex sees
-- only what is unfolded, as the game's list does).
local ALL, tips
local selected, watched, actions
local function reputation()
	ALL = {
		{ name = "Classic", isHeader = true, factionID = 1 },
		{ name = "Stormwind", factionID = 72, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500, canToggleAtWar = true, canSetInactive = true },
		{ name = "Alliance Forces", isHeader = true, isChild = true, isHeaderWithRep = true, factionID = 469, reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42999, currentStanding = 42999 },
		{ name = "Ironforge", isChild = true, factionID = 47, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 3000, currentStanding = 1500, atWarWith = true },
		{ name = "Other", isHeader = true, factionID = 2 },
		{ name = "Old Friend", factionID = 900, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 1, currentStanding = 0 },
		{ name = "Cenarion Circle", factionID = 609, reaction = 8, currentReactionThreshold = 0, nextReactionThreshold = 1, currentStanding = 1 },
	}
	selected, watched, actions = 0, 0, {}
	local function visible()
		local out, skipTop, skipSub = {}, false, false
		for _, d in ipairs(ALL) do
			if d.isHeader and not d.isChild then
				out[#out + 1] = d
				skipTop, skipSub = d.isCollapsed, false
			elseif not skipTop then
				if d.isHeader then
					out[#out + 1] = d
					skipSub = d.isCollapsed
				elseif not (d.isChild and skipSub) then
					out[#out + 1] = d
				end
			end
		end
		return out
	end
	local function copy(d)
		local c = {}
		for k, v in pairs(d) do c[k] = v end
		c.isWatched = watched > 0 and visible()[watched] == d
		return c
	end
	C_Reputation = {
		GetNumFactions = function() return #visible() end,
		GetFactionDataByIndex = function(i) local d = visible()[i] return d and copy(d) end,
		GetSelectedFaction = function() return selected end,
		SetSelectedFaction = function(i) selected = i end,
		ExpandFactionHeader = function(i) visible()[i].isCollapsed = false end,
		CollapseFactionHeader = function(i) visible()[i].isCollapsed = true end,
		ToggleFactionAtWar = function(i) local d = visible()[i] d.atWarWith = not d.atWarWith end,
		IsFactionActive = function(i) return not visible()[i].inactive end,
		SetFactionActive = function(i, on) actions[#actions + 1] = "active " .. tostring(on) visible()[i].inactive = not on end,
		SetWatchedFactionByIndex = function(i) watched = i end,
		IsAccountWideReputation = function(id) return id == 469 end,
		IsMajorFaction = function() return false end,
		IsFactionParagonForCurrentPlayer = function(id) return id == 609 end,
		GetFactionParagonInfo = function() return 12500, 10000, 1, true, false end,
	}
	C_GossipInfo = { GetFriendshipReputation = function(id)
		if id ~= 900 then return { friendshipFactionID = 0 } end
		return { friendshipFactionID = 900, name = "Old Friend", text = "A friend of old.", reaction = "Buddy", reactionThreshold = 8400, nextThreshold = 12600, standing = 9400 }
	end }
	C_MajorFactions = {}
	FACTION_BAR_COLORS = { [4] = { r = 1, g = 1, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
	MAX_REPUTATION_REACTION = 8
	function GetText(name) return ({ FACTION_STANDING_LABEL4 = "Neutral", FACTION_STANDING_LABEL5 = "Friendly", FACTION_STANDING_LABEL8 = "Exalted" })[name] end
	function UnitSex() return 2 end
	function BreakUpLargeNumbers(n) return tostring(n) end
	function UnitPVPName() return "Tester" end
	C_GossipInfo.GetFriendshipReputationRanks = function() return { currentLevel = 3, maxLevel = 6 } end
	HIGHLIGHT_FONT_COLOR = {}
	tips = {}
	local function tip(name)
		local t = { lines = {} }
		function t:SetOwner(owner) self.owner = owner end
		function t:Show() self.shown = true tips[name] = self end
		function t:Hide() self.shown = false end
		function t:IsOwned(f) return self.owner == f and self.shown == true end
		function t:SetText(s) self.text = s end
		function t:AddLine(s) self.lines[#self.lines + 1] = s end
		return t
	end
	GameTooltip, EmbeddedItemTooltip = tip("game"), tip("embedded")
	function GameTooltip_SetTitle(t, s) t.lines[#t.lines + 1] = s end
	function GameTooltip_AddBlankLineToTooltip(t) t.lines[#t.lines + 1] = "" end
	function GameTooltip_AddHighlightLine(t, s) t.lines[#t.lines + 1] = s end
	function GameTooltip_SetDefaultAnchor() end
	function EmbeddedItemTooltip_Hide() end
	ReputationUtil = {
		TryAppendAccountReputationLineToTooltip = function(t, id) if C_Reputation.IsAccountWideReputation(id) then t.lines[#t.lines + 1] = "account" end end,
		AddParagonRewardsToTooltip = function(t, id) t.lines[#t.lines + 1] = "paragon " .. id end,
	}
end

-- The game's skill lines (Camelot): class skills hidden, a weapon, defense with a modifier
local SKILLS, skillSel
local function skillInfo()
	SKILLS = {
		{ name = "Class Skills", isHeader = true, skillID = 7, parentSkillLineID = 0 },
		{ name = "Holy", skillID = 594, skillLineCategoryID = 7, parentSkillLineID = 0, rank = 1, maxRank = 1, modifier = 0 },
		{ name = "Weapon Skills", isHeader = true, skillID = 6, parentSkillLineID = 0 },
		{ name = "Swords", skillID = 43, skillLineCategoryID = 6, parentSkillLineID = 0, rank = 290, maxRank = 300, modifier = 5, description = "Swords." },
		{ name = "Bows", skillID = 45, skillLineCategoryID = 6, parentSkillLineID = 0, rank = 300, maxRank = 300, modifier = 0 },
		{ name = "Defense", skillID = 95, skillLineCategoryID = 6, parentSkillLineID = 0, rank = 280, maxRank = 300, modifier = 0 },
		{ name = "Swords spec", skillID = 999, skillLineCategoryID = 6, parentSkillLineID = 43, rank = 1, maxRank = 1, modifier = 0 },
	}
	skillSel = 0
	local function visible()
		local out, skip = {}, false
		for _, s in ipairs(SKILLS) do
			if s.isHeader then out[#out + 1] = s skip = s.isCollapsed
			elseif not skip then out[#out + 1] = s end
		end
		return out
	end
	C_SkillInfo = {
		GetNumSkillLines = function() return #visible() end,
		GetSkillLineInfo = function(i) local s = visible()[i] if not s then return nil end local c = {} for k, v in pairs(s) do c[k] = v end return c end,
		GetSelectedSkill = function() return skillSel end,
		SetSelectedSkill = function(i) skillSel = i end,
		ExpandSkillHeader = function(i) visible()[i].isCollapsed = false end,
		CollapseSkillHeader = function(i) visible()[i].isCollapsed = true end,
	}
	function UnitDefenseSkill() return 280, 12 end
	function GetGlancingBlowChance() return 0.4 end
	function GetGlancingBlowPenalty() return 0.15 end
	BLUE_FONT_COLOR = { r = 0, g = 0.4, b = 1 }
	SKILL_DETAIL_SELECT_PROMPT = "Select a skill"
	WEAPON_SKILL_DETAIL_SAME_LEVEL_HEADER, WEAPON_SKILL_DETAIL_BOSS_HEADER = "Same level", "Boss"
	WEAPON_SKILL_DETAIL_SAME_LEVEL = "hit %s crit %s"
	WEAPON_SKILL_DETAIL_SAME_LEVEL_RANGED = "ranged hit %s crit %s"
	WEAPON_SKILL_DETAIL_BOSS = "hit %s crit %s glance %s at %s"
	WEAPON_SKILL_DETAIL_BOSS_RANGED = "ranged hit %s crit %s"
end

-- The game's currency list (Camelot TokenFrame): depth-based headers, the backpack, the
-- transfer menu (a UI panel the game opens for a currency)
local CURS, curCalls, watchedCount
local function currencyInfo()
	CURS = {
		{ name = "Dungeon and Raid", isHeader = true, currencyListDepth = 0, isHeaderExpanded = true },
		{ name = "Badge of Justice", currencyListDepth = 1, currencyID = 42, quantity = 25, maxQuantity = 0, discovered = true, iconFileID = 1 },
		{ name = "Valor", currencyListDepth = 1, currencyID = 1191, quantity = 0, maxQuantity = 3000, canEarnPerWeek = true,
			quantityEarnedThisWeek = 150, maxWeeklyQuantity = 1000, discovered = true, iconFileID = 2, isAccountTransferable = true, transferPercentage = 90 },
		{ name = "Old", isHeader = true, currencyListDepth = 1, isHeaderExpanded = true },
		{ name = "Honor", currencyListDepth = 2, currencyID = 1901, quantity = 7, maxQuantity = 0, discovered = true, iconFileID = 3, isAccountWide = true },
	}
	curCalls, watchedCount = {}, 0
	W.asked, W.needAccount, W.accountReady = 0, nil, nil
	local function visible()
		local out, hide = {}, nil
		for _, c in ipairs(CURS) do
			if not (hide and c.currencyListDepth > hide) then   -- not folded away
				hide = nil
				out[#out + 1] = c
				if c.isHeader and not c.isHeaderExpanded then hide = c.currencyListDepth end
			end
		end
		return out
	end
	local function copy(c) local o = {} for k, v in pairs(c) do o[k] = v end return o end
	C_CurrencyInfo = {
		GetCurrencyListSize = function() return #visible() end,
		GetCurrencyListInfo = function(i) local c = visible()[i] return c and copy(c) end,
		ExpandCurrencyList = function(i, expand) visible()[i].isHeaderExpanded = expand end,
		GetCurrencyListLink = function(i) return "link:" .. visible()[i].name end,
		SetCurrencyBackpack = function(i, on) visible()[i].isShowInBackpack = on watchedCount = watchedCount + (on and 1 or -1) end,
		SetCurrencyUnused = function(i, on) curCalls[#curCalls + 1] = "unused " .. tostring(on) local c = table.remove(CURS, (function() for n, x in ipairs(CURS) do if x == visible()[i] then return n end end end)()) c.isTypeUnused = on table.insert(CURS, c) end,
		GetCurrencyDescription = function(id) return "about " .. id end,
		DoesCurrentFilterRequireAccountCurrencyData = function() return W.needAccount == true end,
		IsAccountCharacterCurrencyDataReady = function() return W.accountReady ~= false end,
		RequestCurrencyDataForAccountCharacters = function() W.asked = (W.asked or 0) + 1 end,
		IsCurrencyTransferInProgress = function() return false end,
		CanTransferCurrency = function(id) return id == 1191, 5 end,
		IsAccountTransferableCurrency = function(id) return id == 1191 end,
	}
	Enum.AccountCurrencyTransferResult = { MaxQuantity = 1, NoValidSourceCharacter = 5, CannotUseCurrency = 2, TransactionInProgress = 3, CurrencyTransferDisabled = 4 }
	CURRENCY_TRANSFER_DISABLED_NO_VALID_SOURCES = "no source"
	BackpackTokenFrame = { GetMaxTokensWatched = function() return 2 end, Update = function() end }
	function GetNumWatchedTokens() return watchedCount end
	TOO_MANY_WATCHED_TOKENS = "max %d"
	UIErrorsFrame = { AddMessage = function(_, m) curCalls[#curCalls + 1] = "error " .. m end }
	W.modified = {}
	function IsModifiedClick(what) return W.modified[what] == true end
	function HandleModifiedItemClick(link) curCalls[#curCalls + 1] = link return true end
	CurrencyTransferMenuMixin = { Event = { CurrencyTransferRequested = "req" } }
	local menu = CreateFrame("Frame", "CurrencyTransferMenu", UIParent)
	menu.shown = false
	function menu:TriggerEvent(_, id) self.id = id ShowUIPanel(self) end
	function menu:GetCurrencyID() return self.id end
	function CharacterFrame:ToggleTokenFrame()
		if C_CurrencyInfo.GetCurrencyListSize() <= 0 then return end
		ToggleCharacter("TokenFrame")
	end
	for _, name in ipairs({ "CURRENCY_TRANSFER_LOSS", "ACCOUNT_LEVEL_CURRENCY", "ACCOUNT_TRANSFERRABLE_CURRENCY", "RETRIEVING_DATA",
		"CURRENCY_TRANSFER_TOGGLE_BUTTON_LABEL", "TOKEN_DETAIL_SELECT_PROMPT" }) do _G[name] = name end
	CURRENCY_TRANSFER_LOSS = "lose %d%%"
	CURRENCY_DETAIL_TOTAL_CAP_LABEL, CURRENCY_DETAIL_WEEKLY_CAP_LABEL = "Total:", "Weekly:"
	function CreateSimpleTextureMarkup(icon) return "[" .. icon .. "]" end
	function GameTooltip_AddNormalLine(t, s) t.lines[#t.lines + 1] = s end
	function GameTooltip_AddErrorLine(t, s) t.lines[#t.lines + 1] = s end
	GameTooltip.SetCurrencyToken = function(self, i) self.lines[#self.lines + 1] = "token " .. i end
end

-- The game's PvP rank (a renown faction) and statistics
local function pvpAndStats()
	W.pvp = { renownLevel = 3, renownReputationEarned = 400, renownLevelThreshold = 1000, maxLevel = 6,
		currentWeekProgressiveMaxLevel = 4, previousWeekProgressiveMaxLevel = 3 }
	C_MajorFactions = {
		GetMajorFactionProgressionInfo = function(id) return id == 2800 and W.pvp or nil end,
		GetTotalReputationForRenownLevel = function(_, level) return level * 1000 end,
		GetRenownRewardsForLevel = function(_, level) return level == 5 and { { icon = 9, description = "A tabard" } } or {} end,
	}
	W.seasonLeft, W.season = 3600, 2
	C_SeasonInfo = { GetTimeUntilCurrentPVPSeasonEnd = function() return W.seasonLeft end }
	function GetCurrentArenaSeason() return W.season end
	W.tickers = {}
	C_Timer.NewTicker = function(_, fn)
		local t = { fn = fn, live = true }
		function t:Cancel() self.live = false end
		W.tickers[#W.tickers + 1] = t
		return t
	end
	SecondsFormatterMixin = { Init = function() end, SetDesiredUnitCount = function() end, SetMinInterval = function() end,
		Format = function(_, s) return s .. "s" end }
	SecondsFormatterConstants, SecondsFormatter = {}, { Abbreviation = {}, Interval = {} }
	SECONDS_PER_DAY = 86400
	Enum.PvPRanks = { Rank_1 = 5 }
	local text = { PVP_RANK_7_1 = "Sergeant" }
	local base = GetText
	function GetText(name, ...) return text[name] or base(name, ...) end
	PVP_RANK_0_NAME, PVP_RANK_DETAIL_UNAVAILABLE = "Unranked", "Unavailable"
	SEASON_ENDS_IN_TIME, EXPANSION_SEASON_NAME = "ends in %s", "%sSeason %d"
	PVP_RANK_NUMBER, PVP_RANK_NUMBER_AND_TITLE, PVP_RANK_CURRENT_PROGRESS = "Rank %d", "Rank %d: %s", "%d / %d"
	PVP_RANK_SEASON_RANKUP_DESCRIPTION = "%d for rank %d"
	PVP_RANK_SEASON_PROGRESS_NO_MAX, PVP_RANK_SEASON_PROGRESS = "earned %d", "earned %d of %d"
	PVP_RANK_WEEKLY_CAP_INCREASE, PVP_RANK_NEXT_REWARD = "cap +%d", "Rank %d reward"
	PVP_RANK_REWARDS_VENDOR_HORDE, PVP_RANK_REWARDS_VENDOR_ALLIANCE = "Horde vendor", "Alliance vendor"
	W.stats = {
		cats = { [1] = 130, [2] = 141, [3] = 131 },
		info = { [130] = { "Character", -1 }, [141] = { "Combat", -1 }, [131] = { "Wealth", 130 } },
		stats = { [130] = { { "5", false, 1001 } }, [131] = { { "0", false, 1002 }, { "9", true, 1003 } }, [141] = { { "12", false, 1004 } } },
		names = { [1001] = "Quests done", [1002] = "Gold looted", [1003] = "Hidden", [1004] = "Kills" },
	}
	function GetStatisticsCategoryList() return W.stats.cats end
	function GetCategoryInfo(id) return W.stats.info[id][1], W.stats.info[id][2] end
	function GetCategoryNumAchievements(id) return #(W.stats.stats[id] or {}) end
	function GetStatistic(id, i) local s = W.stats.stats[id][i] return s[1], s[2], s[3] end
	function GetAchievementInfo(id) return id, W.stats.names[id] end
	UNKNOWN = "Unknown"
end

local function start(on, db)
	characterFrame()
	inventoryGame()
	reputation()
	skillInfo()
	currencyInfo()
	pvpAndStats()
	liveShowHide()
	W.shift, W.combat, W.panelStays = false, false, false
	W.bindings = { TOGGLECHARACTER2 = { "U" }, TOGGLECHARACTER0 = { "C" }, TOGGLECURRENCY = { "K" }, TOGGLECHARACTER4 = { "H" } }
	db = db or {}
	db.modules = { ownwindows = on ~= false }
	if db.owReputation == nil then db.owReputation = on ~= false end
	login(db)
end

local function ours() return HB.Test.OwnWindow("character") end
local function shown(f) return f ~= nil and f:IsShown() end
-- the game's own key handling: a key runs its override (our button, or a command), else its binding
local COMMANDS = {
	TOGGLECHARACTER0 = function() ToggleCharacter("PaperDollFrame") end,
	TOGGLECHARACTER2 = function() ToggleCharacter("ReputationFrame") end,
	TOGGLECHARACTER4 = function() ToggleCharacter("PVPRankFrame") end,
	TOGGLECURRENCY = function() CharacterFrame:ToggleTokenFrame() end,
}
local function press(key)
	local o = W.overrides and W.overrides[key]
	if o and o.button then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) return end
	local command = o and o.command or GetBindingAction(key)
	if COMMANDS[command] then COMMANDS[command]() end
end
local function pressU() press("U") end
-- what our code alone does to the game's window while fn runs
local function touchedBy(fn)
	local before = W.touched
	fn()
	return W.touched - before
end
local function openTab(key)
	if not shown(ours()) then pressU() end
	local b = ours().tabs[key]
	b.scripts.OnClick(b)
end

test("off (the default): the game's character window, no key of ours", function()
	characterFrame()
	reputation()
	login({})
	ToggleCharacter("ReputationFrame")
	eq(shown(CharacterFrame), true, "the game's")
	eq(ours(), nil, "no window of ours")
	eq(W.overrides and W.overrides.U, nil, "U left to the game")
end)

test("the part on with this window off: no key button, no binding call", function()
	characterFrame()
	reputation()
	local cleared = 0
	local clear = ClearOverrideBindings
	ClearOverrideBindings = function(...) cleared = cleared + 1 return clear(...) end
	W.bindings = { TOGGLECHARACTER2 = { "U" } }
	login({ modules = { ownwindows = true }, owClock = true })
	eq(_G.HaploBoxOwnCharacterKeyreputation, nil, "no button made")
	eq(cleared, 0, "no binding call")
	HB.SetOption("owReputation", true)
	eq(W.overrides.U ~= nil, true, "switched on: U bound")
	HB.SetOption("owReputation", false)
	eq(W.overrides.U, nil, "switched off: cleared")
end)

test("on: U opens ours on reputation, U again closes it; C stays the game's; the game's window untouched", function()
	start(true)
	eq(W.overrides.U.button, "HaploBoxOwnCharacterKeyreputation", "U bound to ours, set out of combat")
	eq(W.overrides.C, nil, "C left to the game")
	eq(touchedBy(pressU), 0, "nothing done to the game's window")
	eq(shown(ours()), true, "ours")
	eq(ours().tab, "reputation", "on reputation")
	eq(shown(CharacterFrame), false, "not the game's")
	eq(touchedBy(pressU), 0, "nor when closing ours")
	eq(shown(ours()), false, "U again: closed")
end)

test("the game's window opened by the game stays the game's: ours closes, our keys step aside until it hides", function()
	start(true)
	pressU()
	press("C")
	eq(shown(CharacterFrame), true, "the game's gear page stays")
	eq(shown(ours()), false, "ours closed: one window")
	eq(W.overrides.U, nil, "U is the game's own while its window shows")
	eq(W.overrides["SHIFT-U"], nil, "and so is Shift-U")
	pressU()
	eq(CharacterFrame.activeSubframe, "ReputationFrame", "U switches the game's window, by its own binding")
	eq(shown(ours()), false, "not ours")
	pressU()
	eq(shown(CharacterFrame), false, "U again closes the game's")
	eq(W.overrides.U.button, "HaploBoxOwnCharacterKeyreputation", "the game's hidden: U is ours again")
end)

test("a tab clicked in the game's window stays in the game's window", function()
	start(true, { owSkills = true })
	ToggleCharacter("PaperDollFrame")
	local n = touchedBy(function() CharacterFrame:ShowSubFrame("ReputationFrame") end)
	eq(n, 0, "nothing done to the game's window")
	eq(shown(CharacterFrame), true, "the game's stays")
	eq(shown(ours()), false, "not ours")
end)

test("the game's window opened in combat: a press still bound to ours leaves it be", function()
	start(true)
	W.combat = true
	ToggleCharacter("PaperDollFrame")
	eq(W.overrides.U ~= nil, true, "the override waits for combat's end")
	eq(touchedBy(pressU), 0, "nothing done to the game's window")
	eq(shown(ours()), false, "ours stays closed: one of the two at a time")
	eq(shown(CharacterFrame), true, "the game's left as it is")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.U, nil, "after combat: the game's still shows, U is the game's")
end)

test("in combat U still opens ours when the game's is closed", function()
	start(true)
	W.combat = true
	pressU()
	eq(shown(ours()), true, "ours")
end)

test("the game's own way in during combat stays the game's", function()
	start(true)
	W.combat = true
	ToggleCharacter("ReputationFrame")
	eq(shown(CharacterFrame), true, "the game's")
	eq(shown(ours()), false, "not ours")
end)

test("the game's character panel turned off by its rule: U opens nothing", function()
	start(true)
	W.ruleOff = true
	pressU()
	eq(shown(ours()), false, "not ours")
	eq(shown(CharacterFrame), false, "nor the game's")
end)

test("Shift-U runs the game's binding; a Shift-U of the player's own is left alone", function()
	start(true)
	eq(W.overrides["SHIFT-U"].command, "TOGGLECHARACTER2", "Shift-U: the game's command")
	press("SHIFT-U")
	eq(shown(CharacterFrame), true, "the game's")
	eq(CharacterFrame.activeSubframe, "ReputationFrame", "on reputation")
	eq(shown(ours()), false, "not ours")
	HideUIPanel(CharacterFrame)
	W.bindings.TARGETSELF = { "SHIFT-U" }
	fire("UPDATE_BINDINGS")
	eq(W.overrides["SHIFT-U"], nil, "bound by the player: not taken")
end)

test("switched off in combat: the stale key does nothing until combat ends, then it is the game's again", function()
	start(true)
	W.combat = true
	HB.SetOption("owReputation", false)
	eq(W.overrides.U ~= nil, true, "the override stays until combat ends")
	eq(touchedBy(pressU), 0, "nothing done to the game's window")
	eq(shown(ours()), false, "not ours")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.U, nil, "cleared after combat")
	eq(W.overrides["SHIFT-U"], nil, "Shift-U too")
end)

local function aloneByBinding(setting, tab)
	start(true, { owReputation = false, [setting] = true })
	eq(W.overrides and W.overrides.U, nil, "no key of the game's taken")
	eq(touchedBy(function() HB.OwnWindows.Toggle("character") end), 0, "nothing done to the game's window")
	eq(shown(ours()), true, "ours")
	eq(ours().tab, tab, "on its tab")
	HB.OwnWindows.Toggle("character")
	eq(shown(ours()), false, "again closes it")
end

test("skills alone: HaploBox's own binding opens ours on it, the game's window untouched", function()
	aloneByBinding("owSkills", "skills")
end)

test("statistics alone: HaploBox's own binding opens ours on it, the game's window untouched", function()
	aloneByBinding("owStatistics", "statistics")
end)

test("HaploBox's own binding with the game's window shown, or the game's rule against it: nothing", function()
	start(true, { owReputation = false, owSkills = true })
	press("C")
	eq(touchedBy(function() HB.OwnWindows.Toggle("character") end), 0, "the game's window shown: untouched")
	eq(shown(ours()), false, "and ours not over it")
	eq(shown(CharacterFrame), true, "the game's stays")
	press("C")
	W.ruleOff = true
	HB.OwnWindows.Toggle("character")
	eq(shown(ours()), false, "the game's rule: ours does not open")
end)

test("every character page off: HaploBox's own binding opens nothing", function()
	start(true, { owReputation = false })
	HB.OwnWindows.Toggle("character")
	eq(ours(), nil, "nothing")
end)

test("a switch changed while ours shows: its tab appears or goes at once, and an off tab cannot be chosen", function()
	start(true, { owSkills = true })
	pressU()
	local w = ours()
	local skills = w.tabs.skills
	HB.SetOption("owSkills", false)
	eq(shown(skills), false, "switched off: its tab goes")
	skills.scripts.OnClick(skills)
	eq(w.tab, "reputation", "an off tab is not chosen")
	HB.SetOption("owStatistics", true)
	eq(shown(w.tabs.statistics), true, "switched on: its tab appears")
	eq(w.tabs.statistics.point[2], w.tabs.reputation.point[2] + w.tabs.reputation:GetWidth() + 4, "next to reputation")
	eq(w.tab, "reputation", "still on reputation")
end)

test("the shown tab switched off while ours was closed: the next opening picks a tab that is on", function()
	start(true, { owSkills = true })
	openTab("skills")
	ours():Hide()
	HB.SetOption("owSkills", false)
	pressU()
	eq(ours().tab, "reputation", "on reputation")
	eq(shown(ours().tabPages.skills), false, "the skills page hidden")
end)

test("ours: only the tabs switched on, side by side; no Game window button", function()
	start(true)
	pressU()
	local w = ours()
	eq(w.tabs.character, nil, "no gear tab")
	eq(w.gameButton, nil, "no Game window button")
	eq(shown(w.tabs.reputation), true, "reputation shown")
	eq(shown(w.tabs.skills), false, "skills off: hidden")
	w:Hide()
	HB.SetOption("owSkills", true)
	pressU()
	eq(shown(w.tabs.skills), true, "switched on: shown at the next opening")
	eq(w.tabs.skills.point[2], w.tabs.reputation.point[2] + w.tabs.reputation:GetWidth() + 4, "next to reputation: no gap for the hidden tabs")
	eq(touchedBy(function() openTab("skills") end), 0, "our tab: nothing done to the game's window")
end)

local function page() return ours().tabPages.reputation end
local function rows()
	local out = {}
	for _, item in ipairs(page().list.flat) do out[#out + 1] = string.rep(">", item.depth) .. item.node.data.name end
	return table.concat(out, " ")
end
local function row(name)
	local l = page().list
	l.height = 22 * 20
	l:SetNodes(l.nodes)
	for _, r in ipairs(l.rows) do if r:IsShown() and r.node.data.name == name then return r end end
end

test("the reputation list: headers, a sub-header with its own bar, factions; folded through the game", function()
	start(true)
	pressU()
	eq(rows(), "Classic >Stormwind >Alliance Forces >>Ironforge Other >Old Friend >Cenarion Circle", "the game's tree")
	eq(selected, 2, "the first faction chosen, as the game does")
	local r = row("Classic")
	r.scripts.OnClick(r)
	eq(ALL[1].isCollapsed, true, "folded through the game's header")
	eq(rows(), "Classic Other >Old Friend >Cenarion Circle", "its factions gone")
	r = row("Classic")
	r.fold.scripts.OnClick(r.fold)
	eq(ALL[1].isCollapsed, false, "its fold button unfolds it")
	r = row("Alliance Forces")
	r.scripts.OnClick(r)
	eq(selected, 3, "a sub-header with its own standing: its row chooses it")
	eq(ALL[3].isCollapsed, nil, "and leaves its factions in place")
	r.fold.scripts.OnClick(r.fold)
	eq(ALL[3].isCollapsed, true, "its fold button folds it")
	eq(rows(), "Classic >Stormwind >Alliance Forces Other >Old Friend >Cenarion Circle", "its factions gone")
end)

test("tooltips as the game's: friendship ranks, paragon rewards", function()
	start(true)
	pressU()
	local fr = row("Old Friend")
	fr.scripts.OnEnter(fr)
	eq(table.concat(tips.game.lines, "|"), "Old Friend (3 / 6)||A friend of old.|Buddy (1000 / 4200)", "the friendship tooltip")
	local cc = row("Cenarion Circle")
	cc.scripts.OnEnter(cc)
	eq(tips.embedded.lines[1], "paragon 609", "the game's paragon rewards tooltip")
end)

test("standing bars as the game's: standard, capped, friendship, paragon mark, at war", function()
	start(true)
	pressU()
	local sw = row("Stormwind")
	eq(sw.bar.value, 1500, "standing within the rank")
	eq(sw.bar.text.text, "Friendly", "the rank's name")
	sw.scripts.OnEnter(sw)
	eq(sw.bar.text.text, "1500 / 6000", "the numbers under the mouse")
	local af = row("Alliance Forces")
	eq(af.bar.text.text, "Exalted", "capped: full bar, rank only")
	eq(af.mark.text, " A", "account-wide marked")
	local fr = row("Old Friend")
	eq(fr.bar.text.text, "Buddy", "friendship: its own rank")
	eq(fr.bar.value, 1000, "friendship standing")
	eq(row("Cenarion Circle").mark.text, "P!", "paragon with a reward ready")
	eq(row("Ironforge").name.textColor[2] < 0.5, true, "at war in red")
end)

test("the chosen faction: At war, Inactive and Show as experience bar through the game", function()
	start(true)
	pressU()
	local pane = page().pane
	eq(pane.title.text, "Stormwind  Friendly", "name and standing")
	pane.atWar.scripts.OnClick(pane.atWar)
	eq(ALL[2].atWarWith, true, "at war")
	pane.watch:SetChecked(true)
	pane.watch.scripts.OnClick(pane.watch)
	eq(watched, 2, "watched on the experience bar")
	pane.inactive:SetChecked(true)
	pane.inactive.scripts.OnClick(pane.inactive)
	eq(actions[1], "active false", "made inactive")
	eq(selected, 2, "still chosen")
end)

local function skillPage() return ours().tabPages.skills end
local function skillRows()
	local out = {}
	for _, item in ipairs(skillPage().list.flat) do out[#out + 1] = string.rep(">", item.depth) .. item.node.data.name end
	return table.concat(out, " ")
end
local function skillRow(name)
	local l = skillPage().list
	l.height = 22 * 20
	l:SetNodes(l.nodes)
	for _, r in ipairs(l.rows) do if r:IsShown() and r.node.data.name == name then return r end end
end

test("skills: our skills tab; class skills and sub-lines hidden; the first line chosen", function()
	start(true, { owSkills = true })
	openTab("skills")
	eq(ours().tab, "skills", "ours on skills")
	eq(skillRows(), "Weapon Skills >Swords >Bows >Defense", "the game's list")
	eq(skillSel, 4, "Swords chosen (the game's index of the first shown line)")
	eq(skillRow("Swords").bar.text.text, "290 |cff19ff19(+5)|r / 300", "rank, bonus and cap")
	eq(skillRow("Defense").bar.text.text, "280 |cff19ff19(+12)|r / 300", "defense bonus from UnitDefenseSkill")
	local h = skillRow("Weapon Skills")
	h.scripts.OnClick(h)
	eq(SKILLS[3].isCollapsed, true, "a header row folds through the game")
	eq(skillRows(), "Weapon Skills", "its lines gone")
end)

test("skills: the chosen weapon's detail, as the game's numbers", function()
	start(true, { owSkills = true })
	openTab("skills")
	local p = skillPage().pane
	eq(p.title.text, "Swords", "its name")
	-- level 10 (stub): same level 50 - 295 = 245 points over: +9.80%; boss 315 - 295 = 20 under: -0.80%
	eq(p.text.text, "Swords.\n\nSame level\nhit +9.80% crit +9.80%\n\nBoss\nhit -0.80% crit -0.80% glance 40% at 15%", "the weapon lines")
	local b = skillRow("Bows")
	b.scripts.OnClick(b)
	eq(p.text.text:find("ranged hit %-0%.60%%") ~= nil, true, "a ranged weapon's lines")
end)

test("per-page switches: skills on, reputation off: U stays the game's; ours opens from another key without the tab", function()
	start(true, { owSkills = true, owReputation = false, owCurrency = true })
	eq(W.overrides and W.overrides.U, nil, "U not taken")
	pressU()
	eq(shown(CharacterFrame), true, "the game's reputation")
	eq(shown(ours()), false, "not ours")
	pressU()
	press("K")
	eq(ours().tab, "currency", "ours from its currency key")
	eq(shown(ours().tabs.reputation), false, "no reputation tab")
	eq(shown(ours().tabs.skills), true, "the skills tab")
end)

test("reputation switched off while ours shows it, skills still on: ours closes; a stale U in combat does nothing", function()
	start(true, { owSkills = true })
	pressU()
	eq(ours().tab, "reputation", "ours on reputation")
	W.combat = true
	HB.SetOption("owReputation", false)
	eq(shown(ours()), false, "ours closed")
	eq(W.overrides.U ~= nil, true, "the override waits for combat's end")
	eq(touchedBy(pressU), 0, "the stale key touches nothing")
	eq(shown(ours()), false, "ours not reopened")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.U, nil, "cleared after combat")
end)

test("ours shown on one tab, another tab or key switches it and fills that page at once", function()
	start(true, { owSkills = true })
	openTab("skills")
	eq(ours().tab, "skills", "on skills")
	eq(skillRows(), "Weapon Skills >Swords >Bows >Defense", "the skills list filled")
	pressU()
	eq(ours().tab, "reputation", "U: on reputation")
	eq(rows(), "Classic >Stormwind >Alliance Forces >>Ironforge Other >Old Friend >Cenarion Circle", "the faction list filled")
end)

local function curPage() return ours().tabPages.currency end
local function curRows()
	local out = {}
	for _, item in ipairs(curPage().list.flat) do out[#out + 1] = string.rep(">", item.depth) .. item.node.data.name end
	return table.concat(out, " ")
end
local function curRow(name)
	local l = curPage().list
	l.height = 22 * 20
	l:SetNodes(l.nodes)
	for _, r in ipairs(l.rows) do if r:IsShown() and r.node.data.name == name then return r end end
end
local function pressK() press("K") end

test("currency: its key opens ours; the list by depth, greyed at none; the first currency chosen", function()
	start(true, { owCurrency = true })
	pressK()
	eq(ours().tab, "currency", "ours on currency")
	eq(curRows(), "Dungeon and Raid >Badge of Justice >Valor >Old >>Honor", "the game's tree by depth")
	eq(curRow("Badge of Justice").count.text, "25", "the amount")
	eq(curRow("Valor").name.textColor[1], 0.5, "none: greyed")
	eq(curRow("Honor").mark.text, " W", "account-wide marked")
	eq(curPage().pane.title.text, "Badge of Justice  [1] 25", "the first currency's pane")
	local h = curRow("Old")
	h.scripts.OnClick(h)
	eq(CURS[4].isHeaderExpanded, false, "a header folds through the game")
	eq(curRows(), "Dungeon and Raid >Badge of Justice >Valor >Old", "its lines gone")
end)

test("currency: no currency yet: its key does nothing, as the game's", function()
	start(true, { owCurrency = true })
	CURS = {}
	pressK()
	eq(shown(ours()), false, "not ours")
	eq(shown(CharacterFrame), false, "nor the game's")
end)

test("currency: the game's ways in (its tab, the backpack's ToggleTokenFrame) stay the game's", function()
	start(true, { owCurrency = true })
	CharacterFrame:ToggleTokenFrame()
	eq(shown(CharacterFrame), true, "the game's stays")
	eq(shown(ours()), false, "not ours")
end)

test("currency: link and backpack clicks; no more watched than the backpack shows", function()
	start(true, { owCurrency = true })
	pressK()
	local b = curRow("Badge of Justice")
	W.modified.CHATLINK = true
	b.scripts.OnClick(b)
	eq(curCalls[#curCalls], "link:Badge of Justice", "linked")
	W.modified.CHATLINK, W.modified.TOKENWATCHTOGGLE = nil, true
	b.scripts.OnClick(b)
	eq(CURS[2].isShowInBackpack, true, "on the backpack")
	eq(curRow("Badge of Justice").mark.text, "B", "marked")
	watchedCount = 2
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	eq(curCalls[#curCalls], "error max 2", "the game's error at the most")
	eq(CURS[3].isShowInBackpack, nil, "not watched")
end)

test("currency: the pane: caps, loss, Unused and the transfer button as the game's", function()
	start(true, { owCurrency = true })
	pressK()
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	local p = curPage().pane
	eq(p.text.text, "about 1191\nTotal: 3000\nWeekly: 150 / 1000\nlose 10%", "description, caps and transfer loss")
	eq(shown(p.transfer) and p.transfer:IsEnabled(), true, "transferable: the button on")
	local b = curRow("Badge of Justice")
	b.scripts.OnClick(b)
	eq(shown(p.transfer), false, "not transferable: no button")
	p.unused:SetChecked(true)
	p.unused.scripts.OnClick(p.unused)
	eq(curCalls[#curCalls], "unused true", "marked unused through the game")
	eq(p.title.text:find("Badge of Justice") ~= nil, true, "still chosen after the list moved")
end)

test("currency: the transfer opens the game's menu; leaving the page closes only ours, and picks afresh next time", function()
	start(true, { owCurrency = true, owSkills = true })
	pressK()
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	local p = curPage().pane
	p.transfer.scripts.OnClick(p.transfer)
	eq(shown(CurrencyTransferMenu), true, "the game's menu")
	eq(CurrencyTransferMenu.id, 1191, "for Valor")
	ours().tabs.skills.scripts.OnClick(ours().tabs.skills)
	eq(shown(CurrencyTransferMenu), false, "another tab: our menu closed")
	ours().tabs.currency.scripts.OnClick(ours().tabs.currency)
	eq(p.title.text:find("Badge of Justice") ~= nil, true, "the first currency chosen afresh")
end)

test("currency: a menu the game opened, or one closed and reopened by the game, is not ours to close", function()
	start(true, { owCurrency = true })
	pressK()
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	local p = curPage().pane
	p.transfer.scripts.OnClick(p.transfer)
	CurrencyTransferMenu:Hide()
	CurrencyTransferMenu:TriggerEvent("req", 1191)   -- the game's own opening, the same currency
	ours():Hide()
	eq(shown(CurrencyTransferMenu), true, "left open")
end)

test("currency: a refused close (combat) is never retried later", function()
	start(true, { owCurrency = true, owSkills = true })
	pressK()
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	local p = curPage().pane
	p.transfer.scripts.OnClick(p.transfer)
	W.combat = true
	ours().tabs.skills.scripts.OnClick(ours().tabs.skills)
	eq(shown(CurrencyTransferMenu), true, "refused: still open")
	W.combat = false
	ours():Hide()
	eq(shown(CurrencyTransferMenu), true, "and left to the game afterwards")
end)

test("currency: the chosen currency follows its ID when a fold above it moves the list", function()
	start(true, { owCurrency = true })
	local valor = CURS[3]
	CURS[3] = { name = "Misc", isHeader = true, currencyListDepth = 0, isHeaderExpanded = true }
	CURS[4], CURS[5] = valor, nil   -- Valor under Misc
	pressK()
	local v = curRow("Valor")
	v.scripts.OnClick(v)
	local h = curRow("Dungeon and Raid")
	h.scripts.OnClick(h)
	local p = curPage().pane
	eq(curRows(), "Dungeon and Raid Misc >Valor", "a category above folded")
	eq(p.title.text:find("Valor") ~= nil, true, "the pane still on Valor")
	p.transfer.scripts.OnClick(p.transfer)
	eq(CurrencyTransferMenu.id, 1191, "the transfer for Valor")
	p.unused:SetChecked(true)
	p.unused.scripts.OnClick(p.unused)
	eq(valor.isTypeUnused, true, "Unused on Valor")
	local m = curRow("Misc")
	m.scripts.OnClick(m)
	eq(p.title.text, "TOKEN_DETAIL_SELECT_PROMPT", "folded away: nothing chosen")
	eq(shown(CurrencyTransferMenu), false, "and our menu closed")
end)

test("currency: waiting for the account data asks once, hides the pane, and fills when it comes", function()
	start(true, { owCurrency = true })
	W.needAccount, W.accountReady = true, false
	local all = CURS
	CURS = { all[1] }   -- while waiting the game lists only a header
	pressK()
	eq(shown(curPage().loading), true, "the loading line")
	eq(shown(curPage().list), false, "no list yet")
	eq(shown(curPage().pane), false, "no stale pane")
	eq(W.asked, 1, "asked for the data")
	fire("CURRENCY_DISPLAY_UPDATE")
	eq(W.asked, 1, "not again on a repaint")
	W.accountReady, CURS = true, all
	fire("ACCOUNT_CHARACTER_CURRENCY_DATA_RECEIVED")
	eq(shown(curPage().loading), false, "loading gone")
	eq(curRows(), "Dungeon and Raid >Badge of Justice >Valor >Old >>Honor", "the list filled")
	eq(W.asked, 1, "the answer asks nothing more")
	eq(curPage().pane.title.text, "Badge of Justice  [1] 25", "the first currency chosen once the data came")
end)

local function pvpPage() return ours().tabPages.pvp end
local base   -- tickers other parts made at login
local function live() local n = 0 for k = base + 1, #W.tickers do if W.tickers[k].live then n = n + 1 end end return n end

test("pvp: its key opens ours; the season, rank, progress and the pane as the game's", function()
	start(true, { owPvp = true })
	press("H")
	eq(ours().tab, "pvp", "ours on pvp")
	local p = pvpPage()
	eq(p.season.text, "Season 2", "the season")
	eq(p.rank.text, "Rank 3: Sergeant", "rank and title")
	eq(p.bar.value, 400, "the progress bar")
	eq(p.progress.text, "400 / 1000", "the progress text")
	eq(p.timer.text, "ends in 3600s", "the season's end")
	eq(p.pane.title.text, "Sergeant  Rank 3", "the pane title")
	eq(p.pane.text.text, "6000 for rank 6\nearned 3400 of 4000\ncap +1000\n\nRank 5 reward\n[9] A tabard\nAlliance vendor", "the pane lines")
end)

test("pvp: one countdown while shown, stopped when the page goes, again on return", function()
	start(true, { owPvp = true, owSkills = true })
	base = #W.tickers
	press("H")
	fire("UPDATE_FACTION")
	fire("UPDATE_FACTION")
	eq(live(), 1, "one ticker after repaints")
	W.seasonLeft = 0
	W.tickers[base + 1].fn()
	eq(shown(pvpPage().timer), false, "the end unknown: hidden")
	ours().tabs.skills.scripts.OnClick(ours().tabs.skills)
	eq(live(), 0, "another tab: stopped")
	ours().tabs.pvp.scripts.OnClick(ours().tabs.pvp)
	eq(live(), 1, "back: one again")
	ours():Hide()
	eq(live(), 0, "closed: stopped")
end)

test("pvp: progression gone after it showed: the unavailable state, no old rank or reward", function()
	start(true, { owPvp = true })
	press("H")
	W.pvp = nil
	fire("UPDATE_FACTION")
	local p = pvpPage()
	eq(p.pane.title.text, "Unavailable", "unavailable")
	eq(p.pane.text.text, "", "no old lines")
	eq(shown(p.rank) or shown(p.bar) or shown(p.progress), false, "no old rank")
end)

local function statRows()
	local out = {}
	for _, item in ipairs(ours().tabPages.statistics.list.flat) do
		local d = item.node.data
		out[#out + 1] = string.rep(">", item.depth) .. d.name .. (d.value and ("=" .. d.value) or "")
	end
	return table.concat(out, " ")
end

test("statistics: our statistics tab; categories under parents, values, and a fold kept", function()
	start(true, { owStatistics = true })
	openTab("statistics")
	eq(ours().tab, "statistics", "ours on statistics")
	eq(statRows(), "Character >Quests done=5 >Wealth >>Gold looted=-- Combat >Kills=12", "the game's tree")
	local l = ours().tabPages.statistics.list
	l.height = 22 * 20
	l:SetNodes(l.nodes)
	local header
	for _, r in ipairs(l.rows) do if r:IsShown() and r.node.data.name == "Character" then header = r end end
	header.scripts.OnClick(header)
	eq(statRows(), "Character Combat >Kills=12", "folded")
	fire("CRITERIA_UPDATE")
	eq(statRows(), "Character Combat >Kills=12", "still folded after an update")
end)

test("every tab fits inside the window", function()
	start(true, { owStatistics = true })
	openTab("statistics")
	for _, s in ipairs({ "owCurrency", "owPvp", "owSkills" }) do HB.SetOption(s, true) end
	ours():Hide()
	pressU()
	local w = ours()
	local last = w.tabs.statistics
	eq(last.point[2] + last:GetWidth() <= 600 - 10, true, "the last tab ends inside")
	eq(w.tabs.reputation.point[2] >= 64, true, "right of the portrait")
end)

test("list rows indent by depth; the value column stays", function()
	start(true, { owStatistics = true })
	openTab("statistics")
	local l = ours().tabPages.statistics.list
	l.height = 22 * 20
	l:SetNodes(l.nodes)
	local at = {}
	for _, r in ipairs(l.rows) do
		if r:IsShown() then at[r.node.data.name] = { name = r.name.point[2], fold = r.fold.point[2], count = r.count.point[2] } end
	end
	eq(at.Character.name < at.Wealth.name and at.Wealth.name < at["Gold looted"].name, true, "root, child and deeper names step right")
	eq(at.Character.fold < at.Wealth.fold, true, "and so do the fold marks")
	eq(at["Quests done"].count, at["Gold looted"].count, "the value column does not move")
end)

-- the gear tab
local GEAR_SLOTS = { HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8,
	WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12, Trinket0Slot = 13, Trinket1Slot = 14, BackSlot = 15,
	MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18, TabardSlot = 19, AmmoSlot = 0 }
local function gear(db)
	db = db or {}
	if db.owGear == nil then db.owGear = true end
	start(true, db)
	for name, id in pairs(GEAR_SLOTS) do W.slots[name] = W.slots[name] or { id, name .. "-empty" } end
	W.scenes = {}
	ModelSceneUtil = { SetUpCharacterSheetScene = function(s) W.scenes[#W.scenes + 1] = s end }
	-- the game's stat table and functions: each fills a line as the game's do and records the call
	W.statCalls, W.statValues, W.secret, W.tips = {}, { HEALTH = 100, POWER = 50, MOVESPEED = 100, STRENGTH = 50, BLOCK = 0, DODGE = 5 }, {}, {}
	local function info(name)
		return { updateFunc = function(line, unit)
			W.statCalls[#W.statCalls + 1] = name
			line.Label:SetText(name .. ":")
			line.Value:SetText(tostring(W.statValues[name]))
			if name == "DODGE" then line.onEnterFunc = function(self) W.tips[#W.tips + 1] = "enter:" .. name .. ":" .. tostring(self == line) end
			elseif name == "MOVESPEED" then   -- as MovementSpeed_OnEnter: a tooltip that refreshes itself
				local function enter(self)
					W.tips[#W.tips + 1] = "speed"
					GameTooltip:SetOwner(self)
					GameTooltip:Show()
					self.UpdateTooltip = enter
				end
				line.onEnterFunc = enter
			else line.tooltip = name .. " tip" end
			return W.statValues[name], unit
		end }
	end
	PAPERDOLL_STATINFO = { HEALTH = info("HEALTH"), POWER = info("POWER"), MOVESPEED = info("MOVESPEED"), STRENGTH = info("STRENGTH"), BLOCK = info("BLOCK"),
		DODGE = info("DODGE") }
	W.shield = true
	PAPERDOLL_STATCATEGORIES = {
		{ categoryName = "General", unit = "player", stats = { { stat = "HEALTH" }, { stat = "POWER" }, { stat = "MOVESPEED" } } },
		{ categoryName = "Attributes", unit = "player", stats = { { stat = "STRENGTH" } } },
		{ categoryName = "Defense", unit = "player", stats = { { stat = "BLOCK", hideAt = 0 },
			{ stat = "DODGE", hideAt = 0, showFunc = function() return W.shield end } } },
		{ categoryName = "Pet", unit = "pet", stats = { { stat = "HEALTH" } } },
	}
	C_Secrets = {
		ShouldUnitStatsBeSecret = function() return W.secret.stats == true end,
		ShouldUnitHealthMaxBeSecret = function() return W.secret.health == true end,
		ShouldUnitPowerMaxBeSecret = function() return W.secret.power == true end,
		ShouldUnitIdentityBeSecret = function() return W.secret.identity == true end,
	}
	function PaperDollStatTooltip(line) W.tips[#W.tips + 1] = "tip:" .. tostring(line.tooltip) end
	STAT_CATEGORY_RESISTANCE, STAT_FORMAT = "Resistance", "%s:"
	for i = 3, 7 do _G["DAMAGE_SCHOOL" .. i] = "school" .. i end
	Enum.Damageclass = { Arcane = 6, Fire = 2, Frost = 4, Nature = 3, Shadow = 5 }
	function UnitResistance(_, class) return 0, 0, class * 10, class == 2 and 5 or 0 end
	function PaperDollFrame_FormatBonusValue(text, bonus) return bonus > 0 and ("+" .. text) or text end
	function PaperDollFrame_SetResistanceTooltips(line, name, value) line.tooltip = name .. "=" .. value end
	-- titles, as the game's GetKnownTitles: a placeholder for "None", then the known ones unsorted
	W.titleNames, W.known, W.current, W.titleSet = { "Private ", "Knight", "Corporal" }, { [1] = true, [2] = true }, 2, {}
	function GetNumTitles() return #W.titleNames end
	function IsTitleKnown(i) return W.known[i] == true end
	function GetCurrentTitle() return W.current end
	function SetCurrentTitle(i) W.titleSet[#W.titleSet + 1] = i end
	function GetKnownTitles()
		local t = { { name = "       ", id = -1 } }
		for i = 1, GetNumTitles() do if IsTitleKnown(i) then t[#t + 1] = { name = W.titleNames[i]:gsub("%s+$", ""), id = i } end end
		return t, -1
	end
	PAPERDOLL_SIDEBARTAB_TITLES = { IsActive = function() return #GetKnownTitles() > 1 end, disabledTooltip = "No titles" }
	PAPERDOLL_SIDEBARTAB_STATS = { IsActive = function() return true end }
	PAPERDOLL_SIDEBARTAB_EQUIPMENTMANAGER = { IsActive = function() return next(W.sets) ~= nil or W.canLFD end,
		disabledTooltip = function() return "Reach level 10" end }
	-- gear sets: W.sets[id] = { name, icon, equipped, lost, spec, ignored = { [slot] = true } }; the save's
	-- left-out slots in W.ignoring; W.setCalls records what was done
	W.sets, W.ignoring, W.setCalls, W.errors, W.canLFD = {
		[7] = { name = "Tank", icon = 501, ignored = { [4] = true } },
		[3] = { name = "Dps", icon = nil, equipped = true },
		[9] = { name = "Pvp", icon = 502, lost = 2, spec = 1 },
	}, {}, {}, {}, true
	local function call(s) W.setCalls[#W.setCalls + 1] = s end
	C_EquipmentSet = {
		GetEquipmentSetIDs = function()
			local ids = {}
			for id in pairs(W.sets) do ids[#ids + 1] = id end
			table.sort(ids)
			return ids
		end,
		GetEquipmentSetAssignedSpec = function(id) return W.sets[id] and W.sets[id].spec end,
		GetEquipmentSetInfo = function(id)
			local s = W.sets[id]
			if not s then error("bad set") end
			return s.name, s.icon, id, s.equipped == true, 0, 0, 0, s.lost or 0
		end,
		GetEquipmentSetID = function(name) for id, s in pairs(W.sets) do if s.name == name then return id end end end,
		GetNumEquipmentSets = function() local n = 0 for _ in pairs(W.sets) do n = n + 1 end return n end,
		GetIgnoredSlots = function(id) local t = {} for i = 1, 19 do t[i] = W.sets[id].ignored and W.sets[id].ignored[i] or false end return t end,
		IgnoreSlotForSave = function(i) W.ignoring[i] = true end,
		UnignoreSlotForSave = function(i) W.ignoring[i] = nil end,
		ClearIgnoredSlotsForSave = function() W.ignoring = {} end,
		IsSlotIgnoredForSave = function(i) return W.ignoring[i] == true end,
		SaveEquipmentSet = function(id, icon) call("save " .. id .. (icon and (" " .. icon) or "")) end,
		DeleteEquipmentSet = function(id) call("delete " .. id) W.sets[id] = nil end,
		CreateEquipmentSet = function(name, icon) call("create " .. name .. " " .. tostring(icon)) end,
		ModifyEquipmentSet = function(id, name, icon) call("modify " .. id .. " " .. name .. " " .. tostring(icon)) end,
		PickupEquipmentSet = function(id) call("pickup " .. id) end,
	}
	function EquipmentManager_EquipSet(id) call("equip " .. id) end
	INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED, MAX_EQUIPMENT_SETS_PER_PLAYER = 1, 19, 10
	function GetLooseMacroIcons(t) t[#t + 1] = "Spell_Loose" end
	function GetMacroIcons(t) t[#t + 1] = 601 end
	function GetLooseMacroItemIcons(t) t[#t + 1] = "Item_Loose" end
	function GetMacroItemIcons(t) t[#t + 1] = 701 end
	CONFIRM_SAVE_EQUIPMENT_SET, CONFIRM_DELETE_EQUIPMENT_SET, CONFIRM_OVERWRITE_EQUIPMENT_SET = "Save %s?", "Delete %s?", "Overwrite %s?"
	EQUIPMENT_SETS_CANT_RENAME, EQUIPMENT_SETS_TOO_MANY, OKAY = "cant rename", "too many", "Okay"
	RED_FONT_COLOR = { r = 1, g = 0.1, b = 0.1 }
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, SOUNDKIT.IG_CHARACTER_INFO_TAB, SOUNDKIT.IG_CHARACTER_INFO_OPEN = 856, 841, 839
	UIErrorsFrame.AddMessage = function(_, m) W.errors[#W.errors + 1] = m end
	GameTooltip.SetEquipmentSet = function(self, id) self.set = id end
	-- the flyout: W.fits[slot] = { [location] = itemID } (GetInventoryItemsForSlot); W.at[location]
	-- = { texture, count, quality, broken }; W.actions records the game's equip actions
	W.fits, W.at, W.actions = {}, {}, {}
	GameTooltip.SetInventoryItem = function(self, u, id) self.inv = u .. ":" .. id return true end
	ITEM_INVENTORY_LOCATION_PLAYER, INVSLOT_AMMO = 0x00100000, 0
	INVSLOTS_EQUIPABLE_IN_COMBAT = { [16] = true, [17] = true, [18] = true }
	ERR_CLIENT_LOCKED_OUT = "locked out"
	EQUIPMENT_MANAGER_PLACE_IN_BAGS, EQUIPMENT_MANAGER_IGNORE_SLOT, EQUIPMENT_MANAGER_UNIGNORE_SLOT = "Place in bags", "Ignore", "Unignore"
	function GetInventoryItemsForSlot(id, t) for loc, item in pairs(W.fits[id] or {}) do t[loc] = item end end
	function EquipmentManager_GetItemInfoByLocation(loc)
		local a = W.at[loc]
		if not a then return end
		return 5000 + loc % 1000, "item", a.texture, a.count or 1, a.broken and 0 or 10, 10, nil, false, 0, 0, 0,
			function() GameTooltip.bagItem = loc end, a.quality or 2
	end
	function EquipmentManager_UnequipItemInSlot(id) if W.inv[id] then return { "unequip", id } end end
	function EquipmentManager_EquipItemByLocation(loc, id) return { "equip", loc, id } end
	function EquipmentManager_RunAction(a) W.actions[#W.actions + 1] = table.concat(a, " ") end
	PLAYER_TITLE_NONE, NO_TITLES_TOOLTIP = "None", "No titles"
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF = 857
	W.bindings.TOGGLECHARACTER0 = { "C" }
	fire("UPDATE_BINDINGS")
end
local function gearPage() return ours().tabPages.gear end

test("gear: C opens ours on the gear tab, the game's window untouched; C again closes it", function()
	gear()
	eq(W.overrides.C.button, "HaploBoxOwnCharacterKeygear", "C is ours")
	eq(touchedBy(function() press("C") end), 0, "nothing done to the game's window")
	eq(ours().tab, "gear", "on gear")
	eq(ours().tabs.gear.label.text, "Character", "its tab")
	eq(#W.scenes >= 1, true, "the player's model set up")
	press("C")
	eq(shown(ours()), false, "closed")
end)

test("gear: the slots in the game's columns, the bottom row as the game shows it", function()
	gear()
	press("C")
	local p = gearPage()
	eq(p.slots.HeadSlot.point[1], "TOPLEFT", "head on the left")
	eq(p.slots.WristSlot.point[5] < p.slots.HeadSlot.point[5], true, "wrist below head")
	eq(p.slots.HandsSlot.point[1] .. p.slots.HandsSlot.point[4], "TOPLEFT303", "hands in the right column")
	eq(shown(p.slots.RangedSlot) and shown(p.slots.AmmoSlot), true, "ranged and ammo shown")
	press("C")
	W.rangedShown, W.usesAmmo = false, false
	press("C")
	eq(shown(p.slots.RangedSlot), false, "no ranged slot: hidden")
	eq(shown(p.slots.AmmoSlot), false, "no ammo used: hidden")
	eq(p.slots.MainHandSlot.point[4], 340 / 2 - (2 * 37 + 4) / 2, "the two left centred under the gear")
end)

test("gear: an item the player can wear, dropped or clicked on the model, goes on; nothing else does", function()
	gear()
	press("C")
	local s = gearPage().model.scene
	local function click() for _, fn in ipairs(s.hooks.OnMouseUp) do fn(s, "LeftButton") end end
	W.cursorItem = true
	s.scripts.OnReceiveDrag(s)
	click()
	eq(W.equipped, 2, "a held wearable item: equipped on drop and on click")
	W.canEquip = false
	s.scripts.OnReceiveDrag(s)
	click()
	eq(W.equipped, 2, "a held item it cannot wear: nothing")
	W.canEquip, W.cursorItem = true, false
	click()
	eq(W.equipped, 2, "an empty cursor: nothing")
end)

test("gear: switched off, C stays the game's and there is no gear tab", function()
	gear({ owGear = false })
	eq(W.overrides.C, nil, "C not taken")
	pressU()
	eq(shown(ours().tabs.gear), false, "no gear tab")
end)

local function runOnUpdate(f) if f.scripts and f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0) end end

-- the stats panel's lines in order, as "Label Value" (headers as "# name")
local function statsShown()
	local p, out = gearPage().stats, {}
	local all = {}
	for _, f in pairs(p.lines) do if shown(f) then all[#all + 1] = { y = f.point[3], s = f.Label.text .. " " .. f.Value.text } end end
	for _, f in pairs(p.heads) do if shown(f) then all[#all + 1] = { y = f.point[3], s = "# " .. f.text } end end
	table.sort(all, function(a, b) return a.y > b.y end)
	for _, e in ipairs(all) do out[#out + 1] = e.s end
	return table.concat(out, " | ")
end

test("stats: the game's categories and stat functions, hideAt and showFunc as the game's, then the resistances", function()
	gear()
	press("C")
	eq(statsShown(), "# General | HEALTH: 100 | POWER: 50 | MOVESPEED: 100 | # Attributes | STRENGTH: 50 | # Defense | DODGE: 5 | # Resistance"
		.. " | school7: 60 | school3: +20 | school5: 40 | school4: 30 | school6: 50", "the lines")
	eq(shown(gearPage().stats.note), false, "no note")
	W.shield = false
	press("C") press("C")
	eq(statsShown():find("Defense", 1, true), nil, "no line left: no header")
end)

test("stats: hovering uses the line's own tooltip function, else the game's stat tooltip", function()
	gear()
	press("C")
	local p = gearPage().stats
	p.lines["3DODGE"].scripts.OnEnter(p.lines["3DODGE"])
	p.lines["2STRENGTH"].scripts.OnEnter(p.lines["2STRENGTH"])
	eq(table.concat(W.tips, ","), "enter:DODGE:true,tip:STRENGTH tip", "the tooltips")
end)

test("stats: a secret value's line is left out without calling its function; readable again, it comes back", function()
	gear()
	W.secret.stats = true
	press("C")
	eq(statsShown(), "# General | HEALTH: 100 | POWER: 50 | # Resistance | school7: 60 | school3: +20 | school5: 40 | school4: 30 | school6: 50", "only health, power and resistances")
	for _, c in ipairs(W.statCalls) do eq(c == "HEALTH" or c == "POWER", true, "no hidden stat's function called") end
	eq(shown(gearPage().stats.note), true, "the note")
	eq(shown(gearPage().slots.HeadSlot), true, "the gear still usable")
	W.secret = { health = true, identity = true }
	fire("PLAYER_REGEN_ENABLED")
	runOnUpdate(gearPage().stats)
	eq(statsShown(), "# General | POWER: 50 | MOVESPEED: 100 | # Attributes | STRENGTH: 50 | # Defense | DODGE: 5", "health and resistances out")
	W.secret = {}
	fire("PLAYER_REGEN_DISABLED")
	runOnUpdate(gearPage().stats)
	eq(shown(gearPage().stats.note), false, "all back: no note")
	eq(#statsShown() > 0 and statsShown():find("HEALTH: 100", 1, true) ~= nil, true, "health back")
end)

test("stats: a burst of stat events repaints once, on the next frame, and not while hidden", function()
	gear()
	press("C")
	W.statCalls = {}
	fire("UNIT_STATS", "player")
	fire("COMBAT_RATING_UPDATE")
	fire("UNIT_AURA", "player")
	eq(#W.statCalls, 0, "not yet")
	runOnUpdate(gearPage().stats)
	eq(#W.statCalls, 6, "one repaint: each of the six stats once")
	press("C")
	W.statCalls = {}
	fire("UNIT_STATS", "player")
	runOnUpdate(gearPage().stats)
	eq(#W.statCalls, 0, "hidden: nothing")
end)

test("stats: a live tooltip stops once its values turn secret; hovering then shows nothing; the repaint closes a secret line's tooltip", function()
	gear()
	press("C")
	local p = gearPage().stats
	local speed = p.lines["1MOVESPEED"]
	speed.scripts.OnEnter(speed)
	eq(GameTooltip:IsOwned(speed), true, "open")
	speed.UpdateTooltip(speed)
	eq(table.concat(W.tips, ","), "speed,speed", "refreshing while readable")
	fire("UNIT_STATS", "player")
	runOnUpdate(p)
	eq(GameTooltip:IsOwned(speed), true, "a readable repaint keeps it open")
	eq(#W.tips, 3, "with the new figures")
	speed.UpdateTooltip(speed)
	eq(#W.tips, 4, "and still refreshing")
	W.tips = { "speed", "speed" }
	W.secret.stats = true
	fire("PLAYER_REGEN_DISABLED")   -- the repaint is pending
	speed.UpdateTooltip(speed)
	eq(GameTooltip.shown, false, "secret now: the tooltip closes")
	eq(rawget(speed, "UpdateTooltip"), nil, "and stops refreshing")
	speed.scripts.OnEnter(speed)
	eq(#W.tips, 2, "hovering before the repaint: nothing")
	W.secret.stats = nil
	speed.scripts.OnEnter(speed)
	eq(GameTooltip:IsOwned(speed), true, "readable again: open")
	W.secret.stats = true
	runOnUpdate(p)
	eq(GameTooltip.shown, false, "the repaint closes a now secret line's tooltip")
end)

test("stats: the power line follows its maximum and its kind, and only it goes when power is secret", function()
	gear()
	press("C")
	W.statValues.POWER = 100
	fire("UNIT_MAXPOWER", "player")
	runOnUpdate(gearPage().stats)
	eq(statsShown():find("POWER: 100", 1, true) ~= nil, true, "maximum changed")
	W.statValues.POWER = 80
	fire("UNIT_DISPLAYPOWER", "party1")
	runOnUpdate(gearPage().stats)
	eq(statsShown():find("POWER: 100", 1, true) ~= nil, true, "another unit's: nothing")
	fire("UNIT_DISPLAYPOWER", "player")
	runOnUpdate(gearPage().stats)
	eq(statsShown():find("POWER: 80", 1, true) ~= nil, true, "kind changed")
	W.secret.power = true
	fire("UNIT_MAXPOWER", "player")
	runOnUpdate(gearPage().stats)
	eq(statsShown():find("POWER", 1, true), nil, "power secret: its line out")
	eq(statsShown():find("HEALTH: 100", 1, true) ~= nil and statsShown():find("STRENGTH", 1, true) ~= nil, true, "the rest stays")
	eq(shown(gearPage().stats.note), true, "the note")
end)

local function titlesShown()
	local out = {}
	for _, item in ipairs(gearPage().titles.flat) do out[#out + 1] = item.node.data.name .. (item.node.data.current and "*" or "") end
	return table.concat(out, ",")
end

test("titles: the right pane switches to the known titles, None first, the worn one marked; a click wears one", function()
	gear()
	press("C")
	local p = gearPage()
	eq(shown(p.stats) and not shown(p.titles), true, "stats first")
	p.sideButtons.titles.scripts.OnClick(p.sideButtons.titles)
	eq(shown(p.titles) and not shown(p.stats), true, "titles shown")
	eq(titlesShown(), "None,Knight*,Private", "sorted, None first, the worn one marked")
	local r = p.titles.rows[1]
	r.node = p.titles.flat[3].node
	r.scripts.OnClick(r)
	eq(table.concat(W.titleSet, ","), "1", "Private worn")
	eq(W.sounds[#W.sounds], 857, "the game's click sound")
	W.known[3], W.current = true, 0
	fire("KNOWN_TITLES_UPDATE")
	eq(titlesShown(), "None*,Corporal,Knight,Private", "a new title: the list rebuilt, no title worn")
end)

test("titles: with nothing to choose the button is off and says why; a titles pane with nothing left goes back to the stats", function()
	gear()
	W.known = {}
	press("C")
	local p = gearPage()
	p.sideButtons.titles.scripts.OnClick(p.sideButtons.titles)
	eq(p.side, "stats", "off: stays on stats")
	for _, fn in ipairs(p.sideButtons.titles.hooks.OnEnter) do fn(p.sideButtons.titles) end
	eq(tips.game and tips.game.text, "No titles", "the game's reason")
	W.known[2] = true
	p.sideButtons.titles.scripts.OnClick(p.sideButtons.titles)
	eq(p.side, "titles", "on: titles")
	W.statValues.STRENGTH = 77
	W.known[2] = nil
	fire("KNOWN_TITLES_UPDATE")
	eq(p.side, "stats", "nothing left: back to the stats")
	eq(statsShown():find("STRENGTH: 77", 1, true) ~= nil, true, "painted fresh without a stat event")
end)

test("titles: back on the stats, they show what changed while the titles showed, without a stat event", function()
	gear()
	press("C")
	local p = gearPage()
	p.sideButtons.titles.scripts.OnClick(p.sideButtons.titles)
	W.statValues.STRENGTH = 66
	p.sideButtons.stats.scripts.OnClick(p.sideButtons.stats)
	eq(statsShown():find("STRENGTH: 66", 1, true) ~= nil, true, "fresh")
end)

test("titles: the shown view's button stays lit after the mouse leaves; the titles button stays dimmed while off", function()
	gear()
	W.known = {}
	press("C")
	local p = gearPage()
	local stats, titles = p.sideButtons.stats, p.sideButtons.titles
	local accent = { HB.Style.Color("accent") }
	local function lit(b) return b.label.textColor[1] == accent[1] and b.label.textColor[2] == accent[2] and b.label.textColor[3] == accent[3] end
	stats.scripts.OnEnter(stats) stats.scripts.OnLeave(stats)
	eq(lit(stats), true, "stats stays lit")
	eq(titles.motionWhileDisabled, true, "off, the mouse still reaches it")
	for _, fn in ipairs(titles.hooks.OnEnter) do fn(titles) end
	titles.scripts.OnEnter(titles) titles.scripts.OnLeave(titles)
	eq(titles.alpha < 1 and not lit(titles), true, "titles off: still dimmed and unlit")
	eq(tips.game.text, "No titles", "its reason")
	W.known = { [1] = true, [2] = true }
	fire("KNOWN_TITLES_UPDATE")
	eq(titles.alpha, 1, "titles on: no longer dimmed")
	titles.scripts.OnClick(titles)
	titles.scripts.OnEnter(titles) titles.scripts.OnLeave(titles)
	eq(lit(titles) and not lit(stats), true, "titles lit after the mouse leaves, stats not")
end)

-- the sets view
local function openSets()
	gear()
	press("C")
	local p = gearPage()
	p.sideButtons.sets.scripts.OnClick(p.sideButtons.sets)
	return p, p.sets
end
local function setsShown(s)
	local out = {}
	for _, item in ipairs(s.list.flat) do
		local d = item.node.data
		out[#out + 1] = d.name .. (d.equipped and "*" or "") .. (d.lost and "!" or "") .. (item.node.key == s.selected and "<" or "")
	end
	return table.concat(out, ",")
end
-- the list shows one row here (no height): it is pointed at the set before each use
local function setRow(s, id)
	local r = s.list.rows[1]
	for _, item in ipairs(s.list.flat) do if item.node.key == id then r.node = item.node end end
	return r
end
local function onSet(s, id, script)
	local r = setRow(s, id)
	r.scripts[script](r)
end
local function ignoredSlots(p)
	local out = {}
	for name, sl in pairs(p.slots) do if shown(sl.ignoreTexture) then out[#out + 1] = name end end
	table.sort(out)
	return table.concat(out, ",")
end

test("sets: listed as the game's pane, spec sets first; picking one marks the slots it leaves out; Equip and Save follow it", function()
	local p, s = openSets()
	eq(shown(s) and not shown(p.stats), true, "the sets view")
	eq(setsShown(s), "Pvp!,Dps*,Tank", "spec set first, equipped check, missing items marked")
	eq(s.equip:IsEnabled(), false, "nothing picked: no Equip")
	onSet(s, 7, "OnClick")
	eq(setsShown(s), "Pvp!,Dps*,Tank<", "picked")
	eq(W.sounds[#W.sounds], 856, "the game's sound")
	eq(ignoredSlots(p), "ShirtSlot", "its left-out slot marked")
	eq(s.equip:IsEnabled() and s.save:IsEnabled(), true, "Equip and Save on")
	s.equip.scripts.OnClick(s.equip)
	eq(W.setCalls[#W.setCalls], "equip 7", "through the game's equip")
	onSet(s, 7, "OnDoubleClick")
	eq(W.setCalls[#W.setCalls], "equip 7", "double click equips")
	onSet(s, 7, "OnDragStart")
	eq(W.setCalls[#W.setCalls], "pickup 7", "dragged to a bar")
	onSet(s, 7, "OnEnter")
	eq(GameTooltip.set, 7, "the game's set tooltip")
	onSet(s, 3, "OnClick")
	eq(s.equip:IsEnabled() or s.save:IsEnabled(), false, "the equipped set: no Equip, no Save")
end)

test("sets: Save and Delete ask first and act on the set asked about, if it still exists", function()
	local _, s = openSets()
	onSet(s, 7, "OnClick")
	s.save.scripts.OnClick(s.save)
	advance(0)   -- the question window is made on the first question and shows a frame later
	eq(W.popup and W.popup.text, "Save Tank?", "asks")
	HB.Test.Answer(true)
	eq(W.setCalls[#W.setCalls], "save 7", "saved")
	local r = setRow(s, 9)
	r.delete.scripts.OnClick(r.delete)
	eq(W.popup and W.popup.text, "Delete Pvp?", "asks")
	W.sets[9] = nil
	HB.Test.Answer(true)
	eq(W.setCalls[#W.setCalls], "save 7", "gone meanwhile: nothing")
	W.sets[9] = { name = "Pvp", icon = 502 }
	r = setRow(s, 9)
	r.delete.scripts.OnClick(r.delete)
	HB.Test.Answer(true)
	eq(W.setCalls[#W.setCalls], "delete 9", "deleted")
end)

test("sets: a deleted picked set is dropped with its left-out slots; leaving the view clears them and its questions", function()
	local p, s = openSets()
	onSet(s, 7, "OnClick")
	W.sets[7] = nil
	fire("EQUIPMENT_SETS_CHANGED")
	eq(s.selected, nil, "dropped")
	eq(ignoredSlots(p), "", "no marks")
	W.sets[7] = { name = "Tank", icon = 501, ignored = { [4] = true } }
	fire("EQUIPMENT_SETS_CHANGED")
	onSet(s, 7, "OnClick")
	s.save.scripts.OnClick(s.save)
	advance(0)
	eq(W.popup ~= nil, true, "asked")
	p.sideButtons.stats.scripts.OnClick(p.sideButtons.stats)
	eq(W.popup, nil, "its question gone")
	eq(next(W.ignoring), nil, "the game's left-out slots cleared")
	eq(ignoredSlots(p), "", "no marks")
	p.sideButtons.sets.scripts.OnClick(p.sideButtons.sets)
	onSet(s, 7, "OnClick")
	s.save.scripts.OnClick(s.save)
	advance(0)
	eq(W.popup ~= nil, true, "asked again")
	press("C")
	advance(0)
	eq(W.popup, nil, "closing the window drops it too")
	eq(next(W.ignoring), nil, "and clears the slots")
	local done = #W.setCalls
	HB.Test.Answer(true)
	eq(#W.setCalls, done, "nothing left to answer")
	-- waiting behind another question, then the view left: dropped from the line too
	press("C")
	p.sideButtons.sets.scripts.OnClick(p.sideButtons.sets)
	HB.UI.Ask({ id = "other", text = "Other?" })
	advance(0)
	onSet(s, 7, "OnClick")
	s.save.scripts.OnClick(s.save)
	eq(W.popup.text, "Other?", "waits its turn")
	p.sideButtons.titles.scripts.OnClick(p.sideButtons.titles)
	HB.Test.Answer(true)
	advance(0)
	eq(W.popup, nil, "the waiting save question went with the view")
	eq(#W.setCalls, done, "nothing saved")
end)

-- types a name, as the game's edit box tells its scripts
local function typeName(e, text)
	e.name:SetText(text)
	if e.name.scripts.OnTextChanged then e.name.scripts.OnTextChanged(e.name) end
	for _, fn in ipairs(e.name.hooks and e.name.hooks.OnTextChanged or {}) do fn(e.name) end
end

test("sets: a new set leaves out shirt and tabard, kept over repaints; its icon picked from the game's icon list", function()
	local p, s = openSets()
	W.inv[5] = { texture = 801 }
	s.new.scripts.OnClick(s.new)
	local e = s.editor
	eq(shown(e) and not shown(s.list), true, "the editor")
	eq(W.sounds[#W.sounds], 839, "the game's sound")
	eq(ignoredSlots(p), "ShirtSlot,TabardSlot", "shirt and tabard left out")
	fire("BAG_UPDATE")
	runOnUpdate(s)
	fire("PLAYER_EQUIPMENT_CHANGED", 5)
	runOnUpdate(s)
	eq(ignoredSlots(p), "ShirtSlot,TabardSlot", "kept over repaints")
	local icons = {}
	for _, i in ipairs(s.icons) do icons[#icons + 1] = tostring(i) end
	eq(table.concat(icons, ","), "Interface\\Icons\\INV_Misc_QuestionMark,101,801,INTERFACE\\ICONS\\Spell_Loose,601,INTERFACE\\ICONS\\Item_Loose,701", "the game's order")
	local iconRow = e.grid.rows[1]
	iconRow.icons[3].scripts.OnClick(iconRow.icons[3])
	typeName(e, "Heal")
	e.ok.scripts.OnClick(e.ok)
	eq(W.setCalls[#W.setCalls], "create Heal 801", "created with the picked icon")
	eq(shown(e), false, "closed")
	eq(ignoredSlots(p), "", "nothing picked: the left-out slots cleared on close")
end)

test("sets: closing the editor unmarks shirt and tabard at once and empties the icon grid; an empty name saves nothing", function()
	local p, s = openSets()
	local e = s.editor
	s.new.scripts.OnClick(s.new)
	typeName(e, "")
	eq(e.ok:IsEnabled(), false, "no name: no OK")
	e.name.scripts.OnEnterPressed(e.name)
	typeName(e, '""')
	eq(e.ok:IsEnabled(), false, "only quotes: no OK")
	e.name.scripts.OnEnterPressed(e.name)
	eq(#W.setCalls, 0, "nothing created")
	eq(shown(e), true, "still open")
	typeName(e, "Heal")
	eq(e.ok:IsEnabled(), true, "a name: OK")
	e.cancel.scripts.OnClick(e.cancel)
	eq(ignoredSlots(p), "", "unmarked at once")
	eq(#e.grid.flat, 0, "no icon rows left")
	e.grid:Layout()   -- as a scroll or a resize does
	for _, fn in ipairs(e.grid.hooks.OnSizeChanged) do fn(e.grid) end
	s.new.scripts.OnClick(s.new)
	e.name.scripts.OnEscapePressed(e.name)
	eq(ignoredSlots(p), "", "Escape too")
end)

test("sets: the editor's OK as the game's: rename onto another set refused, too many refused, an existing name asks to overwrite", function()
	local _, s = openSets()
	local e = s.editor
	local r = setRow(s, 7)
	r.edit.scripts.OnClick(r.edit)
	eq(e.name:GetText(), "Tank", "editing Tank")
	typeName(e, "Dps")
	e.ok.scripts.OnClick(e.ok)
	eq(W.errors[#W.errors], "cant rename", "refused")
	r = setRow(s, 7)
	r.edit.scripts.OnClick(r.edit)
	typeName(e, "Tank2")
	e.ok.scripts.OnClick(e.ok)
	eq(W.setCalls[#W.setCalls], "modify 7 Tank2 501", "renamed")
	eq(s.selected, 7, "and picked")
	s.new.scripts.OnClick(s.new)
	typeName(e, "Dps")
	e.ok.scripts.OnClick(e.ok)
	advance(0)
	eq(W.popup and W.popup.text, "Overwrite Dps?", "asks")
	eq(shown(e), true, "the editor waits")
	HB.Test.Answer(true)
	eq(W.setCalls[#W.setCalls], "save 3 Interface\\Icons\\INV_Misc_QuestionMark", "overwritten with its icon")
	eq(shown(e), false, "closed")
	for i = 20, 26 do W.sets[i] = { name = "S" .. i } end
	s.new.scripts.OnClick(s.new)
	typeName(e, "Eleventh")
	e.ok.scripts.OnClick(e.ok)
	eq(W.errors[#W.errors], "too many", "refused")
end)

test("sets: a finished swap picks its set; off while there are none and no dungeon finder, saying why", function()
	local _, s = openSets()
	fire("EQUIPMENT_SWAP_FINISHED", true, 9)
	eq(s.selected, 9, "picked")
	fire("EQUIPMENT_SWAP_FINISHED", false, 7)
	eq(s.selected, 9, "a failed swap: unchanged")
	W.sets, W.canLFD = {}, false
	fire("EQUIPMENT_SETS_CHANGED")
	local p = gearPage()
	press("C") press("C")
	eq(p.side, "stats", "no sets view")
	eq(p.sideButtons.sets.motionWhileDisabled, true, "the mouse still reaches it")
	for _, fn in ipairs(p.sideButtons.sets.hooks.OnEnter) do fn(p.sideButtons.sets) end
	eq(tips.game.text, "Reach level 10", "the game's reason")
end)

-- the flyout: hovering a slot runs the kit's OnEnter and then our hooks, as the game runs them;
-- its OnShow and OnHide are run here as the game would
local function flyout() return gearPage().flyout end
local function syncFly()
	local f = flyout()
	if f.shown ~= f.wasShown then
		local s = f.shown and f.scripts.OnShow or f.scripts.OnHide
		if s then s(f) end
		f.wasShown = f.shown
	end
end
local function hover(slot)
	slot.mouseOver = true
	slot.scripts.OnEnter(slot)
	for _, fn in ipairs(slot.hooks and slot.hooks.OnEnter or {}) do fn(slot) end
	syncFly()
end
local function unhover(slot)
	slot.mouseOver = false
	slot.scripts.OnLeave(slot)
	for _, fn in ipairs(slot.hooks and slot.hooks.OnLeave or {}) do fn(slot) end
end
local function alt(on)
	W.modified = W.modified or {}
	W.modified.SHOWITEMFLYOUT = on or nil
	fire("MODIFIER_STATE_CHANGED")
	if flyout():IsShown() then runOnUpdate(flyout()) end   -- the game runs it only while shown
	syncFly()
end
local function flyEntries()
	local out = {}
	for _, b in ipairs(flyout().buttons) do
		if b:IsShown() then out[#out + 1] = type(b.entry) == "number" and string.format("%x", b.entry) or b.entry end
	end
	return table.concat(out, ",")
end
local function flyClick(entry)
	for _, b in ipairs(flyout().buttons) do
		if b:IsShown() and (b.entry == entry) then b.scripts.OnClick(b) return end
	end
	error("no entry " .. tostring(entry))
end
local BAG = 0x00300000

test("flyout: Alt over a slot lists the bag items for it, the worn one left out, Place in bags first; letting go closes it", function()
	gear()
	press("C")
	local p = gearPage()
	local head = p.slots.HeadSlot
	W.fits[1] = { [ITEM_INVENTORY_LOCATION_PLAYER + 1] = 9001, [BAG + 5] = 1, [BAG + 2] = 2 }
	W.at[BAG + 2], W.at[BAG + 5] = { texture = 201, quality = 3 }, { texture = 202, broken = true }
	hover(head)
	eq(shown(flyout()), false, "no Alt: no flyout")
	alt(true)
	eq(shown(flyout()), true, "Alt over the slot: shown")
	eq(flyEntries(), "bags,300002,300005", "Place in bags, then the bag items in order, the worn one left out")
	local b = flyout().buttons
	eq(b[1].shownTexture, "Interface\\PaperDollInfoFrame\\UI-GearManager-ItemIntoBag", "the game's art")
	eq(b[2].shownTexture .. " " .. b[2].shownQuality, "201 3", "the item's icon and quality")
	eq(b[3].tint[2], 0, "a broken item red")
	eq(GameTooltip.owner, flyout(), "the slot's tooltip beside the flyout")
	b[2].scripts.OnEnter(b[2])
	eq(GameTooltip.bagItem, BAG + 2, "an item's own tooltip")
	b[1].scripts.OnEnter(b[1])
	eq(GameTooltip.text, "Place in bags", "the game's text")
	alt(false)
	eq(shown(flyout()), false, "Alt let go: closed")
	eq(GameTooltip.owner, head, "the slot's tooltip back on the slot")
	unhover(head)
	alt(true)
	eq(shown(flyout()), false, "Alt away from a slot: nothing")
	alt(false)
	W.inv[0] = { texture = 102 }
	W.fits[0] = { [BAG + 3] = 5 }
	hover(p.slots.AmmoSlot)
	alt(true)
	eq(shown(flyout()), false, "never for ammo")
	alt(false)
	unhover(p.slots.AmmoSlot)
	hover(p.slots.NeckSlot)
	alt(true)
	eq(shown(flyout()), false, "an empty slot with nothing to put on: nothing")
end)

test("flyout: a click puts the item on or the worn one in the bags, as the game does; in combat only where the game allows", function()
	gear()
	press("C")
	local p = gearPage()
	W.fits[1] = { [BAG + 2] = 2 }
	W.at[BAG + 2] = { texture = 201 }
	hover(p.slots.HeadSlot)
	alt(true)
	flyClick(BAG + 2)
	eq(W.actions[1], "equip " .. (BAG + 2) .. " 1", "the game's equip")
	flyClick("bags")
	eq(W.actions[2], "unequip 1", "the game's unequip")
	W.combat = true
	flyClick(BAG + 2)
	eq(#W.actions .. " " .. W.errors[#W.errors], "2 locked out", "the head is locked in combat")
	W.combat = false
	alt(false)
	unhover(p.slots.HeadSlot)
	W.inv[16] = { texture = 301 }
	W.fits[16] = { [BAG + 7] = 7 }
	W.at[BAG + 7] = { texture = 302 }
	W.combat = true
	hover(p.slots.MainHandSlot)
	alt(true)
	flyClick(BAG + 7)
	eq(W.actions[3], "equip " .. (BAG + 7) .. " 16", "a weapon swaps in combat")
	W.combat = false
end)

test("flyout: pages of twenty, kept over a bag refresh; hidden when the tab or window goes", function()
	gear()
	press("C")
	local p = gearPage()
	W.fits[1] = {}
	for i = 1, 23 do W.fits[1][BAG + i] = i W.at[BAG + i] = { texture = 400 + i } end
	hover(p.slots.HeadSlot)
	alt(true)
	local f = flyout()
	eq(select(2, flyEntries():gsub(",", ",")) + 1, 20, "a page of twenty")
	eq(shown(f.nav) and f.next:IsEnabled() and not f.prev:IsEnabled(), true, "more to come")
	f.next.scripts.OnClick(f.next)
	eq(flyEntries(), "300014,300015,300016,300017", "the rest on page two")
	eq(f.prev:IsEnabled() and not f.next:IsEnabled(), true, "back only")
	W.fits[1][BAG + 23], W.at[BAG + 23] = nil, nil
	fire("BAG_UPDATE")
	runOnUpdate(f)
	eq(flyEntries(), "300014,300015,300016", "refreshed once on the next frame, still page two")
	for i = 14, 22 do W.fits[1][BAG + i] = nil end
	fire("UNIT_INVENTORY_CHANGED", "player")
	runOnUpdate(f)
	eq(shown(f.nav), false, "one page left: no page buttons")
	eq(select(2, flyEntries():gsub(",", ",")) + 1, 14, "back on its only page")
	press("C")
	eq(shown(f), false, "the window closed: gone")
	syncFly()
	fire("BAG_UPDATE")
	eq(f.stale, nil, "no longer listening")
end)

test("flyout: while a set is picked, ignore or unignore the slot; the change survives repaints, turns Save on even for the worn set, and is what Save stores", function()
	local p, s = openSets()
	W.fits[1] = { [BAG + 2] = 2 }
	W.at[BAG + 2] = { texture = 201 }
	hover(p.slots.HeadSlot)
	alt(true)
	eq(flyEntries(), "bags,300002", "no set picked: no ignore entry")
	alt(false)
	onSet(s, 3, "OnClick")   -- the worn set
	eq(s.save:IsEnabled(), false, "worn and unchanged: no Save")
	alt(true)
	eq(flyEntries(), "bags,ignore,300002", "the ignore entry")
	flyClick("ignore")
	eq(W.sounds[#W.sounds], 856, "the game's sound")
	eq(ignoredSlots(p), "HeadSlot", "marked")
	eq(flyEntries(), "bags,unignore,300002", "now it can be taken back")
	eq(s.save:IsEnabled(), true, "Save on for the change")
	fire("BAG_UPDATE")
	runOnUpdate(s)
	fire("EQUIPMENT_SETS_CHANGED")
	eq(ignoredSlots(p), "HeadSlot", "kept over repaints")
	local stored
	C_EquipmentSet.SaveEquipmentSet = function(id) stored = id .. ":" .. tostring(W.ignoring[1]) end
	s.save.scripts.OnClick(s.save)
	advance(0)
	HB.Test.Answer(true)
	eq(stored, "3:true", "saved with the head left out")
	eq(s.save:IsEnabled(), false, "saved: no Save for the worn set")
	alt(false)
	unhover(p.slots.HeadSlot)
	onSet(s, 7, "OnClick")
	eq(ignoredSlots(p), "ShirtSlot", "its stored left-out slot")
	hover(p.slots.ShirtSlot)
	alt(true)
	eq(flyEntries(), "unignore", "nothing worn, nothing to put on: only the entry")
	flyClick("unignore")
	eq(ignoredSlots(p), "", "taken back")
	fire("BAG_UPDATE")
	runOnUpdate(s)
	eq(ignoredSlots(p), "", "kept")
	onSet(s, 7, "OnClick")
	eq(ignoredSlots(p), "ShirtSlot", "a new pick drops the change")
end)

test("flyout: a swap to another set drops the old set's save question and its changes", function()
	local p, s = openSets()
	onSet(s, 7, "OnClick")
	hover(p.slots.HeadSlot)
	alt(true)
	flyClick("ignore")
	s.save.scripts.OnClick(s.save)
	advance(0)
	eq(W.popup and W.popup.text, "Save Tank?", "asked")
	fire("EQUIPMENT_SWAP_FINISHED", true, 9)
	advance(0)
	eq(W.popup, nil, "the question went")
	local done = #W.setCalls
	HB.Test.Answer(true)
	eq(#W.setCalls, done, "nothing saved")
	eq(ignoredSlots(p), "", "the new set's own left-out slots")
	eq(s.selected, 9, "the new set picked")
end)

test("flyout: in the set editor the ignore entry is there too, and closing the editor keeps nothing pending", function()
	local p, s = openSets()
	s.new.scripts.OnClick(s.new)
	hover(p.slots.HeadSlot)
	alt(true)
	eq(flyEntries(), "bags,ignore", "editing: the entry")
	flyClick("ignore")
	eq(ignoredSlots(p), "HeadSlot,ShirtSlot,TabardSlot", "marked with the new set's defaults")
	eq(s.pending, nil, "nothing picked: not pending")
	alt(false)
	s.editor.cancel.scripts.OnClick(s.editor.cancel)
	eq(ignoredSlots(p), "", "dropped with the editor")
end)

test("flyout: its ignore entry follows the sets view; a stale one does nothing", function()
	local p, s = openSets()
	onSet(s, 7, "OnClick")
	hover(p.slots.HeadSlot)
	alt(true)
	eq(flyEntries(), "bags,ignore", "the entry")
	local stale
	for _, b in ipairs(flyout().buttons) do if b.entry == "ignore" then stale = b end end
	p.sideButtons.stats.scripts.OnClick(p.sideButtons.stats)
	stale.scripts.OnClick(stale)   -- clicked before the next frame
	eq(next(W.ignoring), nil, "the game's flags untouched")
	eq(s.pending, nil, "nothing pending")
	eq(flyEntries(), "bags", "relisted without it")
	p.sideButtons.sets.scripts.OnClick(p.sideButtons.sets)
	onSet(s, 7, "OnClick")
	W.fits[1] = { [BAG + 2] = 2 }
	W.at[BAG + 2] = { texture = 201 }
	alt(false)
	alt(true)
	eq(flyEntries(), "bags,ignore,300002", "back")
	p.sideButtons.stats.scripts.OnClick(p.sideButtons.stats)
	runOnUpdate(flyout())
	eq(flyEntries(), "bags,300002", "the next frame drops the entry")
end)

test("flyout: renaming another set picks it with its own left-out slots, not the pending ones", function()
	local p, s = openSets()
	onSet(s, 7, "OnClick")
	hover(p.slots.HeadSlot)
	alt(true)
	flyClick("ignore")
	alt(false)
	eq(ignoredSlots(p), "HeadSlot,ShirtSlot", "Tank with a pending change")
	local r = setRow(s, 9)
	r.edit.scripts.OnClick(r.edit)
	typeName(s.editor, "Pvp2")
	s.editor.ok.scripts.OnClick(s.editor.ok)
	eq(s.selected .. " " .. tostring(s.pending), "9 nil", "Pvp picked, nothing pending")
	eq(ignoredSlots(p), "", "Pvp's own left-out slots")
	onSet(s, 7, "OnClick")
	hover(p.slots.HeadSlot)
	alt(true)
	flyClick("ignore")
	alt(false)
	r = setRow(s, 7)
	r.edit.scripts.OnClick(r.edit)
	typeName(s.editor, "Tank2")
	s.editor.ok.scripts.OnClick(s.editor.ok)
	eq(tostring(s.pending) .. " " .. ignoredSlots(p), "true HeadSlot,ShirtSlot", "renaming the picked set keeps its change")
end)

test("flyout: a slot the game stops showing takes its flyout and the modifier watch with it", function()
	gear()
	press("C")
	local p = gearPage()
	local ranged = p.slots.RangedSlot
	W.inv[18] = { texture = 501 }
	hover(ranged)
	alt(true)
	eq(shown(flyout()), true, "open")
	W.rangedShown = false
	press("C") press("C")
	eq(shown(ranged), false, "the slot gone")
	for _, fn in ipairs(ranged.hooks.OnHide) do fn(ranged) end   -- as the game runs it
	syncFly()
	eq(shown(flyout()), false, "its flyout gone")
	eq(gearPage().flyoutWatch.slot, nil, "no longer watching it")
end)
