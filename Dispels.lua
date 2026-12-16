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
	help = "Team rows show what you can dispel, and a decurse bar gives one button per teammate.",
	defaults = {
		dispelRows = true,   -- colour team rows by the effects I can remove
		decurseBar = true,   -- the decurse bar, when I know a cure
		decurseVertical = false,
		decurseSize = "20",  -- side of a bar square in pixels
		decurseStopCast = true,  -- a click stops the cast in progress first, as Decursive does
		decursePets = true,  -- the team's pets get buttons too, after the members
	},
	options = {
		combat = {
			{ "dispelRows", "toggle", "Colour team rows by the harmful effects I can remove",
				help = "A thin edge round the row in the effect's colour: magic, curse, poison or disease, as the game colours them. Also in combat." },
			{ "decurseBar", "toggle", "Decurse bar: one button per team member",
				help = "Shown when this character knows a cure (a warlock: while the Felhunter is out, Devour Magic). Each mouse button casts one cure (hover a button to see which). Move it in unlock mode." },
			{ "decurseVertical", "toggle", "Decurse bar as a column", help = "Kept in this view's layout." },
			{ "decursePets", "toggle", "Decurse bar: team pets too",
				help = "A button for each team member's pet (a hunter's pet, a warlock's demon) after the members." },
			{ "decurseStopCast", "toggle", "Decurse bar: stop the cast in progress first",
				help = "Like Decursive: a click on the bar stops what you are casting and casts the cure at once (a pet's cure leaves your own cast alone)." },
			{ "decurseSize", "cycle", "Decurse bar square size", choices = { "16", "20", "28", "36", "48", "64", "80", "96", "128" },
				range = { 12, 160 },   -- presets; a layout may hold another size the bar can draw
				text = { ["16"] = "16", ["20"] = "20", ["28"] = "28", ["36"] = "36", ["48"] = "48", ["64"] = "64", ["80"] = "80", ["96"] = "96", ["128"] = "128" },
				help = "Bigger squares are easier to click. Kept in this view's layout with the bar's place (and sent with the layouts), so the Main view and each Follower view can have their own." },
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
	-- the Felhunter's Devour Magic (ranks 1-4): a pet spell, so only while it is out
	WARLOCK = {
		{ ids = { 19505, 19731, 19734, 19736 }, types = { Magic = true }, pet = true },
	},
}

-- Mouse buttons in the order cures take them: attribute prefix and button number.
local BUTTONS = {
	{ "", "1", "Left click" }, { "", "2", "Right click" },
	{ "shift-", "1", "Shift + left click" }, { "shift-", "2", "Shift + right click" },
	{ "ctrl-", "1", "Ctrl + left click" }, { "ctrl-", "2", "Ctrl + right click" },
}

local function known(id) return HB.SpellKnown(id, "book") end


-- A pet spell: known only from the pet's own spellbook while a living pet is out (the
-- pet book can be stale after a reload or a dismiss); never from the player's.
local function petKnown(id)
	if not UnitExists("pet") or (UnitIsDead and UnitIsDead("pet")) then return false end
	return HB.SpellKnown(id, "pet")
end

local spellName = HB.SpellName

