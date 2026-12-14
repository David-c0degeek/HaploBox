-- The trade window. The player's money input is forbidden and keeps the game's look; the
-- accept highlights and the trade button's warning icon stay.
local K = HaploBox.Skins

-- blizzard: skins-trade
K.Add("login", function()
	K.Panel(TradeFrame)
	K.Fade(K.Find(TradeFrame, "RecipientOverlay"))
	for _, name in ipairs({ "TradeRecipientItemsInset", "TradeRecipientEnchantInset", "TradePlayerItemsInset",
		"TradePlayerEnchantInset", "TradePlayerInputMoneyInset", "TradeRecipientMoneyInset", "TradeRecipientMoneyBg" }) do
		K.Strip(_G[name])
	end
	for i = 1, 7 do
		for _, side in ipairs({ "Player", "Recipient" }) do
			local slot = "Trade" .. side .. "Item" .. i
			K.Fade(_G[slot .. "SlotTexture"])
			K.Fade(_G[slot .. "NameFrame"])
			K.Item(_G[slot .. "ItemButton"])
		end
	end
	K.Button(TradeFrameTradeButton)
	K.Button(TradeFrameCancelButton)
end)
