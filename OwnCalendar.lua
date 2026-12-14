-- Own windows: the calendar, HaploBox's window in place of the game's CalendarFrame
-- (Blizzard_Calendar). A "panel" window: every opening of the game's calendar (the minimap
-- clock, /calendar, a calendar link, the guild news, the communities' calendar button) shows
-- ours; Shift, or the Game window button, keeps the game's, where events are made and edited.
-- The month as CalendarFrame_Update, each day's events as CalendarFrame_UpdateDayEvents and
-- CalendarDayButton_OnEnter, a day's events in a list as the game's event picker with its reply
-- menu, the holiday and raid views as CalendarViewHolidayFrame and CalendarViewRaidFrame, and a
-- player's, guild's or community's event as CalendarViewEventFrame with its replies and invite
-- list. C_Calendar may
-- answer with secret values (chat lockdown): each record and field is checked readable, and an
-- event that cannot be read is left out.
local HB = HaploBox

local W, H = 920, 540
local LEFT, TOP = 12, -64
local CELL_W, CELL_H = 76, 72
local LINES = 4   -- the events a day shows (CALENDAR_DAYBUTTON_MAX_VISIBLE_EVENTS)
local SIDE = LEFT + 7 * CELL_W + 10

local win, monthText, prevButton, nextButton, filterButton, cells, weekdays, dayText, dayList, view, ve
local paint
local picked   -- the day picked: { month, year, day }
local owned    -- an event opened while ours showed is open in C_Calendar: "event" (a player-made one) or "view"

-- a game function's first result when readable and of this kind
local function read(kind, fn, ...) return HB.Readable(HB.Call(fn, ...), kind) end

local function shown() return win ~= nil and win:IsShown() end

-- the weekday in grid column i, as _CalendarFrame_GetWeekdayIndex
local function weekdayOf(i) return (i - 2 + CALENDAR_FIRST_WEEKDAY) % 7 + 1 end

-- A day's event as GetDayEvent hands it, its fields read: nil when the record, its kind or its
-- title cannot be read.
-- blizzard: own-calendar
local function readEvent(offset, day, index)
	local e = read("table", C_Calendar.GetDayEvent, offset, day, index)
	if not e then return nil end
	local out = { index = index, kind = HB.ReadField(e, "calendarType", "string"), seq = HB.ReadField(e, "sequenceType", "string") or "",
		title = HB.ReadField(e, "title", "string"), custom = HB.ReadField(e, "isCustomTitle", "boolean"),
		noEnd = HB.ReadField(e, "dontDisplayEnd", "boolean"), mod = HB.ReadField(e, "modStatus", "string"),
		status = HB.ReadField(e, "inviteStatus", "number"), icon = HB.ReadField(e, "iconTexture", "number")
			or HB.ReadField(e, "iconTexture", "string"),
		difficulty = HB.ReadField(e, "difficultyName", "string") or "", inviteType = HB.ReadField(e, "inviteType", "number"),
		invitedBy = HB.ReadField(e, "invitedBy", "string") or "", order = HB.ReadField(e, "sequenceIndex", "number") or 0,
		id = HB.ReadField(e, "eventID", "number") or HB.ReadField(e, "eventID", "string") }
	if not (out.kind and out.title) then return nil end
	for _, key in ipairs({ "startTime", "endTime" }) do
		local t = HB.ReadField(e, key, "table")
		out[key] = { hour = HB.ReadField(t, "hour", "number") or 0, minute = HB.ReadField(t, "minute", "number") or 0,
			monthDay = HB.ReadField(t, "monthDay", "number") or 0, month = HB.ReadField(t, "month", "number") or 0 }
	end
	return out
end

-- every readable event of a day
-- blizzard: own-calendar
local function dayEvents(offset, day)
	local out = {}
	for i = 1, read("number", C_Calendar.GetNumDayEvents, offset, day) or 0 do
		out[#out + 1] = readEvent(offset, day, i)
	end
	return out
end

-- the events the day shows (ShouldDisplayEventOnCalendar): not the middle days of a holiday,
-- nor an end the game hides
local function showsOnDay(e) return e.seq ~= "ONGOING" and not (e.seq == "END" and e.noEnd) end

-- blizzard: own-calendar
local function dungeonName(name, difficulty)
	if difficulty == "" then return NORMAL_FONT_COLOR_CODE .. name .. FONT_COLOR_CODE_CLOSE end
	return NORMAL_FONT_COLOR_CODE .. DUNGEON_NAME_WITH_DIFFICULTY:format(name, difficulty) .. FONT_COLOR_CODE_CLOSE
end

-- the event's name as CalendarFrame_UpdateDayEvents writes it (tooltip: the tooltip's formats)
-- blizzard: own-calendar
local function eventName(e, tooltip)
	local name = e.custom and e.title or HB.Readable(_G[e.title], "string") or e.title
	if e.kind == "RAID_LOCKOUT" then
		return CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT:format(dungeonName(name, e.difficulty))
	elseif e.kind == "RAID_RESET" then
		return CALENDAR_EVENTNAME_FORMAT_RAID_RESET:format(dungeonName(name, e.difficulty))
	elseif tooltip and e.kind == "HOLIDAY" and e.seq == "START" then
		return CALENDAR_EVENTNAME_FORMAT_START:format(name)
	elseif tooltip and e.kind == "HOLIDAY" and e.seq == "END" then
		return CALENDAR_EVENTNAME_FORMAT_END:format(name)
	end
	return name
end

local function playerMade(kind)
	return kind == "PLAYER" or kind == "GUILD_ANNOUNCEMENT" or kind == "GUILD_EVENT" or kind == "COMMUNITY_EVENT"
end

-- the event's colour as _CalendarFrame_GetEventColor
-- blizzard: own-calendar
local function eventColor(e, tooltip)
	if playerMade(e.kind) then
		if e.mod == "MODERATOR" or e.mod == "CREATOR" then return { r = 0.54, g = 0.75, b = 1.0 } end
		local info = e.status and CALENDAR_INVITESTATUS_INFO[e.status]
		if info then return info.color end
	elseif tooltip and e.kind == "HOLIDAY" then
		return NORMAL_FONT_COLOR
	elseif e.kind == "SYSTEM" then
		return YELLOW_FONT_COLOR
	elseif e.kind == "HOLIDAY" or e.kind == "RAID_LOCKOUT" or e.kind == "RAID_RESET" then
		return HIGHLIGHT_FONT_COLOR
	end
	return NORMAL_FONT_COLOR
