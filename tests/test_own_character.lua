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
	function ShowUIPanel(p) p:Show() end
	function HideUIPanel(p) if not W.combat and not (p == f and W.panelStays) then p:Hide() end end
	W.ruleOff = false
	Enum.GameRule = { CharacterPanelDisabled = 7 }
	C_GameRules = { IsGameRuleActive = function() return W.ruleOff end }
	function ToggleCharacter(tab, onlyShow)
		calls[#calls + 1] = tab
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
		function t:SetOwner() end
		function t:Show() tips[name] = self end
		function t:Hide() end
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
local function pressU()
	local o = W.overrides and W.overrides.U
	if o then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) else ToggleCharacter("ReputationFrame") end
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

test("on: U opens ours on reputation, U again closes it; C stays the game's", function()
	start(true)
	eq(W.overrides.U.button, "HaploBoxOwnCharacterKeyreputation", "U bound to ours, set out of combat")
	eq(W.overrides.C, nil, "C left to the game until the gear tab is ours")
	pressU()
	eq(shown(ours()), true, "ours")
	eq(ours().tab, "reputation", "on reputation")
	eq(shown(CharacterFrame), false, "not the game's")
	pressU()
	eq(shown(ours()), false, "U again: closed")
end)

test("the game's way in, out of combat: its window closed through HideUIPanel, ours on its page", function()
	start(true)
	ToggleCharacter("ReputationFrame")
	eq(shown(CharacterFrame), false, "the game's closed")
	eq(shown(ours()), true, "ours")
	eq(ours().tab, "reputation", "the same page")
end)

test("the gear page stays the game's, and closes ours", function()
	start(true)
	pressU()
	ToggleCharacter("PaperDollFrame")
	eq(shown(CharacterFrame), true, "the game's gear page")
	eq(shown(ours()), false, "ours closed: one window")
end)

test("the game's reputation tab clicked in its window: ours takes over", function()
	start(true)
	ToggleCharacter("PaperDollFrame")
	ToggleCharacter("ReputationFrame", true)
	eq(shown(CharacterFrame), false, "the game's closed")
	eq(shown(ours()), true, "ours on reputation")
end)

