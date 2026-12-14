-- Own windows: the calendar as HaploBox's window, taking over the game's CalendarFrame (a UI panel).

local function weekday(y, m, d)   -- 1 = Sunday
	local t = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
	if m < 3 then y = y - 1 end
	return (y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + t[m] + d) % 7 + 1
end
local function numDays(y, m)
	if m == 2 then return (y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)) and 29 or 28 end
	return ({ 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 })[m]
end
local function shift(y, m, by)
	local k = y * 12 + (m - 1) + (by or 0)
	return math.floor(k / 12), k % 12 + 1
end

-- an event as GetDayEvent hands it
local function ev(kind, title, o)
	o = o or {}
	return { calendarType = kind, sequenceType = o.seq or "", title = title, isCustomTitle = o.custom ~= false,
		dontDisplayEnd = o.noEnd, modStatus = o.mod or "", inviteStatus = o.status, iconTexture = o.icon,
		difficultyName = o.difficulty or "", inviteType = o.inviteType, invitedBy = o.by or "", sequenceIndex = o.order or 0,
		startTime = { hour = o.hour or 20, minute = o.minute or 0, monthDay = o.sday or 14, month = o.smonth or 12 },
		endTime = { hour = o.ehour or 23, minute = 0, monthDay = o.eday or 14, month = o.emonth or 12 } }
end

