-- Own windows: the guild bank as HaploBox's window, in place of the game's GuildBankFrame
-- (Blizzard_GuildBankUI, opened by the game's interaction manager). The bank's tabs, the item
-- grid with the game's item actions, the game's item search, the tab's access and the
-- withdrawals left, the guild's money with deposit and withdraw, and the guild's emblem.
-- Opened by the game's interaction (the "interaction" kind of OwnWindows).
local HB = HaploBox

local W, H = 700, 470
local SLOT, STEP, GROUP_GAP = 36, 40, 8
local LEFT, TOP = 14, -92
local TAB, TAB_STEP = 32, 36
local SLOTS, GROUP = 98, 14   -- the game's MAX_GUILDBANK_SLOTS_PER_TAB and NUM_SLOTS_PER_GUILDBANK_GROUP (locals of its file)
local DIM = 0.25
local ASK = "HaploBoxGuildBankMoney"

local win, title, limitText, money, available, depositButton, withdrawButton, search, message
local emblem = {}
local tabs, slots = {}, {}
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

-- the tab the player chose (GuildBankTabMixin:OnClick)
-- blizzard: own-guild-bank
local function choose(tab)
	SetCurrentGuildBankTab(tab)
	QueryGuildBankTab(tab)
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

-- the tab's title with its access, and the withdrawals left (GuildBankFrameMixin:UpdateTabs)
-- blizzard: own-guild-bank
local function paintTitle(tab, viewable)
	if not viewable then
		title:SetText("")
		limitText:SetText("")
		return
	end
	local _, _, _, canDeposit, numWithdrawals, remaining = GetGuildBankTabInfo(tab)
	local text
	if not canDeposit and numWithdrawals == 0 then text = GUILDBANK_TAB_LOCKED
	elseif not canDeposit then text = GUILDBANK_TAB_WITHDRAW_ONLY
	elseif numWithdrawals == 0 then text = GUILDBANK_TAB_DEPOSIT_ONLY
	else text = GUILDBANK_TAB_FULL_ACCESS end
	title:SetText(tabName(tab) .. "  " .. text)
	local stacks
	if remaining > 0 then stacks = STACKS:format(remaining)
	elseif remaining == 0 then stacks = NONE
	else stacks = UNLIMITED end
	limitText:SetText(GUILDBANK_REMAINING_MONEY:format(tabName(tab), stacks))
end

-- the side tabs, the grid and the labels as the game's Update and UpdateTabs
-- blizzard: own-guild-bank
paint = function()
	if not shown() then return end
	local n, cur = GetNumGuildBankTabs(), GetCurrentGuildBankTab()
	local unviewable = 0
	for i = 1, MAX_GUILDBANK_TABS do
		local t = tabs[i]
		if i > n then
			t:Hide()
		else
			local _, icon, viewable, _, _, _, filtered = GetGuildBankTabInfo(i)
			t.icon:SetTexture(icon)
			t.icon:SetDesaturated(not viewable)
			t:SetEnabled(viewable == true)
			t.found:SetShown(viewable == true and filtered == true)
			HB.Style.Border(t, "bg", (viewable and i == cur) and "accent" or "border")
			if not viewable then unviewable = unviewable + 1 end
			t:Show()
		end
	end
	noViewable = unviewable == n and not IsGuildLeader()
	local grid = not noViewable and cur <= n
	local viewable = grid and select(3, GetGuildBankTabInfo(cur)) == true
	if noViewable then message:SetText(NO_VIEWABLE_GUILDBANK_TABS)
	elseif cur > n then message:SetText(NO_GUILDBANK_TABS) end
	message:SetShown(not grid)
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
	if picker and not stillPicked() then closePicker() end
	paintTitle(cur, viewable)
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
		GameTooltip:SetText(tabName(i), nil, nil, nil, nil, true)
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
end

-- blizzard: own-guild-bank
HB.OwnWindows.Register({
	id = "guildbank", kind = "interaction", settings = { "owGuildBank" }, title = "Guild bank", name = "GuildBank",
	posKey = "owGuildBankPos", size = { W, H },
	interaction = Enum.PlayerInteractionType.GuildBanker, showEvent = "GUILDBANKFRAME_OPENED",
	closeEvent = "GUILDBANKFRAME_CLOSED",
	finish = function() CloseGuildBankFrame() end,
	opened = function(w)
		if w:IsShown() then return end
		session = session + 1
		paintEmblem()
		QueryGuildBankTab(GetCurrentGuildBankTab())
		PlaySound(SOUNDKIT.GUILD_VAULT_OPEN)
	end,
	ended = function()
		session = session + 1
		closePicker()
		HB.UI.HideAsk(ASK)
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
		picker = function() return picker end, place = place }
end
