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

local function start(on, db)
	characterFrame()
	reputation()
	skillInfo()
	liveShowHide()
	W.shift, W.combat, W.panelStays = false, false, false
	W.bindings = { TOGGLECHARACTER2 = { "U" }, TOGGLECHARACTER0 = { "C" } }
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
