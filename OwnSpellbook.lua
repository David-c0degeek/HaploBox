-- Own windows: the spellbook as HaploBox's window, in place of the game's (PlayerSpellsFrame
-- on its spellbook page; the talents page stays the game's). One tab per skill line and one
-- for the pet, the game's filters (the same settings as its book), a search over every tab,
-- and click to cast through secure buttons (HB.SecureLayer): in combat a spell shown when
-- combat started casts, and nothing else changes until it ends.
local HB = HaploBox
local S = HB.Style

local W, H = 640, 548
local COLS, ROWS = 2, 8
local PER = COLS * ROWS
local ITEM_H = 54
local TOP = -64

local win, layer, grid, search, pageText, prevButton, nextButton
local filters = {}    -- the filter switches
local tabButtons = {}
local rows = {}
local tabs = {}       -- { name, icon, bank, offset, count, pet }
local state = { tab = 1, page = 1, query = "" }
-- HaploBox parts that own the page for a while: a page of ours over the rows (page) hides
-- them, click-cast binding mode (bind) keeps them; while either holds, no row casts
local holds = { page = false, bind = false }
local listeners = { refill = {}, navigate = {}, show = {}, hide = {} }
local function tell(kind) for _, fn in ipairs(listeners[kind]) do fn() end end

-- blizzard: own-spellbook
local function bank(pet) return pet and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player end

-- the pet's book is shown (the game's own test for its Pet tab)
-- blizzard: own-spellbook
local function petBook()
	local n = C_SpellBook.HasPetSpells()
	return n ~= nil and n > 0 and PetHasSpellbook() and n or nil
end

