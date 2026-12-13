-- Own windows: the talents as HaploBox's window, drawn from the game's talent tree.

-- The tree: W.tree.nodes[id] = node info as C_Traits.GetNodeInfo returns it; W.tree.entries[entryID]
-- = { definitionID, spell, name, icon, passive }.
local function node(id, x, y, o)
	local n = { ID = id, posX = x, posY = y, flags = 0, entryIDs = o.entries or { id * 10 }, entryIDsWithCommittedRanks = {},
		canPurchaseRank = o.buy or false, canRefundRank = false, isAvailable = o.available ~= false, isVisible = o.visible ~= false,
		isDisplayError = false, ranksPurchased = o.ranks or 0, ranksIncreased = 0, entryIDToRanksIncreased = {},
		activeRank = o.ranks or 0, currentRank = o.ranks or 0, maxRanks = o.max or 1, totalMaxRanks = o.max or 1,
		type = o.type or 0, visibleEdges = o.edges or {}, meetsEdgeRequirements = o.edgesMet ~= false, groupIDs = { 1 },
		conditionIDs = o.conditions or {}, isCascadeRepurchasable = false }
	n.canRefundRank = n.ranksPurchased > 0
	if n.ranksPurchased > 0 and not o.noActive then n.activeEntry = { entryID = n.entryIDs[1], rank = n.ranksPurchased } end
	if n.ranksPurchased < n.maxRanks then n.nextEntry = { entryID = n.entryIDs[1], rank = n.ranksPurchased + 1 } end
	return n
end

