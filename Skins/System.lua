-- The dressing room, game menu, loot, help, settings, click-binding, clock and calendar windows. The
-- dressing room's model backdrop, the loot cards, the help browser, the settings' key
-- binding controls and the click-binding portraits keep the game's look; the add-on list is
-- not skinned.
local HB = HaploBox
local K = HB.Skins

-- blizzard: skins-system
local function menuButton(b)
	K.Button(b)
	local text = HB.Call(b.GetFontString, b)
	if K.AnchorSafe(text) then
		local _, _, flags = text:GetFont()
		HB.Style.SetFont(text, 14, flags)
	end
end

-- blizzard: skins-system
local function setting(row)
	K.Check(K.Find(row, "Checkbox"))
	local control = K.Find(row, "Control")
	if K.Find(control, "Dropdown") then
		K.Dropdown(control.Dropdown)
		K.Arrow(K.Find(control, "DecrementButton"), "left")
		K.Arrow(K.Find(control, "IncrementButton"), "right")
	end
	local steps = K.Find(row, "SliderWithSteppers")
	if steps then
		K.Arrow(K.Find(steps, "Back"), "left")
		K.Arrow(K.Find(steps, "Forward"), "right")
		local slider = K.Find(steps, "Slider")
		if K.AnchorSafe(slider) then
			for _, key in ipairs({ "Left", "Middle", "Right" }) do K.Fade(K.Find(slider, key)) end
			local track = slider:CreateTexture(nil, "BACKGROUND")
			track:SetPoint("LEFT")
			track:SetPoint("RIGHT")
			track:SetHeight(4)
			track:SetColorTexture(HB.Style.Color("border"))
		end
	end
end

-- blizzard: skins-system
local function category(row)
	if K.Find(row, "Background") and K.Find(row, "Label") then
		K.Fade(row.Background)
		K.Title(row.Label)
		K.Backdrop(row, "footer")
	end
end

-- blizzard: skins-system
K.Add("login", function()
	K.Panel(DressUpFrame)
	K.Button(DressUpFrameCancelButton)
	K.Button(DressUpFrameResetButton)
	K.Button(K.Find(DressUpFrame, "LinkButton"))
	K.ScrollBar(K.Find(DressUpFrame, "SetSelectionPanel.ScrollBar"))

	K.Panel(HelpFrame)

	K.Panel(LootFrame)
	K.Close(K.Find(LootFrame, "ClosePanelButton"))
	K.ScrollBar(K.Find(LootFrame, "ScrollBar"))

	-- the game menu: a dialog border and header; its buttons come from a pool, filled again
	-- each time it opens
	local menu = GameMenuFrame
	if K.Backdrop(menu) then
		for _, path in ipairs({ "Border", "Header.LeftBG", "Header.RightBG", "Header.CenterBG" }) do K.Fade(K.Find(menu, path)) end
		K.Title(K.Find(menu, "Header.Text"), 16)
		K.Pool(menu, "InitButtons", "buttonPool", menuButton)
		-- each build sets every button's enter and leave scripts again
		local function rehover()
			local pool = K.Find(menu, "buttonPool")
			if not pool then return end
			for b in pool:EnumerateActive() do K.Hover(b) end
		end
		hooksecurefunc(menu, "InitButtons", function()
			if InCombatLockdown() then HB.AfterCombat(rehover, rehover) else rehover() end
		end)
	end

	-- The settings title belongs to the edge frame.
	local settings = SettingsPanel
	if not K.Backdrop(settings) then return end
	K.Strip(K.Find(settings, "NineSlice"))
	K.Fade(K.Find(settings, "Bg"))
	K.Title(K.Find(settings, "NineSlice.Text"), 16)
	for _, region in ipairs({ settings:GetRegions() }) do
		if HB.Read("string", region.GetAtlas, region) == "Options_InnerFrame" then K.Fade(region) end
	end
	K.Rows(K.Find(settings, "CategoryList.ScrollBox"), category)
	K.Rows(K.Find(settings, "Container.SettingsList.ScrollBox"), setting)
	K.Close(K.Find(settings, "ClosePanelButton"))
	for _, key in ipairs({ "GameTab", "AddOnsTab" }) do K.MiniTab(K.Find(settings, key)) end
	for _, path in ipairs({ "CloseButton", "ApplyButton", "Container.SettingsList.Header.DefaultsButton" }) do
		K.Button(K.Find(settings, path))
	end
	K.Edit(K.Find(settings, "SearchBox"))
	for _, path in ipairs({ "CategoryList.ScrollBar", "Container.SettingsList.ScrollBar" }) do K.ScrollBar(K.Find(settings, path)) end
end)

