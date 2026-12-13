-- Own windows: the loot window and its event takeover of the game's LootFrame.

-- the game's loot window counting the events it is given; W.loot: the slots { name, texture,
-- quantity, quality, locked, kind, currency, questID, active, link }
local function lootGame(o)
	o = o or {}
	W.calls, W.gameEvents, W.loot, W.method = {}, {}, o.slots or {}, o.method or "group"
	local function log(s) W.calls[#W.calls + 1] = s end
	LootFrame = CreateFrame("Frame", "LootFrame")
	for _, e in ipairs({ "LOOT_OPENED", "LOOT_CLOSED" }) do LootFrame:RegisterEvent(e) end
	LootFrame:SetScript("OnEvent", function(_, e) W.gameEvents[#W.gameEvents + 1] = "LootFrame:" .. e end)
	LootFrame:Hide()
	Enum.LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 }
	Enum.ItemQuality = Enum.ItemQuality or {}
	Enum.ItemQuality.Common = 1
	Enum.LootMethod = o.enum and { Freeforall = 0, Roundrobin = 1, Masterlooter = 2, Group = 3 } or nil
	C_PartyInfo = C_PartyInfo or {}
	C_PartyInfo.GetLootMethod = function()
		if o.enum then return ({ freeforall = 0, master = 2, group = 3 })[W.method] end
		return W.method
	end
	GetNumLootItems = function() return #W.loot end
	GetLootSlotInfo = function(i)
		local s = W.loot[i]
		if s then return s.texture or 100 + i, s.name, s.quantity or 1, s.currency, s.quality, s.locked, s.questItem, s.questID, s.active end
	end
	GetLootSlotType = function(i) local s = W.loot[i] return s and (s.kind or 1) or 0 end
	GetLootSlotLink = function(i) return W.loot[i] and ("[" .. W.loot[i].name .. "]") end
	LootSlot = function(i)
		log("loot " .. i)
		if o.bind then fire("LOOT_BIND_CONFIRM", i) end   -- a bind-on-pickup item asks
	end
	CloseLoot = function() log("closeLoot") end
	IsFishingLoot = function() return o.fishing == true end
	CursorUpdate = function() W.cursor = "loot" end
	ResetCursor = function() W.cursor = nil end
	GameTooltip.SetLootItem = function(_, i) W.tip = "item " .. i end
	GameTooltip.SetLootCurrency = function(_, i) W.tip = "currency " .. i end
	CurrencyContainerUtil = { GetCurrencyContainerInfo = function(_, n, name, tex, q) return name .. " (c)", tex, n, q end }
	C_Item = C_Item or {}
	C_Item.GetItemQualityColor = function(q) return q / 10, 0, 0, "ff000000" end
	function SetItemButtonCount(b, n) b.shownCount = n end
	function SetItemButtonTexture(b, t) b.shownTexture = t end
	function SetItemButtonQuality(b, q) b.shownQuality = q end
	function SetItemButtonTextureVertexColor(b, r, g, bl) b.tint = { r, g, bl } end
	function SetItemButtonNormalTextureVertexColor() end
	function HandleModifiedItemClick(link) W.linked = link return true end
	ITEM_QUALITY1_DESC, ITEM_QUALITY4_DESC = "Common", "Epic"
	TEXTURE_ITEM_QUEST_BANG, TEXTURE_ITEM_QUEST_BORDER = "bang", "border"
	SOUNDKIT.UI_CONTAINER_ITEM_OPEN, SOUNDKIT.FISHING_REEL_IN, SOUNDKIT.LOOT_WINDOW_OPEN_EMPTY = 1, 2, 3
	PlaySound = function(s) W.sound = s end
	StaticPopup_Hide = function(which) log("hide " .. which) end
	W.cvars = W.cvars or {}
	W.cvars.lootUnderMouse = o.underMouse == true
	GetCursorPosition = function() return 400, 300 end
end

local function start(o, db)
	lootGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owLoot == nil then db.owLoot = true end
	login(db)
	advance(0.1)
end

local function ours() return HB.Test.OwnWindow("loot") end
local function ui() return HB.Test.Loot() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function gameGot() return table.concat(W.gameEvents, "|") end
local function row(i) return ui().rows[i] end
local function slots(n)
	local t = {}
	for i = 1, n do t[i] = { name = "Item " .. i, quality = 1 } end
	return t
end

test("loot: off (the default): the game's loot window keeps its events", function()
	lootGame({ slots = slots(1) })
	liveShowHide()
	login({ modules = { ownwindows = true } })
	fire("LOOT_OPENED", false, false)
	eq(gameGot(), "LootFrame:LOOT_OPENED", "the game's window")
	eq(shown(ours()), false, "not ours")
end)

test("loot: on, ours opens with a row per slot; the game's window hears nothing", function()
	start({ slots = {
		{ name = "Gold", kind = 2 },
		{ name = "Sword", quality = 4, quantity = 1 },
		{ name = "Marks", kind = 3, currency = 7, quantity = 5 },
		{ name = "Head", questID = 9, active = false, locked = true },
		{ name = "Tusk", questItem = true },
	} })
	fire("LOOT_OPENED", false, false)
	eq(gameGot(), "", "the game's window hears nothing")
	eq(shown(ours()), true, "ours shows")
	eq(row(2).name:GetText(), "Sword", "the item's name")
	eq(row(2).quality:GetText(), "Epic", "its quality")
	eq(row(1).quality:GetText(), "", "no quality for coin")
	eq(row(3).name:GetText(), "Marks (c)", "a currency through the game's container rule")
	eq(row(3).quality:GetText(), "", "no quality for a currency")
	eq(row(3).item.shownCount, 5, "its count")
	eq(row(4).quest.texture, "bang", "a quest it starts")
	eq(row(5).quest.texture, "border", "a quest item")
	eq(row(4).item.tint[2], 0, "locked: red")
	eq(row(2).item.tint[2], 1, "not locked")
	row(2).item.scripts.OnEnter(row(2).item)
	eq(W.tip, "item 2", "the item's tooltip")
	eq(W.cursor, "loot", "the game's cursor")
	row(3).item.scripts.OnEnter(row(3).item)
	eq(W.tip, "currency 3", "the currency's")
	row(3).item.scripts.OnLeave(row(3).item)
	eq(W.cursor, nil, "cursor reset")
end)

test("loot: a click loots its slot, a modified click links; taken slots leave a gap; changed slots repaint", function()
	start({ slots = slots(3) })
	fire("LOOT_OPENED", false, false)
	row(2).item.scripts.OnClick(row(2).item, "LeftButton")
	eq(calls(), "loot 2", "looted")
	W.modified = { CHATLINK = true }
	IsModifiedClick = function() return true end
	row(1).item.scripts.OnClick(row(1).item, "LeftButton")
	IsModifiedClick = function() return false end
	eq(W.linked, "[Item 1]", "linked")
	eq(calls(), "loot 2", "not looted")
	fire("LOOT_SLOT_CLEARED", 2)
	eq(shown(row(2)), false, "the taken slot hides")
	eq(shown(row(3)), true, "the next stays in place")
	W.loot[3].name = "Changed"
	fire("LOOT_SLOT_CHANGED", 3)
	eq(row(3).name:GetText(), "Changed", "repainted")
end)

test("loot: closing ours ends the loot once; the game's end closes ours without ending it again", function()
	start({ slots = slots(1) })
	fire("LOOT_OPENED", false, false)
	ours():Hide()
	eq(calls(), "closeLoot|hide LOOT_BIND", "closing ours closes the loot and its question")
	W.calls = {}
	fire("LOOT_CLOSED")
	eq(calls(), "", "the game's end after it: nothing more")
	fire("LOOT_OPENED", false, false)
	W.calls = {}
	fire("LOOT_CLOSED")
	eq(shown(ours()), false, "the game ended it: ours closes")
	eq(calls(), "hide LOOT_BIND", "without closing the loot again")
end)

test("loot: the sounds of the game's window", function()
	start({ slots = slots(1) })
	fire("LOOT_OPENED", false, true)
	eq(W.sound, SOUNDKIT.UI_CONTAINER_ITEM_OPEN, "from an item")
	fire("LOOT_CLOSED")
	W.sound = nil
	IsFishingLoot = function() return true end
	fire("LOOT_OPENED", false, false)
	eq(W.sound, SOUNDKIT.FISHING_REEL_IN, "fishing")
	fire("LOOT_CLOSED")
	IsFishingLoot = function() return false end
	W.loot = {}
	fire("LOOT_OPENED", false, false)
	eq(W.sound, SOUNDKIT.LOOT_WINDOW_OPEN_EMPTY, "empty")
end)

test("loot: its own place, or under the mouse with the game's setting", function()
	start({ slots = slots(1), underMouse = true })
	fire("LOOT_OPENED", false, false)
	local p = ours().point
	eq(p[1] .. " " .. p[3], "TOPLEFT BOTTOMLEFT", "anchored at the cursor")
	eq(p[4], 400 - 30, "x as the game's")
	eq(p[5], 350, "y not under 350, as the game's")
	fire("LOOT_CLOSED")
	W.cvars.lootUnderMouse = false
	fire("LOOT_OPENED", false, false)
	p = ours().point
	eq(p[4] == 370 and p[5] == 350, false, "its own place without the setting")
end)

test("loot: the switch waits while the game's loot window is open, then applies; off at once", function()
	lootGame({ slots = slots(1) })
	liveShowHide()
	login({ modules = { ownwindows = true } })
	fire("LOOT_OPENED", false, false)
	LootFrame:Show()
	W.gameEvents = {}
	HB.SetOption("owLoot", true)
	fire("LOOT_CLOSED")
	eq(gameGot(), "LootFrame:LOOT_CLOSED", "the open game window still hears its end")
	LootFrame:Hide()
	advance(0.1)
	W.gameEvents = {}
	fire("LOOT_OPENED", false, false)
	eq(gameGot(), "", "then ours takes the route")
	eq(shown(ours()), true, "ours")
	HB.SetOption("owLoot", false)
	eq(shown(ours()), false, "switched off: ours closes")
	eq(calls(), "closeLoot|hide LOOT_BIND", "ending the loot")
	fire("LOOT_OPENED", false, false)
	eq(gameGot(), "LootFrame:LOOT_OPENED", "the game's route is back at once")
end)

for _, enum in ipairs({ false, true }) do
	local form = enum and " (enum client)" or " (string client)"
	test("loot: master loot keeps the game's window; a change while a loot is open waits for its end" .. form, function()
		start({ slots = slots(2), enum = enum, method = "master" })
		W.gameEvents = {}
		fire("LOOT_OPENED", false, false)
		eq(gameGot(), "LootFrame:LOOT_OPENED", "master loot: the game's window")
		eq(shown(ours()), false, "not ours")
		fire("LOOT_CLOSED")
		W.method = "group"
		fire("PARTY_LOOT_METHOD_CHANGED")
		W.gameEvents = {}
		fire("LOOT_OPENED", false, false)
		eq(gameGot(), "", "back to group loot: ours")
		eq(shown(ours()), true, "ours shows")
		W.method = "master"
		fire("PARTY_LOOT_METHOD_CHANGED")
		W.calls = {}
		row(1).item.scripts.OnClick(row(1).item, "LeftButton")
		eq(calls(), "", "master loot came in while ours is open: no loot from ours")
		eq(shown(ours()), true, "ours stays until the loot ends")
		fire("LOOT_CLOSED")
		W.gameEvents = {}
		fire("LOOT_OPENED", false, false)
		eq(gameGot(), "LootFrame:LOOT_OPENED", "the next loot, before any timer: the game's window again")
		eq(shown(ours()), false, "not ours")
		LootFrame:Show()
		W.method = "group"
		fire("PARTY_LOOT_METHOD_CHANGED")
		W.gameEvents = {}
		fire("LOOT_CLOSED")
		eq(gameGot(), "LootFrame:LOOT_CLOSED", "group loot while the game's window is open: it hears its end")
		LootFrame:Hide()
		advance(0.1)
		W.gameEvents = {}
		fire("LOOT_OPENED", false, false)
		eq(gameGot(), "", "then ours again")
	end)
end

for _, how in ipairs({ "closed by the player", "ended by the game" }) do
	test("loot: master loot that came in while ours is open: the next loot goes to the game's window, " .. how, function()
		start({ slots = slots(1), method = "group" })
		fire("LOOT_OPENED", false, false)
		W.method = "master"
		fire("PARTY_LOOT_METHOD_CHANGED")
		if how == "closed by the player" then ours():Hide() end
		fire("LOOT_CLOSED")
		W.gameEvents = {}
		fire("LOOT_OPENED", false, false)
		eq(gameGot(), "LootFrame:LOOT_OPENED", "the game's window, at once")
		eq(shown(ours()), false, "not ours")
	end)
end

test("loot: a slot opened unavailable shows in its own place once it changes", function()
	start({ slots = slots(3) })
	W.loot[2].texture = false
	GetLootSlotType = function(i) return i == 2 and W.loot[2].texture == false and 0 or 1 end
	fire("LOOT_OPENED", false, false)
	eq(shown(row(2)), false, "unavailable: hidden")
	row(2).item.scripts.OnClick(row(2).item, "LeftButton")
	eq(calls(), "", "and not clickable")
	local below = row(3).point[5]
	W.loot[2].texture = 202
	fire("LOOT_SLOT_CHANGED", 2)
	eq(shown(row(2)), true, "shown once available")
	eq(row(2).name:GetText(), "Item 2", "painted")
	eq(row(3).point[5], below, "its neighbour stays in place")
	row(2).item.scripts.OnClick(row(2).item, "LeftButton")
	eq(calls(), "loot 2", "and clickable")
end)

test("loot: a new loot starts scrolled to the top; a change during it keeps the scroll", function()
	start({ slots = slots(12) })
	fire("LOOT_OPENED", false, false)
	local sf = ui().rows[1]:GetParent():GetParent()
	sf:SetVerticalScroll(180)
	fire("LOOT_SLOT_CHANGED", 4)
	eq(sf:GetVerticalScroll(), 180, "kept during the loot")
	fire("LOOT_CLOSED")
	fire("LOOT_OPENED", false, false)
	eq(sf:GetVerticalScroll(), 0, "the next loot at the top")
end)

test("loot: the bind-on-pickup answer (Loot) follows a click on ours, not someone else's LootSlot", function()
	W.confirmed = {}
	ConfirmLootSlot = function(i) table.insert(W.confirmed, i) end
	IsShiftKeyDown = function() return false end
	start({ slots = slots(2), bind = true }, { modules = { ownwindows = true, loot = true }, lootConfirm = true })
	fire("LOOT_OPENED", false, false)
	row(2).item.scripts.OnClick(row(2).item, "LeftButton")
	advance(0)
	eq(table.concat(W.confirmed, ","), "2", "my click on ours: answered")
	LootSlot(1)
	advance(0)
	eq(table.concat(W.confirmed, ","), "2", "a LootSlot call from elsewhere: the game asks")
end)
