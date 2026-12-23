-- Build ordinary character macros from the player's spellbook on demand.
local HB = HaploBox

local openPage
local M = HB.NewModule("spellmacros", {
	shortTitle = "Spell macros",
	home = "combat",
	title = "Spell macros from the spellbook",
	help = "Builds ordinary macros from your spellbook when you ask.",
	options = {
		follow = {
			-- the page sits on the spellbook, under the settings window: that one closes
			{ "spellMacros", "action", "Open Spell Macros", run = function()
				if openPage() and HaploBoxSettings then HaploBoxSettings:Hide() end
			end },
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

local rows, modesUI, filter, status, pageText, prev, nextPage, instruction
local spells, filtered, mode, page = {}, {}, modes[1], 1
local pageSize = 9
local book   -- the Spell Macros page on the spellbook (HB.SpellbookPages)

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

local function refreshModes()
	for choice, control in pairs(modesUI) do control:SetEnabled(choice ~= mode and available(choice)) end
end

-- the controls follow the page's width: the compact spellbook is narrower than the full one
local WIDE = 528
local function layout(content)
	local width = content:GetWidth()
	if type(width) ~= "number" or width <= 0 then width = WIDE end
	local gap = 3
	local each = math.floor((width - gap * (#modes - 1)) / #modes)
	for i, choice in ipairs(modes) do
		local button = modesUI[choice]
		button:SetWidth(each)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", (i - 1) * (each + gap), 0)
	end
	for _, row in ipairs(rows) do row:SetWidth(width) end
	status:SetWidth(width)
	prev:ClearAllPoints()
	prev:SetPoint("TOP", -width / 4, -341)
	nextPage:ClearAllPoints()
	nextPage:SetPoint("TOP", width / 4, -341)
end

-- the page's content, built on its first opening
local function fill(f)
	local c = f.content
	modesUI = {}
	for _, choice in ipairs(modes) do
		local button = HB.UI.Button(c, choice.label, 104)
		button:SetHitRectInsets(0, 0, 0, -1)   -- the row under it still takes the click
		button:SetScript("OnClick", function()
			mode = choice
			refreshModes()
			render()
		end)
		modesUI[choice] = button
	end
	if not castRunning() then
		local why = c:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
		why:SetPoint("TOPLEFT", 1, -26)
		why:SetTextColor(HB.Style.Color("textDim"))
		why:SetText(CAST_OFF)
	end

	local searchLabel = c:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	searchLabel:SetPoint("TOPLEFT", 1, -37)
	searchLabel:SetText("Search")
	filter = HB.UI.Input(c, 230)
	filter:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
	filter:SetSize(230, 22)
	filter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	filter:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	instruction = c:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	instruction:SetPoint("TOPRIGHT", -1, -37)
	instruction:SetText("Drag a spell to your action bar")

	rows = {}
	for i = 1, pageSize do
		local row = CreateFrame("Button", nil, c)
		row:SetSize(WIDE, 30)
		row:SetPoint("TOPLEFT", 1, -60 - (i - 1) * 31)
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

	pageText = c:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	pageText:SetPoint("TOP", 0, -350)
	prev = HB.UI.Button(c, "Previous", 83)
	nextPage = HB.UI.Button(c, "Next", 83)
	for _, b in ipairs({ prev, nextPage }) do b:SetHitRectInsets(0, 0, 0, -1) end   -- the row under them still takes the click
	prev:SetScript("OnClick", function() page = page - 1 render() end)
	nextPage:SetScript("OnClick", function() page = page + 1 render() end)
	status = c:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	status:SetPoint("TOPLEFT", 1, -379)
	status:SetJustifyH("LEFT")
	-- hooked, so the kit input keeps its own paint on a text change
	filter:HookScript("OnTextChanged", applyFilter)
	f:RegisterEvent("SPELLS_CHANGED")
	pcall(f.RegisterEvent, f, "LEARNED_SPELL_IN_TAB")
	f:SetScript("OnEvent", function(self)
		if self:IsShown() then spells = learnedSpells() applyFilter() end
	end)
	c:EnableMouseWheel(true)
	local function scroll(_, delta) page = page - delta render() end
	c:SetScript("OnMouseWheel", scroll)
	for _, row in ipairs(rows) do
		row:EnableMouseWheel(true)
		row:SetScript("OnMouseWheel", scroll)
	end
end

local function draw(f)
	if not available(mode) then
		for _, choice in ipairs(modes) do if available(choice) then mode = choice break end end
	end
	refreshModes()
	layout(f.content)
	spells = learnedSpells()
	applyFilter()
end

book = HB.SpellbookPages.Add({
	name = "SpellMacros", title = "HaploBox Spell Macros", tooltip = "HaploBox Spell Macros", offset = -174,
	icon = "Interface\\Icons\\Ability_Hunter_BeastCall",
	shown = function() return M.enabled end,
	fill = fill, draw = draw,
})

-- Opens the spellbook on the Spell Macros page; true when the page shows.
function openPage()
	if not M.enabled then HB.print("spell macros are switched off") return false end
	-- the spellbook loads on demand: load it the way the game does, then open it
	if not PlayerSpellsFrame and PlayerSpellsFrame_LoadUI then pcall(PlayerSpellsFrame_LoadUI) end
	if not HB.SpellbookPages.BookVisible() and PlayerSpellsUtil and PlayerSpellsUtil.OpenToSpellBookTab then
		pcall(PlayerSpellsUtil.OpenToSpellBookTab)
	end
	if not HB.SpellbookPages.BookVisible() then HB.print("open your spellbook first") return false end
	return book.Attach() and book.Open() or false
end

-- Opens the spellbook on the Spell Macros page, or closes the page when it is open.
function HB.ToggleSpellMacros()
	if M.enabled and HB.SpellbookPages.BookVisible() and book.IsOpen() then book.Toggle() return end
	openPage()
end

function M:OnEnable()
	self:RegisterSlash("macros", HB.ToggleSpellMacros, "- drag spell macros for this character to the action bar")
	book.Attach()
	self:RegisterEvent("PLAYER_LOGIN", function() book.Attach() end)
	self:RegisterEvent("ADDON_LOADED", function(name)
		if name == "Blizzard_PlayerSpells" then book.Attach() end
	end)
end
