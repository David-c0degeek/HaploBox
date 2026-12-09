-- Quest windows: the game's quest, gossip, quest log and Legacy windows in our look,
-- with the part's switch, and the Legacy window skinned when the game loads it.

local function region(alpha)
	local r = CreateFrame("Frame")
	r.alpha = alpha or 1
	r.GetAlpha = function(self) return self.alpha end
	return r
end
local function plain(f) f.HasAnySecretAspect = function() return false end return f end

local function panel(name)
	local f = plain(CreateFrame("Frame", name))
	f.NineSlice, f.Bg, f.TopTileStreaks = region(), region(), region()
	f.Inset = CreateFrame("Frame")
	f.Inset.NineSlice, f.Inset.Bg = region(), region()
	f.TitleContainer = CreateFrame("Frame")
	f.TitleContainer.TitleText = CreateFrame("Frame")
	_G[name] = f
	return f
end

local function border()
	local b = CreateFrame("Frame")
	b.Border, b.TopDetail = region(), region()
	return b
end

-- the quest log inside the world map; the map and its canvas must stay untouched
local function questLog()
	WorldMapFrame = plain(CreateFrame("Frame", "WorldMapFrame"))
	WorldMapFrame.ScrollContainer = region()
	local f = plain(CreateFrame("Frame", "QuestMapFrame", WorldMapFrame))
	-- as in the game's QuestMapFrame.xml: the list's edge sits in its scroll frame
	f.QuestsFrame = CreateFrame("Frame")
	f.QuestsFrame.ScrollFrame = CreateFrame("Frame")
	f.QuestsFrame.ScrollFrame.BorderFrame = border()
	f.QuestsFrame.ScrollFrame.Background = region()
	f.QuestsFrame.DetailsFrame = CreateFrame("Frame")
	f.QuestsFrame.DetailsFrame.BorderFrame = border()
	f.QuestsFrame.DetailsFrame.Bg = region()
	f.DetailsFrame = f.QuestsFrame.DetailsFrame   -- the game's alias
	QuestMapFrame = f
end

local function windows()
	panel("QuestFrame")
	panel("GossipFrame")
	panel("QuestLogPopupDetailFrame")
	questLog()
	LegacySystemFrame = nil
end
windows()

local function on() login({ modules = { questwindows = true } }) end

-- our decorations: frames made with the window as parent
local made = {}
local createFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
	local f = createFrame(kind, name, parent, ...)
	if parent then made[parent] = (made[parent] or 0) + 1 end
	return f
end

test("switched off (the default): every window keeps the game's look", function()
	login({})
	eq(HB.GetModule("questwindows").enabled, false, "off")
	eq(QuestFrame.Bg.alpha, 1, "quest window")
	eq(GossipFrame.NineSlice.alpha, 1, "gossip window")
	eq(QuestMapFrame.QuestsFrame.ScrollFrame.BorderFrame.Border.alpha, 1, "quest log")
	eq(QuestFrame.hooks, nil, "no hook")
end)

test("on: the quest and gossip windows and a quest opened from the log in our look", function()
	on()
	for _, name in ipairs({ "QuestFrame", "GossipFrame", "QuestLogPopupDetailFrame" }) do
		local f = _G[name]
		eq(f.NineSlice.alpha, 0, name .. " edge")
		eq(f.Inset.Bg.alpha, 0, name .. " inset")
		eq(f.TitleContainer.TitleText.font, HB.Style.Font("bold"), name .. " title")
		eq(made[f], 1, name .. ": one decoration")
	end
	eq(QuestFrame.Bg.alpha, 0, "the quest window's stone background")
	eq(GossipFrame.Bg.alpha, 0, "the gossip window's stone background")
	-- the popup's Bg is the quest parchment (QuestFramePanelTemplate): the text sits on it
	eq(QuestLogPopupDetailFrame.Bg.alpha, 1, "the popup's parchment kept")
end)

test("the quest log: its own edge only, the world map untouched", function()
	on()
	local list = QuestMapFrame.QuestsFrame
	eq(list.ScrollFrame.BorderFrame.Border.alpha, 0, "its edge")
	eq(list.ScrollFrame.BorderFrame.TopDetail.alpha, 0, "its edge ornament")
	eq(list.DetailsFrame.BorderFrame.Border.alpha, 0, "the detail edge")
	eq(list.ScrollFrame.Background.alpha, 1, "its background kept")
	eq(list.DetailsFrame.Bg.alpha, 1, "the detail parchment kept")
	eq(made[QuestMapFrame], 1, "one decoration of its own")
	eq(made[WorldMapFrame], nil, "nothing on the map")
	eq(WorldMapFrame.ScrollContainer.alpha, 1, "the canvas untouched")
	eq(WorldMapFrame.hooks, nil, "no hook on the map")
end)

test("the Legacy window: skinned once when the game loads it, never loaded by us", function()
	local loads = 0
	C_AddOns.LoadAddOn = function() loads = loads + 1 end
	on()
	local f = panel("LegacySystemFrame")
	W.addonsLoaded = { Blizzard_LegacySystem = true }
	fire("ADDON_LOADED", "Blizzard_LegacySystem")
	fire("ADDON_LOADED", "Blizzard_LegacySystem")
	eq(f.Bg.alpha, 0, "skinned on its load")
	eq(#f.hooks.OnShow, 1, "once")
	eq(made[f], 1, "one decoration")
	eq(loads, 0, "never loaded by us")
	W.addonsLoaded = nil
end)

test("the Legacy window already loaded before HaploBox: skinned at once", function()
	local f = panel("LegacySystemFrame")
	W.addonsLoaded = { Blizzard_LegacySystem = true }
	on()
	eq(f.Bg.alpha, 0, "skinned")
	W.addonsLoaded = nil
end)

test("a window missing or refused leaves the others skinned; a style change repaints", function()
	GossipFrame = nil
	QuestFrame.Bg = nil
	on()
	eq(QuestFrame.NineSlice.alpha, 1, "required art missing: the game's look")
	eq(QuestLogPopupDetailFrame.NineSlice.alpha, 0, "the others skinned")
	HB.Notify("StyleChanged")
	eq(QuestLogPopupDetailFrame.NineSlice.alpha, 0, "still skinned after a style change")
	eq(#QuestLogPopupDetailFrame.hooks.OnShow, 1, "no second hook")
	eq(made[QuestLogPopupDetailFrame], 1, "no second decoration")
end)

test("switched off again: after the /reload the windows keep the game's look", function()
	on()
	eq(QuestFrame.Bg.alpha, 0, "on")
	HaploBoxDB.modules.questwindows = false
	windows()   -- the game makes its windows anew on a /reload
	reloadUI(1)
	eq(HB.GetModule("questwindows").enabled, false, "off")
	eq(QuestFrame.Bg.alpha, 1, "the game's look")
	eq(QuestFrame.hooks, nil, "no hook")
end)
