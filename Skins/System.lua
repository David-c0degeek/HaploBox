-- The dressing room, game menu, loot, help, settings and click-binding windows. The
-- dressing room's model backdrop, the loot cards, the help browser, the settings' inner
-- divider and rows, and the click-binding portraits keep the game's look; the add-on list is
-- not skinned.
local K = HaploBox.Skins

-- blizzard: skins-system
K.Add("login", function()
	K.Panel(DressUpFrame)
	K.Button(DressUpFrameCancelButton)
	K.Button(DressUpFrameResetButton)
	K.Button(K.Find(DressUpFrame, "LinkButton"))
	K.ScrollBar(K.Find(DressUpFrame, "SetSelectionPanel.ScrollBar"))

	K.Panel(HelpFrame)

	K.Panel(LootFrame)
	K.Close(K.Find(LootFrame, "ClosePanelButton"))
	K.ScrollBar(K.Find(LootFrame, "ScrollBar"))

	-- the game menu: a dialog border and header; its buttons come from a pool, filled again
	-- each time it opens
	local menu = GameMenuFrame
	if K.Backdrop(menu) then
		for _, path in ipairs({ "Border", "Header.LeftBG", "Header.RightBG", "Header.CenterBG" }) do K.Fade(K.Find(menu, path)) end
		K.Title(K.Find(menu, "Header.Text"))
		K.Pool(menu, "InitButtons", "buttonPool", K.Button)
	end

	-- the settings: the title sits on the edge frame, so only the edge's pieces fade; the
	-- frame's own textures are its inner divider
	local settings = SettingsPanel
	if not K.Backdrop(settings) then return end
	K.Strip(K.Find(settings, "NineSlice"))
	K.Fade(K.Find(settings, "Bg"))
	K.Title(K.Find(settings, "NineSlice.Text"))
	K.Close(K.Find(settings, "ClosePanelButton"))
	for _, key in ipairs({ "GameTab", "AddOnsTab" }) do K.MiniTab(K.Find(settings, key)) end
	for _, path in ipairs({ "CloseButton", "ApplyButton", "Container.SettingsList.Header.DefaultsButton" }) do
		K.Button(K.Find(settings, path))
	end
	K.Edit(K.Find(settings, "SearchBox"))
	for _, path in ipairs({ "CategoryList.ScrollBar", "Container.SettingsList.ScrollBar" }) do K.ScrollBar(K.Find(settings, path)) end
end)

-- blizzard: skins-system
K.Add("Blizzard_ClickBindingUI", function()
	local f = ClickBindingFrame
	K.Panel(f)
	for _, key in ipairs({ "SaveButton", "AddBindingButton", "ResetButton" }) do K.Button(K.Find(f, key)) end
	K.Dropdown(K.Find(f, "MouseoverCastKeyDropdown"))
	K.ScrollBar(K.Find(f, "ScrollBar"))
end)