local function calendarGame()
	W.calls = {}
	local function call(s) W.calls[#W.calls + 1] = s end
	-- W.cal.events["y-m-d"] = { event }, W.cal.pending["y-m-d"] = index
	W.cal = { now = { year = 2026, month = 12, monthDay = 14, weekday = 2 }, view = { year = 2026, month = 12 },
		events = {}, pending = {}, min = { year = 2025, month = 1 }, max = { year = 2027, month = 12 } }
	local function at(offset, day)
		local y, m = shift(W.cal.view.year, W.cal.view.month, offset)
		return y .. "-" .. m .. "-" .. day
	end
	C_Calendar = {
		GetMonthInfo = function(offset)
			local y, m = shift(W.cal.view.year, W.cal.view.month, offset)
			return { month = m, year = y, numDays = numDays(y, m), firstWeekday = weekday(y, m, 1) }
		end,
		SetMonth = function(by)
			call("month " .. by)
			W.cal.view.year, W.cal.view.month = shift(W.cal.view.year, W.cal.view.month, by)
		end,
		SetAbsMonth = function(m, y) call("abs " .. m .. " " .. y) W.cal.view = { year = y, month = m } end,
		OpenCalendar = function() call("open") end,
		GetMinDate = function() return W.cal.min end,
		GetMaxCreateDate = function() return W.cal.max end,
		GetNumDayEvents = function(offset, day) return #(W.cal.events[at(offset, day)] or {}) end,
		GetDayEvent = function(offset, day, i) return (W.cal.events[at(offset, day)] or {})[i] end,
		GetFirstPendingInvite = function(offset, day) return W.cal.pending[at(offset, day)] end,
		OpenEvent = function(o, d, i)
			call("openevent " .. o .. " " .. d .. " " .. i)
			W.cal.index = { offsetMonths = o, monthDay = d, eventIndex = i }
		end,
		GetEventIndex = function() return W.cal.index end,
		CloseEvent = function() call("close") W.cal.index = nil end,
		GetHolidayInfo = function(o, d, i)
			local e = (W.cal.events[at(o, d)] or {})[i]
			return e and { name = e.title, description = "About " .. e.title, startTime = e.startTime, endTime = e.endTime }
		end,
		GetRaidInfo = function(o, d, i)
			local e = (W.cal.events[at(o, d)] or {})[i]
			return e and { name = e.title, difficultyName = e.difficultyName, calendarType = e.calendarType,
				time = { hour = 8, minute = 0 } }
		end,
	}
	C_DateAndTime = { GetCurrentCalendarTime = function() return W.cal.now end }
	Enum.CalendarStatus = { Invited = 0, Available = 1, Declined = 2, Confirmed = 3, Out = 4, Standby = 5, Signedup = 6,
		NotSignedup = 7, Tentative = 8 }
	Enum.CalendarInviteType = { Normal = 0, Signup = 1 }
	CALENDAR_INVITESTATUS_INFO = { [0] = { name = "Invited", color = { r = 1, g = 1, b = 0 } },
		[1] = { name = "Accepted", color = { r = 0, g = 1, b = 0 } }, [6] = { name = "Signed up", color = { r = 0, g = 1, b = 0 } },
		[8] = { name = "Tentative", color = { r = 1, g = 0.5, b = 0 } } }
	CALENDAR_FIRST_WEEKDAY = 1
	CALENDAR_WEEKDAY_NAMES = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
	local months = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
		"November", "December" }
	MONTH_JANUARY, MONTH_FEBRUARY, MONTH_MARCH, MONTH_APRIL, MONTH_MAY, MONTH_JUNE = unpack(months, 1, 6)
	MONTH_JULY, MONTH_AUGUST, MONTH_SEPTEMBER, MONTH_OCTOBER, MONTH_NOVEMBER, MONTH_DECEMBER = unpack(months, 7, 12)
	CALENDAR_FULLDATE_MONTH_NAMES = months
	FULLDATE = "%s, %s %d, %d"
	function FormatShortDate(d, m) return m .. "/" .. d end
	function GameTime_GetFormattedTime(h, m) return ("%02d:%02d"):format(h, m) end
	NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
	HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
	YELLOW_FONT_COLOR = { r = 1, g = 1, b = 0 }
	NORMAL_FONT_COLOR_CODE, FONT_COLOR_CODE_CLOSE = "|cn", "|r"
	DUNGEON_NAME_WITH_DIFFICULTY = "%s (%s)"
	CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT, CALENDAR_EVENTNAME_FORMAT_RAID_RESET = "%s unlocks", "%s resets"
	CALENDAR_EVENTNAME_FORMAT_START, CALENDAR_EVENTNAME_FORMAT_END = "%s begins", "%s ends"
	CALENDAR_TOOLTIP_ONGOING, CALENDAR_TOOLTIP_DATE_RANGE = "Ongoing:", "%s - %s"
	CALENDAR_ANNOUNCEMENT_CREATEDBY_YOURSELF, CALENDAR_GUILDEVENT_INVITEDBY_YOURSELF = "You announced", "You made this guild event"
	CALENDAR_COMMUNITYEVENT_INVITEDBY_YOURSELF, CALENDAR_EVENT_INVITEDBY_YOURSELF = "You made this community event", "You invited"
	CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS = "Signed up: %s"
	CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER, CALENDAR_EVENT_INVITEDBY_PLAYER = "Announced by %s", "Invited by %s"
	CALENDAR_HOLIDAYFRAME_BEGINSENDS = "%s From %s %s to %s %s"
	CALENDAR_RAID_LOCKOUT_DESCRIPTION, CALENDAR_RAID_RESET_DESCRIPTION = "%s unlocks at %s", "%s resets at %s"
	CALENDAR_FILTERS = "Filters"
	CALENDAR_FILTER_CVARS = { { text = "Holidays", cvar = "calendarShowHolidays" }, { text = "Lockouts", cvar = "calendarShowLockouts" } }
	W.cvars = { calendarShowHolidays = true, calendarShowLockouts = false }
	C_CVar.SetCVar = function(k, v) W.cvars[k] = v == "1" call("cvar " .. k .. " " .. v) end
	-- the game's calendar: a UI panel the game opens with ShowUIPanel; HideUIPanel closes it out of combat
	local f = CreateFrame("Frame", "CalendarFrame", UIParent)
	f.shown = false
	function f:Show()
		if self.shown then return end
		self.shown = true
		for _, fn in ipairs((self.hooks or {}).OnShow or {}) do fn(self) end
	end
	function ShowUIPanel(p) p:Show() end
	function HideUIPanel(p)
		if W.combat or not p.shown then return end
		p.shown = false
	end
	function Calendar_LoadUI() return true end
	function Calendar_Show() ShowUIPanel(CalendarFrame) end
	function ToggleCalendar() if CalendarFrame.shown then HideUIPanel(CalendarFrame) else Calendar_Show() end end