local function talentGame()
	Enum.TraitNodeType = { Single = 0, Tiered = 1, Selection = 2, SubTreeSelection = 3 }
	Enum.TraitEdgeVisualStyle = { None = 0, Straight = 1 }
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
	YELLOW_FONT_COLOR, GREEN_FONT_COLOR, RED_FONT_COLOR = color(1, 1, 0), color(0, 1, 0), color(1, 0, 0)
	DISABLED_FONT_COLOR, GRAY_FONT_COLOR = color(0.5, 0.5, 0.5), color(0.6, 0.6, 0.6)
	TALENTS, UNSPENT_POINTS, TALENT_BUTTON_TOOLTIP_RANK_FORMAT = "Talents", "Unspent", "Rank %d/%d"
	TALENT_BUTTON_TOOLTIP_NEXT_RANK, TALENT_FRAME_GATE_TOOLTIP_FORMAT = "Next rank:", "Spend %d more"
	W.tree = {
		nodes = {
			[1] = node(1, 1000, 1500, { ranks = 2, max = 3, buy = true,
				edges = { { targetNode = 2, visualStyle = 1, type = 2, isActive = true }, { targetNode = 6, visualStyle = 1, type = 2, isActive = false } } }),
			[2] = node(2, 1000, 2100, { ranks = 1, max = 1, edges = { { targetNode = 3, visualStyle = 1, type = 2, isActive = false } } }),
			[3] = node(3, 1000, 2700, { available = false, conditions = { 900 } }),
			[4] = node(4, 1600, 1500, { type = 2, buy = true, entries = { 41, 42 } }),
			[5] = node(5, 1600, 2100, { visible = false }),
			[6] = node(6, 400, 2100, { ranks = 1, edgesMet = false }),
		},
		order = { 1, 2, 3, 4, 5, 6 },
		entries = {},
	}
	for id, n in pairs(W.tree.nodes) do
		for _, e in ipairs(n.entryIDs) do
			W.tree.entries[e] = { definitionID = e + 1000, spell = e + 5000, name = "Talent " .. e, icon = e + 9000, passive = id == 2 }
		end
	end
	W.canUse, W.specGroup, W.config = true, 1, 77
	local function entry(e) return W.tree.entries[e] end
	local function def(d) for _, e in pairs(W.tree.entries) do if e.definitionID == d then return e end end end
	C_ClassTalents = { GetActiveConfigID = function() return W.config end }
	C_SpecializationInfo = C_SpecializationInfo or {}
	C_SpecializationInfo.GetActiveSpecGroup = function() return W.specGroup end
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function(g) if not (g == 2 and W.noSecond) then return 100 + g end end
	GetNumSpecGroups = function() return W.groups or 1 end
	PlayerUtil = { CanUseClassTalents = function() return W.canUse end }
	C_Traits = {
		GetConfigInfo = function(id) if id == W.config or id == 101 or id == 102 then return { ID = id, treeIDs = { 5 } } end end,
		GetTreeNodes = function() return W.tree.order end,
		GetNodeInfo = function(_, id) return W.tree.nodes[id] end,
		GetEntryInfo = function(_, e) local x = entry(e) return x and { definitionID = x.definitionID, isAvailable = true } end,
		GetDefinitionInfo = function(d) local x = def(d) return x and { spellID = x.spell, overriddenSpellID = x.replaces } end,
		GetNodeCost = function() return { { ID = 7, amount = 1 } } end,
		GetTreeCurrencyInfo = function()
			return { { traitCurrencyID = 7, quantity = W.points or 3, spent = 20 }, { traitCurrencyID = 8, quantity = 0, spent = 0 } }
		end,
		GetGroupDisplayInfoByTreeID = function() return { { groupID = 1, displayName = "Arcane", icon = 11 }, { groupID = 2, displayName = "Fire", icon = 12 } } end,
		GetGroupCurrencyInfo = function() return { { traitNodeGroupID = 1, currencyInfos = { { spent = 5 } } } } end,
		GetTreeInfo = function() return { gates = { { topLeftNodeID = 3, conditionID = 900 }, { topLeftNodeID = 2, conditionID = 901 } } } end,
		GetConditionInfo = function(_, c)
			local gate = { isGate = true, type = 1, tooltipFormat = "Spend %d in %s" }
			if c == 900 then gate.isMet, gate.traitCurrencyID, gate.spentAmountRequired = W.gateMet == true, 7, 8 return gate end
			gate.isMet, gate.traitCurrencyID, gate.spentAmountRequired = false, 7, 4   -- the same currency: one gate only
			return gate
		end,
		-- the staged build: each change is recorded in W.calls; W.refuse makes the client refuse it
		ConfigHasStagedChanges = function() return W.staged == true end,
		PurchaseRank = function(_, id)
			W.calls[#W.calls + 1] = "buy " .. id
			if W.refuse then return false end
			local n = W.tree.nodes[id]
			n.ranksPurchased, n.activeRank, n.currentRank = n.ranksPurchased + 1, n.activeRank + 1, n.currentRank + 1
			n.canRefundRank, W.staged = true, true
			return true
		end,
		RefundRank = function(_, id, clear)
			W.calls[#W.calls + 1] = "refund " .. id .. " " .. tostring(clear)
			local n = W.tree.nodes[id]
			n.ranksPurchased, n.activeRank, n.currentRank = n.ranksPurchased - 1, n.activeRank - 1, n.currentRank - 1
			W.staged = true
			return true
		end,
		SetSelection = function(_, id, e, clear)
			W.calls[#W.calls + 1] = "select " .. id .. " " .. tostring(e) .. (e and " " .. tostring(clear) or "")
			local n = W.tree.nodes[id]
			n.activeEntry = e and { entryID = e, rank = 1 } or nil
			n.ranksPurchased = e and 1 or 0
			n.activeRank, n.currentRank, n.canPurchaseRank, n.canRefundRank = n.ranksPurchased, n.ranksPurchased, e == nil, e ~= nil
			W.staged = true
			return true
		end,
		RollbackConfig = function() W.calls[#W.calls + 1] = "rollback" W.staged = false return true end,
		ResetTreeByCurrency = function(_, tree, cur) W.calls[#W.calls + 1] = "reset " .. tree .. " " .. cur return true end,
	}
	C_ClassTalents.CanChangeTalents = function() return W.canChange ~= false, false, W.changeError end
	C_ClassTalents.CommitConfig = function(saved) W.calls[#W.calls + 1] = "commit " .. tostring(saved) return W.commitOK ~= false end
	Constants = { TraitConsts = { COMMIT_COMBAT_TRAIT_CONFIG_CHANGES_SPELL_ID = 384255 } }
	Enum.TraitConditionType = { RanksAllowed = 3, DisplayError = 9 }
	W.calls, W.staged, W.uiErrors = {}, false, {}
	UIErrorsFrame.AddExternalErrorMessage = function(_, m) W.uiErrors[#W.uiErrors + 1] = m end
	TALENT_BUTTON_TOOLTIP_PURCHASE_INSTRUCTIONS, TALENT_BUTTON_TOOLTIP_REFUND_INSTRUCTIONS = "Click to learn", "Right-click to unlearn"
	TALENT_BUTTON_TOOLTIP_REFUND_INVALID_LINKS_ERROR, TALENT_BUTTON_TOOLTIP_REFUND_INVALID_CONDITIONS_ERROR = "Links broken", "Conditions broken"
	GENERIC_TRAIT_FRAME_EDGE_REQUIREMENTS_BUTTON_TOOLTIP, TALENT_FRAME_CONFIG_OPERATION_TOO_FAST = "Requires the talents before", "Too fast"
	GENERIC_TRAIT_FRAME_INTERNAL_ERROR, TALENT_FRAME_REFUND_INVALID_ERROR = "Internal error", "Fix the red talents"
	TALENT_FRAME_RESET_BUTTON_DROPDOWN_TITLE, TALENT_FRAME_RESET_BUTTON_DROPDOWN_LEFT = "Reset", "Class"
	TALENT_FRAME_RESET_BUTTON_DROPDOWN_RIGHT, TALENT_FRAME_RESET_BUTTON_DROPDOWN_ALL = "Spec", "All"
	TALENT_FRAME_APPLY_BUTTON_TEXT, TALENT_FRAME_DISCARD_CHANGES_BUTTON_TOOLTIP, TALENT_FRAME_RESET = "Apply", "Undo changes", "Reset"
	C_Spell.GetSpellName = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.name end end end
	C_Spell.GetSpellTexture = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.icon end end end
	C_Spell.GetSpellLink = function(id) return "[spell " .. id .. "]" end
	C_Spell.IsSpellPassive = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.passive end end end
	C_Spell.PickupSpell = function(id) W.picked = id end
	C_Spell.GetSpellDescription = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.desc end end end
	C_ActionBar = C_ActionBar or {}
	C_ActionBar.FindSpellActionButtons = function(id) return W.slots and W.slots[id] end
	strcmputf8i = function(a, b) a, b = a:lower(), b:lower() return a == b and 0 or (a < b and -1 or 1) end
	DUAL_SPEC_PRIMARY, DUAL_SPEC_SECONDARY, TALENT_SPEC_LOCKED, TALENT_SPEC_ACTIVE = "Primary", "Secondary", "Locked", "Active"
	TALENT_FRAME_SEARCH_NOT_ON_ACTIONBAR, TALENT_FRAME_SEARCH_PREVIEW_OVERFLOW_FORMAT = "Not on Action Bar", "+%d more"
	CLASS_TALENT_SEARCH_OPTION_HIDE_PASSIVES, CLASS_TALENT_SEARCH_OPTION_SHOW_RANKS = "Hide passives", "Show ranks"
	TALENT_FRAME_SEARCH_TOOLTIP_MATCH, TALENT_FRAME_SEARCH_TOOLTIP_EXACT_MATCH = "Match", "Exact match"
	TALENT_FRAME_SEARCH_TOOLTIP_RELATED_MATCH, TALENT_FRAME_SEARCH_TOOLTIP_NOT_ON_ACTIONBAR = "Related", "Not on a bar"
	ChatFrameUtil = { InsertLink = function(l) W.linked = l return true end }
	W.tip = {}
	GameTooltip.SetText = function(_, t) W.tip = { t } end
	GameTooltip.AddLine = function(_, t) W.tip[#W.tip + 1] = t end
	GameTooltip.AppendInfo = function(_, kind, id, rank) W.tip[#W.tip + 1] = kind .. " " .. id .. " " .. rank end
	-- the game's PlayerSpellsFrame (Blizzard_PlayerSpells): the talents key toggles it on its
	-- talents page, the spellbook keys on its spellbook page
	W.addonsLoaded = { Blizzard_PlayerSpells = true }
	CreateFrame("Frame", "PlayerSpellsFrame")
	PlayerSpellsFrame.shown, PlayerSpellsFrame.tab = false, 2
	PlayerSpellsFrame.IsFrameTabActive = function(self, t) return self.tab == t end
	PlayerSpellsFrame.SetTab = function(self, t) self.tab = t end
	PlayerSpellsFrame.SpellBookFrame = CreateFrame("Frame", nil, PlayerSpellsFrame)
	PlayerSpellsFrame.SpellBookFrame.IsCategoryActive = function() return false end
	PlayerSpellsUtil = { FrameTabs = { ClassTalents = 2, SpellBook = 3 }, SpellBookCategories = { Pet = 3 },
		OpenToSpellBookTab = function() PlayerSpellsFrame.tab = 3 PlayerSpellsFrame:Show() end }
	function HideUIPanel(p) if not W.combat then p:Hide() end end
	-- an empty spellbook, for the spellbook window beside ours
	Enum.SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }
	Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
	C_SpellBook.GetNumSpellBookSkillLines = function() return 0 end
	C_SpellBook.HasPetSpells = function() return nil end
	PetHasSpellbook = function() return false end
	PET, SEARCH, PAGE_NUMBER, SPELL_PASSIVE = "Pet", "Search", "Page %d", "Passive"
	SPELLBOOK_FILTER_PASSIVES, SHOW_ALL_SPELL_RANKS, SPELLBOOK_USE_FLYOUTS = "Hide Passives", "Show All Ranks", "Use Flyouts"
	W.cvars = {}
end

local function gameTalents()
	if PlayerSpellsFrame:IsShown() then PlayerSpellsFrame:Hide() return end
	PlayerSpellsFrame.tab = 2
	PlayerSpellsFrame:Show()
end
local COMMANDS = { TOGGLETALENTS = gameTalents }
local function press(key)
	local o = W.overrides and W.overrides[key]
	if o and o.button then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) return end
	local command = o and o.command or GetBindingAction(key)
	if COMMANDS[command] then COMMANDS[command]() end
end

local function start(db)
	talentGame()
	liveShowHide()
	W.combat, W.shift, W.modified = false, false, {}
	W.bindings = { TOGGLETALENTS = { "N" }, TOGGLESPELLBOOK = { "P" } }
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owTalents == nil then db.owTalents = true end
	login(db)
	HB.layout.owTalentsPos = { 100, 700 }
end

local function ours() return HB.Test.OwnWindow("talents") end
local function ui() return HB.Test.Talents() end
local function shown(f) return f ~= nil and f:IsShown() end
local function nodeOf(id)
	for _, b in ipairs(ui().nodes) do if shown(b) and b.data and b.data.node.ID == id then return b end end
end
local function rgb(t) return table.concat({ t[1], t[2], t[3] }, ",") end
local function col(c) return table.concat({ c:GetRGB() }, ",") end
local function shownCount(list) local n = 0 for _, f in ipairs(list) do if shown(f) then n = n + 1 end end return n end

test("talents: off (the default): the key stays the game's", function()
	talentGame()
	W.bindings = { TOGGLETALENTS = { "N" } }
	login({ modules = { ownwindows = true } })
	eq(W.overrides and W.overrides.N, nil, "N not taken")
	press("N")
	eq(shown(PlayerSpellsFrame), true, "the game's talents")
	eq(ours(), nil, "ours never built")
end)

test("talents: the key opens ours over the game's tree; again closes it", function()
	start()
	eq(W.overrides.N.button, "HaploBoxOwnTalentsKeytalents", "N is ours")
	press("N")
	eq(shown(ours()), true, "ours")
	eq(shown(PlayerSpellsFrame), false, "the game's untouched")
	eq(shownCount(ui().nodes), 5, "every visible node (not the hidden one)")
	local b = nodeOf(1)
	eq(b.point[1] .. " " .. b.point[3] .. " " .. b.point[4] .. " " .. b.point[5], "CENTER TOPLEFT 89 -157", "at the game's place")
	eq(b.rank:GetText(), "2/3", "its rank")
	W.tree.nodes[1].currentRank = 3   -- a rank granted beyond those bought
	fire("TRAIT_NODE_CHANGED", 1)
	eq(b.rank:GetText(), "3/3", "the current rank, as the game's label")
	press("N")
	eq(shown(ours()), false, "closed")
end)

test("talents: each node shows the game's state", function()
	start()
	press("N")
	eq(rgb(nodeOf(1).edge.color), col(GREEN_FONT_COLOR), "a rank to buy: green")
	eq(rgb(nodeOf(2).edge.color), col(YELLOW_FONT_COLOR), "maxed: yellow")
	eq(rgb(nodeOf(3).edge.color), col(DISABLED_FONT_COLOR), "gated: grey")
	eq(nodeOf(3).icon.desaturated, true, "gated: dimmed")
	eq(rgb(nodeOf(6).edge.color), col(RED_FONT_COLOR), "bought without its requirement: red")
	W.points = 0
	fire("TRAIT_TREE_CURRENCY_INFO_UPDATED")
	eq(rgb(nodeOf(1).edge.color), col(GREEN_FONT_COLOR), "partly ranked, no points: still green")
	eq(rgb(nodeOf(4).edge.color), col(DISABLED_FONT_COLOR), "an open choice with no points: grey")
end)

test("talents: an open choice shows both entries; its tooltip names both", function()
	start()
	press("N")
	local b = nodeOf(4)
	eq(b.icon.texture, 9041, "the first entry's icon")
	eq(b.right.shown ~= false and b.right.texture, 9042, "the second's beside it")
	eq(b.rank:GetText(), "", "no rank on an open choice")
	b.scripts.OnEnter(b)
	eq(table.concat(W.tip, "|"), "Talent 41|GetTraitEntry 41 1| |Talent 42|GetTraitEntry 42 1| |Click to learn", "both entries")
end)

test("talents: edges, gates, tree headers and points as the game's", function()
	start()
	press("N")
	local lines = ui().lines
	eq(shownCount(lines), 3, "three edges")
	eq(lines[1].from[3] .. "," .. lines[1].from[4] .. " " .. lines[1].to[3] .. "," .. lines[1].to[4], "89,-157 89,-217", "node 1 to node 2")
	eq(rgb(lines[1].color), col(YELLOW_FONT_COLOR), "an active edge: yellow")
	eq(rgb(lines[2].color), col(GRAY_FONT_COLOR), "to a red node from one not maxed: grey")
	eq(rgb(lines[3].color), col(DISABLED_FONT_COLOR), "into a gated node: grey")
	eq(shownCount(ui().gates), 1, "one gate per currency")
	eq(ui().gates[1].text:GetText(), 8, "its points")
	W.gateMet = true
	fire("TRAIT_CONFIG_UPDATED", 77)
	eq(shownCount(ui().gates), 1, "the met gate goes; the other of that currency shows")
	eq(ui().gates[1].text:GetText(), 4, "the other's points")
	eq(shownCount(ui().headers), 2, "two trees")
	eq(ui().headers[1].name:GetText(), "Arcane", "its name")
	eq(ui().headers[1].spent:GetText(), 5, "its points spent")
	eq(ui().headers[2].spent:GetText(), 0, "none spent")
	eq(ui().unspent:GetText(), "Unspent 3", "points left")
end)

test("talents: tooltip with rank and next rank; Shift-click links; drag picks up", function()
	start()
	press("N")
	local b = nodeOf(1)
	b.scripts.OnEnter(b)
	eq(table.concat(W.tip, "|"), "Talent 10|Rank 2/3|GetTraitEntry 10 2| |Next rank:|GetTraitEntry 10 3| |Click to learn", "the game's lines")
	W.modified = { CHATLINK = true }
	b.scripts.OnClick(b, "LeftButton")
	eq(W.linked, "[spell 5010]", "linked")
	b.scripts.OnDragStart(b)
	eq(W.picked, 5010, "picked up")
	W.picked = nil
	local p = nodeOf(2)
	p.scripts.OnDragStart(p)
	eq(W.picked, nil, "a passive stays")
end)

test("talents: while the game allows no talents the key stays the game's, and becomes ours when it does", function()
	start()
	W.canUse = false
	HB.OwnWindows.BindKeys()
	eq(W.overrides.N, nil, "N is the game's")
	press("N")
	eq(shown(PlayerSpellsFrame), true, "the game's key runs")
	PlayerSpellsFrame:Hide()
	W.canUse = true
	fire("PLAYER_LEVEL_UP", 10)
	eq(W.overrides.N.button, "HaploBoxOwnTalentsKeytalents", "N is ours now")
	press("N")
	eq(shown(ours()), true, "ours")
end)

test("talents: beside our spellbook on the shared frame", function()
	start({ owSpellbook = true, owSpellbookPos = { 100, 700 } })
	press("N")
	eq(shown(ours()), true, "ours")
	-- the micro button: the game's talents page
	PlayerSpellsFrame.tab = 2
	PlayerSpellsFrame:Show()
	eq(shown(PlayerSpellsFrame), true, "the game's talents stay (the spellbook passes them)")
	eq(shown(ours()), false, "ours closes")
	eq(W.overrides.N, nil, "N is the game's while it shows")
	PlayerSpellsFrame:Hide()
	eq(W.overrides.N.button, "HaploBoxOwnTalentsKeytalents", "ours again once it hides")
	-- the game's spellbook page: our spellbook takes it
	PlayerSpellsUtil.OpenToSpellBookTab()
	eq(shown(PlayerSpellsFrame), false, "the game's spellbook closed")
	eq(shown(HB.Test.OwnWindow("spellbook")), true, "our spellbook")
	eq(W.overrides.N.button, "HaploBoxOwnTalentsKeytalents", "N still ours")
end)

test("talents: a partial node update or an entry update repaints", function()
	start()
	press("N")
	W.tree.nodes[3].isAvailable = true
	fire("TRAIT_NODE_CHANGED_PARTIAL", 3, { isAvailable = true })
	eq(rgb(nodeOf(3).edge.color), col(DISABLED_FONT_COLOR), "no longer gated: still out of reach (disabled)")
	eq(nodeOf(3).icon.desaturated, true, "dimmed")
	W.tree.nodes[3].canPurchaseRank = true
	fire("TRAIT_NODE_ENTRY_UPDATED", 30)
	eq(rgb(nodeOf(3).edge.color), col(GREEN_FONT_COLOR), "a rank to buy now")
	W.tree.entries[30].icon = 7777
	fire("TRAIT_NODE_ENTRY_UPDATED", 30)
	eq(nodeOf(3).icon.texture, 7777, "its new icon")
end)

test("talents: opens in combat too", function()
	start()
	W.combat = true
	press("N")
	eq(shown(ours()), true, "ours in combat")
	eq(shownCount(ui().nodes), 5, "the tree")
end)

-- the staging tests start from a build with nothing red (node 6's requirement met)
local function staging()
	start()
	W.tree.nodes[6].meetsEdgeRequirements = true
	press("N")
end
local function clickNode(id, button) local b = nodeOf(id) b.scripts.OnClick(b, button or "LeftButton") end
local function calls() return table.concat(W.calls, "|") end

test("talents: left-click learns a rank, right-click unlearns one (Shift clears the edges)", function()
	staging()
	clickNode(1)
	eq(calls(), "buy 1", "learned")
	eq(nodeOf(1).rank:GetText(), "3/3", "repainted")
	clickNode(3)
	eq(calls(), "buy 1", "a gated talent: nothing")
	W.shift = true
	clickNode(1, "RightButton")
	eq(calls(), "buy 1|refund 1 true", "unlearned, edges cleared")
	W.refuse = true
	W.shift = false
	clickNode(2, "RightButton")
	clickNode(1)
	eq(W.uiErrors[#W.uiErrors], "Internal error", "the client refused: the game's error")
end)

test("talents: an open choice's flyout picks, a right-click clears it", function()
	staging()
	local b = nodeOf(4)
	b.scripts.OnEnter(b)
	local f, c = ui().flyout, ui().choices
	eq(shown(f), true, "the flyout")
	eq(shown(c[1]) and shown(c[2]), true, "both entries")
	eq(rgb(c[1].edge.color), col(GREEN_FONT_COLOR), "open to pick")
	c[1].scripts.OnClick(c[1], "LeftButton")
	eq(calls(), "select 4 41 false", "picked")
	eq(rgb(c[1].edge.color), col(YELLOW_FONT_COLOR), "the chosen one: the node's colour (maxed)")
	c[1].scripts.OnClick(c[1], "LeftButton")
	eq(calls(), "select 4 41 false", "the chosen one, maxed: nothing")
	c[2].scripts.OnClick(c[2], "RightButton")
	eq(calls(), "select 4 41 false|select 4 nil", "cleared")
	eq(f.point[1] .. " " .. f.point[3] .. " " .. tostring(f.point[4] or 0) .. " " .. tostring(f.point[5] or 0), "BOTTOM TOP 0 0",
		"on the node's top edge: no gap to cross")
	b.mouseOver = true
	f.scripts.OnUpdate(f)
	eq(shown(f), true, "stays while on the node")
	b.mouseOver, f.mouseOver = false, true
	f.scripts.OnUpdate(f)
	eq(shown(f), true, "stays while on the flyout")
	f.mouseOver = false
	f.scripts.OnUpdate(f)
	eq(shown(f), false, "closes when the mouse leaves both")
end)

test("talents: Apply, Undo and Reset as the game shows them", function()
	staging()
	local a = ui().apply
	eq(a:IsEnabled(), false, "nothing staged: Apply off")
	eq(shown(ui().undo), false, "no Undo")
	eq(shown(ui().reset) and ui().reset:IsEnabled(), true, "Reset, with ranks bought")
	clickNode(1)
	eq(a:IsEnabled() and a.highlight, true, "staged: Apply on, glowing")
	eq(shown(ui().undo), true, "Undo")
	eq(shown(ui().reset), false, "no Reset")
	W.canChange, W.changeError = false, "You are in combat"
	fire("PLAYER_REGEN_DISABLED")
	eq(a:IsEnabled(), false, "in combat: Apply off")
	eq(a.why, "You are in combat", "and why")
	W.canChange, W.changeError = true, nil
	fire("PLAYER_REGEN_ENABLED")
	eq(a:IsEnabled(), true, "after combat: on again")
	W.tree.nodes[6].meetsEdgeRequirements = false
	fire("UNIT_AURA", "player")
	eq(a.why, "Fix the red talents", "a red talent blocks Apply")
	W.tree.nodes[6].meetsEdgeRequirements = true
	fire("UNIT_AURA", "player")
	ui().undo.scripts.OnClick(ui().undo)
	eq(calls(), "buy 1|rollback", "undone")
	eq(shown(ui().undo), false, "Undo gone")
	HB.UI.ShowMenu = function(_, items) W.menu = items end
	ui().reset.scripts.OnClick(ui().reset)
	eq(W.menu[1].title, "Reset", "the game's menu title")
	eq(W.menu[2].text .. "|" .. W.menu[3].text .. "|" .. W.menu[4].text, "Class|Spec|All", "the rows' labels")
	W.menu[2].pick()
	W.menu[3].pick()
	W.menu[4].pick()
	eq(calls(), "buy 1|rollback|reset 5 7|reset 5 8|reset 5 7|reset 5 8", "class, spec, then both")
end)

test("talents: Apply checks again when clicked", function()
	staging()
	clickNode(1)
	W.canChange = false
	ui().apply.scripts.OnClick(ui().apply)
	eq(calls(), "buy 1", "no commit")
	eq(ui().apply:IsEnabled(), false, "repainted off")
end)

test("talents: a commit runs until the game answers it", function()
	staging()
	clickNode(1)
	ui().apply.scripts.OnClick(ui().apply)
	eq(calls(), "buy 1|commit nil", "the game's commit")
	eq(ui().canvas.alpha, 0.5, "dimmed while it runs")
	clickNode(2, "RightButton")
	eq(W.uiErrors[#W.uiErrors], "Too fast", "no change while it runs")
	fire("TRAIT_CONFIG_UPDATED", 99)
	fire("CONFIG_COMMIT_FAILED", 99)
	fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 384255)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1)
	W.secrets = { [384255] = true }
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 384255)
	W.secrets = nil
	eq(ui().canvas.alpha, 0.5, "other configs, units, spells and a secret spell: still running")
	fire("TRAIT_CONFIG_UPDATED", 77)
	eq(ui().canvas.alpha, 1, "its config updated: done")
	for _, finish in ipairs({
		function() fire("CONFIG_COMMIT_FAILED", 77) end,
		function() fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast", 384255) end,
		function() advance(6) end,
	}) do
		W.staged = true
		ui().apply.scripts.OnClick(ui().apply)
		eq(ui().canvas.alpha, 0.5, "running")
		finish()
		eq(ui().canvas.alpha, 1, "ended")
	end
end)

test("talents: an older commit's timer never ends a later one; a refused commit ends at once", function()
	staging()
	clickNode(1)
	ui().apply.scripts.OnClick(ui().apply)
	fire("TRAIT_CONFIG_UPDATED", 77)
	advance(3)
	W.staged = true
	ui().apply.scripts.OnClick(ui().apply)
	advance(3.5)
	eq(ui().canvas.alpha, 0.5, "the later commit still runs")
	advance(3)
	eq(ui().canvas.alpha, 1, "its own time ran out")
	W.staged, W.commitOK = true, false
	ui().apply.scripts.OnClick(ui().apply)
	eq(ui().canvas.alpha, 1, "refused: ended at once")
	eq(W.uiErrors[#W.uiErrors], "Internal error", "the game's error")
end)

test("talents: the tooltip's instructions and errors", function()
	staging()
	local function tipOf(id) local b = nodeOf(id) b.scripts.OnEnter(b) return table.concat(W.tip, "|") end
	eq(tipOf(1), "Talent 10|Rank 2/3|GetTraitEntry 10 2| |Next rank:|GetTraitEntry 10 3| |Click to learn", "learn")
	eq(tipOf(2), "Talent 20|Rank 1/1|GetTraitEntry 20 1| |Right-click to unlearn", "unlearn")
	eq(tipOf(3), "Talent 30|Rank 0/1|GetTraitEntry 30 1| |Spend 8 in Arcane| |Requires the talents before", "the gate and the edge")
	W.tree.nodes[6].meetsEdgeRequirements = false
	fire("TRAIT_CONFIG_UPDATED", 77)
	eq(tipOf(6), "Talent 60|Rank 1/1|GetTraitEntry 60 1| |Right-click to unlearn| |Links broken", "a red talent")
end)

local function typeIn(text, user)
	local box = ui().search
	box:SetText(text)
	for _, fn in ipairs(box.hooks.OnTextChanged) do fn(box, user ~= false) end
end
local function capturedMenus()
	W.menu, W.closes = nil, 0
	HB.UI.ShowMenu = function(_, items) W.menu = items end
	HB.UI.CloseMenus = function() W.closes = W.closes + 1 end
end

test("talents: a tab per spec group; the other group's tree is read-only", function()
	staging()
	local t = ui().tabs
	eq(t[1].highlight and shown(ui().active), true, "the live group, marked active")
	eq(t[2]:IsEnabled(), false, "one group: the second tab is locked")
	W.groups = 2
	fire("PLAYER_TALENT_UPDATE")
	eq(t[2]:IsEnabled(), true, "two groups: open")
	t[2].scripts.OnClick(t[2])
	eq(t[2].highlight and not t[1].highlight, true, "the second group shown")
	eq(shown(ui().active), false, "not the active one")
	eq(shown(ui().apply) or shown(ui().undo) or shown(ui().reset), false, "no Apply, Undo or Reset")
	clickNode(1)
	clickNode(2, "RightButton")
	eq(calls(), "", "no change to the other group")
	local b = nodeOf(1)
	b.scripts.OnEnter(b)
	eq(table.concat(W.tip, "|"):find("Click to learn", 1, true), nil, "no instructions")
	W.noSecond = true
	t[1].scripts.OnClick(t[1])
	t[2].scripts.OnClick(t[2])
	eq(ui().canvas.alpha, 0.5, "a group with no build yet: dimmed")
	eq(shown(nodeOf(1)), false, "and empty")
	t[1].scripts.OnClick(t[1])
	clickNode(1)
	eq(calls(), "buy 1", "the live group changes again")
	press("N")
	W.specGroup = 2
	press("N")
	eq(t[2].highlight, true, "a new opening shows the live group")
end)

test("talents: a menu or flyout drawn for one build never changes another", function()
	staging()
	W.groups = 2
	capturedMenus()
	ui().reset.scripts.OnClick(ui().reset)
	local pick = W.menu[4].pick
	local t = ui().tabs
	t[2].scripts.OnClick(t[2])
	eq(W.closes > 0, true, "the tab change closes the menu")
	pick()
	eq(calls(), "", "its pick changes nothing")
	t[1].scripts.OnClick(t[1])
	local b = nodeOf(4)
	b.scripts.OnEnter(b)
	local c = ui().choices[1]
	W.specGroup = 2
	fire("ACTIVE_TALENT_GROUP_CHANGED")
	eq(shown(ui().flyout), false, "the group switch closes the flyout")
	c.scripts.OnClick(c, "LeftButton")
	eq(calls(), "", "its entry changes nothing")
end)

test("talents: the search marks talents by the game's text rules", function()
	staging()
	W.tree.entries[10].desc = "Empowers Talent 30."
	W.tree.entries[20].desc = "A fire burst."
	W.tree.entries[60].replaces = 5041
	typeIn("talent 10")
	eq(nodeOf(1).mark.atlas, "talents-search-exactmatch", "the exact name")
	eq(nodeOf(3).mark.atlas, "talents-search-relatedmatch", "named in the exact one's description")
	eq(shown(nodeOf(2).mark), false, "no match")
	eq(nodeOf(2).alpha, 0.4, "dimmed")
	eq(nodeOf(1).alpha, 1, "a match is not")
	local b = nodeOf(1)
	b.scripts.OnEnter(b)
	eq(table.concat(W.tip, "|"):find("Exact match", 1, true) ~= nil, true, "the mark's tooltip line")
	typeIn("FIRE")
	eq(nodeOf(2).mark.atlas, "talents-search-match", "in the description")
	typeIn("Talent 41")
	eq(nodeOf(4).mark.atlas, "talents-search-exactmatch", "a choice's entry")
	eq(nodeOf(6).mark.atlas, "talents-search-match", "the spell it replaces")
	typeIn("")
	eq(shown(nodeOf(1).mark) or nodeOf(2).alpha ~= 1, false, "an empty box: no search")
end)

test("talents: the search's list, with its options", function()
	staging()
	capturedMenus()
	ui().search.HasFocus = function() return true end
	typeIn("talent")
	local function texts()
		local out = {}
		for _, i in ipairs(W.menu) do out[#out + 1] = i.divider and "-" or i.text end
		return table.concat(out, "|")
	end
	eq(texts(), "Talent 10|Talent 20|Talent 30|+3 more|-|Not on Action Bar", "three by name, how many more, the suggestion")
	local opts = HB.Test.Talents().options
	opts.scripts.OnClick(opts)
	eq(W.menu[1].text .. "|" .. W.menu[2].text, "Hide passives|Show ranks", "the game's two options")
	W.menu[1].toggle()
	W.menu[2].toggle()
	typeIn("talent")
	eq(texts(), "Talent 10 (2/3)|Talent 30 (0/1)|Talent 41 (0/1)|+2 more|-|Not on Action Bar", "passives hidden, ranks shown")
	W.menu[1].pick()
	eq(ui().search:GetText(), "Talent 10", "a pick searches the plain name")
	typeIn("")
	eq(texts(), "Not on Action Bar", "an empty box: the suggestion alone")
end)

test("talents: the search for learned talents missing from the action bars", function()
	staging()
	capturedMenus()
	W.tree.nodes[1].entryIDsWithCommittedRanks = { 10 }
	W.tree.nodes[2].entryIDsWithCommittedRanks = { 20 }   -- a passive
	W.tree.nodes[6].entryIDsWithCommittedRanks = { 60 }
	W.slots = { [5060] = { 13 } }
	ui().search.HasFocus = function() return true end
	typeIn("")
	W.menu[#W.menu].pick()
	for _, fn in ipairs(ui().search.hooks.OnTextChanged) do fn(ui().search, false) end
	eq(nodeOf(1).mark.atlas, "talents-search-notonactionbar", "learned, in no slot")
	eq(shown(nodeOf(6).mark) or shown(nodeOf(2).mark) or shown(nodeOf(3).mark), false, "on a bar, passive, or not learned: no mark")
	W.slots[5010] = { 1 }
	fire("ACTIONBAR_SLOT_CHANGED")
	eq(shown(nodeOf(1).mark), false, "placed on a bar: the mark goes")
	typeIn("not on action bar")
	eq(nodeOf(2).alpha, 0.4, "typing the game's text works too")
	ui().search.scripts.OnEscapePressed(ui().search)
	for _, fn in ipairs(ui().search.hooks.OnTextChanged) do fn(ui().search, false) end
	eq(nodeOf(2).alpha, 1, "Escape clears it")
end)

test("talents: the choice flyout opens only on the live build and closes when its talent goes", function()
	staging()
	W.groups = 2
	local t = ui().tabs
	t[2].scripts.OnClick(t[2])
	local b = nodeOf(4)
	b.scripts.OnEnter(b)
	eq(shown(ui().flyout), false, "another group's choice: its tooltip only")
	t[1].scripts.OnClick(t[1])
	b = nodeOf(4)
	b.scripts.OnEnter(b)
	eq(shown(ui().flyout), true, "the live group's choice")
	W.tree.nodes[4].isVisible = false
	fire("TRAIT_NODE_CHANGED", 4)
	eq(shown(ui().flyout), false, "its talent hidden: the flyout closes, not moved to the next")
	eq(ui().flyout.data, nil, "and forgets it")
end)
