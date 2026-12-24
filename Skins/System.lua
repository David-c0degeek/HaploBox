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
