-- The collections journal and the transmogrifier. The pages' insets, models, collection and
-- spell buttons, the transmogrifier's backgrounds, preview, slots and rows, and the wardrobe
-- tabs' own selected bar keep the game's look.
local K = HaploBox.Skins

-- the journal is protected: the adapter runs out of combat only
-- blizzard: skins-collections
K.Add("Blizzard_Collections", function()
	local f = CollectionsJournal
	if not K.Panel(f) then return end
	local wardrobe = "WardrobeCollectionFrame."
	K.Controls(f, {
		sidetabs = { "TabContainer.MountsTab", "TabContainer.PetsTab", "TabContainer.ToysTab", "TabContainer.HeirloomsTab",
			"TabContainer.WardrobeTab" },
		buttons = { "MountJournal.MountButton", "PetJournal.SummonButton" },
		edits = { "MountJournal.searchBox", "PetJournal.searchBox", "ToyBox.searchBox", "HeirloomsJournal.SearchBox",
			wardrobe .. "SearchBox" },
		dropdowns = { "MountJournal.FilterDropdown", "PetJournal.FilterDropdown", "ToyBox.FilterDropdown",
			"HeirloomsJournal.FilterDropdown", "HeirloomsJournal.ClassDropdown", wardrobe .. "FilterButton",
			wardrobe .. "ClassDropdown", wardrobe .. "ItemsCollectionFrame.WeaponDropdown" },
		tabs = { wardrobe .. "ItemsTab", wardrobe .. "SetsTab" },
		scrollbars = { "MountJournal.ScrollBar", "PetJournal.ScrollBar", wardrobe .. "SetsCollectionFrame.ListContainer.ScrollBar" },
	})
end)

-- blizzard: skins-collections
K.Add("Blizzard_Transmog", function()
	local f = TransmogFrame
	if not K.Panel(f) then return end
	local content = "WardrobeCollection.TabContent."
	K.Controls(f, {
		buttons = { "OutfitCollection.SaveOutfitButton", content .. "CustomSetsFrame.NewCustomSetButton",
			content .. "SituationsFrame.DefaultsButton", content .. "SituationsFrame.ApplyButton" },
		edits = { content .. "ItemsFrame.SearchBox", content .. "SetsFrame.SearchBox" },
		dropdowns = { content .. "ItemsFrame.FilterButton", content .. "ItemsFrame.WeaponDropdown",
			content .. "ItemsFrame.WeaponSheatheDropdown", content .. "SetsFrame.FilterButton" },
		scrollbars = { "OutfitCollection.OutfitList.ScrollBar" },
	})
	-- the wardrobe's tabs come from its tab system's pool, added by AddTab
	K.Pool(K.Find(f, "WardrobeCollection.TabHeaders"), "AddTab", "tabPool", K.Tab)
end)
