-- Own windows: the talents as HaploBox's window, in place of the game's talents page
-- (PlayerSpellsFrame.TalentsFrame). The active spec group's tree, laid out as the game lays it
-- out (Camelot's ClassTalentsFrame on Blizzard_SharedTalentUI): every node at the game's place,
-- its rank and state, the edges between nodes, the gates, each tree's name and points spent,
-- and the points left. Opens from the talents key only; the talents micro button and inspect
-- keep the game's window ("keys", plan D013/D016 alike).
local HB = HaploBox

local W, H = 900, 560
local SCALE = 0.72                    -- the game's canvas (1212 x 641) in our window
local CANVAS_W, CANVAS_H = 1212, 641
local BUTTON = 40                     -- the game's buttonSize
-- a node's centre from the canvas's top left: (posX / 10 - panX, -posY / 10 + panY), with
-- Camelot's pan (basePanOffset 49, 24 less every class's panOffset 60, 31)
local PAN_X, PAN_Y = -11, -7
local HEADER_X, HEADER_DX, HEADER_Y = 140, 400, -100

local win, canvas, unspent
local nodes, lines, gates, headers = {}, {}, {}, {}

-- the game's colours for a node's state (Camelot's TalentButtonUtil.GetColorForBaseVisualState)
-- blizzard: own-talents
local function colourOf(state)
	if state == "maxed" then return YELLOW_FONT_COLOR end
	if state == "refundInvalid" or state == "error" then return RED_FONT_COLOR end
	if state == "gated" or state == "locked" or state == "disabled" then return DISABLED_FONT_COLOR end
	return GREEN_FONT_COLOR
end
local DIM = { gated = true, locked = true, disabled = true }

-- the config the game's talents page shows for the active spec group (ClassTalentsFrame:
-- RefreshConfigID with Camelot's GetFallbackConfigID)
-- blizzard: own-talents
local function configID()
	return C_ClassTalents.GetActiveConfigID()
		or C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())
end

-- blizzard: own-talents
local function entryLook(config, entryID)
	local e = entryID and C_Traits.GetEntryInfo(config, entryID)
	local d = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
	if not d then return end
	local spell = d.spellID
	return {
		spell = spell,
		name = d.overrideName or (spell and C_Spell.GetSpellName(spell)) or "",
		icon = d.overrideIcon or (spell and C_Spell.GetSpellTexture(spell)),
	}
end

-- every cost of the node within the points left (TalentButtonBaseMixin:CanAfford)
-- blizzard: own-talents
local function affords(config, node, points)
	for _, c in ipairs(C_Traits.GetNodeCost(config, node.ID) or {}) do
		if (points[c.ID] or 0) < c.amount then return false end
	end
	return true
end

-- the game's state of a node (TalentButtonBaseMixin:CalculateVisualState, with the spend and
-- choice buttons' own tests)
-- blizzard: own-talents
local function stateOf(n, choice, afford, selected)
	local purchased = n.ranksPurchased > 0
	if purchased and (not n.meetsEdgeRequirements or (not n.canPurchaseRank and n.isCascadeRepurchasable)) then
		return "refundInvalid"
	end
	local progress = selected and n.activeRank > 0
	if progress and (n.isDisplayError or (choice and selected.isDisplayError)) then return "error" end
	if progress and n.activeRank >= n.maxRanks then return "maxed" end
	local buyable = n.canPurchaseRank and n.meetsEdgeRequirements and afford
	if choice then buyable = buyable and (selected ~= nil or n.isAvailable) end
	if buyable then return "selectable" end
	if progress then return "normal" end
	if (n.ranksIncreased or 0) > 0 then return "maxed" end
	if not n.isAvailable then return "gated" end
	if not n.meetsEdgeRequirements then return "locked" end
	return "disabled"
end

local function centre(n) return n.posX / 10 + PAN_X, -n.posY / 10 + PAN_Y end

