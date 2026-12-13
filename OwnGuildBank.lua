-- Own windows: the guild bank as HaploBox's window, in place of the game's GuildBankFrame
-- (Blizzard_GuildBankUI, opened by the game's interaction manager). The bank's tabs, the item
-- grid with the game's item actions, the game's item search, the tab's access and the
-- withdrawals left, the guild's money with deposit and withdraw, the guild's emblem, the item
-- and money logs, each tab's info text, and buying a tab. Opened by the game's interaction
-- (the "interaction" kind of OwnWindows).
local HB = HaploBox

local W, H = 700, 470
local SLOT, STEP, GROUP_GAP = 36, 40, 8
local LEFT, TOP = 14, -92
local TAB, TAB_STEP = 32, 36
local SLOTS, GROUP = 98, 14   -- the game's MAX_GUILDBANK_SLOTS_PER_TAB and NUM_SLOTS_PER_GUILDBANK_GROUP (locals of its file)
local DIM = 0.25
local ASK = "HaploBoxGuildBankMoney"
local ASK_BUY = "HaploBoxGuildBankBuy"
local ASK_TEXT = "HaploBoxGuildBankText"
local NEW_TAB = "Interface\\GuildBankFrame\\UI-GuildBankFrame-NewTab"
local MODES = { "bank", "log", "moneylog", "tabinfo" }

local win, title, limitText, money, available, depositButton, withdrawButton, search, message
local logArea, logContent, logText, infoArea, infoBox, infoNote, saveButton
local buyPanel, buyPurchased, buyCost, buyButton
local emblem = {}
local tabs, slots, modeButtons = {}, {}, {}
local state = { mode = "bank" }
-- the info text loaded for a tab: { tab, text, newer (a newer text while a draft was open),
-- awaiting (a change was announced, its text not here yet) }; revision counts the changes
local info
local revision = 0
local session = 0   -- one number per visit: a question or a split from an older one does nothing
local picker        -- the split picker: { session, tab, slot, key }, what the player saw when it opened
local noViewable = false   -- no tab may be viewed and the player is not the guild master
local paint

local function shown() return win ~= nil and win:IsShown() end

-- slot i's place as the game's: seven groups of 14, each two columns of seven (GuildBankFrameMixin:OnLoad)
local function place(i)
	local group, n = math.floor((i - 1) / GROUP), (i - 1) % GROUP
	return group * 2 + math.floor(n / 7), n % 7, group
end

-- what decides a tab's access, as text
-- blizzard: own-guild-bank
local function access(tab)
	local _, _, viewable, canDeposit, numWithdrawals, remaining = GetGuildBankTabInfo(tab)
	return table.concat({ tostring(viewable), tostring(canDeposit), tostring(numWithdrawals), tostring(remaining) }, "|")
end

-- what a slot holds and the tab's access: a split acts only while this is unchanged
-- blizzard: own-guild-bank
local function slotKey(tab, i)
	local texture, count, locked = GetGuildBankItemInfo(tab, i)
	return table.concat({ tostring(texture), tostring(count), tostring(locked), tostring(GetGuildBankItemLink(tab, i)),
		access(tab) }, "|")
end

-- the picker closes when what it was opened on changes (the merchant's rule)
-- blizzard: own-guild-bank
local function closePicker()
	picker = nil
	if not StackSplitFrame:IsShown() then return end
	for _, s in ipairs(slots) do
		if StackSplitFrame.owner == s then StackSplitCancelButton_OnClick() return end
	end
end

-- blizzard: own-guild-bank
local function stillPicked()
	return picker ~= nil and picker.session == session and GetCurrentGuildBankTab() == picker.tab
		and slotKey(picker.tab, picker.slot) == picker.key
end

-- blizzard: own-guild-bank
local function splitStack(s, n)
	local ok = stillPicked() and picker.slot == s:GetID() and n > 0
	local p = picker
	picker = nil
	if ok then SplitGuildBankItem(p.tab, p.slot, n) end
end

-- a tab's name as the game shows it
-- blizzard: own-guild-bank
local function tabName(tab)
	local name = GetGuildBankTabInfo(tab)
	if not name or name == "" then return GUILDBANK_TAB_NUMBER:format(tab) end
	return name
end

local function canEdit(tab) return tab <= GetNumGuildBankTabs() and CanEditGuildTabInfo(tab) end

-- the editor opens only on the chosen tab's text once it is here: typing before it has no text to
-- keep the draft against
local function editable()
	return info ~= nil and info.tab == GetCurrentGuildBankTab() and canEdit(info.tab)
end

-- a draft of the info text: the editor's text differs from the text loaded
local function dirty() return info ~= nil and (infoBox:GetText() or "") ~= (info.text or "") end

-- the info text saved where the game saves it (leaving the info page, a tab switch, the window
-- closing): never over a newer text, or while one is on its way
-- blizzard: own-guild-bank
local function autoSave()
	if not dirty() then return end
	if info.awaiting or info.newer then
		HB.print("guild bank: your text for " .. tabName(info.tab) .. " was not saved: someone else changed it meanwhile.")
		return
	end
	if not canEdit(info.tab) then return end
	info.text = infoBox:GetText()
	SetGuildBankText(info.tab, info.text)
end

-- the info page starts again for a new tab or a new visit: its text arrives by query
local function clearInfo()
	info = nil
	if infoBox then infoBox:SetText("") end
	HB.UI.HideAsk(ASK_TEXT)
end

-- the tab the player chose, asked for as the page shown needs (GuildBankTabMixin:OnClick)
-- blizzard: own-guild-bank
local function choose(tab)
	if state.mode == "tabinfo" then
		if tab == GetCurrentGuildBankTab() then return end
		autoSave()
		clearInfo()
	end
	SetCurrentGuildBankTab(tab)
	if state.mode == "log" then
		QueryGuildBankTab(tab)
		QueryGuildBankLog(tab)
	elseif state.mode == "moneylog" then
		QueryGuildBankLog(MAX_GUILDBANK_TABS + 1)
	elseif state.mode == "tabinfo" then
		QueryGuildBankText(tab)
	else
		QueryGuildBankTab(tab)
	end
	paint()
end

-- the page the player chose (GuildBankFrameTabMixin:OnClick)
-- blizzard: own-guild-bank
local function setMode(mode)
	if mode == state.mode then return end
	if state.mode == "tabinfo" then autoSave() end
	state.mode = mode
	local cur = GetCurrentGuildBankTab()
	if mode == "bank" then
		QueryGuildBankTab(cur)
	elseif mode == "log" then
		QueryGuildBankLog(cur)
	elseif mode == "moneylog" then
		QueryGuildBankLog(MAX_GUILDBANK_TABS + 1)
	else
		clearInfo()
		QueryGuildBankText(cur)
	end
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
	paint()
end

-- the shown tab stays while it may be viewed, else the first one that may
-- (GuildBankFrameMixin:SelectAvailableTab and IsTabViewable)
-- blizzard: own-guild-bank
local function selectAvailable()
	if select(3, GetGuildBankTabInfo(GetCurrentGuildBankTab())) then paint() return end
	for i = 1, MAX_GUILDBANK_TABS do
		if select(3, GetGuildBankTabInfo(i)) then choose(i) return end
	end
	paint()
end

-- the guild's emblem (GuildBankFrameMixin:UpdateTabard)
-- blizzard: own-guild-bank
local function paintEmblem()
	local bgUpper, bgLower, emblemUpper, emblemLower, borderUpper, borderLower = GetGuildTabardFiles()
	if not emblemUpper then bgUpper, bgLower = 180159, 180158 end
	for _, layer in ipairs({ { emblem.background, bgUpper, bgLower }, { emblem.border, borderUpper, borderLower },
		{ emblem.emblem, emblemUpper, emblemLower } }) do
		local parts, upper, lower = layer[1], layer[2], layer[3]
		parts[1]:SetTexture(upper)
		parts[2]:SetTexture(upper)
		parts[3]:SetTexture(lower)
		parts[4]:SetTexture(lower)
	end
end

-- the guild's money and what the player may still take (GuildBankFrameMixin:UpdateWithdrawMoney)
-- blizzard: own-guild-bank
local function paintMoney()
	local bank = GetGuildBankMoney()
	money:SetText(HB.FormatMoney(bank))
	local limit = GetGuildBankWithdrawMoney()
	local can = CanWithdrawGuildBankMoney()
	if limit >= 0 then
		limit = math.min(limit, can and bank or 0)
		available:SetText(GUILDBANK_AVAILABLE_MONEY .. " " .. HB.FormatMoney(limit))
		withdrawButton:SetEnabled(can and limit ~= 0)
	else
		available:SetText(GUILDBANK_AVAILABLE_MONEY .. " " .. UNLIMITED)
		withdrawButton:SetEnabled(can)
	end
end

-- the page's title with the tab's access, and the withdrawals left (GuildBankFrameMixin:UpdateTabs)
-- blizzard: own-guild-bank
local function paintTitle(tab, viewable, buying)
	local mode = state.mode
	local text, limit
	if mode == "moneylog" then
		text = GUILD_BANK_MONEY_LOG
	elseif buying then
		text = BUY_GUILDBANK_TAB
	elseif viewable then
		local name = tabName(tab)
		if mode == "log" then text = GUILDBANK_LOG_TITLE_FORMAT:format(name)
		elseif mode == "tabinfo" then text = GUILDBANK_INFO_TITLE_FORMAT:format(name)
		else text = name end
		local _, _, _, canDeposit, numWithdrawals, remaining = GetGuildBankTabInfo(tab)
		local right
		if not canDeposit and numWithdrawals == 0 then right = GUILDBANK_TAB_LOCKED
		elseif not canDeposit then right = GUILDBANK_TAB_WITHDRAW_ONLY
		elseif numWithdrawals == 0 then right = GUILDBANK_TAB_DEPOSIT_ONLY
		else right = GUILDBANK_TAB_FULL_ACCESS end
		text = text .. "  " .. right
		if mode ~= "tabinfo" then
			local stacks
			if remaining > 0 then stacks = STACKS:format(remaining)
			elseif remaining == 0 then stacks = NONE
			else stacks = UNLIMITED end
			limit = GUILDBANK_REMAINING_MONEY:format(name, stacks)
		end
	end
	title:SetText(text or "")
	limitText:SetText(limit or "")
end

-- one line of the item log, or nil for a kind the game does not show (GuildBankFrame_UpdateLog)
-- blizzard: own-guild-bank
local function itemLine(tab, i)
	local kind, name, link, count, tab1, tab2, year, month, day, hour = GetGuildBankTransaction(tab, i)
	name = NORMAL_FONT_COLOR_CODE .. (name or UNKNOWN) .. FONT_COLOR_CODE_CLOSE
	local msg
	if kind == "deposit" or kind == "withdraw" then
		msg = (kind == "deposit" and GUILDBANK_DEPOSIT_FORMAT or GUILDBANK_WITHDRAW_FORMAT):format(name, link)
		if count > 1 then msg = msg .. GUILDBANK_LOG_QUANTITY:format(count) end
	elseif kind == "move" then
		msg = GUILDBANK_MOVE_FORMAT:format(name, link, count, (GetGuildBankTabInfo(tab1)), (GetGuildBankTabInfo(tab2)))
	end
	if msg then return msg .. GUILD_BANK_LOG_TIME:format(TimeUtil.GetRecentTimeDate(year, month, day, hour)) end
end

-- one line of the money log (GuildBankFrame_UpdateMoneyLog)
-- blizzard: own-guild-bank
local MONEY_FORMATS = { deposit = "GUILDBANK_DEPOSIT_MONEY_FORMAT", withdraw = "GUILDBANK_WITHDRAW_MONEY_FORMAT",
	repair = "GUILDBANK_REPAIR_MONEY_FORMAT", withdrawForTab = "GUILDBANK_WITHDRAWFORTAB_MONEY_FORMAT",
	buyRename = "GUILDBANK_GUILD_RENAME_PURCHASE", refundRename = "GUILDBANK_GUILD_RENAME_REFUND" }
-- blizzard: own-guild-bank
local function moneyLine(i)
	local kind, name, amount, year, month, day, hour = GetGuildBankMoneyTransaction(i)
	amount = amount or 0
	name = NORMAL_FONT_COLOR_CODE .. (name or UNKNOWN) .. FONT_COLOR_CODE_CLOSE
	local coins = GetDenominationsFromCopper(amount)
	local msg
	if MONEY_FORMATS[kind] then msg = _G[MONEY_FORMATS[kind]]:format(name, coins)
	elseif kind == "buyTab" then
		msg = amount > 0 and GUILDBANK_BUYTAB_MONEY_FORMAT:format(name, coins) or GUILDBANK_UNLOCKTAB_FORMAT:format(name)
	elseif kind == "depositSummary" then msg = GUILDBANK_AWARD_MONEY_SUMMARY_FORMAT:format(coins) end
	if msg then return msg .. GUILD_BANK_LOG_TIME:format(TimeUtil.GetRecentTimeDate(year, month, day, hour)) end
end

-- the log page, newest at the top as the game's message frame inserts them
-- blizzard: own-guild-bank
local function paintLog()
	local lines = {}
	if state.mode == "log" then
		local tab = GetCurrentGuildBankTab()
		for i = GetNumGuildBankTransactions(tab), 1, -1 do lines[#lines + 1] = itemLine(tab, i) end
	else
		for i = GetNumGuildBankMoneyTransactions(), 1, -1 do lines[#lines + 1] = moneyLine(i) end
	end
	logText:SetText(table.concat(lines, "\n"))
	logContent:SetHeight(math.max(logArea:GetHeight() or 0, logText:GetStringHeight() or 0))
	logArea:UpdateBar()
end

-- the info page's note and Save (the Info frame's scripts)
local function paintInfo()
	local cur = GetCurrentGuildBankTab()
	local note = ""
	if info and info.awaiting and dirty() then note = "This tab's text is being changed by someone else: wait for it."
	elseif info and info.newer and dirty() then note = "Someone else changed this tab's text: Save asks before replacing it." end
	infoNote:SetText(note)
	saveButton:SetShown(canEdit(cur))
	saveButton:SetEnabled(editable() and not info.awaiting)
	if infoBox:HasFocus() and not editable() then infoBox:ClearFocus() end
end

-- the buy page (GuildBankFrameMixin:UpdateTabBuyingInfo)
-- blizzard: own-guild-bank
local function paintBuy(cost)
	buyPurchased:SetText(NUM_GUILDBANK_TABS_PURCHASED:format(GetNumGuildBankTabs(), MAX_BUY_GUILDBANK_TABS))
	local enough = GetGuildBankMoney() >= cost
	buyCost:SetText(COSTS_LABEL .. " " .. HB.FormatMoney(cost))
	if enough then buyCost:SetTextColor(1, 1, 1) else buyCost:SetTextColor(1, 0.1, 0.1) end
	buyButton:SetEnabled(enough)
end

-- the side tabs, the page and the labels as the game's Update and UpdateTabs
-- blizzard: own-guild-bank
paint = function()
	if not shown() then return end
	local mode = state.mode
	local n = GetNumGuildBankTabs()
	local buyIndex = (n < MAX_BUY_GUILDBANK_TABS and IsGuildLeader()) and n + 1 or nil
	local cur = GetCurrentGuildBankTab()
	if cur == buyIndex and mode == "log" and n > 0 then
		SetCurrentGuildBankTab(1)
		cur = 1
	end
	local cost = cur == buyIndex and mode == "bank" and GetGuildBankTabCost() or nil
	if cur == buyIndex and mode == "bank" and not cost and cur ~= 1 then choose(1) return end   -- every tab bought
	local unviewable = 0
	for i = 1, MAX_GUILDBANK_TABS do
		local t = tabs[i]
		if i == buyIndex then
			t.icon:SetTexture(NEW_TAB)
			t.tip = BUY_GUILDBANK_TAB
			t.icon:SetDesaturated(mode ~= "bank")
			t:SetEnabled(mode == "bank" and i ~= cur)
			HB.Style.Border(t, "bg", (mode == "bank" and i == cur) and "accent" or "border")
			t.found:Hide()
			t:Show()
		elseif i > n then
			t:Hide()
		else
			local _, icon, viewable, _, _, _, filtered = GetGuildBankTabInfo(i)
			local open = viewable == true and mode ~= "moneylog"
			t.icon:SetTexture(icon)
			t.tip = tabName(i)
			t.icon:SetDesaturated(not open)
			t:SetEnabled(open)
			t.found:SetShown(open and filtered == true)
			HB.Style.Border(t, "bg", (open and i == cur) and "accent" or "border")
			if not viewable then unviewable = unviewable + 1 end
			t:Show()
		end
	end
	noViewable = unviewable == n and not IsGuildLeader()
	local bank, logs = mode == "bank", mode == "log" or mode == "moneylog"
	local grid = bank and not noViewable and cur <= n
	local buying = bank and not noViewable and cost ~= nil
	local logBlocked = mode == "log" and noViewable
	local viewable = not noViewable and cur <= n and select(3, GetGuildBankTabInfo(cur)) == true
	if logBlocked then message:SetText(NO_VIEWABLE_GUILDBANK_LOGS)
	elseif noViewable then message:SetText(NO_VIEWABLE_GUILDBANK_TABS)
	else message:SetText(NO_GUILDBANK_TABS) end
	message:SetShown((bank and not grid and not buying) or logBlocked)
	local locked = false
	if grid then
		local _, _, _, canDeposit, numWithdrawals = GetGuildBankTabInfo(cur)
		locked = not canDeposit and numWithdrawals == 0
	end
	for i, s in ipairs(slots) do
		s:SetShown(grid)
		if grid then
			local texture, count, isLocked, filtered, quality = GetGuildBankItemInfo(cur, i)
			SetItemButtonTexture(s, texture)
			SetItemButtonCount(s, count)
			SetItemButtonDesaturated(s, isLocked)
			SetItemButtonQuality(s, quality, GetGuildBankItemLink(cur, i))
			s:SetAlpha(filtered and DIM or 1)
			s.back:SetDesaturated(locked)
		end
	end
	buyPanel:SetShown(buying)
	if buying then paintBuy(cost) end
	logArea:SetShown(logs and not logBlocked)
	if logs and not logBlocked then paintLog() end
	infoArea:SetShown(mode == "tabinfo")
	if mode == "tabinfo" then paintInfo() end
	for k, b in ipairs(modeButtons) do
		b.highlight = MODES[k] == mode
		b:Paint()
	end
	if picker and not stillPicked() then closePicker() end
	paintTitle(cur, viewable, buying)
	paintMoney()
end

-- blizzard: own-guild-bank
local function enter(s)
	GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
	GameTooltip:SetGuildBankItem(GetCurrentGuildBankTab(), s:GetID())
end

-- blizzard: own-guild-bank
local function leave()
	GameTooltip_Hide()
	ResetCursor()
end

-- a slot's click, in the game's order (GuildBankItemButtonMixin:OnClick)
-- blizzard: own-guild-bank
local function click(s, button)
	local tab, id = GetCurrentGuildBankTab(), s:GetID()
	if HandleModifiedItemClick(GetGuildBankItemLink(tab, id)) then return end
	if IsModifiedClick("SPLITSTACK") then
		if not CursorHasItem() then
			local _, count, locked = GetGuildBankItemInfo(tab, id)
			if not locked and count and count > 1 then
				picker = { session = session, tab = tab, slot = id, key = slotKey(tab, id) }
				StackSplitFrame:OpenStackSplitFrame(count, s, "BOTTOMLEFT", "TOPLEFT")
			end
		end
		return
	end
	local kind, amount = GetCursorInfo()
	if kind == "money" then
		DepositGuildBankMoney(amount)
		ClearCursor()
	elseif kind == "guildbankmoney" then
		DropCursorMoney()
		ClearCursor()
	elseif button == "RightButton" then
		AutoStoreGuildBankItem(tab, id)
		leave()
	else
		PickupGuildBankItem(tab, id)
	end
end

-- blizzard: own-guild-bank
local function pickup(s) PickupGuildBankItem(GetCurrentGuildBankTab(), s:GetID()) end

-- blizzard: own-guild-bank
local function makeSlot(w, i)
	local s = CreateFrame("ItemButton", nil, w)
	s:SetSize(SLOT, SLOT)
	s:SetID(i)
	local col, row, group = place(i)
	s:SetPoint("TOPLEFT", LEFT + col * STEP + group * GROUP_GAP, TOP - row * STEP)
	s.back = s:CreateTexture(nil, "BACKGROUND")
	s.back:SetAllPoints()
	s.back:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
	s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	s:RegisterForDrag("LeftButton")
	s:SetScript("OnClick", click)
	s:SetScript("OnEnter", enter)
	s:SetScript("OnLeave", leave)
	s:SetScript("OnDragStart", pickup)
	s:SetScript("OnReceiveDrag", pickup)
	s.UpdateTooltip = enter
	s.SplitStack = splitStack
	return s
end

-- blizzard: own-guild-bank
local function makeTab(w, i)
	local t = CreateFrame("Button", nil, w)
	t:SetSize(TAB, TAB)
	t:SetPoint("TOPRIGHT", -14, TOP - (i - 1) * TAB_STEP)
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetPoint("TOPLEFT", 2, -2)
	t.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	t.found = t:CreateTexture(nil, "OVERLAY")
	t.found:SetAllPoints()
	t.found:SetColorTexture(1, 1, 1, 0.3)
	t.found:Hide()
	HB.Style.Border(t, "bg", "border")
	t:SetScript("OnClick", function()
		if GetCurrentGuildBankTab() ~= i then PlaySound(SOUNDKIT.GUILD_BANK_OPEN_BAG) end
		choose(i)
	end)
	t:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(self.tip, nil, nil, nil, nil, true)
	end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t:SetMotionScriptsWhileDisabled(true)
	return t
end

-- one layer of the emblem: the upper and lower halves, mirrored on the right (the game's Emblem frame)
local function emblemLayer(parent, layer)
	local parts = {}
	for k, spec in ipairs({ { 40, 0.5, 1, "TOPLEFT", 0, 0 }, { 40, 1, 0.5, "TOPLEFT", 40, 0 },
		{ 20, 0.5, 1, "TOPLEFT", 0, -40 }, { 20, 1, 0.5, "TOPLEFT", 40, -40 } }) do
		local t = parent:CreateTexture(nil, layer)
		t:SetSize(40, spec[1])
		t:SetTexCoord(spec[2], spec[3], 0, 1)
		t:SetPoint(spec[4], spec[5], spec[6])
		parts[k] = t
	end
	return parts
end

-- the money question: deposit or withdraw an amount the player types; at the answer the
-- amount is checked again against what the player has, or may take now
-- blizzard: own-guild-bank
local function askMoney(withdraw)
	local asked = session
	HB.UI.Ask({ id = ASK, text = withdraw and GUILDBANK_WITHDRAW or GUILDBANK_DEPOSIT, money = true,
		acceptText = ACCEPT, declineText = CANCEL,
		accept = function(_, copper)
			if asked ~= session or not shown() or not copper or copper <= 0 then return end
			if withdraw then
				local limit, bank = GetGuildBankWithdrawMoney(), GetGuildBankMoney()
				local allowed = limit >= 0 and math.min(limit, bank) or bank
				if not CanWithdrawGuildBankMoney() or copper > allowed then
					UIErrorsFrame:AddMessage(ERR_NOT_ENOUGH_MONEY, 1, 0.1, 0.1, 1)
					return
				end
				WithdrawGuildBankMoney(copper)
			else
				if copper > GetMoney() then
					UIErrorsFrame:AddMessage(ERR_NOT_ENOUGH_MONEY, 1, 0.1, 0.1, 1)
					return
				end
				DepositGuildBankMoney(copper)
			end
		end })
end

-- buying a tab, asked first (CONFIRM_BUY_GUILDBANK_TAB); bought only for the tab and price asked
-- blizzard: own-guild-bank
local function askBuy()
	local asked = { session = session, tab = GetCurrentGuildBankTab(), cost = GetGuildBankTabCost() }
	if not asked.cost then return end
	HB.UI.Ask({ id = ASK_BUY, text = CONFIRM_BUY_GUILDBANK_TAB .. "\n" .. HB.FormatMoney(asked.cost), acceptText = YES, declineText = NO,
		accept = function()
			if asked.session ~= session or not shown() or not IsGuildLeader() or GetCurrentGuildBankTab() ~= asked.tab
				or GetNumGuildBankTabs() + 1 ~= asked.tab or GetGuildBankTabCost() ~= asked.cost
				or GetGuildBankMoney() < asked.cost then return end
			BuyGuildBankTab()
		end })
end

-- Save on the info page (GuildBankInfoSaveButton): a draft over a newer text asks first, and
-- its answer holds only for the text, tab and revision it asked about
-- blizzard: own-guild-bank
local function save()
	if not dirty() or info.awaiting or not canEdit(info.tab) then return end
	if not info.newer then
		info.text = infoBox:GetText()
		SetGuildBankText(info.tab, info.text)
		infoBox:ClearFocus()
		paintInfo()
		return
	end
	local asked = { session = session, tab = info.tab, draft = infoBox:GetText(), revision = revision }
	local function same()
		return asked.session == session and info ~= nil and info.tab == asked.tab and revision == asked.revision
			and not info.awaiting
	end
	HB.UI.Ask({ id = ASK_TEXT, text = "This tab's text changed while you edited it. Replace it with yours?",
		acceptText = YES, declineText = NO,
		accept = function()
			if not (same() and shown() and infoBox:GetText() == asked.draft and canEdit(asked.tab)) then return end
			info.text, info.newer = asked.draft, nil
			SetGuildBankText(asked.tab, asked.draft)
			paintInfo()
		end,
		decline = function()
			if not same() then return end
			info.text, info.newer = info.newer, nil
			infoBox:SetText(info.text)
			paintInfo()
		end })
end

-- a tab's info text arrived (GUILDBANK_UPDATE_TEXT): it loads unless a draft is open, which
-- stays, the newer text kept for Save's question
-- blizzard: own-guild-bank
local function textArrived(tab)
	if not shown() or tab ~= GetCurrentGuildBankTab() then return end
	local text = GetGuildBankText(tab) or ""
	if info and info.tab == tab and dirty() then
		info.awaiting = false
		if text ~= (info.newer or info.text) then
			revision = revision + 1
			HB.UI.HideAsk(ASK_TEXT)
			info.newer = text ~= info.text and text or nil
		end
	else
		revision = revision + 1
		info = { tab = tab, text = text }
		infoBox:SetText(text)
	end
	if state.mode == "tabinfo" then paintInfo() end
end

-- someone changed a tab's text (GUILDBANK_TEXT_CHANGED): saves wait until its text is here
-- blizzard: own-guild-bank
local function textChanged(tab)
	tab = tonumber(tab)
	if not shown() or tab ~= GetCurrentGuildBankTab() then return end
	if info and info.tab == tab then
		revision = revision + 1
		info.awaiting = true
		HB.UI.HideAsk(ASK_TEXT)
	end
	QueryGuildBankText(tab)
	if state.mode == "tabinfo" then paintInfo() end
end

local function build(w)
	win = w
	local mark = CreateFrame("Frame", nil, w)
	mark:SetSize(80, 60)
	mark:SetPoint("TOPLEFT", 12, -28)
	emblem.background = emblemLayer(mark, "BACKGROUND")
	emblem.border = emblemLayer(mark, "BORDER")
	emblem.emblem = emblemLayer(mark, "ARTWORK")
	title = HB.Style.Text(w, 14, "gold")
	title:SetPoint("TOPLEFT", 100, -34)
	limitText = HB.Style.Text(w, 12)
	limitText:SetPoint("TOPLEFT", 100, -56)
	search = HB.UI.Input(w, 180, SEARCH)
	search:SetPoint("TOPRIGHT", -14 - TAB - 8, -52)
	search:HookScript("OnTextChanged", function(self, typed) if typed then C_Container.SetItemSearch(self:GetText() or "") end end)
	message = HB.Style.Text(w, 13, "gold")
	message:SetPoint("TOP", -20, TOP - 120)
	message:Hide()
	for i = 1, SLOTS do slots[i] = makeSlot(w, i) end
	for i = 1, MAX_GUILDBANK_TABS do tabs[i] = makeTab(w, i) end
	local gridW, gridH = 14 * STEP + 6 * GROUP_GAP, 7 * STEP
	for k, text in ipairs({ GUILD_BANK, GUILD_BANK_LOG, GUILD_BANK_MONEY_LOG, GUILD_BANK_TAB_INFO }) do
		local b = HB.UI.Button(w, text, 120, 22)
		b:SetPoint("TOPLEFT", LEFT + (k - 1) * 124, TOP - gridH - 6)
		b:SetScript("OnClick", function() setMode(MODES[k]) end)
		modeButtons[k] = b
	end
	-- the logs: one text in a scroll area where the grid is
	logArea = HB.UI.ScrollArea(w)
	logArea:SetPoint("TOPLEFT", LEFT, TOP)
	logArea:SetSize(gridW - 12, gridH)
	logContent = CreateFrame("Frame", nil, logArea)
	logContent:SetSize(gridW - 12, gridH)
	logArea:SetScrollChild(logContent)
	logText = HB.Style.Text(logContent, 12)
	logText:SetPoint("TOPLEFT")
	logText:SetWidth(gridW - 16)
	logText:SetJustifyH("LEFT")
	logArea:Hide()
	-- the tab's info text: editable only for those the guild lets (CanEditGuildTabInfo); the box
	-- grows with its lines and the area scrolls, keeping the cursor in view
	infoArea = HB.UI.ScrollArea(w)
	infoArea:SetPoint("TOPLEFT", LEFT, TOP)
	infoArea:SetSize(gridW - 12, gridH)
	infoArea:EnableMouse(true)
	infoBox = CreateFrame("EditBox", nil, infoArea)
	infoBox:SetMultiLine(true)
	infoBox:SetMaxLetters(500)
	infoBox:SetAutoFocus(false)
	infoBox:SetFontObject("HaploBoxGameFontHighlight")
	infoBox:SetWidth(gridW - 16)
	infoBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	infoBox:SetScript("OnEditFocusGained", function(self)
		if not editable() then self:ClearFocus() end
	end)
	infoBox:SetScript("OnCursorChanged", function(_, _, y, _, h)
		local top, scroll, view = -y, infoArea:GetVerticalScroll() or 0, infoArea:GetHeight() or 0
		if top < scroll then infoArea:SetVerticalScroll(top)
		elseif top + h > scroll + view then infoArea:SetVerticalScroll(top + h - view) end
		infoArea:UpdateBar()
	end)
	infoBox:HookScript("OnTextChanged", function()
		infoArea:UpdateBar()
		if state.mode == "tabinfo" then paintInfo() end
	end)
	infoArea:SetScrollChild(infoBox)
	infoArea:SetScript("OnMouseDown", function()
		if editable() then infoBox:SetFocus() else infoBox:ClearFocus() end
	end)
	infoArea:Hide()
	infoNote = HB.Style.Text(w, 11, "gold")
	infoNote:SetPoint("TOPLEFT", 100, -74)
	saveButton = HB.UI.Button(w, SAVE_CHANGES, 120, 22)
	saveButton:SetPoint("TOPRIGHT", -14 - TAB - 8, TOP - gridH - 6)
	saveButton:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		save()
	end)
	saveButton:Hide()
	-- buying a tab (the guild master)
	buyPanel = CreateFrame("Frame", nil, w)
	buyPanel:SetPoint("TOPLEFT", LEFT, TOP - 60)
	buyPanel:SetSize(gridW, 120)
	local buyText = HB.Style.Text(buyPanel, 13)
	buyText:SetPoint("TOP")
	buyText:SetText(PURCHASE_TAB_TEXT)
	buyPurchased = HB.Style.Text(buyPanel, 11)
	buyPurchased:SetPoint("TOP", buyText, "BOTTOM", 0, -4)
	buyCost = HB.Style.Text(buyPanel, 12)
	buyCost:SetPoint("TOP", buyPurchased, "BOTTOM", 0, -14)
	buyButton = HB.UI.Button(buyPanel, BANKSLOTPURCHASE, 124, 22)
	buyButton:SetPoint("TOP", buyCost, "BOTTOM", 0, -10)
	buyButton:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		askBuy()
	end)
	buyPanel:Hide()
	money = HB.Style.Text(w, 12)
	money:SetPoint("BOTTOMLEFT", 14, 44)
	available = HB.Style.Text(w, 12)
	available:SetPoint("BOTTOMLEFT", 14, 22)
	withdrawButton = HB.UI.Button(w, WITHDRAW, 100, 22)
	withdrawButton:SetPoint("BOTTOMRIGHT", -14, 16)
	withdrawButton:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		askMoney(true)
	end)
	depositButton = HB.UI.Button(w, DEPOSIT, 100, 22)
	depositButton:SetPoint("RIGHT", withdrawButton, "LEFT", -6, 0)
	depositButton:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		askMoney(false)
	end)
