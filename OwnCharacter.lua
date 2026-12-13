-- The character window as a HaploBox window (part: Own windows), after the game's Camelot
-- CharacterFrame: the player's name, level and class with a square portrait, and its tabs.
-- Only the tabs switched on show. The gear tab: the slots, the model and its drops. The
-- reputation tab follows the game's ReputationFrame: the faction list with its headers (folded
-- through the game's own header state), standing bars by kind (standard, friendship, renown,
-- paragon), at war, and the chosen faction's pane: standing, description, account-wide, At war,
-- Inactive and Show as experience bar.
local HB = HaploBox
local S = HB.Style

local W, H, ROW = 600, 500, 22
local LIST_W = 340

local win

-- ---------------------------------------------------------------- reputation
-- blizzard: own-character
local function factions()
	local out = {}
	for i = 1, C_Reputation.GetNumFactions() or 0 do
		local d = C_Reputation.GetFactionDataByIndex(i)
		if d then
			d.factionIndex = i
			out[#out + 1] = d
		end
	end
	return out
end

-- a game list as a tree (factions, skills, currencies): each line goes under the nearest
-- earlier header of a lower depth; key names the line's index field, depth(line) its depth
local MAX_DEPTH = 8
local function nodes(items, key, depth)
	local top, open = {}, {}   -- open[n]: the last header at depth n - 1
	for _, d in ipairs(items) do
		local node = { key = d[key], data = d, children = {} }
		local level, parent = depth(d), nil
		for n = level, 1, -1 do
			if open[n] then parent = open[n] break end
		end
		table.insert(parent and parent.children or top, node)
		if d.isHeader then
			open[level + 1] = node
			for n = level + 2, MAX_DEPTH do open[n] = nil end
		end
	end
	return top
end

-- the factions' and skills' depth: a top header, a sub-header or a line under a top header,
-- a line under a sub-header
local function childDepth(d)
	if d.isHeader then return d.isChild and 1 or 0 end
	return d.isChild and 2 or 1
end

local function selectable(d) return d and d.factionID > 0 and not (d.isHeader and not d.isChild) end

local function selectFirst()
	local i = C_Reputation.GetSelectedFaction()
	if i and i > 0 and selectable(C_Reputation.GetFactionDataByIndex(i)) then return end
	for _, d in ipairs(factions()) do
		if selectable(d) then C_Reputation.SetSelectedFaction(d.factionIndex) return end
	end
end

-- the standing bar as the game's initialisers fill it: min, max, value, colour, standing text
-- blizzard: own-character
local function standing(d)
	local friend = C_GossipInfo.GetFriendshipReputation(d.factionID)
	if friend and friend.friendshipFactionID > 0 then
		local top = friend.nextThreshold == nil
		local lo, hi, v = friend.reactionThreshold, friend.nextThreshold, friend.standing
		if top then lo, hi, v = 0, 1, 1 end
		return hi - lo, v - lo, FACTION_BAR_COLORS[5], friend.reaction, not top
	end
	if C_Reputation.IsMajorFaction(d.factionID) then
		local major = C_MajorFactions.GetMajorFactionData(d.factionID)
		local top = C_MajorFactions.HasMaximumRenown(d.factionID)
		local hi, v = 0, 0
		if top then hi, v = 1, 1 elseif major then hi, v = major.renownLevelThreshold, major.renownReputationEarned end
		local c = BLUE_FONT_COLOR
		return hi, v, { r = c.r, g = c.g, b = c.b }, RENOWN_LEVEL_LABEL:format(major and major.renownLevel or 0), not top
	end
	local top = d.reaction == MAX_REPUTATION_REACTION
	local lo, hi, v = d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding
	if top then lo, hi, v = 0, 1, 1 end
	return hi - lo, v - lo, FACTION_BAR_COLORS[d.reaction], GetText("FACTION_STANDING_LABEL" .. d.reaction, UnitSex("player")), not top
end

-- a bar with its text; progress (if any) shows instead while the mouse is over it
local function paint(bar, hi, v, c, text, progress)
	bar:SetMinMaxValues(0, math.max(hi, 1))
	bar:SetValue(v)
	if c then bar:SetStatusBarColor(c.r, c.g, c.b) end
	bar.standing, bar.progress = text, progress
	bar.text:SetText(bar.hot and progress or text)
end

local function paintBar(bar, d)
	local hi, v, c, text, counts = standing(d)
	paint(bar, hi, v, c, text, counts and ("%s / %s"):format(BreakUpLargeNumbers(v), BreakUpLargeNumbers(hi)) or nil)
end

-- blizzard: own-character
local function paragon(d)
	if not C_Reputation.IsFactionParagonForCurrentPlayer(d.factionID) then return nil end
	local value, threshold, _, pending, tooLow = C_Reputation.GetFactionParagonInfo(d.factionID)
	return { value = value, threshold = threshold, ready = pending and not tooLow }
end

local refresh

-- the parts every list row shares: its fold mark, name and colour (a top header in the accent)
local INDENT = 14   -- a level deeper in a list
local function fillTreeRow(row, d, depth)
	local x = depth * INDENT
	row.fold:SetPoint("LEFT", 2 + x, 0)
	row.icon:SetPoint("LEFT", 18 + x, 0)
	row.name:SetPoint("LEFT", (row.icon:IsShown() and 38 or 18) + x, 0)
	row.fold:SetShown(d.isHeader)
	row.toggle:SetText(d.isCollapsed and "+" or "-")
	row.name:SetText(d.name or "")
	if d.isHeader and not d.isChild then row.name:SetTextColor(S.Color("accent")) else row.name:SetTextColor(1, 1, 1) end
end

local function fillFaction(row, node, depth)
	local d = node.data
	local header = d.isHeader
	fillTreeRow(row, d, depth)
	if d.atWarWith and not header then row.name:SetTextColor(1, 0.25, 0.25) end
	local withBar = not header or d.isHeaderWithRep
	row.bar:SetShown(withBar)
	if withBar then paintBar(row.bar, d) end
	local p = withBar and paragon(d)
	row.mark:SetText((p and (p.ready and "P!" or "P") or "") .. (C_Reputation.IsAccountWideReputation(d.factionID) and " A" or ""))
	row.selected:SetShown(d.factionIndex == C_Reputation.GetSelectedFaction())
end

-- a friendship's ranks and text, as the game's friendship tooltip
-- blizzard: own-character
local function friendshipTooltip(row, d)
	local friend = C_GossipInfo.GetFriendshipReputation(d.factionID)
	if not (friend and friend.friendshipFactionID > 0) then return false end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local ranks = C_GossipInfo.GetFriendshipReputationRanks(friend.friendshipFactionID)
	local title = friend.name
	if ranks.maxLevel > 0 then title = ("%s (%d / %d)"):format(title, ranks.currentLevel, ranks.maxLevel) end
	GameTooltip_SetTitle(GameTooltip, title, HIGHLIGHT_FONT_COLOR)
	ReputationUtil.TryAppendAccountReputationLineToTooltip(GameTooltip, d.factionID)
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip:AddLine(friend.text, nil, nil, nil, true)
	if friend.nextThreshold then
		GameTooltip_AddHighlightLine(GameTooltip, ("%s (%d / %d)"):format(friend.reaction,
			friend.standing - friend.reactionThreshold, friend.nextThreshold - friend.reactionThreshold), true)
	else
		GameTooltip_AddHighlightLine(GameTooltip, friend.reaction, true)
	end
	GameTooltip:Show()
	return true
end

-- blizzard: own-character
local function factionTooltip(row, d)
	if d.isHeader and not d.isHeaderWithRep then return end
	if friendshipTooltip(row, d) then return end
	if paragon(d) then   -- the rewards, as the game's paragon tooltip
		GameTooltip_SetDefaultAnchor(EmbeddedItemTooltip, row)
		ReputationUtil.AddParagonRewardsToTooltip(EmbeddedItemTooltip, d.factionID)
		EmbeddedItemTooltip:Show()
		return
	end
	if C_Reputation.IsAccountWideReputation(d.factionID) then   -- ours: what the A mark means
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, d.name, HIGHLIGHT_FONT_COLOR)
		ReputationUtil.TryAppendAccountReputationLineToTooltip(GameTooltip, d.factionID)
		GameTooltip:Show()
	end
end

-- a list row: k.fold(data) folds a header (its own button), k.click(data) on the row,
-- k.enter(row, data) its tooltip
local function treeRow(row, k)
	row.selected = row:CreateTexture(nil, "BACKGROUND")
	row.selected:SetAllPoints()
	row.selected:SetColorTexture(1, 1, 1, 0.08)
	-- a header's own fold button: a sub-header with its own standing is chosen by its row
	row.fold = CreateFrame("Button", nil, row)
	row.fold:SetSize(16, 16)
	row.fold:SetPoint("LEFT", 2, 0)
	row.toggle = S.Text(row.fold, 14)
	row.toggle:SetPoint("CENTER")
	row.fold:SetScript("OnClick", function()
		k.fold(row.node.data)
		refresh()
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")   -- a currency's
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 18, 0)
	row.icon:Hide()
	row.name = S.Text(row, 12)
	row.name:SetPoint("LEFT", 18, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -150, 0)
	row.name:SetJustifyH("LEFT")
	row.bar = HB.Kit.Bar(row, { 1, 1, 1 }, { 0, 0, 0, 0.5 })
	row.bar:SetSize(130, 14)
	row.bar:SetPoint("RIGHT", -14, 0)
	row.bar.text = S.Text(row.bar, 10)
	row.bar.text:SetPoint("CENTER")
	row.mark = S.Text(row, 10)
	row.mark:SetPoint("RIGHT", row.bar, "LEFT", -4, 0)
	row.count = S.Text(row, 12)   -- a currency's amount, in the bar's place
	row.count:SetPoint("RIGHT", -14, 0)
	row:SetScript("OnEnter", function(self)
		self.bar.hot = true
		if self.bar:IsShown() then self.bar.text:SetText(self.bar.progress or self.bar.standing) end
		if k.enter then k.enter(self, self.node.data) end
	end)
	row:SetScript("OnLeave", function(self)
		self.bar.hot = false
		if self.bar:IsShown() then self.bar.text:SetText(self.bar.standing) end
		GameTooltip:Hide()
		EmbeddedItemTooltip_Hide(EmbeddedItemTooltip)
	end)
	row:SetScript("OnClick", function(self)
		k.click(self.node.data)
		refresh()
	end)
end

-- blizzard: own-character
local function foldFaction(d)
	if d.isCollapsed then C_Reputation.ExpandFactionHeader(d.factionIndex) else C_Reputation.CollapseFactionHeader(d.factionIndex) end
end

-- a sub-header with its own standing is chosen by its row and folded by its button
local FACTION_ROW = { fold = foldFaction, enter = factionTooltip, click = function(d)
	if d.isHeader and not d.isHeaderWithRep then foldFaction(d) else C_Reputation.SetSelectedFaction(d.factionIndex) end   -- blizzard: own-character
end }

local function check(parent, label, y, click)
	local t = HB.UI.Toggle(parent)
	t:SetPoint("TOPLEFT", 8, y)
	t.label = S.Text(parent, 12)
	t.label:SetPoint("LEFT", t, "RIGHT", 6, 0)
	t.label:SetText(label)
	t:SetScript("OnClick", click)
	return t
end

