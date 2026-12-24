-- Click-casting from the spellbook: hover a spell, click with the buttons and keys
-- that should cast it; the same click again removes it. Out of combat only.

Enum = Enum or {}
Enum.SpellBookItemType = Enum.SpellBookItemType or { Spell = 1, FutureSpell = 2, Flyout = 4 }

local NAMES = { [2061] = "Flash Heal", [139] = "Renew", [527] = "Dispel Magic", [15473] = "Shadowform" }

-- a spellbook with one page of spells
local function spellbook(spells)
	C_Spell = C_Spell or {}
	C_Spell.GetSpellName = function(id) return NAMES[id] end
	local list = {}
	local paged = CreateFrame("Frame")
	paged.EnumerateFrames = function() return ipairs(list) end
	paged.DisplayViewsForCurrentPage = function() end
	local sb = CreateFrame("Frame")
	sb.PagedSpellsFrame = paged
	PlayerSpellsFrame = CreateFrame("Frame")
	PlayerSpellsFrame.SpellBookFrame = sb
	for _, s in ipairs(spells) do
		local f = CreateFrame("Frame")
		f.spellBookItemInfo = { spellID = s.id, name = NAMES[s.id], itemType = s.type or 1, isPassive = s.passive }
		f.isUnlearned = s.unlearned
		f.Button = CreateFrame("Button")
		f.IsMouseOver = function() return W.hover == s.id end
		list[#list + 1] = f
	end
	PlayerSpellsUtil = { OpenToSpellBookTab = function() PlayerSpellsFrame.shown = true sb.shown = true end }
	return sb, paged
end

local function setup(spells, opts)
	opts = opts or {}
	HaploBoxCharDB = nil
	ClickCastFrames = nil
	spellbook(spells or { { id = 2061 }, { id = 139 }, { id = 15473, passive = true }, { id = 527, unlearned = true } })
	party("Elya", "Nyra")
	login(opts.db or {}, standardTeam("Haplo"))
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
end

local function click(id, button, mods)
	W.hover = id
	mods = mods or ""
	IsAltKeyDown = function() return mods:find("alt", 1, true) ~= nil end
	IsControlKeyDown = function() return mods:find("ctrl", 1, true) ~= nil end
	W.shift = mods:find("shift", 1, true) ~= nil
	for i = 1, 10 do
		local h = _G["HaploBoxClickBindSpell" .. i]
		if h and h.shown ~= false and h.spellID == id then h.scripts.OnMouseDown(h, button) return end
	end
end

local function shownHits()
	local n = 0
	for i = 1, 10 do
		local h = _G["HaploBoxClickBindSpell" .. i]
		if h and h.shown ~= false then n = n + 1 end
	end
	return n
end

local function binds()
	local out = {}
	for _, e in ipairs(HB.ClickBindings()) do out[#out + 1] = e.mods .. e.button .. "=" .. e.value end
	return table.concat(out, ",")
end

test("hover a spell and click: that button and those keys cast it; the same again removes it", function()
	setup()
	eq(HB.StartClickBind(), true, "opens the spellbook and starts")
	click(2061, "RightButton")
	click(139, "LeftButton", "shift")
	click(2061, "Button4", "ctrl-alt")
	eq(binds(), "2=Flash Heal,shift-1=Renew,alt-ctrl-4=Flash Heal", "bound")
	eq(HB.ClickBindings()[1].kind, "spell", "a spell")
	click(139, "LeftButton", "shift")
	eq(binds(), "2=Flash Heal,alt-ctrl-4=Flash Heal", "removed again")
	click(139, "RightButton")
	eq(binds(), "2=Renew,alt-ctrl-4=Flash Heal", "same keys, other spell: replaced")
end)

test("passive, unlearned spells and empty space bind nothing", function()
	setup()
	HB.StartClickBind()
	click(15473, "RightButton")
	click(527, "RightButton")
	click(nil, "RightButton")
	eq(binds(), "", "nothing")
end)

test("the spells show their bindings while binding", function()
	setup()
	HB.StartClickBind()
	click(2061, "RightButton")
	click(2061, "MiddleButton", "shift")
	eq(HaploBoxClickBindSpell1.spellID, 2061, "first castable spell")
	eq(HaploBoxClickBindSpell1.label.text, "|cff33ff99R S-M|r", "its bindings")
	eq(HaploBoxClickBindSpell2.label.text, "", "none on Renew")
	eq(printedMatching("Right: Flash Heal") >= 1, true, "told in chat")
	HB.Test.StopClickBind()
	eq(shownHits(), 0, "gone with the mode")
end)

test("only the castable spells take clicks; the rest of the spellbook (page buttons) stays the game's", function()
	setup()
	HB.StartClickBind()
	eq(HaploBoxClickBind.mouse, false, "the holder takes no clicks")
	eq(shownHits(), 2, "Flash Heal and Renew, not the passive or unlearned ones")
end)

test("a spellbook that was never loaded is loaded and opened first", function()
	HaploBoxCharDB = nil
	ClickCastFrames = nil
	PlayerSpellsFrame, PlayerSpellsUtil = nil, nil
	PlayerSpellsFrame_LoadUI = function() spellbook({ { id = 2061 } }) end
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HB.StartClickBind(), true, "loaded, opened, started")
	click(2061, "RightButton")
	eq(binds(), "2=Flash Heal", "bound")
	PlayerSpellsFrame_LoadUI = nil
end)

test("not in combat; combat ends it; closing the spellbook ends it", function()
	setup()
	W.combat = true
	eq(HB.StartClickBind(), false, "refused in combat")
	W.combat = false
	HB.StartClickBind()
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(HB.Test.ClickBindActive(), false, "combat ends it")
	W.combat = false
	HB.StartClickBind()
	PlayerSpellsFrame.SpellBookFrame.shown = false
	for _, fn in ipairs(PlayerSpellsFrame.SpellBookFrame.hooks.OnHide) do fn() end
	eq(HB.Test.ClickBindActive(), false, "closed")
end)

test("a click that comes in combat binds nothing", function()
	setup()
	HB.StartClickBind()
	W.combat = true
	click(2061, "RightButton")
	eq(binds(), "", "nothing")
	eq(HB.Test.ClickBindActive(), false, "ended")
end)

test("the spellbook button and /hb bind toggle it", function()
	setup()
	SlashCmdList.HAPLOBOX("bind")
	eq(HB.Test.ClickBindActive(), true, "slash starts")
	SlashCmdList.HAPLOBOX("bind")
	eq(HB.Test.ClickBindActive(), false, "slash stops")
end)

test("click-casting switched off: no spellbook button, no binding mode", function()
	setup(nil, { db = { modules = { clickcast = false } } })
	eq(HaploBoxClickBind, nil, "no layer")
	SlashCmdList.HAPLOBOX("bind")
	eq(HaploBoxClickBind, nil, "no slash word")
end)

test("a spell changed in place under a target: the click goes to the new spell", function()
	setup()
	HB.StartClickBind()
	local item = HaploBoxClickBindSpell1.item
	item.spellBookItemInfo = { spellID = 139, name = "Renew", itemType = 1 }   -- the game reuses the frame
	HaploBoxClickBindSpell1.scripts.OnMouseDown(HaploBoxClickBindSpell1, "RightButton")
	eq(binds(), "2=Renew", "the spell shown now")
end)

test("an item that became passive or hidden binds nothing and the targets are rebuilt", function()
	setup()
	HB.StartClickBind()
	local h = HaploBoxClickBindSpell1
	h.item.spellBookItemInfo = { spellID = 15473, name = "Shadowform", itemType = 1, isPassive = true }
	h.scripts.OnMouseDown(h, "RightButton")
	eq(binds(), "", "nothing")
	eq(shownHits(), 1, "rebuilt: only Renew is castable now")
	fire("SPELLS_CHANGED")
	eq(shownHits(), 1, "spell changes rebuild too")
end)

-- a mouse button going down on a kit button: the kit's own script, then what its user hooked
local function press(b, button)
	b.scripts.OnMouseDown(b, button)
	for _, fn in ipairs(b.hooks and b.hooks.OnMouseDown or {}) do fn(b, button) end
end

test("Target: a tile bound like a spell; written as a mouseover macro", function()
	setup()
	HB.StartClickBind()
	IsAltKeyDown = function() return false end
	IsControlKeyDown = function() return false end
	W.shift = true
	local t = HaploBoxClickBind.target
	press(t, "LeftButton")
	eq(binds(), "shift-1=", "shift-left targets, once")
	eq(t.note.text, "|cff33ff99S-L|r", "the tile shows it beside itself")
	eq(t.label.text, "Target", "and keeps its own text")
	assert(sameColor(t.hbBorder.bg.color, HB.Style.Color("bg")), "held: the kit's darker fill")
	t.scripts.OnMouseUp(t)
	assert(sameColor(t.hbBorder.bg.color, HB.Style.Color("control")), "released")
	press(t, "LeftButton")
	eq(binds(), "", "same again removes")
	W.shift = false
end)

test("the first spellbook open with no bindings points at the button, once", function()
	setup()
	W.printed = {}
	local b = PlayerSpellsFrame.SpellBookFrame
	for _, fn in ipairs(b.hooks.OnShow) do fn() end
	for _, fn in ipairs(b.hooks.OnShow) do fn() end
	eq(printedMatching("HaploBox click%-cast"), 1, "once")
end)

test("the controls sit beside the spellbook: panel with Done and the bindings, on the side with room", function()
	setup()
	local book = PlayerSpellsFrame
	book.shown = true
	book.SpellBookFrame.shown = true
	HB.StartClickBind()
	local p = HaploBoxClickBindPanel
	eq(p.shown ~= false, true, "panel shown")
	eq(p.point[1], "TOPLEFT", "docked")
	eq(p.point[2], book, "to the spellbook")
	eq(p.point[3], "TOPRIGHT", "on its right")
	click(2061, "RightButton")
	eq(p.list.text, "Right: Flash Heal", "lists the bindings")
	HB.Test.StopClickBind()
	eq(p.shown, false, "hidden with the mode")
	UIParent.width = 1920
	book.GetRight = function() return 1910 end
	book.GetEffectiveScale = function() return 1 end
	HB.StartClickBind()
	eq(p.point[1], "TOPRIGHT", "no room on the right: left side")
	eq(p.point[3], "TOPLEFT", "of the spellbook")
end)

test("a long binding list stops at 12 lines", function()
	setup()
	HB.StartClickBind()
	for b = 1, 5 do
		for _, m in ipairs({ "", "shift-", "ctrl-" }) do HB.AddClickBinding(b, m, "spell", "Renew") end
	end
	local lines = 0
	for _ in HaploBoxClickBindPanel.list.text:gmatch("[^\n]+") do lines = lines + 1 end
	eq(lines, 13, "12 and a 'more' line")
end)

test("the entry button shows with the spellbook tab only, not with talents", function()
	setup()
	local book, sb = PlayerSpellsFrame, PlayerSpellsFrame.SpellBookFrame
	book.shown, sb.shown = true, true
	for _, fn in ipairs(sb.hooks.OnShow) do fn() end
	for _, fn in ipairs(book.hooks.OnShow) do fn() end
	eq(HB.Test.ClickBindEntryShown(), true, "shown with the spellbook")
	sb.shown = false   -- talents tab: the parent stays shown
	for _, fn in ipairs(sb.hooks.OnHide) do fn() end
	eq(HB.Test.ClickBindEntryShown(), false, "hidden on talents")
	sb.shown = true
	for _, fn in ipairs(sb.hooks.OnShow) do fn() end
	eq(HB.Test.ClickBindEntryShown(), true, "back on the spellbook")
end)

test("the Menu tile binds the unit menu like a spell", function()
	setup()
	HB.StartClickBind()
	IsAltKeyDown = function() return false end
	IsControlKeyDown = function() return false end
	W.shift = true
	local m = HaploBoxClickBind.menu
	press(m, "RightButton")
	eq(#HB.ClickBindings(), 1, "one binding")
	eq(HB.ClickBindings()[1].kind, "menu", "bound")
	eq(m.note.text, "|cff33ff99S-R|r", "the tile shows it beside itself")
	eq(m.label.text, "Menu", "and keeps its own text")
	assert(sameColor(m.hbBorder.bg.color, HB.Style.Color("bg")), "held: the kit's darker fill")
	m.scripts.OnMouseUp(m)
	assert(sameColor(m.hbBorder.bg.color, HB.Style.Color("control")), "released")
	W.shift = false
end)

test("a spell the game names nowhere still binds by its spellbook name", function()
	setup()
	C_Spell.GetSpellName = function() return nil end
	HB.StartClickBind()
	click(2061, "RightButton")
	eq(binds(), "2=Flash Heal", "the spellbook entry's name")
end)
