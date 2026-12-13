-- Own windows: the guild bank as HaploBox's window, opened by the game's interaction.

-- W.gb: the guild bank. tabs[i] = { name, icon, viewable, deposit, withdrawals, remaining, filtered };
-- items[tab][slot] = { texture, count, locked, filtered, quality, link }; cur, money, limit, canWithdraw, leader.
local function gbGame(o)
	o = o or {}
	W.gb = {
		tabs = o.tabs or {
			{ "Mats", 11, true, true, 5, 3, false },
			{ "Gear", 12, true, true, 0, 0, false },
			{ "Officers", 13, false, false, 0, 0, false },
		},
		items = o.items or { [1] = { [1] = { 501, 20, false, false, 2, "[Silk]" }, [15] = { 502, 1, false, false, 3, "[Ring]" } } },
		cur = o.cur or 1, money = o.money or 500000, limit = o.limit or 100000, canWithdraw = o.canWithdraw ~= false,
		leader = o.leader == true,
	}
	W.calls, W.interactions, W.linked, W.money, W.errors = {}, {}, {}, o.playerMoney or 20000, {}
	local function call(s) W.calls[#W.calls + 1] = s end
	local function item(t, i) return (W.gb.items[t] or {})[i] end
	function GetNumGuildBankTabs() return #W.gb.tabs end
	function GetGuildBankTabInfo(i)
		local t = W.gb.tabs[i]
		if t then return t[1], t[2], t[3], t[4], t[5], t[6], t[7] end
	end
	function GetCurrentGuildBankTab() return W.gb.cur end
	function SetCurrentGuildBankTab(t) call("set " .. t) W.gb.cur = t end
	function QueryGuildBankTab(t) call("query " .. t) end
	function GetGuildBankItemInfo(t, i)
		local it = item(t, i)
		if it then return it[1], it[2], it[3], it[4], it[5] end
	end
	function GetGuildBankItemLink(t, i) local it = item(t, i) return it and it[6] end
	function PickupGuildBankItem(t, i) call("pickup " .. t .. " " .. i) end
	function AutoStoreGuildBankItem(t, i) call("store " .. t .. " " .. i) end
	function SplitGuildBankItem(t, i, n) call("split " .. t .. " " .. i .. " " .. n) end
	function DepositGuildBankMoney(c) call("deposit " .. c) end
	function WithdrawGuildBankMoney(c) call("withdraw " .. c) end
	function DropCursorMoney() call("drop money") end
	function ClearCursor() call("clear cursor") end
	function GetCursorInfo() return W.cursorKind, W.cursorAmount end
	function GetGuildBankMoney() return W.gb.money end
	function GetGuildBankWithdrawMoney() return W.gb.limit end
	function CanWithdrawGuildBankMoney() return W.gb.canWithdraw end
	function GetMoney() return W.money end
	function IsGuildLeader() return W.gb.leader end
	function GetGuildTabardFiles() return 1, 2, 3, 4, 5, 6 end
	function CloseGuildBankFrame() call("close") end
	C_Container = C_Container or {}
	C_Container.SetItemSearch = function(t) call("search " .. t) end
	function SetItemButtonTexture(b, t) b.shownTexture = t end
	function SetItemButtonCount(b, n) b.shownCount = n end
	function SetItemButtonQuality(b, q, link) b.shownQuality, b.shownLink = q, link end
	function SetItemButtonDesaturated(b, d) b.desat = d and true or false end
	function HandleModifiedItemClick(link)
		if not (W.modified or {}).CHATLINK then return false end
		W.linked[#W.linked + 1] = link
		return true
	end
	function CursorHasItem() return W.cursorItem == true end
	StackSplitFrame = CreateFrame("Frame", "StackSplitFrame")
	StackSplitFrame:Hide()
	function StackSplitFrame:OpenStackSplitFrame(max, owner)
		self.maxStack, self.owner = max, owner
		self:Show()
	end
	function StackSplitCancelButton_OnClick() StackSplitFrame:Hide() end
	GameTooltip.SetGuildBankItem = function(_, t, i) W.tip = t .. " " .. i end
	function GameTooltip_Hide() W.tip = nil end
	function ResetCursor() end
	UIErrorsFrame.AddMessage = function(_, text) W.errors[#W.errors + 1] = text end
	RegisterPlayerInteraction = function(t, info) call("register " .. t .. " " .. info.frame) W.interactions[t] = info end
	PlaySound = function(s) W.sound = s end
	SOUNDKIT.GUILD_VAULT_OPEN, SOUNDKIT.GUILD_VAULT_CLOSE, SOUNDKIT.GUILD_BANK_OPEN_BAG = 1, 2, 3
	SOUNDKIT.IG_MAINMENU_OPTION = SOUNDKIT.IG_MAINMENU_OPTION or 852
	MAX_GUILDBANK_TABS, GUILDBANK_TAB_NUMBER = 8, "Tab %d"
	GUILDBANK_TAB_LOCKED, GUILDBANK_TAB_WITHDRAW_ONLY = "(Locked)", "(Withdraw only)"
	GUILDBANK_TAB_DEPOSIT_ONLY, GUILDBANK_TAB_FULL_ACCESS = "(Deposit only)", "(Full access)"
	GUILDBANK_REMAINING_MONEY, STACKS, NONE, UNLIMITED = "%s: %s left", "%d stacks", "None", "Unlimited"
	GUILDBANK_AVAILABLE_MONEY, NO_VIEWABLE_GUILDBANK_TABS, NO_GUILDBANK_TABS = "Available:", "No viewable tabs", "No tabs"
	GUILDBANK_WITHDRAW, GUILDBANK_DEPOSIT, ERR_NOT_ENOUGH_MONEY = "Withdraw how much?", "Deposit how much?", "Not enough money"
	WITHDRAW, DEPOSIT, ACCEPT, CANCEL, SEARCH = "Withdraw", "Deposit", "Accept", "Cancel", "Search"
	-- slice 2: logs, info text, buying a tab. W.gb.log[tab] / W.gb.moneyLog: transactions, oldest first;
	-- W.gb.text[tab]: a tab's info text; W.gb.edit[tab]: may edit it; W.gb.cost: the next tab's price
	W.gb.log, W.gb.moneyLog = o.log or {}, o.moneyLog or {}
	W.gb.text, W.gb.edit, W.gb.cost = o.text or {}, o.edit or {}, o.cost
	MAX_BUY_GUILDBANK_TABS = 6
	function QueryGuildBankLog(t) call("log " .. t) end
	function QueryGuildBankText(t) call("text " .. t) end
	function GetNumGuildBankTransactions(t) return #(W.gb.log[t] or {}) end
	function GetGuildBankTransaction(t, i) return unpack(W.gb.log[t][i]) end
	function GetNumGuildBankMoneyTransactions() return #W.gb.moneyLog end
	function GetGuildBankMoneyTransaction(i) return unpack(W.gb.moneyLog[i]) end
	function GetDenominationsFromCopper(c) return c .. "c" end
	TimeUtil = { GetRecentTimeDate = function(y, m, d, h) return y .. "-" .. m .. "-" .. d .. " " .. h end }
	function GetGuildBankText(t) return W.gb.text[t] end
	function SetGuildBankText(t, text) call("save " .. t .. " " .. text) end
	function CanEditGuildTabInfo(t) return W.gb.edit[t] == true end
	function GetGuildBankTabCost() return W.gb.cost end
	function BuyGuildBankTab() call("buy") end
	SOUNDKIT.IG_CHARACTER_INFO_TAB = SOUNDKIT.IG_CHARACTER_INFO_TAB or 841
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
	NORMAL_FONT_COLOR_CODE, FONT_COLOR_CODE_CLOSE, UNKNOWN = "<", ">", "Unknown"
	GUILD_BANK, GUILD_BANK_LOG, GUILD_BANK_MONEY_LOG, GUILD_BANK_TAB_INFO = "Bank", "Log", "Money log", "Info"
	GUILDBANK_LOG_TITLE_FORMAT, GUILDBANK_INFO_TITLE_FORMAT, BUY_GUILDBANK_TAB = "%s log", "%s info", "Buy a tab"
	GUILDBANK_DEPOSIT_FORMAT, GUILDBANK_WITHDRAW_FORMAT = "%s put in %s", "%s took %s"
	GUILDBANK_MOVE_FORMAT, GUILDBANK_LOG_QUANTITY, GUILD_BANK_LOG_TIME = "%s moved %s x%d from %s to %s", " x%d", " (%s)"
	GUILDBANK_DEPOSIT_MONEY_FORMAT, GUILDBANK_WITHDRAW_MONEY_FORMAT = "%s gave %s", "%s took %s"
	GUILDBANK_REPAIR_MONEY_FORMAT, GUILDBANK_WITHDRAWFORTAB_MONEY_FORMAT = "%s repaired for %s", "%s paid %s for a tab"
	GUILDBANK_BUYTAB_MONEY_FORMAT, GUILDBANK_UNLOCKTAB_FORMAT = "%s bought a tab for %s", "%s unlocked a tab"
	GUILDBANK_AWARD_MONEY_SUMMARY_FORMAT = "Awards: %s"
	GUILDBANK_GUILD_RENAME_PURCHASE, GUILDBANK_GUILD_RENAME_REFUND = "%s renamed for %s", "%s refunded %s"
	NO_VIEWABLE_GUILDBANK_LOGS, SAVE_CHANGES, PURCHASE_TAB_TEXT = "No viewable logs", "Save", "Buy a new tab?"
	NUM_GUILDBANK_TABS_PURCHASED, COSTS_LABEL, BANKSLOTPURCHASE = "%d of %d bought", "Cost:", "Buy"
	CONFIRM_BUY_GUILDBANK_TAB, YES, NO = "Buy a guild bank tab?", "Yes", "No"
end

local function start(o, db)
	gbGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owGuildBank == nil then db.owGuildBank = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("guildbank") end
local function ui() return HB.Test.GuildBank() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function open()
	W.interactions[Enum.PlayerInteractionType.GuildBanker].showFunc()
	W.calls = {}
end
local function slot(i) return ui().slots[i] end
local function click(i, button) slot(i).scripts.OnClick(slot(i), button or "LeftButton") end
-- the money question with an amount typed, answered
local function answerMoney(gold, silver, copper, yes)
	advance(0.01)
	local q = HaploBoxQuestion
	q.coins[1]:SetText(gold or "")
	q.coins[2]:SetText(silver or "")
	q.coins[3]:SetText(copper or "")
	HB.Test.Answer(yes ~= false)
end

test("guild bank: off (the default): the game's route stays", function()
	gbGame()
	login({ modules = { ownwindows = true } })
	eq(calls(), "", "nothing registered")
	eq(ours(), nil, "ours never built")
end)

test("guild bank: on at login: ours is the guild banker's frame, opened and closed by the game", function()
	start()
	eq(calls(), "register 10 HaploBoxOwnGuildBankWindow", "the manager's entry")
	W.interactions[Enum.PlayerInteractionType.GuildBanker].showFunc()
	eq(shown(ours()), true, "the manager's show opens ours")
	eq(calls(), "register 10 HaploBoxOwnGuildBankWindow|query 1", "the shown tab is asked for")
	eq(W.sound, SOUNDKIT.GUILD_VAULT_OPEN, "with the game's sound")
	W.calls = {}
	W.interactions[Enum.PlayerInteractionType.GuildBanker].hideFunc()
	eq(shown(ours()), false, "the manager's hide closes it")
	eq(calls(), "", "the session is not ended again")
	eq(W.sound, SOUNDKIT.GUILD_VAULT_CLOSE, "the closing sound")
	fire("GUILDBANKFRAME_OPENED")
	eq(shown(ours()), true, "the event opens it too")
	fire("GUILDBANKFRAME_CLOSED")
	eq(shown(ours()), false, "and closes it")
	open()
	ours():Hide()
	eq(calls(), "close", "closing ours ends the visit once")
end)

test("guild bank: slots sit where the game puts them: groups of two columns of seven", function()
	start()
	local place = ui().place
	local c, r, g = place(1)
	eq(c .. " " .. r .. " " .. g, "0 0 0", "slot 1 top left")
	c, r = place(7)
	eq(c .. " " .. r, "0 6", "slot 7 at the bottom of the first column")
	c, r = place(8)
	eq(c .. " " .. r, "1 0", "slot 8 tops the second")
	c, r, g = place(15)
	eq(c .. " " .. r .. " " .. g, "2 0 1", "slot 15 starts the second group")
	c, r, g = place(98)
	eq(c .. " " .. r .. " " .. g, "13 6 6", "slot 98 bottom right")
end)

test("guild bank: slots, tabs, title and money as the game shows them", function()
	start({ items = { [1] = { [1] = { 501, 20, true, false, 2, "[Silk]" }, [2] = { 503, 1, false, true, 1, "[Junk]" } } } })
	open()
	eq(slot(1).shownTexture, 501, "the icon")
	eq(slot(1).shownCount, 20, "the count")
	eq(slot(1).desat, true, "locked: grey")
	eq(slot(1).shownLink, "[Silk]", "the quality edge with its link")
	eq(slot(2).alpha, 0.25, "not matching the search: dimmed")
	eq(slot(1).alpha, 1, "matching: full")
	eq(slot(3).shownTexture, nil, "an empty slot")
	eq(shown(ui().tabs[3]), true, "a tab you may not view is shown")
	eq(ui().tabs[3]:IsEnabled(), false, "but cannot be chosen")
	eq(shown(ui().tabs[4]), false, "no fourth tab")
	eq(ui().tabs[1].hbBorder.borderToken, "accent", "the shown tab marked")
	eq(ui().title:GetText(), "Mats  (Full access)", "the tab's name and access")
	eq(ui().limit:GetText(), "Mats: 3 stacks left", "the withdrawals left")
	eq(ui().money:GetText(), HB.FormatMoney(500000), "the guild's money")
	eq(ui().available:GetText(), "Available: " .. HB.FormatMoney(100000), "what you may take")
	eq(ui().withdraw:IsEnabled(), true, "Withdraw on")
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(calls(), "set 2|query 2", "choosing a tab asks for it")
	eq(W.sound, SOUNDKIT.GUILD_BANK_OPEN_BAG, "with the game's sound")
	eq(ui().title:GetText(), "Gear  (Deposit only)", "its access")
	eq(ui().limit:GetText(), "Gear: None left", "no withdrawals")
	eq(slot(1).back.desaturated, false, "a deposit-only tab is not locked")
	W.gb.tabs[2][4] = false
	fire("GUILDBANKBAGSLOTS_CHANGED")
	eq(ui().title:GetText(), "Gear  (Locked)", "neither: locked")
	eq(slot(1).back.desaturated, true, "its slots grey")
	W.gb.tabs[2][6] = -1
	W.gb.tabs[2][4] = true
	W.gb.tabs[2][5] = 2
	fire("GUILDBANKBAGSLOTS_CHANGED")
	eq(ui().limit:GetText(), "Gear: Unlimited left", "unlimited")
	W.gb.limit = -1
	fire("GUILDBANK_UPDATE_WITHDRAWMONEY")
	eq(ui().available:GetText(), "Available: Unlimited", "no limit on money")
	W.gb.limit, W.gb.canWithdraw = 50, false
	fire("GUILDBANK_UPDATE_WITHDRAWMONEY")
	eq(ui().available:GetText(), "Available: " .. HB.FormatMoney(0), "no right: nothing to take")
	eq(ui().withdraw:IsEnabled(), false, "Withdraw off")
end)

test("guild bank: the first tab you may view is chosen; none viewable says so", function()
	start({ cur = 3 })
	open()
	W.calls = {}
	W.interactions[Enum.PlayerInteractionType.GuildBanker].hideFunc()
	W.gb.cur = 3
	W.interactions[Enum.PlayerInteractionType.GuildBanker].showFunc()
	eq(calls(), "query 3|set 1|query 1", "a tab you may not view gives way to the first you may")
	eq(W.gb.cur, 1, "tab 1")
	W.gb.tabs[1][3], W.gb.tabs[2][3] = false, false
	W.calls = {}
	fire("GUILD_ROSTER_UPDATE")
	eq(shown(ui().message), true, "no tab to view")
	eq(ui().message:GetText(), "No viewable tabs", "the game's text")
	eq(shown(slot(1)), false, "no grid")
	eq(ui().title:GetText(), "", "no title")
	fire("GUILD_ROSTER_UPDATE")
	eq(calls(), "query 1", "a roster update with none viewable asks again, as the game's")
	W.gb.tabs[2][3] = true
	fire("GUILDBANK_UPDATE_TABS")
	eq(W.gb.cur, 2, "a tab opened to you is chosen")
	eq(shown(slot(1)), true, "the grid back")
end)

test("guild bank: no tabs at all", function()
	start({ tabs = {}, leader = true })
	open()
	eq(ui().message:GetText(), "No tabs", "the game's text")
	eq(shown(slot(1)), false, "no grid")
end)

test("guild bank: clicks as the game's: link, split, coins, right and left", function()
	start()
	open()
	W.modified = { CHATLINK = true }
	click(1)
	eq(W.linked[1], "[Silk]", "a modified click links")
	eq(calls(), "", "and does nothing else")
	W.modified = { SPLITSTACK = true }
	click(1)
	eq(shown(StackSplitFrame), true, "Shift opens the split picker")
	eq(StackSplitFrame.maxStack, 20, "up to the stack")
	eq(StackSplitFrame.owner, slot(1), "on the slot")
	slot(1).SplitStack(slot(1), 5)
	eq(calls(), "split 1 1 5", "the split")
	StackSplitFrame:Hide()
	click(15)
	eq(shown(StackSplitFrame), false, "no split of one")
	W.cursorItem = true
	click(1)
	eq(shown(StackSplitFrame), false, "nor with an item on the cursor")
	W.cursorItem, W.modified = nil, nil
	W.calls = {}
	W.cursorKind, W.cursorAmount = "money", 300
	click(1)
	eq(calls(), "deposit 300|clear cursor", "your coins dropped: deposited")
	W.calls = {}
	W.cursorKind = "guildbankmoney"
	click(1)
	eq(calls(), "drop money|clear cursor", "the guild's coins put back")
	W.cursorKind, W.calls = nil, {}
	click(1, "RightButton")
	click(1)
	eq(calls(), "store 1 1|pickup 1 1", "right-click to the bags, left-click picks up")
	W.calls = {}
	slot(2).scripts.OnDragStart(slot(2))
	slot(2).scripts.OnReceiveDrag(slot(2))
	eq(calls(), "pickup 1 2|pickup 1 2", "drag and drop")
	slot(15).scripts.OnEnter(slot(15))
	eq(W.tip, "1 15", "the tooltip")
end)

test("guild bank: a split picker closes when what it was opened on changes", function()
	start()
	open()
	W.modified = { SPLITSTACK = true }
	click(1)
	ui().tabs[2].scripts.OnClick(ui().tabs[2])
	eq(shown(StackSplitFrame), false, "a tab switch closes it")
	slot(1).SplitStack(slot(1), 5)
	eq(calls():find("split") == nil, true, "and it splits nothing")
	ui().tabs[1].scripts.OnClick(ui().tabs[1])
	click(1)
	W.gb.items[1][1][2] = 12
	fire("GUILDBANKBAGSLOTS_CHANGED")
	eq(shown(StackSplitFrame), false, "the stack changed: closed")
	click(1)
	W.gb.tabs[1][6] = 0
	fire("GUILD_ROSTER_UPDATE", true)
	eq(shown(StackSplitFrame), false, "the tab's access changed: closed")
	W.calls = {}
	click(1)
	W.gb.tabs[1][5] = 0
	slot(1).SplitStack(slot(1), 2)
	eq(calls(), "", "access changed without an event: nothing split")
	click(1)
	ours():Hide()
	eq(shown(StackSplitFrame), false, "closing the bank closes it")
end)

test("guild bank: deposit and withdraw ask the amount and check it again at the answer", function()
	start()
	open()
	ui().deposit.scripts.OnClick(ui().deposit)
	answerMoney("1", "2", "3")
	eq(calls(), "deposit 10203", "1 gold 2 silver 3 copper")
	W.calls = {}
	ui().deposit.scripts.OnClick(ui().deposit)
	answerMoney("3")
	eq(calls(), "", "more than you have: nothing sent")
	eq(W.errors[1], "Not enough money", "the game's error")
	ui().withdraw.scripts.OnClick(ui().withdraw)
	answerMoney("10")
	eq(calls(), "withdraw 100000", "up to the limit")
	W.calls = {}
	ui().withdraw.scripts.OnClick(ui().withdraw)
	advance(0.01)
	W.gb.limit = 10
	answerMoney("1")
	eq(calls(), "", "the limit fell while asking: nothing sent")
	ui().withdraw.scripts.OnClick(ui().withdraw)
	advance(0.01)
	W.gb.limit, W.gb.canWithdraw = -1, false
	answerMoney("1")
	eq(calls(), "", "the right went while asking: nothing sent")
	W.gb.canWithdraw = true
	ui().withdraw.scripts.OnClick(ui().withdraw)
	answerMoney("49")
	eq(calls(), "withdraw 490000", "no limit: up to the bank's money")
	W.calls = {}
	ui().withdraw.scripts.OnClick(ui().withdraw)
	answerMoney("", "", "")
	eq(calls(), "", "no amount: nothing")
	ui().deposit.scripts.OnClick(ui().deposit)
	advance(0.01)
	W.interactions[Enum.PlayerInteractionType.GuildBanker].hideFunc()
	eq(HB.Test.UIAsking(), nil, "closing the bank takes the question away")
	open()
	ui().deposit.scripts.OnClick(ui().deposit)
	answerMoney("1", nil, nil, false)
	eq(calls(), "", "Cancel: nothing")
end)

test("guild bank: the search is the game's item search, cleared when the bank closes", function()
	start()
	open()
	ui().search:SetText("silk")
	for _, h in ipairs(ui().search.hooks.OnTextChanged) do h(ui().search, true) end
	eq(calls(), "search silk", "the game's item search")
	W.gb.items[1][1][4] = true
	fire("INVENTORY_SEARCH_UPDATE")
	eq(slot(1).alpha, 0.25, "repainted with its answer")
	W.calls = {}
	ours():Hide()
	eq(calls(), "close|search ", "cleared on close")
end)

test("guild bank: the emblem from the guild's tabard files", function()
	start()
	open()
	eq(ui().emblem.background[1].texture, 1, "background, upper")
	eq(ui().emblem.border[3].texture, 6, "border, lower")
	eq(ui().emblem.emblem[2].texture, 3, "emblem, upper, mirrored half")
end)

local function mode(k) ui().modes[k].scripts.OnClick(ui().modes[k]) end
local function tab(i) ui().tabs[i].scripts.OnClick(ui().tabs[i]) end
local function typeInfo(text)
	ui().infoBox:SetText(text)
	for _, h in ipairs(ui().infoBox.hooks.OnTextChanged or {}) do h(ui().infoBox, true) end
end

test("guild bank: the pages ask the game for what they show, with their titles", function()
	start()
	open()
	mode(2)
	eq(calls(), "log 1", "the log asks for the tab's log")
	eq(W.sound, SOUNDKIT.IG_CHARACTER_INFO_TAB, "the game's sound")
	eq(ui().title:GetText(), "Mats log  (Full access)", "its title")
	eq(ui().limit:GetText(), "Mats: 3 stacks left", "the withdrawals still shown")
	eq(shown(slot(1)), false, "no grid")
	eq(ui().modes[2].highlight, true, "the page marked")
	W.calls = {}
	tab(2)
	eq(calls(), "set 2|query 2|log 2", "a tab in the log asks for its items and log")
	W.calls = {}
	mode(3)
	eq(calls(), "log 9", "the money log asks for the bank's money log")
	eq(ui().title:GetText(), "Money log", "its title, no access")
	eq(ui().limit:GetText(), "", "no withdrawals")
	eq(ui().tabs[1]:IsEnabled(), false, "the tabs are off in the money log")
	W.calls = {}
	mode(4)
	eq(calls(), "text 2", "the info page asks for the tab's text")
	eq(ui().title:GetText(), "Gear info  (Deposit only)", "its title")
	eq(ui().limit:GetText(), "", "no withdrawals")
	W.calls = {}
	mode(1)
	eq(calls(), "query 2", "back to the bank")
	eq(shown(slot(1)), true, "the grid")
	W.interactions[Enum.PlayerInteractionType.GuildBanker].hideFunc()
	mode(2)
	W.interactions[Enum.PlayerInteractionType.GuildBanker].showFunc()
	eq(ui().state.mode, "bank", "a new visit starts on the bank")
end)

test("guild bank: the logs, newest at the top, as the game words them", function()
	start({ log = { [1] = {
		{ "deposit", "Ann", "[Silk]", 5, nil, nil, 1, 2, 3, 4 },
		{ "withdraw", nil, "[Ring]", 1, nil, nil, 0, 0, 1, 2 },
		{ "move", "Bob", "[Ore]", 3, 1, 2, 0, 0, 0, 5 },
		{ "repair", "Cid", nil, 0, nil, nil, 0, 0, 0, 1 },
	} }, moneyLog = {
		{ "deposit", "Ann", 500, 0, 0, 0, 1 }, { "buyTab", "Bob", 0, 0, 0, 0, 2 }, { "buyTab", "Bob", 900, 0, 0, 0, 3 },
		{ "depositSummary", nil, 70, 0, 0, 0, 4 }, { "oddity", "Zed", 1, 0, 0, 0, 5 },
	} })
	open()
	mode(2)
	eq(ui().log:GetText(), "<Bob> moved [Ore] x3 from Mats to Gear (0-0-0 5)\n<Unknown> took [Ring] (0-0-1 2)\n"
		.. "<Ann> put in [Silk] x5 (1-2-3 4)", "newest first; an unknown kind adds no line")
	mode(3)
	eq(ui().log:GetText(), "Awards: 70c (0-0-0 4)\n<Bob> bought a tab for 900c (0-0-0 3)\n<Bob> unlocked a tab (0-0-0 2)\n"
		.. "<Ann> gave 500c (0-0-0 1)", "the money log, unknown kinds left out")
	W.gb.moneyLog[6] = { "withdraw", "Dee", 10, 0, 0, 0, 6 }
	fire("GUILDBANKLOG_UPDATE")
	eq(ui().log:GetText():sub(1, 13), "<Dee> took 10", "the log repaints when its answer comes")
	W.gb.tabs[1][3], W.gb.tabs[2][3], W.gb.tabs[3][3] = false, false, false
	mode(2)
	eq(ui().message:GetText(), "No viewable logs", "no tab to view: the game's text")
	eq(shown(ui().logArea), false, "no log")
end)

test("guild bank: the info text loads, and saves only when changed and allowed", function()
	start({ text = { [1] = "Mats rules" }, edit = { [1] = true } })
	open()
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	eq(ui().infoBox:GetText(), "Mats rules", "the tab's text")
	eq(shown(ui().save), true, "Save for one who may edit")
	W.calls = {}
	ui().save.scripts.OnClick(ui().save)
	eq(calls(), "", "unchanged: nothing sent")
	typeInfo("New rules")
	ui().save.scripts.OnClick(ui().save)
	eq(calls(), "save 1 New rules", "changed: saved")
	W.calls = {}
	typeInfo("Newer rules")
	tab(2)
	eq(calls(), "save 1 Newer rules|set 2|text 2", "a tab switch saves first, to the tab it was loaded for")
	eq(shown(ui().save), false, "no Save where you may not edit")
	fire("GUILDBANK_UPDATE_TEXT", 1)
	eq(ui().infoBox:GetText(), "", "another tab's text is not shown here")
	W.calls = {}
	W.gb.edit[2] = true
	W.gb.text[2] = "Gear"
	fire("GUILDBANK_UPDATE_TEXT", 2)
	typeInfo("Gear!")
	mode(1)
	eq(calls(), "save 2 Gear!|query 2", "leaving the page saves")
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 2)
	typeInfo("Gear?")
	W.gb.edit[2] = false
	W.calls = {}
	mode(1)
	eq(calls(), "query 2", "the right lost meanwhile: nothing sent")
	W.gb.edit[2] = true
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 2)
	typeInfo("Gear!!")
	W.calls = {}
	ours():Hide()
	eq(calls(), "save 2 Gear!!|close", "closing saves, before the visit ends")
end)

test("guild bank: the info text cannot be edited without the right", function()
	start({ text = { [1] = "Locked" } })
	open()
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	ui().infoArea.scripts.OnMouseDown(ui().infoArea)
	eq(ui().infoBox:HasFocus(), false, "a click does not focus it")
	ui().infoBox:SetFocus()
	eq(ui().infoBox:HasFocus(), false, "nor does the game's focus")
	eq(shown(ui().save), false, "no Save")
	W.gb.edit[1] = true
	fire("GUILD_ROSTER_UPDATE")
	ui().infoArea.scripts.OnMouseDown(ui().infoArea)
	eq(ui().infoBox:HasFocus(), true, "given the right, a click focuses it")
	eq(shown(ui().save), true, "and Save shows")
end)

test("guild bank: a draft is kept when someone else changes the text, and never saved over it unasked", function()
	start({ text = { [1] = "Old" }, edit = { [1] = true } })
	open()
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	typeInfo("Mine")
	W.calls = {}
	fire("GUILDBANK_TEXT_CHANGED", "1")
	eq(calls(), "text 1", "asked again")
	eq(ui().save:IsEnabled(), false, "Save waits for the newer text")
	mode(1)
	eq(calls(), "text 1|query 1", "leaving before it came: nothing sent")
	eq(printedMatching("was not saved"), 1, "and said so")
	mode(4)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	typeInfo("Mine")
	W.gb.text[1] = "Theirs"
	fire("GUILDBANK_TEXT_CHANGED", 1)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	eq(ui().infoBox:GetText(), "Mine", "the draft stays")
	eq(ui().infoNote:GetText() ~= "", true, "a note says the text changed")
	W.calls = {}
	ui().save.scripts.OnClick(ui().save)
	advance(0.01)
	local asked = HB.Test.UIAsking()
	eq(asked ~= nil, true, "Save asks first")
	W.gb.text[1] = "Theirs again"
	fire("GUILDBANK_TEXT_CHANGED", 1)
	local stale = asked
	eq(HB.Test.UIAsking(), nil, "a second change takes the question away")
	fire("GUILDBANK_UPDATE_TEXT", 1)
	W.calls = {}
	stale.q.accept()
	eq(calls(), "", "its answer, given late, saves nothing over the text it did not see")
	W.calls = { "text 1" }
	ui().save.scripts.OnClick(ui().save)
	advance(0.01)
	HB.Test.Answer(true)
	eq(calls(), "text 1|save 1 Mine", "Yes replaces the newest text it asked about")
	typeInfo("Mine 2")
	W.gb.text[1] = "Theirs 3"
	fire("GUILDBANK_UPDATE_TEXT", 1)
	ui().save.scripts.OnClick(ui().save)
	advance(0.01)
	HB.Test.Answer(false)
	eq(ui().infoBox:GetText(), "Theirs 3", "No loads the newer text")
	typeInfo("Draft")
	fire("GUILDBANK_TEXT_CHANGED", 1)
	fire("GUILDBANK_UPDATE_TEXT", 1)
	eq(ui().infoNote:GetText(), "", "the same text again: the draft is not stale")
	W.calls = {}
	ui().save.scripts.OnClick(ui().save)
	eq(calls(), "save 1 Draft", "and saves without asking")
	typeInfo("Late")
	W.gb.text[1] = "Other"
	fire("GUILDBANK_UPDATE_TEXT", 1)
	W.calls = {}
	ours():Hide()
	eq(calls(), "close", "closing with a stale draft sends nothing")
end)

test("guild bank: the guild master buys a tab, asked first, for the tab and price asked", function()
	start({ leader = true, cost = 10000 })
	open()
	eq(shown(ui().tabs[4]), true, "the buy tab after the last")
	eq(ui().tabs[4].tip, "Buy a tab", "its tooltip")
	tab(4)
	eq(shown(ui().buyPanel), true, "the buy page")
	eq(ui().title:GetText(), "Buy a tab", "its title")
	eq(ui().buyPurchased:GetText(), "3 of 6 bought", "tabs bought")
	eq(ui().buy:IsEnabled(), true, "the guild can pay")
	W.gb.money = 5000
	fire("GUILDBANK_UPDATE_MONEY")
	eq(ui().buy:IsEnabled(), false, "it cannot: off")
	eq((ui().buyCost.color or ui().buyCost.textColor)[2], 0.1, "the cost in red")
	W.gb.money = 50000
	fire("GUILDBANK_UPDATE_MONEY")
	W.calls = {}
	ui().buy.scripts.OnClick(ui().buy)
	advance(0.01)
	HB.Test.Answer(true)
	eq(calls(), "buy", "bought")
	ui().buy.scripts.OnClick(ui().buy)
	advance(0.01)
	W.gb.cost = 20000
	HB.Test.Answer(true)
	eq(calls(), "buy", "the price changed: nothing")
	W.gb.cost = 10000
	ui().buy.scripts.OnClick(ui().buy)
	advance(0.01)
	W.gb.tabs[4] = { "New", 14, true, true, 1, 1, false }
	W.gb.cur = 5
	HB.Test.Answer(true)
	eq(calls(), "buy", "a later buy tab at the same price: nothing")
	W.gb.tabs[4] = nil
	W.gb.cur = 4
	fire("GUILDBANK_UPDATE_MONEY")
	ui().buy.scripts.OnClick(ui().buy)
	advance(0.01)
	W.gb.leader = false
	HB.Test.Answer(true)
	eq(calls(), "buy", "no longer the guild master: nothing")
	W.gb.leader = true
	mode(2)
	eq(W.gb.cur, 1, "the log goes back to the first tab")
	eq(ui().tabs[4]:IsEnabled(), false, "the buy tab is off outside the bank page")
	mode(1)
	W.gb.cost = nil
	tab(4)
	eq(W.gb.cur, 1, "every tab bought: back to the first")
end)

test("guild bank: choosing the page or tab already shown keeps the draft; nothing is typed before the text is here", function()
	start({ text = { [1] = "Rules" }, edit = { [1] = true } })
	open()
	mode(4)
	ui().infoArea.scripts.OnMouseDown(ui().infoArea)
	eq(ui().infoBox:HasFocus(), false, "no editing before the tab's text is here")
	eq(ui().save:IsEnabled(), false, "nor Save")
	fire("GUILDBANK_UPDATE_TEXT", 1)
	ui().infoArea.scripts.OnMouseDown(ui().infoArea)
	eq(ui().infoBox:HasFocus(), true, "once it is here, a click opens the editor")
	typeInfo("Draft")
	W.calls = {}
	mode(4)
	tab(1)
	eq(calls(), "", "the same page or tab: nothing asked, nothing saved")
	eq(ui().infoBox:GetText(), "Draft", "the draft stays")
	ui().save.scripts.OnClick(ui().save)
	eq(calls(), "save 1 Draft", "and Save sends it")
end)

test("guild bank: the info text scrolls to keep the cursor in view", function()
	start({ text = { [1] = "Rules" } })
	open()
	mode(4)
	local area, box = ui().infoArea, ui().infoBox
	local view = area:GetHeight()
	box.scripts.OnCursorChanged(box, 0, -(view + 40), 0, 14)
	eq(area:GetVerticalScroll(), 54, "a line below the view scrolls up to it")
	box.scripts.OnCursorChanged(box, 0, -60, 0, 14)
	eq(area:GetVerticalScroll(), 54, "a line in view leaves it")
	box.scripts.OnCursorChanged(box, 0, -10, 0, 14)
	eq(area:GetVerticalScroll(), 10, "a line above scrolls back")
end)