-- a page: its tree list on the left (rows of kind k, filled by fill) and the chosen line's pane
-- (title, bar, text) on the right
local function listPage(page, k, fill)
	page.list = HB.UI.TreeList(page, { rowHeight = ROW, make = function(row) treeRow(row, k) end, fill = fill })
	page.list:SetPoint("TOPLEFT", 0, 0)
	page.list:SetPoint("BOTTOMLEFT", 0, 0)
	page.list:SetWidth(LIST_W)
	local pane = CreateFrame("Frame", nil, page)
	pane:SetPoint("TOPLEFT", page.list, "TOPRIGHT", 18, 0)
	pane:SetPoint("BOTTOMRIGHT")
	page.pane = pane
	pane.title = S.Text(pane, 14)
	pane.title:SetPoint("TOPLEFT", 8, -4)
	pane.title:SetPoint("RIGHT", -4, 0)
	pane.title:SetJustifyH("LEFT")
	pane.bar = HB.Kit.Bar(pane, { 1, 1, 1 }, { 0, 0, 0, 0.5 })
	pane.bar:SetPoint("TOPLEFT", 8, -26)
	pane.bar:SetPoint("RIGHT", -8, 0)
	pane.bar:SetHeight(16)
	pane.bar.text = S.Text(pane.bar, 10)
	pane.bar.text:SetPoint("CENTER")
	pane.text = S.Text(pane, 11)
	pane.text:SetPoint("TOPLEFT", 8, -50)
	pane.text:SetPoint("RIGHT", -8, 0)
	pane.text:SetJustifyH("LEFT")
	pane.text:SetWordWrap(true)
	return pane
end

-- blizzard: own-character
local function buildReputation(page)
	local pane = listPage(page, FACTION_ROW, fillFaction)
	pane.atWar = check(pane, "At war", -200, function()
		C_Reputation.ToggleFactionAtWar(C_Reputation.GetSelectedFaction())
		refresh()
	end)
	pane.inactive = check(pane, "Inactive", -224, function(self)
		local i = C_Reputation.GetSelectedFaction()
		local d = C_Reputation.GetFactionDataByIndex(i)
		C_Reputation.SetFactionActive(i, not self:GetChecked())
		-- the list moved: the same faction chosen again by its ID
		C_Reputation.SetSelectedFaction(0)
		for _, f in ipairs(factions()) do
			if d and f.factionID == d.factionID then C_Reputation.SetSelectedFaction(f.factionIndex) end
		end
		refresh()
	end)
	pane.watch = check(pane, "Show as experience bar", -248, function(self)
		C_Reputation.SetWatchedFactionByIndex(self:GetChecked() and C_Reputation.GetSelectedFaction() or 0)
		refresh()
	end)
end

