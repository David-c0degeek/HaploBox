-- Own windows: the talents as HaploBox's window, in place of the game's talents page
-- (PlayerSpellsFrame.TalentsFrame). The active spec group's tree, laid out as the game lays it
-- out (Camelot's ClassTalentsFrame on Blizzard_SharedTalentUI): every node at the game's place,
-- its rank and state, the edges between nodes, the gates, each tree's name and points spent,
-- and the points left. Clicks stage ranks as the game's buttons do; Apply learns them, Undo
-- drops them, the reset menu refunds a tree. A tab per spec group shows the other group's
-- tree read-only; the search marks matching talents, or those missing from the action bars. Opens from the talents key only; the talents
-- micro button and inspect keep the game's window ("keys", as the character window's).
local HB = HaploBox

local W, H = 900, 590
local SCALE = 0.72                    -- the game's canvas (1212 x 641) in our window
local CANVAS_W, CANVAS_H = 1212, 641
local BUTTON = 40                     -- the game's buttonSize
-- a node's centre from the canvas's top left: (posX / 10 - panX, -posY / 10 + panY), with
-- Camelot's pan (basePanOffset 49, 24 less every class's panOffset 60, 31)
local PAN_X, PAN_Y = -11, -7
local HEADER_X, HEADER_DX, HEADER_Y = 140, 400, -100
local COMMIT_TIME = 6                 -- Camelot's maximumCommitTime: a commit with no answer ends

local PREVIEW_MAX = 3                  -- the game's search preview's maximumEntries
local MATCH = { description = 1, name = 2, related = 3, exact = 4 }   -- SpellSearchUtil.MatchType's order

local win, canvas, unspent, flyout, applyButton, undoButton, resetButton, searchBox, optionsButton, activeLabel
local nodes, lines, gates, headers, choices, tabs = {}, {}, {}, {}, {}, {}
local view         -- the tree as last painted (collect)
local tab          -- the spec group shown
local search = { text = "", bars = false, hidePassives = false, showRanks = false }
local committing   -- { config, timer }: a commit of ours runs
local paint

