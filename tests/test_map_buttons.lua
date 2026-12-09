-- The minimap button bag: other addons' minimap buttons behind one button.

-- an addon button on the minimap (a LibDBIcon one when lib is given)
local function addonButton(name, lib)
	local b = CreateFrame("Button", name, Minimap)
	b:SetScript("OnClick", function() b.clicked = true end)
	if lib then lib.list[#lib.list + 1] = name lib.buttons[name] = b end
	return b
end

local function libDBIcon()
	local lib = { list = {}, buttons = {} }
	function lib:GetButtonList() return self.list end
	function lib:GetMinimapButton(name) return self.buttons[name] end
	function lib.RegisterCallback(_, _, fn) lib.created = fn end
	LibStub = function(name) if name == "LibDBIcon-1.0" then return lib end end
	return lib
end

local function children(list)
	function Minimap:GetChildren() return unpack(list) end
end

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { mapbuttons = true, minimap = true } end
	UIParent.width, UIParent.height = UIParent.width or 1920, UIParent.height or 1080
	login(db, standardTeam("Haplo"))
end

test("switched off (the default): nothing collected", function()
	local b = addonButton("SomeAddonMinimapButton")
	children({ b })
	start({ modules = {} })
	eq(HB.GetModule("mapbuttons").enabled, false, "off by default")
	eq(b:GetParent(), Minimap, "the button stays on the minimap")
end)

test("addon buttons go into the bag; the game's frames, pins and HaploBox's stay on the map", function()
	local lib = libDBIcon()
	local dbi = addonButton("LibDBIcon10_Questie", lib)
	local loose = addonButton("SomeAddonMinimapButton")
	local pin = addonButton("QuestieFrame12")
	local note = addonButton("HandyNotes_ZarPin3")
	local game = addonButton("MinimapZoomIn")
	local plain = CreateFrame("Frame", "SomeAddonOverlay", Minimap)   -- no click: not a button
	children({ dbi, loose, pin, note, game, plain })
	start()
	local bag, panel, collected = HB.Test.ButtonBag()
	eq(dbi:GetParent(), panel, "the LibDBIcon button collected")
	eq(loose:GetParent(), panel, "a plain addon button collected")
	for _, f in ipairs({ pin, note, game, plain }) do eq(f:GetParent(), Minimap, f:GetName() .. " stays on the map") end
	eq(#collected, 2, "two in the bag")
	eq(bag.count, 2, "counted")
	eq(panel:IsShown(), false, "the bag starts closed")
	bag.scripts.OnClick(bag)
	eq(panel:IsShown(), true, "a click opens it")
	bag.scripts.OnClick(bag)
	eq(panel:IsShown(), false, "another closes it")
	eq(dbi.scripts.OnClick ~= nil, true, "the addon's own click is kept")
end)

test("the bag sits with the buttons beside HaploBox's minimap", function()
	children({})
	start()
	local bag = HB.Test.ButtonBag()
	eq(bag:GetParent(), HaploBoxMinimap, "on the minimap frame")
	eq(bag.point[2], AddonCompartmentFrame, "under the addon compartment")
end)

test("without HaploBox's minimap the bag sits by the game's", function()
	children({})
	start({ modules = { mapbuttons = true } })
	local bag = HB.Test.ButtonBag()
	eq(bag.point[2], Minimap, "beside the game's minimap")
end)

test("a button its addon places again, or shows later, goes back into the bag", function()
	local lib = libDBIcon()
	local b = addonButton("LibDBIcon10_Details", lib)
	children({ b })
	start()
	local _, panel = HB.Test.ButtonBag()
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", 80, 0)   -- LibDBIcon puts it back on the rim
	eq(b.point[2], panel, "back in the bag")
	b:Hide()
	local bag = HB.Test.ButtonBag()
	eq(bag.count, 0, "hidden: not laid out")
	b:Show()
	eq(bag.count, 1, "shown again: in the bag")
end)

test("buttons made later join; in combat they wait until it ends", function()
	local lib = libDBIcon()
	children({})
	start()
	local bag, panel = HB.Test.ButtonBag()
	local late = addonButton("LibDBIcon10_Late", lib)
	W.combat = true
	lib.created()
	eq(late:GetParent(), Minimap, "not moved in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(late:GetParent(), panel, "collected after combat")
	eq(bag.count, 1, "counted")
end)

test("a protected LibDBIcon button stays where it is", function()
	local lib = libDBIcon()
	local b = addonButton("LibDBIcon10_Secure", lib)
	b.IsProtected = function() return true end
	children({ b })
	start()
	eq(b:GetParent(), Minimap, "not moved")
	eq(#select(3, HB.Test.ButtonBag()), 0, "not collected")
end)

test("the opened bag stays inside a small window with a low minimap", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 640, 480
	local lib = libDBIcon()
	for i = 1, 25 do addonButton("LibDBIcon10_B" .. i, lib) end
	children({})
	start({ minimapPos = { 360, 196 }, mbPerRow = 4 })
	local bag, panel = HB.Test.ButtonBag()
	bag.scripts.OnClick(bag)
	local l, b, w, h = HB.Unlock.RectOf(panel)
	eq(l >= 0 and l + w <= 640 and b >= 0 and b + h <= 480, true, "panel " .. l .. "," .. b .. " " .. w .. "x" .. h)
	UIParent.width, UIParent.height = width, height
end)

test("more buttons than the screen holds at the set width: more columns, then smaller, every one on screen", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 640, 480
	local lib = libDBIcon()
	local list = {}
	for i = 1, 60 do list[i] = addonButton(("LibDBIcon10_C%02d"):format(i), lib) end
	children({})
	start({ minimapPos = { 360, 196 }, mbPerRow = 4 })
	local bag, panel = HB.Test.ButtonBag()
	bag.scripts.OnClick(bag)
	local function inside(f, what)
		local l, b, w, h = HB.Unlock.RectOf(f)
		eq(l >= 0 and l + w <= 640 and b >= 0 and b + h <= 480, true, what .. " " .. l .. "," .. b .. " " .. w .. "x" .. h)
	end
	-- a button lies inside the panel when its cell does
	local function inPanel(f, what)
		local p = f.point
		eq(p[2] == panel and p[4] >= 0 and p[4] + 32 <= panel.width and p[5] <= 0 and -p[5] + 32 <= panel.height, true, what)
	end
	inside(panel, "60 buttons: the panel")
	inPanel(list[60], "the last button")
	eq(panel.scale, 1, "widened, not shrunk")
	for i = 61, 400 do addonButton(("LibDBIcon10_D%03d"):format(i), lib) end
	HB.Test.UpdateButtonBag()
	inside(panel, "400 buttons: the panel")
	inPanel(_G.LibDBIcon10_D400, "the last button")
	eq(panel.scale < 1, true, "shrunk to fit")
	UIParent.width, UIParent.height = width, height
end)

test("buttons per row", function()
	local lib = libDBIcon()
	local list = {}
	for i = 1, 7 do list[i] = addonButton("LibDBIcon10_A" .. i, lib) end
	children({})
	start({ mbPerRow = 4 })
	local _, panel = HB.Test.ButtonBag()
	eq(list[5].point[4] .. "," .. list[5].point[5], "4,-36", "the fifth starts the second row")
	eq(panel.width, 4 * 32 + 8, "four wide")
	eq(panel.height, 2 * 32 + 8, "two rows")
end)
