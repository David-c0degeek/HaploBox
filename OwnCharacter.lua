-- The character window as a HaploBox window (part: Own windows), after the game's Camelot
-- CharacterFrame: the player's name, level and class with a square portrait, and its tabs.
-- Tabs not built yet stay the game's: "Character" (the gear) opens the game's window. The
-- reputation tab follows the game's ReputationFrame: the faction list with its headers (folded
-- through the game's own header state), standing bars by kind (standard, friendship, renown,
-- paragon), at war, and the chosen faction's pane: standing, description, account-wide, At war,
-- Inactive and Show as experience bar.
local HB = HaploBox
local S = HB.Style

local W, H, ROW = 600, 500, 22
local LIST_W = 340

-- our tab -> the game's page (CHARACTERFRAME_SUBFRAMES)
-- blizzard: own-character
local FRAMES = { character = "PaperDollFrame", reputation = "ReputationFrame" }
local OURS = { ReputationFrame = "reputation" }   -- the game's pages that are ours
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

-- the game's list as a tree: top headers, their sub-headers, the factions under each
local function nodes()
	local top, head, sub = {}, nil, nil
	for _, d in ipairs(factions()) do
		local node = { key = d.factionIndex, data = d, children = {} }
		if d.isHeader and not d.isChild then
			top[#top + 1] = node
			head, sub = node, nil
		elseif d.isHeader then
			table.insert(head and head.children or top, node)
			sub = node
		elseif d.isChild and sub then
			table.insert(sub.children, node)
		else
			table.insert(head and head.children or top, node)
		end
	end
	return top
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

local function paintBar(bar, d)
	local hi, v, c, text, counts = standing(d)
	bar:SetMinMaxValues(0, math.max(hi, 1))
	bar:SetValue(v)
	if c then bar:SetStatusBarColor(c.r, c.g, c.b) end
	bar.standing, bar.progress = text, counts and ("%s / %s"):format(BreakUpLargeNumbers(v), BreakUpLargeNumbers(hi)) or nil
	bar.text:SetText(bar.hot and bar.progress or text)
end

-- blizzard: own-character
local function paragon(d)
	if not C_Reputation.IsFactionParagonForCurrentPlayer(d.factionID) then return nil end
	local value, threshold, _, pending, tooLow = C_Reputation.GetFactionParagonInfo(d.factionID)
	return { value = value, threshold = threshold, ready = pending and not tooLow }
end

local refresh

local function fillRow(row, node)
	local d = node.data
	local header = d.isHeader
	row.fold:SetShown(header)
	row.toggle:SetText(d.isCollapsed and "+" or "-")
	row.name:SetText(d.name or "")
	if header and not d.isChild then
		row.name:SetTextColor(S.Color("accent"))
	elseif d.atWarWith then
		row.name:SetTextColor(1, 0.25, 0.25)
	else
		row.name:SetTextColor(1, 1, 1)
	end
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
local function rowTooltip(row)
	local d = row.node and row.node.data
	if not d then return end
	row.bar.hot = true
	if row.bar:IsShown() then row.bar.text:SetText(row.bar.progress or row.bar.standing) end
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

local function fold(d)
	if d.isCollapsed then C_Reputation.ExpandFactionHeader(d.factionIndex) else C_Reputation.CollapseFactionHeader(d.factionIndex) end
end

local function makeRow(row)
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
		fold(row.node.data)
		refresh()
	end)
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
	row:SetScript("OnEnter", rowTooltip)
	row:SetScript("OnLeave", function(self)
		self.bar.hot = false
		if self.bar:IsShown() then self.bar.text:SetText(self.bar.standing) end
		GameTooltip:Hide()
		EmbeddedItemTooltip_Hide(EmbeddedItemTooltip)
	end)
	-- blizzard: own-character
	row:SetScript("OnClick", function(self)
		local d = self.node.data
		if d.isHeader and not d.isHeaderWithRep then fold(d) else C_Reputation.SetSelectedFaction(d.factionIndex) end
		refresh()
	end)
end

local function check(parent, label, y, click)
	local t = HB.UI.Toggle(parent)
	t:SetPoint("TOPLEFT", 8, y)
	t.label = S.Text(parent, 12)
	t.label:SetPoint("LEFT", t, "RIGHT", 6, 0)
	t.label:SetText(label)
	t:SetScript("OnClick", click)
	return t
end

-- blizzard: own-character
local function buildReputation(page)
	page.list = HB.UI.TreeList(page, { rowHeight = ROW, make = makeRow, fill = fillRow })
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

-- ---------------------------------------------------------------- the window
local TABS = {
	{ key = "character", label = "Character" },   -- the gear: the game's window for now
	{ key = "reputation", label = "Reputation", build = buildReputation },
}

local function showTab(w, key)
	w.tab = key
	for _, t in ipairs(TABS) do
		if t.page then t.page:SetShown(t.key == key) end
		w.tabs[t.key]:SetSelected(t.key == key)
	end
end

refresh = function()
	if not (win and win:IsShown()) then return end
	-- blizzard: own-character
	win.name:SetText(("%s  -  level %d %s"):format(UnitPVPName("player") or UnitName("player"), UnitLevel("player"), UnitClass("player")))
	HB.Kit.PaintPortrait(win.portrait, "player")
	if win.tab == "reputation" then
		local page = TABS[2].page
		page.list:SetNodes(nodes())
		refreshPane(page.pane)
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
	local x = 64
	for _, t in ipairs(TABS) do
		local b = HB.UI.Button(w, t.label, 100, 20)
		b:SetPoint("TOPLEFT", x, -58)
		x = x + 104
		b.SetSelected = function(self, on) self.label:SetTextColor(S.Color(on and "accent" or "text")) end
		b:SetScript("OnClick", function()
			if t.build then
				showTab(w, t.key)
				refresh()
			else   -- not ours yet: the game's window on that page
				w:Hide()
				ToggleCharacter(FRAMES[t.key])
			end
		end)
		w.tabs[t.key] = b
		if t.build then
			t.page = CreateFrame("Frame", nil, w)
			t.page:SetPoint("TOPLEFT", 10, -86)
			t.page:SetPoint("BOTTOMRIGHT", -10, 10)
			t.build(t.page)
			w.tabPages[t.key] = t.page
		end
	end
	showTab(w, "reputation")
end

-- blizzard: own-character
local function start(part)
	for _, e in ipairs({ "UPDATE_FACTION", "QUEST_LOG_UPDATE", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "MAJOR_FACTION_UNLOCKED" }) do
		part:RegisterEvent(e, refresh)
	end
end

-- blizzard: own-character
HB.OwnWindows.Register({
	id = "character", kind = "panel", setting = "owReputation", frame = "CharacterFrame",
	title = "Character", name = "Character", posKey = "owCharacterPos", size = { W, H },
	loaded = function() return CharacterFrame ~= nil end,
	load = function() return CharacterFrame ~= nil end,
	open = function() ToggleCharacter(FRAMES[win and win.tab or "character"]) end,
	switches = "ShowSubFrame",
	passes = function(f) return OURS[f.activeSubframe] == nil end,
	redirected = function(f, w) showTab(w, OURS[f.activeSubframe]) end,
	bindings = { TOGGLECHARACTER2 = "reputation" },
	blocked = function() return C_GameRules.IsGameRuleActive(Enum.GameRule.CharacterPanelDisabled) end,
	openTab = function(tab) ToggleCharacter(FRAMES[tab]) end,
	tabOf = function(w) return w.tab end,
	select = function(w, tab) showTab(w, tab) end,
	start = start, build = build,
	refresh = function()
		selectFirst()
		refresh()
	end,
})