-- the game's tabs: each skill line it shows, then the pet's book
-- blizzard: own-spellbook
local function collectTabs()
	local out = {}
	for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local l = C_SpellBook.GetSpellBookSkillLineInfo(i)
		if l and not l.shouldHide then
			out[#out + 1] = { name = l.name, icon = l.iconID, bank = bank(false), offset = l.itemIndexOffset, count = l.numSpellBookItems }
		end
	end
	local n = petBook()
	if n then out[#out + 1] = { name = PET, icon = GetPetIcon(), bank = bank(true), offset = 0, count = n, pet = true } end
	return out
end

-- the game's filters (its book's settings menu), read from the same settings
-- blizzard: own-spellbook
local FILTERS = {
	{ key = "passives", cvar = "spellBookHidePassives", label = SPELLBOOK_FILTER_PASSIVES },
	{ key = "ranks", cvar = "ShowAllSpellRanks", label = SHOW_ALL_SPELL_RANKS, classes = { ROGUE = false, WARRIOR = false } },
	{ key = "flyouts", cvar = "spellBookHideFlyouts", label = SPELLBOOK_USE_FLYOUTS, inverted = true },
}

-- shown under the filters (Blizzard_SpellBookFrame's own rules; a search shows every rank)
-- blizzard: own-spellbook
local function shows(slot, b, info, searching)
	local T = Enum.SpellBookItemType
	if not searching and HB.CVarBool("spellBookHidePassives") and C_SpellBook.IsSpellBookItemPassive(slot, b) then return false end
	if not searching and not HB.CVarBool("ShowAllSpellRanks") and C_SpellBook.IsSpellBookItemLowRank(slot, b) then return false end
	local flyouts = not HB.CVarBool("spellBookHideFlyouts")
	if info.itemType == T.Flyout then return flyouts end
	if flyouts and C_SpellBook.IsSpellBookItemLooseFlyoutMember(slot, b) then return false end
	return true
end

local function matches(slot, b, info, q)
	local function has(s) return type(s) == "string" and s:lower():find(q, 1, true) ~= nil end
	return has(info.name) or has(info.subName) or has(C_SpellBook.GetSpellBookItemDescription(slot, b))   -- blizzard: own-spellbook
end

-- the shown tab's items, or every tab's that match the search
-- blizzard: own-spellbook
local function collect()
	local list = {}
	local function add(t)
		for slot = t.offset + 1, t.offset + t.count do
			local info = C_SpellBook.GetSpellBookItemInfo(slot, t.bank)
			local searching = state.query ~= ""
			if info and shows(slot, t.bank, info, searching) and (not searching or matches(slot, t.bank, info, state.query)) then
				list[#list + 1] = { slot = slot, bank = t.bank, info = info }
			end
		end
	end
	if state.query ~= "" then
		for _, t in ipairs(tabs) do add(t) end
	elseif tabs[state.tab] then
		add(tabs[state.tab])
	end
	return list
end

-- what a click on the item does, as the game's book: cast (this exact rank), a pet spell's
-- autocast on the right button, a flyout opens; passive, future and off-spec spells none.
-- Shift and Ctrl clicks link or pick up (the row's PostClick); Alt casts on yourself.
-- blizzard: own-spellbook
local function attrsOf(it)
	local i, T = it.info, Enum.SpellBookItemType
	if i.isPassive or i.isOffSpec then return nil end
	local a
	if i.itemType == T.Spell and i.spellID then
		a = { type = "spell", spell = i.spellID }
	elseif i.itemType == T.PetAction and i.spellID then
		a = { type = "spell", spell = i.spellID, type2 = "macro", macrotext2 = "/petautocasttoggle " .. i.name }
	elseif i.itemType == T.Flyout then
		a = { type = "flyout", spell = i.actionID }
	else
		return nil
	end
	a.checkselfcast = true
	a["shift-type1"], a["ctrl-type1"] = "none", "none"
	return a
end

-- the item's cooldown and its pet autocast mark (these change in combat too)
-- blizzard: own-spellbook
local function paintState(row)
	local it = row.item
	if not it then return end
	local ok, d = pcall(C_SpellBook.GetSpellBookItemCooldownDuration, it.slot, it.bank)
	if ok and d and row.cooldown.SetCooldownFromDurationObject then
		pcall(row.cooldown.SetCooldownFromDurationObject, row.cooldown, d, true)
	else
		row.cooldown:Clear()
	end
	local allowed, enabled = C_SpellBook.GetSpellBookItemAutoCast(it.slot, it.bank)
	row.auto:SetShown(allowed and true or false)
	if enabled then row.auto:SetColorTexture(S.Color("accent")) else row.auto:SetColorTexture(S.Color("unknown")) end
end

-- the item as the game shows it: name, rank or "Passive", the level it comes at (or
-- "Trainable" once it can be learned), unlearned ones faded
-- blizzard: own-spellbook
local function paintItem(row, it)
	local i = it.info
	local unlearned = i.isOffSpec or i.itemType == Enum.SpellBookItemType.FutureSpell
	row.icon:SetTexture(C_SpellBook.GetSpellBookItemTexture(it.slot, it.bank) or i.iconID)
	row.icon:SetDesaturated(unlearned)
	row.icon:SetAlpha(unlearned and 0.6 or 1)
	row.name:SetText(i.name or "")
	local sub = i.subName or ""
	if sub == "" and i.isPassive then sub = SPELL_PASSIVE end
	row.sub:SetText(sub)
	local level = ""
	if i.itemType == Enum.SpellBookItemType.FutureSpell then
		local at = C_SpellBook.GetSpellBookItemLevelLearned(it.slot, it.bank)
		if at and at > UnitLevel("player") then level = SPELLBOOK_AVAILABLE_AT:format(at)
		elseif not i.isOffSpec then level = SPELLBOOK_TRAINABLE end
	end
	row.level:SetText(level)
	row.name:SetAlpha(unlearned and 0.6 or 1)
	row.sub:SetAlpha(unlearned and 0.6 or 1)
	-- what the game's item frames carry, read by click-cast binding mode
	row.spellBookItemInfo, row.isUnlearned, row.isOffSpec = i, unlearned, i.isOffSpec
	paintState(row)
end

local function paintTabs()
	for k, b in ipairs(tabButtons) do
		local t = tabs[k]
		b:SetShown(t ~= nil)
		if t then
			b.icon:SetTexture(t.icon)
			b:SetAlpha((k == state.tab and state.query == "") and 1 or 0.55)
		end
	end
end

-- the page of the shown tab or search, and its buttons
local function fill()
	local list = collect()
	local pages = math.max(1, math.ceil(#list / PER))
	state.page = math.min(state.page, pages)
	grid:SetShown(not holds.page)
	local held = holds.page or holds.bind
	for k, row in ipairs(rows) do
		local it = list[(state.page - 1) * PER + k]
		row.item = it
		if it then
			paintItem(row, it)
			row:Show()
			local a = not held and attrsOf(it)
			if a then layer:Set(row, a, grid) else layer:Clear(row) end
		else
			row.spellBookItemInfo = nil
			row:Hide()
			layer:Clear(row)
		end
	end
	pageText:SetFormattedText(PAGE_NUMBER, state.page)   -- blizzard: own-spellbook
	prevButton:SetEnabled(state.page > 1)
	nextButton:SetEnabled(state.page < pages)
	paintTabs()
	for _, f in ipairs(filters) do f:SetChecked((f.def.inverted or false) ~= (HB.CVarBool(f.def.cvar) or false)) end
	layer:Dirty()
	tell("refill")
end

-- the book again from the game's data; in combat it waits (the page stays as it was)
local function refresh()
	if not win then return end
	if layer:Locked() then HB.AfterCombat("ownSpellbook", refresh) return end
	tabs = collectTabs()
	if not tabs[state.tab] then state.tab, state.page = 1, 1 end
	fill()
end

-- a change asked for by the player: not in combat
local function free()
	if not layer:Locked() then return true end
	HB.print("spellbook: the page stays as it is until combat ends")
	return false
end

local function turn(delta)
	if not free() then return end
	state.page = state.page + delta
	if state.page < 1 then state.page = 1 end
	tell("navigate")
	fill()
end

local function selectTab(k)
	state.tab, state.page, state.query = k, 1, ""
	search:SetText("")
	tell("navigate")
end

local function petTab()
	for k, t in ipairs(tabs) do if t.pet then return k end end
end

-- the row's own clicks: a link into chat (or the name and rank into the macro being
-- written), or the spell picked up, as the game's modified clicks
-- blizzard: own-spellbook
local function modifiedClick(self)
	local it = self.item
	if not it then return end
	if IsModifiedClick("CHATLINK") then
		if MacroFrameText and MacroFrameText:HasFocus() then
			if not it.info.isPassive then
				local sub = it.info.subName or ""
				MacroFrameText:Insert(sub ~= "" and (it.info.name .. "(" .. sub .. ")") or it.info.name)
			end
		else
			local link = C_SpellBook.GetSpellBookItemTradeSkillLink(it.slot, it.bank) or C_SpellBook.GetSpellBookItemLink(it.slot, it.bank)
			if link then ChatFrameUtil.InsertLink(link) end
		end
	elseif IsModifiedClick("PICKUPACTION") then
		C_SpellBook.PickupSpellBookItem(it.slot, it.bank)
	end
end

-- blizzard: own-spellbook
local function newRow(k)
	local r = CreateFrame("Button", nil, grid)
	local wide = (grid:GetWidth() - 8) / COLS
	r:SetSize(wide, ITEM_H - 4)
	r:SetPoint("TOPLEFT", grid, "TOPLEFT", ((k - 1) % COLS) * (wide + 8), -math.floor((k - 1) / COLS) * ITEM_H)
	r:RegisterForDrag("LeftButton")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(38, 38)
	r.icon:SetPoint("LEFT", 4, 0)
	r.auto = r:CreateTexture(nil, "BACKGROUND")
	r.auto:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2)
	r.auto:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
	r.cooldown = CreateFrame("Cooldown", nil, r, "CooldownFrameTemplate")
	r.cooldown:SetAllPoints(r.icon)
	r.cooldown:SetDrawEdge(false)
	r.cooldown:SetHideCountdownNumbers(true)
	r.name = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -2)
	r.name:SetPoint("RIGHT", -4, 0)
	r.name:SetJustifyH("LEFT")
	r.sub = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.sub:SetJustifyH("LEFT")
	r.level = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontDisableSmall")
	r.level:SetPoint("BOTTOMRIGHT", -4, 4)
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellBookItem(self.item.slot, self.item.bank)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnDragStart", function(self)
		if self.item then C_SpellBook.PickupSpellBookItem(self.item.slot, self.item.bank) end
	end)
	r:SetScript("PostClick", modifiedClick)
	return r
end

local function build(w)
	win, layer = w, w.layer
	search = HB.UI.Input(w, 180, SEARCH)   -- blizzard: own-spellbook
	search:SetPoint("TOPLEFT", 10, -32)
	search:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		if not free() then self:SetText(state.query) return end
		state.query, state.page = (self:GetText() or ""):lower():match("^%s*(.-)%s*$"), 1
		tell("navigate")
		fill()
	end)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local x = 200
	for _, def in ipairs(FILTERS) do
		local class = HB.MyClass()
		if not (def.classes and def.classes[class] == false) then
			local t = HB.UI.Toggle(w)
			t:SetPoint("TOPLEFT", x, -34)
			t.def = def
			local label = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
			label:SetPoint("LEFT", t, "RIGHT", 4, 0)
			label:SetText(def.label)
			t:SetScript("OnClick", function(self)
				if not free() then self:SetChecked(not self:GetChecked()) return end
				local on = self:GetChecked() and true or false
				if def.inverted then on = not on end
				C_CVar.SetCVar(def.cvar, on and "1" or "0")   -- blizzard: own-spellbook
				tell("navigate")
				fill()
			end)
			filters[#filters + 1] = t
			x = x + 140
		end
	end
	grid = CreateFrame("Frame", nil, w)
	grid:SetPoint("TOPLEFT", w, "TOPLEFT", 10, TOP)
	grid:SetSize(W - 64, ROWS * ITEM_H)
	grid:EnableMouseWheel(true)
	grid:SetScript("OnMouseWheel", function(_, delta) turn(-delta) end)
	for k = 1, PER do rows[k] = newRow(k) end
	for k = 1, 8 do
		local b = CreateFrame("Button", nil, w)
		b:SetSize(32, 32)
		b:SetPoint("TOPRIGHT", -8, TOP - (k - 1) * 38)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b:SetScript("OnClick", function()
			if not free() then return end
			selectTab(k)
			fill()
		end)
		b:SetScript("OnEnter", function(self)
			if not tabs[k] then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tabs[k].name)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tabButtons[k] = b
	end
	prevButton = HB.UI.Button(w, "<", 24, 20)
	prevButton:SetPoint("BOTTOMRIGHT", -86, 10)
	prevButton:SetScript("OnClick", function() turn(-1) end)
	nextButton = HB.UI.Button(w, ">", 24, 20)
	nextButton:SetPoint("BOTTOMRIGHT", -56, 10)
	nextButton:SetScript("OnClick", function() turn(1) end)
	pageText = w:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	pageText:SetPoint("RIGHT", prevButton, "LEFT", -8, 0)
	w:HookScript("OnShow", function() tell("show") end)
	w:HookScript("OnHide", function() tell("hide") end)
	-- ready before any combat: the first page and its buttons, while hidden
	tabs = collectTabs()
	fill()
end

-- The book other HaploBox parts sit on while it is in use (the spellbook pages and
-- click-cast binding mode; the game's book otherwise).
local OS = {}
HB.OwnSpellbook = OS
function OS.InUse() return win ~= nil and HB.OwnWindows.IsOn("spellbook") end
function OS.Window() return win end
function OS.Area() return grid end
function OS.Visible() return win ~= nil and win:IsShown() end
-- the rows shown on the page now (none while a page of ours covers them)
function OS.Rows()
	local out = {}
	if not (grid and grid:IsShown()) then return out end
	for _, r in ipairs(rows) do if r:IsShown() and r.item then out[#out + 1] = r end end
	return out
end
-- a part takes the page (on) or gives it back; taking it is refused in combat (its buttons
-- cannot change then); a hold given back in combat brings the buttons back after it
function OS.Hold(kind, on)
	if not win then return false end
	if layer:Locked() then
		if on then return false end
		holds[kind] = false
		HB.AfterCombat("ownSpellbook", refresh)
		return true
	end
	holds[kind] = on and true or false
	fill()
	return true
end
-- fn() after every refill of the page, on the player's own tab, page, search or filter
-- change, and when the window shows or hides
function OS.OnRefill(fn) table.insert(listeners.refill, fn) end
function OS.OnNavigate(fn) table.insert(listeners.navigate, fn) end
function OS.OnShow(fn) table.insert(listeners.show, fn) end
function OS.OnHide(fn) table.insert(listeners.hide, fn) end

function HB.Test.Spellbook()
	return { tabs = tabButtons, rows = rows, search = search, filters = filters, prev = prevButton, next = nextButton, grid = grid, page = pageText }
end

local function start(part)
	for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PET_BAR_UPDATE", "UNIT_PET", "UPDATE_SHAPESHIFT_FORM" }) do
		part:RegisterEvent(e, refresh)
	end
	part:RegisterEvent("SPELL_UPDATE_COOLDOWN", function()
		if not (win and win:IsShown()) then return end
		for _, row in ipairs(rows) do if row:IsShown() then paintState(row) end end
	end)
end

-- blizzard: own-spellbook
HB.OwnWindows.Register({
	id = "spellbook", kind = "panel", secure = true, settings = { "owSpellbook" },
	frame = "PlayerSpellsFrame", addon = "Blizzard_PlayerSpells",
	title = "Spellbook", name = "Spellbook", posKey = "owSpellbookPos", size = { W, H },
	loaded = function() return PlayerSpellsFrame ~= nil end,
	load = function()
		if not PlayerSpellsFrame then PlayerSpellsFrame_LoadUI() end
		return PlayerSpellsFrame ~= nil
	end,
	open = function() PlayerSpellsUtil.OpenToSpellBookTab() end,
	switches = "SetTab",
	-- the talents page stays the game's
	passes = function(f) return not f:IsFrameTabActive(PlayerSpellsUtil.FrameTabs.SpellBook) end,
	redirected = function(f)
		local pet = petTab()
		if pet and f.SpellBookFrame:IsCategoryActive(PlayerSpellsUtil.SpellBookCategories.Pet) then selectTab(pet) end
	end,
	bindings = { TOGGLESPELLBOOK = "spells", TOGGLEPETBOOK = "pet" },
	blocked = function(tab) return tab == "pet" and not petBook() end,   -- the game's refuses too
	openTab = function(tab)
		PlayerSpellsUtil.ToggleSpellBookFrame(tab == "pet" and PlayerSpellsUtil.SpellBookCategories.Pet or nil)
	end,
	tabOf = function() return (tabs[state.tab] and tabs[state.tab].pet and state.query == "") and "pet" or "spells" end,
	select = function(w, tab)   -- out of combat (the key's own handling)
		local pet = petTab()
		if tab == "pet" and pet then selectTab(pet)
		elseif tab == "spells" and (state.tab == pet or state.query ~= "") then selectTab(1) end
		if w:IsShown() then fill() end   -- shown already: no show to fill it
	end,
	start = start, build = build, refresh = refresh,
})
