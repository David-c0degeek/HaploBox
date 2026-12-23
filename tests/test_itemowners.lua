-- Item owners on tooltips and the item search window: every known character (this
-- account's and the team's) and the account bank, from Item data.

local function start(db, store)
	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Backpack = 0 }
	HaploBoxItems = store or {
		format = 1,
		chars = {
			["Haplo"] = { class = "PALADIN", scanned = { bags = 100 }, bags = { [0] = { [1] = "2589;12", [2] = "6948" } },
				bank = { [6] = { [1] = "2589;20", [2] = "item:2589:0:0:0:0:0:0:0:20:0:0:0:0:0;9" } } },
			["Lainka"] = { class = "MAGE", scanned = { bags = 100 }, mail = { items = { "2589;3" }, loaded = 1, total = 1 } },
		},
		team = {
			["Elya"] = { stamp = 5, from = "Elya", data = { class = "MAGE", bags = { [0] = { [3] = "2589;40", [4] = "99999999999999;5", [5] = "12;0" } } } },
		},
		account = { scanned = { accountBank = 9 }, bank = { [15] = { [1] = "2589;23" } } },
	}
	login(db or {}, standardTeam("Haplo"))
end
local function lines(tip) return tip.lines or {} end
local function has(list, text)
	for _, l in ipairs(list) do if l:find(text, 1, true) then return true end end
	return false
end

test("an item tooltip lists every character that has it, where, and the account bank", function()
	start()
	showTooltip(GameTooltip, 2, 0, { id = 2589 })
	local l = lines(GameTooltip)
	assert(has(l, "Inventory | Total: 107"), "total over everyone: " .. table.concat(l, " / "))
	local elya, haplo, lainka
	for i, s in ipairs(l) do
		if s:find("Elya", 1, true) then elya = i end
		if s:find("Haplo", 1, true) then haplo = i end
		if s:find("Lainka", 1, true) then lainka = i end
	end
	assert(elya and haplo and lainka and haplo < elya and elya < lainka, "most first (Haplo 41, Elya 40, Lainka 3)")
	assert(l[haplo]:find("Bags: 12  Bank: 29", 1, true), "places: " .. l[haplo])
	assert(l[lainka]:find("Mail: 3", 1, true), "mail")
	assert(l[haplo]:find("UI%-Classes%-Circles"), "class icon")
	assert(has(l, "Account bank | Bank: 23"), "account bank")
end)

