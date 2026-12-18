-- Seasonal event quests: which holiday a quest belongs to and whether that holiday is
-- on now. Each holiday has a setting: "auto" follows the game's calendar, "on" and "off"
-- decide by hand. Switched off, no holiday is on. A quest in the game's Seasonal category
-- that the table below does not name stays hidden, and so do the Darkmoon Faire's quests,
-- whose site moves.
local HB = HaploBox

local H = {}
HB.Holidays = H

-- key, setting, the calendar's title on an English client, the quest categories
-- (QuestSort, as zoneOrSort) that hold only its quests, its quests filed elsewhere
local HOLIDAYS = {
	{ key = "winterveil", setting = "holidayWinterVeil", label = "Feast of Winter Veil", quests = {
		6961, 6962, 6963, 6964, 6983, 6984, 7021, 7022, 7023, 7024, 7025, 7042, 7043, 7045, 7061, 7062, 7063,
		8744, 8746, 8762, 8763, 8767, 8768, 8769, 8788, 8799, 8803, 8827, 8828, 8860, 8861,
		79482, 79483, 79492, 79495, 79637 } },
	{ key = "love", setting = "holidayLove", label = "Love is in the Air", quests = {
		8897, 8898, 8899, 8900, 8901, 8902, 8903, 8904, 8979, 8980, 8981, 8982, 8983, 8984, 8993,
		9024, 9025, 9026, 9027, 9028, 9029 } },
	{ key = "hallows", setting = "holidayHallows", label = "Hallow's End", quests = {
		1657, 1658, 8311, 8312, 8322, 8353, 8354, 8355, 8356, 8357, 8358, 8359, 8360, 8373, 8409 } },
	{ key = "harvest", setting = "holidayHarvest", label = "Harvest Festival", quests = { 8149, 8150 } },
	{ key = "children", setting = "holidayChildren", label = "Children's Week", quests = {
		171, 172, 558, 910, 911, 915, 925, 1468, 1479, 1558, 1687, 1800, 4822, 5502 } },
	{ key = "lunar", setting = "holidayLunar", label = "Lunar Festival", sorts = { -366 } },
	{ key = "midsummer", setting = "holidayMidsummer", label = "Midsummer Fire Festival", sorts = { -369 } },
}
local SEASONAL = -22
local DARKMOON_SORT, DARKMOON_QUESTS = -364, { 7905, 7926 }

local byKey, byTitle, byQuest, bySort = {}, {}, {}, {}
local defaults, items = {}, {}
for _, h in ipairs(HOLIDAYS) do
	byKey[h.key], byTitle[h.label] = h, h
	for _, id in ipairs(h.quests or {}) do byQuest[id] = h.key end
	for _, s in ipairs(h.sorts or {}) do bySort[s] = h.key end
	defaults[h.setting] = "auto"
	items[#items + 1] = { h.setting, "cycle", h.label, choices = { "auto", "on", "off" },
		text = { auto = "by the game's calendar", on = "on", off = "off" } }
end
for _, id in ipairs(DARKMOON_QUESTS) do byQuest[id] = "darkmoon" end
bySort[DARKMOON_SORT] = "darkmoon"

local M = HB.NewModule("holidays", {
	title = "Seasonal events",
	help = "Quest givers of a seasonal event's quests show while the event runs: the game's calendar says when, or switch an event on or off by hand.",
	default = false,
	defaults = defaults,
	options = { quests = items },
})

local spans = {}   -- { key, from, to } of our holidays the calendar listed at its last reading
local today = {}   -- holiday key -> true: within a span now
local last         -- the holidays on at the last check, as text

-- The holiday a quest belongs to: its key, "unknown" for a Seasonal quest the table does
-- not name, "darkmoon", or nil for a quest of no holiday.
function H.HolidayOf(questID, zoneOrSort)
	return byQuest[questID] or bySort[zoneOrSort] or (zoneOrSort == SEASONAL and "unknown") or nil
end

-- Whether a holiday's quests can be taken now.
function H.Active(key)
	local h = byKey[key]
	if not (h and M.enabled) then return false end
	local v = HB.Option(h.setting)
	if v == "on" then return true end
	if v == "off" then return false end
	return today[key] == true
