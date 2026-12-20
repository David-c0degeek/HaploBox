-- The merchant, guild charter, guild registrar, tabard, bank, flight master, class trainer and
-- pet stable windows. The
-- merchant's page arrows, the tabard's model, emblem and pattern arrows, and the flight
-- master's route map keep the game's look.
local K = HaploBox.Skins

-- blizzard: skins-vendors
local CHARTER_TEXTS = { "PetitionFrameCharterTitle", "PetitionFrameMasterTitle", "PetitionFrameMemberTitle",
	"PetitionFrameCharterName", "PetitionFrameMasterName", "PetitionFrameInstructions", "AvailableServicesText",
	"GuildRegistrarText", "GuildRegistrarPurchaseText" }
for i = 1, 9 do CHARTER_TEXTS[#CHARTER_TEXTS + 1] = "PetitionFrameMemberName" .. i end

-- blizzard: skins-vendors
local BUTTONS = { "PetitionFrameCancelButton", "PetitionFrameSignButton", "PetitionFrameRequestButton",
	"PetitionFrameRenameButton", "GuildRegistrarFrameGoodbyeButton", "GuildRegistrarFrameCancelButton",
	"GuildRegistrarFramePurchaseButton", "TabardFrameAcceptButton", "TabardFrameCancelButton", "BankFramePurchaseButton" }

-- a merchant slot: its slot and name art faded, the item edged
-- blizzard: skins-vendors
local function ware(name)
	K.Fade(_G[name .. "SlotTexture"])
	K.Fade(_G[name .. "NameFrame"])
	K.Item(_G[name .. "ItemButton"])
end

-- blizzard: skins-vendors
K.Add("login", function()
	K.Panel(MerchantFrame)
	K.Tab(MerchantFrameTab1)
	K.Tab(MerchantFrameTab2)
	K.Dropdown(K.Find(MerchantFrame, "FilterDropdown"))
	for i = 1, 12 do ware("MerchantItem" .. i) end
	ware("MerchantBuyBackItem")
	-- the repair icons are cut from one sheet by the game, so the icon keeps its crop
	for _, name in ipairs({ "MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton",
		"MerchantSellAllJunkButton" }) do
		local b = _G[name]
		K.Strip(b, K.Keep(K.Find(b, "Icon")))
		K.Button(b)
	end
	for _, name in ipairs({ "MerchantMoneyInset", "MerchantMoneyBg", "MerchantExtraCurrencyInset", "MerchantExtraCurrencyBg",
		"TabardFrameMoneyInset", "TabardFrameMoneyBg" }) do
		K.Strip(_G[name])
	end

	for _, name in ipairs({ "PetitionFrame", "GuildRegistrarFrame" }) do
		local f = _G[name]
		K.Panel(f)
		K.ScrollBar(K.Find(f, "ScrollBar"))
	end
	for _, name in ipairs(CHARTER_TEXTS) do K.Text(_G[name]) end
	K.Strip(GuildRegistrarFrameEditBox)
	K.Edit(GuildRegistrarFrameEditBox)

	K.Panel(TabardFrame, K.Keep(TabardFrameEmblemTopRight, TabardFrameEmblemBottomRight, TabardFrameEmblemTopLeft,
		TabardFrameEmblemBottomLeft))
	K.Fade(TabardFrameCustomizationBorder)
	for i = 1, 5 do
		for _, piece in ipairs({ "Left", "Middle", "Right" }) do K.Fade(_G["TabardFrameCustomization" .. i .. piece]) end
	end

	for _, name in ipairs(BUTTONS) do K.Button(_G[name]) end

	-- the bags part may take the bank away and give it back: only alpha and our child backdrop
	-- are touched, so the skin goes with it
	K.Panel(BankFrame)
	K.Fade(K.Find(BankFrame, "BankPanel.NineSlice"))
	K.Button(K.Find(BankFrame, "BankPanel.MoneyFrame.WithdrawButton"))
	K.Button(K.Find(BankFrame, "BankPanel.MoneyFrame.DepositButton"))

	-- the route map is drawn on the inset's background
	K.Panel(TaxiFrame, K.Keep(K.Find(TaxiFrame, "InsetBg")))
end)

-- the class trainer: its Train button, filter, scroll bar, skill bar and inset; the skill rows
-- keep the game's look
-- blizzard: skins-vendors
K.Add("Blizzard_TrainerUI", function()
	local f = ClassTrainerFrame
	if not K.Panel(f) then return end
	K.Controls(f, { buttons = { "TrainButton" }, dropdowns = { "FilterDropdown" }, scrollbars = { "ScrollBar" } })
	K.Strip(K.Find(f, "bottomInset"))
	-- the bar's art has global names only; its fill stays
	for _, piece in ipairs({ "Left", "Right", "Middle", "Background" }) do K.Fade(_G["ClassTrainerStatusBar" .. piece]) end
	K.Backdrop(ClassTrainerStatusBar, "footer")
end)

-- the pet stable: its art and Purchase button; the pet slots, model and diet keep the game's look
-- blizzard: skins-vendors
K.Add("Blizzard_StableUI", function()
	if K.Panel(PetStableFrame) then K.Button(K.Find(PetStableFrame, "purchaseButton")) end
end)

-- the guild bank: its frame, marble and tab title art, tabs, buttons, search and scroll bars;
-- the slot backdrops, the black fill behind them, the guild's emblem and portrait and the bank
-- tab icons keep the game's look
-- blizzard: skins-vendors
local GUILD_BANK_ART = { "RedMarbleBG", "TabTitleBG", "TabTitleBGLeft", "TabTitleBGRight", "TabLimitBG", "TabLimitBGLeft",
	"TabLimitBGRight" }
-- blizzard: skins-vendors
K.Add("Blizzard_GuildBankUI", function()
	local f = GuildBankFrame
	if not K.Panel(f, K.Keep(K.Find(f, "Portrait"), K.Find(f, "BlackBG"))) then return end
	for _, key in ipairs(GUILD_BANK_ART) do K.Fade(K.Find(f, key)) end
	-- its edge pieces have global names only
	for _, side in ipairs({ "BottomLeft", "BottomRight", "TopRight", "TopLeft", "Left", "Right", "Top", "Bottom" }) do
		K.Fade(_G["GuildBankFrame" .. side .. "Outer"])
		K.Fade(_G["GuildBankFrame" .. side .. "Inner"])
	end
	K.Controls(f, { tabs = { "GuildBankFrameTab1", "GuildBankFrameTab2", "GuildBankFrameTab3", "GuildBankFrameTab4" },
		buttons = { "DepositButton", "WithdrawButton", "BuyInfo.PurchaseButton", "Info.SaveButton" },
		edits = { "GuildItemSearchBox" }, scrollbars = { "Log.ScrollBar", "Info.ScrollFrame.ScrollBar" } })
end)
