-- Window look: game windows in our look by group (the quest group here: the quest,
-- gossip and Legacy windows; the quest log beside the world map left alone), each group on
-- its own switch that applies at once, and a load-on-demand window skinned when its addon
-- loads (after combat when that is in combat).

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

local function on(db)
	db = db or {}
	db.modules = { windowlook = true }
	if db.windowLookQuest == nil then db.windowLookQuest = true end
	login(db)
end

-- our decorations: frames made with the window as parent
local made, kids = {}, {}
local createFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
	local f = createFrame(kind, name, parent, ...)
	if parent then
		made[parent] = (made[parent] or 0) + 1
		kids[parent] = kids[parent] or {}
		table.insert(kids[parent], f)
	end
	return f
end

-- the window's own look-out for new pool members: its decoration's next tick
local function tick(f)
	for _, kid in ipairs(kids[f] or {}) do
		local update = kid.scripts and kid.scripts.OnUpdate
		if update then update(kid, 0.3) end
	end
end

test("the quest dialog's buttons and close button go with the group", function()
	local accept = CreateFrame("Button")
	for _, k in ipairs({ "Left", "Middle", "Right" }) do accept[k] = region() end
	accept.HasAnySecretAspect = function() return false end
	QuestFrameAcceptButton = accept
	local close = plain(CreateFrame("Button"))
	local normal = region()
	close.GetNormalTexture = function() return normal end
	QuestFrame.CloseButton = close
	on()
	eq(accept.Middle.alpha, 0, "accept in our look")
	eq(normal.alpha, 0, "close in our look")
	HB.SetOption("windowLookQuest", false)
	eq(accept.Middle.alpha, 1, "accept back")
	eq(normal.alpha, 1, "close back")
	QuestFrameAcceptButton, QuestFrame.CloseButton = nil, nil
end)

test("the quest dialog's scroll bar goes with the group", function()
	QuestDetailScrollFrame = CreateFrame("Frame")
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	QuestDetailScrollFrame.ScrollBar = CreateFrame("Frame")
	QuestDetailScrollFrame.ScrollBar.Track = track
	on()
	eq(track.Middle.alpha, 0, "in our look")
	HB.SetOption("windowLookQuest", false)
	eq(track.Middle.alpha, 1, "back")
	QuestDetailScrollFrame = nil
end)

local TRADE = { "MailFrame", "OpenMailFrame", "MerchantFrame", "TradeFrame", "PetitionFrame", "GuildRegistrarFrame",
	"TabardFrame", "ItemTextFrame", "BankFrame", "PetStableFrame" }

test("the trade group: off by default, then every window in our look; parchments kept; live switch", function()
	for _, name in ipairs(TRADE) do panel(name) end
	on()
	eq(MerchantFrame.Bg.alpha, 1, "off by default")
	HB.SetOption("windowLookTrade", true)
	for _, name in ipairs(TRADE) do
		eq(_G[name].NineSlice.alpha, 0, name .. " skinned")
		eq(made[_G[name]], 1, name .. ": one decoration")
	end
	eq(MerchantFrame.Bg.alpha, 0, "the merchant's stone background")
	eq(PetitionFrame.Bg.alpha, 1, "the charter's parchment kept")
	eq(GuildRegistrarFrame.Bg.alpha, 1, "the registrar's parchment kept")
	eq(QuestFrame.Bg.alpha, 0, "the quest group is its own switch")
	HB.SetOption("windowLookTrade", false)
	eq(MerchantFrame.Bg.alpha, 1, "off at once")
	eq(QuestFrame.Bg.alpha, 0, "the quest group stays")
	for _, name in ipairs(TRADE) do _G[name] = nil end
end)

test("the bank keeps the game's look while the bags part owns it", function()
	panel("BankFrame")
	BankFrame.Background = region()
	on({ windowLookTrade = true })
	eq(BankFrame.Bg.alpha, 0, "bags off: skinned")
	eq(BankFrame.Background.alpha, 0, "its tiled backdrop under ours")
	HB.SetOption("windowLookTrade", false)
	local bags = HB.GetModule("bags")
	local was = bags.enabled
	bags.enabled = true
	HB.SetOption("windowLookTrade", true)
	eq(BankFrame.Bg.alpha, 1, "bags on: the game's look")
	eq(made[BankFrame], 1, "no new decoration")
	bags.enabled = was
	BankFrame = nil
end)

test("cold login with the bags part on: the bank keeps the game's look", function()
	panel("BankFrame")
	login({ modules = { windowlook = true, bags = true }, windowLookTrade = true })
	eq(HB.GetModule("bags").enabled, true, "bags on")
	eq(BankFrame.Bg.alpha, 1, "the bank left to the bags part")
	BankFrame = nil
end)

local SOCIAL = { "FriendsFrame", "SocialUIFrame", "RaidParentFrame", "ChannelFrame", "CommunitiesFrame" }
local SYSTEM = { "DressUpFrame", "AddonList" }

local function button(middle)
	local b = plain(CreateFrame("Button"))
	for _, k in ipairs({ "Left", middle, "Right" }) do b[k] = region() end
	return b
end

-- the game menu (MainMenuFrameTemplate): a dialog border and header, its buttons from a pool
local function gameMenu(member)
	local f = plain(CreateFrame("Frame", "GameMenuFrame"))
	f.Border = region()
	f.Header = CreateFrame("Frame")
	f.Header.LeftBG, f.Header.RightBG, f.Header.CenterBG = region(), region(), region()
	f.Header.Text = CreateFrame("Frame")
	f.buttonPool = { EnumerateActive = function() return pairs({ [member] = true }) end }
	GameMenuFrame = f
	return f
end

test("the social and system groups: off by default, each on its own switch, live", function()
	for _, name in ipairs(SOCIAL) do panel(name) end
	for _, name in ipairs(SYSTEM) do panel(name) end
	W.addonsLoaded = { Blizzard_Channels = true, Blizzard_Communities = true }
	local add = button("Middle")
	FriendsFrameAddFriendButton = add
	SocialUIFrame.FriendsList = CreateFrame("Frame")
	SocialUIFrame.FriendsList.ActionButton = button("Center")
	CommunitiesFrame.InviteButton = button("Middle")
	AddonList.EnableAllButton = button("Center")
	AddonList.Dropdown = plain(CreateFrame("Button"))
	AddonList.Dropdown.Background, AddonList.Dropdown.Arrow = region(), region()
	CommunitiesFrame.MaximizeMinimizeFrame = CreateFrame("Frame")
	local maximize = plain(CreateFrame("Button"))
	local maxArt = region()
	maximize.GetNormalTexture = function() return maxArt end
	CommunitiesFrame.MaximizeMinimizeFrame.MaximizeButton = maximize
	SocialUIFrame.FriendsList.FilterBar = CreateFrame("Frame")
	SocialUIFrame.FriendsList.FilterBar.SearchBar = plain(CreateFrame("EditBox"))
	SocialUIFrame.FriendsList.FilterBar.SearchBar.Background = region()
	AddonList.SearchBox = button("Middle")
	AddonList.ForceLoad = plain(CreateFrame("CheckButton"))
	AddonList.ForceLoad.NormalTexture, AddonList.ForceLoad.CheckedTexture = region(), region()
	local menuButton = button("Center")
	local menu = gameMenu(menuButton)
	on()
	eq(FriendsFrame.Bg.alpha + DressUpFrame.Bg.alpha, 2, "off by default")
	HB.SetOption("windowLookSocial", true)
	for _, name in ipairs(SOCIAL) do eq(_G[name].NineSlice.alpha, 0, name .. " skinned") end
	eq(add.Middle.alpha, 0, "the friends window's button")
	eq(SocialUIFrame.FriendsList.ActionButton.Center.alpha, 0, "the social window's red Add Friend button")
	eq(CommunitiesFrame.InviteButton.Middle.alpha, 0, "the guild window's invite button")
	eq(maxArt.alpha, 0, "the guild window's maximize button")
	eq(SocialUIFrame.FriendsList.FilterBar.SearchBar.Background.alpha, 0, "the social window's search bar")
	eq(DressUpFrame.Bg.alpha, 1, "the system group is its own switch")
	HB.SetOption("windowLookSystem", true)
	for _, name in ipairs(SYSTEM) do eq(_G[name].NineSlice.alpha, 0, name .. " skinned") end
	eq(AddonList.EnableAllButton.Center.alpha, 0, "the add-on list's red buttons")
	eq(AddonList.Dropdown.Background.alpha, 0, "the add-on list's drop-down")
	eq(AddonList.SearchBox.Middle.alpha, 0, "the add-on list's search box")
	eq(AddonList.ForceLoad.NormalTexture.alpha + AddonList.ForceLoad.CheckedTexture.alpha, 0, "the add-on list's tick box")
	eq(menu.Border.alpha + menu.Header.CenterBG.alpha, 0, "the game menu's border and header")
	eq(menu.Header.Text.font, HB.Style.Font("bold"), "its title in our font")
	eq(menuButton.Center.alpha, 0, "its pooled buttons")
	HB.SetOption("windowLookSocial", false)
	eq(FriendsFrame.Bg.alpha, 1, "social off at once")
	eq(add.Middle.alpha, 1, "its button back")
	eq(DressUpFrame.Bg.alpha, 0, "system stays")
	for _, name in ipairs(SOCIAL) do _G[name] = nil end
	for _, name in ipairs(SYSTEM) do _G[name] = nil end
	FriendsFrameAddFriendButton, W.addonsLoaded, GameMenuFrame = nil, nil, nil
end)

