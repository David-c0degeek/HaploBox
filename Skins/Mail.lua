-- The mail windows: inbox, send and open mail. The page arrows and the money and COD radio
-- buttons keep the game's look; the texts drawn dark for the stationery take our colour.
local K = HaploBox.Skins

-- blizzard: skins-mail
local BUTTONS = { "OpenAllMail", "SendMailCancelButton", "SendMailMailButton", "OpenMailReportSpamButton",
	"OpenMailCancelButton", "OpenMailDeleteButton", "OpenMailReplyButton" }
-- blizzard: skins-mail
local TEXTS = { "SendMailBodyEditBox", "OpenMailBodyText", "OpenMailSalePriceMoneyFrame.Count", "OpenMailInvoiceItemLabel",
	"OpenMailInvoicePurchaser", "OpenMailInvoiceSalePrice", "OpenMailInvoiceDeposit", "OpenMailInvoiceHouseCut",
	"OpenMailInvoiceAmountReceived", "OpenMailInvoiceNotYetSent", "OpenMailInvoiceMoneyDelay", "ConsortiumMailFrame.OpeningText",
	"ConsortiumMailFrame.CrafterText", "ConsortiumMailFrame.CommissionReceived", "ConsortiumMailFrame.CrafterNote",
	"ConsortiumMailFrame.ConsortiumNote", "ConsortiumMailFrame.CommissionPaidDisplay.CommissionPaidText" }

-- blizzard: skins-mail
K.Add("login", function()
	K.Panel(MailFrame)
	K.Panel(OpenMailFrame)
	K.Strip(InboxFrame)
	for i = 1, 7 do
		local row = _G["MailItem" .. i]
		K.Strip(row)
		K.Icon(K.Find(row, "Button"), _G["MailItem" .. i .. "ButtonCODBackground"])
	end
	K.Tab(MailFrameTab1)
	K.Tab(MailFrameTab2)
	for _, name in ipairs(BUTTONS) do K.Button(_G[name]) end
	K.Strip(SendMailFrame, K.Keep(SendMailErrorCoin))
	for _, name in ipairs({ "SendMailScrollFrame", "OpenMailScrollFrame" }) do
		local scroll = _G[name]
		K.Strip(scroll)
		K.ScrollBar(K.Find(scroll, "ScrollBar"))
	end
	K.Strip(SendMailMoneyInset)
	K.Strip(SendMailMoneyBg)
	K.MoneyInput(SendMailMoney)
	-- the name and subject boxes' pieces have global names only
	for _, name in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox" }) do
		for _, piece in ipairs({ "Left", "Middle", "Right" }) do K.Fade(_G[name .. piece]) end
		K.Edit(_G[name])
	end
	for i = 1, 16 do
		-- a send slot's item is its normal texture (SetNormalTexture); its slot background is unnamed
		local send = _G["SendMailAttachment" .. i]
		K.Icon(send, send and HaploBox.Call(send.GetNormalTexture, send))
		K.Item(_G["OpenMailAttachmentButton" .. i])
	end
	K.Item(OpenMailLetterButton)
	K.Item(OpenMailMoneyButton)
	for _, path in ipairs(TEXTS) do K.Text(K.Find(_G, path)) end
	-- the plus and minus before an invoice's deposit and house cut are unnamed
	for _, name in ipairs({ "OpenMailDepositMoneyFrame", "OpenMailHouseCutMoneyFrame" }) do
		local money = _G[name]
		for _, r in ipairs(money and { money:GetRegions() } or {}) do
			if HaploBox.Call(r.GetObjectType, r) == "FontString" then K.Text(r) end
		end
	end
end)

-- a book, plaque or letter read from an item: its page and material faded, the page text the
-- game colours for the material on each page in the light quest colours
-- blizzard: skins-mail
K.Add("login", function()
	local f = ItemTextFrame
	if not K.Panel(f) then return end
	K.ScrollBar(K.Find(ItemTextScrollFrame, "ScrollBar"))
	local page = ItemTextPageText
	if not page then return end
	-- after the frame's own handler colours the page, which it does as a text begins
	f:HookScript("OnEvent", function(_, event)
		if event ~= "ITEM_TEXT_BEGIN" then return end
		local text, title = GetMaterialTextColors("Stone")
		pcall(page.SetTextColor, page, "P", text[1], text[2], text[3])
		for _, h in ipairs({ "H1", "H2", "H3" }) do pcall(page.SetTextColor, page, h, title[1], title[2], title[3]) end
	end)
end)