end

-- the event's time: its end on its last day
-- blizzard: own-calendar
local function eventTime(e)
	local t = e.seq == "END" and e.endTime or e.startTime
	return HB.Readable(HB.Call(GameTime_GetFormattedTime, t.hour, t.minute, true), "string") or ""
end

-- an event's line in a day or the day's list: holidays and raids by name only
local function eventLine(e)
	local name = eventName(e)
	if e.kind == "HOLIDAY" or e.kind == "RAID_LOCKOUT" or e.kind == "RAID_RESET" then return name end
	return eventTime(e) .. " " .. name
end

local function colored(e, text, tooltip)
	local c = eventColor(e, tooltip)
	local function byte(v) return math.floor(v * 255 + 0.5) end
	return ("|cff%02x%02x%02x%s|r"):format(byte(c.r), byte(c.g), byte(c.b), text)
end

-- the month shown and its neighbours (GetMonthInfo -1, 0, 1)
-- blizzard: own-calendar
local function monthInfo(offset)
	local m = read("table", C_Calendar.GetMonthInfo, offset)
	return m and { month = HB.ReadField(m, "month", "number"), year = HB.ReadField(m, "year", "number"),
		days = HB.ReadField(m, "numDays", "number"), first = HB.ReadField(m, "firstWeekday", "number") }
end

-- a date's weekday, month, day and year as FULLDATE takes them
-- blizzard: own-calendar
local function fullDate(d)
	return FULLDATE:format(CALENDAR_WEEKDAY_NAMES[d.weekday], CALENDAR_FULLDATE_MONTH_NAMES[d.month], d.day, d.year, d.month)
end

local function dateKey(year, month, day) return (year * 12 + month) * 32 + day end

-- a date from today on (_CalendarFrame_IsTodayOrLater)
-- blizzard: own-calendar
local function todayOrLater(year, month, day)
	local now = read("table", C_DateAndTime.GetCurrentCalendarTime)
	local y, m, d = HB.ReadField(now, "year", "number"), HB.ReadField(now, "month", "number"), HB.ReadField(now, "monthDay", "number")
	return y ~= nil and m ~= nil and d ~= nil and dateKey(year, month, day) >= dateKey(y, m, d)
end

-- a date events can still be made on (not _CalendarFrame_IsAfterMaxCreateDate)
-- blizzard: own-calendar
local function beforeMax(year, month, day)
	local t = read("table", C_Calendar.GetMaxCreateDate)
	local y, m, d = HB.ReadField(t, "year", "number"), HB.ReadField(t, "month", "number"), HB.ReadField(t, "monthDay", "number")
	return y ~= nil and m ~= nil and d ~= nil and dateKey(year, month, day) <= dateKey(y, m, d)
end

-- an invite that can be answered (_CalendarFrame_CanInviteeRSVP)
-- blizzard: own-calendar
local function canAnswer(status)
	local S = Enum.CalendarStatus
	return status ~= nil and (status == S.Invited or status == S.Available or status == S.Declined or status == S.Signedup
		or status == S.NotSignedup or status == S.Tentative)
end

-- a guild or community event one signs up to (_CalendarFrame_IsSignUpEvent)
-- blizzard: own-calendar
local function signUpEvent(kind, inviteType)
	return (kind == "GUILD_EVENT" or kind == "COMMUNITY_EVENT") and inviteType == Enum.CalendarInviteType.Signup
end

-- an invite one may take off one's calendar (_CalendarFrame_CanRemoveEvent)
-- blizzard: own-calendar
local function canRemove(mod, kind, inviteType)
	return mod ~= "CREATOR" and (kind == "PLAYER" or ((kind == "GUILD_EVENT" or kind == "COMMUNITY_EVENT")
		and inviteType == Enum.CalendarInviteType.Normal))
end

-- The day's tooltip as CalendarDayButton_OnEnter: the date, then each event with its time,
-- the ones a holiday spans last under "Ongoing", each player-made event with who made it or
-- your sign-up.
-- blizzard: own-calendar
local function dayTip(cell)
	local list = dayEvents(cell.offset, cell.day)
	if #list == 0 then
		if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end   -- its events gone while hovered
		return
	end
	table.sort(list, function(a, b)
		if (a.seq == "ONGOING") ~= (b.seq == "ONGOING") then return a.seq ~= "ONGOING" end
		if a.seq == "ONGOING" and a.order ~= b.order then return a.order > b.order end
		if a.startTime.hour ~= b.startTime.hour then return a.startTime.hour < b.startTime.hour end
		return a.startTime.minute < b.startTime.minute
	end)
	GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	local hl = HIGHLIGHT_FONT_COLOR
	GameTooltip:AddLine(fullDate(cell), hl.r, hl.g, hl.b)
	local ongoing = 0
	for i, e in ipairs(list) do
		if i == 1 or ongoing == 0 then GameTooltip:AddLine(" ") end   -- ongoing ones stand together
		local when
		if e.seq == "ONGOING" then
			if ongoing == 0 then GameTooltip:AddLine(CALENDAR_TOOLTIP_ONGOING, hl.r, hl.g, hl.b) end
			ongoing = ongoing + 1
			when = CALENDAR_TOOLTIP_DATE_RANGE:format(FormatShortDate(e.startTime.monthDay, e.startTime.month),
				FormatShortDate(e.endTime.monthDay, e.endTime.month))
		else
			when = eventTime(e)
		end
		local c = eventColor(e, true)
		GameTooltip:AddDoubleLine(eventName(e, true), when, c.r, c.g, c.b, hl.r, hl.g, hl.b, 1)
		if playerMade(e.kind) then
			local text
			if HB.Call(UnitIsUnit, "player", e.invitedBy) == true then
				text = e.kind == "GUILD_ANNOUNCEMENT" and CALENDAR_ANNOUNCEMENT_CREATEDBY_YOURSELF
					or e.kind == "GUILD_EVENT" and CALENDAR_GUILDEVENT_INVITEDBY_YOURSELF
					or e.kind == "COMMUNITY_EVENT" and CALENDAR_COMMUNITYEVENT_INVITEDBY_YOURSELF or CALENDAR_EVENT_INVITEDBY_YOURSELF
			elseif (e.kind == "GUILD_EVENT" or e.kind == "COMMUNITY_EVENT") and e.inviteType == Enum.CalendarInviteType.Signup then
				local info = CALENDAR_INVITESTATUS_INFO[e.status]
				local name = info and info.name or ""
				text = (e.status == Enum.CalendarStatus.NotSignedup or e.status == Enum.CalendarStatus.Signedup) and name
					or CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS:format(name)
			else
				text = (e.kind == "GUILD_ANNOUNCEMENT" and CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER or CALENDAR_EVENT_INVITEDBY_PLAYER):format(e.invitedBy)
			end
			local n = NORMAL_FONT_COLOR
			GameTooltip:AddLine(text, n.r, n.g, n.b)
		end
	end
	GameTooltip:Show()