test("the guild and communities window loaded later is skinned when it loads", function()
	on({ windowLookSocial = true })
	local f = panel("CommunitiesFrame")
	eq(f.Bg.alpha, 1, "not there yet")
	W.addonsLoaded = { Blizzard_Communities = true }
	fire("ADDON_LOADED", "Blizzard_Communities")
	eq(f.Bg.alpha, 0, "skinned on load")
	CommunitiesFrame, W.addonsLoaded = nil, nil
end)

test("switched off (the default): every window keeps the game's look", function()
	login({})
	eq(HB.GetModule("windowlook").enabled, false, "off")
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

test("on: the quest log beside the world map keeps the game's look, the map untouched", function()
	on()
	local list = QuestMapFrame.QuestsFrame
	eq(list.ScrollFrame.BorderFrame.Border.alpha, 1, "its edge")
	eq(list.DetailsFrame.BorderFrame.Border.alpha, 1, "the detail edge")
	eq(made[QuestMapFrame], nil, "no decoration")
	eq(made[WorldMapFrame], nil, "nothing on the map")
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
	HaploBoxDB.modules.windowlook = false
	windows()   -- the game makes its windows anew on a /reload
	reloadUI(1)
	eq(HB.GetModule("windowlook").enabled, false, "off")
	eq(QuestFrame.Bg.alpha, 1, "the game's look")
	eq(QuestFrame.hooks, nil, "no hook")
end)

test("the part on with the quest group switched off: nothing is skinned", function()
	on({ windowLookQuest = false })
	eq(QuestFrame.Bg.alpha, 1, "the game's look")
	eq(made[QuestFrame], nil, "no decoration")
end)

test("a group switch applies at once: on skins its windows, off puts them back", function()
	on({ windowLookQuest = false })
	HB.SetOption("windowLookQuest", true)
	eq(QuestFrame.Bg.alpha, 0, "on at once")
	eq(QuestFrame.TitleContainer.TitleText.font, HB.Style.Font("bold"), "our title font")
	HB.SetOption("windowLookQuest", false)
	eq(QuestFrame.Bg.alpha, 1, "off at once: the game's art back")
	eq(QuestFrame.TitleContainer.TitleText.font ~= HB.Style.Font("bold"), true, "the game's title font back")
	QuestFrame.Bg.alpha = 1
	for _, fn in ipairs(QuestFrame.hooks.OnShow) do fn(QuestFrame) end
	eq(QuestFrame.Bg.alpha, 1, "a show while off paints nothing")
	HB.SetOption("windowLookQuest", true)
	eq(QuestFrame.Bg.alpha, 0, "on again")
	eq(made[QuestFrame], 1, "still one decoration")
end)

test("a load-on-demand window loading in combat is skinned when combat ends", function()
	on()
	local f = panel("LegacySystemFrame")
	W.addonsLoaded = { Blizzard_LegacySystem = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_LegacySystem")
	HB.Notify("StyleChanged")
	eq(f.Bg.alpha, 1, "untouched in combat, though not protected, a style change included")
	eq(made[f], nil, "nothing of ours on it yet")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.Bg.alpha, 0, "skinned once combat ends")
	eq(made[f], 1, "one decoration")
	W.addonsLoaded = nil
end)


test("the group switched off while a window waits for combat to end: the window stays untouched", function()
	on()
	local f = panel("LegacySystemFrame")
	W.addonsLoaded = { Blizzard_LegacySystem = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_LegacySystem")
	HB.SetOption("windowLookQuest", false)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.Bg.alpha, 1, "the game's look")
	eq(made[f], nil, "nothing of ours")
	W.addonsLoaded = nil
end)

-- a panel button (UIPanelButtonTemplate)
local function panelButton()
	local b = plain(CreateFrame("Button"))
	b.Left, b.Middle, b.Right = region(), region(), region()
	return b
end

test("the macro, clock and click-binding windows join the system group when their addons load", function()
	on({ windowLookSystem = true })
	local macro, clock, binds = panel("MacroFrame"), panel("TimeManagerFrame"), panel("ClickBindingFrame")
	MacroSaveButton = panelButton()
	clock.AlarmTimeFrame = CreateFrame("Frame")
	clock.AlarmTimeFrame.HourDropdown = plain(CreateFrame("Button"))
	clock.AlarmTimeFrame.HourDropdown.Background = region()
	binds.SaveButton = panelButton()
	eq(macro.Bg.alpha + clock.Bg.alpha + binds.Bg.alpha, 3, "not loaded: untouched")
	W.addonsLoaded = { Blizzard_MacroUI = true, Blizzard_TimeManager = true, Blizzard_ClickBindingUI = true }
	fire("ADDON_LOADED", "Blizzard_MacroUI")
	fire("ADDON_LOADED", "Blizzard_TimeManager")
	fire("ADDON_LOADED", "Blizzard_ClickBindingUI")
	eq(macro.Bg.alpha + clock.Bg.alpha + binds.Bg.alpha, 0, "each skinned as its addon loads")
	eq(MacroSaveButton.Middle.alpha, 0, "the macro window's buttons")
	eq(clock.AlarmTimeFrame.HourDropdown.Background.alpha, 0, "the clock's alarm drop-downs")
	eq(binds.SaveButton.Middle.alpha, 0, "the click-binding window's buttons")
	HB.SetOption("windowLookSystem", false)
	eq(macro.Bg.alpha + clock.Bg.alpha + binds.Bg.alpha, 3, "off: back at once")
	MacroFrame, TimeManagerFrame, ClickBindingFrame, MacroSaveButton, W.addonsLoaded = nil, nil, nil, nil, nil
end)

test("the trainers group: off in the shipped defaults, its own switch, the trainer skinned when it loads", function()
	on()
	eq(HB.db.windowLookProfessions, false, "off by default")
	local trainer = panel("ClassTrainerFrame")
	trainer.TrainButton = panelButton()
	W.addonsLoaded = { Blizzard_TrainerUI = true }
	fire("ADDON_LOADED", "Blizzard_TrainerUI")
	eq(trainer.Bg.alpha, 1, "group off: the game's look")
	HB.SetOption("windowLookProfessions", true)
	eq(trainer.Bg.alpha + trainer.TrainButton.Middle.alpha, 0, "on: skinned with its Train button")
	eq(QuestFrame.Bg.alpha, 0, "the quest group unaffected")
	HB.SetOption("windowLookProfessions", false)
	eq(trainer.Bg.alpha, 1, "off: back at once")
	ClassTrainerFrame, W.addonsLoaded = nil, nil
end)

test("the trainer loading in combat: skinned after combat, unless its group was switched off meanwhile", function()
	on({ windowLookProfessions = true })
	local trainer = panel("ClassTrainerFrame")
	W.addonsLoaded = { Blizzard_TrainerUI = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_TrainerUI")
	eq(trainer.Bg.alpha, 1, "untouched in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(trainer.Bg.alpha, 0, "skinned once combat ends")
	ClassTrainerFrame = nil
	on({ windowLookProfessions = true })
	local again = panel("ClassTrainerFrame")
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_TrainerUI")
	HB.SetOption("windowLookProfessions", false)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(again.Bg.alpha, 1, "switched off before combat ended: the game's look")
	eq(made[again], nil, "nothing of ours")
	ClassTrainerFrame, W.addonsLoaded = nil, nil
end)

-- a large side tab (LargeSideTabButtonTemplate), shown selected or not
local function sideTab(selected)
	local t = plain(CreateFrame("Frame"))
	t.Background, t.SelectedTexture = region(), region()
	t.SelectedTexture.IsShown = function() return selected end
	return t
end

test("the inspect and item windows group: off by default, each window on its addon's load", function()
	on()
	eq(HB.db.windowLookCharacter, false, "off by default")
	local inspect, sockets, upgrade = panel("InspectFrame"), panel("ItemSocketingFrame"), panel("ItemUpgradeFrame")
	inspect.ModeTabs = CreateFrame("Frame")
	inspect.ModeTabs.CharacterTab = sideTab(true)
	sockets.SocketingContainer = CreateFrame("Frame")
	sockets.SocketingContainer.ApplySocketsButton = panelButton()
	upgrade.ItemInfo = CreateFrame("Frame")
	upgrade.ItemInfo.Dropdown = plain(CreateFrame("Button"))
	upgrade.ItemInfo.Dropdown.Background = region()
	W.addonsLoaded = { Blizzard_InspectUI = true, Blizzard_ItemSocketingUI = true, Blizzard_ItemUpgradeUI = true }
	fire("ADDON_LOADED", "Blizzard_InspectUI")
	eq(inspect.Bg.alpha, 1, "group off: the game's look")
	HB.SetOption("windowLookCharacter", true)
	eq(inspect.Bg.alpha + sockets.Bg.alpha + upgrade.Bg.alpha, 0, "on: all three skinned")
	eq(inspect.ModeTabs.CharacterTab.Background.alpha, 0, "inspect's side tabs")
	eq(sockets.SocketingContainer.ApplySocketsButton.Middle.alpha, 0, "the socketing Apply button")
	eq(upgrade.ItemInfo.Dropdown.Background.alpha, 0, "the upgrade level drop-down")
	HB.SetOption("windowLookCharacter", false)
	eq(inspect.Bg.alpha + inspect.ModeTabs.CharacterTab.Background.alpha, 2, "off: back at once")
	InspectFrame, ItemSocketingFrame, ItemUpgradeFrame, W.addonsLoaded = nil, nil, nil, nil
end)

test("inspecting in combat: the inspect window is skinned when combat ends", function()
	on({ windowLookCharacter = true })
	local inspect = panel("InspectFrame")
	W.addonsLoaded = { Blizzard_InspectUI = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_InspectUI")
	eq(inspect.Bg.alpha, 1, "untouched in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(inspect.Bg.alpha, 0, "skinned once combat ends")
	InspectFrame, W.addonsLoaded = nil, nil
end)

test("the profession window joins the trainers group: side tabs keep their state, the recipe page's controls skinned", function()
	on({ windowLookProfessions = true })
	local prof = panel("ProfessionsFrame")
	local selected, unused = sideTab(true), sideTab(false)
	for _, t in ipairs({ selected, unused }) do
		t.shows = 0
		for _, m in ipairs({ "Show", "Hide", "SetShown" }) do t[m] = function(self) self.shows = self.shows + 1 end end
	end
	prof.Professions1Tab, prof.Professions7Tab = selected, unused
	prof.CraftingPage = CreateFrame("Frame")
	prof.CraftingPage.CreateButton = plain(CreateFrame("Button"))
	for _, k in ipairs({ "Left", "Center", "Right" }) do prof.CraftingPage.CreateButton[k] = region() end
	prof.CraftingPage.RecipeList = CreateFrame("Frame")
	prof.CraftingPage.RecipeList.SearchBox = panelButton()
	W.addonsLoaded = { Blizzard_Professions = true }
	fire("ADDON_LOADED", "Blizzard_Professions")
	eq(prof.Bg.alpha, 0, "skinned on its addon's load")
	eq(selected.Background.alpha + unused.Background.alpha, 0, "both side tabs in our look")
	eq(selected.shows .. "/" .. unused.shows, "0/0", "neither tab shown or hidden by us: the unused one stays hidden")
	eq(prof.CraftingPage.CreateButton.Center.alpha, 0, "the red Create button")
	eq(prof.CraftingPage.RecipeList.SearchBox.Middle.alpha, 0, "the recipe search box")
	HB.SetOption("windowLookProfessions", false)
	eq(prof.Bg.alpha + selected.Background.alpha + prof.CraftingPage.CreateButton.Center.alpha, 3, "off: back at once")
	ProfessionsFrame, W.addonsLoaded = nil, nil
end)

test("the collections group: off by default; the journal skinned on load with its page controls", function()
	on()
	eq(HB.db.windowLookCollections, false, "off by default")
	local journal = panel("CollectionsJournal")
	journal.TabContainer = CreateFrame("Frame")
	journal.TabContainer.MountsTab = sideTab(true)
	MountJournal = CreateFrame("Frame")
	MountJournal.MountButton = panelButton()
	MountJournal.searchBox = panelButton()
	MountJournal.FilterDropdown = plain(CreateFrame("Button"))
	MountJournal.FilterDropdown.Background = region()
	W.addonsLoaded = { Blizzard_Collections = true }
	fire("ADDON_LOADED", "Blizzard_Collections")
	eq(journal.Bg.alpha, 1, "group off: the game's look")
	HB.SetOption("windowLookCollections", true)
	eq(journal.Bg.alpha + journal.TabContainer.MountsTab.Background.alpha, 0, "on: the journal and its side tabs")
	eq(MountJournal.MountButton.Middle.alpha + MountJournal.searchBox.Middle.alpha + MountJournal.FilterDropdown.Background.alpha, 0,
		"a page's button, search box and filter, found by its global name")
	HB.SetOption("windowLookCollections", false)
	eq(journal.Bg.alpha + MountJournal.MountButton.Middle.alpha, 2, "off: back at once")
	CollectionsJournal, MountJournal, W.addonsLoaded = nil, nil, nil
end)

test("the collections journal is protected: nothing of ours on it or its pages in combat, all of it after", function()
	on({ windowLookCollections = true })
	local journal = panel("CollectionsJournal")
	journal.IsProtected = function() return true end
	MountJournal = CreateFrame("Frame")
	MountJournal.MountButton = panelButton()
	W.addonsLoaded = { Blizzard_Collections = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_Collections")
	HB.Notify("StyleChanged")
	eq(journal.Bg.alpha + MountJournal.MountButton.Middle.alpha, 2, "nothing faded in combat")
	eq(made[journal], nil, "no decoration on the journal")
	eq(made[MountJournal.MountButton], nil, "none on a page control")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(journal.Bg.alpha + MountJournal.MountButton.Middle.alpha, 0, "both skinned once combat ends")
	CollectionsJournal, MountJournal, W.addonsLoaded = nil, nil, nil
end)

-- the auction house window, with its scale read as the game reads it
local function auctionHouse()
	local f = panel("AuctionHouseFrame")
	f.GetScale = function(self) return self.scale or 1 end
	f.SearchBar = CreateFrame("Frame")
	f.SearchBar.SearchButton = panelButton()
	f.ItemSellFrame = CreateFrame("Frame")
	f.ItemSellFrame.PostButton = panelButton()
	return f
end

test("the auction house joins the trade group when its addon loads; no other auction window: skinned", function()
	on({ windowLookTrade = true })
	local f = auctionHouse()
	eq(f.Bg.alpha, 1, "not loaded: untouched")
	W.addonsLoaded = { Blizzard_AuctionHouseUI = true }
	fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha + f.ItemSellFrame.PostButton.Middle.alpha, 0,
		"the window, its search button and a nested sell button")
	f:SetScale(1)
	eq(f.Bg.alpha, 0, "the same scale again: still ours")
	HB.SetOption("windowLookTrade", false)
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 2, "group off: back at once")
	AuctionHouseFrame, W.addonsLoaded = nil, nil
end)

test("the auction house parked off screen by another addon's window keeps the game's look until it shows again", function()
	on({ windowLookTrade = true })
	local f = auctionHouse()
	f:SetScale(0.001)
	W.addonsLoaded = { Blizzard_AuctionHouseUI = true }
	fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
	HB.Notify("StyleChanged")
	eq(f.Bg.alpha, 1, "loaded while parked: the game's look")
	eq(made[f], nil, "nothing of ours on it")
	f:SetScale(1)
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 0, "shown again: ours")
	f:SetScale(0.001)
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 2, "parked while shown: back in the game's look")
	HB.Notify("StyleChanged")
	eq(f.Bg.alpha, 1, "a style change does not paint it while parked")
	f:SetScale(0.001)
	eq(f.Bg.alpha, 1, "parked again: nothing changes")
	HB.SetOption("windowLookTrade", false)
	f:SetScale(1)
	eq(f.Bg.alpha, 1, "shown with the group off: the game's look")
	HB.SetOption("windowLookTrade", true)
	eq(f.Bg.alpha, 0, "group on while shown: ours")
	AuctionHouseFrame, W.addonsLoaded = nil, nil
end)

test("the auction house with an unreadable scale is not painted", function()
	on({ windowLookTrade = true })
	local f = auctionHouse()
	f.GetScale = function() error("no scale") end
	W.addonsLoaded = { Blizzard_AuctionHouseUI = true }
	fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
	eq(f.Bg.alpha, 1, "unknown: the game's look")
	f.GetScale = function(self) return self.scale or 1 end
	f:SetScale(1)
	eq(f.Bg.alpha, 0, "readable and shown: ours")
	f.GetScale = function() error("no scale") end
	f:SetScale(0.001)
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 2, "skinned, then unreadable: back in the game's look")
	f.GetScale = function(self) return self.scale or 1 end
	f:SetScale(1)
	eq(f.Bg.alpha, 0, "readable and shown again: ours")
	f.GetScale = function() error("no scale") end
	HB.Notify("StyleChanged")
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 2, "a style change that cannot read the scale: the game's look")
	f.GetScale = function(self) return self.scale or 1 end
	f:SetScale(1)
	eq(f.Bg.alpha + f.SearchBar.SearchButton.Middle.alpha, 0, "readable and shown after that: ours")
	f:SetScale(0.001)
	HB.Notify("StyleChanged")
	f:SetScale(1)
	eq(f.Bg.alpha, 0, "parked, a style change, shown again: ours")
	AuctionHouseFrame, W.addonsLoaded = nil, nil
end)