-- blizzard: own-talents
local function tip(self)
	local d = self.data
	if not d then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local n = d.node
	if d.choices then
		for i, c in ipairs(d.choices) do
			if i > 1 then GameTooltip:AddLine(" ") end
			if i == 1 then GameTooltip:SetText(c.look.name, 1, 1, 1) else GameTooltip:AddLine(c.look.name, 1, 1, 1) end
			GameTooltip:AppendInfo("GetTraitEntry", c.entryID, 1)
		end
	else
		GameTooltip:SetText(d.look.name, 1, 1, 1)
		GameTooltip:AddLine(TALENT_BUTTON_TOOLTIP_RANK_FORMAT:format(n.currentRank, n.maxRanks), 1, 1, 1)
		GameTooltip:AppendInfo("GetTraitEntry", d.entryID, math.max(d.rank, 1))
		if n.nextEntry and n.ranksPurchased > 0 then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(TALENT_BUTTON_TOOLTIP_NEXT_RANK, 1, 1, 1)
			GameTooltip:AppendInfo("GetTraitEntry", n.nextEntry.entryID, n.nextEntry.rank)
		end
	end
	GameTooltip:Show()
end

-- Shift-click links the talent's spell; a drag picks it up for the action bars (not a
-- passive), as the game's talent buttons
-- blizzard: own-talents
local function click(self)
	local d = self.data
	local spell = d and d.look and d.look.spell
	if spell and IsModifiedClick("CHATLINK") then
		local link = C_Spell.GetSpellLink(spell)
		if link then ChatFrameUtil.InsertLink(link) end
	end
end

-- blizzard: own-talents
local function drag(self)
	local d = self.data
	local spell = d and d.look and d.look.spell
	if spell and not C_Spell.IsSpellPassive(spell) then C_Spell.PickupSpell(spell) end
end

local function newNode(k)
	local b = CreateFrame("Button", nil, canvas)
	b:SetSize(BUTTON, BUTTON)
	b.edge = b:CreateTexture(nil, "BACKGROUND")
	b.edge:SetAllPoints()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 3, -3)
	b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	-- an open choice shows its two entries' icons, half each
	b.right = b:CreateTexture(nil, "ARTWORK")
	b.right:SetPoint("TOPRIGHT", -3, -3)
	b.right:SetPoint("BOTTOMRIGHT", -3, 3)
	b.right:SetWidth((BUTTON - 6) / 2)
	b.right:SetTexCoord(0.5, 1, 0, 1)
	b.rank = HB.Style.Text(b, 12)
	b.rank:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 6, -6)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", click)
	b:SetScript("OnDragStart", drag)
	b:SetScript("OnEnter", tip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	nodes[k] = b
	return b
end

local function paintNode(b, d)
	local n, colour = d.node, colourOf(d.state)
	b.data = d
	b:ClearAllPoints()
	b:SetPoint("CENTER", canvas, "TOPLEFT", d.x, d.y)
	b.edge:SetColorTexture(colour:GetRGB())
	local left = d.choices and d.choices[1].look or d.look
	b.icon:SetTexture(left.icon)
	b.icon:ClearAllPoints()
	b.icon:SetPoint("TOPLEFT", 3, -3)
	b.icon:SetPoint("BOTTOMLEFT", 3, 3)
	b.icon:SetWidth(d.choices and (BUTTON - 6) / 2 or BUTTON - 6)
	b.icon:SetTexCoord(0, d.choices and 0.5 or 1, 0, 1)
	b.right:SetShown(d.choices ~= nil)
	if d.choices then b.right:SetTexture((d.choices[2] or d.choices[1]).look.icon) end
	for _, t in ipairs({ b.icon, b.right }) do t:SetDesaturated(DIM[d.state] == true) end
	b.rank:SetText(d.choices and "" or (n.currentRank .. "/" .. n.maxRanks))
	b.rank:SetTextColor(colour:GetRGB())
	b:Show()
end

-- the edge's look as the game's arrow (TalentEdgeArrowMixin:UpdateState)
-- blizzard: own-talents
local function edgeColour(from, to, edge)
	if from.state == "refundInvalid" or (to.state == "refundInvalid" and from.state == "maxed") then return RED_FONT_COLOR end
	if to.state == "gated" then return DISABLED_FONT_COLOR end
	if edge.isActive then return YELLOW_FONT_COLOR end
	return GRAY_FONT_COLOR
end

local function line(k)
	local l = lines[k]
	if not l then
		l = canvas:CreateLine(nil, "BORDER")
		l:SetThickness(3)
		lines[k] = l
	end
	return l
end

local function gate(k)
	local g = gates[k]
	if g then return g end
	g = CreateFrame("Frame", nil, canvas)
	g:SetSize(28, 20)
	HB.Style.Border(g)
	g.text = HB.Style.Text(g, 12)
	g.text:SetPoint("CENTER")
	g:EnableMouse(true)
	g:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(TALENT_FRAME_GATE_TOOLTIP_FORMAT:format(self.required))   -- blizzard: own-talents
		GameTooltip:Show()
	end)
	g:SetScript("OnLeave", function() GameTooltip:Hide() end)
	gates[k] = g
	return g
