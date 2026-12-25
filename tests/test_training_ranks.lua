-- New spell ranks for the action bars: found from the spellbook, offered after training,
-- placed only where the game confirms it.

-- the game's action slots, cursor and spellbook: G.actions[slot] = { kind, id }, G.book the
-- spellbook's items, G.sub[id] a spell's rank text, G.names[id] its name
local G
local function game(db)
	G = { actions = {}, sub = {}, names = {}, book = {}, placed = 0 }
	HaploBoxCharDB = {}
	Enum.SpellBookItemType = { Spell = 1, FutureSpell = 2 }
	function GetActionInfo(s) local a = G.actions[s] if a then return a.kind, a.id end end
	function GetCursorInfo()
		if not G.cursor then return nil end
		return G.cursor.kind, nil, nil, G.cursor.id
	end
	function ClearCursor() G.cursor = nil end
	function PlaceAction(s)
		if W.combat then error("PlaceAction in combat") end
		G.placed = G.placed + 1
		if G.noPlace then G.cursor = nil return end
		G.actions[s], G.cursor = G.cursor, G.actions[s]
	end
	C_Spell.GetSpellName = function(id) return G.names[id] end
	C_Spell.GetSpellSubtext = function(id) return G.sub[id] end
	C_Spell.PickupSpell = function(id) G.cursor = { kind = "spell", id = (G.pickupGives or {})[id] or id } end
	C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
	C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #G.book } end
	C_SpellBook.GetSpellBookItemInfo = function(slot) return G.book[slot] end
	login(db or {}, standardTeam("Haplo"))
end

