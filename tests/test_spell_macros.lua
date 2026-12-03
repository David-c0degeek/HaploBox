-- Drive the actual slash command, targeting buttons and spell row drag handlers.
local function openPicker()
	local frames = {}
	local createFrame = CreateFrame
	function CreateFrame(kind, name, parent, template)
		local frame = createFrame(kind, name, parent, template)
		if parent == HaploBoxSpellMacros and parent then frames[#frames + 1] = frame end
		return frame
	end
	SlashCmdList.HAPLOBOX("macros")
	local function find(text)
		for _, frame in ipairs(frames) do
			if frame:GetText() == text or (frame.label and frame.label:GetText() == text and frame:IsShown()) then return frame end
		end
	end
	return find, frames
end

local function modernBook()
	Enum.SpellBookSpellBank = { Player = 0 }
	Enum.SpellBookItemType = { Spell = 1, FutureSpell = 2 }
	local items = {
		{ name = "Fireball", iconID = 133, itemType = 1 },
		{ name = "Flash Heal", iconID = 134, itemType = 1 },
		{ name = "Polymorph", iconID = 135, itemType = 1 },
		{ name = "Polymorph", iconID = 135, itemType = 1 },
		{ name = "Passive", itemType = 1, isPassive = true },
		{ name = "Future", itemType = 2 },
		{ name = "Off Spec", itemType = 1, isOffSpec = true },
	}
	C_SpellBook = {
		GetNumSpellBookSkillLines = function() return 1 end,
		GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #items } end,
		GetSpellBookItemInfo = function(slot, bank) eq(bank, 0) return items[slot] end,
	}
end

local function macroAPI()
	local account, character, cursor = {}, {}, nil
	Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 3 } }
	function GetNumMacros() return #account, #character end
	function GetMacroInfo(i)
		local macro = i > 120 and character[i - 120] or account[i]
		if macro then return unpack(macro) end
	end
	function CreateMacro(name, icon, body, perCharacter)
		eq(perCharacter, true, "creates a character macro")
		character[#character + 1] = { name, icon, body }
		table.sort(character, function(a, b) return a[1] < b[1] end)
		for i, macro in ipairs(character) do if macro[1] == name then return 120 + i end end
	end
	function PickupMacro(i) cursor = { "macro", i } end
	function GetCursorInfo() if cursor then return unpack(cursor) end end
	local function clear() cursor = nil end
	return account, character, clear
end

local function selectMode(find, mode)
	local button = assert(find(mode))
	button.scripts.OnClick(button)
end

local function drag(find, spell)
	local row = assert(find(spell))
	row.scripts.OnDragStart(row)
end

test("spell picker lists learned active spells and generates all targeting modes", function()
	login({}, {})
	modernBook()
	local _, character, clear = macroAPI()
	local find, frames = openPicker()
	eq(#character, 0, "opening creates no macros")
	for _, unavailable in ipairs({ "Passive", "Future", "Off Spec" }) do eq(find(unavailable), nil) end
	local shown = 0
	for _, frame in ipairs(frames) do if frame.icon and frame.label and frame:IsShown() then shown = shown + 1 end end
	eq(shown, 3, "ranks with the same base name appear once")
	local cases = {
		{ "Assist leader", "Fireball", "/click HaploBoxAssist Fireball" },
		{ "Cast at focus", "Polymorph", "/cast [@focus,exists,nodead] Polymorph" },
		{ "Assist focus", "Polymorph", "/cast [@focustarget,harm,nodead] Polymorph" },
		{ "Heal tank", "Flash Heal", "/click HaploBoxHealTank Flash_Heal" },
		{ "Heal leader", "Flash Heal", "/click HaploBoxHelp Flash_Heal" },
	}
	Constants.MacroConsts.MAX_CHARACTER_MACROS = #cases
	for _, case in ipairs(cases) do
		selectMode(find, case[1])
		drag(find, case[2])
		local kind, index = GetCursorInfo()
		eq(kind, "macro")
		local _, _, body = GetMacroInfo(index)
		eq(body, "#showtooltip " .. case[2] .. "\n" .. case[3])
		clear()
	end
end)

test("macro creation handles collisions, edited bodies, reordered indices and pickup retries", function()
	login({}, {})
	modernBook()
	local account, character, clear = macroAPI()
	account[1] = { "HB AL Fireball", 123, "/say existing" }
	local find = openPicker()
	local pickup = PickupMacro
	PickupMacro = function() end
	drag(find, "Fireball")
	eq(character[1][1], "HB AL Fireball 2")
	character[1][3] = "/cast Fireball"
	table.insert(character, 1, { "another macro", 123, "/say another" })
	PickupMacro = pickup
	drag(find, "Fireball")
	local _, index = GetCursorInfo()
	eq(index, 122, "reads the current index")
	eq(#character, 2, "no duplicate")
	eq(character[2][3], "/cast Fireball", "keeps user edits")
	eq(account[1][3], "/say existing")
	drag(find, "Flash Heal")
	eq(#character, 2, "occupied cursor")
	clear()
	W.combat = true
	drag(find, "Flash Heal")
	eq(#character, 2, "combat")
	W.combat = false
	Constants.MacroConsts.MAX_CHARACTER_MACROS = 2
	drag(find, "Flash Heal")
	eq(#character, 2, "full")
end)

test("legacy player spellbook uses localized names without rank suffixes", function()
	login({}, {})
	macroAPI()
	GetNumSpellTabs = function() return 1 end
	GetSpellTabInfo = function() return "Fire", 1, 0, 1 end
	GetSpellBookItemInfo = function() return "SPELL" end
	GetSpellBookItemName = function() return "Éclair de givre", "Rang 1" end
	GetSpellBookItemTexture = function() return "icon" end
	local find = openPicker()
	drag(find, "Éclair de givre")
	local _, index = GetCursorInfo()
	local name, icon, body = GetMacroInfo(index)
	eq(name, "HB AL Éclair de")
	eq(icon, "icon")
	eq(body, "#showtooltip Éclair de givre\n/click HaploBoxAssist Éclair_de_givre")
end)

test("the modern spellbook tab attaches on demand and opens the same macro picker", function()
	login({}, {})
	modernBook()
	eq(HaploBoxSpellbookTab, nil)
	PlayerSpellsFrame = CreateFrame("Frame")
	PlayerSpellsFrame.SpellBookFrame = CreateFrame("Frame", nil, PlayerSpellsFrame)
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	local tab = assert(HaploBoxSpellbookTab)
	eq(tab:GetParent(), PlayerSpellsFrame.SpellBookFrame)
	eq(tab.point[2], PlayerSpellsFrame)
	eq(tab.point[5], -174, "below Clique's slot")
	local closed
	HideUIPanel = function(frame) closed = frame end
	tab.scripts.OnClick(tab)
	eq(HaploBoxSpellMacros:IsShown(), true)
	eq(closed, PlayerSpellsFrame)
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(HaploBoxSpellbookTab, tab, "one button")
	SlashCmdList.HAPLOBOX("macros")
	eq(HaploBoxSpellMacros:IsShown(), false, "slash command opens and closes the same window")
end)

test("the legacy tab follows the last native skill line and leaves room for Clique", function()
	SpellBookFrame = CreateFrame("Frame")
	local lastTab = CreateFrame("Button", "SpellBookSkillLineTab2", SpellBookFrame)
	GetNumSpellTabs = function() return 2 end
	login({}, {})
	local tab = assert(HaploBoxSpellbookTab)
	eq(tab:GetParent(), SpellBookFrame)
	eq(tab.point[2], lastTab)
	eq(tab.point[5], -64)
	local newLastTab = CreateFrame("Button", "SpellBookSkillLineTab3", SpellBookFrame)
	GetNumSpellTabs = function() return 3 end
	fire("SPELLS_CHANGED")
	eq(tab.point[2], newLastTab)
end)

test("with assisted casting off the picker offers only the focus modes", function()
	login({ modules = { cast = false } }, {})
	modernBook()
	local _, character, clear = macroAPI()
	local find = openPicker()
	eq(find("Assist leader"):IsEnabled(), false, "Assist leader is greyed out")
	eq(find("Heal tank"):IsEnabled(), false, "Heal tank is greyed out")
	eq(find("Heal leader"):IsEnabled(), false, "Heal leader is greyed out")
	eq(find("Assist focus"):IsEnabled(), true, "another focus mode can be picked")
	drag(find, "Polymorph")  -- the window opens on the first mode that works
	local _, index = GetCursorInfo()
	local _, _, body = GetMacroInfo(index)
	eq(body, "#showtooltip Polymorph\n/cast [@focus,exists,nodead] Polymorph", "a focus macro")
	clear()
	selectMode(find, "Assist leader")  -- even if the click gets through
	drag(find, "Fireball")
	eq(GetCursorInfo(), nil, "no assisted macro")
	eq(#character, 1, "nothing new created")
end)

test("switching assisted casting takes a /reload before the picker follows it", function()
	login({ modules = { cast = false } }, {})
	modernBook()
	local _, character = macroAPI()
	HB.SetModuleOn("cast", true)  -- saved for the next load; no buttons yet
	local find = openPicker()
	eq(find("Heal tank"):IsEnabled(), false, "still greyed out before /reload")
	selectMode(find, "Assist leader")
	drag(find, "Fireball")
	eq(#character, 0, "no assisted macro before /reload")
end)

test("switching assisted casting off keeps its modes until the /reload", function()
	login({}, {})
	modernBook()
	macroAPI()
	HB.SetModuleOn("cast", false)  -- the buttons stay until the next load
	local find = openPicker()
	selectMode(find, "Cast at focus")
	eq(find("Assist leader"):IsEnabled(), true, "the buttons still work until /reload")
end)

test("the picker window uses the HaploBox look: kit buttons dim when disabled, the search box still filters", function()
	login({ modules = { cast = false } }, {})
	modernBook()
	macroAPI()
	local boxes = {}
	local createFrame = CreateFrame
	function CreateFrame(kind, name, parent, template)
		local frame = createFrame(kind, name, parent, template)
		if kind == "EditBox" then boxes[#boxes + 1] = frame end
		return frame
	end
	local find = openPicker()
	CreateFrame = createFrame
	local off, focus, cast = find("Assist leader"), find("Assist focus"), find("Cast at focus")
	assert(off.Paint and off.label, "a kit button")
	eq(off.alpha, 0.45, "a mode that cannot be used is dimmed")
	eq(focus.alpha, 1, "a usable mode is not")
	selectMode(find, "Assist focus")
	eq(focus:IsEnabled(), false, "the picked mode is greyed out")
	eq(focus.alpha, 0.45, "and dimmed at once")
	selectMode(find, "Cast at focus")
	eq(focus:IsEnabled(), true, "the earlier mode can be picked again")
	eq(focus.alpha, 1, "and is bright again")
	eq(cast.alpha, 0.45, "the new pick is dimmed")
	local search = assert(boxes[#boxes], "a search box")
	assert(search.Paint, "a kit input")
	eq(search.width, 230, "same width")
	search:SetText("Fire")
	for _, fn in ipairs(search.hooks.OnTextChanged) do fn(search) end
	assert(find("Fireball"), "the match is listed")
	eq(find("Polymorph"), nil, "the others are not")
	search.scripts.OnEnterPressed(search)
	local win = HaploBoxSpellMacros
	assert(win.close.Paint, "a kit close button")
	win.close.scripts.OnClick(win.close)
	eq(win:IsShown(), false, "closed")
end)
