-- The spellbook as Forever builds it (Blizzard_PlayerSpells), closed until the game opens it.
local function spellbookFrame(shown)
	PlayerSpellsFrame = CreateFrame("Frame")
	PlayerSpellsFrame.HasAnySecretAspect = function() return false end
	PlayerSpellsFrame.shown = shown or false
	local sb = CreateFrame("Frame", nil, PlayerSpellsFrame)
	sb.HasAnySecretAspect = function() return false end
	sb.IsVisible = function(self) return self.shown ~= false and PlayerSpellsFrame.shown ~= false end
	sb.PagedSpellsFrame = CreateFrame("Frame", nil, sb)
	sb.PagedSpellsFrame.HasAnySecretAspect = function() return false end
	sb.CategoryTabSystem = CreateFrame("Frame")
	sb.CategoryTabSystem.SetTab = function() end
	sb.SelectNextTab = function() end
	sb.SearchBox = CreateFrame("Frame")
	PlayerSpellsFrame.SpellBookFrame = sb
	PlayerSpellsUtil = { OpenToSpellBookTab = function() PlayerSpellsFrame.shown = true sb.shown = true end }
	return sb
end

-- the game hiding the book (closed, or Talents picked)
local function hideBook(sb)
	sb.shown = false
	for _, fn in ipairs(sb.hooks.OnHide or {}) do fn(sb) end
end

-- Drive the actual slash command, targeting buttons and spell row drag handlers.
local function openPicker()
	local made = {}
	local createFrame = CreateFrame
	function CreateFrame(kind, name, parent, template)
		local frame = createFrame(kind, name, parent, template)
		made[#made + 1] = frame
		return frame
	end
	if not PlayerSpellsFrame then spellbookFrame() end
	SlashCmdList.HAPLOBOX("macros")
	CreateFrame = createFrame
	local frames = {}
	for _, frame in ipairs(made) do
		if HaploBoxSpellMacrosPage and frame:GetParent() == HaploBoxSpellMacrosPage.content then frames[#frames + 1] = frame end
	end
	local function find(text)
		for _, frame in ipairs(frames) do
			if frame:GetText() == text or (frame.label and frame.label:GetText() == text and frame:IsShown()) then return frame end
		end
	end
	return find, frames
end

local function spellbook()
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
	C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
	C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #items } end
	C_SpellBook.GetSpellBookItemInfo = function(slot, bank) eq(bank, 0) return items[slot] end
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
	spellbook()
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
	spellbook()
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

test("the spellbook tab attaches on demand and opens the picker as a page over the book", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	eq(HaploBoxSpellMacrosTab, nil)
	local sb = spellbookFrame(true)
	sb.shown = true
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	local tab = assert(HaploBoxSpellMacrosTab)
	eq(tab:GetParent(), sb)
	eq(tab.point[2], PlayerSpellsFrame)
	eq(tab.point[5], -174, "below Clique's slot")
	tab.scripts.OnClick(tab)
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "the page")
	eq(HaploBoxSpellMacrosPage:GetParent(), sb, "on the book")
	eq(sb.shown, true, "the book stays open")
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(HaploBoxSpellMacrosTab, tab, "one button")
	SlashCmdList.HAPLOBOX("macros")
	eq(HaploBoxSpellMacrosPage:IsShown(), false, "the slash command closes the same page")
	eq(sb.shown, true, "and leaves the book")
end)

test("/hb macros loads and opens the spellbook on the macro page", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	PlayerSpellsFrame_LoadUI = function() spellbookFrame() end
	SlashCmdList.HAPLOBOX("macros")
	eq(PlayerSpellsFrame.SpellBookFrame:IsVisible(), true, "the book opened")
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "on the macro page")
	PlayerSpellsFrame_LoadUI = nil
end)

test("a book the game will not open: says so, opens nothing", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	spellbookFrame()
	PlayerSpellsUtil.OpenToSpellBookTab = function() end
	SlashCmdList.HAPLOBOX("macros")
	eq(printedMatching("open your spellbook first"), 1, "says why")
	eq(HaploBoxSpellMacrosPage, nil, "no page under a closed book")
end)

test("the book hiding closes the page; /hb macros once then opens book and page again", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	local sb = spellbookFrame()
	openPicker()
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "open")
	hideBook(sb)
	eq(HaploBoxSpellMacrosPage:IsShown(), false, "closed with the book")
	SlashCmdList.HAPLOBOX("macros")
	eq(sb:IsVisible(), true, "the book is back")
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "with the page, on the first call")
end)