test("the auction house loaded in combat waits for the end of combat, also when it shows again in combat", function()
	on({ windowLookTrade = true })
	local f = auctionHouse()
	f:SetScale(0.001)
	W.addonsLoaded = { Blizzard_AuctionHouseUI = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
	eq(f.Bg.alpha, 1, "loaded in combat: untouched")
	f:SetScale(1)
	eq(f.Bg.alpha, 1, "shown in combat while the load waits: untouched")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.Bg.alpha, 0, "combat over: ours")
	AuctionHouseFrame, W.addonsLoaded = nil, nil
end)

-- a tab system's tab (TabSystemButtonArtTemplate), selected when its Left is hidden
local function systemTab(selected)
	local t = plain(CreateFrame("Button"))
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive" }) do t[k] = region() end
	if selected then t.Left:Hide() end
	return t
end
local function tabPool(...)
	local p = { active = {} }
	for _, m in ipairs({ ... }) do p.active[m] = true end
	p.EnumerateActive = function(self) return pairs(self.active) end
	return p
end

local function playerSpells()
	local f = panel("PlayerSpellsFrame")
	f.TabSystem = CreateFrame("Frame")
	f.TabSystem.tabPool = tabPool(systemTab(true), systemTab(false))
	f.SpellBookFrame = CreateFrame("Frame")
	f.SpellBookFrame.CategoryTabSystem = CreateFrame("Frame")
	f.SpellBookFrame.CategoryTabSystem.tabPool = tabPool(systemTab(true))
	f.SpellBookFrame.SearchBox = panelButton()
	f.TalentsFrame = CreateFrame("Frame")
	f.TalentsFrame.ApplyButton = panelButton()
	f.TalentsFrame.TabSystem = CreateFrame("Frame")
	f.TalentsFrame.TabSystem.tabPool = tabPool(systemTab(true), systemTab(false))
	return f