end

local function start(db)
	calendarGame()
	liveShowHide()
	W.shift, W.combat = false, false
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owCalendar == nil then db.owCalendar = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("calendar") end
local function ui() return HB.Test.Calendar() end
local function calls() return table.concat(W.calls, "|") end
local function click(b, ...) b.scripts.OnClick(b, ...) end
-- the cell of this day of the month shown
local function cell(day, offset)
	for _, c in ipairs(ui().cells) do if c.day == day and c.offset == (offset or 0) then return c end end
end
local function add(day, e, m, y) local k = (y or 2026) .. "-" .. (m or 12) .. "-" .. day W.cal.events[k] = W.cal.events[k] or {} table.insert(W.cal.events[k], e) end

test("calendar: off (the default): the game's calendar", function()
	calendarGame()
	login({ modules = { ownwindows = true } })
	ToggleCalendar()
	eq(CalendarFrame.shown, true, "the game's")
	eq(ours(), nil, "ours never built")
end)

test("calendar: the game's openings show ours at today's month, as the game's would", function()
	start()
	W.cal.view = { year = 2025, month = 6 }
	ToggleCalendar()
	eq(CalendarFrame.shown, false, "the game's closed")
	eq(ours():IsShown(), true, "ours")
	eq(calls(), "abs 12 2026|open", "the month of today, and the calendar asked for its data")
	eq(ui().month:GetText(), "December 2026", "its title")
	SlashCmdList.HAPLOBOX("calendar")
	eq(ours():IsShown(), false, "/hb calendar closes it")
	SlashCmdList.HAPLOBOX("calendar")
	eq(ours():IsShown(), true, "and opens it, through the game's opener")
	eq(CalendarFrame.shown, false, "the game's closed again")
	ours():Hide()
	W.shift = true
	ToggleCalendar()
	eq(CalendarFrame.shown, true, "Shift: the game's")
end)

test("calendar: the month as the game lays it out", function()
	start()
	ToggleCalendar()
	eq(ui().weekdays[1]:GetText(), "Sunday", "weeks start on the game's first weekday")
	eq(ui().cells[1].day .. " " .. ui().cells[1].offset, "29 -1", "December 2026 starts on a Tuesday: Sunday November 29 first")
	eq(ui().cells[3].day .. " " .. ui().cells[3].offset, "1 0", "then the first, on its Tuesday")
	eq(ui().cells[1].dim:IsShown(), true, "another month's day dimmed")
	eq(ui().cells[3].dim:IsShown(), false, "this month's not")
	eq(ui().cells[34].day .. " " .. ui().cells[34].offset, "1 1", "January follows the 31st")
	eq(cell(14).today:IsShown(), true, "today marked")
	eq(cell(15).today:IsShown(), false, "only today")
	eq(cell(14).pick:IsShown(), true, "today picked at first")
	CALENDAR_FIRST_WEEKDAY = 2
	ours():Hide()
	ToggleCalendar()
	eq(ui().weekdays[1]:GetText(), "Monday", "a Monday-first client")
	eq(ui().cells[1].day .. " " .. ui().cells[1].offset, "30 -1", "Monday November 30 first")
	CALENDAR_FIRST_WEEKDAY = 3
	ours():Hide()
	ToggleCalendar()
	eq(ui().cells[1].day .. " " .. ui().cells[1].offset, "1 0", "a Tuesday-first week starts on the first")
end)

