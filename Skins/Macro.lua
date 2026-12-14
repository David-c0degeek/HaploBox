-- The macro window.
local K = HaploBox.Skins

-- blizzard: skins-macro
K.Add("Blizzard_MacroUI", function()
	K.Panel(MacroFrame)
	for _, name in ipairs({ "MacroEditButton", "MacroCancelButton", "MacroSaveButton", "MacroDeleteButton",
		"MacroNewButton", "MacroExitButton" }) do
		K.Button(_G[name])
	end
	K.Tab(MacroFrameTab1)
	K.Tab(MacroFrameTab2)
	K.Strip(MacroFrameTextBackground)
	K.Backdrop(MacroFrameTextBackground, "footer")
	K.ScrollBar(K.Find(MacroFrameScrollFrame, "ScrollBar"))
	K.ScrollBar(K.Find(MacroFrame, "MacroSelector.ScrollBar"))
	K.Rows(K.Find(MacroFrame, "MacroSelector.ScrollBox"), K.Icon)
	K.Icon(K.Find(MacroFrame, "SelectedMacroButton"))
end)
