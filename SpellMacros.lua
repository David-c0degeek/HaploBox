-- Build ordinary character macros from the player's spellbook on demand.
local HB = HaploBox

local M = HB.NewModule("spellmacros", {
	title = "Spell macros from the spellbook",
	options = {
		follow = {
			{ "spellMacros", "action", "Open Spell Macros", run = function() HB.ToggleSpellMacros() end },
		},
	},
})

local modes = {
	{ label = "Assist leader", tag = "AL", click = "HaploBoxAssist",
		hint = "Enable assisted casting with /hb cast on for this follower." },
	{ label = "Cast at focus", tag = "F", cast = "[@focus,exists,nodead]",
		hint = "Set an enemy or friendly focus first. An absent or dead focus does nothing." },
	{ label = "Assist focus", tag = "AF", cast = "[@focustarget,harm,nodead]",
		hint = "Cast at the living enemy your focus is targeting." },
	{ label = "Heal tank", tag = "HT", click = "HaploBoxHealTank",
		hint = "Cast on the one HaploBox party member marked Tank, else as a normal cast. Hold Shift to cast on yourself." },
	{ label = "Heal leader", tag = "HL", click = "HaploBoxHelp",
		hint = "Enable assisted casting with /hb cast on. Hold Shift to cast on yourself." },
}

