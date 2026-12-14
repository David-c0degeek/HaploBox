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
		eventID = o.id,
		startTime = { hour = o.hour or 20, minute = o.minute or 0, monthDay = o.sday or 14, month = o.smonth or 12 },
		endTime = { hour = o.ehour or 23, minute = 0, monthDay = o.eday or 14, month = o.emonth or 12 } }
end

local function calendarGame()
	W.calls = {}
	local function call(s) W.calls[#W.calls + 1] = s end
	-- W.cal.events["y-m-d"] = { event }, W.cal.pending["y-m-d"] = index
	W.cal = { now = { year = 2026, month = 12, monthDay = 14, weekday = 2 }, view = { year = 2026, month = 12 },
		events = {}, pending = {}, min = { year = 2025, month = 1 }, max = { year = 2027, month = 12, monthDay = 31 },
		canEdit = false, namesReady = true, invites = {}, sort = { "status", false }, textures = {} }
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
		GetEventInfo = function() return W.cal.info end,
		EventCanEdit = function() return W.cal.canEdit end,
		EventAvailable = function() call("available") end,
		EventSignUp = function() call("signup") end,
		EventTentative = function() call("tentative") end,
		EventDecline = function() call("decline") end,
		RemoveEvent = function() call("remove") end,
		AreNamesReady = function() return W.cal.namesReady end,
		GetNumInvites = function() return #W.cal.invites end,
		EventGetInvite = function(i) return W.cal.invites[i] end,
		EventGetInviteResponseTime = function(i) return (W.cal.invites[i] or {}).responded end,
		EventGetInviteSortCriterion = function() return W.cal.sort[1], W.cal.sort[2] end,
		EventSortInvites = function(c, r) call("sort " .. c .. " " .. tostring(r)) end,
		EventGetTextures = function(t) return W.cal.textures[t] or {} end,
		ContextMenuSelectEvent = function(o, d, i) call("select " .. o .. " " .. d .. " " .. i) end,
		ContextMenuEventSignUp = function() call("ctx signup") end,
		ContextMenuInviteAvailable = function() call("ctx available") end,
		ContextMenuInviteTentative = function() call("ctx tentative") end,
		ContextMenuInviteDecline = function() call("ctx decline") end,
		ContextMenuInviteRemove = function() call("ctx remove") end,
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
	Enum.CalendarEventType = { Raid = 0, Dungeon = 1, PvP = 2, Meeting = 3, Other = 4, HeroicDeprecated = 5 }
	CalendarEventTypeNames = { [0] = "Raid", [1] = "Dungeon", [2] = "PvP", [3] = "Meeting", [4] = "Other" }
	W.difficulties = { [3] = { "10 Player" }, [4] = { "25 Player" }, [7] = { "Looking For Raid" }, [5] = { "10 Player (Heroic)", true } }
	function GetDifficultyInfo(id)
		local d = W.difficulties[id]
		if not d then return nil end
		return d[1], "raid", d[2] == true, false, d[2] == true, false
	end
	CalendarUtil = { GetCalendarInviteStatusInfo = function(s)
		return CALENDAR_INVITESTATUS_INFO[s] or { name = "Unknown", color = { r = 0.5, g = 0.5, b = 0.5 } }
	end }
	GREEN_FONT_COLOR, GRAY_FONT_COLOR = { r = 0.1, g = 1, b = 0.1 }, { r = 0.5, g = 0.5, b = 0.5 }
	CALENDAR_VIEW_EVENT, CALENDAR_VIEW_GUILD_EVENT = "Event", "Guild Event"
	CALENDAR_VIEW_COMMUNITY_EVENT, CALENDAR_VIEW_ANNOUNCEMENT = "Community Event", "Guild Announcement"
	CALENDAR_VIEW_EVENTTITLE_LOCKED, CALENDAR_VIEW_EVENTTYPE = "%s (Locked)", "%s - %s"
	CALENDAR_EVENT_CREATORNAME = "Created by %s"
	CALENDAR_SIGNUP, ACCEPT, DECLINE = "Sign Up", "Accept", "Decline"
	CALENDAR_VIEW_EVENT_TENTATIVE, CALENDAR_VIEW_EVENT_REMOVE = "Tentative", "Remove"
	CALENDAR_TOOLTIP_SIGNUPBUTTON, CALENDAR_TOOLTIP_AVAILABLEBUTTON = "tip signup", "tip available"
	CALENDAR_TOOLTIP_TENTATIVEBUTTON, CALENDAR_TOOLTIP_DECLINEBUTTON = "tip tentative", "tip decline"
	CALENDAR_TOOLTIP_REMOVESIGNUPBUTTON, CALENDAR_TOOLTIP_REMOVEBUTTON = "tip remove signup", "tip remove"
	CALENDAR_TOOLTIP_INVITE_RESPONDED = "Responded:"
	CALENDAR_ACCEPT_INVITATION, CALENDAR_TENTATIVE_INVITATION = "Accept Invitation", "Tentative"
	CALENDAR_DECLINE_INVITATION, CALENDAR_REMOVE_INVITATION = "Decline Invitation", "Remove Event"
	NAME, CLASS, STATUS, RETRIEVING_INVITE_LIST = "Name", "Class", "Status", "Retrieving invite list"
	CALENDAR_INVITESTATUS_INFO = { [0] = { name = "Invited", color = { r = 1, g = 1, b = 0 } },
		[1] = { name = "Accepted", color = { r = 0, g = 1, b = 0 } }, [6] = { name = "Signed up", color = { r = 0, g = 1, b = 0 } },
		[8] = { name = "Tentative", color = { r = 1, g = 0.5, b = 0 } }, [2] = { name = "Declined", color = { r = 1, g = 0, b = 0 } },
		[7] = { name = "Not signed up", color = { r = 1, g = 1, b = 1 } } }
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
	NORMAL_FONT_COLOR = CreateColor(1, 0.82, 0)
	HIGHLIGHT_FONT_COLOR = CreateColor(1, 1, 1)
	YELLOW_FONT_COLOR = CreateColor(1, 1, 0)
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

-- the open event as GetEventInfo hands it
local function info(kind, title, o)
	o = o or {}
	return { title = title, calendarType = kind, description = o.text or "Bring flasks", creator = o.creator or "Ann",
		eventType = o.type or 0, textureIndex = o.texture, isLocked = o.locked == true, hasPendingInvite = o.pending == true,
		inviteStatus = o.status or 0, inviteType = o.inviteType or 0, communityName = o.community,
		time = { year = o.year or 2026, month = o.month or 12, monthDay = o.day or 16, weekday = o.weekday or 4, hour = 20, minute = 30 } }
end
-- the event opened from the day list, the game answering with its kind
local function openPlayer(i, day)
	add(day or 16, ev(i.calendarType, i.title, { id = 77, sday = day or 16 }))
	W.cal.info = i
	ToggleCalendar()
	click(cell(day or 16))
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", i.calendarType)
	return ui().event
end
local function buttons(e)
	local out = {}
	for _, b in ipairs(e.buttons) do
		if b:IsShown() then out[#out + 1] = b.label:GetText() .. (b:IsEnabled() and "+" or "-") end
	end
	return table.concat(out, " ")
end
local function button(e, key) for _, b in ipairs(e.buttons) do if b.key == key then return b end end end

test("calendar: a player's event in its view, as the game's", function()
	start()
	W.cal.textures[0] = {
		{ title = "Naxxramas (LFR)", difficultyId = 7, mapId = 533, isLfr = true, iconTexture = 11 },
		{ title = "Naxxramas", difficultyId = 3, mapId = 533, iconTexture = 12 },
		{ title = "Naxxramas", difficultyId = 4, mapId = 533, iconTexture = 13 },
		{ title = "Onyxia", difficultyId = 3, mapId = 249, iconTexture = 14 },
	}
	local e = openPlayer(info("PLAYER", "Raid night", { texture = 3, pending = true }))
	eq(ui().view:IsShown() and e:IsShown(), true, "the event view")
	eq(ui().view.head:GetText(), "Raid night", "its title")
	eq(e.kind:GetText(), "Event", "its kind")
	eq(e.community:GetText(), "", "no guild or community")
	eq(e.type:GetText(), "Raid - |cnNaxxramas (25 Player)|r", "the instance named after its non-LFR texture, with this difficulty")
	eq(e.icon.texture, 11, "the instance's picture: its first texture's")
	eq(e.creator:GetText(), "Created by Ann", "who made it")
	eq(e.when:GetText(), "Wednesday, December 16, 2026  20:30", "when")
	eq(e.description:GetText(), "Bring flasks", "its description")
	eq(buttons(e), "Accept+ Tentative+ Decline+ Remove+", "every answer open to an invite")
	eq(button(e, "accept").flash:IsShown() and not button(e, "remove").flash:IsShown(), true, "an invite not answered: the answers lit")
	W.cal.info = info("PLAYER", "Raid night", { type = 3, status = 1 })
	fire("CALENDAR_UPDATE_EVENT")
	eq(e.type:GetText(), "Meeting", "a meeting: its kind only")
	eq(e.icon.texture, "Interface\\Calendar\\MeetingIcon", "and its kind's icon")
	eq(buttons(e), "Accept- Tentative+ Decline+ Remove+", "the answer given is off")
	eq(button(e, "accept").flash:IsShown(), false, "answered: not lit")
	W.cal.info = info("GUILD_EVENT", "Raid night", { community = "Haplo", locked = true, status = 0 })
	fire("CALENDAR_UPDATE_EVENT")
	eq(ui().view.head:GetText(), "Raid night (Locked)", "locked")
	eq(e.kind:GetText() .. " / " .. e.community:GetText(), "Guild Event / Haplo", "a guild's event with its guild")
	eq(e.community.textColor[1] .. " " .. e.type.textColor[1], "0.1 0.5", "the guild green; a locked event's text greyed")
	eq(buttons(e), "Accept- Tentative- Decline- Remove+", "a locked event takes no answer")
	W.cal.info = nil
	fire("CALENDAR_UPDATE_EVENT")
	eq(ui().view:IsShown(), false, "gone: the view goes")
end)

test("calendar: a sign-up event signs up, then only removes; a past event takes no answer", function()
	start()
	local e = openPlayer(info("GUILD_EVENT", "Meet", { inviteType = 1, status = 7 }))
	eq(buttons(e), "Sign Up+ Tentative+ Remove-", "not signed: sign up or tentative")
	W.calls = {}
	click(button(e, "accept"))
	eq(calls(), "signup", "Sign Up signs up")
	W.cal.info = info("GUILD_EVENT", "Meet", { inviteType = 1, status = 6 })
	fire("CALENDAR_UPDATE_INVITE_LIST")
	eq(buttons(e), "Sign Up- Tentative- Remove+", "signed: remove only")
	local remove = button(e, "remove")
	remove.scripts.OnEnter(remove)
	eq(remove.hover, true, "the button's own hover paint runs")
	remove.hooks.OnEnter[1](remove)
	eq(GameTooltip.text, "tip remove signup", "the sign-up's remove tooltip")
	W.cal.info = info("PLAYER", "Old", { day = 10, weekday = 5 })
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e), "Accept- Tentative- Decline- Remove+", "a day gone by: no answer")
	W.cal.info = info("PLAYER", "Odd", { status = 3 })
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e), "Accept- Tentative- Decline- Remove+", "an invite the game does not let you answer")
end)

