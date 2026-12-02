-- Dispels: team rows show the harmful effects this character can remove (magic,
-- curse, poison, disease), and a decurse bar gives one button per team member.
--
-- In combat the game hides which effects a unit has from addon code (secret
-- values), so HaploBox never chooses a cure there. Like Decursive, each mouse
-- button (and modifier) is set to one cure spell before combat: the player sees
-- the colour and picks the cure by the button they press.
--   * Colours come from the game's aura containers (CustomAuraContainerTemplate),
--     one slot per effect type this character can remove, coloured by the game's
--     own dispel colours. Addon code only says which types to show and for which
--     unit, and only out of combat.
--   * The bar is a SecureGroupHeaderTemplate listing the team by name: the game
--     moves its buttons to the right member, also in combat. Every button casts the
--     same spells; only out of combat does HaploBox change them.
--   * When a unit changes in combat (someone joins, leaves or swaps places), the
--     colour on that row or button is hidden until combat ends, so a colour never
--     belongs to someone else than the name and the click.
local HB = HaploBox

local M = HB.NewModule("dispels", {
	title = "Dispels (team row colours and the decurse bar)",
	defaults = {
		dispelRows = true,   -- colour team rows by the effects I can remove
		decurseBar = true,   -- the decurse bar, when I know a cure
		decurseVertical = false,
		decursePos = nil,    -- { left, top } in UIParent units
	},
	options = {
		combat = {
			{ "dispelRows", "toggle", "Colour team rows by the harmful effects I can remove",
				help = "Magic, curse, poison or disease, in the game's colours. Also in combat." },
			{ "decurseBar", "toggle", "Decurse bar: one button per team member",
				help = "Shown when this character knows a cure. Each mouse button casts one cure (hover a button to see which). Move it in unlock mode." },
			{ "decurseVertical", "toggle", "Decurse bar as a column" },
		},
	},
})

-- Effect types the game's aura filters know, in the order their colours stack.
local TYPES = { "Magic", "Curse", "Poison", "Disease" }

-- Cures by class: the best known rank or version of each spell, by spell id so the
-- names come from the client. Order = mouse button order (left, right, then
-- Shift, then Ctrl). A later id in a list is preferred when known (Abolish over Cure).
local CURES = {
	PRIEST = {
		{ ids = { 527, 988 }, types = { Magic = true } },
		{ ids = { 528, 552 }, types = { Disease = true } },
	},
	PALADIN = {
		{ ids = { 1152, 4987 }, types = { Poison = true, Disease = true }, upgrade = { [4987] = { Magic = true, Poison = true, Disease = true } } },
	},
	DRUID = {
		{ ids = { 2782 }, types = { Curse = true } },
		{ ids = { 8946, 2893 }, types = { Poison = true } },
	},
	SHAMAN = {
		{ ids = { 526 }, types = { Poison = true } },
		{ ids = { 2870 }, types = { Disease = true } },
	},
	MAGE = {
		{ ids = { 475 }, types = { Curse = true } },
	},
}
HB.DispelCures = CURES

-- Mouse buttons in the order cures take them: attribute prefix and button number.
local BUTTONS = {
	{ "", "1", "Left click" }, { "", "2", "Right click" },
	{ "shift-", "1", "Shift + left click" }, { "shift-", "2", "Shift + right click" },
	{ "ctrl-", "1", "Ctrl + left click" }, { "ctrl-", "2", "Ctrl + right click" },
}

local function known(id)
	if IsPlayerSpell then
		local ok, v = pcall(IsPlayerSpell, id)
		if ok and v then return true end
	end
	if IsSpellKnown then
		local ok, v = pcall(IsSpellKnown, id)
		if ok and v then return true end
	end
	return false
end

local function spellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and type(n) == "string" then return n end
	end
	if GetSpellInfo then
		local ok, n = pcall(GetSpellInfo, id)
		if ok and type(n) == "string" then return n end
	end
