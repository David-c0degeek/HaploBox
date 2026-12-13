-- Own windows: the collections window and its mounts page as HaploBox's window.

-- The game's collections journal (Camelot Blizzard_Collections, load on demand): the
-- collections keys toggle it; the micro button opens it too.
local function journal()
	local f = CreateFrame("Frame", "CollectionsJournal", UIParent)
	f.shown = false
	W.addonsLoaded = { Blizzard_Collections = true }
	return f
end

-- W.mounts: the displayed list, in order; each { name, spellID, icon, active, usable, collected,
-- favorite, faction, steady, hide, display, all, source, lore, fanfare, error }
local function mountGame()
	W.mounts, W.summoned, W.dismissed, W.unwrapped, W.picked, W.fanfaresCleared = {}, {}, 0, {}, {}, 0
	local function byID(id) for _, m in ipairs(W.mounts) do if m.id == id then return m end end end
	-- the journal's own search and filters: W.search narrows the displayed list by name;
	-- every change sends MOUNT_JOURNAL_SEARCH_UPDATED, as the client does
	W.search, W.searches, W.collectedFilter, W.types, W.sources, W.defaults = "", {}, {}, {}, {}, 0
	local function displayedList()
		local out = {}
		for _, m in ipairs(W.mounts) do
			if W.search == "" or (type(m.name) == "string" and m.name:find(W.search, 1, true)) then out[#out + 1] = m end
		end
		return out
	end
	local function changed() fire("MOUNT_JOURNAL_SEARCH_UPDATED") end
	C_MountJournal = {
		SetSearch = function(text) W.search = text W.searches[#W.searches + 1] = text changed() end,
		GetCollectedFilterSetting = function(which) return W.collectedFilter[which] ~= false end,
		SetCollectedFilterSetting = function(which, v) W.collectedFilter[which] = v changed() end,
		IsValidTypeFilter = function(i) return i ~= 4 end,
		IsTypeChecked = function(i) return W.types[i] ~= false end,
		SetTypeFilter = function(i, v) W.types[i] = v changed() end,
		IsValidSourceFilter = function(i) return i <= 2 end,
		IsSourceChecked = function(i) return W.sources[i] ~= false end,
		SetSourceFilter = function(i, v) W.sources[i] = v changed() end,
		SetAllSourceFilters = function(v) for i = 1, 3 do W.sources[i] = v end changed() end,
		IsUsingDefaultFilters = function() return W.nonDefault ~= true end,
		SetDefaultFilters = function() W.defaults = W.defaults + 1 W.nonDefault = nil changed() end,
		GetIsFavorite = function(i) local m = displayedList()[i] return m.favorite == true, m.canFavorite ~= false end,
		SetIsFavorite = function(i, v) displayedList()[i].favorite = v W.favored = { i = i, v = v } end,
		GetNumDisplayedMounts = function() return #displayedList() end,
		GetDisplayedMountInfo = function(i)
			local m = displayedList()[i]
			if not m then return end
			return m.name, m.spellID, m.icon, m.active, m.usable, 0, m.favorite, m.faction ~= nil, m.faction, false,
				m.collected, m.id, m.steady
		end,
		GetNumMounts = function() return #W.mounts end,
		GetMountIDs = function() local ids = {} for _, m in ipairs(W.mounts) do ids[#ids + 1] = m.id end return ids end,
		GetMountInfoByID = function(id)
			local m = byID(id)
			if not m then return end
			return m.name, m.spellID, m.icon, m.active, m.usable, 0, m.favorite, m.faction ~= nil, m.faction, m.hide, m.collected
		end,
		GetMountInfoExtraByID = function(id) local m = byID(id) return m.display, m.lore, m.source end,
		GetMountAllCreatureDisplayInfoByID = function(id) return byID(id).all end,
		NeedsFanfare = function(id) local m = byID(id) return m ~= nil and m.fanfare == true end,
		ClearFanfare = function(id) byID(id).fanfare = nil W.unwrapped[#W.unwrapped + 1] = id end,
		ClearRecentFanfares = function() W.fanfaresCleared = W.fanfaresCleared + 1 end,
		SummonByID = function(id) W.summoned[#W.summoned + 1] = id end,
		Dismiss = function() W.dismissed = W.dismissed + 1 end,
		Pickup = function(i) W.picked[#W.picked + 1] = i end,
		GetMountLink = function(spellID) return "[mount " .. spellID .. "]" end,
		GetMountUsabilityByID = function(id) local m = byID(id) return m.usable, m.error end,
	}
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
	NORMAL_FONT_COLOR, GRAY_FONT_COLOR, GREEN_FONT_COLOR = color(1, 0.82, 0), color(0.5, 0.5, 0.5), color(0.1, 1, 0.1)
	HIGHLIGHT_FONT_COLOR, RED_FONT_COLOR = color(1, 1, 1), color(1, 0.1, 0.1)
	MOUNTS, MOUNT, UNWRAP, BINDING_NAME_DISMOUNT, TOTAL_MOUNTS = "Mounts", "Mount", "Unwrap", "Dismount", "Total"
	MOUNT_JOURNAL_STEADY_FLIGHT_ONLY, NEW_CAPS, ERR_NO_RIDING_SKILL = "Steady flight only", "NEW", "No mounts"
	MOUNT_UNWRAP_TOOLTIP, MOUNT_SUMMON_TOOLTIP, COLLECTIONS = "Unwrap it", "Summon it", "Collections"
	SOUNDKIT.UI_TOYBOX_TABS = 5
	SEARCH, FILTER, COLLECTED, NOT_COLLECTED, MOUNT_JOURNAL_FILTER_UNUSABLE = "Search", "Filter", "Collected", "Not collected", "Unusable"
	MOUNT_JOURNAL_FILTER_TYPE, SOURCES, CHECK_ALL, UNCHECK_ALL = "Type", "Sources", "Check all", "Uncheck all"
	MOUNT_JOURNAL_FILTER_GROUND, MOUNT_JOURNAL_FILTER_FLYING, MOUNT_JOURNAL_FILTER_AQUATIC = "Ground", "Flying", "Aquatic"
	MOUNT_JOURNAL_FILTER_DRAGONRIDING, MOUNT_JOURNAL_FILTER_RIDEALONG = "Skyriding", "Ride along"
	BATTLE_PET_SOURCE_1, BATTLE_PET_SOURCE_2, BATTLE_PET_SOURCE_3 = "Drop", "Quest", "Vendor"
	BATTLE_PET_FAVORITE, BATTLE_PET_UNFAVORITE = "Set favorite", "Remove favorite"
	LE_MOUNT_JOURNAL_FILTER_COLLECTED, LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED, LE_MOUNT_JOURNAL_FILTER_UNUSABLE = 1, 2, 3
	Enum.MountType = { Ground = 0, Flying = 1, Aquatic = 2, Dragonriding = 3, RideAlong = 4 }
	Enum.MountTypeMeta = { NumValues = 5 }
	C_PetJournal = { GetNumPetSources = function() return 3 end }
	W.cvars = W.cvars or {}
	C_CVar.GetCVarBool = function(name) return W.cvars[name] == true end
	MountJournal = nil
	W.linked, MacroFrame = nil, nil
	ChatFrameUtil = { InsertLink = function(l) W.linked = l return true end }
	GameTooltip.SetMountBySpellID = function(self, id) self.mountSpell = id end
end

local function mount(id, o)
	o = o or {}
	o.id, o.name = id, o.name or ("Mount " .. id)
	o.spellID, o.icon = o.spellID or id * 10, o.icon or id * 100
	if o.usable == nil then o.usable = true end
	if o.collected == nil then o.collected = true end
	if o.display == nil and not o.noDisplay then o.display = id * 1000 end
	return o
end

-- the game's own key handling, as in the character tests
local function toggleGame() if CollectionsJournal:IsShown() then CollectionsJournal:Hide() else CollectionsJournal:Show() end end
local COMMANDS = { TOGGLECOLLECTIONS = toggleGame, TOGGLECOLLECTIONSMOUNTJOURNAL = toggleGame }
local function press(key)
	local o = W.overrides and W.overrides[key]
	if o and o.button then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) return end
	local command = o and o.command or GetBindingAction(key)
	if COMMANDS[command] then COMMANDS[command]() end
end

local function start(on, keys, cvars)
	W.cvars = cvars or {}
	liveShowHide()
	journal()
	mountGame()
	W.mounts = { mount(1, { name = "Horse" }), mount(2, { name = "Raptor", usable = false }),
		mount(3, { name = "Drake", collected = false, usable = false }) }
	W.shift, W.combat = false, false
	W.bindings = keys or { TOGGLECOLLECTIONS = { "SHIFT-P" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "J" } }
	login({ modules = { ownwindows = true }, owMounts = on ~= false })
end

local function ours() return HB.Test.OwnWindow("collections") end
local function shown(f) return f ~= nil and f:IsShown() end
local function page() return ours().pages.mounts end
-- the rows laid out in a list tall enough for all of them
local function rows()
	local list = page().list
	list:SetHeight(400)
	list:Layout()
	local out = {}
	for _, r in ipairs(page().list.rows) do if r:IsShown() then out[#out + 1] = r end end
	return out
end

test("switched off: the keys stay the game's", function()
	start(false)
	eq(W.overrides and W.overrides.J, nil, "J not taken")
	press("J")
	eq(shown(CollectionsJournal), true, "the game's journal")
	eq(ours(), nil, "ours never built")
end)

test("the mount key opens ours on the mounts page; again closes it", function()
	start(true)
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "J is ours")
	press("J")
	eq(shown(ours()), true, "ours")
	eq(shown(CollectionsJournal), false, "the game's untouched")
	eq(ours().tab, "mounts", "on mounts")
	eq(#rows(), 3, "three rows")
	eq(page().count:GetText(), "Total: 2", "the collected mounts")
	press("J")
	eq(shown(ours()), false, "closed")
end)

test("the collections key opens ours on its last page; a second press closes it", function()
	start(true)
	eq(W.overrides["SHIFT-P"].button, "HaploBoxOwnCollectionsKeylast", "Shift-P is ours")
	press("SHIFT-P")
	eq(shown(ours()), true, "ours")
	eq(ours().tab, "mounts", "the first page on")
	press("SHIFT-P")
	eq(shown(ours()), false, "closed")
end)

test("the game's journal shows: ours closes and the keys are the game's until it hides", function()
	start(true)
	press("J")
	CollectionsJournal:Show()
	eq(shown(ours()), false, "ours closed")
	eq(W.overrides.J, nil, "J is the game's")
	press("J")
	eq(shown(CollectionsJournal), false, "the game's key closed the game's")
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "J is ours again")
end)

test("the game's journal opened in combat: a press still bound to ours leaves it be", function()
	start(true)
	W.combat = true
	CollectionsJournal:Show()
	eq(W.overrides.J ~= nil, true, "the override waits for combat's end")
	press("J")
	eq(shown(ours()), false, "ours stays closed")
	eq(shown(CollectionsJournal), true, "the game's stays open")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.J, nil, "after combat the key is the game's")
	CollectionsJournal:Hide()
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "ours again once it hides")
end)

test("Shift with a plain key runs the game's binding; a key with a modifier gets no Shift fallback", function()
	start(true, { TOGGLECOLLECTIONS = { "SHIFT-P" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "J" } })
	eq(W.overrides["SHIFT-J"].command, "TOGGLECOLLECTIONSMOUNTJOURNAL", "Shift-J: the game's binding")
	eq(W.overrides["SHIFT-SHIFT-P"], nil, "no fallback on Shift-P")
end)

test("rows: usable plain, collected but unusable red, not collected faded", function()
	start(true)
	press("J")
	local r = rows()
	eq(r[1].name:GetText(), "Horse", "first")
	eq(r[1].icon.desaturated, false, "usable: full colour")
	eq(r[1].tint:IsShown(), false, "usable: no red")
	eq(r[2].icon.desaturated, true, "unusable: desaturated")
	eq(r[2].icon.vertex[1] > r[2].icon.vertex[2], true, "unusable: red icon")
	eq(r[2].tint:IsShown(), true, "unusable: red row")
	eq(r[3].tint:IsShown(), false, "not collected: no red")
	eq(r[3].icon.alpha, 0.25, "not collected: faded")
	eq(r[1].selected:IsShown(), true, "the first is picked")
end)

test("a new mount shows NEW and the gift icon; favourite, faction and steady flight marks", function()
	start(true)
	W.mounts = { mount(1, { fanfare = true, usable = false, favorite = true, faction = 1, steady = true }) }
	press("J")
	local r = rows()[1]
	eq(r.new:IsShown(), true, "NEW")
	eq(r.icon.texture, "Interface/Icons/Item_Shop_GiftBox01", "the gift icon")
	eq(r.icon.desaturated, false, "a new one is plain")
	eq(r.favorite:IsShown(), true, "the star")
	eq(r.faction.atlas, "MountJournalIcons-Alliance", "the faction")
	eq(r.steady:IsShown(), true, "steady flight only")
	eq(page().use:GetText(), "Unwrap", "Unwrap")
	eq(page().use:IsEnabled(), true, "enabled while new")
end)

test("a click picks a mount: its name, source, description and model", function()
	start(true)
	W.mounts[2].source, W.mounts[2].lore = "Vendor", "Fast."
	press("J")
	rows()[2].scripts.OnClick(rows()[2], "LeftButton")
	eq(page().name:GetText(), "Raptor", "the name")
	eq(page().source:GetText(), "Vendor", "the source")
	eq(page().lore:GetText(), "Fast.", "the description")
	eq(page().model.model.displayInfo, 2000, "its creature")
	eq(page().use:IsEnabled(), false, "not usable: Mount disabled")
end)

test("a mount without its own display shows the first of its displays", function()
	start(true)
	W.mounts = { mount(1, { noDisplay = true, all = { { creatureDisplayID = 77 } } }) }
	press("J")
	eq(page().model.model.displayInfo, 77, "the first display")
end)

test("no mounts at all: the game's message", function()
	start(true)
	W.mounts = {}
	press("J")
	eq(page().none:IsShown(), true, "the message")
	eq(page().info:IsShown(), false, "nothing picked")
	eq(page().use:IsEnabled(), false, "Mount disabled")
end)

test("Shift-click links the mount; with the macro frame open, its spell's name", function()
	start(true)
	press("J")
	W.modified = { CHATLINK = true }
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, "[mount 10]", "the link")
	MacroFrame = CreateFrame("Frame", "MacroFrame", UIParent)
	C_Spell.GetSpellName = function(id) return "spell " .. id end
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, "spell 10", "the name into the macro")
	W.modified = nil
end)

test("a drag picks up a collected mount, not one still to collect", function()
	start(true)
	press("J")
	rows()[2].scripts.OnDragStart(rows()[2])
	rows()[3].scripts.OnDragStart(rows()[3])
	eq(#W.picked, 1, "one picked up")
	eq(W.picked[1], 2, "by its displayed index")
end)

test("Mount summons, Dismount dismisses, Unwrap clears the new mark", function()
	start(true)
	press("J")
	page().use.scripts.OnClick(page().use)
	eq(W.summoned[1], 1, "summoned")
	W.mounts[1].active = true
	fire("COMPANION_UPDATE", "MOUNT")
	eq(page().use:GetText(), "Dismount", "Dismount")
	page().use.scripts.OnClick(page().use)
	eq(W.dismissed, 1, "dismissed")
	W.mounts[1].active, W.mounts[1].fanfare = false, true
	fire("COMPANION_UPDATE", "MOUNT")
	page().use.scripts.OnClick(page().use)
	eq(W.unwrapped[1], 1, "unwrapped")
	eq(page().use:GetText(), "Mount", "Mount again")
end)

test("the Mount button's tooltip names why the mount cannot be used, while it is off too", function()
	start(true)
	W.mounts[1].error, W.mounts[1].usable = "You can't mount here.", false
	press("J")
	eq(page().use:IsEnabled(), false, "off")
	eq(page().use.motionWhileDisabled, true, "its tooltip still shows")
	page().use.hooks.OnEnter[1](page().use)
	local found = false
	for _, l in ipairs(GameTooltip.lines or {}) do if l == "You can't mount here." or (type(l) == "table" and l[1] == "You can't mount here.") then found = true end end
	eq(found, true, "the error line")
end)

test("the list repaints on mount events only, and closing clears the recent fanfares", function()
	start(true)
	press("J")
	W.mounts[1].name = "Steed"
	fire("COMPANION_UPDATE", "CRITTER")
	eq(rows()[1].name:GetText(), "Horse", "a pet's update: no repaint")
	fire("COMPANION_UPDATE", "MOUNT")
	eq(rows()[1].name:GetText(), "Steed", "a mount's update: repainted")
	W.mounts[1].name = "Charger"
	fire("MOUNT_JOURNAL_USABILITY_CHANGED")
	eq(rows()[1].name:GetText(), "Charger", "usability: repainted")
	press("J")
	eq(W.fanfaresCleared, 1, "cleared on close")
end)

test("a mount whose spell the game keeps from us is left out; no link is put in chat without one", function()
	start(true)
	W.mounts[2].spellID = 15
	W.secrets = { [15] = true }
	press("J")
	eq(#rows(), 2, "two rows")
	C_MountJournal.GetMountLink = function() return nil end
	W.modified = { CHATLINK = true }
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, nil, "no link: nothing inserted")
	W.modified = nil
end)

test("a mount the game keeps from us is left out", function()
	start(true)
	W.mounts[2].name = 13
	W.secrets = { [13] = true }
	press("J")
	eq(#rows(), 2, "two rows")
	eq(rows()[2].name:GetText(), "Drake", "the unreadable one skipped")
end)

-- typing in our search box (the edit box's text change hooks)
local function search(text)
	local box = page().search
	box:SetText(text)
	for _, fn in ipairs(box.hooks.OnTextChanged or {}) do fn(box) end
end
local function menuItems() return HB.UI.OpenMenu().items end
local function item(items, text) for _, it in ipairs(items) do if it.text == text then return it end end end

test("our search narrows the list; the game's search comes back when ours closes", function()
	start(true)
	MountJournal = { searchBox = { GetText = function() return "Dra" end } }
	press("J")
	search("Rap")
	eq(#rows(), 1, "one match")
	eq(rows()[1].name:GetText(), "Raptor", "the raptor")
	press("J")
	eq(W.search, "Dra", "the game's own search again")
	press("J")
	eq(W.search, "Rap", "ours again on reopen")
	eq(#rows(), 1, "still one match")
end)

test("the first open shows our blank search even after a search in the game's window", function()
	start(true)
	MountJournal = { searchBox = { GetText = function() return "Dra" end } }
	W.search = "Dra"
	press("J")
	eq(#rows(), 3, "every mount")
	eq(rows()[1].name:GetText(), "Horse", "the horse first")
	eq(page().name:GetText(), "Horse", "and picked")
end)

test("a search that keeps the picked mount keeps the model's view", function()
	start(true)
	press("J")
	local model = page().model
	model.zoom = 0.4
	search("o")
	eq(page().name:GetText(), "Horse", "still the horse")
	eq(model.zoom, 0.4, "the zoom kept")
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	search("")
	rows()[2].scripts.OnClick(rows()[2], "LeftButton")
	eq(model.model.displayInfo, 2000, "another mount: its creature")
end)

test("the game's journal not loaded yet: closing ours clears the search", function()
	start(true)
	press("J")
	search("Rap")
	press("J")
	eq(W.search, "", "the game's blank start")
end)

test("the filter menu: collected boxes, the valid types and the sources", function()
	start(true)
	press("J")
	page().filter.scripts.OnClick(page().filter)
	local items = menuItems()
	eq(items[1].text, "Collected", "collected first")
	eq(items[1].checked(), true, "on")
	items[1].toggle()
	eq(W.collectedFilter[1], false, "switched off")
	eq(items[1].checked(), false, "shown off")
	eq(item(items, "Skyriding"), nil, "an invalid type is left out")
	local flying = item(items, "Flying")
	flying.toggle()
	eq(W.types[2], false, "the type switched (index 2)")
	local sources = item(items, "Sources").submenu
	eq(#sources, 4, "check all, uncheck all and the two valid sources")
	sources[2].toggle()
	eq(W.sources[1], false, "all unchecked")
	sources[4].toggle()
	eq(W.sources[2], true, "Quest back on")
end)

test("a filter change repaints the list, and the reset shows while filters are not the default", function()
	start(true)
	press("J")
	eq(page().reset:IsShown(), false, "defaults: no reset")
	W.nonDefault = true
	W.mounts[1].name = "Steed"
	C_MountJournal.SetTypeFilter(1, false)
	eq(rows()[1].name:GetText(), "Steed", "repainted")
	eq(page().reset:IsShown(), true, "the reset")
	page().reset.scripts.OnClick(page().reset)
	eq(W.defaults, 1, "defaults set")
	eq(page().reset:IsShown(), false, "gone again")
end)

test("only collected mounts shown by the game's setting: no filter, defaults set", function()
	start(true, nil, { onlyShowCollectedItemsInJournal = true })
	press("J")
	eq(page().filter:IsShown(), false, "no filter")
	eq(W.defaults, 1, "defaults set once")
end)

test("right-click: Mount and the favourite for a collected mount; nothing for one not collected", function()
	start(true)
	press("J")
	local r = rows()
	r[1].scripts.OnClick(r[1], "RightButton")
	local items = menuItems()
	eq(items[1].text, "Mount", "Mount")
	eq(items[1].disabled, false, "usable")
	eq(items[2].text, "Set favorite", "the favourite")
	items[1].pick()
	eq(W.summoned[1], 1, "summoned")
	HB.UI.CloseMenus()
	r[2].scripts.OnClick(r[2], "RightButton")
	eq(menuItems()[1].disabled, true, "unusable: Mount greyed")
	HB.UI.CloseMenus()
	r[3].scripts.OnClick(r[3], "RightButton")
	eq(HB.UI.OpenMenu(), nil, "not collected: no menu")
end)

test("right-click on a new mount: Unwrap picks it, no favourite entry", function()
	start(true)
	W.mounts[2].fanfare = true
	press("J")
	rows()[2].scripts.OnClick(rows()[2], "RightButton")
	local items = menuItems()
	eq(#items, 1, "only Unwrap")
	eq(items[1].text, "Unwrap", "Unwrap")
	items[1].pick()
	eq(W.unwrapped[1], 2, "unwrapped")
	eq(page().name:GetText(), "Raptor", "and picked")
end)

test("the favourite is written to the mount's row as it is now; a mount gone from the list is left", function()
	start(true)
	press("J")
	rows()[2].scripts.OnClick(rows()[2], "RightButton")
	local fav = menuItems()[2]
	search("Rap")
	fav.pick()
	eq(W.favored.i, 1, "the raptor's index now")
	eq(W.mounts[2].favorite, true, "the raptor")
	W.favored = nil
	HB.UI.CloseMenus()
	rows()[1].scripts.OnClick(rows()[1], "RightButton")
	fav = menuItems()[2]
	search("Horse")
	fav.pick()
	eq(W.favored, nil, "gone: nothing written")
end)
