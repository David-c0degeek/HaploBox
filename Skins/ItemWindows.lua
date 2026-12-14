-- Gem socketing, item upgrades and achievements. Their art is faded piece by piece: the
-- sockets, upgrade panels, the achievement banner and rows are regions of the same windows and
-- keep the game's look.
local K = HaploBox.Skins

local PANEL = { "NineSlice", "Bg", "TopTileStreaks", "Inset.NineSlice", "Inset.Bg" }

-- our backdrop, f's art at the given paths faded, its title and close button; false when f
-- cannot take our backdrop, nothing changed
local function window(f, art)
	if not K.Backdrop(f) then return false end
	for _, path in ipairs(art) do K.Fade(K.Find(f, path)) end
	K.Title(K.Find(f, "TitleContainer.TitleText"))
	K.Close(K.Find(f, "CloseButton"))
	return true
end

-- blizzard: skins-items
K.Add("Blizzard_ItemSocketingUI", function()
	local f = ItemSocketingFrame
	local art = { unpack(PANEL) }
	-- the parchment edge round the item's text
	for _, side in ipairs({ "Top", "Bottom", "Left", "Right" }) do art[#art + 1] = "ParchmentFrame-" .. side end
	if not window(f, art) then return end
	K.Button(K.Find(f, "SocketingContainer.ApplySocketsButton"))
	K.ScrollBar(K.Find(_G, "ItemSocketingScrollFrame.ScrollBar"))
end)

-- blizzard: skins-items
K.Add("Blizzard_ItemUpgradeUI", function()
	local f = ItemUpgradeFrame
	if not window(f, PANEL) then return end
	K.Button(K.Find(f, "UpgradeButton"))
	K.Dropdown(K.Find(f, "ItemInfo.Dropdown"))
end)

-- the achievement window: rock, metal and wood (the metal and wood corners and the category
-- parchment have only global names; the wood edge is a backdrop's pieces); the header keeps
-- its banner and title
local GLOBAL_ART = { "MetalBorderLeft", "MetalBorderRight", "MetalBorderBottom", "MetalBorderTop", "MetalBorderTopLeft",
	"MetalBorderTopRight", "MetalBorderBottomLeft", "MetalBorderBottomRight", "WoodBorderTopLeft", "WoodBorderTopRight",
	"WoodBorderBottomLeft", "WoodBorderBottomRight", "CategoriesBG" }
-- blizzard: skins-items
K.Add("Blizzard_AchievementUI", function()
	local f = AchievementFrame
	if not K.Backdrop(f) then return end
	for _, name in ipairs(GLOBAL_ART) do K.Fade(_G["AchievementFrame" .. name]) end
	for _, path in ipairs({ "Background", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
		"BottomEdge", "LeftEdge", "RightEdge", "HeaderDetails.TopTileStreaks" }) do
		K.Fade(K.Find(f, path))
	end
	K.Close(AchievementFrameCloseButton)
	for _, key in ipairs({ "Tab1", "Tab2", "Tab3" }) do K.Tab(K.Find(f, key)) end
	K.Button(K.Find(f, "HeaderDetails.Back"))
	K.Dropdown(K.Find(f, "HeaderDetails.Filters.FilterDropdown"))
	K.Edit(K.Find(f, "HeaderDetails.Filters.SearchBox"))
	for _, path in ipairs({ "Categories.ScrollBar", "AchievementFrameAchievements.ScrollBar", "AchievementFrameStats.ScrollBar" }) do
		K.ScrollBar(K.Find(f, path) or K.Find(_G, path))
	end
end)
