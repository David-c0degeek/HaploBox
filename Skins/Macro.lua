-- The macro window.
local K = HaploBox.Skins

-- an icon button: its slot art faded; the icon and the selected and mouse-over glows stay
local function icon(b)
	K.Strip(b, K.Keep(K.Find(b, "Icon"), K.Find(b, "SelectedTexture"), HaploBox.Call(b.GetHighlightTexture, b)))
	K.Item(b)
end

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
	K.Rows(K.Find(MacroFrame, "MacroSelector.ScrollBox"), icon)
	icon(K.Find(MacroFrame, "SelectedMacroButton"))
end)