-- blizzard: own-character
local function refreshPane(pane)
	local i = C_Reputation.GetSelectedFaction()
	local d = i and i > 0 and C_Reputation.GetFactionDataByIndex(i)
	local shown = selectable(d) and (not d.isHeader or d.isHeaderWithRep) or false
	for _, c in ipairs({ pane.bar, pane.atWar, pane.inactive, pane.watch }) do c:SetShown(shown) end
	pane.atWar.label:SetShown(shown)
	pane.inactive.label:SetShown(shown)
	pane.watch.label:SetShown(shown)
	if not shown then
		pane.title:SetText("Choose a faction")
		pane.text:SetText("")
		return
	end
	paintBar(pane.bar, d)
	pane.title:SetText(d.name .. "  " .. (pane.bar.standing or ""))
	local lines = { d.description or "" }
	if C_Reputation.IsAccountWideReputation(d.factionID) then lines[#lines + 1] = "|cff19ff19Account-wide|r" end
	pane.text:SetText(table.concat(lines, "\n\n"))
	local canWar = d.canToggleAtWar and not d.isHeader
	pane.atWar:SetChecked(d.atWarWith)
	pane.atWar:SetEnabled(canWar)
	pane.atWar.label:SetTextColor(canWar and 1 or 0.5, canWar and 0.25 or 0.5, canWar and 0.25 or 0.5)
	pane.inactive:SetChecked(not C_Reputation.IsFactionActive(i))
	pane.inactive:SetEnabled(d.canSetInactive)
	pane.watch:SetChecked(d.isWatched)
	for _, t in ipairs({ pane.atWar, pane.inactive, pane.watch }) do t:Paint() end
end

-- ---------------------------------------------------------------- skills
-- after the game's Camelot SkillsFrame: the skill lines (class skills hidden), their rank bars,
-- and the chosen line's pane with, for a weapon skill, the hit and crit against the same level
-- and a raid boss
local SKILL_RANKS_PER_LEVEL, BOSS_LEVEL, DEFENSE = 5, 63, 95
local HIDDEN_CATEGORY = 7   -- class skills
local WEAPONS = {   -- weapon skill line -> ranged
	[43] = false, [44] = false, [45] = true, [46] = true, [54] = false, [55] = false, [136] = false,
	[160] = false, [172] = false, [173] = false, [176] = true, [226] = true, [228] = true, [229] = false,
	[162] = false, [3014] = false,
}

-- blizzard: own-character
local function skills()
	local out = {}
	for i = 1, C_SkillInfo.GetNumSkillLines() do
		local s = C_SkillInfo.GetSkillLineInfo(i)
		local shown = s and s.parentSkillLineID == 0
			and not (s.isHeader and s.skillID == HIDDEN_CATEGORY) and not (not s.isHeader and s.skillLineCategoryID == HIDDEN_CATEGORY)
		if shown then
			s.skillIndex = i
			if s.skillID == DEFENSE then s.modifier = select(2, UnitDefenseSkill("player")) end
			out[#out + 1] = s
		end
	end
	return out
end

-- blizzard: own-character
local function selectFirstSkill()
	local i = C_SkillInfo.GetSelectedSkill()
	local s = i and i > 0 and C_SkillInfo.GetSkillLineInfo(i)
	if s and not s.isHeader then return end
	for _, line in ipairs(skills()) do
		if not line.isHeader then C_SkillInfo.SetSelectedSkill(line.skillIndex) return end
	end
end

local function paintSkill(bar, s)
	local text = s.modifier == 0 and ("%d / %d"):format(s.rank, s.maxRank)
		or ("%d |cff19ff19(+%d)|r / %d"):format(s.rank, s.modifier, s.maxRank)
	paint(bar, s.maxRank, s.rank, BLUE_FONT_COLOR, text)
end

local function fillSkill(row, node, depth)
	local s = node.data
	fillTreeRow(row, s, depth)
	local withBar = not s.isHeader or s.isChild   -- a sub-header shows its bar, as the game's
	row.bar:SetShown(withBar)
	if withBar then paintSkill(row.bar, s) end
	row.mark:SetText("")
	row.selected:SetShown(s.skillIndex == C_SkillInfo.GetSelectedSkill())   -- blizzard: own-character
end

-- blizzard: own-character
local function foldSkill(s)
	if s.isCollapsed then C_SkillInfo.ExpandSkillHeader(s.skillIndex) else C_SkillInfo.CollapseSkillHeader(s.skillIndex) end
end

-- headers fold by their row; a line is chosen
local SKILL_ROW = { fold = foldSkill, click = function(s)
	if s.isHeader then foldSkill(s) else C_SkillInfo.SetSelectedSkill(s.skillIndex) end   -- blizzard: own-character
end }

local function signed(v)
	if v == 0 then v = 0 end   -- no "-0.00%"
	return (v > 0 and "+" or "") .. ("%.2f%%"):format(v)
end

-- the game's weapon skill lines: 0.04% per point against the defense expected at a level
-- blizzard: own-character
local function weaponLines(s)
	local ranged = WEAPONS[s.skillID]
	if ranged == nil then return nil end
	local skill = s.rank + s.modifier
	local function chance(offset) return signed(((UnitLevel("player") + offset) * SKILL_RANKS_PER_LEVEL - skill) * -0.04) end
	local same = chance(0)
	local boss = chance(BOSS_LEVEL - UnitLevel("player"))
	local lines = { WEAPON_SKILL_DETAIL_SAME_LEVEL_HEADER,
		(ranged and WEAPON_SKILL_DETAIL_SAME_LEVEL_RANGED or WEAPON_SKILL_DETAIL_SAME_LEVEL):format(same, same), "",
		WEAPON_SKILL_DETAIL_BOSS_HEADER }
	if ranged then
		lines[#lines + 1] = WEAPON_SKILL_DETAIL_BOSS_RANGED:format(boss, boss)
	else
		local defense = BOSS_LEVEL * SKILL_RANKS_PER_LEVEL
		lines[#lines + 1] = WEAPON_SKILL_DETAIL_BOSS:format(boss, boss, ("%.0f%%"):format(GetGlancingBlowChance(skill, defense) * 100),
			("%.0f%%"):format(GetGlancingBlowPenalty(skill, defense) * 100))
	end
	return table.concat(lines, "\n")
end

local function buildSkills(page) listPage(page, SKILL_ROW, fillSkill) end

-- blizzard: own-character
local function refreshSkillPane(p)
	local i = C_SkillInfo.GetSelectedSkill()
	local s = i and i > 0 and C_SkillInfo.GetSkillLineInfo(i)
	if not s or s.isHeader then
		p.title:SetText(SKILL_DETAIL_SELECT_PROMPT)
		p.bar:Hide()
		p.text:SetText("")
		return
	end
	if s.skillID == DEFENSE then s.modifier = select(2, UnitDefenseSkill("player")) end
	p.bar:Show()
	paintSkill(p.bar, s)
	p.title:SetText(s.name)
	local weapon = weaponLines(s)
	p.text:SetText((s.description or "") .. (weapon and ("\n\n" .. weapon) or ""))
end

-- ---------------------------------------------------------------- currency
-- after the game's Camelot TokenFrame: the currency list under its headers, each line's icon and
-- amount (greyed at none), shown on the backpack or not, and the chosen currency's pane with its
-- caps, Unused, Show on backpack and the game's own transfer menu
local chosenID         -- the chosen currency's ID; its list index moves with every fold
local ourMenu          -- the currency ID of the game's transfer menu while ours opened it
local asked            -- the account currency data asked for while the page shows
local needsFirst       -- choose the first currency at the first repaint with data (the game's needsInitialSelection)

-- blizzard: own-character
local function currencies()
	local out = {}
	for i = 1, C_CurrencyInfo.GetCurrencyListSize() do
		local c = C_CurrencyInfo.GetCurrencyListInfo(i)
		if c then
			c.currencyIndex = i
			out[#out + 1] = c
		end
	end
	return out
end

local function currencyDepth(c) return c.currencyListDepth end

-- the chosen currency as the list has it now (nil: folded or filtered away)
local function chosenLine()
	if not chosenID then return nil end
	for _, c in ipairs(currencies()) do
		if not c.isHeader and c.currencyID == chosenID then return c end
	end
end

local function selectFirstCurrency() needsFirst = true end

-- blizzard: own-character
local function chooseFirstCurrency()
	needsFirst = nil
	if chosenID then return end
	for _, c in ipairs(currencies()) do
		if not c.isHeader then chosenID = c.currencyID return end
	end
end

-- the account currency data, asked once while the page shows (the game's button asks on show)
-- blizzard: own-character
local function askAccountData()
	if asked then return end
	asked = true
	C_CurrencyInfo.RequestCurrencyDataForAccountCharacters()
end

-- the game's transfer menu, closed only while it is still the one ours opened
-- blizzard: own-character
local function closeOurMenu()
	if ourMenu and CurrencyTransferMenu:IsShown() and CurrencyTransferMenu:GetCurrencyID() == ourMenu then
		HideUIPanel(CurrencyTransferMenu)
	end
	ourMenu = nil   -- a menu still open now (combat) is left to the game
end

-- the game's SetTokenWatched: no more than the backpack shows
-- blizzard: own-character
local function watch(index, on)
	if on then
		local most = BackpackTokenFrame:GetMaxTokensWatched()
		if GetNumWatchedTokens() >= most then
			UIErrorsFrame:AddMessage(TOO_MANY_WATCHED_TOKENS:format(most), 1.0, 0.1, 0.1, 1.0)
			return false
		end
	end
	C_CurrencyInfo.SetCurrencyBackpack(index, on)
	BackpackTokenFrame:Update()
	return true
end

local function fillCurrency(row, node, depth)
	local c = node.data
	row.icon:SetShown(not c.isHeader)
	fillTreeRow(row, c, depth)
	row.bar:Hide()
	row.count:SetShown(not c.isHeader)
	row.mark:SetText("")
	row.selected:SetShown(not c.isHeader and c.currencyID == chosenID)
	if c.isHeader then return end
	row.icon:SetTexture(c.iconFileID)
	row.count:SetText(BreakUpLargeNumbers(c.quantity))
	local grey = c.quantity <= 0
	for _, t in ipairs({ row.name, row.count }) do
		if grey then t:SetTextColor(0.5, 0.5, 0.5) else t:SetTextColor(1, 1, 1) end
	end
	-- B: shown on the backpack; W: account-wide, T: transferable
	row.mark:SetText((c.isShowInBackpack and "B" or "") .. (c.isAccountWide and " W" or c.isAccountTransferable and " T" or ""))
end

-- blizzard: own-character
local function currencyTooltip(row, c)
	if c.isHeader then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetCurrencyToken(c.currencyIndex)
	local lost = c.isAccountTransferable and c.transferPercentage and (100 - c.transferPercentage) or 0
	if lost > 0 then GameTooltip_AddNormalLine(GameTooltip, CURRENCY_TRANSFER_LOSS:format(math.ceil(lost))) end
	if c.isAccountWide then
		GameTooltip_AddNormalLine(GameTooltip, ACCOUNT_LEVEL_CURRENCY)
	elseif c.isAccountTransferable then
		GameTooltip_AddNormalLine(GameTooltip, ACCOUNT_TRANSFERRABLE_CURRENCY)
	end
	GameTooltip:Show()
end

-- blizzard: own-character
local function foldCurrency(c)
	C_CurrencyInfo.ExpandCurrencyList(c.currencyIndex, not c.isHeaderExpanded)
end

-- a header folds; a line links (chat link click), goes on or off the backpack (watch click), or
-- is chosen
-- blizzard: own-character
local CURRENCY_ROW = { fold = foldCurrency, enter = currencyTooltip, click = function(c)
	if c.isHeader then foldCurrency(c) return end
	if IsModifiedClick("CHATLINK") and HandleModifiedItemClick(C_CurrencyInfo.GetCurrencyListLink(c.currencyIndex)) then return end
	if IsModifiedClick("TOKENWATCHTOGGLE") then watch(c.currencyIndex, not c.isShowInBackpack) return end
	if c.currencyID ~= chosenID then closeOurMenu() end   -- the game's: another currency closes its menu
	chosenID = c.currencyID
end }

-- why the game's transfer button is off, in its words
-- blizzard: own-character
local function refusal(why)
	local E = Enum.AccountCurrencyTransferResult
	return ({
		[E.MaxQuantity] = CURRENCY_TRANSFER_DISABLED_MAX_QUANTITY,
		[E.NoValidSourceCharacter] = CURRENCY_TRANSFER_DISABLED_NO_VALID_SOURCES,
		[E.CannotUseCurrency] = CURRENCY_TRANSFER_DISABLED_UNMET_REQUIREMENTS,
		[E.TransactionInProgress] = CURRENCY_TRANSFER_IN_PROGRESS,
		[E.CurrencyTransferDisabled] = ERR_CURRENCY_TRANSFER_DISABLED,
	})[why]
end

local function buildCurrency(page)
	local pane = listPage(page, CURRENCY_ROW, fillCurrency)
	page.loading = S.Text(page, 12)
	page.loading:SetPoint("TOPLEFT", 8, -8)
	page.loading:SetText(RETRIEVING_DATA)
	pane.unused = check(pane, "Unused", -200, function(self)   -- blizzard: own-character
		local c = chosenLine()
		if c then C_CurrencyInfo.SetCurrencyUnused(c.currencyIndex, self:GetChecked()) end
		refresh()
	end)
	pane.backpack = check(pane, "Show on backpack", -224, function(self)
		local c = chosenLine()
		if not (c and watch(c.currencyIndex, self:GetChecked())) then self:SetChecked(false) end
		refresh()
	end)
	pane.transfer = HB.UI.Button(pane, CURRENCY_TRANSFER_TOGGLE_BUTTON_LABEL, 140, 20)
	pane.transfer:SetPoint("TOPLEFT", 8, -252)
	-- blizzard: own-character
	pane.transfer:SetScript("OnClick", function(self)
		if not self.currencyID then return end
		CurrencyTransferMenu:TriggerEvent(CurrencyTransferMenuMixin.Event.CurrencyTransferRequested, self.currencyID)
		if CurrencyTransferMenu:IsShown() then ourMenu = self.currencyID end
	end)
	pane.transfer:SetScript("OnEnter", function(self)
		if not self.refused then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_AddErrorLine(GameTooltip, self.refused)
		GameTooltip:Show()
	end)
	pane.transfer:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the menu closed (its own button, its close, the game): no longer ours to close
	CurrencyTransferMenu:HookScript("OnHide", function() ourMenu = nil end)   -- blizzard: own-character
end

-- the game's transfer button: shown for a transferable currency, enabled when it can go
-- blizzard: own-character
local function refreshTransfer(b, c)
	b.currencyID = c.currencyID
	askAccountData()
	local ready = C_CurrencyInfo.IsAccountCharacterCurrencyDataReady()
	local can, why = C_CurrencyInfo.CanTransferCurrency(c.currencyID)
	local enabled = ready and can and not C_CurrencyInfo.IsCurrencyTransferInProgress()
	b:SetEnabled(enabled)
	b.refused = not ready and RETRIEVING_DATA or (not can and why and refusal(why)) or nil
	b:SetShown(enabled or (C_CurrencyInfo.IsAccountTransferableCurrency(c.currencyID) and b.refused ~= nil))
end

-- blizzard: own-character
local function refreshCurrency(page)
	local ready = not C_CurrencyInfo.DoesCurrentFilterRequireAccountCurrencyData() or C_CurrencyInfo.IsAccountCharacterCurrencyDataReady()
	local p = page.pane
	page.loading:SetShown(not ready)
	page.list:SetShown(ready)
	p:SetShown(ready)
	if not ready then   -- the game's spinner: the list waits for the account data
		askAccountData()
		return
	end
	if needsFirst then chooseFirstCurrency() end
	page.list:SetNodes(nodes(currencies(), "currencyIndex", currencyDepth))
	local c = chosenLine()
	if chosenID and not c then   -- folded or filtered away (the game's ClearSelectionIfMissing)
		chosenID = nil
		closeOurMenu()
	end
	local shown = c ~= nil
	for _, t in ipairs({ p.unused, p.unused.label, p.backpack, p.backpack.label }) do t:SetShown(shown and c.discovered) end
	p.bar:Hide()
	if not shown then
		p.title:SetText(TOKEN_DETAIL_SELECT_PROMPT)
		p.text:SetText("")
		p.transfer:Hide()
		return
	end
	p.title:SetText(("%s  %s %s"):format(c.name, CreateSimpleTextureMarkup(c.iconFileID or 0, 16, 16), BreakUpLargeNumbers(c.quantity)))
	local lines = { C_CurrencyInfo.GetCurrencyDescription(c.currencyID) or "" }
	if c.maxQuantity > 0 then lines[#lines + 1] = CURRENCY_DETAIL_TOTAL_CAP_LABEL .. " " .. BreakUpLargeNumbers(c.maxQuantity) end
	if c.canEarnPerWeek and c.maxWeeklyQuantity > 0 then
		lines[#lines + 1] = ("%s %s / %s"):format(CURRENCY_DETAIL_WEEKLY_CAP_LABEL, BreakUpLargeNumbers(c.quantityEarnedThisWeek), BreakUpLargeNumbers(c.maxWeeklyQuantity))
	end
	local lost = c.isAccountTransferable and c.transferPercentage and (100 - c.transferPercentage) or 0
	if lost > 0 then
		lines[#lines + 1] = CURRENCY_TRANSFER_LOSS:format(math.ceil(lost))
	elseif not c.isAccountTransferable and c.isAccountWide then
		lines[#lines + 1] = "|cff19ff19" .. ACCOUNT_LEVEL_CURRENCY .. "|r"
	end
	p.text:SetText(table.concat(lines, "\n"))
	p.unused:SetChecked(c.isTypeUnused)
	p.backpack:SetChecked(c.isShowInBackpack)
	p.unused:Paint()
	p.backpack:Paint()
	refreshTransfer(p.transfer, c)
end

-- the page goes away (another tab, ours closed): as the game's page hides
local function leaveCurrency()
	chosenID, asked = nil, nil
	closeOurMenu()
end

-- ---------------------------------------------------------------- pvp
-- after the game's Camelot PVPRankFrame: the season, the rank with its title and progress, the
-- season's end, and the pane with the season's rank-up text, progress and the next reward
local PVP_POINTS = 2800   -- the game's PVP_RANK_POINTS_FACTION_ID
local ticker              -- the season countdown, once a second while the page shows

-- blizzard: own-character
local function rankTitle(rank)
	if not rank or rank <= 0 then return PVP_RANK_0_NAME end
	local alliance = UnitFactionGroup("player") == "Alliance" and 1 or 0
	return GetText("PVP_RANK_" .. (Enum.PvPRanks.Rank_1 + rank - 1) .. "_" .. alliance, UnitSex("player"))
end

local durations   -- the game's countdown wording, made on first use
-- blizzard: own-character
local function countdown(seconds)
	if not durations then
		durations = CreateFromMixins(SecondsFormatterMixin)
		durations:Init(SecondsFormatterConstants.ZeroApproximationThreshold, SecondsFormatter.Abbreviation.None,
			SecondsFormatterConstants.DontRoundUpLastUnit, SecondsFormatterConstants.DontConvertToLower)
		durations:SetDesiredUnitCount(2)
	end
	durations:SetMinInterval(seconds > SECONDS_PER_DAY and SecondsFormatter.Interval.Days or SecondsFormatter.Interval.Seconds)
	return SEASON_ENDS_IN_TIME:format(durations:Format(seconds))
end

local function buildPvp(page)
	local function line(size, y)
		local t = S.Text(page, size)
		t:SetPoint("TOP", page, "TOPLEFT", LIST_W / 2, y)
		return t
	end
	page.timer = S.Text(page, 11)
	page.timer:SetPoint("TOPRIGHT", -4, 0)
	page.season = line(13, -30)
	page.rank = line(16, -56)
	page.bar = HB.Kit.Bar(page, { 1, 1, 1 }, { 0, 0, 0, 0.5 })
	page.bar:SetSize(LIST_W - 60, 14)
	page.bar:SetPoint("TOP", page, "TOPLEFT", LIST_W / 2, -84)
	page.bar.text = S.Text(page.bar, 10)
	page.bar.text:SetPoint("CENTER")
	page.progress = line(12, -106)
	local pane = CreateFrame("Frame", nil, page)
	pane:SetPoint("TOPLEFT", LIST_W + 18, 0)
	pane:SetPoint("BOTTOMRIGHT")
	page.pane = pane
	pane.title = S.Text(pane, 14)
	pane.title:SetPoint("TOPLEFT", 8, -4)
	pane.title:SetPoint("RIGHT", -4, 0)
	pane.title:SetJustifyH("LEFT")
	pane.text = S.Text(pane, 11)
	pane.text:SetPoint("TOPLEFT", 8, -30)
	pane.text:SetPoint("RIGHT", -8, 0)
	pane.text:SetJustifyH("LEFT")
	pane.text:SetWordWrap(true)
end

-- blizzard: own-character
local function pvpPane(p, info)
	if not info then
		p.title:SetText(PVP_RANK_DETAIL_UNAVAILABLE)
		p.text:SetText("")
		return
	end
	local rank, points, top = info.renownLevel, info.renownReputationEarned, info.maxLevel
	local function total(level) return C_MajorFactions.GetTotalReputationForRenownLevel(PVP_POINTS, level) end
	local weekCap, lastWeekCap = total(info.currentWeekProgressiveMaxLevel), total(info.previousWeekProgressiveMaxLevel)
	local mine = total(rank) + points
	p.title:SetText(rankTitle(rank) .. (rank > 0 and ("  " .. PVP_RANK_NUMBER:format(rank)) or ""))
	local lines = { PVP_RANK_SEASON_RANKUP_DESCRIPTION:format(total(top), top) }
	if mine > 0 and weekCap == 0 then
		lines[#lines + 1] = PVP_RANK_SEASON_PROGRESS_NO_MAX:format(mine)
	elseif mine > 0 then
		lines[#lines + 1] = PVP_RANK_SEASON_PROGRESS:format(mine, weekCap)
	end
	if weekCap - lastWeekCap > 0 then lines[#lines + 1] = PVP_RANK_WEEKLY_CAP_INCREASE:format(weekCap - lastWeekCap) end
	for level = rank + 1, top do   -- the next rank with a reward
		local rewards = C_MajorFactions.GetRenownRewardsForLevel(PVP_POINTS, level)
		if rewards and #rewards > 0 then
			lines[#lines + 1] = ""
			lines[#lines + 1] = PVP_RANK_NEXT_REWARD:format(level)
			for _, r in ipairs(rewards) do
				if r.description then lines[#lines + 1] = CreateSimpleTextureMarkup(r.icon or 0, 16, 16) .. " " .. r.description end
			end
			lines[#lines + 1] = UnitFactionGroup("player") == "Horde" and PVP_RANK_REWARDS_VENDOR_HORDE or PVP_RANK_REWARDS_VENDOR_ALLIANCE
			break
		end
	end
	p.text:SetText(table.concat(lines, "\n"))
end

-- blizzard: own-character
local function refreshPvp(page)
	local left = C_SeasonInfo.GetTimeUntilCurrentPVPSeasonEnd()
	page.timer:SetShown(left > 0)
	if left > 0 then page.timer:SetText(countdown(left)) end
	page.seasonID = GetCurrentArenaSeason()
	local info = C_MajorFactions.GetMajorFactionProgressionInfo(PVP_POINTS)
	for _, t in ipairs({ page.season, page.rank, page.bar, page.progress }) do t:SetShown(info ~= nil) end
	pvpPane(page.pane, info)
	if not info then return end
	page.season:SetText(EXPANSION_SEASON_NAME:format("", page.seasonID))
	page.season:SetShown(page.seasonID > 0)
	local rank = info.renownLevel
	page.rank:SetText((not rank or rank == 0) and PVP_RANK_0_NAME or PVP_RANK_NUMBER_AND_TITLE:format(rank, rankTitle(rank)))
	local hi = info.renownLevelThreshold
	paint(page.bar, hi > 0 and hi or 1, hi > 0 and info.renownReputationEarned or 1, BLUE_FONT_COLOR, "")
	page.progress:SetText(PVP_RANK_CURRENT_PROGRESS:format(info.renownReputationEarned, hi))
end

local pvpPage   -- set by build: the ticker repaints it
local function startPvp()
	if ticker then return end
	-- blizzard: own-character
	ticker = C_Timer.NewTicker(1, function()
		local left = C_SeasonInfo.GetTimeUntilCurrentPVPSeasonEnd()
		pvpPage.timer:SetShown(left > 0)
		if left > 0 then pvpPage.timer:SetText(countdown(left)) end
		if pvpPage.seasonID ~= GetCurrentArenaSeason() then refreshPvp(pvpPage) end   -- a new season
	end)
end

local function leavePvp()
	if ticker then ticker:Cancel() end
	ticker = nil
end

-- ---------------------------------------------------------------- statistics
-- after the game's Camelot StatisticsFrame: the categories under their parents, each with its
-- statistics and their values; a category folds (ours remembers it while the game's list
-- rebuilds open)
local ROOT = -1
local statList

-- blizzard: own-character
local function statisticNodes()
	local ids = {}
	for k, id in pairs(GetStatisticsCategoryList()) do
		if id and type(k) == "number" then ids[#ids + 1] = { k = k, id = id } end
	end
	table.sort(ids, function(a, b) return a.k < b.k end)
	local roots, under = {}, {}
	for _, e in ipairs(ids) do
		local _, parent = GetCategoryInfo(e.id)
		if parent == ROOT then
			roots[#roots + 1] = e.id
		else
			under[parent] = under[parent] or {}
			table.insert(under[parent], e.id)
		end
	end
	local seen = {}
	local function category(id, depth)
		if seen[id] then return nil end
		seen[id] = true
		local node = { key = id, collapsible = true, children = {},
			data = { name = GetCategoryInfo(id) or UNKNOWN, isHeader = true, isChild = depth > 0 } }
		for i = 1, GetCategoryNumAchievements(id) do
			local quantity, skip, statID = GetStatistic(id, i)
			if not skip and statID then
				local v = tonumber(quantity)
				table.insert(node.children, { key = "s" .. statID,
					data = { name = select(2, GetAchievementInfo(statID)) or UNKNOWN, value = (v and v > 0) and tostring(v) or "--" } })
			end
		end
		for _, child in ipairs(under[id] or {}) do
			local c = category(child, depth + 1)
			if c then table.insert(node.children, c) end
		end
		return node
	end
	local out = {}
	for _, id in ipairs(roots) do
		local c = category(id, 0)
		if c then out[#out + 1] = c end
	end
	return out
end

local function fillStatistic(row, node, depth)
	local d = node.data
	fillTreeRow(row, d, depth)
	row.toggle:SetText(statList.collapsed[node.key] and "+" or "-")
	row.bar:Hide()
	row.mark:SetText("")
	row.selected:Hide()
	row.count:SetShown(not d.isHeader)
	row.count:SetText(d.value or "")
end

-- the full name of one cut short, as the game's
local STAT_ROW = {
	fold = function() end,   -- the row folds (below)
	click = function() end,
	enter = function(row, d)
		if not row.name:IsTruncated() then return end
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(d.name)
		GameTooltip:Show()
	end,
}

local function buildStatistics(page)
	page.list = HB.UI.TreeList(page, { rowHeight = ROW, fill = fillStatistic, make = function(row)
		treeRow(row, STAT_ROW)
		local toggle = function() statList:Toggle(row.node.key) end
		row.fold:SetScript("OnClick", toggle)
		row:SetScript("OnClick", function() if row.node.collapsible then toggle() end end)
	end })
	page.list:SetAllPoints()
	statList = page.list
end

local function refreshStatistics(page) page.list:SetNodes(statisticNodes()) end


-- ---------------------------------------------------------------- gear
-- after the Camelot paper doll: its slot columns, the bottom row and the model between
local SLOT, SLOT_GAP = 37, 4
local LEFT_SLOTS = { "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot", "WristSlot" }
local RIGHT_SLOTS = { "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot" }
local BOTTOM_SLOTS = { "MainHandSlot", "SecondaryHandSlot", "RangedSlot", "AmmoSlot" }

-- the game's model: a held item it can wear goes on (CharacterModelFrameMixin's TryAutoEquipCursorItem)
-- blizzard: own-character
local function equipCursor()
	if CursorHasItem() and C_PaperDollInfo.CanAutoEquipCursorItem() then AutoEquipCursorItem() end
end

-- the bottom slots the game shows: ranged where the game has that slot, ammo where it is used
-- blizzard: own-character
local function bottomShown(name)
	if name == "RangedSlot" then return C_PaperDollInfo.IsRangedSlotShown() end
	if name == "AmmoSlot" then return C_PaperDollInfo.AmmoNeeded() ~= false and UnitUsesAmmo("player") end
	return true
end

-- the stats beside them, after Camelot's CharacterStatsPaneScrollBoxMixin:UpdateStats: the
-- game's categories and stat functions on lines of ours, then the resistances. A line whose
-- values the game keeps secret right now is left out (its function would compare them).
local GEAR_W, STAT_H, STAT_HEAD, SIDE_H = 340, 16, 20, 24
-- after the game's RESISTANCE_STAT_ENTRIES (local in CharacterFrame.lua)
-- blizzard: own-character
local RESISTANCES = {
	{ name = "DAMAGE_SCHOOL7", class = "Arcane", atlas = "UI-Character-Info-Resistance-Arcane" },
	{ name = "DAMAGE_SCHOOL3", class = "Fire", atlas = "UI-Character-Info-Resistance-Fire" },
	{ name = "DAMAGE_SCHOOL5", class = "Frost", atlas = "UI-Character-Info-Resistance-Frost" },
	{ name = "DAMAGE_SCHOOL4", class = "Nature", atlas = "UI-Character-Info-Resistance-Nature" },
	{ name = "DAMAGE_SCHOOL6", class = "Shadow", atlas = "UI-Character-Info-Resistance-Shadow" },
}

-- whether the game hides a line's values right now
-- blizzard: own-character
local function statSecret(stat)
	if stat == "HEALTH" then return C_Secrets.ShouldUnitHealthMaxBeSecret("player") end
	if stat == "POWER" then return C_Secrets.ShouldUnitPowerMaxBeSecret("player") end
	if stat == "RESISTANCE" then return C_Secrets.ShouldUnitIdentityBeSecret("player") end
	return C_Secrets.ShouldUnitStatsBeSecret()
end

-- a tooltip that keeps itself up to date (the game's UpdateTooltip) stops once its values turn secret
local function gatedUpdate(line)
	if statSecret(line.stat) then
		line.UpdateTooltip = nil
		GameTooltip:Hide()
		return
	end
	line.rawUpdate(line)
	if line.UpdateTooltip ~= gatedUpdate then line.rawUpdate, line.UpdateTooltip = line.UpdateTooltip, line.UpdateTooltip and gatedUpdate end
end

-- the game's CharacterStatFrameMixin:OnEnter, not while the line's values are secret
-- blizzard: own-character
local function statEnter(line)
	if statSecret(line.stat) then return end
	if line.onEnterFunc then line:onEnterFunc() else PaperDollStatTooltip(line) end
	if line.UpdateTooltip then line.rawUpdate, line.UpdateTooltip = line.UpdateTooltip, gatedUpdate end
end

local function statLine(content)
	local l = CreateFrame("Frame", nil, content)
	l:SetHeight(STAT_H)
	l:EnableMouse(true)
	l.Icon = l:CreateTexture(nil, "ARTWORK")
	l.Icon:SetSize(14, 14)
	l.Icon:SetPoint("LEFT", 2, 0)
	l.Icon:Hide()
	l.Label = S.Text(l, 11)
	l.Label:SetPoint("LEFT", 4, 0)
	l.Value = S.Text(l, 11)
	l.Value:SetPoint("RIGHT", -4, 0)
	l:SetScript("OnEnter", statEnter)
	l:SetScript("OnLeave", GameTooltip_Hide)
	return l
end

local function statHeader(content)
	local h = S.Text(content, 12)
	h:SetTextColor(S.Color("accent"))
	return h
end

-- the game's line reset before a stat function fills it (CharacterStatFrameScrollBoxBaseElementMixin:Init)
local function clearLine(l)
	l.onEnterFunc, l.UpdateTooltip, l.tooltip, l.tooltip2, l.tooltip3, l.numericValue = nil, nil, nil, nil, nil, nil
end

-- blizzard: own-character
local function paintStats(page)
	local p = page.stats
	local y, hidden = 0, false
	local used = {}
	local function place(f, h)
		f:ClearAllPoints()
		f:SetPoint("TOPRIGHT", p.content, "TOPRIGHT", 0, -y)
		f:SetPoint("TOPLEFT", 0, -y)
		f:Show()
		y = y + h
	end
	local function header(key, text)
		p.heads[key] = p.heads[key] or statHeader(p.content)
		p.heads[key]:SetText(text)
		place(p.heads[key], STAT_HEAD)
		used[p.heads[key]] = true
	end
	local function line(key, stat)
		p.lines[key] = p.lines[key] or statLine(p.content)
		local l = p.lines[key]
		clearLine(l)
		l.stat = stat
		return l
	end
	-- a line now secret: its tooltip goes too
	local function drop(key)
		local l = p.lines[key]
		if l and GameTooltip:IsOwned(l) then GameTooltip:Hide() end
		if l then l.UpdateTooltip = nil end
		hidden = true
	end
	for ci, cat in ipairs(PAPERDOLL_STATCATEGORIES) do
		if cat.unit == "player" then
			local shown = {}
			for _, st in ipairs(cat.stats) do
				if not st.showFunc or st.showFunc() then
					if statSecret(st.stat) then
						drop(ci .. st.stat)
					else
						local l = line(ci .. st.stat, st.stat)
						if PAPERDOLL_STATINFO[st.stat].updateFunc(l, "player", st.id) ~= st.hideAt then shown[#shown + 1] = l end
					end
				end
			end
			if #shown > 0 then
				header(ci, cat.categoryName)
				for _, l in ipairs(shown) do place(l, STAT_H) used[l] = true end
			end
		end
	end
	if statSecret("RESISTANCE") then
		for _, r in ipairs(RESISTANCES) do drop(r.name) end
	else
		header("resistance", STAT_CATEGORY_RESISTANCE)
		for _, r in ipairs(RESISTANCES) do
			local l = line(r.name, "RESISTANCE")
			local name, class = _G[r.name], Enum.Damageclass[r.class]
			local _, _, effective, bonus = UnitResistance("player", class)
			l.Label:SetText(STAT_FORMAT:format(name))
			l.Value:SetText(PaperDollFrame_FormatBonusValue(BreakUpLargeNumbers(effective), bonus))
			PaperDollFrame_SetResistanceTooltips(l, name, effective, "player", class)
			l.Icon:SetAtlas(r.atlas)
			l.Icon:Show()
			l.Label:SetPoint("LEFT", 20, 0)
			place(l, STAT_H)
			used[l] = true
		end
	end
	for _, f in pairs(p.lines) do
		if not used[f] then f:Hide()
		elseif GameTooltip:IsOwned(f) then statEnter(f) end   -- a tooltip open on it shows the new figures
	end
	for _, f in pairs(p.heads) do if not used[f] then f:Hide() end end
	p.note:SetShown(hidden)
	p.area:ClearAllPoints()
	p.area:SetPoint("TOPLEFT", 0, hidden and -STAT_HEAD or 0)
	p.area:SetPoint("BOTTOMRIGHT", -10, 0)
	p.content:SetSize(p.area:GetWidth() or 1, math.max(1, y))
end

-- the game's stat events (PaperDollFrame_OnEvent), the power line's (its kind and its
-- maximum, as the unit frames take them), and combat, which can change what is
-- secret: one repaint on the next frame, while the page shows
local STAT_EVENTS = { "UNIT_DISPLAYPOWER", "UNIT_MAXPOWER", "UNIT_DAMAGE", "UNIT_ATTACK_SPEED", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK", "UNIT_STATS",
	"UNIT_RANGED_ATTACK_POWER", "UNIT_SPELL_HASTE", "UNIT_MAXHEALTH", "UNIT_AURA", "UNIT_RESISTANCES",
	"COMBAT_RATING_UPDATE", "MASTERY_UPDATE", "SPEED_UPDATE", "LIFESTEAL_UPDATE", "AVOIDANCE_UPDATE", "BAG_UPDATE",
	"PLAYER_EQUIPMENT_CHANGED", "PLAYER_AVG_ITEM_LEVEL_UPDATE", "PLAYER_DAMAGE_DONE_MODS", "PLAYER_TARGET_CHANGED",
	"PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "SPELL_POWER_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
local STAT_UNIT_EVENTS = { UNIT_DISPLAYPOWER = true, UNIT_MAXPOWER = true, UNIT_DAMAGE = true, UNIT_ATTACK_SPEED = true, UNIT_RANGEDDAMAGE = true, UNIT_ATTACK = true,
	UNIT_STATS = true, UNIT_RANGED_ATTACK_POWER = true, UNIT_SPELL_HASTE = true, UNIT_MAXHEALTH = true, UNIT_AURA = true,
	UNIT_RESISTANCES = true }

local function buildStats(page)
	local p = CreateFrame("Frame", nil, page)
	p:SetPoint("TOPLEFT", GEAR_W + 10, -SIDE_H)
	p:SetPoint("BOTTOMRIGHT")
	p.note = S.Text(p, 11)
	p.note:SetPoint("TOPLEFT", 4, -2)
	p.note:SetText("Some stats are hidden right now.")
	p.note:SetTextColor(S.Color("textDim"))
	p.area = HB.UI.ScrollArea(p)
	p.content = CreateFrame("Frame", nil, p.area)
	p.area:SetScrollChild(p.content)
	p.lines, p.heads = {}, {}
	page.stats = p
	local function queue()
		p:SetScript("OnUpdate", function(self)
			self:SetScript("OnUpdate", nil)
			paintStats(page)
		end)
	end
	-- blizzard: own-character
	for _, e in ipairs(STAT_EVENTS) do
		if STAT_UNIT_EVENTS[e] then p:RegisterUnitEvent(e, "player") else p:RegisterEvent(e) end
	end
	p:SetScript("OnEvent", function(self) if self:IsVisible() then queue() end end)
end

local paintSets, leaveSets, buildSets

-- ---------------------------------------------------------------- gear: titles
-- after the game's PaperDollTitlesPane_Update: the known titles by name, "None" first,
-- the current one marked; a click wears it
local TITLE_ROW = 18

-- blizzard: own-character
local function titleNodes()
	local titles = GetKnownTitles()
	table.sort(titles, function(a, b) return a.name < b.name end)
	titles[1].name = PLAYER_TITLE_NONE   -- the game's placeholder, sorted first
	local current = GetCurrentTitle()
	if not (current > 0 and current <= GetNumTitles() and IsTitleKnown(current)) then current = -1 end
	local out = {}
	for _, t in ipairs(titles) do out[#out + 1] = { key = t.id, data = { name = t.name, current = t.id == current } } end
	return out
end

local function fillTitle(row, node)
	row.text:SetText(node.data.name)
	row.text:SetTextColor(S.Color(node.data.current and "accent" or "text"))
	row.check:SetShown(node.data.current)
end

-- blizzard: own-character
local function makeTitle(row)
	row.check = row:CreateTexture(nil, "ARTWORK")
	row.check:SetSize(14, 14)
	row.check:SetPoint("LEFT", 2, 0)
	row.check:SetAtlas("common-icon-checkmark")
	row.text = S.Text(row, 11)
	row.text:SetPoint("LEFT", 20, 0)
	row:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		SetCurrentTitle(self.node.key)
	end)
end

-- ---------------------------------------------------------------- gear: sets
-- after the game's equipment manager pane (PaperDollEquipmentManagerPane_*, GearSetButton_*,
-- GearManagerPopupFrameMixin): the sets, the one picked, equip, save, delete, and an editor
-- for a set's name and icon. Its questions are HaploBox's own, not the game's popups.
local SET_ROW, ICON, ICONS_PER_ROW = 24, 26, 8
local SHIRT, TABARD = 4, 19
local ASK_SAVE, ASK_DELETE, ASK_OVERWRITE = "hbGearSetSave", "hbGearSetDelete", "hbGearSetOverwrite"
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

local function setExists(id) return id ~= nil and HB.EquipmentSetName(id) ~= nil end

-- our slots marked as the game's save will leave them out
-- blizzard: own-character
local function markIgnored(page)
	for _, s in pairs(page.slots) do
		local id = s:GetID()
		s:SetIgnored(id > 0 and C_EquipmentSet.IsSlotIgnoredForSave(id))
	end
end

-- the game's PaperDollFrame_IgnoreSlotsForSet
-- blizzard: own-character
local function loadIgnores(id)
	for slot, ignored in pairs(C_EquipmentSet.GetIgnoredSlots(id)) do
		if ignored then C_EquipmentSet.IgnoreSlotForSave(slot) else C_EquipmentSet.UnignoreSlotForSave(slot) end
	end
end

-- the game's SortEquipmentSetIDs: the sets given a spec first
-- blizzard: own-character
local function setNodes()
	local ids, out = C_EquipmentSet.GetEquipmentSetIDs(), {}
	for pass = 1, 2 do
		for _, id in ipairs(ids) do
			if (C_EquipmentSet.GetEquipmentSetAssignedSpec(id) ~= nil) == (pass == 1) then
				local name, icon, setID, isEquipped, _, _, _, numLost = C_EquipmentSet.GetEquipmentSetInfo(id)
				out[#out + 1] = { key = setID, data = { name = name, icon = icon, equipped = isEquipped, lost = numLost > 0 } }
			end
		end
	end
	return out
end

local function closeEditor(page)
	local p = page.sets
	if not p.editor:IsShown() then return end
	p.editor:Hide()
	p.editor.grid:SetNodes({})
	p.icons = nil
	p.list:Show()
	p.buttons:Show()
	if p.selected == nil then C_EquipmentSet.ClearIgnoredSlotsForSave() end   -- the game's popup OnHide
	HB.UI.HideAsk(ASK_OVERWRITE)
	markIgnored(page)
end

-- blizzard: own-character
paintSets = function(page)
	local p = page.sets
	if p.selected and not setExists(p.selected) then   -- deleted
		p.selected, p.pending = nil, nil
		if not p.editor:IsShown() then C_EquipmentSet.ClearIgnoredSlotsForSave() end
	elseif p.selected and not p.editor:IsShown() and not p.pending then
		loadIgnores(p.selected)
	end
	local on = p.selected ~= nil and not select(4, C_EquipmentSet.GetEquipmentSetInfo(p.selected))
	p.equip:SetEnabled(on)
	p.save:SetEnabled(on or (p.selected ~= nil and p.pending == true))   -- the flyout's left-out changes
	p.list:SetNodes(setNodes())
	markIgnored(page)
end

-- the game's PaperDollEquipmentManagerPane_OnHide
leaveSets = function(page)
	page.sets.pending = nil
	closeEditor(page)
	C_EquipmentSet.ClearIgnoredSlotsForSave()
	HB.UI.HideAsk(ASK_SAVE)
	HB.UI.HideAsk(ASK_DELETE)
	HB.UI.HideAsk(ASK_OVERWRITE)
	markIgnored(page)
end

-- the game's GearSetButton_OnClick
-- blizzard: own-character
local function pickSet(page, id)
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	page.sets.selected, page.sets.pending = id, nil
	C_EquipmentSet.ClearIgnoredSlotsForSave()
	closeEditor(page)
	HB.UI.HideAsk(ASK_SAVE)
	HB.UI.HideAsk(ASK_OVERWRITE)
	paintSets(page)
end

-- the game's set equip (EquipmentManager_EquipSet refuses while casting or with a locked item)
-- blizzard: own-character
local function equipSet(id)
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
	EquipmentManager_EquipSet(id)
end

-- the save takes the slots left out now, so only while the set asked about is still the one picked
-- blizzard: own-character
local function askSave(page, id)
	HB.UI.Ask({ id = ASK_SAVE, data = id, text = CONFIRM_SAVE_EQUIPMENT_SET:format((C_EquipmentSet.GetEquipmentSetInfo(id))),
		accept = function(setID)
			local p = page.sets
			if not (setExists(setID) and p.selected == setID) then return end
			C_EquipmentSet.SaveEquipmentSet(setID)
			p.pending = nil
			paintSets(page)
		end })
end

-- blizzard: own-character
local function askDelete(id)
	HB.UI.Ask({ id = ASK_DELETE, data = id, text = CONFIRM_DELETE_EQUIPMENT_SET:format((C_EquipmentSet.GetEquipmentSetInfo(id))),
		accept = function(setID) if setExists(setID) then C_EquipmentSet.DeleteEquipmentSet(setID) end end })
end

-- the icons to choose from, as the game's equipment icon list (IconDataProviderMixin with
-- its Equipment extra type), kept in tables of ours: the question mark, what the player
-- wears, then the macro icons
-- blizzard: own-character
local function iconList()
	local out, seen = { QUESTION_MARK }, {}
	for i = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
		local t = GetInventoryItemTexture("player", i)
		if t and not seen[t] then seen[t] = true out[#out + 1] = t end
	end
	local spells, items = {}, {}
	GetLooseMacroIcons(spells)
	GetMacroIcons(spells)
	GetLooseMacroItemIcons(items)
	GetMacroItemIcons(items)
	for _, list in ipairs({ spells, items }) do
		for _, t in ipairs(list) do out[#out + 1] = tonumber(t) or ("INTERFACE\\ICONS\\" .. t) end
	end
	return out
end

local function iconRows(page)
	local p, rows = page.sets, {}
	for i = 1, #p.icons, ICONS_PER_ROW do rows[#rows + 1] = { key = i } end
	return rows
end

-- the game's GearSetButton_OpenPopup and PaperDollEquipmentManagerPaneNewSet_OnClick
-- blizzard: own-character
local function openEditor(page, id)
	local p, e = page.sets, page.sets.editor
	HB.UI.HideAsk(ASK_SAVE)
	HB.UI.HideAsk(ASK_DELETE)
	e.setID = id
	if id then
		local name, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
		e.origName, e.icon = name, icon
		e.name:SetText(name)
	else
		e.origName, e.icon = "", QUESTION_MARK
		e.name:SetText("")
		p.selected, p.pending = nil, nil
		C_EquipmentSet.ClearIgnoredSlotsForSave()
		C_EquipmentSet.IgnoreSlotForSave(SHIRT)
		C_EquipmentSet.IgnoreSlotForSave(TABARD)
	end
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	p.icons = iconList()
	p.list:Hide()
	p.buttons:Hide()
	e:Show()
	e.grid:SetNodes(iconRows(page))
	e.name:SetFocus()
	paintSets(page)
end

-- a name to save under: not empty once quotes are left out (the game's IconSelectorEditBoxMixin)
-- blizzard: own-character
local function nameOk(e) return (e.name:GetText() or ""):gsub('"', "") ~= "" end

-- the game's GearManagerPopupFrameMixin:OkayButton_OnClick; a new set over an existing one
-- asks first, and the editor (with the slots left out) stays until the answer
-- blizzard: own-character
local function saveEditor(page)
	local e = page.sets.editor
	if not nameOk(e) then return end
	local text, icon = e.name:GetText() or "", e.icon
	local existing = C_EquipmentSet.GetEquipmentSetID(text)
	if existing then
		if e.setID and text ~= e.origName then
			UIErrorsFrame:AddMessage(EQUIPMENT_SETS_CANT_RENAME, 1.0, 0.1, 0.1, 1.0)
			closeEditor(page)
			return
		elseif not e.setID then
			HB.UI.Ask({ id = ASK_OVERWRITE, data = existing, text = CONFIRM_OVERWRITE_EQUIPMENT_SET:format(text),
				accept = function(setID)
					if setExists(setID) then C_EquipmentSet.SaveEquipmentSet(setID, icon) end
					closeEditor(page)
				end })
			return
		end
	elseif not e.setID and C_EquipmentSet.GetNumEquipmentSets() >= MAX_EQUIPMENT_SETS_PER_PLAYER then
		UIErrorsFrame:AddMessage(EQUIPMENT_SETS_TOO_MANY, 1.0, 0.1, 0.1, 1.0)
		closeEditor(page)
		return
	end
	if e.setID then
		if setExists(e.setID) then
			if page.sets.selected ~= e.setID then page.sets.pending = nil end   -- another set's changes stay behind
			page.sets.selected = e.setID
			C_EquipmentSet.ModifyEquipmentSet(e.setID, text, icon)
		end
	else
		C_EquipmentSet.CreateEquipmentSet(text, icon)
	end
	closeEditor(page)
	paintSets(page)
end

local function fillSet(row, node)
	local d = node.data
	row.icon:SetTexture(d.icon or QUESTION_MARK)
	row.text:SetText(d.name)
	if d.lost then row.text:SetTextColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b)
	else row.text:SetTextColor(S.Color(node.key == row.page.sets.selected and "accent" or "text")) end
	row.check:SetShown(d.equipped)
	row.selected:SetShown(node.key == row.page.sets.selected)
end

-- blizzard: own-character
local function makeSet(page)
	return function(row)
		row.page = page
		row.selected = row:CreateTexture(nil, "BACKGROUND")
		row.selected:SetAllPoints()
		row.selected:SetColorTexture(S.Color("rowBg"))
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(SET_ROW - 4, SET_ROW - 4)
		row.icon:SetPoint("LEFT", 2, 0)
		row.text = S.Text(row, 11)
		row.text:SetPoint("LEFT", SET_ROW + 2, 0)
		row.text:SetPoint("RIGHT", -64, 0)
		row.check = row:CreateTexture(nil, "ARTWORK")
		row.check:SetSize(14, 14)
		row.check:SetPoint("RIGHT", -46, 0)
		row.check:SetAtlas("common-icon-checkmark")
		row.edit = HB.UI.Button(row, "Edit", 30, SET_ROW - 6)
		row.edit:SetPoint("RIGHT", -16, 0)
		row.edit:SetScript("OnClick", function() openEditor(page, row.node.key) end)
		row.delete = HB.UI.Button(row, "x", 14, SET_ROW - 6)
		row.delete:SetPoint("RIGHT", 0, 0)
		row.delete:SetScript("OnClick", function() askDelete(row.node.key) end)
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnClick", function(self) pickSet(page, self.node.key) end)
		row:SetScript("OnDoubleClick", function(self) equipSet(self.node.key) end)
		row:SetScript("OnDragStart", function(self) C_EquipmentSet.PickupEquipmentSet(self.node.key) end)
		row:SetScript("OnEnter", function(self)
			GameTooltip_SetDefaultAnchor(GameTooltip, self)
			GameTooltip:SetEquipmentSet(self.node.key)
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
	end
end

local function makeIconRow(page)
	return function(row)
		row.icons = {}
		for i = 1, ICONS_PER_ROW do
			local b = CreateFrame("Button", nil, row)
			b:SetSize(ICON, ICON)
			b:SetPoint("LEFT", (i - 1) * (ICON + 2), 0)
			b.tex = b:CreateTexture(nil, "ARTWORK")
			b.tex:SetAllPoints()
			b.mark = b:CreateTexture(nil, "OVERLAY")
			b.mark:SetAllPoints()
			b.mark:SetColorTexture(S.Color("accent"))
			b.mark:SetAlpha(0.35)
			b:SetScript("OnClick", function(self)
				page.sets.editor.icon = self.icon
				page.sets.editor.grid:Layout()
			end)
			row.icons[i] = b
		end
	end
end

local function fillIconRow(page)
	return function(row, node)
		for i, b in ipairs(row.icons) do
			local icon = page.sets.icons[node.key + i - 1]
			b.icon = icon
			b:SetShown(icon ~= nil)
			if icon then
				b.tex:SetTexture(icon)
				b.mark:SetShown(icon == page.sets.editor.icon)
			end
		end
	end
end

local SETS_EVENTS = { "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE", "EQUIPMENT_SWAP_FINISHED" }

buildSets = function(page)
	local p = CreateFrame("Frame", nil, page)
	p:SetPoint("TOPLEFT", GEAR_W + 10, -SIDE_H)
	p:SetPoint("BOTTOMRIGHT")
	page.sets = p
	p.list = HB.UI.TreeList(p, { rowHeight = SET_ROW, make = makeSet(page), fill = fillSet })
	p.list:SetPoint("TOPLEFT")
	p.list:SetPoint("BOTTOMRIGHT", -10, 28)
	p.buttons = CreateFrame("Frame", nil, p)
	p.buttons:SetPoint("BOTTOMLEFT")
	p.buttons:SetPoint("BOTTOMRIGHT")
	p.buttons:SetHeight(22)
	p.new = HB.UI.Button(p.buttons, "New", 70, 22)
	p.new:SetPoint("LEFT")
	p.new:SetScript("OnClick", function() openEditor(page, nil) end)
	p.equip = HB.UI.Button(p.buttons, "Equip", 70, 22)
	p.equip:SetPoint("LEFT", p.new, "RIGHT", 4, 0)
	p.equip:SetScript("OnClick", function() if p.selected then equipSet(p.selected) end end)
	p.save = HB.UI.Button(p.buttons, "Save", 70, 22)
	p.save:SetPoint("LEFT", p.equip, "RIGHT", 4, 0)
	p.save:SetScript("OnClick", function() if p.selected then askSave(page, p.selected) end end)
	local e = CreateFrame("Frame", nil, p)
	e:SetAllPoints()
	e:Hide()
	p.editor = e
	e.name = HB.UI.Input(e, 200, "Set name")
	e.name:SetPoint("TOPLEFT", 0, 0)
	e.name:SetMaxLetters(16)
	e.name:SetScript("OnEnterPressed", function() saveEditor(page) end)
	e.name:SetScript("OnEscapePressed", function() closeEditor(page) end)
	e.name:HookScript("OnTextChanged", function() if e.ok then e.ok:SetEnabled(nameOk(e)) end end)
	e.grid = HB.UI.TreeList(e, { rowHeight = ICON + 2, make = makeIconRow(page), fill = fillIconRow(page) })
	e.grid:SetPoint("TOPLEFT", 0, -26)
	e.grid:SetPoint("BOTTOMRIGHT", -10, 28)
	e.ok = HB.UI.Button(e, OKAY, 70, 22)
	e.ok:SetPoint("BOTTOMLEFT")
	e.ok:SetScript("OnClick", function() saveEditor(page) end)
	e.cancel = HB.UI.Button(e, CANCEL, 70, 22)
	e.cancel:SetPoint("LEFT", e.ok, "RIGHT", 4, 0)
	e.cancel:SetScript("OnClick", function() closeEditor(page) end)
	-- the game's pane events; the game's own pane already plays the swap sound
	-- blizzard: own-character
	for _, ev in ipairs(SETS_EVENTS) do p:RegisterEvent(ev) end
	p:SetScript("OnEvent", function(self, event, a, b)
		if not self:IsVisible() then return end
		if event == "EQUIPMENT_SWAP_FINISHED" then
			if a then
				if b ~= self.selected then   -- another set: the old one's save and changes go
					HB.UI.HideAsk(ASK_SAVE)
					self.pending = nil
				end
				self.selected = b
				paintSets(page)
			end
		elseif event == "EQUIPMENT_SETS_CHANGED" then
			paintSets(page)
		else
			self:SetScript("OnUpdate", function(f) f:SetScript("OnUpdate", nil) paintSets(page) end)
		end
	end)
end

-- the right pane's views, as the game's sidebar tabs (PAPERDOLL_SIDEBARS): each on while
-- its tab is active, a disabled one saying why
-- blizzard: own-character
local SIDES = {
	{ key = "stats", label = "Stats", tab = function() return PAPERDOLL_SIDEBARTAB_STATS end },
	{ key = "sets", label = "Sets", tab = function() return PAPERDOLL_SIDEBARTAB_EQUIPMENTMANAGER end },
	{ key = "titles", label = "Titles", tab = function() return PAPERDOLL_SIDEBARTAB_TITLES end },
}
local sideByKey = {}
for _, s in ipairs(SIDES) do sideByKey[s.key] = s end
local function sideOn(key) return sideByKey[key].tab().IsActive() end

-- one of the right pane's views shown, and painted (the hidden ones let their events pass)
local function setSide(page, side)
	if not sideOn(side) then side = "stats" end
	if page.side == "sets" and side ~= "sets" then leaveSets(page) end
	page.side = side
	page.stats:SetShown(side == "stats")
	page.sets:SetShown(side == "sets")
	page.titles:SetShown(side == "titles")
	for key, b in pairs(page.sideButtons) do
		b:SetSelected(key == side)
		b:SetEnabled(sideOn(key))
	end
	if side == "stats" then paintStats(page)
	elseif side == "sets" then paintSets(page)
	else page.titles:SetNodes(titleNodes()) end
end

-- a tab-like button lit while its view shows (the button's own highlight, kept over hover)
local function selectButton(b, on)
	b.highlight = on
	b:Paint()
end

local function buildSide(page)
	page.titles = HB.UI.TreeList(page, { rowHeight = TITLE_ROW, make = makeTitle, fill = fillTitle })
	page.titles:SetPoint("TOPLEFT", GEAR_W + 10, -SIDE_H)
	page.titles:SetPoint("BOTTOMRIGHT", -10, 0)
	page.sideButtons = {}
	local x = GEAR_W + 10
	for _, s in ipairs(SIDES) do
		local b = HB.UI.Button(page, s.label, 70, 20)
		b:SetPoint("TOPLEFT", x, 0)
		b.SetSelected = selectButton
		b:SetScript("OnClick", function() setSide(page, s.key) end)
		-- a disabled tab says why (the game's template keeps motionScriptsWhileDisabled)
		-- blizzard: own-character
		b:SetMotionScriptsWhileDisabled(true)
		b:HookScript("OnEnter", function(self)
			local why = s.tab().disabledTooltip
			if type(why) == "function" then why = why() end
			if sideOn(s.key) or not why then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(why)
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", GameTooltip_Hide)
		page.sideButtons[s.key] = b
		x = x + 74
	end
	buildSets(page)
	-- a title won or worn: the list and the name in the header
	-- blizzard: own-character
	page.titles:RegisterEvent("KNOWN_TITLES_UPDATE")
	page.titles:RegisterUnitEvent("UNIT_NAME_UPDATE", "player")
	page.titles:SetScript("OnEvent", function() refresh() end)
	page.side = "stats"
end

-- ---------------------------------------------------------------- gear: flyout
-- after the game's equipment flyout (Camelot EquipmentFlyout.lua, PaperDollFrameItemFlyout_*):
-- the modifier (Alt) over a slot lists the bag items that fit it, "Place in bags", and, while
-- a set is picked or edited, the entry that leaves the slot out of it or takes it back. A
-- frame of ours: the game's flyout frame is shared with its own character window.
local FLY_SIZE, FLY_GAP, FLY_EDGE, FLY_PER_ROW, FLY_PER_PAGE, FLY_NAV = 37, 4, 6, 5, 20, 22
local PLACE_IN_BAGS, IGNORE, UNIGNORE = "bags", "ignore", "unignore"
-- blizzard: own-character
local SPECIAL = {
	[PLACE_IN_BAGS] = { art = "Interface\\PaperDollInfoFrame\\UI-GearManager-ItemIntoBag", tip = function() return EQUIPMENT_MANAGER_PLACE_IN_BAGS end },
	[IGNORE] = { art = "Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Opaque", tip = function() return EQUIPMENT_MANAGER_IGNORE_SLOT end },
	[UNIGNORE] = { art = "Interface\\PaperDollInfoFrame\\UI-GearManager-Undo", tip = function() return EQUIPMENT_MANAGER_UNIGNORE_SLOT end },
}

-- the game's EquipmentFlyout_Show and PaperDollFrameItemFlyout_PostGetItems: the items for
-- the slot by location (bags in order), the worn one left out, then the entries in front
-- blizzard: own-character
local function setsEntry(page, id)
	local p = page.sets
	if p:IsShown() and (p.selected or p.editor:IsShown()) then
		return C_EquipmentSet.IsSlotIgnoredForSave(id) and UNIGNORE or IGNORE
	end
end

local function flyoutEntries(page, id)
	local found, out = {}, {}
	GetInventoryItemsForSlot(id, found)
	for location in pairs(found) do
		if location - id ~= ITEM_INVENTORY_LOCATION_PLAYER then out[#out + 1] = location end
	end
	table.sort(out)
	local special = setsEntry(page, id)
	if special then table.insert(out, 1, special) end
	if GetInventoryItemTexture("player", id) then table.insert(out, 1, PLACE_IN_BAGS) end
	return out
end

local function flyTip(b)
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	local s = SPECIAL[b.entry]
	if s then GameTooltip:SetText(s.tip(), 1, 1, 1) elseif b.setTooltip then b.setTooltip() end
	GameTooltip:Show()
end

-- the game's EquipmentFlyout_DisplayButton and _DisplaySpecialButton
-- blizzard: own-character
local function fillFlyButton(b, entry, slot)
	b.entry = entry
	local s = SPECIAL[entry]
	if s then
		SetItemButtonTexture(b, s.art)
		SetItemButtonCount(b, 0)
		SetItemButtonQuality(b, nil, nil)
		HB.Kit.TintItem(b, false)
		b.Cooldown:Hide()
		b.setTooltip = nil
	else
		local itemID, _, texture, count, durability, maxDurability, _, _, start, duration, enable, setTooltip, quality =
			EquipmentManager_GetItemInfoByLocation(entry)
		if texture then
			SetItemButtonTexture(b, texture)
			SetItemButtonCount(b, count)
			HB.Kit.TintItem(b, maxDurability and durability == 0)
			SetItemButtonQuality(b, quality, itemID)
			CooldownFrame_Set(b.Cooldown, start, duration, enable)
		else
			SetItemButtonTexture(b, slot:EmptyArt())
			SetItemButtonCount(b, 0)
			HB.Kit.TintItem(b, false)
			SetItemButtonQuality(b, nil, nil)
			b.Cooldown:Hide()
		end
		b.setTooltip = texture and setTooltip or nil
	end
	if GameTooltip:IsOwned(b) then flyTip(b) end
end

local showFlyout   -- below

-- the game's PaperDollFrameItemFlyoutButton_OnClick: ignore or unignore the slot for the set,
-- or put the slot's item in the bags or a listed item on (not in combat for a slot the game
-- locks then)
-- blizzard: own-character
local function clickFlyout(page, entry)
	local slot = page.flyout.slot
	if not slot then return end
	local id = slot:GetID()
	if entry == IGNORE or entry == UNIGNORE then
		if entry ~= setsEntry(page, id) then showFlyout(page, slot) return end   -- the sets view moved on
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		if entry == IGNORE then C_EquipmentSet.IgnoreSlotForSave(id) else C_EquipmentSet.UnignoreSlotForSave(id) end
		local p = page.sets
		if p.selected and not p.editor:IsShown() then p.pending = true end
		paintSets(page)
		showFlyout(page, slot)
		return
	end
	if UnitAffectingCombat("player") and not INVSLOTS_EQUIPABLE_IN_COMBAT[id] then
		UIErrorsFrame:AddMessage(ERR_CLIENT_LOCKED_OUT, 1.0, 0.1, 0.1, 1.0)
		return
	end
	local action
	if entry == PLACE_IN_BAGS then action = EquipmentManager_UnequipItemInSlot(id)
	else action = EquipmentManager_EquipItemByLocation(entry, id) end
	if action then EquipmentManager_RunAction(action) end
end

-- blizzard: own-character
local function flyButton(page, i)
	local fly = page.flyout
	local b = CreateFrame("ItemButton", nil, fly)
	b:SetSize(FLY_SIZE, FLY_SIZE)
	local row, col = math.floor((i - 1) / FLY_PER_ROW), (i - 1) % FLY_PER_ROW
	b:SetPoint("TOPLEFT", FLY_EDGE + col * (FLY_SIZE + FLY_GAP), -FLY_EDGE - row * (FLY_SIZE + FLY_GAP))
	b.Cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.Cooldown:SetAllPoints()
	b:SetScript("OnEnter", flyTip)
	b.UpdateTooltip = flyTip
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self) clickFlyout(page, self.entry) end)
	fly.buttons[i] = b
	return b
end

-- beside the slot, away from the model: right of the left column, left of the right one,
-- above the bottom row
local function placeFlyout(fly, slot)
	fly:ClearAllPoints()
	if slot.flyoutSide == "LEFT" then fly:SetPoint("TOPRIGHT", slot, "TOPLEFT", -4, FLY_EDGE)
	elseif slot.flyoutSide == "UP" then fly:SetPoint("BOTTOMLEFT", slot, "TOPLEFT", -FLY_EDGE, 4)
	else fly:SetPoint("TOPLEFT", slot, "TOPRIGHT", 4, FLY_EDGE) end
end

-- the game's EquipmentFlyout_Show and _UpdateItems: one page of entries; hidden with none
showFlyout = function(page, slot)
	local fly = page.flyout
	if fly.slot ~= slot then fly.pageNo = 1 end
	fly.slot, fly.setsEntry = slot, setsEntry(page, slot:GetID())
	local entries = flyoutEntries(page, slot:GetID())
	if #entries == 0 then fly:Hide() return end
	local pages = math.ceil(#entries / FLY_PER_PAGE)
	fly.pageNo = math.max(1, math.min(fly.pageNo or 1, pages))
	local first = (fly.pageNo - 1) * FLY_PER_PAGE
	local n = math.min(FLY_PER_PAGE, #entries - first)
	for i = 1, math.max(n, #fly.buttons) do
		if i <= n then
			local b = fly.buttons[i] or flyButton(page, i)
			fillFlyButton(b, entries[first + i], slot)
			b:Show()
		else
			fly.buttons[i]:Hide()
		end
	end
	local count = fly.pageNo > 1 and FLY_PER_PAGE or n   -- past the first page, full pages
	local cols, rows = math.min(count, FLY_PER_ROW), math.ceil(count / FLY_PER_ROW)
	fly.nav:SetShown(pages > 1)
	fly.prev:SetEnabled(fly.pageNo > 1)
	fly.next:SetEnabled(fly.pageNo < pages)
	fly:SetSize(2 * FLY_EDGE + cols * FLY_SIZE + (cols - 1) * FLY_GAP,
		2 * FLY_EDGE + rows * FLY_SIZE + (rows - 1) * FLY_GAP + (pages > 1 and FLY_NAV or 0))
	placeFlyout(fly, slot)
	fly:Show()
end

-- the game's EquipmentFlyout_UpdateFlyout: shown while the modifier is held over the slot
-- (not the ammo slot)
-- blizzard: own-character
local function updateFlyout(page, slot)
	if slot:GetID() == INVSLOT_AMMO then return end
	local fly, held = page.flyout, IsModifiedClick("SHOWITEMFLYOUT")
	local mine = fly:IsShown() and fly.slot == slot
	if held and not mine then
		showFlyout(page, slot)
		slot:UpdateTooltip()   -- beside the flyout now
	elseif mine and not held then
		fly:Hide()
	end
end

-- the slot's tooltip below the flyout while it shows (EquipmentFlyout_SetTooltipAnchor)
local function slotTipAnchor(page)
	return function(slot)
		local fly = page.flyout
		if fly:IsShown() and fly.slot == slot then return fly, "ANCHOR_RIGHT", 6, -fly:GetHeight() - 6 end
		return slot, "ANCHOR_RIGHT"
	end
end

-- the game's EquipmentFlyout_OnShow, _OnHide, _OnEvent and _OnUpdate: bag changes refresh it
-- (once a frame: they come in bursts), letting go of the modifier closes it
-- blizzard: own-character
local function buildFlyout(page)
	local fly = CreateFrame("Frame", nil, page)
	S.Border(fly, "bg", "accent")
	fly:SetFrameLevel(page:GetFrameLevel() + 20)
	fly:EnableMouse(true)
	fly:Hide()
	fly.buttons = {}
	page.flyout = fly
	fly.nav = CreateFrame("Frame", nil, fly)
	fly.nav:SetPoint("BOTTOMLEFT", FLY_EDGE, FLY_EDGE)
	fly.nav:SetPoint("BOTTOMRIGHT", -FLY_EDGE, FLY_EDGE)
	fly.nav:SetHeight(FLY_NAV - 4)
	fly.prev = HB.UI.Button(fly.nav, "<", 30, FLY_NAV - 4)
	fly.prev:SetPoint("LEFT")
	fly.next = HB.UI.Button(fly.nav, ">", 30, FLY_NAV - 4)
	fly.next:SetPoint("RIGHT")
	local function turn(delta)
		fly.pageNo = fly.pageNo + delta
		showFlyout(page, fly.slot)
	end
	fly.prev:SetScript("OnClick", function() turn(-1) end)
	fly.next:SetScript("OnClick", function() turn(1) end)
	fly:SetScript("OnShow", function(self)
		self:RegisterEvent("BAG_UPDATE")
		self:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	end)
	fly:SetScript("OnHide", function(self)
		self:UnregisterEvent("BAG_UPDATE")
		self:UnregisterEvent("UNIT_INVENTORY_CHANGED")
		self.slot, self.stale, self.setsEntry = nil, nil, nil
	end)
	fly:SetScript("OnEvent", function(self) self.stale = true end)
	fly:SetScript("OnUpdate", function(self)
		if self.stale or setsEntry(page, self.slot:GetID()) ~= self.setsEntry then   -- the items or the sets view changed
			self.stale = nil
			showFlyout(page, self.slot)
		end
		if self:IsShown() and not IsModifiedClick("SHOWITEMFLYOUT") then
			local slot = self.slot
			self:Hide()
			if slot:IsMouseOver() then slot:UpdateTooltip() end
		end
	end)
	-- the hovered slot hears the modifier (the game's slot OnEvent)
	local hover = CreateFrame("Frame", nil, page)
	hover:SetScript("OnEvent", function()
		local slot = hover.slot
		if slot and IsModifiedClick("SHOWITEMFLYOUT") and slot:IsMouseOver() then updateFlyout(page, slot) end
	end)
	page.flyoutWatch = hover
	for _, slot in pairs(page.slots) do
		slot.tooltipAnchor = slotTipAnchor(page)
		slot:HookScript("OnEnter", function(self)
			hover.slot = self
			hover:RegisterEvent("MODIFIER_STATE_CHANGED")
			updateFlyout(page, self)
		end)
		local function leave(self)
			if hover.slot == self then
				hover.slot = nil
				hover:UnregisterEvent("MODIFIER_STATE_CHANGED")
			end
		end
		slot:HookScript("OnLeave", leave)
		slot:HookScript("OnHide", function(self)   -- a slot the game stops showing (ranged, ammo)
			leave(self)
			if fly.slot == self then fly:Hide() end
		end)
	end
end

local function buildGear(page)
	page.slots = {}
	local function column(names, point, x, side)
		for i, name in ipairs(names) do
			local s = HB.Kit.ItemSlot(page, "player", name)
			if s then
				s:SetSize(SLOT, SLOT)
				s:SetPoint(point, page, point, x, -(i - 1) * (SLOT + SLOT_GAP))
				s.flyoutSide = side
				page.slots[name] = s
			end
		end
	end
	column(LEFT_SLOTS, "TOPLEFT", 0, "RIGHT")
	column(RIGHT_SLOTS, "TOPLEFT", GEAR_W - SLOT, "LEFT")
	for _, name in ipairs(BOTTOM_SLOTS) do
		local s = HB.Kit.ItemSlot(page, "player", name)
		if s then s:SetSize(SLOT, SLOT) s.flyoutSide = "UP" page.slots[name] = s end
	end
	page.model = HB.Kit.Model(page, { onDrop = equipCursor })
	page.model:SetPoint("TOPLEFT", SLOT + 10, 0)
	page.model:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", GEAR_W - SLOT - 10, SLOT + 10)
	buildStats(page)
	buildSide(page)
	buildFlyout(page)
end


-- the bottom row centred under the model, without the slots the game leaves out
local function layoutGear(page)
	local shown = {}
	for _, name in ipairs(BOTTOM_SLOTS) do
		local s = page.slots[name]
		if s then
			local on = bottomShown(name)
			s:SetShown(on)
			if on then shown[#shown + 1] = s end
		end
	end
	local x = -(#shown * SLOT + (#shown - 1) * SLOT_GAP) / 2
	for _, s in ipairs(shown) do
		s:ClearAllPoints()
		s:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", GEAR_W / 2 + x, 0)
		x = x + SLOT + SLOT_GAP
	end
end

-- ---------------------------------------------------------------- the window
-- our tabs, each shown while the switch that makes it ours is on
local TABS = {
	{ key = "gear", label = "Character", setting = "owGear", build = buildGear,
		first = function() win.tabPages.gear.model:SetUnit("player") end,
		fill = function(page) layoutGear(page) setSide(page, page.side) end,
		leave = function()
			local page = win.tabPages.gear
			page.flyout:Hide()
			if page.side == "sets" then leaveSets(page) end
		end },
	{ key = "reputation", label = "Reputation", setting = "owReputation", build = buildReputation,
		first = selectFirst, fill = function(page)
			page.list:SetNodes(nodes(factions(), "factionIndex", childDepth))
			refreshPane(page.pane)
		end },
	{ key = "currency", label = "Currency", setting = "owCurrency", build = buildCurrency,
		first = selectFirstCurrency, fill = refreshCurrency, leave = leaveCurrency },
	{ key = "pvp", label = "PvP", setting = "owPvp", build = buildPvp,
		first = startPvp, fill = refreshPvp, leave = leavePvp },
	{ key = "skills", label = "Skills", setting = "owSkills", build = buildSkills,
		first = selectFirstSkill, fill = function(page)
			page.list:SetNodes(nodes(skills(), "skillIndex", childDepth))
			refreshSkillPane(page.pane)
		end },
	{ key = "statistics", label = "Statistics", setting = "owStatistics", build = buildStatistics,
		first = function() end, fill = refreshStatistics },
}
local byKey = {}
for _, t in ipairs(TABS) do byKey[t.key] = t end

local function tabOn(key) local t = byKey[key] return t ~= nil and t.setting ~= nil and HB.db[t.setting] == true end
local function firstOn() for _, t in ipairs(TABS) do if tabOn(t.key) then return t.key end end end

local function showTab(w, key)
	local was = byKey[w.tab]
	if was and was.key ~= key and was.leave then was.leave() end
	w.tab = key
	for _, t in ipairs(TABS) do
		if t.page then t.page:SetShown(t.key == key) end
		w.tabs[t.key]:SetSelected(t.key == key)
	end
	byKey[key].first()
	refresh()   -- a shown window switched to this tab (a key, the game's tab) fills it now
end

refresh = function()
	if not (win and win:IsShown()) then return end
	-- blizzard: own-character
	win.name:SetText(("%s  -  level %d %s"):format(UnitPVPName("player") or UnitName("player"), UnitLevel("player"), UnitClass("player")))
	HB.Kit.PaintPortrait(win.portrait, "player")
	local t = byKey[win.tab]
	if t and t.fill then t.fill(t.page) end
end

local TAB_X, TAB_GAP = 64, 4
local TAB_W = math.floor((W - TAB_X - 10 - TAB_GAP * (#TABS - 1)) / #TABS)   -- every tab inside the window

-- the tabs of the pages switched on, side by side from the left
local function layoutTabs(w)
	local x = TAB_X
	for _, t in ipairs(TABS) do
		local b, shown = w.tabs[t.key], tabOn(t.key)
		b:SetShown(shown)
		if shown then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, -58)
			x = x + TAB_W + TAB_GAP
		end
	end
end

local function build(w)
	win = w
	local frame = CreateFrame("Frame", nil, w)
	frame:SetSize(44, 44)
	frame:SetPoint("TOPLEFT", 10, -32)
	S.Border(frame)
	w.portrait = HB.Kit.Portrait(frame)
	w.portrait.frame:SetPoint("TOPLEFT", 2, -2)
	w.portrait.frame:SetPoint("BOTTOMRIGHT", -2, 2)
	w.name = S.Text(w, 14)
	w.name:SetPoint("LEFT", frame, "RIGHT", 10, 0)
	w.tabs, w.tabPages = {}, {}
	for _, t in ipairs(TABS) do
		local b = HB.UI.Button(w, t.label, TAB_W, 20)
		b.SetSelected = selectButton
		b:SetScript("OnClick", function() if tabOn(t.key) then showTab(w, t.key) end end)
		w.tabs[t.key] = b
		if t.build then
			t.page = CreateFrame("Frame", nil, w)
			t.page:SetPoint("TOPLEFT", 10, -86)
			t.page:SetPoint("BOTTOMRIGHT", -10, 10)
			t.build(t.page)
			w.tabPages[t.key] = t.page
		end
		if t.key == "pvp" then pvpPage = t.page end
	end
	layoutTabs(w)
	showTab(w, firstOn())
	w:HookScript("OnHide", function(self)
		local t = byKey[self.tab]
		if t and t.leave then t.leave() end
	end)
end

-- blizzard: own-character
local function start(part)
	for _, e in ipairs({ "UPDATE_FACTION", "QUEST_LOG_UPDATE", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "MAJOR_FACTION_UNLOCKED",
		"SKILL_LINES_CHANGED", "CURRENCY_DISPLAY_UPDATE", "ACCOUNT_CHARACTER_CURRENCY_DATA_RECEIVED", "CURRENCY_TRANSFER_FAILED",
		"CURRENCY_TRANSFER_INITIATED", "CRITERIA_UPDATE" }) do
		part:RegisterEvent(e, refresh)
	end
end

-- blizzard: own-character
HB.OwnWindows.Register({
	id = "character", kind = "keys", settings = { "owGear", "owReputation", "owCurrency", "owPvp", "owSkills", "owStatistics" }, frame = "CharacterFrame",
	title = "Character", name = "Character", posKey = "owCharacterPos", size = { W, H },
	loaded = function() return CharacterFrame ~= nil end,
	load = function() return CharacterFrame ~= nil end,
	bindings = { TOGGLECHARACTER0 = "gear", TOGGLECHARACTER2 = "reputation", TOGGLECURRENCY = "currency", TOGGLECHARACTER4 = "pvp" },
	-- the game's openers refuse: the character window ruled off, no currency yet (ToggleTokenFrame)
	blocked = function(tab)
		return C_GameRules.IsGameRuleActive(Enum.GameRule.CharacterPanelDisabled)
			or (tab == "currency" and C_CurrencyInfo.GetCurrencyListSize() <= 0)
	end,
	tabOf = function(w) return w.tab end,
	tabOn = tabOn,
	select = function(w, tab) showTab(w, tab) end,
	start = start, build = build,
	switched = layoutTabs,
	refresh = function(w)
		layoutTabs(w)
		if not tabOn(w.tab) then showTab(w, firstOn()) return end   -- its tab switched off while ours was closed
		byKey[w.tab].first()
		refresh()
	end,
})
