-- Own windows: the talents as HaploBox's window, drawn from the game's talent tree.

-- The tree: W.tree.nodes[id] = node info as C_Traits.GetNodeInfo returns it; W.tree.entries[entryID]
-- = { definitionID, spell, name, icon, passive }.
local function node(id, x, y, o)
	local n = { ID = id, posX = x, posY = y, flags = 0, entryIDs = o.entries or { id * 10 }, entryIDsWithCommittedRanks = {},
		canPurchaseRank = o.buy or false, canRefundRank = false, isAvailable = o.available ~= false, isVisible = o.visible ~= false,
		isDisplayError = false, ranksPurchased = o.ranks or 0, ranksIncreased = 0, entryIDToRanksIncreased = {},
		activeRank = o.ranks or 0, currentRank = o.ranks or 0, maxRanks = o.max or 1, totalMaxRanks = o.max or 1,
		type = o.type or 0, visibleEdges = o.edges or {}, meetsEdgeRequirements = o.edgesMet ~= false, groupIDs = {},
		conditionIDs = {}, isCascadeRepurchasable = false }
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
			[3] = node(3, 1000, 2700, { available = false }),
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
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function(g) return 100 + g end
	PlayerUtil = { CanUseClassTalents = function() return W.canUse end }
	C_Traits = {
		GetConfigInfo = function(id) if id == W.config then return { ID = id, treeIDs = { 5 } } end end,
		GetTreeNodes = function() return W.tree.order end,
		GetNodeInfo = function(_, id) return W.tree.nodes[id] end,
		GetEntryInfo = function(_, e) local x = entry(e) return x and { definitionID = x.definitionID, isAvailable = true } end,
		GetDefinitionInfo = function(d) local x = def(d) return x and { spellID = x.spell } end,
		GetNodeCost = function() return { { ID = 7, amount = 1 } } end,
		GetTreeCurrencyInfo = function() return { { traitCurrencyID = 7, quantity = W.points or 3, spent = 20 } } end,
		GetGroupDisplayInfoByTreeID = function() return { { groupID = 1, displayName = "Arcane", icon = 11 }, { groupID = 2, displayName = "Fire", icon = 12 } } end,
		GetGroupCurrencyInfo = function() return { { traitNodeGroupID = 1, currencyInfos = { { spent = 5 } } } } end,
		GetTreeInfo = function() return { gates = { { topLeftNodeID = 3, conditionID = 900 }, { topLeftNodeID = 2, conditionID = 901 } } } end,
		GetConditionInfo = function(_, c)
			if c == 900 then return { isMet = W.gateMet == true, traitCurrencyID = 7, spentAmountRequired = 8 } end
			return { isMet = false, traitCurrencyID = 7, spentAmountRequired = 4 }   -- the same currency: one gate only
		end,
	}
	C_Spell.GetSpellName = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.name end end end
	C_Spell.GetSpellTexture = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.icon end end end
	C_Spell.GetSpellLink = function(id) return "[spell " .. id .. "]" end
	C_Spell.IsSpellPassive = function(id) for _, e in pairs(W.tree.entries) do if e.spell == id then return e.passive end end end
	C_Spell.PickupSpell = function(id) W.picked = id end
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
	eq(table.concat(W.tip, "|"), "Talent 41|GetTraitEntry 41 1| |Talent 42|GetTraitEntry 42 1", "both entries")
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
	eq(table.concat(W.tip, "|"), "Talent 10|Rank 2/3|GetTraitEntry 10 2| |Next rank:|GetTraitEntry 10 3", "the game's lines")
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