end
local function poolAlpha(p)
	local sum = 0
	for t in pairs(p.active) do sum = sum + t.Left.alpha + t.LeftActive.alpha end
	return sum
end

test("the spells group: off by default; the spellbook and talents window skinned on load with its tab bars", function()
	on()
	eq(HB.db.windowLookSpells, false, "off by default")
	local f = playerSpells()
	W.addonsLoaded = { Blizzard_PlayerSpells = true }
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(f.Bg.alpha, 1, "group off: the game's look")
	HB.SetOption("windowLookSpells", true)
	eq(f.Bg.alpha + poolAlpha(f.TabSystem.tabPool) + poolAlpha(f.SpellBookFrame.CategoryTabSystem.tabPool)
		+ poolAlpha(f.TalentsFrame.TabSystem.tabPool), 0, "on: the window and the pooled tabs of all three bars, selected or not")
	eq(f.SpellBookFrame.SearchBox.Middle.alpha + f.TalentsFrame.ApplyButton.Middle.alpha, 0, "the search box and the Apply button")
	local late = systemTab(false)
	f.SpellBookFrame.CategoryTabSystem.tabPool.active[late] = true
	tick(f)
	eq(late.Left.alpha, 0, "a tab the game adds later: ours on the next tick")
	HB.SetOption("windowLookSpells", false)
	eq(f.Bg.alpha + late.Left.alpha + f.TalentsFrame.ApplyButton.Middle.alpha, 3, "off: back at once")
	eq(poolAlpha(f.TabSystem.tabPool) + poolAlpha(f.TalentsFrame.TabSystem.tabPool), 8, "every bar's tabs back")
	PlayerSpellsFrame, W.addonsLoaded = nil, nil
end)