-- A context menu in the default style has one background texture. While the menu shows it
-- is see-through and our backdrop takes its place: our fill on the menu's own rectangle and
-- a thin outline a gap outside it, the scene showing between. The client's background
-- reaches past the menu for its shadow, so it is not what the fill follows; the menu keeps
-- 15 units under its entries against 8 on the other sides, which the fill evens out.
-- Menu frames and their textures go back to pools every menu shares, so the alpha is put
-- back and our backdrop taken off when the menu hides, and nothing is written on the menu.
local MENU_ART = "common-dropdown-bg"
local MENU_GAP, MENU_BOTTOM = 3, 7
local menuBacks = setmetatable({}, { __mode = "k" })   -- menu frame -> our backdrop
local menuArt = setmetatable({}, { __mode = "k" })     -- menu frame -> { its background, the alpha it had }

local function menuHidden(_, menu)
	local kept, bd = menuArt[menu], menuBacks[menu]
	if kept then
		kept[1]:SetAlpha(kept[2])
		menuArt[menu] = nil
	end
	if bd then
		bd:Hide()
		bd.fill:ClearAllPoints()
		bd:ClearAllPoints()
		bd:SetParent(nil)
	end
end

local function menuShown(_, menu)
	if type(menu) ~= "table" or HB.Call(menu.IsForbidden, menu) == true or not K.AnchorSafe(menu) then return end
	local art
	for _, region in ipairs({ menu:GetRegions() }) do
		if HB.Read("string", region.GetAtlas, region) == MENU_ART then art = region break end
	end
	local kept = menuArt[menu]
	if kept and kept[1] == art then return end   -- shown again without a hide between
	menuArt[menu] = nil                           -- a background the pool has taken back is not ours to set
	local alpha = art and HB.Read("number", art.GetAlpha, art)
	if not alpha then return end
	local bd = menuBacks[menu]
	if not bd then
		bd = CreateFrame("Frame", nil, menu)
		bd.ignoreInLayout = true   -- the menu sizes itself from what it holds
		HB.Style.Border(bd, "none", "unknown")   -- a gray outline: a black one is lost against a dark scene
		bd.fill = bd:CreateTexture(nil, "BACKGROUND")
		bd.fill:SetColorTexture(HB.Style.Color("bg"))
		menuBacks[menu] = bd
	end
	bd:SetParent(menu)
	bd:SetFrameLevel(menu:GetFrameLevel())
	bd:ClearAllPoints()
	bd:SetPoint("TOPLEFT", menu, "TOPLEFT", -MENU_GAP, MENU_GAP)
	bd:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", MENU_GAP, MENU_BOTTOM - MENU_GAP)
	bd.fill:ClearAllPoints()
	bd.fill:SetPoint("TOPLEFT", menu, "TOPLEFT")
	bd.fill:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 0, MENU_BOTTOM)
	bd:Show()
	menuArt[menu] = { art, alpha }
	art:SetAlpha(0)
end

-- blizzard: skins-system
K.Add("login", function()
	EventRegistry:RegisterCallback("MenuProxy.OnShow", menuShown, menuBacks)
	EventRegistry:RegisterCallback("MenuProxy.OnHide", menuHidden, menuBacks)
end)

-- the group manager panel at the screen's left edge: its background, the two leave buttons
-- and the drop-downs; the toggle tab, the marker tabs and buttons, the filters and the icon
-- buttons keep the game's look
-- blizzard: skins-system
K.Add("login", function()
	local f = CompactRaidFrameManager
	if not K.Backdrop(f) then return end
	K.Fade(K.Find(f, "Background"))
	K.Button(CompactRaidFrameManagerLeavePartyButton)
	K.Button(CompactRaidFrameManagerLeaveInstanceGroupButton)
	K.Dropdown(K.Find(f, "displayFrame.ModeControlDropdown"))
	K.Dropdown(K.Find(f, "displayFrame.RestrictPingsDropdown"))
end)

-- blizzard: skins-system
K.Add("Blizzard_ClickBindingUI", function()
	local f = ClickBindingFrame
	K.Panel(f)
	for _, key in ipairs({ "SaveButton", "AddBindingButton", "ResetButton" }) do K.Button(K.Find(f, key)) end
	K.Dropdown(K.Find(f, "MouseoverCastKeyDropdown"))
	K.ScrollBar(K.Find(f, "ScrollBar"))
end)