test("one HaploBox page at a time: Training and Spell Macros swap", function()
	PlayerSpellsFrame = nil
	HaploBoxCharDB = {}
	login({}, standardTeam("Haplo"))
	spellbook()
	local sb = spellbookFrame(true)
	sb.shown = true
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	HaploBoxSpellMacrosTab.scripts.OnClick(HaploBoxSpellMacrosTab)
	HaploBoxTrainingTab.scripts.OnClick(HaploBoxTrainingTab)
	eq(HaploBoxTrainingPage:IsShown(), true, "Training open")
	eq(HaploBoxSpellMacrosPage:IsShown(), false, "macros closed")
	HaploBoxSpellMacrosTab.scripts.OnClick(HaploBoxSpellMacrosTab)
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "macros open")
	eq(HaploBoxTrainingPage:IsShown(), false, "Training closed")
	eq(#sb.SearchBox.hooks.OnTextChanged, 1, "one set of hooks on the book for both pages")
	sb.CategoryTabSystem:SetTab(1, true)
	eq(HaploBoxSpellMacrosPage:IsShown(), false, "a book tab click closes it")
end)

test("the controls follow the page's width: the compact spellbook", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	macroAPI()
	local find = openPicker()
	HaploBoxSpellMacrosPage:Hide()
	HaploBoxSpellMacrosPage.content.width = 518
	SlashCmdList.HAPLOBOX("macros")
	local button = find("Assist focus")
	eq(button.width, 101, "five mode buttons share the width")
	eq(button.point[2], 2 * 104, "side by side")
	eq(find("Fireball").width, 518, "rows as wide as the page")
end)

test("with assisted casting off the picker offers only the focus modes", function()
	login({ modules = { cast = false } }, {})
	spellbook()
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
	spellbook()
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
	spellbook()
	macroAPI()
	HB.SetModuleOn("cast", false)  -- the buttons stay until the next load
	local find = openPicker()
	selectMode(find, "Cast at focus")
	eq(find("Assist leader"):IsEnabled(), true, "the buttons still work until /reload")
end)

test("the picker uses the HaploBox look: kit buttons dim when disabled, the search box still filters", function()
	login({ modules = { cast = false } }, {})
	spellbook()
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
	local S = HB.Style
	assert(sameColor(off.label.textColor, S.Color("textDim")), "a mode that cannot be used has dim text")
	assert(sameColor(focus.label.textColor, S.Color("text")), "a usable mode has not")
	selectMode(find, "Assist focus")
	eq(focus:IsEnabled(), false, "the picked mode is greyed out")
	assert(sameColor(focus.label.textColor, S.Color("textDim")), "and dim at once")
	selectMode(find, "Cast at focus")
	eq(focus:IsEnabled(), true, "the earlier mode can be picked again")
	assert(sameColor(focus.label.textColor, S.Color("text")), "and is bright again")
	assert(sameColor(cast.label.textColor, S.Color("textDim")), "the new pick is dimmed")
	local search = assert(boxes[#boxes], "a search box")
	assert(search.Paint, "a kit input")
	eq(search.width, 230, "same width")
	search:SetText("Fire")
	for _, fn in ipairs(search.hooks.OnTextChanged) do fn(search) end
	assert(find("Fireball"), "the match is listed")
	eq(find("Polymorph"), nil, "the others are not")
	search.scripts.OnEnterPressed(search)
end)

test("the settings button opens the page and closes the settings window over it; a failed open keeps them", function()
	PlayerSpellsFrame = nil
	login({}, {})
	spellbook()
	local sb = spellbookFrame()
	local function press()
		HB.OpenOptions("spellmacros")
		local b = HB.Test.SettingControls["spellMacros"][1]
		b.scripts.OnClick(b)
	end
	PlayerSpellsUtil.OpenToSpellBookTab = function() end
	press()
	eq(HB.Test.SettingsWindow():IsShown(), true, "the book did not open: settings stay")
	PlayerSpellsUtil.OpenToSpellBookTab = function() PlayerSpellsFrame.shown = true sb.shown = true end
	press()
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "the page")
	eq(HB.Test.SettingsWindow():IsShown(), false, "settings closed, the page is not under them")
	press()
	eq(HaploBoxSpellMacrosPage:IsShown(), true, "the button opens, never closes the page")
end)