test("the spellbook and talents window protected in combat: nothing of ours until combat ends, a new tab too", function()
	on({ windowLookSpells = true })
	local f = playerSpells()
	f.IsProtected = function() return true end
	W.addonsLoaded = { Blizzard_PlayerSpells = true }
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(f.Bg.alpha, 0, "out of combat: ours")
	local late = systemTab(false)
	f.TabSystem.tabPool.active[late] = true
	W.combat = true
	tick(f)
	eq(late.Left.alpha, 1, "a tab added in combat waits")
	W.combat = false
	tick(f)
	eq(late.Left.alpha, 0, "after combat: ours on the next tick")
	PlayerSpellsFrame, W.addonsLoaded = nil, nil
	local g = playerSpells()
	g.IsProtected = function() return true end
	W.addonsLoaded = { Blizzard_PlayerSpells = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	HB.Notify("StyleChanged")
	eq(g.Bg.alpha + poolAlpha(g.TabSystem.tabPool), 1 + 4, "loaded in combat: nothing faded")
	eq(made[g], nil, "nothing made on it")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(g.Bg.alpha + poolAlpha(g.TabSystem.tabPool), 0, "combat over: ours")
	PlayerSpellsFrame, W.addonsLoaded = nil, nil
end)

test("customer orders and a linked recipe join the trainers and professions group, each on its own addon's load", function()
	on({ windowLookProfessions = true })
	local professions, recipe, orders = panel("ProfessionsFrame"), panel("InspectRecipeFrame"), panel("ProfessionsCustomerOrdersFrame")
	local close = plain(CreateFrame("Button"))
	local normal = region()
	close.GetNormalTexture = function() return normal end
	recipe.CloseButton = close
	orders.BrowseOrders = CreateFrame("Frame")
	orders.BrowseOrders.SearchBar = CreateFrame("Frame")
	orders.BrowseOrders.SearchBar.SearchBox = panelButton()
	orders.Form = CreateFrame("Frame")
	orders.Form.PaymentContainer = CreateFrame("Frame")
	orders.Form.PaymentContainer.ListOrderButton = panelButton()
	W.addonsLoaded = { Blizzard_Professions = true }
	fire("ADDON_LOADED", "Blizzard_Professions")
	eq(professions.Bg.alpha + recipe.Bg.alpha + normal.alpha, 0, "the professions addon: its window and the recipe window with its close button")
	eq(orders.Bg.alpha, 1, "customer orders waits for its own addon")
	W.addonsLoaded.Blizzard_ProfessionsCustomerOrders = true
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_ProfessionsCustomerOrders")
	eq(orders.Bg.alpha, 1, "loaded in combat: untouched")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(orders.Bg.alpha + orders.BrowseOrders.SearchBar.SearchBox.Middle.alpha
		+ orders.Form.PaymentContainer.ListOrderButton.Middle.alpha, 0, "after combat: the window, its search box and a form button")
	HB.SetOption("windowLookProfessions", false)
	eq(recipe.Bg.alpha + normal.alpha + orders.Bg.alpha + orders.Form.PaymentContainer.ListOrderButton.Middle.alpha, 4, "off: back at once")
	ProfessionsFrame, InspectRecipeFrame, ProfessionsCustomerOrdersFrame, W.addonsLoaded = nil, nil, nil, nil
end)

test("the transmogrifier joins the collections group on its addon's load; its selected tab bar stays the game's", function()
	on({ windowLookCollections = true })
	local f = panel("TransmogFrame")
	local selected = systemTab(true)
	selected.SelectedHighlight = CreateFrame("Frame")
	selected.SelectedHighlight.Highlight = region()
	f.WardrobeCollection = CreateFrame("Frame")
	f.WardrobeCollection.TabHeaders = CreateFrame("Frame")
	f.WardrobeCollection.TabHeaders.tabPool = tabPool(selected, systemTab(false))
	f.OutfitCollection = CreateFrame("Frame")
	f.OutfitCollection.SaveOutfitButton = button("Center")
	f.WardrobeCollection.TabContent = CreateFrame("Frame")
	f.WardrobeCollection.TabContent.ItemsFrame = CreateFrame("Frame")
	local search = plain(CreateFrame("EditBox"))
	search.Background = region()
	f.WardrobeCollection.TabContent.ItemsFrame.SearchBox = search
	W.addonsLoaded = { Blizzard_Transmog = true }
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_Transmog")
	eq(f.Bg.alpha, 1, "loaded in combat: untouched")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.Bg.alpha + poolAlpha(f.WardrobeCollection.TabHeaders.tabPool), 0, "the window and its pooled tabs")
	eq(f.OutfitCollection.SaveOutfitButton.Center.alpha + search.Background.alpha, 0, "a red button and a one-piece search box")
	eq(selected.SelectedHighlight.Highlight.alpha, 1, "the selected tab's own bar is not faded")
	eq(selected.SelectedHighlight:IsShown(), true, "and still shown")
	HB.SetOption("windowLookCollections", false)
	eq(f.Bg.alpha + poolAlpha(f.WardrobeCollection.TabHeaders.tabPool) + search.Background.alpha, 6, "off: back at once")
	TransmogFrame, W.addonsLoaded = nil, nil
end)

test("the loot and help windows join the system group: their own art faded, the loot window not moved", function()
	local loot = plain(CreateFrame("Frame", "LootFrame"))
	loot.NineSlice, loot.Bg = region(), region()
	loot.TitleContainer = CreateFrame("Frame")
	loot.TitleContainer.TitleText = CreateFrame("Frame")
	local normal = region()
	loot.ClosePanelButton = plain(CreateFrame("Button"))
	loot.ClosePanelButton.GetNormalTexture = function() return normal end
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	loot.ScrollBar = CreateFrame("Frame")
	loot.ScrollBar.Track = track
	LootFrame = loot
	loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -20)
	local moved = 0
	local clear, setPoint = loot.ClearAllPoints, loot.SetPoint
	loot.ClearAllPoints = function(self) moved = moved + 1 return clear(self) end
	loot.SetPoint = function(self, ...) moved = moved + 1 return setPoint(self, ...) end
	local help = panel("HelpFrame")
	help.Inset = nil
	on({ windowLookSystem = true })
	eq(loot.NineSlice.alpha + loot.Bg.alpha, 0, "the loot window's edge and its background frame")
	eq(normal.alpha + track.Middle.alpha, 0, "its close button and scroll bar")
	eq(made[loot], 1, "one decoration")
	eq(help.NineSlice.alpha + help.Bg.alpha + help.TopTileStreaks.alpha, 0, "the help window, without an inset")
	HB.SetOption("windowLookSystem", false)
	eq(loot.NineSlice.alpha + loot.Bg.alpha + normal.alpha + track.Middle.alpha, 4, "off: the loot window back")
	eq(help.Bg.alpha, 1, "the help window back")
	eq(moved, 0, "never re-anchored")
	eq(loot.point[1] .. loot.point[4] .. loot.point[5], "TOPLEFT10-20", "its anchor as it was")
	LootFrame, HelpFrame = nil, nil
end)

-- the settings window as SettingsFrameTemplate builds it: the edge's eight pieces on a frame
-- that also holds the title, a Bg frame, minimal tabs
local NINE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
	"LeftEdge", "RightEdge" }
local function settings()
	local f = plain(CreateFrame("Frame", "SettingsPanel"))
	f.NineSlice = region()
	for _, k in ipairs(NINE) do f.NineSlice[k] = region() end
	f.NineSlice.Text = CreateFrame("Frame")
	f.Bg = region()
	for _, k in ipairs({ "GameTab", "AddOnsTab" }) do
		local t = plain(CreateFrame("Button"))
		t.Left, t.Middle, t.Right = region(), region(), region()
		t.IsSelected = function() return k == "GameTab" end
		f[k] = t
	end
	SettingsPanel = f
	return f
end
local function nineAlpha(f)
	local sum = 0
	for _, k in ipairs(NINE) do sum = sum + f.NineSlice[k].alpha end
	return sum
end

test("the settings window joins the system group: its edge pieces faded, the title on the edge frame kept", function()
	local f = settings()
	on({ windowLookSystem = true })
	eq(nineAlpha(f) + f.Bg.alpha, 0, "the eight edge pieces and the background")
	eq(f.NineSlice.alpha, 1, "the edge frame itself stays: it holds the title")
	eq(f.NineSlice.Text:IsShown(), true, "the title shown")
	eq(f.GameTab.Middle.alpha + f.AddOnsTab.Left.alpha, 0, "its tabs")
	HB.SetOption("windowLookSystem", false)
	eq(nineAlpha(f) + f.Bg.alpha + f.GameTab.Middle.alpha, 10, "off: back at once")
	SettingsPanel = nil
end)

test("a settings window missing an edge piece keeps the game's look whole", function()
	local f = settings()
	f.NineSlice.RightEdge = nil
	on({ windowLookSystem = true })
	eq(f.NineSlice.TopEdge.alpha + f.Bg.alpha, 2, "nothing faded")
	eq(made[f], nil, "nothing of ours on it")
	SettingsPanel = nil
end)

