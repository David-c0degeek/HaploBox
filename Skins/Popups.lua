-- The game's popups. The alert icon and the progress bar stay.
local K = HaploBox.Skins

-- blizzard: skins-popups
K.Add("login", function()
	for i = 1, 4 do
		local p = _G["StaticPopup" .. i]
		K.Panel(p, K.Keep(K.Find(p, "AlertIcon"), K.Find(p, "ProgressBarBorder"), K.Find(p, "ProgressBarFill"),
			K.Find(p, "ProgressBarSpacer")))
		for b = 1, 4 do K.Button(K.Find(p, "ButtonContainer.Button" .. b)) end
		K.Button(K.Find(p, "ExtraButton"))
		K.Edit(K.Find(p, "EditBox"))
		K.MoneyInput(K.Find(p, "MoneyInputFrame"))
		K.Fade(K.Find(p, "ItemFrame.NameFrame"))
		K.Item(K.Find(p, "ItemFrame.Item"))
	end
end)