-- This character's cures: a list of { name, types, button = {prefix, n, label} }
-- and the set of types it can remove. Read out of combat only.
local function dispelPlan()
	local class = HB.MyClass()
	local plan, curable = {}, {}
	for _, cure in ipairs(CURES[class] or {}) do
		local best
		for _, id in ipairs(cure.ids) do if (cure.pet and petKnown or known)(id) then best = id end end
		local name = best and spellName(best)
		if name and #plan < #BUTTONS then
			local types = cure.upgrade and cure.upgrade[best] or cure.types
			plan[#plan + 1] = { name = name, types = types, button = BUTTONS[#plan + 1], pet = cure.pet }
			for t in pairs(types) do curable[t] = true end
		end
	end
	return plan, curable
end

-- ---------------------------------------------------------------- aura cues
local plan, curable = {}, {}
local pending = false     -- changes wait for the end of combat
local cues = {}           -- every cue made: { holder, container, unitOf = fn }

-- The decurse bar's colours, as Decursive's: by the button that removes the effect,
-- not by its type (the game's magic, curse, poison and disease colours look like the
-- mage, warlock, hunter and druid class colours on the edge). One curve object for the
-- whole session: the buttons keep the one they were given, so a new plan only changes
-- its points. Left red, right blue, Shift+left orange, Shift+right purple, Ctrl white.
local BUTTON_COLORS = { { 0.8, 0, 0 }, { 0.3, 0.3, 0.8 }, { 0.8, 0.5, 0.25 }, { 1, 0, 1 }, { 1, 1, 1 }, { 1, 1, 1 } }
local DISPEL_NUMBER = { Magic = 1, Curse = 2, Disease = 3, Poison = 4 }   -- the game's dispel type numbers
local ROW_EDGE = 2   -- the team row's edge, as thick as the aggro edge
local barCurve   -- nil: not made yet; false: this client has no colour curves
local function curve()
	if barCurve == nil then
		barCurve = false
		local step = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
		if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor and step then
			local ok, c = pcall(C_CurveUtil.CreateColorCurve)
			if ok and c then
				c:SetType(step)
				barCurve = c
			end
		end
	end
	return barCurve or nil
end
local function updateCurve()
	local c = curve()
	if not c then return end
	local colour = {}
	for i, cure in ipairs(plan) do
		for t in pairs(cure.types) do colour[t] = colour[t] or BUTTON_COLORS[i] end
	end
	c:ClearPoints()
	c:AddPoint(0, CreateColor(0, 0, 0, 0))
	for t, n in pairs(DISPEL_NUMBER) do
		local rgb = colour[t]
		c:AddPoint(n, rgb and CreateColor(rgb[1], rgb[2], rgb[3], 1) or CreateColor(0, 0, 0, 0))
	end
end

local function cueStyle(ab, holder, fill)
	ab:EnableMouse(false)
	ab:ClearAllPoints()
	ab:SetAllPoints(holder)
	local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
	-- White the game tints (PreserveAsset): the decurse bar a filled square in the
	-- button's colour from the curve, a team row a thin edge in the type's colour.
	-- Without that style, the game's aura border over the whole cue.
	local preserve = style and style.PreserveAsset
	local parts = {}
	if fill or not preserve then
		local t = ab:CreateTexture(nil, "OVERLAY")
		t:SetAllPoints(ab)
		parts[1] = t
	else
		for _, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, ROW_EDGE }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, ROW_EDGE },
			{ "TOPLEFT", "BOTTOMLEFT", ROW_EDGE, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", ROW_EDGE, 0 } }) do
			local t = ab:CreateTexture(nil, "OVERLAY")
			t:SetPoint(pt[1], ab, pt[1])
			t:SetPoint(pt[2], ab, pt[2])
			if pt[3] > 0 then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
			parts[#parts + 1] = t
		end
	end
	if ab.ClearDispelTypeTextures then ab:ClearDispelTypeTextures() end
	for _, t in ipairs(parts) do
		if preserve then t:SetColorTexture(1, 1, 1, 1) end
		if ab.AddDispelTypeTexture then
			ab:AddDispelTypeTexture(t, {
				showIcon = false, showWhenHarmful = true, showWhenHelpful = false,
				showWithoutDispelType = false,
				style = preserve or (style and style.Border) or nil,
				customDispelColorCurve = fill and preserve and curve() or nil,
			})
		end
	end
	-- the time left on the bar, as Decursive shows it
	if fill and ab.SetDurationCooldown then
		local ok, cd = pcall(CreateFrame, "Cooldown", nil, ab, "CooldownFrameTemplate")  -- blizzard: aura-templates
		if ok and cd then
			cd:SetAllPoints(ab)
			if cd.SetDrawEdge then cd:SetDrawEdge(false) end
			if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.5) end
			if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
			pcall(ab.SetDurationCooldown, ab, cd)
		end
	end
end

-- A cue on a frame: a plain holder (its alpha hides the cue, also in combat) with
-- an aura container inside. nil when this client has no aura containers.
local function newCue(parent, unitOf, fill)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetAllPoints(parent)
	holder:EnableMouse(false)
	holder:SetAlpha(0)
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")  -- blizzard: aura-templates
	if not ok or not c then return nil end
	c:SetAllPoints(holder)
	for _, t in ipairs(TYPES) do
		c:AddAuraSlot("HB_DISPEL_" .. t, "HARMFUL", {
			sortMethod = 0, sortDirection = 0,
			candidateFilters = { includeDispelTypes = {} },
			initializeFrame = function(ab) cueStyle(ab, holder, fill) end,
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

-- uses the plan update() just read
local function applyAll()
	if InCombatLockdown() then pending = true return end
	pending = false
	rowCuesOn = HB.db.dispelRows and next(curable) ~= nil
	for _, cue in ipairs(cues) do
		local on
		if cue.isBar then on = barOn and (not cue.isPet or HB.db.decursePets) else on = rowCuesOn end
		bind(cue, on)
	end
end

local recolorAll   -- the bar's class colours (below)
local function checkAll()
	for _, cue in ipairs(cues) do check(cue) end
	if recolorAll then recolorAll() end
end

-- ---------------------------------------------------------------- team rows
local function rowCreated(r)
	if r.dispelCue ~= nil or r.awayRow then return end
	r.dispelCue = newCue(r, function() return r.unit end) or false
end

-- ---------------------------------------------------------------- decurse bar
local MAX = 5
local bar, header
local petHeader   -- the pets' header once its buttons exist; false: none on this client
local kids = {}   -- every button: the members' first, then the pets'
local GAP = 2   -- plain squares, no names (the tooltip names the unit)
local function size() return math.floor(HB.Clamp(tonumber(HB.Option("decurseSize")), 12, 160, 20)) end
local function edge(sz) return sz >= 36 and 3 or 2 end

-- The outer edge shows the class colour of whoever the button casts on now (also in
-- combat: only a texture colour changes); grey when the class cannot be read.
local function recolor(b)
	if not b.border then return end
	local unit = b:GetAttribute("unit")
	local r, g, bl
	if unit then
		local ok, _, class = pcall(UnitClass, unit)
		if ok and type(class) == "string" and not HB.secret(class) then r, g, bl = HB.Style.ClassColor(class) end
	end
	if r then b.border:SetColorTexture(r, g, bl, 1) else b.border:SetColorTexture(0.35, 0.35, 0.38, 1) end
end
recolorAll = function() for _, b in ipairs(kids) do recolor(b) end end

-- the dark square and the dispel colour inside the class-coloured edge
local function inset(b, sz)
	local e = edge(sz)
	b.inner:ClearAllPoints()
	b.inner:SetPoint("TOPLEFT", b, "TOPLEFT", e, -e)
	b.inner:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -e, e)
	if b.cue then
		b.cue.holder:ClearAllPoints()
		b.cue.holder:SetPoint("TOPLEFT", b, "TOPLEFT", e, -e)
		b.cue.holder:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -e, e)
	end
end

local function tooltip(b)
	if not GameTooltip then return end
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	local unit = b:GetAttribute("unit")
	GameTooltip:AddLine(unit and HB.UnitIdent(unit) or "Decurse")
	for i, cure in ipairs(plan) do
		local kinds = {}
		for _, t in ipairs(TYPES) do if cure.types[t] then kinds[#kinds + 1] = t:lower() end end
		-- in the colour the square fills with for these effects (white when the client
		-- has no colour curves and the game's type colours show)
		local c = curve() and BUTTON_COLORS[i] or { 1, 1, 1 }
		GameTooltip:AddLine(cure.button[3] .. ": " .. cure.name .. " (" .. table.concat(kinds, ", ") .. ")", c[1], c[2], c[3])
	end
	GameTooltip:Show()
end

local function decorate(b, pet)
	local sz = size()
	b:SetSize(sz, sz)
	-- both edges: the secure button acts on the one the game's "cast on key down"
	-- setting picks, so one press is one cast either way
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.border = b:CreateTexture(nil, "BACKGROUND", nil, -1)
	b.border:SetAllPoints()
	b.inner = b:CreateTexture(nil, "BACKGROUND")
	b.inner:SetColorTexture(0.1, 0.1, 0.12, 0.85)
	b.cue = newCue(b, function() return b:GetAttribute("unit") end, true)
	if b.cue then b.cue.isBar, b.cue.isPet = true, pet end
	inset(b, sz)
	recolor(b)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	b:HookScript("OnAttributeChanged", function(self, key)
		if key ~= "unit" then return end
		recolor(self)
		if self.cue then
			if InCombatLockdown() then check(self.cue) else bind(self.cue, barOn) end
		end
	end)
end

-- Stopping the cast first takes a macro with the unit in it. The header changes a
-- button's unit (also in combat), so the macro text is written when the click starts,
-- from the cures stored out of combat (hb-cure-<slot>; hb-pet-<slot> for a pet's cure,
-- which leaves the player's own cast alone).
local STOP_BODY = {}
for _, btn in ipairs(BUTTONS) do
	local slot = btn[1] .. btn[2]
	STOP_BODY[#STOP_BODY + 1] = ([[
cure = self:GetAttribute("hb-cure-%s")
if cure and unit then
	self:SetAttribute("%smacrotext%s", (self:GetAttribute("hb-pet-%s") and "" or "/stopcasting\n")
		.. "/cast [@" .. unit .. ",help][@" .. unit .. ",harm] " .. cure)
else
	self:SetAttribute("%smacrotext%s", nil)
end]]):format(slot, btn[1], btn[2], slot, btn[1], btn[2])
end
local STOP_SNIPPET = "local unit = self:GetAttribute(\"unit\")\nlocal cure\n" .. table.concat(STOP_BODY, "\n")
local stopWrap = nil   -- the wrap handler; false: this client has none
local function wrapStop(b)
	if b.hbStopWrapped ~= nil then return b.hbStopWrapped end
	b.hbStopWrapped = false
	if stopWrap == nil then
		stopWrap = false
		if SecureHandlerWrapScript then
			local ok, w = pcall(CreateFrame, "Frame", "HaploBoxDecurseWrap", UIParent, "SecureHandlerBaseTemplate")  -- blizzard: secure-templates
			if ok and w then stopWrap = w end
		end
	end
	if stopWrap and pcall(SecureHandlerWrapScript, b, "OnClick", stopWrap, STOP_SNIPPET) then b.hbStopWrapped = true end
	return b.hbStopWrapped
end

-- Every button gets the same cures; unused buttons and modifiers cast nothing.
local function setSpells(b)
	local stop = HB.db.decurseStopCast and wrapStop(b)
	for i, btn in ipairs(BUTTONS) do
		local cure = plan[i]
		local slot = btn[1] .. btn[2]
		b:SetAttribute(btn[1] .. "type" .. btn[2], cure and (stop and "macro" or "spell") or nil)
		b:SetAttribute(btn[1] .. "spell" .. btn[2], cure and not stop and cure.name or nil)
		b:SetAttribute("hb-cure-" .. slot, cure and stop and cure.name or nil)
		b:SetAttribute("hb-pet-" .. slot, cure and stop and cure.pet and true or nil)
		b:SetAttribute(btn[1] .. "macrotext" .. btn[2], nil)   -- written at the click
	end
end

local function savedPos()
	local p = HB.layout.decursePos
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
	bar:SetSize(MAX * (size() + GAP), size())
	local ok, h = pcall(CreateFrame, "Frame", "HaploBoxDecurseHeader", bar, "SecureGroupHeaderTemplate")  -- blizzard: secure-templates
	if not ok or not h then bar = false return false end
	for k, v in pairs({
		template = "SecureActionButtonTemplate", templateType = "Button",  -- blizzard: secure-templates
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
	-- the pets: the game's pet header, the owners' names picking their pets
	local okPet, p = pcall(CreateFrame, "Frame", "HaploBoxDecursePetHeader", bar, "SecureGroupPetHeaderTemplate")  -- blizzard: secure-templates
	petHeader = false
	if okPet and p then
		for k, v in pairs({
			template = "SecureActionButtonTemplate", templateType = "Button",  -- blizzard: secure-templates
			showPlayer = true, showParty = true, showRaid = false, showSolo = false,
			nameList = "", unitsPerColumn = MAX, maxColumns = 1,
		}) do p:SetAttribute(k, v) end
		p:SetAttribute("startingIndex", -(MAX - 1))
		p:Show()
		p:SetAttribute("startingIndex", 1)
		local made = {}
		for i = 1, MAX do made[i] = p:GetAttribute("child" .. i) end
		if #made == MAX then
			for _, c in ipairs(made) do
				kids[#kids + 1] = c
				decorate(c, true)
			end
			petHeader = p
		end
		p:Hide()
	end
	place()
	return bar
end

local function petsOn() return petHeader and HB.db.decursePets and true or false end

local function layoutBar()
	if not header then return end
	local vertical = HB.Option("decurseVertical")
	local point = vertical and "TOP" or "LEFT"
	-- the header keeps a child's anchor from the other direction unless it is cleared
	if header:GetAttribute("point") ~= point then
		for _, c in ipairs(kids) do c:ClearAllPoints() end
	end
	for _, h in ipairs({ header, petHeader or nil }) do
		h:SetAttribute("point", point)
		h:SetAttribute("xOffset", vertical and 0 or GAP)
		h:SetAttribute("yOffset", vertical and -GAP or 0)
	end
	if petHeader then   -- after the members, at the far edge the game moves as they come and go
		petHeader:ClearAllPoints()
		if vertical then petHeader:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP)
		else petHeader:SetPoint("TOPLEFT", header, "TOPRIGHT", GAP, 0) end
	end
	local sz = size()
	for _, c in ipairs(kids) do
		c:SetSize(sz, sz)
		inset(c, sz)
	end
	local n = petsOn() and 2 * MAX or MAX
	bar:SetSize(vertical and sz or n * (sz + GAP), vertical and n * (sz + GAP) or sz)
	local list = {}
	for _, name in ipairs(HB.TeamOrder()) do list[#list + 1] = HB.HeaderName(name) end
	for _, c in ipairs(kids) do setSpells(c) end
	-- the member header first: the pet header reads the token table it fills
	header:SetAttribute("nameList", table.concat(list, ","))
	if petHeader then petHeader:SetAttribute("nameList", table.concat(list, ",")) end
end

local function showPets(on)
	if not petHeader then return end
	if on then
		petHeader:Show()
		if RegisterStateDriver then RegisterStateDriver(petHeader, "visibility", "[group:raid] hide; show") end
	else
		if UnregisterStateDriver then UnregisterStateDriver(petHeader, "visibility") end
		petHeader:Hide()
	end
end

local previewing = false   -- unlock mode shows the bar also when it is off
local function applyBar()
	barOn = HB.db.decurseBar and #plan > 0
	if barOn then
		if createBar() and header then
			layoutBar()
			place()   -- the layout in use may have changed (a view switch, layouts received)
			bar:Show()
			header:Show()  -- hidden when the bar was turned off
			if RegisterStateDriver then RegisterStateDriver(header, "visibility", "[group:raid] hide; show") end
			showPets(petsOn())
		end
	elseif bar then
		if header and UnregisterStateDriver then UnregisterStateDriver(header, "visibility") end
		if header then header:Hide() end
		showPets(false)
		bar:SetShown(previewing)
		place()
	end
end

-- The one way settings, spells and the team reach the frames: out of combat.
local function update()
	if InCombatLockdown() then pending = true return end
	plan, curable = dispelPlan()
	updateCurve()
	applyBar()
	applyAll()
	recolorAll()
end
HB.Test.UpdateDispels = update
HB.Test.DispelPending = function() return pending end

-- ---------------------------------------------------------------- unlock
local function unlockElement()
	return {
		title = "Decurse bar",
		frame = function() return bar or nil end,
		place = function(left, top)
			HB.layout.decursePos = { left, top }
			place()
		end,
		-- the square size goes back only in the Main layout, to the standard's
		reset = function()
			HB.Profiles.ResetLayout(HB.Profiles.LayoutKind() == "main" and { "decursePos", "decurseSize" } or { "decursePos" })
			update()
		end,
		keys = { "decursePos", "decurseSize" },
		apply = update,
		preview = function(on)
			previewing = on
			if bar and not InCombatLockdown() then bar:SetShown(on or barOn) end
		end,
	}
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if switching then return end   -- ProfileChanged updates it
		if key == "dispelRows" or key == "decurseBar" or key == "decurseVertical" or key == "decurseSize"
			or key == "decurseStopCast" or key == "decursePets" then update() end
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() if pending then update() end end)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", function()
		if InCombatLockdown() then checkAll() else update() end
	end)
	self:RegisterEvent("UNIT_NAME_UPDATE", function() if InCombatLockdown() then checkAll() else update() end end)
	self:RegisterEvent("SPELLS_CHANGED", update)
	-- a pet summoned, dismissed or swapped: the Felhunter's cure comes and goes with it,
	-- and a pet's button keeps its token while another pet takes it
	self:RegisterEvent("UNIT_PET", function(unit)
		if not HB.IsGroupUnit(unit) then return end
		if InCombatLockdown() then checkAll() end
		update()
	end)
	self:RegisterEvent("PET_BAR_UPDATE", update)
	self:RegisterEvent("LEARNED_SPELL_IN_TAB", update)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", update)
	self:RegisterCallback("ProfileChanged", update)
	self:RegisterCallback("TeamChanged", update)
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
HB.Test.DispelPlan = dispelPlan