-- the world map as the game builds it: its border frame over the canvas, the quest log attached
-- (WorldMapMixin:AttachQuestLog: QuestLog is QuestMapFrame)
local function worldMap()
	questLog()
	local map, log = WorldMapFrame, QuestMapFrame
	local b = plain(CreateFrame("Frame", nil, map))
	b.NineSlice, b.Bg, b.TopTileStreaks, b.InsetBorderTop = region(), region(), region(), region()
	b.TitleContainer = CreateFrame("Frame")
	b.TitleContainer.TitleText = CreateFrame("Frame")
	map.BorderFrame = b
	map.QuestLog = log
	log.QuestsTab = sideTab(true)
	log.DetailsFrame.AbandonButton = button("Middle")
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	log.QuestsFrame.ScrollFrame.ScrollBar = CreateFrame("Frame")
	log.QuestsFrame.ScrollFrame.ScrollBar.Track = track
	return map, log
end

test("the map group: the world map's frame and its quest log as one window; the map and the parchment kept", function()
	local map, log = worldMap()
	local before = made[map]
	on({ windowLookMap = true, windowLookQuest = false })
	local b = map.BorderFrame
	eq(b.NineSlice.alpha + b.Bg.alpha + b.TopTileStreaks.alpha + b.InsetBorderTop.alpha, 0, "the map's border art")
	local list = log.QuestsFrame
	eq(list.ScrollFrame.BorderFrame.Border.alpha + list.ScrollFrame.BorderFrame.TopDetail.alpha
		+ list.ScrollFrame.Background.alpha + list.DetailsFrame.BorderFrame.Border.alpha, 0, "the quest log's edges and list background")
	eq(list.DetailsFrame.Bg.alpha, 1, "the quest text's parchment kept")
	eq(map.ScrollContainer.alpha, 1, "the map canvas untouched")
	eq(log.QuestsTab.Background.alpha + log.DetailsFrame.AbandonButton.Middle.alpha
		+ list.ScrollFrame.ScrollBar.Track.Middle.alpha, 0, "its side tab, button and scroll bar")
	eq(b.TitleContainer.TitleText.font, HB.Style.Font("bold"), "the title in our font")
	eq(made[map] - before, 1, "one decoration, on the map itself")
	eq(made[b], nil, "none on the border frame (it sits over the map)")
	eq(made[log], nil, "none on the quest log")
	eq(QuestFrame.Bg.alpha, 1, "the quest group is its own switch")
	HB.SetOption("windowLookMap", false)
	eq(b.NineSlice.alpha + list.ScrollFrame.Background.alpha + log.QuestsTab.Background.alpha, 3, "off: back at once")
	questLog()
end)

test("a world map without its border's edge keeps the game's look whole, its quest log too", function()
	local map, log = worldMap()
	map.BorderFrame.NineSlice = nil
	local before = made[map]
	on({ windowLookMap = true })
	eq(map.BorderFrame.Bg.alpha + log.QuestsFrame.ScrollFrame.BorderFrame.Border.alpha, 2, "nothing faded")
	eq(made[map], before, "nothing of ours")
	questLog()
end)

-- the character window (PortraitFrameBaseTemplate): an edge only; its panes' backdrops are
-- unnamed textures in nameless pane frames
local function paneHost(name)
	local host = CreateFrame("Frame")
	local bg = region()
	bg.GetDrawLayer = function() return "BACKGROUND" end
	bg.GetObjectType = function() return "Texture" end
	bg.GetName = function() return nil end
	local stone = region()
	stone.GetDrawLayer = function() return "ARTWORK" end
	stone.GetObjectType = function() return "Texture" end
	stone.GetName = function() return name end
	host.GetRegions = function() return bg, stone end
	host.bg, host.StoneBg = bg, stone
	return host
end

test("the character window joins the character group: its edge, pane backdrops and mode tabs", function()
	local f = plain(CreateFrame("Frame", "CharacterFrame"))
	f.NineSlice = region()
	f.TitleContainer = CreateFrame("Frame")
	f.TitleContainer.TitleText = CreateFrame("Frame")
	f.LeftPaneHost, f.RightPaneHost = paneHost("CharacterFrameLeftPaneHostDoll"), paneHost("CharacterFrameRightPaneHostStoneBg")
	f.PortraitContainer = CreateFrame("Frame")
	f.PortraitContainer.portrait = region()
	f.ModeTabs = CreateFrame("Frame")
	f.ModeTabs.CharacterTab, f.ModeTabs.ReputationTab = sideTab(true), sideTab(false)
	on({ windowLookCharacter = true })
	eq(f.NineSlice.alpha + f.LeftPaneHost.bg.alpha + f.RightPaneHost.bg.alpha, 0, "its edge and both pane backdrops")
	eq(f.RightPaneHost.StoneBg.alpha + f.PortraitContainer.portrait.alpha, 2, "the stat header stone and the portrait stay")
	eq(f.ModeTabs.CharacterTab.Background.alpha + f.ModeTabs.ReputationTab.Background.alpha, 0, "its mode tabs")
	eq(f.TitleContainer.TitleText.font, HB.Style.Font("bold"), "the title in our font")
	HB.SetOption("windowLookCharacter", false)
	eq(f.NineSlice.alpha + f.LeftPaneHost.bg.alpha + f.ModeTabs.CharacterTab.Background.alpha, 3, "off: back at once")
	CharacterFrame = nil
end)

local function pieces(f, keys)
	for _, k in ipairs(keys) do f[k] = region() end
end
local function sum(f, keys)
	local s = 0
	for _, k in ipairs(keys) do s = s + f[k].alpha end
	return s
end
local BASIC = { "Bg", "TitleBg", "TopTileStreaks", "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner",
	"BotRightCorner", "BottomBorder", "LeftBorder", "RightBorder" }
local INSET_EDGE = { "InsetBorderTopLeft", "InsetBorderTopRight", "InsetBorderBottomLeft", "InsetBorderBottomRight",
	"InsetBorderTop", "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight" }
local TRANSLUCENT = { "Bg", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopBorder",
	"BottomBorder", "LeftBorder", "RightBorder" }