end

local function leave(f)
	f.hover = false
	if GameTooltip:IsOwned(f) then GameTooltip:Hide() end
end

-- the view of an opened holiday or raid (CalendarViewHolidayFrame_Update,
-- CalendarViewRaidFrame_Update), from the event the game has open
-- blizzard: own-calendar
local function showView(kind)
	local at = read("table", C_Calendar.GetEventIndex)
	local offset, day, index = HB.ReadField(at, "offsetMonths", "number"), HB.ReadField(at, "monthDay", "number"),
		HB.ReadField(at, "eventIndex", "number")
	local head, body
	if not (offset and day and index) then
		head = nil
	elseif kind == "HOLIDAY" then
		local h = read("table", C_Calendar.GetHolidayInfo, offset, day, index)
		head = HB.ReadField(h, "name", "string")
		body = HB.ReadField(h, "description", "string") or ""
		local s, e = HB.ReadField(h, "startTime", "table"), HB.ReadField(h, "endTime", "table")
		if head and s and e then
			local function at2(t, key) return HB.ReadField(t, key, "number") or 0 end
			body = CALENDAR_HOLIDAYFRAME_BEGINSENDS:format(body, FormatShortDate(at2(s, "monthDay"), at2(s, "month")),
				GameTime_GetFormattedTime(at2(s, "hour"), at2(s, "minute"), true), FormatShortDate(at2(e, "monthDay"), at2(e, "month")),
				GameTime_GetFormattedTime(at2(e, "hour"), at2(e, "minute"), true))
		end
	elseif kind == "RAID_LOCKOUT" or kind == "RAID_RESET" then
		local r = read("table", C_Calendar.GetRaidInfo, offset, day, index)
		local name, t = HB.ReadField(r, "name", "string"), HB.ReadField(r, "time", "table")
		local rk = HB.ReadField(r, "calendarType", "string")
		if name and t and (rk == "RAID_LOCKOUT" or rk == "RAID_RESET") then
			head = dungeonName(name, HB.ReadField(r, "difficultyName", "string") or "")
			body = (rk == "RAID_LOCKOUT" and CALENDAR_RAID_LOCKOUT_DESCRIPTION or CALENDAR_RAID_RESET_DESCRIPTION):format(head,
				GameTime_GetFormattedTime(HB.ReadField(t, "hour", "number") or 0, HB.ReadField(t, "minute", "number") or 0, true))
		end
	end
	ve:Hide()
	view.body:Show()
	view.head:SetText(head or "")
	view.body:SetText(body or "")
	view:SetShown(head ~= nil)
end

-- the open event as GetEventInfo hands it, its fields read: nil without a readable title, kind
-- or date (the game's view goes then: "event was probably deleted")
-- blizzard: own-calendar
local function readOpen()
	local i = read("table", C_Calendar.GetEventInfo)
	if not i then return nil end
	local function f(key, kind) return HB.ReadField(i, key, kind) end
	local t = f("time", "table")
	local out = { title = f("title", "string"), kind = f("calendarType", "string"), description = f("description", "string") or "",
		creator = f("creator", "string") or "", eventType = f("eventType", "number"), textureIndex = f("textureIndex", "number"),
		locked = f("isLocked", "boolean") == true, pending = f("hasPendingInvite", "boolean") == true,
		status = f("inviteStatus", "number"), inviteType = f("inviteType", "number"), community = f("communityName", "string"),
		year = HB.ReadField(t, "year", "number"), month = HB.ReadField(t, "month", "number"), day = HB.ReadField(t, "monthDay", "number"),
		weekday = HB.ReadField(t, "weekday", "number"), hour = HB.ReadField(t, "hour", "number") or 0,
		minute = HB.ReadField(t, "minute", "number") or 0 }
	if not (out.title and out.kind and out.year and out.month and out.day and out.weekday) then return nil end
	return out
end

-- The instance a dungeon or raid event is for, with its difficulty and icon, as
-- _CalendarFrame_GetEventDungeonCacheEntry finds it among _CalendarFrame_CacheEventDungeons_Internal's
-- entries: a raid's or dungeon's difficulties are one entry per instance, named after its first
-- non-LFR, then normal-difficulty texture.
-- blizzard: own-calendar
local function instanceOf(eventType, textureIndex)
	if not (eventType and textureIndex) then return nil end
	local textures = read("table", C_Calendar.EventGetTextures, eventType)
	if not textures then return nil end
	local collapse = eventType == Enum.CalendarEventType.Raid or eventType == Enum.CalendarEventType.Dungeon
	local byMap, found, diff = {}, nil, nil
	for i = 1, #textures do
		local t = HB.Readable(textures[i], "table")
		local function f(key, kind) return HB.ReadField(t, key, kind) end
		local _, name, _, _, _, heroic, mythic = HB.PCall(GetDifficultyInfo, f("difficultyId", "number"))
		name, heroic, mythic = HB.Readable(name, "string") or "", HB.Readable(heroic, "boolean") == true, HB.Readable(mythic, "boolean") == true
		local map, lfr, title = f("mapId", "number"), f("isLfr", "boolean") == true, f("title", "string")
		local entry = collapse and map and byMap[map]
		if entry then
			if entry.lfr and not lfr then entry.title, entry.lfr = title, nil end
			if entry.heroic or entry.mythic and (not heroic and not mythic) then entry.title, entry.heroic, entry.mythic = title, nil, nil end
		else
			entry = { title = title, icon = f("iconTexture", "number"), lfr = lfr, heroic = heroic, mythic = mythic }
			if collapse and map then byMap[map] = entry end
		end
		if i == textureIndex then found, diff = entry, name end
	end
	if not found then return nil end
	return dungeonName(found.title or "", diff), found.icon
end

-- the event kinds' icons (Blizzard_Calendar's local CALENDAR_EVENTTYPE_TEXTURES)
-- blizzard: own-calendar
local function typeIcon(eventType)
	local E = Enum.CalendarEventType
	return ({ [E.Raid] = "Interface\\LFGFrame\\LFGIcon-Raid", [E.Dungeon] = "Interface\\LFGFrame\\LFGIcon-Dungeon",
		[E.PvP] = "Interface\\Calendar\\UI-Calendar-Event-PVP", [E.Meeting] = "Interface\\Calendar\\MeetingIcon",
		[E.Other] = "Interface\\Calendar\\UI-Calendar-Event-Other" })[eventType]
