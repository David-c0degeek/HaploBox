-- The profession window, a recipe another player linked, and customer orders. The gear slots,
-- the linked recipe's schematic, and the orders' money, reagent and output art, rows and
-- listings panel keep the game's look.
local K = HaploBox.Skins

-- The crafting page: the recipe list and the recipe on our backgrounds, the rank bar's fill in
-- our edge, the list's category headers as our buttons, the output and reagent slots as ours
-- blizzard: skins-professions
local function craftingPage(page)
	local list, form, rank = K.Find(page, "RecipeList"), K.Find(page, "SchematicForm"), K.Find(page, "RankBar")
	K.Strip(page)
	for _, panel in pairs({ list, form }) do
		K.Strip(panel)
		K.Fade(K.Find(panel, "BackgroundNineSlice"))
		K.Backdrop(panel, "footer")
	end
	K.Fade(K.Find(rank, "Background"))
	K.Fade(K.Find(rank, "Border"))
	K.Backdrop(rank, "footer")
	K.Rows(K.Find(list, "ScrollBox"), function(row)
		if K.Find(row, "CollapseButton") then K.Button(row) end
	end)
	K.Item(K.Find(form, "OutputIcon"))
	K.Pool(form, "Init", "reagentSlotPool", function(slot) K.Item(K.Find(slot, "Button")) end)
	K.Check(K.Find(form, "TrackRecipeCheckbox.Checkbox"))
	local count = K.Find(page, "CreateMultipleInputBox")
	K.Edit(count)
	K.Arrow(K.Find(count, "DecrementButton"), "left")
	K.Arrow(K.Find(count, "IncrementButton"), "right")
end

-- blizzard: skins-professions
K.Add("Blizzard_Professions", function()
	local f = ProfessionsFrame
	if K.Panel(f) then
		local tabs = { "ProfessionsOverviewTab" }
		for i = 1, 7 do tabs[#tabs + 1] = "Professions" .. i .. "Tab" end
		local page = "CraftingPage."
		K.Controls(f, { sidetabs = tabs,
			buttons = { page .. "CreateButton", page .. "CreateAllButton", page .. "ViewGuildCraftersButton" },
			dropdowns = { page .. "RecipeList.FilterDropdown" },
			edits = { page .. "RecipeList.SearchBox", page .. "MinimizedSearchBox" },
			scrollbars = { page .. "RecipeList.ScrollBar" } })
		craftingPage(f.CraftingPage)
	end
	K.Panel(InspectRecipeFrame)
end)

-- blizzard: skins-professions
K.Add("Blizzard_ProfessionsCustomerOrders", function()
	local f = ProfessionsCustomerOrdersFrame
	if not K.Panel(f) then return end
	local bar, pay = "BrowseOrders.SearchBar.", "Form.PaymentContainer."
	K.Controls(f, { tabs = { "BrowseTab", "OrdersTab" },
		buttons = { bar .. "FavoritesSearchButton", bar .. "SearchButton", "Form.BackButton", pay .. "ListOrderButton",
			pay .. "CancelOrderButton", "Form.CurrentListings.CloseButton" },
		edits = { bar .. "SearchBox" },
		dropdowns = { bar .. "FilterDropdown", "Form.OrderRecipientDropdown", pay .. "DurationDropdown" },
		scrollbars = { "BrowseOrders.CategoryList.ScrollBar", "BrowseOrders.RecipeList.ScrollBar", "MyOrdersPage.OrderList.ScrollBar",
			"Form.CurrentListings.OrderList.ScrollBar" } })
end)