end

-- a calendar time as minutes, nil when a part cannot be read
local function minutes(t)
	local v = {}
	for _, k in ipairs({ "year", "month", "monthDay", "hour", "minute" }) do
		v[k] = HB.ReadField(t, k, "number")
		if not v[k] then return nil end
	end
	return (((v.year * 12 + v.month) * 31 + v.monthDay) * 24 + v.hour) * 60 + v.minute
end

local function now() return minutes(HB.Read("table", C_DateAndTime.GetCurrentCalendarTime)) end

-- The spans are checked against the time now, so an event ends on time even when the
-- calendar cannot be read again; the quests to take change only when the set of holidays
-- on changes.
local function check()
	local t, running = now(), {}
	for _, s in ipairs(spans) do
		if t and s.from <= t and t < s.to then running[s.key] = true end
	end
	today = running
	local on = {}
	for _, h in ipairs(HOLIDAYS) do if H.Active(h.key) then on[#on + 1] = h.key end end
	local list = table.concat(on, ",")
	if list ~= last then
		last = list
		HB.QuestTargets.Refresh()
	end
end

-- blizzard: calendar-holidays
-- Today's holiday events as the calendar lists them ({ title, texture, from, to }), nil
-- when it cannot say: the calendar keeps the month it shows and the months beside it, so
-- today is read by its offset from the shown month (a player browsing further away: nil).
local function todaysEvents()
	local date = HB.Read("table", C_DateAndTime.GetCurrentCalendarTime)
	local shown = HB.Read("table", C_Calendar.GetMonthInfo, 0)
	local year, month, day = HB.ReadField(date, "year", "number"), HB.ReadField(date, "month", "number"),
		HB.ReadField(date, "monthDay", "number")
	local shownYear, shownMonth = HB.ReadField(shown, "year", "number"), HB.ReadField(shown, "month", "number")
	if not (year and month and day and shownYear and shownMonth) then return nil end
	local offset = (year * 12 + month) - (shownYear * 12 + shownMonth)
	if math.abs(offset) > 1 then return nil end
	local out = {}
	for i = 1, HB.Read("number", C_Calendar.GetNumDayEvents, offset, day) or 0 do
		local e = HB.Read("table", C_Calendar.GetDayEvent, offset, day, i)
		local title = HB.ReadField(e, "title", "string")
		local from = minutes(HB.ReadField(e, "startTime", "table"))
		local to = minutes(HB.ReadField(e, "endTime", "table"))
		if HB.ReadField(e, "calendarType", "string") == "HOLIDAY" and title and from and to then
			out[#out + 1] = { title = title, texture = HB.ReadField(e, "iconTexture", "number"), from = from, to = to }
		end
	end
	return out
end

local function readCalendar()
	local events = todaysEvents()
	if events then
		spans = {}
		for _, e in ipairs(events) do
			local h = byTitle[e.title]
			if h then spans[#spans + 1] = { key = h.key, from = e.from, to = e.to } end
		end
	end
	check()
end

-- /hb holidays: today's calendar events and each holiday's state
local function report()
	local events = todaysEvents()
	if not events then
		HB.print("Seasonal events: the calendar has no reading for today yet.")
	else
		local t = now()
		for _, e in ipairs(events) do
			local h = byTitle[e.title]
			local running = t and e.from <= t and t < e.to
			HB.print(("calendar: %s (texture %s)%s -> %s"):format(e.title, tostring(e.texture),
				running and "" or " not running now", h and h.key or "not one of ours"))
		end
	end
	for _, h in ipairs(HOLIDAYS) do
		HB.print(("%s: %s, %s"):format(h.label, HB.Option(h.setting), H.Active(h.key) and "on" or "off"))
	end
end

-- holidays start and end on the hour: a reading each hour keeps the state that close
local REREAD = 3600

function M:OnEnable()
	self:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST", readCalendar)
	self:RegisterCallback("SettingChanged", function(key) if key:match("^holiday") then check() end end)
	self:RegisterCallback("ProfileChanged", check)
	self:RegisterSlash("holidays", report, "- the seasonal events on today")
	C_Timer.NewTicker(REREAD, readCalendar)
	C_Calendar.OpenCalendar()
end