test("calendar: an answer is sent only while it still holds, for the event ours opened", function()
	start()
	local e = openPlayer(info("PLAYER", "Raid night"))
	W.calls = {}
	click(button(e, "tentative"))
	click(button(e, "decline"))
	click(button(e, "accept"))
	click(button(e, "remove"))
	eq(calls(), "tentative|decline|available|remove", "each answer as the game's buttons send it")
	W.cal.info = info("PLAYER", "Raid night", { status = 8 })
	W.calls = {}
	click(button(e, "tentative"))
	eq(calls(), "", "already tentative when clicked (the view not yet repainted): nothing sent")
	W.cal.info = info("PLAYER", "Raid night", { locked = true })
	click(button(e, "accept"))
	eq(calls(), "", "locked meanwhile: nothing sent")
	W.cal.info = info("PLAYER", "Raid night")
	W.cal.canEdit = true
	click(button(e, "accept"))
	eq(calls(), "", "yours to edit meanwhile: nothing sent")
	W.cal.canEdit = false
	fire("CALENDAR_CLOSE_EVENT")
	click(button(e, "accept"))
	eq(calls(), "", "closed: nothing sent")
end)

test("calendar: an event you can edit shows without answers; a guild announcement without answers or invites", function()
	start()
	W.cal.canEdit = true
	local e = openPlayer(info("PLAYER", "Mine", { status = 3 }))
	eq(buttons(e), "", "no answers")
	eq(e.note:IsShown(), true, "editing is in the game's calendar")
	eq(e.invites:IsShown(), true, "its invites")
	W.cal.canEdit = nil
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e) .. tostring(e.note:IsShown()), "false", "the game will not say: no answers, no note")
	W.cal.canEdit = false
	W.cal.info = info("GUILD_ANNOUNCEMENT", "News")
	fire("CALENDAR_UPDATE_EVENT")
	eq(e.kind:GetText(), "Guild Announcement", "an announcement")
	eq(buttons(e) .. tostring(e.note:IsShown()) .. tostring(e.invites:IsShown()), "falsefalse", "no answers, no invites")