test("U with the game's gear page open: out of combat ours replaces it; in combat the game's switches", function()
	start(true)
	ToggleCharacter("PaperDollFrame")
	pressU()
	eq(shown(CharacterFrame), false, "out of combat: the game's closed")
	eq(shown(ours()), true, "ours")
	ours():Hide()
	ToggleCharacter("PaperDollFrame")
	W.combat = true
	pressU()
	eq(CharacterFrame.activeSubframe, "ReputationFrame", "in combat: the game's own window on its reputation page")
	eq(shown(CharacterFrame), true, "still the game's")
	eq(shown(ours()), false, "ours not over it")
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

test("Shift with U: the game's window", function()
	start(true)
	W.shift = true
	pressU()
	eq(shown(CharacterFrame), true, "the game's")
	eq(shown(ours()), false, "not ours")
end)

test("switched off in combat: the key goes to the game's until combat ends, then it is the game's again", function()
	start(true)
	W.combat = true
	HB.SetOption("owReputation", false)
	eq(W.overrides.U ~= nil, true, "the override stays until combat ends")
	pressU()
	eq(calls[#calls], "ReputationFrame", "passed to the game's opener")
	eq(shown(ours()), false, "not ours")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.U, nil, "cleared after combat")
end)

test("ours: Character opens the game's gear page; Game window the game's reputation page", function()
	start(true)
	pressU()
	ours().tabs.character.scripts.OnClick(ours().tabs.character)
	eq(shown(ours()), false, "ours closed")
	eq(CharacterFrame.activeSubframe, "PaperDollFrame", "the game's gear page")
	HideUIPanel(CharacterFrame)
	pressU()
	ours().gameButton.scripts.OnClick(ours().gameButton)
	eq(shown(CharacterFrame), true, "the game's window")
	eq(CharacterFrame.activeSubframe, "ReputationFrame", "on reputation")
	eq(shown(ours()), false, "ours closed")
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

test("skills: the game's skills tab opens ours there; class skills and sub-lines hidden; the first line chosen", function()
	start(true, { owSkills = true })
	ToggleCharacter("SkillsFrame")
	eq(shown(CharacterFrame), false, "the game's closed")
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
	ToggleCharacter("SkillsFrame")
	local p = skillPage().pane
	eq(p.title.text, "Swords", "its name")
	-- level 10 (stub): same level 50 - 295 = 245 points over: +9.80%; boss 315 - 295 = 20 under: -0.80%
	eq(p.text.text, "Swords.\n\nSame level\nhit +9.80% crit +9.80%\n\nBoss\nhit -0.80% crit -0.80% glance 40% at 15%", "the weapon lines")
	local b = skillRow("Bows")
	b.scripts.OnClick(b)
	eq(p.text.text:find("ranged hit %-0%.60%%") ~= nil, true, "a ranged weapon's lines")
end)

test("per-page switches: skills on, reputation off: U and the game's reputation stay the game's", function()
	start(true, { owSkills = true, owReputation = false })
	eq(W.overrides and W.overrides.U, nil, "U not taken")
	ToggleCharacter("ReputationFrame")
	eq(shown(CharacterFrame), true, "the game's reputation")
	eq(shown(ours()), false, "not ours")
	HideUIPanel(CharacterFrame)
	ToggleCharacter("SkillsFrame")
	ours().tabs.reputation.scripts.OnClick(ours().tabs.reputation)
	eq(shown(ours()), false, "our Reputation tab, off: ours closes")
	eq(CharacterFrame.activeSubframe, "ReputationFrame", "the game's reputation page")
end)

test("reputation switched off while ours shows it, skills still on: ours closes; a stale U in combat goes to the game's", function()
	start(true, { owSkills = true })
	pressU()
	eq(ours().tab, "reputation", "ours on reputation")
	W.combat = true
	HB.SetOption("owReputation", false)
	eq(shown(ours()), false, "ours closed")
	eq(W.overrides.U ~= nil, true, "the override waits for combat's end")
	pressU()
	eq(calls[#calls], "ReputationFrame", "the stale key goes to the game's opener")
	eq(shown(ours()), false, "ours not reopened")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.U, nil, "cleared after combat")
end)

test("ours shown on one tab, another way in switches it and fills that page at once", function()
	start(true, { owSkills = true })
	pressU()
	ToggleCharacter("SkillsFrame")
	eq(ours().tab, "skills", "on skills")
	eq(skillRows(), "Weapon Skills >Swords >Bows >Defense", "the skills list filled")
	ours():Hide()
	ToggleCharacter("SkillsFrame")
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
local function pressK()
	local o = W.overrides.K
	_G[o.button].scripts.OnClick(_G[o.button], o.mouse, true)
end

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

test("currency: the game's ways in (its tab, the backpack's ToggleTokenFrame) open ours", function()
	start(true, { owCurrency = true })
	CharacterFrame:ToggleTokenFrame()
	eq(shown(CharacterFrame), false, "the game's closed")
	eq(ours().tab, "currency", "ours on currency")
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
	local o = W.overrides[W.bindings.TOGGLECHARACTER4[1]]
	_G[o.button].scripts.OnClick(_G[o.button], o.mouse, true)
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
	ToggleCharacter("PVPRankFrame")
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
	ToggleCharacter("PVPRankFrame")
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

test("statistics: the game's statistics tab opens ours; categories under parents, values, and a fold kept", function()
	start(true, { owStatistics = true })
	ToggleCharacter("StatisticsFrame")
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

test("the six tabs fit inside the window", function()
	start(true, { owStatistics = true })
	ToggleCharacter("StatisticsFrame")
	local w = ours()
	local last = w.tabs.statistics
	eq(last.point[2] + last:GetWidth() <= 600 - 10, true, "the last tab ends inside")
	eq(w.tabs.character.point[2] >= 64, true, "right of the portrait")
end)

test("list rows indent by depth; the value column stays", function()
	start(true, { owStatistics = true })
	ToggleCharacter("StatisticsFrame")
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