test("calendar: a day's events as the game lists them, up to four, colours and all", function()
	start()
	add(14, ev("HOLIDAY", "Feast", { seq = "ONGOING", icon = 1 }))
	add(14, ev("PLAYER", "Raid night", { status = 0, icon = 2 }))
	add(14, ev("GUILD_EVENT", "Guild meet", { mod = "CREATOR", hour = 19, minute = 30 }))
	add(14, ev("HOLIDAY", "WINTER", { custom = false, seq = "START" }))
	add(14, ev("RAID_LOCKOUT", "Naxx", { difficulty = "Heroic" }))
	add(14, ev("HOLIDAY", "Fair", { seq = "END", noEnd = true }))
	add(14, ev("SYSTEM", "Maintenance", { hour = 5 }))
	WINTER = "Winter Veil"
	ToggleCalendar()
	local c = cell(14)
	eq(c.lines[1]:GetText(), "|cffffff0020:00 Raid night|r", "the middle of a holiday left out; time, name, the invite's colour")
	eq(c.lines[2]:GetText(), "|cff8abfff19:30 Guild meet|r", "its maker's colour")
	eq(c.lines[3]:GetText(), "|cffffffffWinter Veil|r", "a holiday by name only, its name from the game's string")
	eq(c.lines[4]:GetText(), "|cffffffff|cnNaxx (Heroic)|r unlocks|r", "a lockout with its difficulty")
	eq(c.more:GetText(), "+1", "the one past four counted (a hidden end not)")
	eq(c.art.texture, 2, "the first shown event's picture behind the day")
	eq(cell(15).lines[1]:GetText(), "", "an empty day")
	W.cal.pending["2026-12-20"] = 1
	fire("CALENDAR_UPDATE_PENDING_INVITES")
	eq(cell(20).pending:IsShown(), true, "a day with an invite waiting")
	eq(cell(14).pending:IsShown(), false, "the others not")
end)

test("calendar: an event the game will not let us read is left out", function()
	start()
	local hidden = ev("PLAYER", "Secret")
	add(14, hidden)
	add(14, ev("PLAYER", "Open"))
	W.secrets = { [hidden] = true }
	ToggleCalendar()
	eq(cell(14).lines[1]:GetText(), "|cffffd100" .. "20:00 Open|r", "only the readable one")
	W.secrets = { [hidden] = true, Open = true }
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(cell(14).lines[1]:GetText(), "", "a secret title: left out")
end)

test("calendar: the day's tooltip as the game's", function()
	start()
	add(14, ev("HOLIDAY", "Feast", { seq = "ONGOING", order = 2, sday = 10, eday = 20 }))
	add(14, ev("PLAYER", "Late", { hour = 22, by = "Bob" }))
	add(14, ev("GUILD_EVENT", "Early", { hour = 9, by = "Ann", inviteType = 1, status = 8 }))
	ToggleCalendar()
	local c = cell(14)
	c.scripts.OnEnter(c)
	eq(table.concat(GameTooltip.lines, " / "), "Monday, December 14, 2026 /   / Early | 09:00 / Signed up: Tentative /   / Late | 22:00 / Invited by Bob /   / Ongoing: / Feast | 12/10 - 12/20",
		"the date, each event in time order with who made it, the ongoing ones last")
end)

test("calendar: a hovered day's tooltip follows its events: gone when none is left, back when one is", function()
	start()
	local e = ev("PLAYER", "Raid night")
	add(14, e)
	ToggleCalendar()
	local c = cell(14)
	c.scripts.OnEnter(c)
	eq(GameTooltip:IsShown(), true, "shown")
	W.secrets = { ["Raid night"] = true }
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(GameTooltip:IsShown(), false, "its one event unreadable now: no old tooltip left")
	W.secrets = {}
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(GameTooltip:IsShown() and GameTooltip.lines[3], "Raid night | 20:00", "readable again: back")
	W.cal.events["2026-12-14"] = nil
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(GameTooltip:IsShown(), false, "the last event removed")
end)