end

-- The replies the open event takes now, as CalendarViewEventRSVP_Update leaves its buttons: a
-- sign-up event signs up or goes tentative until signed, then only removes; another event takes
-- each answer but the one given, from today on while the invite can be answered; a locked event
-- takes none of them. The game shows an event you can edit in its edit window, where you do
-- not reply: here no replies then (nor while that cannot be read). editable: the edit note.
-- blizzard: own-calendar
local function replies(ev)
	local on = {}
	local edit = HB.Call(C_Calendar.EventCanEdit)
	if ev.kind == "GUILD_ANNOUNCEMENT" or edit ~= false then return on, edit == true end
	-- what decides a reply must be readable: a guild's or community's invite type, a sign-up's status
	local club = ev.kind == "GUILD_EVENT" or ev.kind == "COMMUNITY_EVENT"
	if club and ev.inviteType == nil then return on, false end
	local S, later = Enum.CalendarStatus, todayOrLater(ev.year, ev.month, ev.day)
	if signUpEvent(ev.kind, ev.inviteType) then
		if ev.status == nil then return on, false end
		on.accept = later and ev.status == S.NotSignedup
		on.tentative = on.accept
		on.remove = later and ev.status ~= S.NotSignedup
	else
		local ok = later and canAnswer(ev.status)
		on.accept = ok and ev.status ~= S.Available
		on.tentative = ok and ev.status ~= S.Tentative
		on.decline = ok and ev.status ~= S.Declined
		on.remove = true
	end
	if ev.locked then on.accept, on.tentative, on.decline = false, false, false end
	return on, false
end

-- The open event's place: its date (its month found from the month shown now), its index there and
-- the ID of the event at it; nil when any of it cannot be read.
-- blizzard: own-calendar
local function openPlace()
	local at = read("table", C_Calendar.GetEventIndex)
	local offset, day, index = HB.ReadField(at, "offsetMonths", "number"), HB.ReadField(at, "monthDay", "number"),
		HB.ReadField(at, "eventIndex", "number")
	if not (offset and day and index) then return nil end
	local m = monthInfo(offset)
	local e = m and m.year and m.month and readEvent(offset, day, index)
	if not (e and e.id ~= nil) then return nil end
	return { year = m.year, month = m.month, day = day, index = index, id = e.id }
end

local function samePlace(a, b)
	return a ~= nil and b ~= nil and a.year == b.year and a.month == b.month and a.day == b.day and a.index == b.index and a.id == b.id
end

-- A reply button's click: sent only while ours has a player-made event open, it is still the
-- event the view was painted for, and the reply is still one it takes.
-- blizzard: own-calendar
local function reply(key)
	if owned ~= "event" or not samePlace(openPlace(), ve.place) then return end
	local ev = readOpen()
	if not (ev and replies(ev)[key]) then return end
	if key == "accept" then
		if signUpEvent(ev.kind, ev.inviteType) then C_Calendar.EventSignUp() else C_Calendar.EventAvailable() end
	elseif key == "tentative" then
		C_Calendar.EventTentative()
	elseif key == "decline" then
		C_Calendar.EventDecline()
	else
		C_Calendar.RemoveEvent()
	end
end

-- the reply buttons' tooltips (CalendarViewEvent*Button_OnEnter)
-- blizzard: own-calendar
local function replyTip(b)
	local signUp = ve.signUp
	local text = b.key == "accept" and (signUp and CALENDAR_TOOLTIP_SIGNUPBUTTON or CALENDAR_TOOLTIP_AVAILABLEBUTTON)
		or b.key == "tentative" and CALENDAR_TOOLTIP_TENTATIVEBUTTON or b.key == "decline" and CALENDAR_TOOLTIP_DECLINEBUTTON
		or signUp and CALENDAR_TOOLTIP_REMOVESIGNUPBUTTON or CALENDAR_TOOLTIP_REMOVEBUTTON
	GameTooltip:SetOwner(b, "ANCHOR_LEFT")
	GameTooltip:SetText(text, nil, nil, nil, nil, true)
	GameTooltip:Show()
end

-- the invite list as CalendarViewEventInviteListScrollFrame_Update: each invite with a readable
-- name, once the game has the names
-- blizzard: own-calendar
local function paintInvites()
	local ready = HB.Call(C_Calendar.AreNamesReady) == true
	ve.retrieving:SetShown(not ready)
	local nodes = {}
	if ready then
		for i = 1, read("number", C_Calendar.GetNumInvites) or 0 do
			local inv = read("table", C_Calendar.EventGetInvite, i)
			local name = HB.ReadField(inv, "name", "string")
			if name then
				nodes[#nodes + 1] = { key = i, index = i, name = name, class = HB.ReadField(inv, "className", "string") or "",
					file = HB.ReadField(inv, "classFilename", "string"), status = HB.ReadField(inv, "inviteStatus", "number"),
					mod = HB.ReadField(inv, "modStatus", "string") }
			end
		end
	end
	ve.invites:SetNodes(nodes)
	local _, criterion, reverse = HB.PCall(C_Calendar.EventGetInviteSortCriterion)
	criterion, reverse = HB.Readable(criterion, "string"), HB.Readable(reverse, "boolean")
	for _, b in ipairs(ve.sorts) do
		b.label:SetText(b.title .. (b.criterion == criterion and (reverse and " v" or " ^") or ""))
	end
end