end)

test("calendar: the invite list as the game's, once the names are in", function()
	start()
	local hidden = { name = "Hidden", level = 60, inviteStatus = 1 }
	W.cal.invites = {
		{ name = "Ann", className = "Mage", classFilename = "MAGE", inviteStatus = 1, modStatus = "CREATOR",
			responded = { weekday = 2, month = 12, monthDay = 14, year = 2026, hour = 9, minute = 5 } },
		hidden,
		{ name = "Bob", className = "Paladin", classFilename = "NOPE", inviteStatus = 99, modStatus = "MODERATOR",
			responded = { weekday = 0, month = 12, monthDay = 13, year = 2026, hour = 8, minute = 0 } },
	}
	W.secrets = { Hidden = true }
	W.cal.namesReady = false
	local e = openPlayer(info("PLAYER", "Raid night"))
	eq(e.retrieving:IsShown() and #e.invites.flat, true and 0, "the names not in yet: waiting")
	W.cal.namesReady = true
	fire("CALENDAR_UPDATE_INVITE_LIST")
	eq(e.retrieving:IsShown(), false, "in")
	local rows = e.invites.rows
	eq(#e.invites.flat, 2, "an invite without a readable name left out")
	eq(rows[1].name:GetText() .. " " .. rows[1].class:GetText() .. " " .. rows[1].status:GetText(), "Ann Mage Accepted", "name, class, answer")
	eq(rows[1].name.textColor[1] .. " " .. rows[1].status.textColor[2], "0.25 1", "the class colour; the answer's colour")
	eq(rows[1].mod.texture, "Interface\\GroupFrame\\UI-Group-LeaderIcon", "its maker marked")
	eq(rows[2].mod.texture, "Interface\\GroupFrame\\UI-Group-AssistantIcon", "a moderator marked")
	eq(rows[2].name.textColor[1] .. " " .. rows[2].status:GetText(), "1 Unknown", "a class the game has no colour for: normal; an unknown answer")
	rows[1].scripts.OnEnter(rows[1])
	eq(table.concat(GameTooltip.lines, " / "), "Responded: / Monday, December 14, 2026 / 09:05", "when they answered")
	GameTooltip:Hide()
	rows[2].scripts.OnEnter(rows[2])
	eq(GameTooltip:IsShown(), false, "not answered: no tooltip")
	eq(e.sorts[3].label:GetText(), "Status ^", "the game's order marked")
	W.calls = {}
	click(e.sorts[1])
	click(e.sorts[3])
	eq(calls(), "sort name false|sort status true", "a header sorts by it, reversed when it already is the order")
	rows[1].scripts.OnEnter(rows[1])
	eq(GameTooltip:IsShown(), true, "Ann's answer time")
	W.cal.invites = { W.cal.invites[3] }
	fire("CALENDAR_UPDATE_INVITE_LIST")
	eq(rows[1].name:GetText(), "Bob", "the row under the mouse holds another invite")
	eq(GameTooltip:IsShown(), false, "Ann's answer time gone with her")
	W.cal.invites[1].responded = { weekday = 3, month = 12, monthDay = 15, year = 2026, hour = 10, minute = 0 }
	fire("CALENDAR_UPDATE_INVITE_LIST")
	eq(table.concat(GameTooltip.lines, " / "), "Responded: / Tuesday, December 15, 2026 / 10:00", "Bob's answer, still under the mouse")
end)

test("calendar: a day's event answered from its right-click menu, as the game's", function()
	start()
	add(16, ev("PLAYER", "Raid night", { id = 7, status = 0 }))
	add(16, ev("GUILD_EVENT", "Meet", { id = 8, status = 7, inviteType = 1 }))
	add(16, ev("PLAYER", "Mine", { id = 9, status = 0, mod = "CREATOR" }))
	add(16, ev("GUILD_ANNOUNCEMENT", "News", { id = 10, status = 0 }))
	add(10, ev("PLAYER", "Old", { id = 11, status = 0 }))
	ToggleCalendar()
	click(cell(16))
	local function menu(i)
		if HaploBoxMenu then HaploBoxMenu:Hide() end
		ui().list.rows[i].scripts.OnClick(ui().list.rows[i], "RightButton")
		local out = {}
		for _, it in ipairs(HaploBoxMenu and HaploBoxMenu:IsShown() and HaploBoxMenu.items or {}) do out[#out + 1] = it.text end
		return table.concat(out, ", ")
	end
	eq(menu(1), "Accept Invitation, Tentative, Decline Invitation, Remove Event", "an invite: each answer and taking it off")
	eq(menu(2), "Sign Up", "a sign-up event not signed")
	eq(menu(3), "", "your own event: nothing to answer (its menu is the game's)")
	eq(menu(4), "", "an announcement")
	menu(1)
	W.calls = {}
	HaploBoxMenu.items[1].pick()
	eq(calls(), "select 0 16 1|ctx available", "the game's event selected, then answered")
	click(cell(10))
	eq(menu(1), "Remove Event", "a day gone by: only taking it off")
	W.cal.max = { year = 2026, month = 12, monthDay = 15 }
	click(cell(16))
	eq(menu(1), "Remove Event", "past the last day events can be made on: the same")
end)

test("calendar: a menu answer goes to the date it was offered for, or nowhere", function()
	start()
	add(1, ev("PLAYER", "Weekly", { id = 9, status = 0, sday = 1, smonth = 1 }), 1, 2027)
	add(1, ev("PLAYER", "Weekly", { id = 9, status = 0, sday = 1, smonth = 2 }), 2, 2027)
	ToggleCalendar()
	click(cell(1, 1))
	ui().list.rows[1].scripts.OnClick(ui().list.rows[1], "RightButton")
	local accept = HaploBoxMenu.items[1]
	ours().scripts.OnMouseWheel(ours(), -1)
	W.calls = {}
	accept.pick()
	eq(calls(), "select 0 1 1|ctx available", "January 1 is now this month's: answered there, never February's")
	ours().scripts.OnMouseWheel(ours(), -1)
	ours().scripts.OnMouseWheel(ours(), -1)
	W.calls = {}
	accept.pick()
	eq(calls(), "", "two months on: nothing sent")
	ours().scripts.OnMouseWheel(ours(), 1)
	ours().scripts.OnMouseWheel(ours(), 1)
	W.calls = {}
	W.cal.events["2027-1-1"][1].eventID = 12
	accept.pick()
	eq(calls(), "", "another event there now: nothing sent")
	W.cal.events["2027-1-1"][1].eventID = 9
	W.cal.events["2027-1-1"][1].inviteStatus = 1
	accept.pick()
	eq(calls(), "", "already accepted: nothing sent")
	W.cal.events["2027-1-1"][1].eventID = nil
	fire("CALENDAR_UPDATE_EVENT_LIST")
	HaploBoxMenu:Hide()
	click(cell(1))
	ui().list.rows[1].scripts.OnClick(ui().list.rows[1], "RightButton")
	eq(HaploBoxMenu:IsShown(), false, "an event whose ID cannot be read: no menu")
end)

test("calendar: a reply goes only to the event its view was painted for", function()
	start()
	local e = openPlayer(info("PLAYER", "Raid night"))
	add(17, ev("PLAYER", "Other", { id = 8, sday = 17 }))
	C_Calendar.OpenEvent(0, 17, 1)   -- the game opens another before its view is painted
	W.cal.info = info("PLAYER", "Other", { day = 17, weekday = 5 })
	W.calls = {}
	click(button(e, "decline"))
	eq(calls(), "", "another event open now: nothing sent")
	fire("CALENDAR_OPEN_EVENT", "PLAYER")
	eq(ui().view.head:GetText(), "Other", "its view")
	click(button(e, "decline"))
	eq(calls(), "decline", "now the view is that event's")
	W.cal.events["2026-12-17"][1].eventID = nil
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e), "Accept- Tentative- Decline- Remove-", "which event is open cannot be told: every reply off")
	W.calls = {}
	click(button(e, "remove"))
	eq(calls(), "", "and none sent")
end)

test("calendar: a reply that depends on what cannot be read is not offered or sent", function()
	start()
	local e = openPlayer(info("GUILD_EVENT", "Meet", { inviteType = 1, status = 6 }))
	eq(buttons(e), "Sign Up- Tentative- Remove+", "signed up: remove")
	local i = info("GUILD_EVENT", "Meet", { inviteType = 1, status = 7 })
	W.secrets = { [7] = true }
	W.cal.info = i
	W.calls = {}
	click(button(e, "remove"))
	eq(calls(), "", "its status unreadable at the click: nothing sent")
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e), "", "nor offered")
	W.secrets = { [1] = true }
	W.cal.info = info("GUILD_EVENT", "Meet", { inviteType = 1, status = 6 })
	fire("CALENDAR_UPDATE_EVENT")
	eq(buttons(e), "", "a guild event whose invite type cannot be read: none")
	W.secrets = {}
	ToggleCalendar()
	ours():Hide()
	add(18, ev("PLAYER", "Plain", { id = 20, status = 0, sday = 18 }))
	W.cal.events["2026-12-18"][1].modStatus = "MOD?"
	W.secrets = { ["MOD?"] = true }
	ToggleCalendar()
	click(cell(18))
	ui().list.rows[1].scripts.OnClick(ui().list.rows[1], "RightButton")
	eq(HaploBoxMenu ~= nil and HaploBoxMenu:IsShown(), false, "who made it cannot be read: no menu")
end)

test("calendar: an event whose details come after it opened shows when they do", function()
	start()
	add(16, ev("PLAYER", "Late", { id = 7 }))
	ToggleCalendar()
	click(cell(16))
	click(ui().list.rows[1])
	fire("CALENDAR_OPEN_EVENT", "PLAYER")
	eq(ui().view:IsShown(), false, "no details yet")
	W.cal.info = info("PLAYER", "Late")
	fire("CALENDAR_UPDATE_EVENT")
	eq(ui().view:IsShown() and ui().view.head:GetText(), "Late", "shown once they come")
	click(cell(16))
	click(ui().list.rows[1])
	W.cal.info = nil
	fire("CALENDAR_OPEN_EVENT", "HOLIDAY")
	W.cal.info = info("PLAYER", "Late")
	fire("CALENDAR_UPDATE_EVENT")
	eq(ui().event:IsShown(), false, "a holiday's view is not turned into an event's")
end)
