-- The profession window, a recipe another player linked, and customer orders. The recipe page
-- art, gear slots, reagents and rank bar, the linked recipe's schematic, and the orders' money,
-- reagent and output art, rows and listings panel keep the game's look.
local K = HaploBox.Skins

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