-- The open event's view as CalendarViewEventFrame_Update: its kind, title (locked: greyed), guild
-- or community, type and instance, maker, date and time, description; then, but for a guild
-- announcement, its replies and invite list.
-- blizzard: own-calendar
local function paintEvent()
	local ev = readOpen()
	if not ev then view:Hide() return end
	view.body:Hide()
	local announcement = ev.kind == "GUILD_ANNOUNCEMENT"
	view.head:SetText(ev.locked and CALENDAR_VIEW_EVENTTITLE_LOCKED:format(ev.title) or ev.title)
	ve.kind:SetText(announcement and CALENDAR_VIEW_ANNOUNCEMENT or ev.kind == "GUILD_EVENT" and CALENDAR_VIEW_GUILD_EVENT
		or ev.kind == "COMMUNITY_EVENT" and CALENDAR_VIEW_COMMUNITY_EVENT or CALENDAR_VIEW_EVENT)
	local club = ev.kind == "GUILD_EVENT" or ev.kind == "COMMUNITY_EVENT"
	local cc = ev.kind == "GUILD_EVENT" and GREEN_FONT_COLOR or NORMAL_FONT_COLOR
	ve.community:SetText(club and ev.community or "")
	ve.community:SetTextColor(cc.r, cc.g, cc.b)
	local typeName = CalendarEventTypeNames[ev.eventType] or ""
	local instance, icon = instanceOf(ev.eventType, ev.textureIndex)
	ve.type:SetText(instance and CALENDAR_VIEW_EVENTTYPE:format(typeName, instance) or typeName)
	ve.icon:SetTexture(icon or typeIcon(ev.eventType))
	ve.icon:SetDesaturated(ev.locked)
	ve.creator:SetText(CALENDAR_EVENT_CREATORNAME:format(ev.creator))
	ve.when:SetText(fullDate(ev) .. "  " .. (HB.Call(GameTime_GetFormattedTime, ev.hour, ev.minute, true) or ""))
	ve.description:SetText(ev.description)
	local c = ev.locked and GRAY_FONT_COLOR or NORMAL_FONT_COLOR
	for _, t in ipairs({ ve.type, ve.creator, ve.description }) do t:SetTextColor(c.r, c.g, c.b) end
	local on, editable = replies(ev)
	ve.place = openPlace()   -- the event these replies are for: none sent when it cannot be told
	ve.signUp = signUpEvent(ev.kind, ev.inviteType)
	local any = false
	for _, b in ipairs(ve.buttons) do
		b:SetShown(on[b.key] ~= nil)
		b:SetEnabled(on[b.key] == true and ve.place ~= nil)
		any = any or on[b.key] ~= nil
	end
	ve.buttons[1].label:SetText(ve.signUp and CALENDAR_SIGNUP or ACCEPT)
	-- the game's flashing buttons for an invite not yet answered
	local lit = ev.pending and ve.place ~= nil and not ve.signUp and not ev.locked and todayOrLater(ev.year, ev.month, ev.day) and canAnswer(ev.status)
	for _, b in ipairs(ve.buttons) do b.flash:SetShown(lit and b.key ~= "remove" and b:IsShown()) end
	ve.note:SetShown(editable and not any)
	for _, f in ipairs(ve.sorts) do f:SetShown(not announcement) end
	ve.invites:SetShown(not announcement)
	if announcement then ve.retrieving:Hide() else paintInvites() end
	ve:Show()
	view:Show()
end

-- an invite's row as CalendarEventInviteList_InitButtonShared: leader or assistant mark for its
-- maker and moderators, name and class in the class colour, its answer in the answer's colour
-- blizzard: own-calendar
local function fillInvite(row, node)
	row.node = node
	row.mod:SetTexture(node.mod == "CREATOR" and "Interface\\GroupFrame\\UI-Group-LeaderIcon"
		or node.mod == "MODERATOR" and "Interface\\GroupFrame\\UI-Group-AssistantIcon" or nil)
	local cc = (node.file and RAID_CLASS_COLORS[node.file]) or NORMAL_FONT_COLOR
	row.name:SetText(node.name)
	row.name:SetTextColor(cc.r, cc.g, cc.b)
	row.class:SetText(node.class)
	row.class:SetTextColor(cc.r, cc.g, cc.b)
	local info = HB.Call(CalendarUtil.GetCalendarInviteStatusInfo, node.status)
	local sc = HB.ReadField(info, "color", "table")
	row.status:SetText(HB.ReadField(info, "name", "string") or "")
	row.status:SetTextColor(HB.ReadField(sc, "r", "number") or 1, HB.ReadField(sc, "g", "number") or 1, HB.ReadField(sc, "b", "number") or 1)
end

-- when the invite was answered (CalendarEventInviteListButton_OnEnter)
-- blizzard: own-calendar
local function inviteTip(row)
	local t = row.node and read("table", C_Calendar.EventGetInviteResponseTime, row.node.index)
	local function f(key) return HB.ReadField(t, key, "number") end
	if not (f("weekday") and f("weekday") ~= 0 and f("month") and f("monthDay") and f("year")) then return end
	local hl = HIGHLIGHT_FONT_COLOR
	GameTooltip:SetOwner(row, "ANCHOR_TOPRIGHT")
	GameTooltip:AddLine(CALENDAR_TOOLTIP_INVITE_RESPONDED)
	GameTooltip:AddLine(fullDate({ weekday = f("weekday"), month = f("month"), day = f("monthDay"), year = f("year") }), hl.r, hl.g, hl.b)
	GameTooltip:AddLine(GameTime_GetFormattedTime(f("hour") or 0, f("minute") or 0, true), hl.r, hl.g, hl.b)
	GameTooltip:Show()
end

local function makeInvite(row)
	row.mod = row:CreateTexture(nil, "ARTWORK")
	row.mod:SetSize(12, 12)
	row.mod:SetPoint("LEFT", 2, 0)
	row.name = HB.Style.Text(row, 11)
	row.name:SetPoint("LEFT", 16, 0)
	row.name:SetWidth(130)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.class = HB.Style.Text(row, 11)
	row.class:SetPoint("LEFT", 150, 0)
	row.class:SetWidth(90)
	row.class:SetJustifyH("LEFT")
	row.status = HB.Style.Text(row, 11)
	row.status:SetPoint("LEFT", 246, 0)
	row.status:SetPoint("RIGHT", -2, 0)
	row.status:SetJustifyH("LEFT")
	row:SetScript("OnEnter", inviteTip)
	row:SetScript("OnLeave", leave)
end

-- a sort header's click (CalendarEventInviteSortButton_OnClick)
-- blizzard: own-calendar
local function sortBy(b)
	local criterion = HB.Call(C_Calendar.EventGetInviteSortCriterion)
	C_Calendar.EventSortInvites(b.criterion, b.criterion == criterion)
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

-- close what ours opened (the window closed): ownership goes first, so the close the game
-- reports back finds nothing of ours
-- blizzard: own-calendar
local function closeOwned()
	view:Hide()
	if owned then
		owned = nil
		C_Calendar.CloseEvent()
	end
end

