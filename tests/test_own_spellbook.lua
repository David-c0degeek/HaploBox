-- Own windows: the spellbook as HaploBox's window, with click to cast through secure buttons.

local T = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }
local P, PETBANK = 0, 1

-- W.book: lines = { { name, icon, offset, count, hide } }, items[bank][slot] = { info fields,
-- passive, low (a lower rank), loose (a loose flyout member), desc, level, auto = { allowed, enabled } }
local function book()
	Enum.SpellBookItemType = T
	Enum.SpellBookSpellBank = { Player = P, Pet = PETBANK }
	PET, SEARCH, PAGE_NUMBER, SPELL_PASSIVE = "Pet", "Search", "Page %d", "Passive"
	SPELLBOOK_FILTER_PASSIVES, SHOW_ALL_SPELL_RANKS, SPELLBOOK_USE_FLYOUTS = "Hide Passives", "Show All Ranks", "Use Flyouts"
	SPELLBOOK_AVAILABLE_AT, SPELLBOOK_TRAINABLE = "Level %d", "Trainable"
	local items = { [P] = {}, [PETBANK] = {} }
	local function item(name, extra)
		local i = { name = name, subName = extra.sub or "", spellID = extra.id, actionID = extra.action or extra.id, iconID = 100,
			itemType = extra.type or T.Spell, isPassive = extra.passive or false, isOffSpec = false }
		for k, v in pairs(extra) do i[k] = i[k] == nil and v or i[k] end
		return i
	end
	local spells = {
		item("Attack", { id = 6603 }),
		item("Fireball", { id = 133, sub = "Rank 1", low = true }),
		item("Fireball", { id = 143, sub = "Rank 2", desc = "Hurls a fiery ball" }),
		item("Frost Armor", { id = 168, passive = true }),
		item("Polymorph", { id = 118, type = T.FutureSpell, level = 30 }),
		item("Blink", { id = 1953, type = T.FutureSpell, level = 8 }),
		item("Portals", { action = 9, type = T.Flyout }),
		item("Portal: Ironforge", { id = 11416, loose = true }),
	}
	for k = 1, 20 do spells[#spells + 1] = item("Filler " .. k, { id = 5000 + k }) end
	for slot, i in ipairs(spells) do items[P][slot] = i end
	items[PETBANK][1] = item("Firebolt", { id = 3110, type = T.PetAction, auto = { true, true } })
	W.book = { lines = { { name = "General", icon = 1, offset = 0, count = 1 }, { name = "Fire", icon = 2, offset = 1, count = #spells - 1 },
		{ name = "Hidden", icon = 3, offset = 0, count = 0, hide = true } }, items = items, pet = 0 }
	local function at(slot, b) return W.book.items[b][slot] end
	C_SpellBook = {
		GetNumSpellBookSkillLines = function() return #W.book.lines end,
		GetSpellBookSkillLineInfo = function(i)
			local l = W.book.lines[i]
			return { name = l.name, iconID = l.icon, itemIndexOffset = l.offset, numSpellBookItems = l.count, shouldHide = l.hide or false }
		end,
		HasPetSpells = function() return W.book.pet > 0 and W.book.pet or nil end,
		GetSpellBookItemInfo = function(slot, b)
			local i = at(slot, b)
			if not i then return nil end
			return { name = i.name, subName = i.subName, spellID = i.spellID, actionID = i.actionID, iconID = i.iconID,
				itemType = i.itemType, isPassive = i.isPassive, isOffSpec = i.isOffSpec }
		end,
		GetSpellBookItemTexture = function(slot, b) return at(slot, b) and 200 + slot end,
		IsSpellBookItemPassive = function(slot, b) return at(slot, b).isPassive end,
		IsSpellBookItemLowRank = function(slot, b) return at(slot, b).low == true end,
		IsSpellBookItemLooseFlyoutMember = function(slot, b) return at(slot, b).loose == true end,
		GetSpellBookItemDescription = function(slot, b) return at(slot, b).desc end,
		GetSpellBookItemLevelLearned = function(slot, b) return at(slot, b).level or 1 end,
		GetSpellBookItemCooldownDuration = function(slot) return (W.cooldown or {})[slot] end,
		GetSpellBookItemAutoCast = function(slot, b) local a = at(slot, b).auto or {} return a[1], a[2] end,
		GetSpellBookItemLink = function(slot, b) return "|Hspell:" .. tostring(at(slot, b).spellID) .. "|h" end,
		GetSpellBookItemTradeSkillLink = function() return nil end,
		PickupSpellBookItem = function(slot, b) W.picked = { slot, b } end,
	}
	PetHasSpellbook = function() return true end
	GetPetIcon = function() return 300 end
	W.cvars = { spellBookHidePassives = false, ShowAllSpellRanks = false, spellBookHideFlyouts = false }
	C_CVar.SetCVar = function(k, v) W.cvars[k] = v == "1" end
	ChatFrameUtil = { InsertLink = function(l) W.linked = l return true end }
	W.gameOpened = {}
	PlayerSpellsUtil = {
		FrameTabs = { SpellBook = 3, ClassTalents = 2 }, SpellBookCategories = { Class = 1, General = 2, Pet = 3 },
		ToggleSpellBookFrame = function(cat) W.gameOpened[#W.gameOpened + 1] = cat or "book" end,
		OpenToSpellBookTab = function()
			W.gameOpened[#W.gameOpened + 1] = "book"
			PlayerSpellsFrame.tab = 3
			PlayerSpellsFrame:Show()
		end,
	}
	function HideUIPanel(p) if not W.combat then p:Hide() end end
	CreateFrame("Frame", "PlayerSpellsFrame")
	PlayerSpellsFrame.shown = false
	PlayerSpellsFrame.tab = 3
	PlayerSpellsFrame.IsFrameTabActive = function(self, t) return self.tab == t end
	PlayerSpellsFrame.SetTab = function(self, t) self.tab = t end
	PlayerSpellsFrame.SpellBookFrame = CreateFrame("Frame", nil, PlayerSpellsFrame)
	PlayerSpellsFrame.SpellBookFrame.IsCategoryActive = function(_, c) return c == W.gameCategory end
end

local function start(db)
	book()
	liveShowHide()
	W.combat, W.shift = false, false
	W.bindings = { TOGGLESPELLBOOK = { "P" }, TOGGLEPETBOOK = { "SHIFT-P" }, TOGGLETALENTS = { "N" } }
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owSpellbook == nil then db.owSpellbook = true end
	db.owSpellbookPos = db.owSpellbookPos or { 100, 700 }   -- a saved place the stubs can measure
	login(db)
end

local function ours() return HB.Test.OwnWindow("spellbook") end
local function ui() return HB.Test.Spellbook() end
-- the shown row of an item (by name, and rank when given) and its secure button, if any
local function row(name, sub)
	for _, r in ipairs(ui().rows) do
		if r.shown ~= false and r.item and r.item.info.name == name and (not sub or r.item.info.subName == sub) then
			local e = ours().layer.entries[r]
			return r, e and e.button
		end
	end
end
local function names()
	local out = {}
	for _, r in ipairs(ui().rows) do if r.shown ~= false and r.item then out[#out + 1] = r.item.info.name .. (r.item.info.subName ~= "" and "/" .. r.item.info.subName or "") end end
	return table.concat(out, ",")
end
local function press(key)
	local o = W.overrides[key]
	local b = _G[o.button]
	secureClick(b)
	b.scripts.PostClick(b)
end
local function over(b, r)
	return b ~= nil and b.shown ~= false and b:GetLeft() == r:GetLeft() and b:GetTop() == r:GetTop()
end
local function click(b) b.scripts.OnClick(b) end
local function tab(k) click(ui().tabs[k]) end
local function type(text)
	local s = ui().search
	s:SetText(text)
	s.scripts.OnTextChanged(s, true)
end
local function toggle(k)
	local t = ui().filters[k]
	t:SetChecked(not t:GetChecked())
	t.scripts.OnClick(t)
end

test("spellbook: off (the default): no window, no key", function()
	book()
	login({ modules = { ownwindows = true } })
	eq(ours(), nil, "nothing built")
	eq((W.overrides or {}).P, nil, "the game's key")
end)

test("spellbook: built once switched on, hidden, its first page and buttons ready", function()
	start()
	local w = ours()
	eq(w ~= nil and not w:IsShown(), true, "built and hidden")
	local r, b = row("Attack")
	eq(b.attrs.type, "spell", "a secure button")
	eq(b.attrs.spell, 6603, "for its spell")
	eq(over(b, r), true, "over its row")
	eq(W.overrides.P ~= nil, true, "its key bound")
end)

test("spellbook: first opened by its key in combat: the prepared page casts", function()
	start()
	fire("PLAYER_REGEN_DISABLED")
	W.combat = true
	press("P")
	eq(ours():IsShown(), true, "the key opens it in combat")
	local r, b = row("Attack")
	eq(b.attrs.spell, 6603, "its button casts that spell")
	eq(over(b, r), true, "over the row")
	press("P")
	eq(ours():IsShown(), false, "and closes it")
end)

test("spellbook: switched on in combat: built and bound once combat ends", function()
	start({ owSpellbook = false })
	W.combat = true
	HB.SetOption("owSpellbook", true)
	eq(ours(), nil, "nothing built in combat")
	eq((W.overrides or {}).P, nil, "no key")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ours() ~= nil, true, "built after combat")
	eq(W.overrides.P ~= nil, true, "and bound")
end)

test("spellbook: tabs from the skill lines and the pet's book; a hidden line left out", function()
	start()
	press("P")
	eq(names(), "Attack", "General")
	eq(ui().tabs[3]:IsShown(), false, "no third tab: the hidden line, and no pet book")
	tab(2)
	eq(row("Fireball", "Rank 2") ~= nil, true, "the second line")
	W.book.pet = 1
	fire("PET_BAR_UPDATE")
	eq(ui().tabs[3]:IsShown(), true, "the pet's tab")
	tab(3)
	local r, b = row("Firebolt")
	eq(b.attrs.spell, 3110, "a pet spell casts")
	eq(b.attrs.type2, "macro", "its right click")
	eq(b.attrs.macrotext2, "/petautocasttoggle Firebolt", "toggles autocast")
	eq(r.auto:IsShown(), true, "the autocast mark")
	W.book.pet = 0
	fire("UNIT_PET")
	eq(names(), "Attack", "the pet gone: back to the first tab")
end)

test("spellbook: the game's filters, from the same settings", function()
	start()
	press("P")
	tab(2)
	eq(row("Fireball", "Rank 1"), nil, "a lower rank hidden")
	eq(row("Portals") ~= nil, true, "the flyout shown")
	eq(row("Portal: Ironforge"), nil, "its loose member hidden")
	local _, b = row("Portals")
	eq(b.attrs.type, "flyout", "a flyout opens")
	eq(b.attrs.spell, 9, "its own")
	toggle(2)   -- show all ranks
	eq(W.cvars.ShowAllSpellRanks, true, "the game's setting")
	local r1, b1 = row("Fireball", "Rank 1")
	eq(b1.attrs.spell, 133, "each rank casts itself")
	eq(r1 ~= nil, true)
	toggle(3)   -- use flyouts off
	eq(W.cvars.spellBookHideFlyouts, true, "the game's setting, inverted")
	eq(row("Portals"), nil, "the flyout gone")
	eq(row("Portal: Ironforge") ~= nil, true, "its member shown")
	toggle(1)   -- hide passives
	eq(row("Frost Armor"), nil, "passive hidden")
end)

test("spellbook: items as the game shows them; no button for passive or unlearned", function()
	start()
	press("P")
	tab(2)
	local r, b = row("Frost Armor")
	eq(r.sub.text, "Passive", "passive without a rank")
	eq(b, nil, "no button")
	r, b = row("Polymorph")
	eq(r.level.text, "Level 30", "the level it comes at")
	eq(r.icon.desaturated, true, "faded")
	eq(b, nil, "no button")
	r = row("Blink")
	eq(r.level.text, "Trainable", "learnable now")
end)

test("spellbook: pages, the wheel, and search over every tab", function()
	start()
	press("P")
	tab(2)
	eq(ui().page.text, "Page 1", "page 1")
	click(ui().next)
	eq(ui().page.text, "Page 2", "next")
	eq(row("Filler 20") ~= nil, true, "the last ones")
	ui().grid.scripts.OnMouseWheel(ui().grid, 1)
	eq(ui().page.text, "Page 1", "wheel up")
	type("fiery")
	eq(names(), "Fireball/Rank 2", "by description")
	type("att")
	eq(names(), "Attack", "over every tab")
	type("fireball")
	eq(names(), "Fireball/Rank 1,Fireball/Rank 2", "a search shows every rank")
	tab(2)
	eq(ui().search:GetText(), "", "a tab clears the search")
end)

test("spellbook: in combat the page stays; changes wait; cooldowns still update", function()
	start()
	press("P")
	tab(2)
	fire("PLAYER_REGEN_DISABLED")
	W.combat = true
	click(ui().next)
	eq(ui().page.text, "Page 1", "no page turn")
	tab(1)
	eq(row("Fireball", "Rank 2") ~= nil, true, "no tab change")
	type("att")
	eq(ui().search:GetText(), "", "no search")
	toggle(1)
	eq(W.cvars.spellBookHidePassives, false, "no filter change")
	eq(ui().filters[1]:GetChecked(), false, "its switch back")
	W.book.items[0][3].name = "Fireblast"
	fire("SPELLS_CHANGED")
	eq(row("Fireball", "Rank 2") ~= nil, true, "the page as it was")
	local r = row("Fireball", "Rank 2")
	local d = {}
	W.cooldown = { [r.item.slot] = d }
	fire("SPELL_UPDATE_COOLDOWN")
	eq(r.cooldown.duration, d, "its cooldown shows")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(row("Fireblast") ~= nil, true, "the change after combat")
end)

test("spellbook: Shift and Ctrl clicks link or pick up; drag picks up", function()
	start()
	press("P")
	tab(2)
	local r, b = row("Fireball", "Rank 2")
	eq(b.attrs["shift-type1"], "none", "Shift does not cast")
	eq(b.attrs.checkselfcast, true, "Alt casts on me")
	W.modified = { CHATLINK = true }
	b.scripts.PostClick(b)
	eq(W.linked, "|Hspell:143|h", "linked")
	W.modified = { PICKUPACTION = true }
	b.scripts.PostClick(b)
	eq(W.picked[1], r.item.slot, "picked up")
	W.modified, W.picked = {}, nil
	b.scripts.OnDragStart(b)
	eq(W.picked[1], r.item.slot, "dragged")
end)

test("spellbook: the game's book opens on talents; Shift and the pet key in their place", function()
	start()
	PlayerSpellsFrame.tab = 2   -- talents
	PlayerSpellsFrame:Show()
	eq(PlayerSpellsFrame:IsShown(), true, "talents stay the game's")
	eq(ours():IsShown(), false, "ours stays closed")
	PlayerSpellsFrame:Hide()
	W.shift = true
	press("P")
	eq(W.gameOpened[#W.gameOpened], "book", "Shift: the game's book")
	W.shift = false
	press("SHIFT-P")
	eq(ours():IsShown(), false, "no pet book: refused, as the game's")
end)

test("spellbook: the game's book on its spellbook page opens ours, on the pet's tab when asked", function()
	start()
	W.book.pet = 1
	fire("PET_BAR_UPDATE")
	W.gameCategory = PlayerSpellsUtil.SpellBookCategories.Pet
	PlayerSpellsFrame.tab = 3
	PlayerSpellsFrame:Show()
	eq(PlayerSpellsFrame:IsShown(), false, "the game's closed")
	eq(ours():IsShown(), true, "ours open")
	eq(names(), "Firebolt", "on the pet's tab")
end)

test("spellbook: the pet key and the spellbook key switch an open book between its pages", function()
	start()
	W.book.pet = 1
	fire("PET_BAR_UPDATE")
	press("P")
	eq(names(), "Attack", "the spellbook")
	press("SHIFT-P")
	eq(ours():IsShown(), true, "still open")
	eq(names(), "Firebolt", "the pet's page")
	local r, b = row("Firebolt")
	eq(b.attrs.spell, 3110, "its button")
	eq(over(b, r), true, "over its row")
	press("P")
	eq(ours():IsShown(), true, "still open")
	eq(names(), "Attack", "back to the spellbook")
	eq(row("Firebolt"), nil, "the pet's rows gone")
end)

test("spellbook: the talents stay the game's: their key is not ours, and an open book of ours gives way", function()
	start()
	eq(W.overrides.N, nil, "the talent key stays the game's")
	press("P")
	eq(ours():IsShown(), true, "ours open")
	PlayerSpellsFrame.tab = 2   -- the game's talents
	PlayerSpellsFrame:Show()
	eq(PlayerSpellsFrame:IsShown(), true, "the game's talents shown")
	eq(ours():IsShown(), false, "ours closed: one of the two at a time")
end)

test("spellbook: the game's window open on talents, then switched to its spellbook tab: ours takes over", function()
	start()
	PlayerSpellsFrame.tab = 2
	PlayerSpellsFrame:Show()
	eq(ours() == nil or not ours():IsShown(), true, "talents: ours not open")
	PlayerSpellsFrame:SetTab(3)
	eq(PlayerSpellsFrame:IsShown(), false, "the game's closed")
	eq(ours():IsShown(), true, "ours open")
end)

-- HaploBox parts on our book: the spellbook pages and click-cast binding mode
local function parts(db)
	db = db or {}
	db.modules = db.modules or { ownwindows = true, spellmacros = true, clickcast = true }
	HaploBoxCharDB = nil
	ClickCastFrames = nil
	start(db)
end
-- rows with a secure cast action set (shown at the window's next frame)
local function secureButtons()
	local n = 0
	for region in pairs(ours().layer.entries) do if region ~= ours().close then n = n + 1 end end
	return n
end
local function hitsOver()
	local out = {}
	for i = 1, 20 do
		local h = _G["HaploBoxClickBindSpell" .. i]
		if h and h.shown ~= false and h.item then out[#out + 1] = h.item.item.info.name end
	end
	return table.concat(out, ",")
end
local function macrosPage() return _G.HaploBoxSpellMacrosPage end

test("spellbook parts: the Spell Macros page opens on our book and holds its rows", function()
	parts()
	HB.ToggleSpellMacros()
	eq(ours():IsShown(), true, "our book opened")
	eq(macrosPage():IsShown(), true, "the page shows")
	eq(macrosPage():GetParent(), ours(), "on our window")
	eq(ui().grid:IsShown(), false, "the rows hidden under it")
	eq(secureButtons(), 0, "no spell casts under it")
	eq(_G.HaploBoxSpellMacrosTab:IsShown(), true, "its tab beside our book")
	tab(2)
	eq(macrosPage():IsShown(), false, "our tab change closes it")
	eq(ui().grid:IsShown(), true, "the rows back")
	eq(secureButtons() > 0, true, "and their buttons")
	HB.ToggleSpellMacros()
	eq(macrosPage():IsShown(), true, "open again")
	press("P")
	eq(macrosPage():IsShown(), false, "closing our book closes it")
end)

test("spellbook parts: a page opens out of combat only; one closed in combat gives the rows back after", function()
	parts()
	press("P")
	fire("PLAYER_REGEN_DISABLED")
	W.combat = true
	HB.ToggleSpellMacros()
	eq(macrosPage() == nil or not macrosPage():IsShown(), true, "refused in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	HB.ToggleSpellMacros()
	eq(macrosPage():IsShown(), true, "opens after")
	fire("PLAYER_REGEN_DISABLED")
	W.combat = true
	HB.ToggleSpellMacros()
	eq(macrosPage():IsShown(), false, "closed in combat")
	eq(secureButtons(), 0, "no buttons yet")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ui().grid:IsShown(), true, "rows back after combat")
	eq(secureButtons() > 0, true, "with their buttons")
end)

test("spellbook parts: click-cast binding on our book: hits over castable rows, no spell casts", function()
	parts()
	press("P")
	eq(HB.StartClickBind(), true, "binding mode on our book")
	eq(hitsOver(), "Attack", "a hit over the castable row")
	eq(secureButtons(), 0, "no secure buttons while binding")
	tab(2)
	eq(hitsOver():find("Fireball", 1, true) ~= nil, true, "a page change moves the hits")
	eq(hitsOver():find("Frost Armor", 1, true), nil, "none over a passive")
	eq(secureButtons(), 0, "still none")
	fire("SPELLS_CHANGED")
	eq(secureButtons(), 0, "a data refresh keeps them off")
	eq(hitsOver():find("Fireball", 1, true) ~= nil, true, "and the hits")
	HB.Test.StopClickBind()
	eq(hitsOver(), "", "hits gone")
	eq(secureButtons() > 0, true, "buttons back")
end)

test("spellbook parts: a page and binding mode together: casting comes back only when both end", function()
	parts()
	press("P")
	HB.StartClickBind()
	HB.ToggleSpellMacros()
	eq(macrosPage():IsShown(), true, "page over binding")
	eq(hitsOver(), "", "no hits under the page")
	eq(secureButtons(), 0, "no buttons")
	HB.ToggleSpellMacros()
	eq(hitsOver(), "Attack", "page closed: hits back")
	eq(secureButtons(), 0, "still no buttons while binding")
	HB.Test.StopClickBind()
	eq(secureButtons() > 0, true, "both ended: buttons back")
	-- the other order: binding ends first, then the page
	HB.StartClickBind()
	HB.ToggleSpellMacros()
	HB.Test.StopClickBind()
	eq(secureButtons(), 0, "the page still holds")
	HB.ToggleSpellMacros()
	eq(secureButtons() > 0, true, "page closed: buttons back")
end)

test("spellbook parts: switched off, the pages and binding mode sit on the game's book", function()
	parts({ owSpellbook = false })
	eq(HB.OwnSpellbook.InUse(), false, "ours not in use")
	eq(HB.SpellbookPages.BookVisible(), false, "the game's book is the one asked about")
end)

test("spellbook parts: parts switched off put nothing on our book", function()
	parts({ trainingTab = true, modules = { ownwindows = true, clickcast = false, training = false, spellmacros = false } })
	press("P")
	eq(_G.HaploBoxTrainingTab == nil or not _G.HaploBoxTrainingTab:IsShown(), true, "no Training tab")
	eq(_G.HaploBoxSpellMacrosTab == nil or not _G.HaploBoxSpellMacrosTab:IsShown(), true, "no Spell Macros tab")
	eq(HB.Test.ClickBindEntryShown(), false, "no click-cast entry")
end)

test("spellbook parts: our book switched off while binding ends the mode; back on, it casts", function()
	parts()
	press("P")
	HB.StartClickBind()
	eq(HB.Test.ClickBindActive(), true, "binding")
	HB.SetOption("owSpellbook", false)
	eq(ours():IsShown(), false, "our book closed")
	eq(HB.Test.ClickBindActive(), false, "the mode ended")
	eq(hitsOver(), "", "its hits gone")
	HB.SetOption("owSpellbook", true)
	press("P")
	eq(secureButtons() > 0, true, "casting ready again")
end)