-- the clock: its alarm drop-downs and message box; the globe and check boxes keep the game's look
-- blizzard: skins-system
K.Add("Blizzard_TimeManager", function()
	local f = TimeManagerFrame
	if not K.Panel(f, K.Keep(TimeManagerGlobe)) then return end
	local alarm = "AlarmTimeFrame."
	K.Controls(f, { dropdowns = { alarm .. "HourDropdown", alarm .. "MinuteDropdown", alarm .. "AMPMDropdown" },
		edits = { "TimeManagerAlarmMessageEditBox" } })
end)

-- the calendar: its frame art has global names only; the weekday headers, the day grid and the
-- month arrows keep the game's look
-- blizzard: skins-system
local CALENDAR_ART = { "TopLeft", "TopMiddle", "TopRight", "LeftTop", "LeftMiddle", "LeftBottom", "RightTop", "RightMiddle",
	"RightBottom", "BottomLeft", "BottomMiddle", "BottomRight" }

-- a calendar dialog: its border and header art, title and close button, and its controls
-- blizzard: skins-system
local function calendarDialog(f, close, c)
	if not K.Backdrop(f) then return end
	K.Fade(K.Find(f, "Border"))
	for _, piece in ipairs({ "LeftBG", "RightBG", "CenterBG" }) do K.Fade(K.Find(f, "Header." .. piece)) end
	K.Title(K.Find(f, "Header.Text"))
	K.Close(_G[close or ""])
	-- the button bars' metal and the collars round their buttons have global names only
	for _, name in ipairs(c.art or {}) do K.Fade(_G[name]) end
	K.Controls(f, c)
end

-- blizzard: skins-system
K.Add("Blizzard_Calendar", function()
	local f = CalendarFrame
	if not K.Backdrop(f) then return end
	for _, piece in ipairs(CALENDAR_ART) do K.Fade(_G["CalendarFrame" .. piece .. "Texture"]) end
	K.Fade(CalendarMonthBackground)
	K.Fade(CalendarYearBackground)
	K.Title(CalendarMonthName)
	K.Close(CalendarCloseButton)
	K.Dropdown(K.Find(f, "FilterButton"))
	calendarDialog(CalendarViewHolidayFrame, "CalendarViewHolidayCloseButton", {})
	calendarDialog(CalendarViewRaidFrame, "CalendarViewRaidCloseButton", {})
	calendarDialog(CalendarViewEventFrame, "CalendarViewEventCloseButton", { buttons = { "CalendarViewEventAcceptButton",
		"CalendarViewEventTentativeButton", "CalendarViewEventDeclineButton", "CalendarViewEventRemoveButton" },
		scrollbars = { "CalendarViewEventDescriptionContainer.ScrollBar", "CalendarViewEventInviteList.ScrollBar" } })
	calendarDialog(CalendarCreateEventFrame, "CalendarCreateEventCloseButton", {
		art = { "CalendarCreateEventFrameButtonBackground", "CalendarCreateEventMassInviteButtonBorder",
			"CalendarCreateEventRaidInviteButtonBorder", "CalendarCreateEventCreateButtonBorder" },
		dropdowns = { "EventTypeDropdown", "HourDropdown", "MinuteDropdown", "AMPMDropdown", "DifficultyOptionDropdown",
			"CommunityDropdown" },
		edits = { "CalendarCreateEventTitleEdit", "CalendarCreateEventInviteEdit" },
		buttons = { "CalendarCreateEventInviteButton", "CalendarCreateEventMassInviteButton", "CalendarCreateEventRaidInviteButton",
			"CalendarCreateEventCreateButton" },
		scrollbars = { "CalendarCreateEventDescriptionContainer.ScrollBar", "CalendarCreateEventInviteList.ScrollBar" } })
	calendarDialog(CalendarMassInviteFrame, "CalendarMassInviteCloseButton", { dropdowns = { "CommunityDropdown", "RankDropdown" },
		edits = { "CalendarMassInviteMinLevelEdit", "CalendarMassInviteMaxLevelEdit" }, buttons = { "CalendarMassInviteAcceptButton" } })
	calendarDialog(CalendarEventPickerFrame, nil, {
		art = { "CalendarEventPickerFrameButtonBackground", "CalendarEventPickerCloseButtonBorder" },
		buttons = { "CalendarEventPickerCloseButton" }, scrollbars = { "ScrollBar" } })
	calendarDialog(CalendarTexturePickerFrame, nil, {
		art = { "CalendarTexturePickerFrameButtonBackground", "CalendarTexturePickerCancelButtonBorder",
			"CalendarTexturePickerAcceptButtonBorder" },
		buttons = { "CalendarTexturePickerCancelButton", "CalendarTexturePickerAcceptButton" }, scrollbars = { "ScrollBar" } })
end)