end

-- blizzard: own-guild-bank
local function start(part)
	for _, e in ipairs({ "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANK_ITEM_LOCK_CHANGED", "GUILDBANK_UPDATE_MONEY",
		"GUILDBANK_UPDATE_WITHDRAWMONEY", "INVENTORY_SEARCH_UPDATE" }) do
		part:RegisterEvent(e, function() paint() end)
	end
	-- a rank or tab change: the same tab while it may still be viewed (GuildBankFrameMixin:OnEvent)
	for _, e in ipairs({ "GUILDBANK_UPDATE_TABS", "GUILD_ROSTER_UPDATE" }) do
		part:RegisterEvent(e, function(changed)
			if not shown() then return end
			local tab = GetCurrentGuildBankTab()
			if e == "GUILD_ROSTER_UPDATE" and not changed and noViewable then QueryGuildBankTab(tab) end
			selectAvailable()
		end)
	end
	part:RegisterEvent("GUILDTABARD_UPDATE", function() if shown() then paintEmblem() end end)
	part:RegisterEvent("GUILDBANKLOG_UPDATE", function()
		if shown() and (state.mode == "log" or state.mode == "moneylog") then paintLog() end
	end)
	part:RegisterEvent("GUILDBANK_UPDATE_TEXT", textArrived)
	part:RegisterEvent("GUILDBANK_TEXT_CHANGED", textChanged)