-- a spell with ranks: ids[i] is rank i; the spellbook holds the highest
local function spell(name, ids)
	for rank, id in ipairs(ids) do
		G.names[id], G.sub[id] = name, "Rank " .. rank
	end
	G.book[#G.book + 1] = { name = name, spellID = ids[#ids], subName = "Rank " .. #ids, itemType = 1 }
end

local function bar(slot, id) G.actions[slot] = { kind = "spell", id = id } end
local function win() return HB.Test.SpellRanksWindow() end
local function shownRows()
	local rows = {}
	local w = win()
	if not (w and w:IsShown()) then return rows end
	for _, r in ipairs(w.rows) do if r:IsShown() then rows[#rows + 1] = r end end
	return rows
end
local function trainerClosed()
	fire("TRAINER_CLOSED")
	advance(0.1)
end
local function clickUpdate() for _, fn in ipairs(win().update.hooks.OnClick) do fn(win().update) end end

local function setup(db)
	game(db)
	spell("Shadow Bolt", { 686, 695, 705 })
	spell("Corruption", { 172, 6222 })
	spell("Immolate", { 348 })
end

test("after a trainer closes: the bar spells with a higher rank in the spellbook, one row per spell", function()
	setup()
	bar(1, 695)
	bar(13, 695)
	bar(2, 6222)   -- already the highest
	bar(3, 348)    -- one rank only
	bar(4, 172)
	G.actions[5] = { kind = "item", id = 686 }
	G.actions[6] = { kind = "macro", id = 686 }
	trainerClosed()
	local rows = shownRows()
	eq(#rows, 2, "Shadow Bolt and Corruption")
	eq(rows[1].info.name, "Corruption", "sorted by name")
	eq(rows[1].info.to, 6222, "to the highest rank")
	eq(rows[2].info.from, 695, "from the rank on the bar")
	eq(rows[2].info.to, 705, "to the highest rank")
	eq(#rows[2].info.slots, 2, "both buttons in one row")
	assert(rows[2].label.text:find("Shadow Bolt: Rank 2 > Rank 3", 1, true), rows[2].label.text)
	assert(rows[2].label.text:find("2 buttons", 1, true), rows[2].label.text)
	assert(rows[1].label.text:find("1 button)", 1, true), rows[1].label.text)
	eq(rows[1].toggle:GetChecked(), true, "switched on")
end)

test("nothing to offer: no window; a rank or name that cannot be read is never guessed", function()
	setup()
	bar(1, 705)
	bar(2, 695)
	G.sub[695] = nil   -- the rank text is not loaded
	bar(3, 172)
	G.names[172] = nil
	bar(4, 686)
	G.sub[686] = W.secret()
	trainerClosed()
	eq(#shownRows(), 0, "no rows")
end)

test("a bar spell of a higher rank than the spellbook's is never offered a lower one", function()
	game()
	spell("Shadow Bolt", { 686, 695 })
	G.names[705], G.sub[705] = "Shadow Bolt", "Rank 3"
	bar(1, 705)
	trainerClosed()
	eq(#shownRows(), 0, "no row")
end)

test("a spellbook item whose rank or ID cannot be read offers nothing", function()
	game()
	spell("Shadow Bolt", { 686, 695 })
	G.book[1].subName = ""
	bar(1, 686)
	trainerClosed()
	eq(#shownRows(), 0, "no rank text in the book")
	G.book[1].subName, G.book[1].spellID = "Rank 2", nil
	trainerClosed()
	eq(#shownRows(), 0, "no spell ID in the book")
	G.book[1].spellID, G.book[1].isPassive = 695, true
	trainerClosed()
	eq(#shownRows(), 0, "a passive is not a bar spell")
end)

test("Update puts the higher rank on the switched-on rows and says how many", function()
	setup()
	bar(1, 695)
	bar(13, 695)
	bar(4, 172)
	trainerClosed()
	clickUpdate()
	eq(G.actions[1].id, 705, "slot 1")
	eq(G.actions[13].id, 705, "slot 13")
	eq(G.actions[4].id, 6222, "slot 4")
	eq(G.cursor, nil, "nothing left on the cursor")
	eq(printedMatching("spell ranks: 3 action buttons updated$"), 1, "the chat line")
	eq(win():IsShown(), false, "the window closes")
	eq(HaploBoxCharDB.ranksKept, nil, "nothing kept")
end)

test("a rank switched off stays, is remembered and is not offered again; the slash word still lists it", function()
	setup()
	bar(1, 695)
	bar(4, 172)
	trainerClosed()
	shownRows()[2].toggle:SetChecked(false)   -- Shadow Bolt
	clickUpdate()
	eq(G.actions[1].id, 695, "Shadow Bolt rank 2 stays")
	eq(G.actions[4].id, 6222, "Corruption updated")
	eq(HaploBoxCharDB.ranksKept[695], true, "remembered")
	eq(printedMatching("spell ranks: 1 action button updated$"), 1, "one button")
	trainerClosed()
	eq(#shownRows(), 0, "not offered again")
	SlashCmdList.HAPLOBOX("training ranks")
	local rows = shownRows()
	eq(#rows, 1, "listed on request")
	eq(rows[1].toggle:GetChecked(), false, "switched off")
	rows[1].toggle:SetChecked(true)
	clickUpdate()
	eq(G.actions[1].id, 705, "updated after all")
	eq(HaploBoxCharDB.ranksKept, nil, "and forgotten")
end)

test("the slash word with nothing to update says so", function()
	setup()
	bar(1, 705)
	SlashCmdList.HAPLOBOX("training ranks")
	eq(printedMatching("spell ranks: no higher rank found for a spell on the action bars"), 1, "said")
	eq(#shownRows(), 0, "no window")
end)

test("a new look that finds nothing closes the window with its old rows", function()
	game()
	spell("Shadow Bolt", { 686, 695 })
	bar(1, 686)
	SlashCmdList.HAPLOBOX("training ranks")
	eq(#shownRows(), 1, "offered")
	G.book[1].subName = ""   -- the book's rank text is not loaded
	SlashCmdList.HAPLOBOX("training ranks")
	eq(win():IsShown(), false, "the window closes")
	eq(printedMatching("spell ranks: no higher rank found"), 1, "nothing readable is not called the highest rank")
	G.book[1].subName = "Rank 2"
	trainerClosed()
	eq(#shownRows(), 1, "offered again")
	bar(1, 695)
	trainerClosed()
	eq(win():IsShown(), false, "and closed by the automatic look too")
end)

test("the window has a size before its first rows, for unlock mode", function()
	setup()
	eq(win():GetWidth(), 400, "width")
	eq(win():GetHeight(), 112, "one row high")
	bar(1, 695)
	bar(4, 172)
	trainerClosed()
	eq(win():GetHeight(), 134, "two rows high")
end)

test("closing the window decides nothing: offered again at the next trainer", function()
	setup()
	bar(1, 695)
	trainerClosed()
	win():Hide()
	eq(HaploBoxCharDB.ranksKept, nil, "nothing kept")
	trainerClosed()
	eq(#shownRows(), 1, "offered again")
end)

test("in combat or with something on the cursor Update changes nothing", function()
	setup()
	bar(1, 695)
	trainerClosed()
	W.combat = true
	clickUpdate()
	eq(G.actions[1].id, 695, "untouched in combat")
	eq(printedMatching("spell ranks: not in combat"), 1, "said")
	W.combat = false
	G.cursor = { kind = "item", id = 5 }
	clickUpdate()
	eq(G.actions[1].id, 695, "untouched with a full cursor")
	eq(G.cursor.id, 5, "the cursor keeps what it held")
	eq(printedMatching("spell ranks: put down"), 1, "said")
	eq(G.placed, 0, "nothing placed")
	eq(win():IsShown(), true, "the window stays")
end)

test("a cursor that did not take the wanted rank places nothing", function()
	setup()
	bar(1, 695)
	bar(4, 172)
	trainerClosed()
	G.pickupGives = { [705] = 686 }   -- another rank lands on the cursor
	local hidden = W.secret()
	G.pickupGives[6222] = hidden      -- an ID the addon cannot read
	clickUpdate()
	eq(G.actions[1].id, 695, "wrong ID: left")
	eq(G.actions[4].id, 172, "hidden ID: left")
	eq(G.placed, 0, "nothing placed")
	eq(G.cursor, nil, "cursor cleared")
	eq(printedMatching("spell ranks: 0 action buttons updated, 2 left as before$"), 1, "not counted as updated")
end)

test("a slot that changed since the window opened is left", function()
	setup()
	bar(1, 695)
	trainerClosed()
	bar(1, 348)
	clickUpdate()
	eq(G.actions[1].id, 348, "left")
	eq(G.placed, 0, "nothing placed")
	eq(printedMatching("0 action buttons updated, 1 left as before$"), 1, "said")
end)

test("a placement the game does not confirm is not counted as updated", function()
	setup()
	bar(1, 695)
	trainerClosed()
	G.noPlace = true
	clickUpdate()
	eq(G.actions[1].id, 695, "the slot did not change")
	eq(printedMatching("0 action buttons updated, 1 not confirmed"), 1, "said so")
end)

test("in combat the offer waits; switched off meanwhile, nothing shows", function()
	setup()
	bar(1, 695)
	W.combat = true
	trainerClosed()
	eq(#shownRows(), 0, "nothing in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(0.1)
	eq(#shownRows(), 1, "after combat")
	win():Hide()
	W.combat = true
	trainerClosed()
	HB.SetOption("trainingRanks", false)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(0.1)
	eq(#shownRows(), 0, "switched off during the wait")
end)

test("switched off: no offer after training, the slash word still works", function()
	setup({ trainingRanks = false })
	bar(1, 695)
	trainerClosed()
	eq(#shownRows(), 0, "no offer")
	SlashCmdList.HAPLOBOX("training ranks")
	eq(#shownRows(), 1, "on request")
end)

test("the window is placed and dragged like the others", function()
	setup()
	bar(1, 695)
	trainerClosed()
	checkWindowDrag(win(), "trainingRanksPos")
end)