-- the day picked: its events, all of them, in the side list (the game's event picker)
local function paintDay()
	local cell
	for _, c in ipairs(cells) do
		if picked and c.month == picked.month and c.year == picked.year and c.day == picked.day then cell = c end
	end
	dayText:SetText(cell and fullDate(cell) or "")
	local nodes = {}
	if cell then
		for _, e in ipairs(dayEvents(cell.offset, cell.day)) do
			if showsOnDay(e) then
				nodes[#nodes + 1] = { key = e.index, e = e, offset = cell.offset, day = cell.day,
					at = { year = cell.year, month = cell.month, day = cell.day } }
			end
		end
	end
	dayList:SetNodes(nodes)
end

-- the month as CalendarFrame_Update: the previous month's last days up to the month's first
-- weekday, the month, the next month's first days; today and the day picked marked
-- blizzard: own-calendar
local function paintMonth()
	local before, this, after = monthInfo(-1), monthInfo(0), monthInfo(1)
	if not (before and this and after and this.first and this.days and before.days) then return end
	-- the title as CalendarFrame_UpdateTitle (the game's CALENDAR_MONTH_NAMES)
	local months = { MONTH_JANUARY, MONTH_FEBRUARY, MONTH_MARCH, MONTH_APRIL, MONTH_MAY, MONTH_JUNE, MONTH_JULY,
		MONTH_AUGUST, MONTH_SEPTEMBER, MONTH_OCTOBER, MONTH_NOVEMBER, MONTH_DECEMBER }
	monthText:SetText((months[this.month] or "") .. " " .. this.year)
	-- the navigation as CalendarFrame_UpdateMonthOffsetButtons: from the first to the last
	-- month the game lets you see
	local function key(t) return t and (HB.ReadField(t, "year", "number") or 0) * 12 + (HB.ReadField(t, "month", "number") or 0) end
	local here = this.year * 12 + this.month
	prevButton:SetEnabled(here > (key(read("table", C_Calendar.GetMinDate)) or math.huge))
	nextButton:SetEnabled(here < (key(read("table", C_Calendar.GetMaxCreateDate)) or -math.huge))
	for i = 1, 7 do weekdays[i]:SetText(CALENDAR_WEEKDAY_NAMES[weekdayOf(i)]) end
	local now = read("table", C_DateAndTime.GetCurrentCalendarTime)
	local today = now and { month = HB.ReadField(now, "month", "number"), year = HB.ReadField(now, "year", "number"),
		day = HB.ReadField(now, "monthDay", "number") }
	local lead = (this.first - CALENDAR_FIRST_WEEKDAY + 7) % 7
	for i, cell in ipairs(cells) do
		local offset, m, day
		if i <= lead then
			offset, m, day = -1, before, before.days - lead + i
		elseif i - lead <= this.days then
			offset, m, day = 0, this, i - lead
		else
			offset, m, day = 1, after, i - lead - this.days
		end
		cell.offset, cell.month, cell.year, cell.day, cell.weekday = offset, m.month, m.year, day, weekdayOf((i - 1) % 7 + 1)
		cell.date:SetText(day)
		cell.dim:SetShown(offset ~= 0)
		cell.today:SetShown(today ~= nil and today.month == m.month and today.year == m.year and today.day == day)
		cell.pick:SetShown(picked ~= nil and picked.month == m.month and picked.year == m.year and picked.day == day)
		cell.pending:SetShown(HB.Call(C_Calendar.GetFirstPendingInvite, offset, day) ~= nil)
		local list, n = {}, 0
		for _, e in ipairs(dayEvents(offset, day)) do
			if showsOnDay(e) then
				n = n + 1
				if n <= LINES then list[n] = e end
			end
		end
		for k = 1, LINES do
			local e = list[k]
			cell.lines[k]:SetText(e and colored(e, eventLine(e)) or "")
		end
		cell.more:SetText(n > LINES and "+" .. (n - LINES) or "")
		cell.art:SetTexture(list[1] and list[1].icon or nil)
		cell.art:SetShown(list[1] ~= nil and list[1].icon ~= nil)
		if cell.hover then dayTip(cell) end
	end
end

function paint()
	if not shown() then return end
	paintMonth()
	paintDay()
end

-- a month back or on (CalendarFrame_OffsetMonth)
-- blizzard: own-calendar
local function turn(by)
	if not (by < 0 and prevButton or nextButton):IsEnabled() then return end
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
	C_Calendar.SetMonth(by)
	paint()
end

-- the filter menu (CalendarFrameMixin's filter dropdown): the game's CVars, each ticked when on
-- blizzard: own-calendar
local function filterMenu(button)
	local items = {}
	for _, f in ipairs(CALENDAR_FILTER_CVARS) do
		items[#items + 1] = { text = f.text, current = C_CVar.GetCVarBool(f.cvar) == true, pick = function()
			C_CVar.SetCVar(f.cvar, C_CVar.GetCVarBool(f.cvar) and "0" or "1")
			paint()
		end }
	end
	HB.UI.ShowMenu(button, items)
end

-- an event in the day's list opens as the game opens it (CalendarFrame_OpenEvent); the game's
-- answer, CALENDAR_OPEN_EVENT, shows its view
-- blizzard: own-calendar
local function openEvent(row)
	local node = row.node
	if not node then return end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	C_Calendar.OpenEvent(node.offset, node.day, node.e.index)
end

-- The replies a day's event takes from its right-click menu, as GenerateDayContextMenu offers
-- them: not for a guild announcement; on a day events can be made on and while the invite can be
-- answered, sign up (a sign-up event not yet signed) or each answer but the one given (not to
-- your own event); and taking it off the calendar.
-- blizzard: own-calendar
local function menuReplies(e, at)
	local on = {}
	if not playerMade(e.kind) or e.kind == "GUILD_ANNOUNCEMENT" or e.mod == nil then return on end
	local S = Enum.CalendarStatus
	if todayOrLater(at.year, at.month, at.day) and beforeMax(at.year, at.month, at.day) and canAnswer(e.status) then
		if signUpEvent(e.kind, e.inviteType) then
			on.signup = e.status == S.NotSignedup
		elseif e.mod ~= "CREATOR" then
			on.accept = e.status ~= S.Available
			on.tentative = e.status ~= S.Tentative
			on.decline = e.status ~= S.Declined
		end
	end
	on.remove = canRemove(e.mod, e.kind, e.inviteType)
	return on
end

-- A menu reply, sent to the event it was offered for: its date is found again in the month shown
-- now, the event there must still carry the same ID and still take the reply; then the game's
-- context-menu event is selected and answered (CalendarDayContextMenu_*).
-- blizzard: own-calendar
local function contextReply(at, index, id, r)
	local this = monthInfo(0)
	if not (this and this.year and this.month) then return end
	local offset = (at.year * 12 + at.month) - (this.year * 12 + this.month)
	if offset < -1 or offset > 1 then return end
	local e = readEvent(offset, at.day, index)
	if not (e and e.id ~= nil and e.id == id and menuReplies(e, at)[r.key]) then return end
	C_Calendar.ContextMenuSelectEvent(offset, at.day, index)
	r.send()
end

-- blizzard: own-calendar
local function rowMenu(row)
	local node = row.node
	if not (node and node.e.id ~= nil) then return end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	local on, items = menuReplies(node.e, node.at), {}
	for _, r in ipairs({
		{ key = "signup", text = CALENDAR_SIGNUP, send = function() C_Calendar.ContextMenuEventSignUp() end },
		{ key = "accept", text = CALENDAR_ACCEPT_INVITATION, send = function() C_Calendar.ContextMenuInviteAvailable() end },
		{ key = "tentative", text = CALENDAR_TENTATIVE_INVITATION, send = function() C_Calendar.ContextMenuInviteTentative() end },
		{ key = "decline", text = CALENDAR_DECLINE_INVITATION, send = function() C_Calendar.ContextMenuInviteDecline() end },
		{ key = "remove", text = CALENDAR_REMOVE_INVITATION, send = function() C_Calendar.ContextMenuInviteRemove() end },
	}) do
		if on[r.key] then
			items[#items + 1] = { text = r.text, pick = function() contextReply(node.at, node.e.index, node.e.id, r) end }
		end
	end
	if #items > 0 then HB.UI.ShowMenu(row, items) end
end

local function fillEvent(row, node)
	row.node = node
	row.text:SetText(colored(node.e, eventLine(node.e)))
end

local function makeEvent(row)
	row.text = HB.Style.Text(row, 11)
	row.text:SetPoint("LEFT", 4, 0)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then rowMenu(self) else openEvent(self) end
	end)
end

local function makeCell(i)
	local c = CreateFrame("Button", nil, win)
	c:SetSize(CELL_W - 2, CELL_H - 2)
	c:SetPoint("TOPLEFT", LEFT + ((i - 1) % 7) * CELL_W, TOP - 18 - math.floor((i - 1) / 7) * CELL_H)
	c.bg = c:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()
	c.bg:SetColorTexture(1, 1, 1, 0.04)
	c.art = c:CreateTexture(nil, "BORDER")
	c.art:SetAllPoints()
	c.art:SetAlpha(0.25)
	c.dim = c:CreateTexture(nil, "ARTWORK")
	c.dim:SetAllPoints()
	c.dim:SetColorTexture(0, 0, 0, 0.5)
	c.pick = c:CreateTexture(nil, "ARTWORK")
	c.pick:SetAllPoints()
	c.pick:SetColorTexture(1, 0.82, 0, 0.15)
	c.today = CreateFrame("Frame", nil, c)
	c.today:SetAllPoints()
	HB.Style.Border(c.today, "none", "accent")
	c.date = HB.Style.Text(c, 12)
	c.date:SetPoint("TOPLEFT", 3, -2)
	c.pending = c:CreateTexture(nil, "OVERLAY")
	c.pending:SetSize(14, 14)
	c.pending:SetPoint("TOPRIGHT", -2, -2)
	c.pending:SetTexture("Interface\\Calendar\\EventNotification")
	c.lines = {}
	for k = 1, LINES do
		local t = HB.Style.Text(c, 10)
		t:SetPoint("TOPLEFT", 3, -4 - k * 12)
		t:SetPoint("RIGHT", -3, 0)
		t:SetJustifyH("LEFT")
		t:SetWordWrap(false)
		c.lines[k] = t
	end
	c.more = HB.Style.Text(c, 10, "gold")
	c.more:SetPoint("BOTTOMRIGHT", -3, 2)
	c:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		picked = { month = self.month, year = self.year, day = self.day }
		paint()
	end)
	c:SetScript("OnEnter", function(self) self.hover = true dayTip(self) end)
	c:SetScript("OnLeave", leave)
	c:SetScript("OnHide", leave)
	return c
end

-- blizzard: own-calendar
local function build(w)
	win = w
	prevButton = HB.UI.Button(w, "<", 24, 22)
	prevButton:SetPoint("TOPLEFT", LEFT, -34)
	prevButton:SetScript("OnClick", function() turn(-1) end)
	monthText = HB.Style.Text(w, 15, "gold")
	monthText:SetPoint("LEFT", prevButton, "RIGHT", 10, 0)
	nextButton = HB.UI.Button(w, ">", 24, 22)
	nextButton:SetPoint("TOPLEFT", LEFT + 7 * CELL_W - 24, -34)
	nextButton:SetScript("OnClick", function() turn(1) end)
	filterButton = HB.UI.Button(w, CALENDAR_FILTERS, 100, 22)
	filterButton:SetPoint("TOPRIGHT", -14, -34)
	filterButton:SetScript("OnClick", filterMenu)
	w:EnableMouseWheel(true)
	w:SetScript("OnMouseWheel", function(_, delta) turn(delta > 0 and -1 or 1) end)
	weekdays = {}
	for i = 1, 7 do
		local t = HB.Style.Text(w, 11, "textDim")
		t:SetPoint("TOP", w, "TOPLEFT", LEFT + (i - 0.5) * CELL_W, TOP)
		weekdays[i] = t
	end
	cells = {}
	for i = 1, 42 do cells[i] = makeCell(i) end
	dayText = HB.Style.Text(w, 12, "gold")
	dayText:SetPoint("TOPLEFT", SIDE, TOP)
	dayText:SetPoint("RIGHT", -14, 0)
	dayText:SetJustifyH("LEFT")
	dayList = HB.UI.TreeList(w, { rowHeight = 20, make = makeEvent, fill = fillEvent })
	dayList:SetPoint("TOPLEFT", SIDE, TOP - 18)
	dayList:SetSize(W - SIDE - 14, 120)
	view = CreateFrame("Frame", nil, w)
	view:SetPoint("TOPLEFT", SIDE, TOP - 146)
	view:SetSize(W - SIDE - 14, H + TOP - 146 - 14)
	view.head = HB.Style.Text(view, 13, "gold")
	view.head:SetPoint("TOPLEFT")
	view.head:SetPoint("RIGHT", -20, 0)
	view.head:SetJustifyH("LEFT")
	view.body = HB.Style.Text(view, 11)
	view.body:SetPoint("TOPLEFT", 0, -22)
	view.body:SetPoint("RIGHT")
	view.body:SetJustifyH("LEFT")
	view.body:SetJustifyV("TOP")
	view.close = HB.UI.Button(view, "x", 18, 18)
	view.close:SetPoint("TOPRIGHT")
	view.close:SetScript("OnClick", closeOwned)
	ve = CreateFrame("Frame", nil, view)
	ve:SetPoint("TOPLEFT", 0, -20)
	ve:SetPoint("BOTTOMRIGHT")
	ve.icon = ve:CreateTexture(nil, "ARTWORK")
	ve.icon:SetSize(36, 36)
	ve.icon:SetPoint("TOPLEFT")
	local function line(y, size, colour)
		local t = HB.Style.Text(ve, size or 11, colour)
		t:SetPoint("TOPLEFT", 42, y)
		t:SetPoint("RIGHT")
		t:SetJustifyH("LEFT")
		t:SetWordWrap(false)
		return t
	end
	ve.kind, ve.community, ve.type = line(0, 11, "gold"), line(-14), line(-28)
	ve.creator, ve.when = line(-42), line(-56)
	ve.description = HB.Style.Text(ve, 11)
	ve.description:SetPoint("TOPLEFT", 0, -74)
	ve.description:SetPoint("RIGHT")
	ve.description:SetHeight(40)
	ve.description:SetJustifyH("LEFT")
	ve.description:SetJustifyV("TOP")
	ve.buttons = {}
	for i, key in ipairs({ "accept", "tentative", "decline", "remove" }) do
		local text = ({ accept = ACCEPT, tentative = CALENDAR_VIEW_EVENT_TENTATIVE, decline = DECLINE, remove = CALENDAR_VIEW_EVENT_REMOVE })[key]
		local b = HB.UI.Button(ve, text, 82, 20)
		b:SetPoint("TOPLEFT", (i - 1) * 86, -118)
		b.key = key
		b.flash = CreateFrame("Frame", nil, b)
		b.flash:SetAllPoints()
		HB.Style.Border(b.flash, "none", "accent")
		b:SetScript("OnClick", function(self) reply(self.key) end)
		b:SetScript("OnEnter", replyTip)
		b:SetScript("OnLeave", leave)
		ve.buttons[i] = b
	end
	ve.note = HB.Style.Text(ve, 11, "textDim")
	ve.note:SetPoint("TOPLEFT", 0, -122)
	ve.note:SetText("You can edit this event: open it in the game's calendar (Game window).")
	ve.sorts = {}
	for i, s in ipairs({ { "name", NAME, 0, 140 }, { "class", CLASS, 150, 90 }, { "status", STATUS, 246, 90 } }) do
		local b = HB.UI.Button(ve, s[2], s[4], 18)
		b:SetPoint("TOPLEFT", s[3], -144)
		b.criterion, b.title = s[1], s[2]
		b:SetScript("OnClick", sortBy)
		ve.sorts[i] = b
	end
	ve.invites = HB.UI.TreeList(ve, { rowHeight = 18, make = makeInvite, fill = fillInvite })
	ve.invites:SetPoint("TOPLEFT", 0, -164)
	ve.invites:SetSize(W - SIDE - 14, H + TOP - 146 - 14 - 20 - 164)
	ve.retrieving = HB.Style.Text(ve, 12, "gold")
	ve.retrieving:SetPoint("CENTER", ve.invites, "CENTER")
	ve.retrieving:SetText(RETRIEVING_INVITE_LIST)
	ve:Hide()
	view:Hide()
	w:HookScript("OnHide", closeOwned)
end

-- each opening as CalendarFrame_OnShow: the month of today, and the calendar asked for its data
-- blizzard: own-calendar
local function refresh()
	local now = read("table", C_DateAndTime.GetCurrentCalendarTime)
	local month, year = HB.ReadField(now, "month", "number"), HB.ReadField(now, "year", "number")
	if month and year then
		C_Calendar.SetAbsMonth(month, year)
		picked = picked or { month = month, year = year, day = HB.ReadField(now, "monthDay", "number") }
	end
	C_Calendar.OpenCalendar()
	paint()
end

-- an event opened (CalendarFrame_OnEvent's CALENDAR_OPEN_EVENT): while ours shows, it is ours
-- blizzard: own-calendar
local function opened(kind)
	if not shown() then return end
	kind = HB.Readable(kind, "string")
	if kind == "HOLIDAY" or kind == "RAID_LOCKOUT" or kind == "RAID_RESET" then
		owned = "view"
		showView(kind)
	else
		owned = "event"
		paintEvent()
	end
end

-- the open event changed or its invites did (CalendarViewEventFrame_OnEvent); its details may
-- come only now
local function eventChanged()
	if owned == "event" then paintEvent() end
end

-- blizzard: own-calendar
local function start(part)
	part:RegisterSlash("calendar", function() HB.OwnWindows.Toggle("calendar") end, "- the calendar (own windows): show or hide")
	part:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST", paint)
	part:RegisterEvent("CALENDAR_UPDATE_PENDING_INVITES", paint)
	part:RegisterEvent("CALENDAR_OPEN_EVENT", opened)
	part:RegisterEvent("CALENDAR_UPDATE_EVENT", eventChanged)
	part:RegisterEvent("CALENDAR_UPDATE_INVITE_LIST", eventChanged)
	part:RegisterEvent("CALENDAR_CLOSE_EVENT", function()
		owned = nil
		if view then view:Hide() end
	end)
end

-- blizzard: own-calendar
HB.OwnWindows.Register({
	id = "calendar", kind = "panel", settings = { "owCalendar" }, frame = "CalendarFrame", addon = "Blizzard_Calendar",
	title = "Calendar", name = "Calendar", posKey = "owCalendarPos", size = { W, H },
	loaded = function() return CalendarFrame ~= nil end,
	load = function()
		if not CalendarFrame then Calendar_LoadUI() end
		return CalendarFrame ~= nil
	end,
	open = function() Calendar_Show() end,
	start = start, build = build, refresh = refresh,
})

function HB.Test.Calendar()
	return { filter = filterButton, cells = cells, month = monthText, prev = prevButton, next = nextButton, weekdays = weekdays, day = dayText,
		list = dayList, view = view, event = ve }
end