end

local function header(k)
	local h = headers[k]
	if h then return h end
	h = CreateFrame("Frame", nil, canvas)
	h:SetSize(260, 40)
	h.icon = h:CreateTexture(nil, "ARTWORK")
	h.icon:SetSize(32, 32)
	h.icon:SetPoint("LEFT")
	h.name = HB.Style.Text(h, 18)
	h.name:SetPoint("LEFT", h.icon, "RIGHT", 8, 6)
	h.spent = HB.Style.Text(h, 14, "textDim")
	h.spent:SetPoint("TOPLEFT", h.name, "BOTTOMLEFT", 0, -2)
	headers[k] = h
	return h
end

local function hideFrom(list, k) for i = k, #list do list[i]:Hide() end end

-- each tree's name, icon and points spent (Camelot's ClassTalentsFrame:RefreshTreeHeaders)
-- blizzard: own-talents
local function paintHeaders(config, tree)
	local displays = C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}
	local ids = {}
	for _, d in ipairs(displays) do ids[#ids + 1] = d.groupID end
	local spent = {}
	for _, g in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do
		local c = g.currencyInfos and g.currencyInfos[1]
		spent[g.traitNodeGroupID] = c and c.spent or 0
	end
	for i, d in ipairs(displays) do
		local h = header(i)
		h:ClearAllPoints()
		h:SetPoint("LEFT", canvas, "TOPLEFT", HEADER_X - 100 + (i - 1) * HEADER_DX, HEADER_Y)
		h.icon:SetTexture(d.icon)
		h.name:SetText(d.displayName)
		h.spent:SetText(spent[d.groupID] or 0)
		h:Show()
	end
	hideFrom(headers, #displays + 1)
end

-- one gate per currency, left of its first node, while its condition is unmet
-- (SharedTalentFrame:UpdateGates with ClassTalentsFrame's one-per-currency rule)
-- blizzard: own-talents
local function paintGates(config, tree, shown)
	local info = C_Traits.GetTreeInfo(config, tree)
	local k, seen = 0, {}
	for _, g in ipairs(info and info.gates or {}) do
		local cond = C_Traits.GetConditionInfo(config, g.conditionID)
		local at = shown[g.topLeftNodeID]
		if cond and not cond.isMet and at and not seen[cond.traitCurrencyID or 0] then
			seen[cond.traitCurrencyID or 0] = true
			k = k + 1
			local f = gate(k)
			f.required = cond.spentAmountRequired
			f.text:SetText(cond.spentAmountRequired or "")
			f:ClearAllPoints()
			f:SetPoint("RIGHT", canvas, "TOPLEFT", at.x - BUTTON / 2 - 6, at.y)
			f:Show()
		end
	end
	hideFrom(gates, k + 1)
end

-- blizzard: own-talents
local function paint()
	if not win then return end
	local config = configID()
	local info = config and C_Traits.GetConfigInfo(config)
	local tree = info and info.treeIDs and info.treeIDs[1]
	if not tree then
		hideFrom(nodes, 1) hideFrom(lines, 1) hideFrom(gates, 1) hideFrom(headers, 1)
		unspent:SetText("")
		return
	end
	local points, left = {}, 0
	for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(config, tree, false) or {}) do
		points[c.traitCurrencyID] = c.quantity
		left = left + c.quantity
	end
	unspent:SetText(UNSPENT_POINTS .. " " .. left)
	local list, shown = {}, {}
	for _, id in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
		local n = C_Traits.GetNodeInfo(config, id)
		if n and n.isVisible and n.type ~= Enum.TraitNodeType.SubTreeSelection and not (n.subTreeID and not n.subTreeActive) then
			local choice = n.type == Enum.TraitNodeType.Selection
			local selected = n.activeEntry and C_Traits.GetEntryInfo(config, n.activeEntry.entryID)
			local d = { node = n, rank = n.activeEntry and n.activeEntry.rank or 0 }
			d.entryID = n.activeEntry and n.activeEntry.entryID or (n.nextEntry and n.nextEntry.entryID) or n.entryIDs[1]
			if choice and not n.activeEntry then
				d.choices = {}
				for _, e in ipairs(n.entryIDs) do
					local look = entryLook(config, e)
					if look then d.choices[#d.choices + 1] = { entryID = e, look = look } end
				end
				if #d.choices == 0 then d.choices = nil end
			end
			d.look = entryLook(config, d.entryID)
			if d.look or d.choices then
				d.state = stateOf(n, choice, affords(config, n, points), (not choice or n.activeEntry) and (selected or {}) or nil)
				d.x, d.y = centre(n)
				list[#list + 1] = d
				shown[id] = d
			end
		end
	end
	local k = 0
	for _, d in ipairs(list) do
		for _, e in ipairs(d.node.visibleEdges or {}) do
			local to = shown[e.targetNode]
			if to and e.visualStyle == Enum.TraitEdgeVisualStyle.Straight then
				k = k + 1
				local l = line(k)
				l:SetStartPoint("TOPLEFT", canvas, d.x, d.y)
				l:SetEndPoint("TOPLEFT", canvas, to.x, to.y)
				l:SetColorTexture(edgeColour(d, to, e):GetRGB())
				l:Show()
			end
		end
	end
	hideFrom(lines, k + 1)
	for i, d in ipairs(list) do paintNode(nodes[i] or newNode(i), d) end
	hideFrom(nodes, #list + 1)
	paintHeaders(config, tree)
	paintGates(config, tree, shown)
end

local function build(w)
	win = w
	canvas = CreateFrame("Frame", nil, w)
	canvas:SetScale(SCALE)
	canvas:SetSize(CANVAS_W, CANVAS_H)
	canvas:SetPoint("TOPLEFT", w, "TOPLEFT", 14 / SCALE, -40 / SCALE)
	unspent = HB.Style.Text(w, 13, "gold")
	unspent:SetPoint("TOPRIGHT", w, "TOPRIGHT", -14, -34)
end

function HB.Test.Talents()
	return { nodes = nodes, lines = lines, gates = gates, headers = headers, unspent = unspent, canvas = canvas }
end

local function start(part)
	for _, e in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_NODE_CHANGED_PARTIAL", "TRAIT_NODE_ENTRY_UPDATED",
		"TRAIT_TREE_CURRENCY_INFO_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE" }) do
		part:RegisterEvent(e, function() if win and win:IsShown() then paint() end end)
	end
	-- the talents page opens once the game allows it (PlayerUtil.CanUseClassTalents): the key
	-- is ours only then
	for _, e in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }) do
		part:RegisterEvent(e, HB.OwnWindows.BindKeys)
	end
end

-- blizzard: own-talents
HB.OwnWindows.Register({
	id = "talents", kind = "keys", settings = { "owTalents" }, frame = "PlayerSpellsFrame", addon = "Blizzard_PlayerSpells",
	title = TALENTS, name = "Talents", posKey = "owTalentsPos", size = { W, H },
	loaded = function() return C_AddOns.IsAddOnLoaded("Blizzard_PlayerSpells") end,
	load = function() return PlayerSpellsFrame ~= nil end,
	bindings = { TOGGLETALENTS = "talents" },
	tabOn = function() return PlayerUtil.CanUseClassTalents() end,
	tabOf = function() return "talents" end,
	select = function() end,
	start = start, build = build, refresh = paint,
})