test("calendar: months back and on, within the game's range", function()
	start()
	ToggleCalendar()
	W.calls = {}
	click(ui().next)
	eq(calls(), "month 1", "on")
	eq(ui().month:GetText(), "January 2027", "the title follows")
	W.cal.max = { year = 2027, month = 1 }
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(ui().next:IsEnabled(), false, "the last month the game shows")
	W.calls = {}
	click(ui().next)
	eq(calls(), "", "no further")
	ours().scripts.OnMouseWheel(ours(), 1)
	eq(calls(), "month -1", "the wheel turns back")
	W.cal.min = { year = 2026, month = 12 }
	fire("CALENDAR_UPDATE_EVENT_LIST")
	eq(ui().prev:IsEnabled(), false, "the first month the game shows")
	W.calls = {}
	ours().scripts.OnMouseWheel(ours(), 1)
	eq(calls(), "", "no further back")
end)

test("calendar: a day's events in the list; an event opens as the game opens it", function()
	start()
	add(16, ev("HOLIDAY", "Feast", { seq = "ONGOING" }))
	add(16, ev("HOLIDAY", "Fair", { seq = "START", sday = 16, eday = 18 }))
	add(16, ev("RAID_RESET", "Naxx"))
	ToggleCalendar()
	click(cell(16))
	eq(ui().day:GetText(), "Wednesday, December 16, 2026", "the day picked")
	eq(cell(16).pick:IsShown() and not cell(14).pick:IsShown(), true, "marked")
	eq(#ui().list.flat, 2, "its shown events")
	W.calls = {}
	click(ui().list.rows[1])
	eq(calls(), "openevent 0 16 2", "the game's own index for the event")
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	eq(ui().view:IsShown(), true, "its view")
	eq(ui().view.head:GetText(), "Fair", "the holiday's name")
	eq(ui().view.body:GetText(), "About Fair From 12/16 20:00 to 12/18 23:00", "and when it runs")
	click(ui().list.rows[2])
	fire("CALENDAR_OPEN_EVENT", "RAID_RESET")
	eq(ui().view.head:GetText(), "|cnNaxx|r", "the raid")
	eq(ui().view.body:GetText(), "|cnNaxx|r resets at 08:00", "and when it resets")
end)

test("calendar: an event ours opened is closed with ours, and only that one", function()
	start()
	add(14, ev("HOLIDAY", "Fair", { seq = "START" }))
	ToggleCalendar()
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	W.calls = {}
	ours():Hide()
	eq(calls(), "close", "closing ours closes it")
	ToggleCalendar()
	eq(ui().view:IsShown(), false, "opened again: no old view")
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	W.calls = {}
	click(ours().gameButton)
	eq(CalendarFrame.shown, true, "the game's window")
	eq(calls(), "close", "ours handed over and closed its event")
	W.calls = {}
	C_Calendar.OpenEvent(0, 14, 1)
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	HideUIPanel(CalendarFrame)
	ToggleCalendar()
	ours():Hide()
	eq(calls():find("close") == nil, true, "an event the game's window opened is not ours to close")
	ToggleCalendar()
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	fire("CALENDAR_CLOSE_EVENT")
	eq(ui().view:IsShown(), false, "the game closed it: the view goes")
	W.calls = {}
	ours():Hide()
	eq(calls(), "", "and nothing left to close")
	ToggleCalendar()
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	W.calls = {}
	HB.SetOption("owCalendar", false)
	eq(ours():IsShown(), false, "switched off: ours closes")
	eq(calls(), "close", "and its event")
end)

test("calendar: the game's filters, ticked as set", function()
	start()
	ToggleCalendar()
	click(ui().filter)
	eq(HaploBoxMenu.items[1].current and not HaploBoxMenu.items[2].current, true, "each as its CVar")
	W.calls = {}
	HaploBoxMenu.items[2].pick()
	eq(calls(), "cvar calendarShowLockouts 1", "switched")
end)
