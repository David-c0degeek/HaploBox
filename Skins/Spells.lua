-- The spellbook and talents window. The talent trees, talent buttons, spec panels and the
-- spellbook page (its category tabs and search box too) keep the game's look.
local K = HaploBox.Skins

-- the window is protected: the adapter, and a tab added in combat, wait for combat to end
-- blizzard: skins-spells
K.Add("Blizzard_PlayerSpells", function()
	local f = PlayerSpellsFrame
	if not K.Panel(f) then return end
	K.MaxMin(K.Find(f, "MaximizeMinimizeButton"))
	-- the window's and the talents' tab bars: tab system pools, filled by AddTab
	for _, path in ipairs({ "TabSystem", "TalentsFrame.TabSystem" }) do K.Pool(K.Find(f, path), "AddTab", "tabPool", K.Tab) end
	K.Controls(f, { edits = { "TalentsFrame.SearchBox" }, dropdowns = { "TalentsFrame.LoadSystem.Dropdown" },
		buttons = { "TalentsFrame.ApplyButton", "TalentsFrame.InspectCopyButton", "TalentsFrame.ActiveSpec.ActivateButton" } })
end)