-- the game's colours for a node's state (Camelot's TalentButtonUtil.GetColorForBaseVisualState)
-- blizzard: own-talents
local function colourOf(state)
	if state == "maxed" then return YELLOW_FONT_COLOR end
	if state == "refundInvalid" or state == "error" then return RED_FONT_COLOR end
	if state == "gated" or state == "locked" or state == "disabled" then return DISABLED_FONT_COLOR end
	return GREEN_FONT_COLOR
end
local DIM = { gated = true, locked = true, disabled = true }

-- blizzard: own-talents
local function liveGroup() return C_SpecializationInfo.GetActiveSpecGroup() end

-- the config the game's talents page shows for a spec group (ClassTalentsFrame:RefreshConfigID
-- with Camelot's GetFallbackConfigID; another tab's is that group's combat config)
-- blizzard: own-talents
local function configID(group)
	group = group or liveGroup()
	local config = group == liveGroup() and C_ClassTalents.GetActiveConfigID() or nil
	return config or C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
end

-- a change may go to this config: the tab shown is the live group, and the change was drawn
-- for the config the live group edits now (an older menu or flyout never changes another)
local function editable(config)
	return config ~= nil and tab == liveGroup() and config == configID()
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
		def = d,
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

-- a condition's line, as the game's C_Traits.GetConditionInfo wrapper words it
-- (Blizzard_SharedTalentUtil.lua)
-- blizzard: own-talents
local function condText(c, treeName)
	local f = c.tooltipFormat
	if not f then return end
	if c.isAlwaysMet then return f end
	if c.questID then return f:format(C_QuestLog.GetTitleForQuestID(c.questID) or "") end
	if c.achievementID then return f:format((select(2, GetAchievementInfo(c.achievementID)))) end
	if c.specSetID then return f:format(PlayerUtil.GetSpecName() or "", PlayerUtil.GetClassName() or "") end
	if c.playerLevel then return f:format(c.playerLevel) end
	if c.spentAmountRequired then return f:format(c.spentAmountRequired, treeName or "") end
end

-- the node's condition lines the game's tooltip shows (TalentFrameBaseMixin:
-- AddConditionsToTooltip): only the gate needing the most points and the lowest unmet level,
-- none of a type that one sufficient met condition covers; red while unmet
-- blizzard: own-talents
local function conditionLines(n)
	local conds, metTypes, bestGate, bestLevel = {}, {}, nil, nil
	local treeName
	for _, g in ipairs(n.groupIDs or {}) do treeName = treeName or view.groupNames[g] end
	for _, id in ipairs(n.conditionIDs or {}) do
		local c = C_Traits.GetConditionInfo(view.config, id)
		if c then
			conds[#conds + 1] = c
			if c.isSufficient and c.isMet then metTypes[c.type] = true end
			if c.isGate and (not bestGate or c.spentAmountRequired > bestGate.spentAmountRequired) then bestGate = c end
			if c.type == Enum.TraitConditionType.RanksAllowed and c.playerLevel and not c.isMet
				and (not bestLevel or c.playerLevel < bestLevel.playerLevel) then bestLevel = c end
		end
	end
	local out = {}
	for _, c in ipairs(conds) do
		local text = condText(c, treeName)
		local shows = text and not (not c.isMet and metTypes[c.type]) and not (c.isGate and c ~= bestGate)
			and not (c.type == Enum.TraitConditionType.RanksAllowed and c.playerLevel and c ~= bestLevel)
		if shows then
			out[#out + 1] = { text = text, red = not c.isMet or c.type == Enum.TraitConditionType.DisplayError }
		end
	end
	return out
end

-- the game's instructions and errors under a node's tooltip (AddTooltipInstructions,
-- AddTooltipErrors; Camelot's edge rule: incoming edges, not all active)
-- blizzard: own-talents
local function tipFooter(d)
	local n = d.node
	local buy, refund = d.canBuy and not committing, d.canRefund and not committing
	if buy or refund then
		GameTooltip:AddLine(" ")
		if buy then GameTooltip:AddLine(TALENT_BUTTON_TOOLTIP_PURCHASE_INSTRUCTIONS, GREEN_FONT_COLOR:GetRGB())
		else GameTooltip:AddLine(TALENT_BUTTON_TOOLTIP_REFUND_INSTRUCTIONS, DISABLED_FONT_COLOR:GetRGB()) end
	end
	if d.state == "refundInvalid" then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(n.meetsEdgeRequirements and TALENT_BUTTON_TOOLTIP_REFUND_INVALID_CONDITIONS_ERROR
			or TALENT_BUTTON_TOOLTIP_REFUND_INVALID_LINKS_ERROR, RED_FONT_COLOR:GetRGB())
		return
	end
	if d.markTip then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(d.markTip)
	end
	local conds = conditionLines(n)
	if #conds > 0 then GameTooltip:AddLine(" ") end
	for _, c in ipairs(conds) do
		if c.red then GameTooltip:AddLine(c.text, RED_FONT_COLOR:GetRGB()) else GameTooltip:AddLine(c.text, 1, 1, 1) end
	end
	local incoming, allActive = view.incoming[n.ID] or {}, true
	for _, e in ipairs(incoming) do if not e.isActive then allActive = false end end
	if #incoming > 0 and not allActive then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(GENERIC_TRAIT_FRAME_EDGE_REQUIREMENTS_BUTTON_TOOLTIP, RED_FONT_COLOR:GetRGB())
	end
end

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
	tipFooter(d)
	GameTooltip:Show()
end

-- blizzard: own-talents
local function link(look)
	local l = look and look.spell and C_Spell.GetSpellLink(look.spell)
	if l then ChatFrameUtil.InsertLink(l) end
end

-- one change to the staged build, as TalentFrameBaseMixin:AttemptConfigOperation: refused
-- while a commit runs, the game's error when the client refuses it
-- blizzard: own-talents
-- config: the one the click's button, flyout or menu was drawn for; a stale one changes nothing
-- blizzard: own-talents
local function operate(op, config, ...)
	if committing then UIErrorsFrame:AddExternalErrorMessage(TALENT_FRAME_CONFIG_OPERATION_TOO_FAST) return end
	if editable(config) and not op(config, ...) then UIErrorsFrame:AddExternalErrorMessage(GENERIC_TRAIT_FRAME_INTERNAL_ERROR) end
	paint()
end

-- the game's talent button clicks (TalentButtonSpendMixin and TalentButtonSelectMixin:OnClick):
-- Shift-click links, left buys a rank, right refunds one (Shift also clears the edges past
-- it); a choice is picked in its flyout and cleared with a right-click
-- blizzard: own-talents
local function click(self, button)
	local d = self.data
	if not d then return end
	local n = d.node
	if button == "LeftButton" then
		if IsModifiedClick("CHATLINK") then link(d.look) return end
		if not d.choice and d.canBuy then operate(C_Traits.PurchaseRank, d.config, n.ID) end
	elseif button == "RightButton" then
		if d.choice then
			if n.canRefundRank and not d.locked then operate(C_Traits.SetSelection, d.config, n.ID, nil) end
		elseif d.canRefund then
			operate(C_Traits.RefundRank, d.config, n.ID, IsShiftKeyDown())
		end
	end
end

-- blizzard: own-talents
local function drag(self)
	local d = self.data
	local spell = d and d.look and d.look.spell
	if spell and not C_Spell.IsSpellPassive(spell) then C_Spell.PickupSpell(spell) end
end

-- the choice's entries above its node, as the game's selection flyout
-- blizzard: own-talents
local function choiceClick(self, button)
	local c, d = self.entry, flyout.data
	if not (c and d) then return end
	if button == "LeftButton" then
		if IsModifiedClick("CHATLINK") then link(c.look) return end
		if c.selected then
			if d.canBuy then operate(C_Traits.PurchaseRank, d.config, d.node.ID) end
		elseif c.available then
			operate(C_Traits.SetSelection, d.config, d.node.ID, c.entryID, IsShiftKeyDown())
		end
	elseif button == "RightButton" and d.node.canRefundRank and not view.locked then
		operate(C_Traits.SetSelection, d.config, d.node.ID, nil)
	end
end

-- blizzard: own-talents
local function choiceTip(self)
	local c = self.entry
	if not c then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(c.look.name, 1, 1, 1)
	GameTooltip:AppendInfo("GetTraitEntry", c.entryID, math.max(c.rank, 1))
	GameTooltip:Show()
end

local function newChoice(k)
	local c = CreateFrame("Button", nil, flyout)
	c:SetSize(BUTTON, BUTTON)
	c.edge = c:CreateTexture(nil, "BACKGROUND")
	c.edge:SetAllPoints()
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetPoint("TOPLEFT", 3, -3)
	c.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	c:SetPoint("LEFT", flyout, "LEFT", 4 + (k - 1) * (BUTTON + 4), 0)
	c:RegisterForClicks("LeftButtonDown", "RightButtonDown")
	c:SetScript("OnClick", choiceClick)
	c:SetScript("OnEnter", choiceTip)
	c:SetScript("OnLeave", function() GameTooltip:Hide() end)
	choices[k] = c
	return c
end

-- an entry is open to pick when its node can take a choice and the entry itself is available
-- (SelectionChoiceFrame's rule)
-- blizzard: own-talents
local function showFlyout(b)
	local d = b.data
	if not (d and d.choice) or d.locked or committing then flyout:Hide() return end
	local n = d.node
	flyout.node, flyout.data = b, d
	for i, e in ipairs(n.entryIDs) do
		local c = choices[i] or newChoice(i)
		local info = C_Traits.GetEntryInfo(d.config, e)
		local selected = n.activeEntry ~= nil and n.activeEntry.entryID == e
		c.entry = { entryID = e, look = entryLook(d.config, e) or { name = "" }, selected = selected,
			available = d.canSelect and info ~= nil and info.isAvailable, rank = selected and n.activeEntry.rank or 0 }
		local colour = selected and colourOf(d.state) or (c.entry.available and GREEN_FONT_COLOR or DISABLED_FONT_COLOR)
		c.edge:SetColorTexture(colour:GetRGB())
		c.icon:SetTexture(c.entry.look.icon)
		c.icon:SetDesaturated(not (selected or c.entry.available))
		c:Show()
	end
	for i = #n.entryIDs + 1, #choices do choices[i]:Hide() end
	flyout:SetSize(4 + #n.entryIDs * (BUTTON + 4), BUTTON + 8)
	flyout:ClearAllPoints()
	flyout:SetPoint("BOTTOM", b, "TOP")   -- touching the node, so the mouse never crosses a gap to reach it
	flyout:Show()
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
	b:RegisterForClicks("LeftButtonDown", "RightButtonDown")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", click)
	b:SetScript("OnDragStart", drag)
	b:SetScript("OnEnter", function(self)
		tip(self)
		if self.data and self.data.choice then showFlyout(self) end
	end)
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
	if not b.mark then
		b.mark = b:CreateTexture(nil, "OVERLAY")
		b.mark:SetSize(18, 18)
		b.mark:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
	end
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

-- the tree as the game sees it now: each shown node with its state, the edges into each, the
-- tree's currencies and the points left
-- blizzard: own-talents
local function collect()
	local config = configID(tab)
	local info = config and C_Traits.GetConfigInfo(config)
	local tree = info and info.treeIDs and info.treeIDs[1]
	if not tree then return nil end
	-- another group's tree is shown read-only (ClassTalentsFrameMixin:IsLocked)
	local v = { config = config, tree = tree, list = {}, shown = {}, incoming = {}, points = {}, currencies = {}, left = 0,
		groupNames = {}, locked = tab ~= liveGroup() }
	for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(config, tree, false) or {}) do
		v.points[c.traitCurrencyID] = c.quantity
		v.currencies[#v.currencies + 1] = c.traitCurrencyID
		v.left = v.left + c.quantity
	end
	for _, g in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}) do v.groupNames[g.groupID] = g.displayName end
	for _, id in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
		local n = C_Traits.GetNodeInfo(config, id)
		if n and n.isVisible and n.type ~= Enum.TraitNodeType.SubTreeSelection and not (n.subTreeID and not n.subTreeActive) then
			local choice = n.type == Enum.TraitNodeType.Selection
			local selected = n.activeEntry and C_Traits.GetEntryInfo(config, n.activeEntry.entryID)
			local d = { node = n, choice = choice, rank = n.activeEntry and n.activeEntry.rank or 0, config = config,
				locked = v.locked }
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
				local afford = affords(config, n, v.points)
				d.state = stateOf(n, choice, afford, (not choice or n.activeEntry) and (selected or {}) or nil)
				d.canBuy = not v.locked and n.canPurchaseRank and n.meetsEdgeRequirements and afford
				d.canRefund = not v.locked and n.canRefundRank and n.ranksPurchased > 0
				if choice then
					d.canSelect = not v.locked and d.state ~= "refundInvalid"
						and (n.activeEntry ~= nil or (n.meetsEdgeRequirements and afford and n.isAvailable))
				end
				if d.state == "refundInvalid" then v.refundInvalid = true end
				if n.ranksPurchased > 0 then v.bought = true end
				d.x, d.y = centre(n)
				v.list[#v.list + 1] = d
				v.shown[id] = d
			end
		end
	end
	for _, d in ipairs(v.list) do
		for _, e in ipairs(d.node.visibleEdges or {}) do
			if v.shown[e.targetNode] then
				v.incoming[e.targetNode] = v.incoming[e.targetNode] or {}
				table.insert(v.incoming[e.targetNode], e)
			end
		end
	end
	return v
end

-- the search's text rules (SpellSearchTextFilterMixin:GetMatchTypeForText): the exact name, a
-- name or the replaced spell's name holding the text, the description holding it, or the name
-- inside the exactly named talent's description
-- blizzard: own-talents
local function same(a, b) return a ~= nil and b ~= nil and strcmputf8i(a, b) == 0 end
local function holds(s, part) return s ~= nil and s:lower():find(part:lower(), 1, true) ~= nil end

-- blizzard: own-talents
local function description(look)
	local d = look.def
	return d.overrideDescription or (look.spell and C_Spell.GetSpellDescription(look.spell))
end

-- blizzard: own-talents
local function textMatch(look, text, exactDescription)
	local replaces = look.def.overriddenSpellID and C_Spell.GetSpellName(look.def.overriddenSpellID)
	if same(look.name, text) then return MATCH.exact end
	if holds(look.name, text) or holds(replaces, text) then return MATCH.name end
	if holds(description(look), text) then return MATCH.description end
	if holds(exactDescription, look.name) then return MATCH.related end
end

-- each shown entry of the tree, with its node
local function eachEntry(v, fn)
	for _, d in ipairs(v.list) do
		for _, e in ipairs(d.node.entryIDs) do
			local look = entryLook(v.config, e)
			if look then fn(d, e, look) end
		end
	end
end

-- an entry the player has learned whose spell is in no action slot
-- (SpellSearchUtil.GetActionBarStatusForTraitNodeEntry; only "on no bar", see the README)
-- blizzard: own-talents
local function missingFromBars(n, entryID, look)
	local learned = false
	for _, e in ipairs(n.entryIDsWithCommittedRanks or {}) do learned = learned or e == entryID end
	if not (look.spell and learned) then return false end
	if C_Spell.IsSpellPassive(look.spell) then return false end
	local slots = C_ActionBar.FindSpellActionButtons(look.spell)
	return not slots or #slots == 0
end

-- every node's mark for the search: its best entry for text, its active entry for the bars
local function searchMarks(v)
	local marks = {}
	if search.bars then
		for _, d in ipairs(v.list) do
			local a = d.node.activeEntry
			local look = a and entryLook(v.config, a.entryID)
			if look and missingFromBars(d.node, a.entryID, look) then marks[d] = "bars" end
		end
	elseif search.text ~= "" then
		local exactDescription
		eachEntry(v, function(_, _, look)
			if not exactDescription and same(look.name, search.text) then exactDescription = description(look) or "" end
		end)
		eachEntry(v, function(d, _, look)
			local m = textMatch(look, search.text, exactDescription)
			if m and (not marks[d] or m > marks[d]) then marks[d] = m end
		end)
	end
	return marks
end

-- the game's search icons and their tooltips (TalentButtonUtil's SearchMatchStyles)
-- blizzard: own-talents
local MARK_LOOK = {
	[MATCH.related] = { "talents-search-relatedmatch", "TALENT_FRAME_SEARCH_TOOLTIP_RELATED_MATCH" },
	[MATCH.name] = { "talents-search-match", "TALENT_FRAME_SEARCH_TOOLTIP_MATCH" },
	[MATCH.description] = { "talents-search-match", "TALENT_FRAME_SEARCH_TOOLTIP_MATCH" },
	[MATCH.exact] = { "talents-search-exactmatch", "TALENT_FRAME_SEARCH_TOOLTIP_EXACT_MATCH" },
	bars = { "talents-search-notonactionbar", "TALENT_FRAME_SEARCH_TOOLTIP_NOT_ON_ACTIONBAR" },
}

-- Apply's state (ClassTalentsFrameMixin:GetConfigApplicationState and CanChangeTalents): it
-- applies staged changes while no node is refund-invalid and the game lets talents change
-- blizzard: own-talents
local function applyState(v)
	local staged = v ~= nil and not v.locked and not committing and C_Traits.ConfigHasStagedChanges(v.config)
	if not staged then return false, false end
	if v.refundInvalid then return false, true, TALENT_FRAME_REFUND_INVALID_ERROR end
	local canChange, canAdd, why = C_ClassTalents.CanChangeTalents()
	return (canChange or canAdd) and true or false, true, not canChange and why or nil
end

local function paintBar(v)
	local canApply, staged, why = applyState(v)
	applyButton:SetEnabled(canApply)
	applyButton.why = why
	applyButton.highlight = canApply
	applyButton:Paint()
	local mine = v ~= nil and not v.locked
	applyButton:SetShown(mine)
	applyButton.config, undoButton.config = v and v.config, v and v.config
	undoButton:SetShown(mine and staged)
	resetButton:SetShown(mine and not staged)
	resetButton:SetEnabled(mine and v.bought == true and not committing)
	activeLabel:SetShown(tab == liveGroup())
	for g, t in ipairs(tabs) do
		t:SetEnabled(g == 1 or GetNumSpecGroups() > 1)
		t.highlight = g == tab
		t:Paint()
	end
end

paint = function()
	if not win then return end
	tab = tab or liveGroup()
	local v = collect()
	if (v and v.config) ~= (view and view.config) then   -- another tree: its open flyout and menu go
		flyout:Hide()
		HB.UI.CloseMenus()
	end
	view = v
	canvas:SetAlpha((committing or not v) and 0.5 or 1)
	paintBar(v)
	if not v then
		hideFrom(nodes, 1) hideFrom(lines, 1) hideFrom(gates, 1) hideFrom(headers, 1)
		flyout:Hide()
		unspent:SetText("")
		return
	end
	unspent:SetText(UNSPENT_POINTS .. " " .. v.left)
	local k = 0
	for _, d in ipairs(v.list) do
		for _, e in ipairs(d.node.visibleEdges or {}) do
			local to = v.shown[e.targetNode]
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
	local marks = searchMarks(v)
	local searching = search.bars or search.text ~= ""
	for i, d in ipairs(v.list) do
		local b = nodes[i] or newNode(i)
		paintNode(b, d)
		local look = MARK_LOOK[marks[d]]
		b.mark:SetShown(look ~= nil)
		if look then b.mark:SetAtlas(look[1]) end
		d.markTip = look and _G[look[2]]   -- blizzard: own-talents
		b:SetAlpha((searching and not look) and 0.4 or 1)
	end
	hideFrom(nodes, #v.list + 1)
	paintHeaders(v.config, v.tree)
	paintGates(v.config, v.tree, v.shown)
	-- an open flyout follows its own node only: gone or its button reused, it closes
	local b, was = flyout.node, flyout.data
	if flyout:IsShown() and b then
		local now = b:IsShown() and b.data
		if now and was and now.config == was.config and now.node.ID == was.node.ID then showFlyout(b) else flyout:Hide() end
	end
end

-- a commit of ours ends: its answer came, it failed, or its time ran out; an older commit's
-- timer never ends a later one
local function endCommit(rec)
	if committing ~= rec then return end
	committing = nil
	if rec.timer then rec.timer:Cancel() end
	paint()
end

-- Apply: the state is checked again (it may have changed since the paint), then the game's
-- commit (TalentFrameBaseMixin:CommitConfig; Camelot's hidden loadout list passes no saved
-- config)
-- blizzard: own-talents
local function apply()
	local v = collect()
	if not (v and editable(v.config) and v.config == applyButton.config and applyState(v)) then paint() return end
	local rec = { config = v.config }
	committing = rec
	rec.timer = C_Timer.NewTimer(COMMIT_TIME, function() endCommit(rec) end)
	paint()
	if not C_ClassTalents.CommitConfig(nil) then
		endCommit(rec)
		UIErrorsFrame:AddExternalErrorMessage(GENERIC_TRAIT_FRAME_INTERNAL_ERROR)
	end
end

-- the reset menu: one tree's points (class or spec currency) or both, never C_Traits.ResetTree
-- (ClassTalentsFrameMixin:ResetClassTalents, ResetSpecTalents, ResetTree)
-- blizzard: own-talents
-- v: the tree the menu was opened for
local function resetBy(v, ...)
	for _, i in ipairs({ ... }) do
		if v.currencies[i] then operate(C_Traits.ResetTreeByCurrency, v.config, v.tree, v.currencies[i]) end
	end
end

-- blizzard: own-talents
local function resetMenu(owner)
	local v = view
	if not v then return end
	HB.UI.ShowMenu(owner, {
		{ title = TALENT_FRAME_RESET_BUTTON_DROPDOWN_TITLE },
		{ text = TALENT_FRAME_RESET_BUTTON_DROPDOWN_LEFT, pick = function() resetBy(v, 1) end },
		{ text = TALENT_FRAME_RESET_BUTTON_DROPDOWN_RIGHT, pick = function() resetBy(v, 2) end },
		{ text = TALENT_FRAME_RESET_BUTTON_DROPDOWN_ALL, pick = function() resetBy(v, 1, 2) end },
	}, { point = "BOTTOMRIGHT", relativePoint = "TOPRIGHT", y = 2 })
end

local function setTab(g)
	tab = g
	flyout:Hide()
	HB.UI.CloseMenus()
	paint()
end

-- the search box's list (ClassTalentSearchMixin:SetPreviewResultSearch and Camelot's
-- TransformPreviewResults): up to three talents by name, best match first, then how many
-- more; and the game's suggestion to find talents missing from the action bars
-- blizzard: own-talents
local function preview()
	HB.UI.CloseMenus()
	if not (view and searchBox:HasFocus()) then return end
	local text, found, seen = searchBox:GetText() or "", {}, {}
	if text ~= "" then
		eachEntry(view, function(d, _, look)
			local m = same(look.name, text) and MATCH.exact or (holds(look.name, text) and MATCH.name)
			if m and not seen[look.name] and not (search.hidePassives and look.spell and C_Spell.IsSpellPassive(look.spell)) then
				seen[look.name] = true
				found[#found + 1] = { m = m, name = look.name, node = d.node }
			end
		end)
		table.sort(found, function(a, b) if a.m ~= b.m then return a.m > b.m end return a.name < b.name end)
	end
	local items = {}
	for i = 1, math.min(#found, PREVIEW_MAX) do
		local f = found[i]
		local label = search.showRanks and (f.name .. " (" .. f.node.ranksPurchased .. "/" .. f.node.maxRanks .. ")") or f.name
		items[#items + 1] = { text = label, pick = function() searchBox:SetText(f.name) searchBox:ClearFocus() end }
	end
	if #found > PREVIEW_MAX then
		items[#items + 1] = { text = TALENT_FRAME_SEARCH_PREVIEW_OVERFLOW_FORMAT:format(#found - PREVIEW_MAX), disabled = true }
	end
	if #items > 0 then items[#items + 1] = { divider = true } end
	items[#items + 1] = { text = TALENT_FRAME_SEARCH_NOT_ON_ACTIONBAR, pick = function()
		searchBox:SetText(TALENT_FRAME_SEARCH_NOT_ON_ACTIONBAR)
		searchBox:ClearFocus()
	end }
	HB.UI.ShowMenu(searchBox, items, { width = searchBox:GetWidth() })
end

-- the box's text is the search; the game's "not on action bar" text turns on that mode
-- blizzard: own-talents
local function searchChanged(self)
	local text = self:GetText() or ""
	search.bars = same(text, TALENT_FRAME_SEARCH_NOT_ON_ACTIONBAR)
	search.text = search.bars and "" or text
	paint()
	preview()
end

-- blizzard: own-talents
local function searchOptions(owner)
	HB.UI.ShowMenu(owner, {
		{ text = CLASS_TALENT_SEARCH_OPTION_HIDE_PASSIVES, checked = function() return search.hidePassives end,
			toggle = function() search.hidePassives = not search.hidePassives end },
		{ text = CLASS_TALENT_SEARCH_OPTION_SHOW_RANKS, checked = function() return search.showRanks end,
			toggle = function() search.showRanks = not search.showRanks end },
	})
end

local function onCommitEvent(id)
	if committing and HB.Readable(id, "number") == committing.config then endCommit(committing) end
end

-- blizzard: own-talents
local function onCommitCast(unit, _, spell)
	if committing and HB.Readable(unit, "string") == "player"
		and HB.Readable(spell, "number") == Constants.TraitConsts.COMMIT_COMBAT_TRAIT_CONFIG_CHANGES_SPELL_ID then
		endCommit(committing)
	end
end

local function build(w)
	win = w
	canvas = CreateFrame("Frame", nil, w)
	canvas:SetScale(SCALE)
	canvas:SetSize(CANVAS_W, CANVAS_H)
	canvas:SetPoint("TOPLEFT", w, "TOPLEFT", 14 / SCALE, -40 / SCALE)
	unspent = HB.Style.Text(w, 13, "gold")
	unspent:SetPoint("TOPRIGHT", w, "TOPRIGHT", -14, -34)
	flyout = CreateFrame("Frame", nil, canvas)
	flyout:SetFrameLevel(canvas:GetFrameLevel() + 20)
	HB.Style.Border(flyout)
	flyout:Hide()
	flyout:SetScript("OnHide", function(self) self.node, self.data = nil, nil end)
	flyout:SetScript("OnUpdate", function(self)
		if not (self:IsMouseOver() or (self.node and self.node:IsMouseOver())) then self:Hide() end
	end)
	applyButton = HB.UI.Button(w, TALENT_FRAME_APPLY_BUTTON_TEXT, 110, 22)
	applyButton:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -14, 12)
	applyButton:SetScript("OnClick", apply)
	applyButton:HookScript("OnEnter", function(self)
		if not self.why then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.why, RED_FONT_COLOR:GetRGB())
		GameTooltip:Show()
	end)
	applyButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
	undoButton = HB.UI.Button(w, "Undo", 80, 22)
	undoButton:SetPoint("RIGHT", applyButton, "LEFT", -6, 0)
	undoButton:SetScript("OnClick", function(self) operate(C_Traits.RollbackConfig, self.config) end)
	undoButton:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(TALENT_FRAME_DISCARD_CHANGES_BUTTON_TOOLTIP)
		GameTooltip:Show()
	end)
	undoButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
	resetButton = HB.UI.Button(w, TALENT_FRAME_RESET, 110, 22)
	resetButton:SetPoint("RIGHT", applyButton, "LEFT", -6, 0)
	resetButton:SetScript("OnClick", resetMenu)
	-- the spec group tabs (ClassTalentsFrameMixin:InitializeTabSystem, UpdateTabs)
	for g, text in ipairs({ DUAL_SPEC_PRIMARY, DUAL_SPEC_SECONDARY }) do
		local t = HB.UI.Button(w, text, 100, 20)
		t:SetPoint("TOPLEFT", w, "TOPLEFT", 14 + (g - 1) * 104, -32)
		t:SetScript("OnClick", function() setTab(g) end)
		t:HookScript("OnEnter", function(self)
			if self:IsEnabled() then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(TALENT_SPEC_LOCKED, RED_FONT_COLOR:GetRGB())
			GameTooltip:Show()
		end)
		t:HookScript("OnLeave", function() GameTooltip:Hide() end)
		t:SetMotionScriptsWhileDisabled(true)
		tabs[g] = t
	end
	activeLabel = HB.Style.Text(w, 13)
	activeLabel:SetPoint("LEFT", tabs[2], "RIGHT", 10, 0)
	activeLabel:SetText(TALENT_SPEC_ACTIVE)
	activeLabel:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	searchBox = HB.UI.Input(w, 180, SEARCH)
	searchBox:SetPoint("TOPLEFT", w, "TOPLEFT", 330, -32)
	searchBox:HookScript("OnTextChanged", searchChanged)
	searchBox:HookScript("OnEditFocusGained", preview)
	searchBox:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	optionsButton = HB.UI.Button(w, "...", 24, 20)
	optionsButton:SetPoint("LEFT", searchBox, "RIGHT", 4, 0)
	optionsButton:SetScript("OnClick", searchOptions)
	-- each opening shows the live group, as the game's page
	w:HookScript("OnHide", function() tab = nil end)
end

function HB.Test.Talents()
	return { nodes = nodes, lines = lines, gates = gates, headers = headers, unspent = unspent, canvas = canvas,
		flyout = flyout, choices = choices, apply = applyButton, undo = undoButton, reset = resetButton, tabs = tabs,
		active = activeLabel, search = searchBox, options = optionsButton }
end

local function start(part)
	-- a commit's end first, so the repaint after it sees it ended
	part:RegisterEvent("TRAIT_CONFIG_UPDATED", onCommitEvent)
	part:RegisterEvent("CONFIG_COMMIT_FAILED", onCommitEvent)
	for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
		part:RegisterEvent(e, onCommitCast)
	end
	-- the game's frame repaints its buttons and Apply on combat changes and the player's auras
	for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		part:RegisterEvent(e, function() if win and win:IsShown() then paint() end end)
	end
	part:RegisterEvent("UNIT_AURA", function(unit)
		if win and win:IsShown() and HB.Readable(unit, "string") == "player" then paint() end
	end)
	for _, e in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_NODE_CHANGED_PARTIAL", "TRAIT_NODE_ENTRY_UPDATED",
		"TRAIT_TREE_CURRENCY_INFO_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE" }) do
		part:RegisterEvent(e, function() if win and win:IsShown() then paint() end end)
	end
	-- the talents page opens once the game allows it (PlayerUtil.CanUseClassTalents): the key
	-- is ours only then
	-- the live group changed: what was drawn for the old one goes (ClassTalentsFrameMixin:
	-- HandlePlayerTalentUpdate); the missing-from-bars marks follow the action slots
	part:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", function()
		if not (win and win:IsShown()) then return end
		flyout:Hide()
		HB.UI.CloseMenus()
		paint()
	end)
	part:RegisterEvent("ACTIONBAR_SLOT_CHANGED", function() if win and win:IsShown() and search.bars then paint() end end)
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
