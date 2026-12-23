-- The Training page on the spellbook: the tab, the list, and the book's own navigation.

local MAGE_KNOWN = { 1459, 5504, 116, 587, 2136, 133, 143, 5143, 205, 118, 1296017 }
local LAYOUT = { SetPoint = true, ClearAllPoints = true, SetAllPoints = true, SetSize = true, SetScript = true, SetParent = true }

-- the book as Forever builds it (Blizzard_PlayerSpells): its tab system, controller paging, search
local function spellbook()
	local sb = CreateFrame("Frame")
	sb.HasAnySecretAspect = function() return false end
	sb.PagedSpellsFrame = CreateFrame("Frame")
	sb.PagedSpellsFrame.HasAnySecretAspect = function() return false end
	sb.CategoryTabSystem = CreateFrame("Frame")
	sb.CategoryTabSystem.SetTab = function() end
	sb.SetTab = function(self, id) self.CategoryTabSystem.current = id end   -- a refresh: no user flag
	sb.SelectNextTab = function() end
	sb.current = 1
	sb.GetTab = function(self) return self.current end
	sb.OnActiveCategoryChanged = function() end
	sb.SearchBox = CreateFrame("Frame")
	sb.calls = {}
	for m in pairs(LAYOUT) do
		local own = sb[m]
		sb[m] = function(...) sb.calls[#sb.calls + 1] = m if own then return own(...) end end
	end
	PlayerSpellsFrame = CreateFrame("Frame")
	PlayerSpellsFrame.HasAnySecretAspect = function() return false end
	PlayerSpellsFrame.SpellBookFrame = sb
	return sb
end

local function rowWith(pattern)
	for _, r in ipairs(HB.Test.TrainingRows()) do
		if r.shown ~= false and (r.label.text or ""):find(pattern) then return r end
	end
end

local function open(db)
	HaploBoxCharDB = {}
	W.known = {}
	for _, id in ipairs(MAGE_KNOWN) do W.known[id] = true end
	local sb = spellbook()
	login(db or {}, standardTeam("Haplo"))
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	return sb
end

local function rowFor(id)
	for _, r in ipairs(HB.Test.TrainingRows()) do
		if r.shown ~= false and r.spellID == id then return r end
	end
end

local function click() HaploBoxTrainingTab.scripts.OnClick(HaploBoxTrainingTab) end

test("the tab opens the page: what to train now with its cost, the next levels, the total", function()
	local sb = open()
	eq(HaploBoxTrainingTab:IsShown(), true, "the tab")
	eq(HaploBoxTrainingPage:IsShown(), false, "closed at first")
	click()
	eq(HaploBoxTrainingPage:IsShown(), true, "open")
	local title = HaploBoxTrainingPage.title
	local r, g, b = HB.Style.Color("accent")
	eq(title.textColor[1] == r and title.textColor[2] == g and title.textColor[3] == b, true, "the title in the accent, as every window title")
	eq(title.fontFlags, nil, "and plain")
	eq(title.point[2] .. "," .. title.point[3], "8,-8", "the windows' edge space inside the page")
	eq(rowWith("^Available now: %d").label.textColor[2], HB.Style.COLORS.good[2], "the now heading in the style's green")
	eq(HaploBoxTrainingPage.hint.textColor[1], HB.Style.COLORS.textDim[1], "the hint in the style's dim grey")
	local row = rowWith("^Available now: %d")
	for what, fs in pairs({ label = row.label, cost = row.right, total = HaploBoxTrainingPage.total, hint = HaploBoxTrainingPage.hint }) do
		eq(fs.fontFlags, "", what .. ": plain on the page's own background")
	end
	assert(rowFor(122), "Frost Nova to train now")
	assert(rowWith("^Level 12: "), "the coming level")
	assert(rowWith("^Needs an earlier rank first: "), "missing ranks")
	eq(HaploBoxTrainingPage.total.text, "Available total: " .. HB.FormatMoney(600), "the total")
	eq(#sb.calls, 0, "nothing on the book moved, sized or scripted")
	click()
	eq(HaploBoxTrainingPage:IsShown(), false, "the tab closes it again")
end)

test("hover shows the spell, Shift-click links it; recipe rows are text only", function()
	open()
	HaploBoxCharDB.trainers = { [1215] = { name = "Alchemist Mallory", full = { at = GetServerTime(), services = {
		{ name = "Elixir of Lion's Strength", kind = "available", cost = 100, skill = "Alchemy" } } } } }
	W.spellSub = { [122] = "Rank 1" }
	click()
	W.spellSub = nil
	assert(rowWith("  |cffa0a5afRank 1|r$"), "a rank in the style's dim grey, the colour ended after it")
	assert(rowWith("Elixir of Lion's Strength  |cffa0a5afAlchemist Mallory, .-|r$"), "a recipe's trainer and age likewise")
	eq(rowWith("999999"), nil, "no grey typed into a label")
	local r = rowFor(122)
	local shown
	GameTooltip.SetSpellByID = function(_, id) shown = id end
	r.scripts.OnEnter(r)
	eq(shown, 122, "the spell's tooltip")
	local linked
	C_Spell.GetSpellLink = function(id) return "link:" .. id end
	ChatEdit_InsertLink = function(l) linked = l end
	IsModifiedClick = function(k) return k == "CHATLINK" end
	r.scripts.OnClick(r)
	eq(linked, "link:122", "Shift-click links it")
	local recipe = rowWith("Elixir of Lion's Strength")
	assert(recipe, "the recipe")
	assert(recipe.label.text:find("Alchemist Mallory, today", 1, true), "where and when it was seen")
	eq(recipe.spellID, nil, "no spell behind a recipe row")
	linked = nil
	recipe.scripts.OnClick(recipe)
	eq(linked, nil, "nothing to link")
	IsModifiedClick = nil
end)

test("the book's own tabs, controller paging and search close the page; its refreshes do not", function()
	local sb = open()
	click()
	sb:SetTab(2)   -- the book refreshing its spell data
	eq(HaploBoxTrainingPage:IsShown(), true, "a refresh keeps it")
	sb.CategoryTabSystem:SetTab(2)   -- set without the user flag
	eq(HaploBoxTrainingPage:IsShown(), true, "no user action: kept")
	sb.CategoryTabSystem:SetTab(1, true)   -- a click on a category tab
	eq(HaploBoxTrainingPage:IsShown(), false, "a tab click closes it")
	click()
	sb:SelectNextTab(true)
	eq(HaploBoxTrainingPage:IsShown(), false, "controller paging closes it")
	click()
	for _, fn in ipairs(sb.SearchBox.hooks.OnTextChanged) do fn(sb.SearchBox, false) end
	eq(HaploBoxTrainingPage:IsShown(), true, "text set by the game: kept")
	for _, fn in ipairs(sb.SearchBox.hooks.OnTextChanged) do fn(sb.SearchBox, true) end
	eq(HaploBoxTrainingPage:IsShown(), false, "a typed search closes it")
end)

test("a burst of spell events works the lists out once, for the counts and the open tab together", function()
	open()
	click()
	local mine, recipes = HB.Training.Mine, HB.Training.Recipes
	local m, r = 0, 0
	HB.Training.Mine = function(...) m = m + 1 return mine(...) end
	HB.Training.Recipes = function(...) r = r + 1 return recipes(...) end
	W.known[122] = true
	fire("SPELLS_CHANGED")
	fire("SPELLS_CHANGED")
	fire("LEARNED_SPELL_IN_TAB")
	eq(m, 0, "nothing in this frame")
	advance(0)
	eq(m, 1, "the spells once on the next frame")
	eq(r, 1, "the recipes once")
	eq(rowFor(122), nil, "and the open tab shows it")
	HB.Training.Mine, HB.Training.Recipes = mine, recipes
end)

test("spells learned while open redraw it; a secret book keeps the page closed", function()
	open()
	click()
	W.known[122] = true
	fire("SPELLS_CHANGED")
	advance(0)   -- worked out again on the next frame
	assert(rowFor(5505), "another spell still listed")
	eq(rowFor(122), nil, "learned: gone from the list")
	click()
	PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.HasAnySecretAspect = function() return true end
	PlayerSpellsFrame.SpellBookFrame.HasAnySecretAspect = function() return true end
	click()
	eq(HaploBoxTrainingPage:IsShown(), false, "nothing safe to sit on: not opened")
	eq(printedMatching("cannot open over the spellbook"), 1, "said once")
	click()
	eq(printedMatching("cannot open over the spellbook"), 1, "only once")
end)

test("the setting hides the tab and the page and brings them back", function()
	open()
	click()
	HB.SetOption("trainingTab", false)
	eq(HaploBoxTrainingTab:IsShown(), false, "tab hidden")
	eq(HaploBoxTrainingPage:IsShown(), false, "page closed")
	HB.SetOption("trainingTab", true)
	eq(HaploBoxTrainingTab:IsShown(), true, "back")
end)

test("no page wanted from the start: no tab, no page, no hook on the book", function()
	HaploBoxCharDB = {}
	local sb = spellbook()
	local setTab, nextTab = sb.CategoryTabSystem.SetTab, sb.SelectNextTab
	login({ trainingTab = false, modules = { spellmacros = false } }, standardTeam("Haplo"))
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(HaploBoxTrainingTab, nil, "no tab")
	eq(HaploBoxTrainingPage, nil, "no page")
	eq(sb.CategoryTabSystem.SetTab, setTab, "tab system not hooked")
	eq(sb.SelectNextTab, nextTab, "paging not hooked")
	eq(sb.SearchBox.hooks, nil, "search not hooked")
end)

test("the spellbook loading after login gets the tab then", function()
	HaploBoxCharDB = {}
	PlayerSpellsFrame = nil
	login({}, standardTeam("Haplo"))
	eq(HaploBoxTrainingTab, nil, "no book yet")
	spellbook()
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(HaploBoxTrainingTab:IsShown(), true, "attached on its load")
	click()
	eq(HaploBoxTrainingPage:IsShown(), true, "opens")
end)

test("a secret spells window: the tab sits on the book; nothing plain: no tab; the book's level is never read", function()
	local sb = spellbook()
	PlayerSpellsFrame.HasAnySecretAspect = function() return true end
	sb.GetFrameLevel = function() error("secret") end
	HaploBoxCharDB = {}
	login({}, standardTeam("Haplo"))
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(HaploBoxTrainingTab:IsShown(), true, "on the book")
	eq(HaploBoxTrainingTab.point[2], sb, "anchored to the book")
	click()
	eq(HaploBoxTrainingPage:IsShown(), true, "opens without reading the book's level")
	sb.HasAnySecretAspect = function() return true end
	HB.Training.AttachTab()
	eq(HaploBoxTrainingTab:IsShown(), false, "nothing plain to sit on: hidden")
	eq(HaploBoxTrainingPage:IsShown(), false, "and the page with it")
end)

test("the page starts under the book's category tabs", function()
	local sb = open()
	local pts = {}
	HaploBoxTrainingPage.SetPoint = function(_, ...) pts[#pts + 1] = { ... } end
	click()
	eq(pts[1][1], "TOPLEFT")
	eq(pts[1][2], sb.PagedSpellsFrame, "on the spell pages")
	eq(pts[1][5], -14, "below the tab row")
	eq(pts[2][1], "BOTTOMRIGHT")
	eq(pts[2][2], sb.PagedSpellsFrame, "to their bottom")
end)

test("another category however picked closes the page; the same one (a refresh) keeps it", function()
	local sb = open()
	click()
	sb.OnActiveCategoryChanged(sb)
	eq(HaploBoxTrainingPage:IsShown(), true, "same category: kept")
	sb.current = 2
	sb.OnActiveCategoryChanged(sb)
	eq(HaploBoxTrainingPage:IsShown(), false, "another category: closed")
	click()
	sb.current = "secret"
	sb.OnActiveCategoryChanged(sb)
	eq(HaploBoxTrainingPage:IsShown(), true, "an unreadable category: kept")
end)
