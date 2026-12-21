-- The profession window, a recipe another player linked, and customer orders. The gear slots,
-- the linked recipe's schematic, and the orders' money, reagent and output art, rows and
-- listings panel keep the game's look.
local K = HaploBox.Skins

-- a rank bar: its fill in our edge. The fill is as tall as the bar but drawn 3 px below its
-- frame, and keeps its full width (441) when a narrower bar masks it, so the edge runs from the
-- fill's corner to the bar's own right end.
-- blizzard: skins-professions
local function rankBar(bar)
	K.Fade(K.Find(bar, "Background"))
	K.Fade(K.Find(bar, "Border"))
	local bd, fill = K.Backdrop(bar, "footer"), K.Find(bar, "Fill")
	if not (bd and fill and K.AnchorSafe(fill)) then return end
	bd:ClearAllPoints()
	bd:SetPoint("TOPLEFT", fill, "TOPLEFT", -1, 1)
	bd:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, -4)
end

-- a recipe row: its craftable count at the row's right end, the name cut short before it. The
-- game puts the count right after the name, so the counts shift with each name's length; this
-- is the one place the skin moves a game text.
-- blizzard: skins-professions
local function recipeRow(row)
	local label, count = K.Find(row, "Label"), K.Find(row, "Count")
	if not (K.AnchorSafe(label) and K.AnchorSafe(count) and row.SetCraftableCount) then return end
	count:ClearAllPoints()
	-- clear of the lock icon at the right end of a disabled recipe, which may have a count too
	count:SetPoint("RIGHT", row, "RIGHT", -20, 0)
	-- with both ends anchored the label width the game sets no longer applies
	label:SetPoint("RIGHT", count, "LEFT")
	-- a hidden count keeps its last text and so its width, which would cut the name short
	local function dropHidden()
		if not count:IsShown() then count:SetText("") end
	end
	dropHidden()
	hooksecurefunc(row, "SetCraftableCount", dropHidden)
end

-- The crafting page: the recipe list and the recipe on our backgrounds, the rank bar's fill in
-- our edge, the list's category headers as our buttons, the output and reagent slots as ours
-- blizzard: skins-professions
local function craftingPage(page)
	local list, form = K.Find(page, "RecipeList"), K.Find(page, "SchematicForm")
	K.Strip(page)
	for _, panel in pairs({ list, form }) do
		K.Strip(panel)
		K.Fade(K.Find(panel, "BackgroundNineSlice"))
		K.Backdrop(panel, "footer")
	end
	rankBar(K.Find(page, "RankBar"))
	K.Rows(K.Find(list, "ScrollBox"), function(row)
		if K.Find(row, "CollapseButton") then K.Button(row) else recipeRow(row) end
	end)
	K.Item(K.Find(form, "OutputIcon"))
	K.Pool(form, "Init", "reagentSlotPool", function(slot) K.Item(K.Find(slot, "Button")) end)
	K.Check(K.Find(form, "TrackRecipeCheckbox"))
	local count = K.Find(page, "CreateMultipleInputBox")
	K.Edit(count)
	-- the step buttons' art has empty margins, and the decrement one ends 1 px from Create All
	K.Arrow(K.Find(count, "DecrementButton"), "left", -3)
	K.Arrow(K.Find(count, "IncrementButton"), "right", -3)
end

local CARDS = { "PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }   -- blizzard: skins-professions

-- The overview page: each profession's card on our background (inset: the game overlaps the
-- cards by a few pixels), its rank bar, and its spell buttons' slot frames as our edge; the
-- unlearn mark stays
-- blizzard: skins-professions
local function bookPage(page)
	local content = K.Find(page, "ProfessionsContentFrame")
	for _, key in ipairs(CARDS) do
		local card = K.Find(content, key)
		K.Fade(K.Find(card, "Background"))
		K.Backdrop(card, "footer", -5)
		rankBar(K.Find(card, "StatusBar"))
		for _, b in ipairs(K.Find(card, "spellButtons") or {}) do
			K.Fade(K.Find(b, "IconBorder"))
			local icon = K.Find(b, "IconTexture")
			if icon then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			K.Backdrop(b, "footer", 1)
		end
	end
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
		bookPage(f.BookPage)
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