test("nothing is added for an unknown item, the hearthstone, a secret id or another tooltip", function()
	start()
	showTooltip(GameTooltip, 2, 0, { id = 777 })
	showTooltip(GameTooltip, 2, 0, { id = 6948 })
	showTooltip(GameTooltip, 2, 0, nil)
	showTooltip(ShoppingTooltip1, 2, 0, { id = 2589 })
	eq(#lines(GameTooltip), 0, "nothing on GameTooltip")
	eq(#lines(ShoppingTooltip1), 0, "nothing on the comparison tooltip")
	issecretvalue = function(v) return v == 2589 end
	showTooltip(GameTooltip, 2, 0, { id = 2589 })
	issecretvalue = nil
	eq(#lines(GameTooltip), 0, "nothing for a secret id")
end)

test("a bad saved entry counts nowhere and breaks nothing", function()
	start()
	eq(HB.ItemOwners(99999999999999), nil, "an id beyond the item range")
	eq(HB.ItemOwners(12), nil, "a count of 0")
	eq(HB.ParseItemEntry("12;0"), nil, "parser: count 0")
	eq(HB.ParseItemEntry("12;"), nil, "parser: empty count")
	eq(HB.ParseItemEntry("item:5:1;1000001"), nil, "parser: count too big")
	local id, n, s = HB.ParseItemEntry("item:5:1;7")
	eq(id .. "/" .. n .. "/" .. s, "5/7/item:5:1", "parser: item string and count")
	eq(HB.ItemOwners(2589).total, 107, "the valid entries still count")
end)

test("more than ten characters: ten lines and a count of the rest", function()
	local store = { format = 1, chars = {} }
	for i = 1, 13 do store.chars[string.format("Alt%02d", i)] = { bags = { [0] = { [1] = "2589;" .. i } } } end
	start(nil, store)
	showTooltip(GameTooltip, 2, 0, { id = 2589 })
	local l, alts = lines(GameTooltip), 0
	for _, s in ipairs(l) do if s:find("^Alt") then alts = alts + 1 end end
	eq(alts, 10, "ten character lines")
	assert(has(l, "+3 more"), "the rest counted")
end)

test("the owners follow new data from this character and from the team", function()
	start()
	eq(HB.ItemOwners(2589).total, 107, "before")
	HaploBoxItems.team["Nyra"] = { stamp = 1, data = { bags = { [0] = { [1] = "2589;1000" } } } }
	HB.Notify("TeamItemsChanged", "Nyra")
	eq(HB.ItemOwners(2589).total, 1107, "after a team record")
end)

test("with the tooltip part off no lines are added, and the search still works", function()
	start({ modules = { itemowners = false } })
	showTooltip(GameTooltip, 2, 0, { id = 2589 })
	eq(#lines(GameTooltip), 0, "no lines")
	W.itemInfo = { [2589] = { "Linen Cloth", 1, 132889 } }
	HB.ShowItemSearch("linen")
	assert(HB.Test.ItemSearch():IsShown(), "search opens")
	assert(HB.Test.ItemSearch().rows[1]:IsShown(), "one result")
end)

test("the search finds items by name, and a name that loads later appears", function()
	start()
	W.itemInfo = { [2589] = { "Linen Cloth", 1, 132889 } }
	SlashCmdList.HAPLOBOX("find LINEN")
	local w = HB.Test.ItemSearch()
	assert(w:IsShown(), "open")
	local r = w.rows[1]
	eq(r.id, 2589, "found")
	assert(r.owners:GetText():find("107", 1, true), "total: " .. r.owners:GetText())
	assert(r.owners:GetText():find("Elya 40", 1, true), "owners")
	assert(r.owners:GetText():find("Account bank 23", 1, true), "account bank")
	-- item 2592 (Wool Cloth) is not loaded yet
	HaploBoxItems.chars["Haplo"].bags[0][9] = "2592;2"
	HB.Notify("ItemDataChanged", "bags")
	w.input:SetText("wool")
	advance(1)
	eq(#W.itemRequests > 0, true, "names asked for")
	assert(not (w.rows[2] and w.rows[2]:IsShown()) and w.rows[1].id ~= 2592, "not shown yet")
	W.itemInfo[2592] = { "Wool Cloth", 1, 132911 }
	fire("ITEM_DATA_LOAD_RESULT", 2592, true)
	advance(1)
	eq(w.rows[1].id, 2592, "shown once its name arrived")
end)

test("a name the game cannot load is asked for once, and the search then says nothing found", function()
	start()
	HaploBoxItems.chars["Haplo"].bags[0][9] = "2592;2"
	HaploBoxItems.chars["Haplo"].bags[0][10] = "2593"
	HB.Notify("ItemDataChanged", "bags")
	W.itemInfo = { [2589] = { "Linen Cloth", 1, 132889 }, [6948] = { "Hearthstone", 1, 134414 } }
	HB.ShowItemSearch("wool")
	local w = HB.Test.ItemSearch()
	eq(w.info:GetText(), "Loading item names...", "waiting for names")
	W.itemInfo[2592] = { "Wool Cloth", 1, 132911 }
	fire("ITEM_DATA_LOAD_RESULT", 2592, true)
	fire("ITEM_DATA_LOAD_RESULT", 2593, false)
	advance(1)
	eq(w.rows[1].id, 2592, "the loaded one found")
	w.input:SetText("zzz")
	HB.ShowItemSearch()
	advance(1)
	eq(w.info:GetText(), "Nothing found.", "no name still loading")
	local asks = 0
	for _, id in ipairs(W.itemRequests) do if id == 2593 then asks = asks + 1 end end
	eq(asks, 1, "the failed one asked for once")
end)

test("the team's record carries the class, and a bad class drops the record", function()
	start()
	local encode, decode = HB.Test.ItemRecordCodec()
	local key, _, rec = decode(encode("Elya", { class = "MAGE", scanned = { bags = 5 }, bags = { [0] = { [1] = "2589;4" } } }))
	eq(key .. "/" .. rec.class, "Elya/MAGE", "class kept")
	eq(decode("v1~k/Elya~t/5~x/mage"), nil, "lower case refused")
	eq(decode("v1~k/Elya~t/5~b/0/1=99999999999999;5"), nil, "an id beyond the item range refused")
end)

test("the window drags by itself, keeps the place, and closes with Esc", function()
	start()
	HB.ShowItemSearch()
	checkWindowDrag(HB.Test.ItemSearch(), "itemSearchPos")
end)

test("the owner lines are in the tooltip when the game shows it, and HaploBox shows it no second time", function()
	start()
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		local shows, atShow = 0, nil
		tip.Show = function(self) shows = shows + 1 atShow = has(lines(self), "Inventory | Total: 107") end
		showTooltip(tip, 2, 0, { id = 2589 })
		eq(shows, 1, "one Show, the game's own, after the post-calls")
		eq(atShow, true, "the lines are there by then")
	end
	local compared = 0
	ShoppingTooltip1.Show = function() compared = compared + 1 end
	showTooltip(ShoppingTooltip1, 2, 0, { id = 2589 })
	eq(#lines(ShoppingTooltip1), 0, "a comparison tooltip gets no owner lines")
	eq(compared, 1, "and is shown once")
end)