end

-- This character's cures: a list of { name, types, button = {prefix, n, label} }
-- and the set of types it can remove. Read out of combat only.
function HB.DispelPlan()
	local _, class = UnitClass("player")
	local plan, curable = {}, {}
	for _, cure in ipairs(CURES[class] or {}) do
		local best
		for _, id in ipairs(cure.ids) do if known(id) then best = id end end
		local name = best and spellName(best)
		if name and #plan < #BUTTONS then
			local types = cure.upgrade and cure.upgrade[best] or cure.types
			plan[#plan + 1] = { name = name, types = types, button = BUTTONS[#plan + 1] }
			for t in pairs(types) do curable[t] = true end
		end
	end
	return plan, curable
end

-- ---------------------------------------------------------------- aura cues
local plan, curable = {}, {}
local pending = false     -- changes wait for the end of combat
local cues = {}           -- every cue made: { holder, container, unitOf = fn }

local function cueStyle(ab, holder)
	ab:EnableMouse(false)
	ab:ClearAllPoints()
	ab:SetAllPoints(holder)
	local t = ab:CreateTexture(nil, "OVERLAY")
	t:SetAllPoints(ab)
	local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
	if ab.ClearDispelTypeTextures then ab:ClearDispelTypeTextures() end
	if ab.AddDispelTypeTexture then
		ab:AddDispelTypeTexture(t, {
			showIcon = false, showWhenHarmful = true, showWhenHelpful = false,
			showWithoutDispelType = false,
			style = style and style.Border or nil,
		})
	end
end

-- A cue on a frame: a plain holder (its alpha hides the cue, also in combat) with
-- an aura container inside. nil when this client has no aura containers.
local function newCue(parent, unitOf)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetAllPoints(parent)
	holder:EnableMouse(false)
	holder:SetAlpha(0)
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	if not ok or not c then return nil end
	c:SetAllPoints(holder)
	for _, t in ipairs(TYPES) do
		c:AddAuraSlot("HB_DISPEL_" .. t, "HARMFUL", {
			sortMethod = 0, sortDirection = 0,
			candidateFilters = { includeDispelTypes = {} },
			initializeFrame = function(ab) cueStyle(ab, holder) end,
		})
	end
	local cue = { holder = holder, container = c, unitOf = unitOf }
	cues[#cues + 1] = cue
	return cue
end

local function nameOf(unit)
	if type(unit) ~= "string" or not UnitExists(unit) then return nil end
	local n = HB.UnitIdent(unit)
	if type(n) ~= "string" or HB.secret(n) then return nil end
	return HB.Norm(n)
end

-- Out of combat: point the container at its unit, set its types, show it.
local function bind(cue, on)
	local unit = cue.unitOf()
	local name = nameOf(unit)
	if not (on and name) then
		cue.boundName = nil
		cue.holder:SetAlpha(0)
		return
	end
	cue.container:SetUnit(unit)
	for _, t in ipairs(TYPES) do
		cue.container:SetAuraSlotCandidateFilters("HB_DISPEL_" .. t,
			{ includeDispelTypes = curable[t] and { [t] = true } or {} })
	end
	cue.boundUnit, cue.boundName = unit, name
	cue.holder:SetAlpha(1)
end

-- Any time: hide a cue whose unit no longer holds the character it was bound to.
-- In combat that waits for the end of combat to be bound again.
local function check(cue)
	if not cue.boundName then return end
	local unit = cue.unitOf()
	if unit == cue.boundUnit and nameOf(unit) == cue.boundName then return end
	cue.holder:SetAlpha(0)
	cue.boundName = nil
	pending = true
end

local rowCuesOn, barOn  -- what is shown now (settings applied out of combat)

local function applyAll()
	if InCombatLockdown() then pending = true return end
	pending = false
	plan, curable = HB.DispelPlan()
	rowCuesOn = HB.db.dispelRows and next(curable) ~= nil
	for _, cue in ipairs(cues) do
		local on
		if cue.isBar then on = barOn else on = rowCuesOn end
		bind(cue, on)
	end
end

local relabelAll  -- the bar's names (below)
local function checkAll()
	for _, cue in ipairs(cues) do check(cue) end
	if relabelAll then relabelAll() end
end

-- ---------------------------------------------------------------- team rows
local function rowCreated(r)
	if r.dispelCue ~= nil or r.awayRow then return end
	r.dispelCue = newCue(r, function() return r.unit end) or false
end

-- ---------------------------------------------------------------- decurse bar
local MAX = 5
local SIZE, GAP = 30, 3
local bar, header
local kids = {}

local function short(name)
	name = name and name:match("^[^-]+") or ""
	return name:sub(1, 4)
end

-- The label always names whoever the button casts on now (its unit as the game set
-- it), also in combat; "?" when the name cannot be read.
local function relabel(b)
	local unit = b:GetAttribute("unit")
	if not unit then b.label:SetText("") return end
	local n = HB.UnitIdent(unit)
	if type(n) ~= "string" or HB.secret(n) then b.label:SetText("?") return end
	b.label:SetText(short(n))
end
relabelAll = function() for _, b in ipairs(kids) do relabel(b) end end

local function tooltip(b)
	if not GameTooltip then return end
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	local unit = b:GetAttribute("unit")
	GameTooltip:AddLine(unit and HB.UnitIdent(unit) or "Decurse")
	for _, cure in ipairs(plan) do
		local kinds = {}
		for _, t in ipairs(TYPES) do if cure.types[t] then kinds[#kinds + 1] = t:lower() end end
		GameTooltip:AddLine(cure.button[3] .. ": " .. cure.name .. " (" .. table.concat(kinds, ", ") .. ")", 1, 1, 1)
	end
	GameTooltip:Show()
end

local function decorate(b)
	b:SetSize(SIZE, SIZE)
	-- both edges: the secure button acts on the one the game's "cast on key down"
	-- setting picks, so one press is one cast either way
	b:RegisterForClicks("AnyUp", "AnyDown")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.1, 0.12, 0.85)
	b.label = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	b.label:SetPoint("CENTER")
	b.cue = newCue(b, function() return b:GetAttribute("unit") end)
	if b.cue then b.cue.isBar = true end
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	b:HookScript("OnAttributeChanged", function(self, key, value)
		if key ~= "unit" then return end
		relabel(self)
		if self.cue then
			if InCombatLockdown() then check(self.cue) else bind(self.cue, barOn) end
		end
	end)
end

-- Every button gets the same cures; unused buttons and modifiers cast nothing.
local function setSpells(b)
	for i, btn in ipairs(BUTTONS) do
		local cure = plan[i]
		b:SetAttribute(btn[1] .. "type" .. btn[2], cure and "spell" or nil)
		b:SetAttribute(btn[1] .. "spell" .. btn[2], cure and cure.name or nil)
	end
end

local function savedPos()
	local p = HB.db.decursePos
	return p and p[1], p and p[2]
end

local function place()
	if not bar or InCombatLockdown() then return end
	bar:ClearAllPoints()
	local left, top = savedPos()
	if left and top then bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	else bar:SetPoint("CENTER", UIParent, "CENTER", 0, -220) end
end

local function createBar()
	if bar ~= nil then return bar end
	bar = CreateFrame("Frame", "HaploBoxDecurseBar", UIParent)
	bar:SetSize(MAX * (SIZE + GAP), SIZE)
	local ok, h = pcall(CreateFrame, "Frame", "HaploBoxDecurseHeader", bar, "SecureGroupHeaderTemplate")
	if not ok or not h then bar = false return false end
	for k, v in pairs({
		template = "SecureActionButtonTemplate", templateType = "Button",
		showPlayer = true, showParty = true, showRaid = false, showSolo = false,
		sortMethod = "NAMELIST", nameList = "", unitsPerColumn = MAX, maxColumns = 1,
	}) do h:SetAttribute(k, v) end
	h:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	-- all buttons now, out of combat, so the game never makes one in combat
	h:SetAttribute("startingIndex", -(MAX - 1))
	h:Show()
	h:SetAttribute("startingIndex", 1)
	for i = 1, MAX do
		local c = h:GetAttribute("child" .. i)
		if not c then bar:Hide() return bar end
		kids[i] = c
		decorate(c)
	end
	header = h
	place()
	return bar
end

local function layoutBar()
	if not header then return end
	local vertical = HB.db.decurseVertical
	header:SetAttribute("point", vertical and "TOP" or "LEFT")
	header:SetAttribute("xOffset", vertical and 0 or GAP)
	header:SetAttribute("yOffset", vertical and -GAP or 0)
	bar:SetSize(vertical and SIZE or MAX * (SIZE + GAP), vertical and MAX * (SIZE + GAP) or SIZE)
	local list = {}
	for _, n in ipairs(HB.TeamOrder()) do list[#list + 1] = HB.HeaderName(n) end
	for _, c in ipairs(kids) do setSpells(c) end
	header:SetAttribute("nameList", table.concat(list, ","))
end

local function applyBar()
	barOn = HB.db.decurseBar and #plan > 0
	if barOn then
		if createBar() and header then
			layoutBar()
			bar:Show()
			header:Show()  -- hidden when the bar was turned off
			if RegisterStateDriver then RegisterStateDriver(header, "visibility", "[group:raid] hide; show") end
		end
	elseif bar then
		if header and UnregisterStateDriver then UnregisterStateDriver(header, "visibility") end
		if header then header:Hide() end
		bar:Hide()
	end
end

-- The one way settings, spells and the team reach the frames: out of combat.
local function update()
	if InCombatLockdown() then pending = true return end
	plan, curable = HB.DispelPlan()
	applyBar()
	applyAll()
	relabelAll()
end
HB.UpdateDispels = update
HB.DecurseBarFrame = function() return bar or nil end
HB.DecurseButtons = function() return kids end
HB.DispelPending = function() return pending end

-- ---------------------------------------------------------------- unlock
local previewing = false
local function unlockElement()
	return {
		title = "Decurse bar",
		frame = function() return bar or nil end,
		place = function(left, top)
			HB.db.decursePos = { left, top }
			place()
		end,
		reset = function() HB.db.decursePos = nil place() end,
		preview = function(on)
			previewing = on
			if bar and not InCombatLockdown() then bar:SetShown(on or barOn) end
		end,
	}
end

function M:OnEnable()
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() if pending then update() end end)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", function()
		if InCombatLockdown() then checkAll() else update() end
	end)
	self:RegisterEvent("UNIT_NAME_UPDATE", function() if InCombatLockdown() then checkAll() else update() end end)
	self:RegisterEvent("SPELLS_CHANGED", update)
	self:RegisterEvent("LEARNED_SPELL_IN_TAB", update)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", update)
	self:RegisterCallback("ProfileChanged", update)
	-- the team frame lays itself out on every team, roster and setting change
	hooksecurefunc(HB, "LayoutPartyFrame", update)
	table.insert(HB.RowHooks.create, rowCreated)
	table.insert(HB.RowHooks.clear, function(r) if r.dispelCue then check(r.dispelCue) end end)
	table.insert(HB.RowHooks.refresh, function(r)
		local cue = r.dispelCue
		if not cue then return end
		if InCombatLockdown() then check(cue) elseif cue.boundUnit ~= r.unit or not cue.boundName then bind(cue, rowCuesOn) end
	end)
	for _, r in ipairs(HB.AllPartyRows and HB.AllPartyRows() or {}) do rowCreated(r) end
	HB.Unlock.Register("decurse", unlockElement())
	update()
end
