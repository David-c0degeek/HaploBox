-- The auction house: its frame, tabs, search bar, drop-downs, buttons and list scroll bars.
-- The money, price inputs, item display, list rows and token frames keep the game's look.
local K = HaploBox.Skins

-- blizzard: skins-auction
local TABS = { "BuyTab", "SellTab", "AuctionsTab", "AuctionsFrame.AuctionsTab", "AuctionsFrame.BidsTab" }
-- blizzard: skins-auction
local DROPDOWNS = { "SearchBar.FilterButton", "ItemSellFrame.Duration.Dropdown", "CommoditiesSellFrame.Duration.Dropdown" }
-- blizzard: skins-auction
local BUTTONS = { "SearchBar.FavoritesSearchButton", "SearchBar.SearchButton", "ItemSellFrame.PostButton",
	"CommoditiesSellFrame.PostButton", "ItemSellFrame.QuantityInput.MaxButton", "CommoditiesSellFrame.QuantityInput.MaxButton",
	"CommoditiesBuyFrame.BuyButton", "CommoditiesBuyFrame.BackButton", "ItemBuyFrame.BackButton",
	"ItemBuyFrame.BidFrame.BidButton", "ItemBuyFrame.BuyoutFrame.BuyoutButton", "AuctionsFrame.CancelAuctionButton",
	"AuctionsFrame.BidFrame.BidButton", "AuctionsFrame.BuyoutFrame.BuyoutButton" }
-- blizzard: skins-auction
local SCROLLBARS = { "CategoriesList.ScrollBar", "BrowseResultsFrame.ItemList.ScrollBar", "ItemBuyFrame.ItemList.ScrollBar",
	"CommoditiesBuyFrame.ItemList.ScrollBar", "ItemSellList.ScrollBar", "CommoditiesSellList.ScrollBar",
	"AuctionsFrame.AllAuctionsList.ScrollBar", "AuctionsFrame.BidsList.ScrollBar", "AuctionsFrame.ItemList.ScrollBar" }

-- blizzard: skins-auction
K.Add("Blizzard_AuctionHouseUI", function()
	local f = AuctionHouseFrame
	K.Panel(f)
	for _, path in ipairs(TABS) do K.Tab(K.Find(f, path)) end
	K.Edit(K.Find(f, "SearchBar.SearchBox"))
	for _, path in ipairs(DROPDOWNS) do K.Dropdown(K.Find(f, path)) end
	for _, path in ipairs(BUTTONS) do K.Button(K.Find(f, path)) end
	for _, path in ipairs(SCROLLBARS) do K.ScrollBar(K.Find(f, path)) end
end)
