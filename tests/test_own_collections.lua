-- Own windows: the collections window and its mounts page as HaploBox's window.

local petGame, toyGame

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
	petGame()
	toyGame()
	W.cvars = W.cvars or {}
	C_CVar.GetCVarBool = function(name) return W.cvars[name] == true end
	MountJournal = nil
	W.linked, MacroFrame = nil, nil
	ChatFrameUtil = { InsertLink = function(l) W.linked = l return true end }
	GameTooltip.SetMountBySpellID = function(self, id) self.mountSpell = id end
end

-- W.pets: the listed pets, in order; each { petID (owned), speciesID, owned, custom, name, icon,
-- favorite, revoked, locked, foreign, fanfare, summonable, display, source, lore, tradable, unique }
petGame = function()
	W.pets, W.petSearch, W.petFilter, W.petCalls = {}, "", {}, {}
	W.petDefaults, W.summonedPet, W.petFanfaresCleared = 0, nil, 0
	local function call(...) W.petCalls[#W.petCalls + 1] = table.concat({ ... }, " ") end
	local function listed()
		local out = {}
		for _, p in ipairs(W.pets) do
			if W.petSearch == "" or p.name:find(W.petSearch, 1, true) then out[#out + 1] = p end
		end
		return out
	end
	local function byGUID(id) for _, p in ipairs(W.pets) do if p.petID == id then return p end end end
	local function bySpecies(s) for _, p in ipairs(W.pets) do if p.speciesID == s then return p end end end
	local function changed() fire("PET_JOURNAL_LIST_UPDATE") end
	C_PetJournal = {
		GetNumPetSources = function() return 3 end,
		GetNumPets = function()
			local n = 0
			for _, p in ipairs(W.pets) do if p.owned then n = n + 1 end end
			return #listed(), n
		end,
		GetPetInfoByIndex = function(i)
			local p = listed()[i]
			if not p then return end
			return p.petID, p.speciesID, p.owned == true, p.custom, 1, p.favorite == true, p.revoked == true, p.name, p.icon
		end,
		GetPetInfoByPetID = function(id)
			local p = byGUID(id)
			return p.speciesID, p.custom, 1, 0, 0, p.display, p.favorite == true, p.name, p.icon, 1, 0, p.source, p.lore,
				false, false, p.tradable == true, p.unique == true
		end,
		GetPetInfoBySpeciesID = function(s)
			local p = bySpecies(s)
			return p.name, p.icon, 1, 0, p.source, p.lore, false, false, p.tradable == true, p.unique == true, true, p.display
		end,
		PetNeedsFanfare = function(id) return byGUID(id).fanfare == true end,
		GetPetSummonInfo = function(id)
			local p = byGUID(id)
			return p.summonable ~= false, p.foreign and Enum.PetJournalError.InvalidFaction or 0, p.error
		end,
		GetSummonedPetGUID = function() return W.summonedPet end,
		GetPetCooldownByGUID = function(id) if byGUID(id).cooldown then return 100, 5, 1 end end,
		PetIsSummonable = function(id) return byGUID(id).summonable ~= false end,
		IsCurrentlySummoned = function(id) return W.summonedPet == id end,
		DismissSummonedPet = function(id) call("dismiss", id) W.summonedPet = nil end,
		SummonPetByGUID = function(id) call("summon", id) W.summonedPet = id end,
		ClearFanfare = function(id) call("unwrap", id) byGUID(id).fanfare = nil end,
		ClearRecentFanfares = function() W.petFanfaresCleared = W.petFanfaresCleared + 1 end,
		PetIsRevoked = function(id) return byGUID(id).revoked == true end,
		PetIsLockedForConvert = function(id) return byGUID(id).locked == true end,
		PetIsFavorite = function(id) return byGUID(id).favorite == true end,
		IsJournalUnlocked = function() return W.journalLocked ~= true end,
		SetFavorite = function(id, v) call("favorite", id, v) byGUID(id).favorite = v == 1 end,
		PickupPet = function(id) call("pickup", id) end,
		GetBattlePetLink = function(id) return "[battle pet " .. id .. "]" end,
		GetNonBattlePetLinkByIndex = function(i) return "[pet " .. i .. "]" end,
		SpellTargetBattlePet = function(id) call("target", id) end,
		SetSearchFilter = function(text) W.petSearch = text changed() end,
		IsFilterChecked = function(which) return W.petFilter[which] ~= false end,
		SetFilterChecked = function(which, v) W.petFilter[which] = v changed() end,
		IsUsingDefaultFilters = function() return W.petNonDefault ~= true end,
		SetDefaultFilters = function() W.petDefaults = W.petDefaults + 1 W.petNonDefault = nil changed() end,
	}
	Enum.PetJournalError = { InvalidFaction = 7 }
	LE_PET_JOURNAL_FILTER_COLLECTED, LE_PET_JOURNAL_FILTER_NOT_COLLECTED = 1, 2
	PET_JOURNAL, PET_DISMISS, BATTLE_PET_SUMMON, BATTLE_PETS_TOTAL_PETS = "Pets", "Dismiss", "Summon", "Pets owned"
	BATTLE_PET_NOT_TRADABLE, ITEM_UNIQUE, PET_JOURNAL_CARD_NAME_DEFAULT = "Not tradable", "Unique", "Pick a pet"
	BATTLE_PETS_UNWRAP_TOOLTIP, BATTLE_PETS_SUMMON_TOOLTIP = "Unwrap it", "Summon it"
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF = 3, 4
	W.expansion, LE_EXPANSION_MISTS_OF_PANDARIA = 0, 4
	function GetClassicExpansionLevel() return W.expansion end
	W.targeting = false
	function SpellIsTargeting() return W.targeting end
	function ClearCursor() W.cursor = nil W.cursorCleared = true end
	GameTooltip.SetCompanionPet = function(self, id) self.companionPet = id end
	PetJournal = nil
end

-- W.toys: every toy, in order; each { id, name, icon, owned, favorite, fanfare, cooldown }
toyGame = function()
	W.toys, W.toySearch, W.toyCalls, W.toyDefaults, W.toyFilters = {}, "", {}, 0, {}
	local function call(...) W.toyCalls[#W.toyCalls + 1] = table.concat({ ... }, " ") end
	local function listed()
		local out = {}
		for _, t in ipairs(W.toys) do
			if (W.toySearch == "" or t.name:find(W.toySearch, 1, true))
				and not (W.toyFilters.uncollectedHidden and not t.owned) then out[#out + 1] = t end
		end
		return out
	end
	local function byID(id) for _, t in ipairs(W.toys) do if t.id == id then return t end end end
	C_ToyBox = {
		GetNumFilteredToys = function() return #listed() end,
		GetToyFromIndex = function(i) local t = listed()[i] return t and t.id or -1 end,
		GetToyInfo = function(id) local t = byID(id) return t.id, t.name, t.icon, t.favorite == true, t.fanfare == true end,
		GetNumLearnedDisplayedToys = function()
			local n = 0
			for _, t in ipairs(listed()) do if t.owned then n = n + 1 end end
			return n
		end,
		GetIsFavorite = function(id) return byID(id).favorite == true end,
		SetIsFavorite = function(id, v) call("favorite", id, tostring(v)) byID(id).favorite = v end,
		GetToyLink = function(id) return "[toy " .. id .. "]" end,
		PickupToyBoxItem = function(id) call("pickup", id) end,
		SetFilterString = function(text) W.toySearch = text end,
		ForceToyRefilter = function() call("refilter") end,
		GetCollectedShown = function() return W.toyFilters.collectedHidden ~= true end,
		SetCollectedShown = function(v) W.toyFilters.collectedHidden = not v end,
		GetUncollectedShown = function() return W.toyFilters.uncollectedHidden ~= true end,
		SetUncollectedShown = function(v) W.toyFilters.uncollectedHidden = not v end,
		GetUnusableShown = function() return W.toyFilters.unusable ~= false end,
		SetUnusableShown = function(v) W.toyFilters.unusable = v end,
		SetAllSourceTypeFilters = function(v) call("sources", tostring(v)) end,
		IsSourceTypeFilterChecked = function() return true end,
		SetSourceTypeFilter = function(i, v) call("source", i, tostring(v)) end,
		SetAllExpansionTypeFilters = function(v) call("expansions", tostring(v)) end,
		IsExpansionTypeFilterChecked = function() return true end,
		SetExpansionTypeFilter = function(i, v) call("expansion", i, tostring(v)) end,
	}
	C_ToyBoxInfo = {
		ClearFanfare = function(id) call("unwrap", id) byID(id).fanfare = nil end,
		IsToySourceValid = function(i) return i ~= 2 end,
		IsUsingDefaultFilters = function() return W.toyNonDefault ~= true end,
		SetDefaultFilters = function() W.toyDefaults = W.toyDefaults + 1 W.toyNonDefault = nil W.toyFilters = {} end,
	}
	function PlayerHasToy(id) return byID(id).owned == true end
	C_Spell.GetItemCooldown = function(id)
		if byID(id).cooldown then return { startTime = 50, duration = 30, isEnabled = true } end
	end
	function GetNumExpansions() return 3 end
	EXPANSION_NAME0, EXPANSION_NAME1, EXPANSION_NAME2 = "Classic", "Burning Crusade", "Wrath"
	TOY_BOX, TOTAL_TOYS, PET_JOURNAL_FILTER_USABLE_ONLY, EXPANSION_FILTER_TEXT = "Toys", "Toys", "Usable only", "Expansions"
	PAGE_NUMBER = PAGE_NUMBER or "Page %d"
	SOUNDKIT.IG_ABILITY_PAGE_TURN = SOUNDKIT.IG_ABILITY_PAGE_TURN or 5
	GameTooltip.SetToyByItemID = function(self, id) self.toyID = id return true end
	ToyBox = nil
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
	W.pets = {
		{ petID = "BattlePet-1", speciesID = 101, owned = true, name = "Cat", icon = 11, display = 501, source = "Vendor", lore = "Purrs." },
		{ petID = "BattlePet-2", speciesID = 102, owned = true, name = "Dog", icon = 12, display = 502, revoked = true },
		{ speciesID = 103, name = "Frog", icon = 13, display = 503, source = "Drop" },
		{ petID = "BattlePet-4", speciesID = 104, owned = true, name = "Owl", icon = 14, display = 504, foreign = true,
			summonable = false, error = "Wrong faction." },
	}
	for i = 1, 20 do   -- a page of 18 and two more
		W.toys[i] = { id = 1000 + i, name = "Toy " .. i, icon = 2000 + i, owned = i % 3 ~= 0 }
	end
	W.bindings = keys or { TOGGLECOLLECTIONS = { "SHIFT-P" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "J" },
		TOGGLECOLLECTIONSPETJOURNAL = { "O" }, TOGGLECOLLECTIONSTOYBOX = { "Y" } }
	login({ modules = { ownwindows = true }, owMounts = on ~= false, owPets = on ~= false, owToys = on ~= false })
	HB.layout.owCollectionsPos = { 100, 500 }   -- a place the stubs can measure the cells from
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
	press("J")
	press("J")
	eq(W.defaults, 1, "still once")
end)

test("the game's setting for collected only: a page switched off leaves its journal's filters alone", function()
	start(true, nil, { onlyShowCollectedItemsInJournal = true })
	HB.SetOption("owPets", false)
	press("J")
	eq(W.defaults, 1, "the mount journal's defaults")
	eq(W.petDefaults, 0, "the pet journal's filters untouched")
	start(true, nil, { onlyShowCollectedItemsInJournal = true })
	HB.SetOption("owMounts", false)
	press("O")
	eq(W.petDefaults, 1, "the pet journal's defaults")
	eq(W.defaults, 0, "the mount journal's filters untouched")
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

local function pets() return ours().pages.pets end
local function petRows()
	local list = pets().list
	list:SetHeight(400)
	list:Layout()
	local out = {}
	for _, r in ipairs(list.rows) do if r:IsShown() then out[#out + 1] = r end end
	return out
end
local function petSearch(text)
	local box = pets().search
	box:SetText(text)
	for _, fn in ipairs(box.hooks.OnTextChanged or {}) do fn(box) end
end
local function called(s) for _, c in ipairs(W.petCalls) do if c == s then return true end end return false end

test("the pet key opens ours on the pets page: the pets, the count and the first one shown", function()
	start(true)
	press("O")
	eq(ours().tab, "pets", "on pets")
	eq(#petRows(), 4, "four rows")
	eq(pets().count:GetText(), "Pets owned: 3", "the owned count")
	eq(pets().name:GetText(), "Cat", "the first pet")
	eq(pets().model.model.displayInfo, 501, "its model")
	eq(pets().use:GetText(), "Summon", "Summon")
	eq(pets().use:IsEnabled(), true, "summonable")
	press("O")
	eq(shown(ours()), false, "closed again")
end)

test("pet rows: owned plain, revoked desaturated, another faction's red, not owned grey", function()
	start(true)
	press("O")
	local r = petRows()
	eq(r[1].icon.desaturated, false, "owned")
	eq(r[1].tint:IsShown(), false, "owned: no red")
	eq(r[2].icon.desaturated, true, "revoked: desaturated")
	eq(r[2].tint:IsShown(), false, "revoked: no red")
	eq(r[4].tint:IsShown(), true, "another faction: red")
	eq(r[3].icon.desaturated, true, "not owned: desaturated")
	eq(r[3].name.textColor[1], 0.5, "not owned: grey name")
	eq(r[1].name.textColor[1], 1, "owned: the normal colour")
	eq(r[1].selected:IsShown(), true, "the shown pet's row")
end)

test("a pet not owned is shown by species; the shown pet's row is found again after a search", function()
	start(true)
	press("O")
	petRows()[3].scripts.OnClick(petRows()[3], "LeftButton")
	eq(pets().name:GetText(), "Frog", "by species")
	eq(pets().use:IsEnabled(), false, "nothing to summon")
	petSearch("Fro")
	eq(#petRows(), 1, "one match")
	eq(petRows()[1].selected:IsShown(), true, "still the shown one")
end)

test("a custom name shows with the species name under it", function()
	start(true)
	W.pets[1].custom = "Mittens"
	press("O")
	eq(pets().name:GetText(), "Mittens", "the custom name")
	eq(pets().sub:GetText(), "Cat", "the species")
	eq(pets().sub:IsShown(), true, "shown")
	eq(petRows()[1].name:GetText(), "Mittens", "in the list too")
end)

test("Shift-click links: a battle pet by GUID where battle pets exist, else by index; nothing into a macro", function()
	start(true)
	press("O")
	W.modified = { CHATLINK = true }
	petRows()[1].scripts.OnClick(petRows()[1], "LeftButton")
	eq(W.linked, "[pet 1]", "no battle pets: by index")
	W.expansion = 4
	petRows()[1].scripts.OnClick(petRows()[1], "LeftButton")
	eq(W.linked, "[battle pet BattlePet-1]", "by GUID")
	petRows()[3].scripts.OnClick(petRows()[3], "LeftButton")
	eq(W.linked, "[pet 3]", "not owned: by index")
	W.linked = nil
	MacroFrame = CreateFrame("Frame", "MacroFrame", UIParent)
	petRows()[1].scripts.OnClick(petRows()[1], "LeftButton")
	eq(W.linked, nil, "nothing into a macro")
	W.modified = nil
end)

test("a targeting spell takes an owned pet; a pet on the cursor is dropped", function()
	start(true)
	press("O")
	W.targeting = true
	petRows()[2].scripts.OnClick(petRows()[2], "LeftButton")
	eq(called("target BattlePet-2"), true, "targeted")
	petRows()[3].scripts.OnClick(petRows()[3], "LeftButton")
	eq(#W.petCalls, 1, "a pet not owned has no GUID: nothing")
	W.targeting = false
	W.cursor = "battlepet"
	petRows()[3].scripts.OnClick(petRows()[3], "LeftButton")
	eq(W.cursorCleared, true, "the cursor cleared")
	eq(pets().name:GetText(), "Cat", "not picked")
end)

test("a drag picks up an owned pet, not a revoked one or one not owned; the tooltip needs a GUID", function()
	start(true)
	press("O")
	local r = petRows()
	r[1].scripts.OnDragStart(r[1])
	r[2].scripts.OnDragStart(r[2])
	r[3].scripts.OnDragStart(r[3])
	eq(#W.petCalls, 1, "one picked up")
	eq(W.petCalls[1], "pickup BattlePet-1", "the cat")
	r[1].scripts.OnEnter(r[1])
	eq(GameTooltip.companionPet, "BattlePet-1", "its tooltip")
	GameTooltip.companionPet = nil
	r[3].scripts.OnEnter(r[3])
	eq(GameTooltip.companionPet, nil, "none without a GUID")
end)

test("Summon, Dismiss and Unwrap; the tooltip says why a pet cannot be summoned", function()
	start(true)
	W.pets[1].fanfare = true
	press("O")
	eq(pets().use:GetText(), "Unwrap", "new: Unwrap")
	pets().use.scripts.OnClick(pets().use)
	eq(called("unwrap BattlePet-1"), true, "unwrapped")
	eq(pets().use:GetText(), "Summon", "then Summon")
	pets().use.scripts.OnClick(pets().use)
	eq(called("summon BattlePet-1"), true, "summoned")
	fire("COMPANION_UPDATE", "CRITTER")
	eq(pets().use:GetText(), "Dismiss", "Dismiss")
	eq(petRows()[1].active:IsShown(), true, "marked as out")
	pets().use.scripts.OnClick(pets().use)
	eq(called("dismiss BattlePet-1"), true, "dismissed")
	petRows()[4].scripts.OnClick(petRows()[4], "LeftButton")
	eq(pets().use:IsEnabled(), false, "another faction's: off")
	pets().use.hooks.OnEnter[1](pets().use)
	local found = false
	for _, l in ipairs(GameTooltip.lines or {}) do if l == "Wrong faction." or (type(l) == "table" and l[1] == "Wrong faction.") then found = true end end
	eq(found, true, "the reason")
end)

test("first entry of the pets page under the collected-only setting: the first pet of our search is shown", function()
	start(true, nil, { onlyShowCollectedItemsInJournal = true })
	PetJournal = { searchBox = { GetText = function() return "Owl" end } }
	W.petSearch = "Owl"
	press("J")
	ours().tabs.pets.scripts.OnClick(ours().tabs.pets)
	eq(W.petDefaults, 1, "the defaults set")
	eq(W.petSearch, "", "our blank search")
	eq(petRows()[1].name:GetText(), "Cat", "the cat first")
	eq(pets().name:GetText(), "Cat", "and shown")
end)

test("Unwrap from the menu while another species is shown: only the new pet's row is marked", function()
	start(true)
	W.pets[1].fanfare = true
	press("O")
	petRows()[3].scripts.OnClick(petRows()[3], "LeftButton")
	petRows()[1].scripts.OnClick(petRows()[1], "RightButton")
	menuItems()[1].pick()
	eq(pets().name:GetText(), "Cat", "the cat")
	eq(petRows()[1].selected:IsShown(), true, "its row")
	eq(petRows()[3].selected:IsShown(), false, "the frog's no longer")
end)

test("the card's tooltip: the source, not tradable and the description; none without a source", function()
	start(true)
	press("O")
	pets().hover.scripts.OnEnter(pets().hover)
	eq(GameTooltip:IsShown(), true, "shown")
	local text = {}
	for _, l in ipairs(GameTooltip.lines or {}) do text[#text + 1] = type(l) == "table" and l[1] or l end
	text = table.concat(text, "|")
	eq(text:find("Vendor", 1, true) ~= nil, true, "the source")
	eq(text:find("Not tradable", 1, true) ~= nil, true, "not tradable")
	eq(text:find('"Purrs."', 1, true) ~= nil, true, "the quoted description")
	GameTooltip:Hide()
	petRows()[2].scripts.OnClick(petRows()[2], "LeftButton")
	pets().hover.scripts.OnEnter(pets().hover)
	eq(GameTooltip:IsShown(), false, "no source: no tooltip")
end)

test("the pet menu: Summon and the favourite; locked, journal locked, new and not owned", function()
	start(true)
	press("O")
	petRows()[1].scripts.OnClick(petRows()[1], "RightButton")
	local items = menuItems()
	eq(items[1].text, "Summon", "Summon")
	eq(items[2].text, "Set favorite", "the favourite")
	items[2].pick()
	eq(called("favorite BattlePet-1 1"), true, "made a favourite")
	HB.UI.CloseMenus()
	W.pets[2].revoked, W.pets[2].locked = false, true
	fire("PET_JOURNAL_LIST_UPDATE")
	petRows()[2].scripts.OnClick(petRows()[2], "RightButton")
	eq(HB.UI.OpenMenu(), nil, "locked and no favourite: nothing to offer")
	W.pets[2].favorite = true
	fire("PET_JOURNAL_LIST_UPDATE")
	petRows()[2].scripts.OnClick(petRows()[2], "RightButton")
	eq(#menuItems(), 1, "locked: the favourite only")
	eq(menuItems()[1].text, "Remove favorite", "Remove favorite")
	HB.UI.CloseMenus()
	W.journalLocked = true
	petRows()[1].scripts.OnClick(petRows()[1], "RightButton")
	eq(menuItems()[2].disabled, true, "journal locked: the favourite greyed")
	HB.UI.CloseMenus()
	W.pets[1].fanfare = true
	fire("PET_JOURNAL_LIST_UPDATE")
	petRows()[1].scripts.OnClick(petRows()[1], "RightButton")
	eq(#menuItems(), 1, "new: Unwrap only")
	eq(menuItems()[1].text, "Unwrap", "Unwrap")
	HB.UI.CloseMenus()
	petRows()[3].scripts.OnClick(petRows()[3], "RightButton")
	eq(HB.UI.OpenMenu(), nil, "not owned: no menu")
end)

test("mounts, pets and back: each page keeps its own search and its shown one; the game's come back on close", function()
	start(true)
	MountJournal = { searchBox = { GetText = function() return "" end } }
	PetJournal = { searchBox = { GetText = function() return "Do" end } }
	W.petSearch = "Do"
	press("J")
	search("Rap")
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	ours().tabs.pets.scripts.OnClick(ours().tabs.pets)
	eq(W.search, "", "the mount search handed back on leaving mounts")
	eq(W.petSearch, "", "our blank pet search")
	petSearch("Ow")
	petRows()[1].scripts.OnClick(petRows()[1], "LeftButton")
	eq(pets().name:GetText(), "Owl", "the owl")
	ours().tabs.mounts.scripts.OnClick(ours().tabs.mounts)
	eq(W.petSearch, "Do", "the game's pet search back")
	eq(W.search, "Rap", "our mount search again")
	eq(page().name:GetText(), "Raptor", "the raptor still shown")
	ours().tabs.pets.scripts.OnClick(ours().tabs.pets)
	eq(W.petSearch, "Ow", "our pet search again")
	eq(pets().name:GetText(), "Owl", "the owl still shown")
	press("SHIFT-P")
	eq(W.petSearch, "Do", "closed: the game's again")
end)

test("the pet filter: collected and not collected, and the reset", function()
	start(true)
	press("O")
	pets().filter.scripts.OnClick(pets().filter)
	local items = menuItems()
	eq(#items, 2, "two boxes")
	items[2].toggle()
	eq(W.petFilter[2], false, "not collected off")
	HB.UI.CloseMenus()
	W.petNonDefault = true
	fire("PET_JOURNAL_LIST_UPDATE")
	eq(pets().reset:IsShown(), true, "the reset")
	pets().reset.scripts.OnClick(pets().reset)
	eq(W.petDefaults, 1, "defaults")
end)

test("a deleted pet shown goes to the first; new marks are cleared on leaving the page", function()
	start(true)
	press("O")
	petRows()[2].scripts.OnClick(petRows()[2], "LeftButton")
	table.remove(W.pets, 2)
	fire("PET_JOURNAL_PET_DELETED", "BattlePet-2")
	eq(pets().name:GetText(), "Cat", "the first again")
	ours().tabs.mounts.scripts.OnClick(ours().tabs.mounts)
	eq(W.petFanfaresCleared, 1, "pets cleared on leaving")
	eq(W.fanfaresCleared, 0, "mounts not yet")
	press("SHIFT-P")
	eq(W.fanfaresCleared, 1, "mounts on close")
end)

test("the collections key falls back to a page still on when the last one was switched off", function()
	start(true)
	press("O")
	press("O")
	HB.SetOption("owPets", false)
	press("SHIFT-P")
	eq(ours().tab, "mounts", "mounts")
	eq(ours().tabs.pets:IsShown(), false, "no pets tab")
end)

test("an owned pet on cooldown shows it", function()
	start(true)
	W.pets[1].cooldown = true
	press("O")
	eq(petRows()[1].cooldown.cd[2], 5, "its cooldown")
	eq(petRows()[2].cooldown.cd, nil, "none on the next")
end)

local function toys() return ours().pages.toys end
local function cell(k) return toys().cells[k] end
local function proxy(k)
	local layer = toys().layer
	local e = layer and layer.entries[cell(k)]
	return e and e.button
end
local function live(k)
	local b = proxy(k)
	return b ~= nil and b:IsShown() and toys().layer.frame:IsShown()
end
local function tick() for _, fn in ipairs(ours().hooks.OnUpdate or {}) do fn(ours()) end end
local function toyCalled(s) for _, c in ipairs(W.toyCalls) do if c == s then return true end end return false end
local function shownCells() local n = 0 for _, c in ipairs(toys().cells) do if c:IsShown() then n = n + 1 end end return n end

test("the toy key opens ours on the toys page: a page of 18, the count, the pages", function()
	start(true)
	press("Y")
	eq(ours().tab, "toys", "on toys")
	eq(shownCells(), 18, "a full page")
	eq(cell(1).name:GetText(), "Toy 1", "the first")
	eq(toys().count:GetText(), "Toys: 14", "owned toys")
	eq(toys().pageText:GetText(), "Page 1", "page one")
	eq(toys().prev:IsEnabled(), false, "no page before")
	eq(toys().next:IsEnabled(), true, "a page after")
	eq(toyCalled("refilter"), true, "the game's refilter first")
	press("Y")
	eq(shown(ours()), false, "closed again")
end)

test("toy cells: collected gold, not collected desaturated and dim, the favourite star", function()
	start(true)
	W.toys[1].favorite = true
	press("Y")
	eq(cell(1).icon.desaturated, false, "owned: in colour")
	eq(cell(1).name.textColor[1], 1, "owned: gold")
	eq(cell(3).icon.desaturated, true, "not owned: desaturated")
	eq(cell(3).name.textColor[1], 0.33, "not owned: dim")
	eq(cell(1).favorite:IsShown(), true, "the star")
	eq(cell(2).favorite:IsShown(), false, "none")
end)

test("an owned toy is used through a secure button over its cell; none for one not owned", function()
	start(true)
	press("Y")
	tick()
	local b = proxy(1)
	eq(b.attrs.type1, "toy", "the toy action")
	eq(b.attrs.toy, 1001, "this toy")
	eq(b.attrs["shift-type1"], "none", "Shift links instead")
	eq(b.attrs.type2, nil, "the right button is the menu")
	eq(live(1), true, "clickable")
	eq(proxy(3), nil, "not owned: none")
	eq(ours():GetParent() ~= toys().layer.frame, true, "the window stays insecure")
end)

test("paging: the arrows and the mouse wheel; the buttons follow the page", function()
	start(true)
	press("Y")
	toys().next.scripts.OnClick(toys().next)
	eq(toys().pageText:GetText(), "Page 2", "page two")
	eq(shownCells(), 2, "two toys")
	eq(cell(1).name:GetText(), "Toy 19", "toy 19")
	eq(proxy(1).attrs.toy, 1019, "its button")
	eq(proxy(3), nil, "an empty cell has none")
	toys().scripts.OnMouseWheel(toys(), 1)
	eq(toys().pageText:GetText(), "Page 1", "back with the wheel")
	eq(proxy(3), nil, "toy 3 is not owned")
	eq(proxy(4).attrs.toy, 1004, "toy 4's")
end)

test("Shift-click links any toy; right-click on an owned one sets the favourite", function()
	start(true)
	press("Y")
	W.modified = { CHATLINK = true }
	cell(3).scripts.PostClick(cell(3), "LeftButton")
	eq(W.linked, "[toy 1003]", "linked")
	W.modified = nil
	cell(1).scripts.PostClick(cell(1), "RightButton")
	eq(menuItems()[1].text, "Set favorite", "the favourite")
	menuItems()[1].pick()
	eq(toyCalled("favorite 1001 true"), true, "set")
	eq(cell(1).favorite:IsShown(), true, "the star now")
	HB.UI.CloseMenus()
	cell(3).scripts.PostClick(cell(3), "RightButton")
	eq(HB.UI.OpenMenu(), nil, "not owned: no menu")
	local calls = #W.toyCalls
	cell(1).scripts.PostClick(cell(1), "LeftButton")
	eq(#W.toyCalls, calls, "a plain click on an owned toy is its secure use only")
end)

test("a new toy to open: the gift icon and NEW, no use; a click opens it", function()
	start(true)
	W.toys[1].fanfare = true
	press("Y")
	eq(cell(1).icon.texture, "Interface/Icons/Item_Shop_GiftBox01", "the gift")
	eq(cell(1).new:IsShown(), true, "NEW")
	eq(proxy(1), nil, "no use yet")
	cell(1).scripts.PostClick(cell(1), "LeftButton")
	eq(toyCalled("unwrap 1001"), true, "opened")
	eq(cell(1).icon.texture, 2001, "its icon")
	eq(proxy(1).attrs.toy, 1001, "usable now")
end)

test("a toy just learned shows its page and NEW until hovered", function()
	start(true)
	press("Y")
	fire("TOYS_UPDATED", 1020, true, false)
	eq(toys().pageText:GetText(), "Page 2", "its page")
	eq(cell(2).name:GetText(), "Toy 20", "the toy")
	eq(cell(2).new:IsShown(), true, "NEW")
	cell(2).scripts.OnEnter(cell(2))
	eq(GameTooltip.toyID, 1020, "its tooltip")
	eq(cell(2).new:IsShown(), false, "seen")
	fire("TOYS_UPDATED")
	eq(cell(2).new:IsShown(), false, "stays seen")
end)

test("a drag picks the toy up; a cooldown shows", function()
	start(true)
	W.toys[2].cooldown = true
	press("Y")
	cell(1).scripts.OnDragStart(cell(1))
	eq(toyCalled("pickup 1001"), true, "picked up")
	eq(cell(2).cooldown.cd[2], 30, "the cooldown")
	eq(cell(1).cooldown.cd, nil, "none")
end)

test("the toy filter: collected, not collected, usable only, sources and expansions", function()
	start(true)
	press("Y")
	toys().filter.scripts.OnClick(toys().filter)
	local items = menuItems()
	eq(items[3].text, "Usable only", "usable only")
	eq(items[3].checked(), false, "unusable shown: off")
	items[3].toggle()
	eq(W.toyFilters.unusable, false, "unusable hidden")
	eq(#items[4].submenu, 4, "check all, uncheck all and the two valid sources")
	eq(items[5].submenu[3].text, "Classic", "the first expansion")
	items[5].submenu[4].toggle()
	eq(toyCalled("expansion 2 false"), true, "the second expansion off")
	items[2].toggle()
	eq(shownCells(), 14, "not collected hidden: the owned 14")
	eq(proxy(14).attrs.toy, 1020, "the buttons follow")
	HB.UI.CloseMenus()
	W.toyNonDefault = true
	toys().filter.scripts.OnClick(toys().filter)
	HB.UI.CloseMenus()
	fire("TOYS_UPDATED")
	eq(toys().reset:IsShown(), true, "the reset")
	toys().reset.scripts.OnClick(toys().reset)
	eq(W.toyDefaults, 1, "defaults")
	eq(shownCells(), 18, "every toy again")
end)

test("our toy search narrows the page; the game's comes back on leaving it", function()
	start(true)
	ToyBox = { searchBox = { GetText = function() return "Toy 2" end } }
	press("Y")
	eq(W.toySearch, "", "our blank search")
	local box = toys().search
	box:SetText("Toy 1")
	for _, fn in ipairs(box.hooks.OnTextChanged or {}) do fn(box) end
	eq(shownCells(), 11, "Toy 1 and 10 to 19")
	ours().tabs.mounts.scripts.OnClick(ours().tabs.mounts)
	eq(W.toySearch, "Toy 2", "the game's search back")
end)

test("in combat the toys are to look at: no button until combat ends, then the page's own", function()
	start(true)
	press("Y")
	tick()
	eq(live(1), true, "usable before")
	W.combat = true
	evalStates()
	eq(live(1), false, "not in combat")
	toys().next.scripts.OnClick(toys().next)
	eq(cell(1).name:GetText(), "Toy 19", "the page turns")
	eq(live(1), false, "still nothing to click")
	cell(1).scripts.PostClick(cell(1), "LeftButton")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(proxy(1).attrs.toy, 1019, "the page's own toy")
	eq(live(1), true, "usable again")
	eq(proxy(3), nil, "no button on an empty cell")
end)

test("leaving the toys page or closing the window in combat leaves no button after combat", function()
	start(true)
	press("Y")
	tick()
	W.combat = true
	evalStates()
	ours().tabs.mounts.scripts.OnClick(ours().tabs.mounts)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(toys().layer.frame:IsShown(), true, "the overlay back")
	for k = 1, 18 do eq(proxy(k) and proxy(k):IsShown() or false, false, "none over the hidden page " .. k) end
	ours().tabs.toys.scripts.OnClick(ours().tabs.toys)
	tick()
	eq(live(1), true, "back with the page")
	W.combat = true
	evalStates()
	press("Y")
	eq(shown(ours()), false, "closed in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	for k = 1, 18 do eq(proxy(k) and proxy(k):IsShown() or false, false, "none over the closed window " .. k) end
end)

test("the toys page first opened in combat: a grid to look at, its buttons made after combat", function()
	start(true)
	W.combat = true
	evalStates()
	press("Y")
	eq(shown(ours()), true, "opened in combat")
	eq(shownCells(), 18, "the grid")
	eq(toys().layer, nil, "no secure buttons yet")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	tick()
	eq(toys().layer ~= nil, true, "made now")
	eq(live(1), true, "the first toy usable")
end)