test("the flight master's window: its frame and inset edge in our look, the route map kept", function()
	local f = plain(CreateFrame("Frame", "TaxiFrame"))
	pieces(f, BASIC)
	pieces(f, INSET_EDGE)
	f.InsetBg = region()
	f.TitleText = CreateFrame("Frame")
	TaxiFrame = f
	on({ windowLookTrade = true })
	eq(sum(f, BASIC) + sum(f, INSET_EDGE), 0, "its frame and the map's edge")
	eq(f.InsetBg.alpha, 1, "the route map drawn on its inset kept")
	eq(f.TitleText.font, HB.Style.Font("bold"), "its title")
	HB.SetOption("windowLookTrade", false)
	eq(sum(f, BASIC), #BASIC, "off: back at once")
	TaxiFrame = nil
end)

test("the guild log: its frame, global-named title, Close button and scroll bar; the log's box kept", function()
	local f = plain(CreateFrame("Frame", "CommunitiesGuildLogFrame"))
	pieces(f, TRANSLUCENT)
	CommunitiesGuildLogFrameTitle = CreateFrame("Frame")
	CommunitiesGuildLogFrameCloseButton = button("Middle")
	f.Container = CreateFrame("Frame")
	f.Container.NineSlice = region()
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	f.Container.ScrollFrame = CreateFrame("Frame")
	f.Container.ScrollFrame.ScrollBar = CreateFrame("Frame")
	f.Container.ScrollFrame.ScrollBar.Track = track
	W.addonsLoaded = { Blizzard_Communities = true }
	on({ windowLookSocial = true })
	eq(sum(f, TRANSLUCENT), 0, "its frame")
	eq(CommunitiesGuildLogFrameTitle.font, HB.Style.Font("bold"), "the title found by its global name")
	eq(CommunitiesGuildLogFrameCloseButton.Middle.alpha + track.Middle.alpha, 0, "its Close button and scroll bar")
	eq(f.Container.NineSlice.alpha, 1, "the log's black box kept")
	HB.SetOption("windowLookSocial", false)
	eq(sum(f, TRANSLUCENT) + CommunitiesGuildLogFrameCloseButton.Middle.alpha, #TRANSLUCENT + 1, "off: back at once")
	CommunitiesGuildLogFrame, CommunitiesGuildLogFrameTitle, CommunitiesGuildLogFrameCloseButton, W.addonsLoaded = nil, nil, nil, nil
end)

test("guild control on its addon's load: its frame, top strip and divider, title and controls", function()
	local f = plain(CreateFrame("Frame", "GuildControlUI"))
	pieces(f, TRANSLUCENT)
	GuildControlUITopBg, GuildControlUIHbar, GuildControlUITitle = region(), region(), CreateFrame("Frame")
	f.orderFrame = CreateFrame("Frame")
	f.orderFrame.newButton = button("Middle")
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	f.bankTabFrame = CreateFrame("Frame")
	f.bankTabFrame.inset = CreateFrame("Frame")
	f.bankTabFrame.inset.scrollFrame = CreateFrame("Frame")
	f.bankTabFrame.inset.scrollFrame.ScrollBar = CreateFrame("Frame")
	f.bankTabFrame.inset.scrollFrame.ScrollBar.Track = track
	on({ windowLookSocial = true })
	eq(f.Bg.alpha, 1, "not before its addon loads")
	W.addonsLoaded = { Blizzard_GuildControlUI = true }
	fire("ADDON_LOADED", "Blizzard_GuildControlUI")
	eq(sum(f, TRANSLUCENT) + GuildControlUITopBg.alpha + GuildControlUIHbar.alpha, 0, "its frame, top strip and divider")
	eq(GuildControlUITitle.font, HB.Style.Font("bold"), "its title")
	eq(f.orderFrame.newButton.Middle.alpha + track.Middle.alpha, 0, "a button and the scroll bar")
	HB.SetOption("windowLookSocial", false)
	eq(sum(f, TRANSLUCENT) + GuildControlUITopBg.alpha + GuildControlUIHbar.alpha, #TRANSLUCENT + 2, "off: back at once")
	GuildControlUI, GuildControlUITopBg, GuildControlUIHbar, GuildControlUITitle, W.addonsLoaded = nil, nil, nil, nil, nil
end)

test("the guild bank on its addon's load: frame, vault edges, marble and tab borders, controls; even while the bags part owns the bank", function()
	local f = plain(CreateFrame("Frame", "GuildBankFrame"))
	pieces(f, BASIC)
	local EDGES = { "GuildBankFrameBottomLeftOuter", "GuildBankFrameBottomLeftInner", "GuildBankFrameBottomRightOuter", "GuildBankFrameBottomRightInner",
		"GuildBankFrameTopRightOuter", "GuildBankFrameTopRightInner", "GuildBankFrameTopLeftOuter", "GuildBankFrameTopLeftInner",
		"GuildBankFrameLeftOuter", "GuildBankFrameLeftInner", "GuildBankFrameRightOuter", "GuildBankFrameRightInner",
		"GuildBankFrameTopOuter", "GuildBankFrameTopInner", "GuildBankFrameBottomOuter", "GuildBankFrameBottomInner" }
	for _, name in ipairs(EDGES) do _G[name] = region() end
	local VAULT = { "RedMarbleBG", "TabTitleBG", "TabTitleBGLeft", "TabTitleBGRight", "TabLimitBG", "TabLimitBGLeft", "TabLimitBGRight" }
	pieces(f, VAULT)
	f.BlackBG = region()
	f.Column1 = CreateFrame("Frame")
	f.Column1.Background = region()
	f.TitleText = CreateFrame("Frame")
	f.DepositButton = button("Middle")
	local tab = systemTab(false)
	GuildBankFrameTab1 = tab
	local field = plain(CreateFrame("EditBox"))
	field.Left, field.Middle, field.Right = region(), region(), region()
	GuildItemSearchBox = field
	local track = plain(CreateFrame("Frame"))
	track.Begin, track.Middle, track.End = region(), region(), region()
	f.Log = CreateFrame("Frame")
	f.Log.ScrollBar = CreateFrame("Frame")
	f.Log.ScrollBar.Track = track
	local bags = HB.GetModule("bags")
	local was = bags.enabled
	bags.enabled = true
	on({ windowLookTrade = true })
	eq(f.Bg.alpha, 1, "not before its addon loads")
	W.addonsLoaded = { Blizzard_GuildBankUI = true }
	fire("ADDON_LOADED", "Blizzard_GuildBankUI")
	local edges = 0
	for _, name in ipairs(EDGES) do edges = edges + _G[name].alpha end
	eq(sum(f, BASIC) + edges + sum(f, VAULT), 0, "its frame, vault edges, marble and tab borders, with the bags part on")
	eq(f.TitleText.font, HB.Style.Font("bold"), "its title")
	eq(tab.Left.alpha + f.DepositButton.Middle.alpha + track.Middle.alpha + field.Middle.alpha, 0,
		"a tab, a button, the log's scroll bar and the search box")
	eq(f.BlackBG.alpha + f.Column1.Background.alpha, 2, "the fill and the slot backdrops kept")
	HB.SetOption("windowLookTrade", false)
	edges = 0
	for _, name in ipairs(EDGES) do edges = edges + _G[name].alpha end
	eq(sum(f, BASIC) + edges + sum(f, VAULT), #BASIC + #EDGES + #VAULT, "off: back at once")
	bags.enabled = was
	for _, name in ipairs(EDGES) do _G[name] = nil end
	GuildBankFrame, GuildBankFrameTab1, GuildItemSearchBox, W.addonsLoaded = nil, nil, nil, nil
end)

test("the calendar on its addon's load: its name-only frame art, month name, close button and filter", function()
	local f = plain(CreateFrame("Frame", "CalendarFrame"))
	local ART = { "CalendarFrameTopLeftTexture", "CalendarFrameTopMiddleTexture", "CalendarFrameTopRightTexture",
		"CalendarFrameLeftTopTexture", "CalendarFrameLeftMiddleTexture", "CalendarFrameLeftBottomTexture",
		"CalendarFrameRightTopTexture", "CalendarFrameRightMiddleTexture", "CalendarFrameRightBottomTexture",
		"CalendarFrameBottomLeftTexture", "CalendarFrameBottomMiddleTexture", "CalendarFrameBottomRightTexture",
		"CalendarMonthBackground", "CalendarYearBackground" }
	for _, name in ipairs(ART) do _G[name] = region() end
	CalendarWeekday1Background = region()
	CalendarMonthName = CreateFrame("Frame")
	CalendarCloseButton = CreateFrame("Button")
	f.FilterButton = plain(CreateFrame("Button"))
	f.FilterButton.Background, f.FilterButton.Arrow = region(), region()
	local function total()
		local s = 0
		for _, name in ipairs(ART) do s = s + _G[name].alpha end
		return s
	end
	on({ windowLookSystem = true })
	eq(total(), #ART, "not before its addon loads")
	W.addonsLoaded = { Blizzard_Calendar = true }
	fire("ADDON_LOADED", "Blizzard_Calendar")
	eq(total(), 0, "its frame, month and year backgrounds")
	eq(CalendarMonthName.font, HB.Style.Font("bold"), "the month name as its title")
	eq(f.FilterButton.Background.alpha, 0, "its filter")
	eq(CalendarWeekday1Background.alpha, 1, "the weekday headers kept")
	HB.SetOption("windowLookSystem", false)
	eq(total(), #ART, "off: back at once")
	for _, name in ipairs(ART) do _G[name] = nil end
	CalendarFrame, CalendarWeekday1Background, CalendarMonthName, CalendarCloseButton, W.addonsLoaded = nil, nil, nil, nil, nil
end)

test("achievements on their addon's load: rock, metal and wood, the wood edge, controls; the banner kept; all or nothing", function()
	local f = plain(CreateFrame("Frame", "AchievementFrame"))
	f.Background = region()
	local METAL = { "AchievementFrameMetalBorderLeft", "AchievementFrameMetalBorderRight", "AchievementFrameMetalBorderBottom",
		"AchievementFrameMetalBorderTop", "AchievementFrameMetalBorderTopLeft", "AchievementFrameMetalBorderTopRight",
		"AchievementFrameMetalBorderBottomLeft", "AchievementFrameMetalBorderBottomRight", "AchievementFrameWoodBorderTopLeft",
		"AchievementFrameWoodBorderTopRight", "AchievementFrameWoodBorderBottomLeft", "AchievementFrameWoodBorderBottomRight" }
	for _, name in ipairs(METAL) do _G[name] = region() end
	local EDGE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }
	pieces(f, EDGE)
	f.HeaderDetails = CreateFrame("Frame")
	f.HeaderDetails.TopTileStreaks = region()
	f.HeaderDetails.Back = button("Middle")
	f.Header = CreateFrame("Frame")
	f.Header.Left = region()
	f.Header.Title = CreateFrame("Frame")
	f.Header.Title.font = "Fonts\\GAME.TTF"
	f.Tab1 = systemTab(true)
	AchievementFrameCloseButton = CreateFrame("Button")
	local function total()
		local s = f.Background.alpha + sum(f, EDGE) + f.HeaderDetails.TopTileStreaks.alpha
		for _, name in ipairs(METAL) do s = s + _G[name].alpha end
		return s
	end
	local ALL = 1 + #EDGE + 1 + #METAL
	local gone = _G[METAL[1]]
	_G[METAL[1]] = nil
	on({ windowLookCharacter = true })
	W.addonsLoaded = { Blizzard_AchievementUI = true }
	fire("ADDON_LOADED", "Blizzard_AchievementUI")
	eq(f.Background.alpha + _G[METAL[2]].alpha + f.TopEdge.alpha, 3, "a metal border missing: the window left whole")
	HB.SetOption("windowLookCharacter", false)
	_G[METAL[1]] = gone
	HB.SetOption("windowLookCharacter", true)
	eq(total(), 0, "its rock, metal, wood and edge")
	eq(f.Tab1.LeftActive.alpha + f.HeaderDetails.Back.Middle.alpha, 0, "a tab and the Back button")
	eq(f.Header.Left.alpha, 1, "the banner kept")
	eq(f.Header.Title.font, "Fonts\\GAME.TTF", "and its title in the game's font")
	HB.SetOption("windowLookCharacter", false)
	eq(total(), ALL, "off: back at once")
	for _, name in ipairs(METAL) do _G[name] = nil end
	AchievementFrame, AchievementFrameCloseButton, W.addonsLoaded = nil, nil, nil
end)

test("the group finder on its addon's load: one backdrop on the frame, the bare pages' art faded, the browse page's shadowed rock", function()
	local parent = plain(CreateFrame("Frame", "LFGParentFrame"))
	parent.Tab1 = systemTab(true)
	LFGParentFrameCloseButton = CreateFrame("Button")
	local pages = {}
	for _, name in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
		local p = plain(CreateFrame("Frame", name))
		p.NineSlice, p.Bg, p.TopTileStreaks = region(), region(), region()
		p.TitleContainer = CreateFrame("Frame")
		p.TitleContainer.TitleText = CreateFrame("Frame")
		_G[name] = p
		pages[name] = p
	end
	local browse = pages.LFGBrowseFrame
	local function tex(name, layer)
		local r = region()
		r.GetDrawLayer = function() return layer end
		r.GetObjectType = function() return "Texture" end
		r.GetName = function() return name end
		return r
	end
	local rock = tex("LFGBrowseFrameBg", "BACKGROUND")
	browse.Bg = tex("LFGBrowseFrameBg", "BACKGROUND")
	LFGBrowseFrameBg = browse.Bg
	browse.GetRegions = function() return rock, browse.Bg, browse.NineSlice end
	browse.NineSlice.GetObjectType = function() return "Frame" end
	browse.SendMessageButton = button("Middle")
	on({ windowLookSocial = true })
	eq(rock.alpha, 1, "not before its addon loads")
	W.addonsLoaded = { Blizzard_GroupFinder_VanillaStyle = true }
	fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
	local listing, who = pages.LFGListingFrame, pages.LFGWhoListFrame
	eq(listing.NineSlice.alpha + listing.Bg.alpha + who.Bg.alpha + browse.NineSlice.alpha, 0, "the pages' art")
	eq(rock.alpha, 0, "the browse page's rock, found by its name")
	eq(browse.Bg.alpha, 1, "its stone header strip kept")
	eq(listing.TitleContainer.TitleText.font, HB.Style.Font("bold"), "each page's title")
	eq(browse.SendMessageButton.Middle.alpha + parent.Tab1.LeftActive.alpha, 0, "a page's button and the frame's tab")
	HB.SetOption("windowLookSocial", false)
	eq(listing.NineSlice.alpha + rock.alpha + parent.Tab1.LeftActive.alpha, 3, "off: back at once")
	for name in pairs(pages) do _G[name] = nil end
	LFGParentFrame, LFGParentFrameCloseButton, LFGBrowseFrameBg, W.addonsLoaded = nil, nil, nil, nil
end)

-- a dialog (DialogBorderDarkTemplate, DialogHeaderTemplate)
local function dialogFrame(name)
	local f = plain(CreateFrame("Frame", name))
	f.Border = region()
	f.Header = CreateFrame("Frame")
	f.Header.LeftBG, f.Header.RightBG, f.Header.CenterBG = region(), region(), region()
	f.Header.Text = CreateFrame("Frame")
	return f
end

test("the calendar's dialogs on its addon's load: border, header metal and text, controls, the button bar's metal", function()
	local create = dialogFrame("CalendarCreateEventFrame")
	local holiday = dialogFrame("CalendarViewHolidayFrame")
	holiday.Texture = region()
	create.EventTypeDropdown = plain(CreateFrame("Button"))
	create.EventTypeDropdown.Background, create.EventTypeDropdown.Arrow = region(), region()
	local title = plain(CreateFrame("EditBox"))
	title.Left, title.Middle, title.Right = region(), region(), region()
	CalendarCreateEventTitleEdit = title
	CalendarCreateEventCreateButton = button("Middle")
	CalendarCreateEventFrameButtonBackground, CalendarCreateEventCreateButtonBorder = region(), region()
	on({ windowLookSystem = true })
	W.addonsLoaded = { Blizzard_Calendar = true }
	fire("ADDON_LOADED", "Blizzard_Calendar")
	for _, f in ipairs({ create, holiday }) do
		eq(f.Border.alpha + f.Header.LeftBG.alpha + f.Header.RightBG.alpha + f.Header.CenterBG.alpha, 0, "border and header metal")
		eq(f.Header.Text.font, HB.Style.Font("bold"), "the header text as its title")
	end
	eq(create.EventTypeDropdown.Background.alpha + title.Middle.alpha + CalendarCreateEventCreateButton.Middle.alpha, 0,
		"a drop-down, an edit box and a button")
	eq(CalendarCreateEventFrameButtonBackground.alpha + CalendarCreateEventCreateButtonBorder.alpha, 0, "the button bar and a collar")
	eq(holiday.Texture.alpha, 1, "the holiday picture kept")
	HB.SetOption("windowLookSystem", false)
	eq(create.Border.alpha + holiday.Header.CenterBG.alpha + CalendarCreateEventFrameButtonBackground.alpha, 3, "off: back at once")
	CalendarCreateEventFrame, CalendarViewHolidayFrame, CalendarCreateEventTitleEdit, CalendarCreateEventCreateButton = nil, nil, nil, nil
	CalendarCreateEventFrameButtonBackground, CalendarCreateEventCreateButtonBorder, W.addonsLoaded = nil, nil, nil
end)