local function learnedSpells()
	local spells, seen = {}, {}
	local function add(name, icon)
		if HB.secret(name) or type(name) ~= "string" or name == "" or seen[name] then return end
		seen[name] = true
		spells[#spells + 1] = { name = name, icon = not HB.secret(icon) and icon or nil }
	end
	local book = C_SpellBook
	if book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo then
		local bank = Enum.SpellBookSpellBank.Player
		for i = 1, book.GetNumSpellBookSkillLines() do
			local line = book.GetSpellBookSkillLineInfo(i)
			if line and not line.shouldHide and not line.isOffSpec then
				for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
					local info = book.GetSpellBookItemInfo(slot, bank)
					if info and info.itemType == Enum.SpellBookItemType.Spell and not info.isPassive and not info.isOffSpec then
						add(info.name, info.iconID)
					end
				end
			end
		end
	elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo and GetSpellBookItemName then
		local bank = BOOKTYPE_SPELL or "spell"
		for i = 1, GetNumSpellTabs() do
			local _, _, offset, count, _, offSpec = GetSpellTabInfo(i)
			if not offSpec or offSpec == 0 then
				for slot = offset + 1, offset + count do
					if GetSpellBookItemInfo(slot, bank) == "SPELL" and not (IsPassiveSpell and IsPassiveSpell(slot, bank)) then
						add(GetSpellBookItemName(slot, bank), GetSpellBookItemTexture and GetSpellBookItemTexture(slot, bank))
					end
				end
			end
		end
	end
	table.sort(spells, function(a, b) return a.name:lower() < b.name:lower() end)
	return spells
end
local function macroBody(mode, name)
	if name:find("[%c;%[%]/|\\]") then return nil end
	local command
	if mode.click then
		local arg = name:gsub(" ", "_")
		if #arg > 60 or name:find("_", 1, true) or arg:match("^%a+Button%d*$") or arg:match("^Button%d+$") then return nil end
		command = "/click " .. mode.click .. " " .. arg
	else
		command = "/cast " .. mode.cast .. " " .. name
	end
	local body = "#showtooltip " .. name .. "\n" .. command
	return #body <= 255 and body or nil
end

-- Macro names have a 16-byte limit in older clients. Keep UTF-8 characters whole.
local function trimName(name, limit)
	while name:byte(limit + 1) and name:byte(limit + 1) >= 128 and name:byte(limit + 1) < 192 do
		limit = limit - 1
	end
	return (name:sub(1, limit):gsub("%s+$", ""))
end

-- Modes that /click a HaploBox cast button need the "cast" module; the focus modes
-- work without it.
local CAST_OFF = "Assist leader, Heal tank and Heal leader need assisted casting, which is switched off."
-- The cast module running now, not the choice saved for the next /reload: only a
-- running module has made its buttons.
local function castRunning()
	local m = HB.GetModule("cast")
	return m and m.enabled and true or false
end
local function available(choice) return not choice.click or castRunning() end

local function pickMacro(mode, spell)
	if not available(mode) then return nil, CAST_OFF end
	if InCombatLockdown() then return nil, "Drag spell macros out of combat." end
	if not (GetNumMacros and GetMacroInfo and CreateMacro and PickupMacro and GetCursorInfo) then
		return nil, "Macro creation is unavailable on this client."
	end
	if GetCursorInfo() then return nil, "Clear your cursor before dragging a spell macro." end
	local body = macroBody(mode, spell.name)
	if not body then return nil, "This spell name can't be used with " .. mode.label .. "." end
	local toon = UnitGUID("player")
	if HB.secret(toon) or not toon then return nil, "Character data isn't ready. Try again in a moment." end

	HB.db.spellMacros = HB.db.spellMacros or {}
	local saved = HB.db.spellMacros[toon] or {}
	HB.db.spellMacros[toon] = saved
	local key = mode.tag .. ":" .. spell.name
	local accountCount, characterCount = GetNumMacros()
	local limits = Constants and Constants.MacroConsts
	local accountMax = (limits and limits.MAX_ACCOUNT_MACROS) or MAX_ACCOUNT_MACROS or 120
	local characterMax = (limits and limits.MAX_CHARACTER_MACROS) or MAX_CHARACTER_MACROS
	local taken, index, exact, matches = {}, nil, nil, 0
	for i = 1, accountCount do
		local name = GetMacroInfo(i)
		if name then taken[name:lower()] = true end
	end
	for i = accountMax + 1, accountMax + characterCount do
		local name, _, text = GetMacroInfo(i)
		if name then
			taken[name:lower()] = true
			if name == saved[key] then
				matches = matches + 1
				index = i
				if text == body then exact = i end
			end
		end
	end
	if matches > 1 then index = exact end
	if not index then
		if characterMax and characterCount >= characterMax then
			return nil, "This character has no free macro slots."
		end
		for other, name in pairs(saved) do
			if other ~= key then taken[name:lower()] = true end
		end
		local label = "HB " .. mode.tag .. " " .. spell.name
		local name, n = saved[key] or trimName(label, 16), 1
		while taken[name:lower()] do
			n = n + 1
			local suffix = " " .. n
			name = trimName(label, 16 - #suffix) .. suffix
		end
		local ok, result = pcall(CreateMacro, name, spell.icon or 134400, body, true)
		if not ok or not result or result <= 0 then return nil, "WoW couldn't create the character macro." end
		index = result
		saved[key] = GetMacroInfo(index) or name
	end
	local ok = pcall(PickupMacro, index)
	if not ok or GetCursorInfo() ~= "macro" then
		return nil, "WoW couldn't pick up the macro. Try dragging again or open /macro."
	end
	return true
end

local window, rows, modesUI, filter, status, pageText, prev, nextPage
local spells, filtered, mode, page = {}, {}, modes[1], 1
local pageSize = 9

local function render()
	local pages = math.max(1, math.ceil(#filtered / pageSize))
	page = math.min(pages, math.max(1, page))
	pageText:SetText(("%d / %d"):format(page, pages))
	prev:SetEnabled(page > 1)
	nextPage:SetEnabled(page < pages)
	for i, row in ipairs(rows) do
		local spell = filtered[(page - 1) * pageSize + i]
		row.spell = spell
		row:SetShown(spell ~= nil)
		if spell then
			row.icon:SetTexture(spell.icon or 134400)
			row.label:SetText(spell.name)
		end
	end
	local hint = mode.hint
	if mode == modes[1] and HB.AssistCastOn() then
		hint = "Cast at the leader's target while assisting. Otherwise, cast normally."
	end
	status:SetText(#filtered > 0 and hint or "No matching learned spells.")
end

local function applyFilter()
	local query = (filter:GetText() or ""):lower()
	filtered = {}
	for _, spell in ipairs(spells) do
		if spell.name:lower():find(query, 1, true) then filtered[#filtered + 1] = spell end
	end
	page = 1
	render()
end

local function panelButton(parent, label, width, x, y)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 23)
	button:SetPoint("TOPLEFT", x, y)
	button:SetText(label)
	return button
end

local function createWindow()
	local f = CreateFrame("Frame", "HaploBoxSpellMacros", UIParent)
	f:SetSize(564, 455)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	local background = f:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.10, 0.11, 0.13, 0.97)
	local title = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormal")
	title:SetPoint("TOPLEFT", 17, -11)
	title:SetText("HaploBox Spell Macros")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT")
	close:SetScript("OnClick", function() f:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, f:GetName()) end

	modesUI = {}
	for i, choice in ipairs(modes) do
		local button = panelButton(f, choice.label, 104, 16 + (i - 1) * 107, -34)
		button:SetScript("OnClick", function()
			mode = choice
			for other, control in pairs(modesUI) do control:SetEnabled(other ~= mode and available(other)) end
			render()
		end)
		modesUI[choice] = button
		button:SetEnabled(choice ~= mode and available(choice))
	end
	if not castRunning() then
		local why = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
		why:SetPoint("TOPLEFT", 17, -60)
		why:SetText("|cff999999" .. CAST_OFF .. "|r")
	end

	local searchLabel = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	searchLabel:SetPoint("TOPLEFT", 17, -71)
	searchLabel:SetText("Search")
	filter = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	filter:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
	filter:SetSize(230, 22)
	filter:SetAutoFocus(false)
	filter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	filter:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local instruction = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	instruction:SetPoint("TOPRIGHT", -17, -71)
	instruction:SetText("Drag a spell to your action bar")

	rows = {}
	for i = 1, pageSize do
		local row = CreateFrame("Button", nil, f)
		row:SetSize(528, 30)
		row:SetPoint("TOPLEFT", 17, -94 - (i - 1) * 31)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(24, 24)
		row.icon:SetPoint("LEFT", 4, 0)
		row.label = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		row.label:SetPoint("LEFT", row.icon, "RIGHT", 9, 0)
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnDragStart", function(self)
			if not self.spell then return end
			local _, err = pickMacro(mode, self.spell)
			if err then status:SetText(err) else status:SetText("Drop the macro onto an action bar slot.") end
		end)
		rows[i] = row
	end

	pageText = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	pageText:SetPoint("TOP", 0, -384)
	prev = panelButton(f, "Previous", 83, 150, -375)
	nextPage = panelButton(f, "Next", 83, 331, -375)
	prev:SetScript("OnClick", function() page = page - 1 render() end)
	nextPage:SetScript("OnClick", function() page = page + 1 render() end)
	status = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	status:SetPoint("TOPLEFT", 17, -413)
	status:SetWidth(530)
	status:SetJustifyH("LEFT")
	filter:SetScript("OnTextChanged", applyFilter)
	f:RegisterEvent("SPELLS_CHANGED")
	pcall(f.RegisterEvent, f, "LEARNED_SPELL_IN_TAB")
	f:SetScript("OnEvent", function(self)
		if self:IsShown() then spells = learnedSpells() applyFilter() end
	end)
	f:EnableMouseWheel(true)
	local function scroll(_, delta) page = page - delta render() end
	f:SetScript("OnMouseWheel", scroll)
	for _, row in ipairs(rows) do
		row:EnableMouseWheel(true)
		row:SetScript("OnMouseWheel", scroll)
	end
	return f
end

function HB.ToggleSpellMacros()
	if not M.enabled then HB.print("spell macros are switched off") return end
	if window and window:IsShown() then window:Hide() return end
	if not available(mode) then
		for _, choice in ipairs(modes) do if available(choice) then mode = choice break end end
	end
	window = window or createWindow()
	spells = learnedSpells()
	applyFilter()
	window:Show()
end

-- The modern spellbook loads on demand. Parent the tab to its spellbook page
-- so switching to talents hides it along with the page.
local function attachSpellbookTab()
	local modern = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame
	local book = modern or SpellBookFrame
	if not book then return false end
	if HaploBoxSpellbookTab then return true end

	local tab = CreateFrame("Button", "HaploBoxSpellbookTab", book)
	tab:SetSize(32, 32)
	tab:SetNormalTexture("Interface\\Icons\\Ability_Hunter_BeastCall")
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local edge = tab:CreateTexture(nil, "BACKGROUND")
	edge:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	edge:SetSize(64, 64)
	edge:SetPoint("TOPLEFT", -3, 11)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("HaploBox Spell Macros")
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	tab:SetScript("OnClick", function()
		GameTooltip:Hide()
		HB.ToggleSpellMacros()
		if not InCombatLockdown() and window:IsShown() then HideUIPanel(modern and PlayerSpellsFrame or book) end
	end)

	-- Leave the first addon position available for Clique.
	if modern then
		tab:SetPoint("LEFT", PlayerSpellsFrame, "TOPRIGHT", 0, -174)
	else
		local function anchor()
			local last = GetNumSpellTabs and _G["SpellBookSkillLineTab" .. GetNumSpellTabs()]
			tab:ClearAllPoints()
			if last then
				tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -64)
			else
				tab:SetPoint("LEFT", book, "TOPRIGHT", 0, -174)
			end
		end
		book:HookScript("OnShow", anchor)
		tab:RegisterEvent("SPELLS_CHANGED")
		tab:SetScript("OnEvent", function()
			if book:IsShown() then anchor() end
		end)
		anchor()
	end
	return true
end

function M:OnEnable()
	self:RegisterSlash("macros", HB.ToggleSpellMacros, "- drag spell macros for this character to the action bar")
	local attached = attachSpellbookTab()
	local function retry(name)
		if attached then return end
		if name and name ~= "Blizzard_PlayerSpells" and name ~= "Blizzard_UIPanels_Game" then return end
		attached = attachSpellbookTab()
	end
	self:RegisterEvent("PLAYER_LOGIN", function() retry() end)
	self:RegisterEvent("ADDON_LOADED", retry)
end
