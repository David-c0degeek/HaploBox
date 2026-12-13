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
