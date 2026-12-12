-- The clock as a HaploBox window (part: Own windows): the time, 24-hour and local time, the
-- stopwatch and the alarm, set through the game's TimeManager functions, which keep the
-- game's own settings and its CVars in step; the game's code keeps running the alarm. The
-- alarm's time and message have no game function to set them from outside the game's
-- window: ours shows them, and its Game window button opens the game's clock to change them.
local HB = HaploBox

local ROWS = {
	{ key = "military", label = "24-hour clock" },
	{ key = "localTime", label = "Local time (off: realm time)" },
	{ key = "stopwatch", label = "Stopwatch" },
	{ key = "alarm", label = "Alarm on" },
}

-- blizzard: own-clock
local function loaded() return TimeManager_Toggle ~= nil end

-- blizzard: own-clock
local function load()
	if loaded() then return true end
	if TimeManager_LoadUI then TimeManager_LoadUI() end
	return loaded()
end

-- blizzard: own-clock
local function state(key)
	if key == "military" then return HB.CVarBool("timeMgrUseMilitaryTime") == true end
	if key == "localTime" then return HB.CVarBool("timeMgrUseLocalTime") == true end
	if key == "alarm" then return HB.CVarBool("timeMgrAlarmEnabled") == true end
	return StopwatchFrame ~= nil and StopwatchFrame:IsShown()
end

-- blizzard: own-clock
local function flip(key)
	if key == "military" then TimeManager_ToggleTimeFormat()
	elseif key == "localTime" then
		TimeManager_ToggleLocalTime()
		TimeManager_StartCheckingAlarm()   -- the alarm now checks the other clock, as the game's box does
	elseif key == "alarm" then TimeManagerAlarmEnabledButton_OnClick()
	else Stopwatch_Toggle() end
end

-- blizzard: own-clock
local function alarmText()
	local minutes = tonumber(HB.CVar("timeMgrAlarmTime") or "") or 0
	local message = HB.Str(HB.CVar("timeMgrAlarmMessage"))
	local at = GameTime_GetFormattedTime(math.floor(minutes / 60) % 24, minutes % 60, true)
	return "Alarm at " .. at .. (message and (": " .. message) or "")
end

-- blizzard: own-clock
local function refresh(w)
	w.localTime:SetText("Local time: " .. GameTime_GetLocalTime(true))
	w.realmTime:SetText("Realm time: " .. GameTime_GetGameTime(true))
	for _, row in ipairs(w.rows) do row.toggle:SetChecked(state(row.key)) end
	w.alarm:SetText(alarmText())
	w.turnOff:SetShown(TimeManager_IsAlarmFiring() and true or false)
end

local function build(w)
	w.localTime = HB.Style.Text(w, 14)
	w.localTime:SetPoint("TOPLEFT", 12, -36)
	w.realmTime = HB.Style.Text(w, 14)
	w.realmTime:SetPoint("TOPLEFT", w.localTime, "BOTTOMLEFT", 0, -6)
	w.rows = {}
	local y = -86
	for _, def in ipairs(ROWS) do
		local row = { key = def.key }
		row.toggle = HB.UI.Toggle(w)
		row.toggle:SetPoint("TOPLEFT", 12, y)
		row.toggle:SetScript("OnClick", function()
			flip(def.key)
			refresh(w)
		end)
		row.label = HB.Style.Text(w, 12)
		row.label:SetPoint("LEFT", row.toggle, "RIGHT", 8, 0)
		row.label:SetText(def.label)
		w.rows[#w.rows + 1] = row
		y = y - 24
	end
	w.alarm = HB.Style.Text(w, 12)
	w.alarm:SetPoint("TOPLEFT", 12, y - 6)
	w.turnOff = HB.UI.Button(w, "Turn the alarm off", 140, 22)
	w.turnOff:SetPoint("TOPLEFT", w.alarm, "BOTTOMLEFT", 0, -8)
	-- blizzard: own-clock
	w.turnOff:SetScript("OnClick", function()
		TimeManager_TurnOffAlarm()
		refresh(w)
	end)
	local wait = 0
	w:SetScript("OnUpdate", function(self, elapsed)
		wait = wait + elapsed
		if wait < 1 then return end
		wait = 0
		refresh(self)
	end)
end

-- blizzard: own-clock
HB.OwnWindows.Register({
	id = "clock", kind = "plain", settings = { "owClock" }, frame = "TimeManagerFrame", addon = "Blizzard_TimeManager",
	title = "Clock", name = "Clock", posKey = "owClockPos", size = { 260, 250 },
	loaded = loaded, load = load,
	open = function() ToggleTimeManager() end,
	build = build, refresh = refresh,
})
