-- The shared item info: the game is asked to load an item once per session, the
-- loading state is shared by every part, and the answer notifies them.

local heard
local function start()
	W.itemInfo, W.itemRequests = {}, {}
	heard = {}
	HB.NewModule("probeItems", { OnEnable = function(m)
		m:RegisterCallback("ItemInfoLoaded", function(id) heard[#heard + 1] = id end)
	end })
	login({ modules = { probeItems = true } }, standardTeam("Haplo"))
end

local function asks(id)
	local n = 0
	for _, x in ipairs(W.itemRequests or {}) do if x == id then n = n + 1 end end
	return n
end

test("two parts asking for the same item ask the game once and both see it loading", function()
	start()
	eq(HB.ItemInfo(2589), nil, "not loaded")
	eq(HB.ItemInfo("|Hitem:2589::::|h[x]|h"), nil, "a link of the same item")
	eq(asks(2589), 1, "asked once")
	eq(HB.ItemLoading(2589), true, "loading for every part")
	W.itemInfo[2589] = { "Linen Cloth", 1, 132889 }
	fire("ITEM_DATA_LOAD_RESULT", 2589, true)
	fire("ITEM_DATA_LOAD_RESULT", 2589, true)
	eq(HB.ItemLoading(2589), false, "answered")
	eq(#heard .. ":" .. tostring(heard[1]), "1:2589", "one notification")
	eq((HB.ItemInfo(2589)), "Linen Cloth", "name read")
	eq(asks(2589), 1, "never asked again")
end)

test("a missing or throwing loader leaves nothing loading, and an answer during the call settles it", function()
	start()
	C_Item.RequestLoadItemDataByID = nil
	HB.ItemInfo(3000)
	eq(HB.ItemLoading(3000), false, "no loader")
	C_Item.RequestLoadItemDataByID = function() error("refused") end
	HB.ItemInfo(3001)
	eq(HB.ItemLoading(3001), false, "the loader threw")
	C_Item.RequestLoadItemDataByID = function(id) fire("ITEM_DATA_LOAD_RESULT", id, true) end
	HB.ItemInfo(3002)
	eq(HB.ItemLoading(3002), false, "settled by the answer during the call")
	eq(#heard .. ":" .. tostring(heard[1]), "1:3002", "one notification")
	eq(#heard, 1, "the refused ones notified nothing")
end)

test("the item class comes from the instant info, nil when unreadable", function()
	start()
	C_Item.GetItemInfoInstant = function(id) if id == 1 then error("no") end return id, "", "", "", 1, 2, 7 end
	local c, s = HB.ItemClass(5)
	eq(c .. "," .. s, "2,7", "class and subclass")
	eq(HB.ItemClass(1), nil, "unreadable")
	C_Item.GetItemInfoInstant = nil
end)