end

-- blizzard: own-guild-bank
HB.OwnWindows.Register({
	id = "guildbank", kind = "interaction", settings = { "owGuildBank" }, title = "Guild bank", name = "GuildBank",
	posKey = "owGuildBankPos", size = { W, H },
	interaction = Enum.PlayerInteractionType.GuildBanker, showEvent = "GUILDBANKFRAME_OPENED",
	closeEvent = "GUILDBANKFRAME_CLOSED",
	-- the info text is saved before the visit ends, as the game's Info frame saves on its hide
	finish = function()
		if state.mode == "tabinfo" then autoSave() end
		CloseGuildBankFrame()
	end,
	opened = function(w)
		if w:IsShown() then return end
		session = session + 1
		state.mode = "bank"
		clearInfo()
		paintEmblem()
		QueryGuildBankTab(GetCurrentGuildBankTab())
		PlaySound(SOUNDKIT.GUILD_VAULT_OPEN)
	end,
	ended = function()
		if state.mode == "tabinfo" then autoSave() end
		session = session + 1
		closePicker()
		HB.UI.HideAsk(ASK)
		HB.UI.HideAsk(ASK_BUY)
		HB.UI.HideAsk(ASK_TEXT)
		if search and (search:GetText() or "") ~= "" then
			search:SetText("")
			C_Container.SetItemSearch("")
		end
		PlaySound(SOUNDKIT.GUILD_VAULT_CLOSE)
	end,
	start = start, build = build, refresh = function() selectAvailable() end,
})

function HB.Test.GuildBank()
	return { slots = slots, tabs = tabs, title = title, limit = limitText, money = money, available = available,
		deposit = depositButton, withdraw = withdrawButton, search = search, message = message, emblem = emblem,
		picker = function() return picker end, place = place, modes = modeButtons, log = logText, logArea = logArea,
		infoArea = infoArea, infoBox = infoBox, infoNote = infoNote, save = saveButton, buyPanel = buyPanel,
		buyPurchased = buyPurchased, buyCost = buyCost, buy = buyButton, state = state }
end
