-- Own windows: the clock as HaploBox's window, taking over the game's clock (a plain frame).

local calls
-- the game's clock module, load-on-demand: TimeManager_LoadUI loads it (or fails)
local function clockModule(fails)
	calls = {}
	TimeManager_Toggle, TimeManagerFrame, StopwatchFrame = nil, nil, nil
	W.cvars = { timeMgrUseMilitaryTime = true, timeMgrUseLocalTime = false, timeMgrAlarmEnabled = false }
	W.cvarText = { timeMgrAlarmTime = "450", timeMgrAlarmMessage = "Raid time" }
	W.alarmFiring = false
	function TimeManager_LoadUI()
		calls[#calls + 1] = "load"
		if fails then return false end
		if TimeManagerFrame then return true end   -- loaded once, as the game does
		local f = CreateFrame("Frame", "TimeManagerFrame", UIParent)
		f.shown = false
		f.Show = function(self)
			if self.shown then return end
			self.shown = true
			for _, fn in ipairs((self.hooks or {}).OnShow or {}) do fn(self) end
		end
		StopwatchFrame = CreateFrame("Frame", "StopwatchFrame", UIParent)
		StopwatchFrame.shown = false
		function TimeManager_Toggle() if f:IsShown() then f:Hide() else f:Show() end end
		W.addonsLoaded = { Blizzard_TimeManager = true }
		fire("ADDON_LOADED", "Blizzard_TimeManager")
		return true
	end
	function ToggleTimeManager() if TimeManager_LoadUI() then TimeManager_Toggle() end end
	function TimeManager_ToggleTimeFormat() calls[#calls + 1] = "24h" W.cvars.timeMgrUseMilitaryTime = not W.cvars.timeMgrUseMilitaryTime end
	function TimeManager_ToggleLocalTime() calls[#calls + 1] = "local" W.cvars.timeMgrUseLocalTime = not W.cvars.timeMgrUseLocalTime end
	function TimeManager_StartCheckingAlarm() calls[#calls + 1] = "check alarm" end
	function TimeManagerAlarmEnabledButton_OnClick() calls[#calls + 1] = "alarm" W.cvars.timeMgrAlarmEnabled = not W.cvars.timeMgrAlarmEnabled end
	function Stopwatch_Toggle() calls[#calls + 1] = "stopwatch" StopwatchFrame.shown = not StopwatchFrame.shown end
	function TimeManager_IsAlarmFiring() return W.alarmFiring end
	function TimeManager_TurnOffAlarm() calls[#calls + 1] = "turn off" W.alarmFiring = false end
	function GameTime_GetFormattedTime(h, m) return ("%02d:%02d"):format(h, m) end
	function GameTime_GetLocalTime() return "21:05" end
	function GameTime_GetGameTime() return "20:05" end
end

local function start(on, fails)
	clockModule(fails)
	W.shift, W.combat, W.addonsLoaded = false, false, nil
	local db = { modules = { ownwindows = on ~= false, minimap = true }, owClock = on ~= false, mmClock = true }
	login(db)
end

local function ours() return HB.Test.OwnWindow("clock") end
local function shown(f) return f ~= nil and f:IsShown() end
local function has(name) for _, c in ipairs(calls) do if c == name then return true end end return false end

test("off (the default): the minimap clock opens the game's clock, loaded first", function()
	clockModule()
	login({})
	eq(HB.GetModule("ownwindows").enabled, false, "off in code")
	HB.OwnWindows.Toggle("clock")
	eq(has("load"), true, "the game's loader ran")
	eq(shown(TimeManagerFrame), true, "the game's clock")
	eq(ours(), nil, "no window of ours")
end)

test("on, cold: our entry loads the game's clock module, then opens ours alone; again closes it", function()
	start(true)
	eq(TimeManagerFrame, nil, "not loaded yet")
	HB.OwnWindows.Toggle("clock")
	eq(has("load"), true, "loaded by the game's loader")
	eq(shown(ours()), true, "ours")
	eq(shown(TimeManagerFrame), false, "not the game's")
	HB.OwnWindows.Toggle("clock")
	eq(shown(ours()), false, "closed")
end)

test("the game's own Toggle opens and closes ours, in combat too", function()
	start(true)
	TimeManager_LoadUI()
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), false, "the game's clock hidden at once")
	eq(shown(ours()), true, "ours instead")
	TimeManager_Toggle()
	eq(shown(ours()), false, "the game's Toggle closes ours")
	W.combat = true
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), false, "in combat: the game's stays hidden")
	eq(shown(ours()), true, "and ours opens")
end)

test("Shift and the Game window button give the game's clock", function()
	start(true)
	W.shift = true
	HB.OwnWindows.Toggle("clock")
	eq(shown(TimeManagerFrame), true, "Shift from our entry: the game's")
	eq(shown(ours()), false, "not ours")
	TimeManager_Toggle()
	W.shift = false
	HB.OwnWindows.Toggle("clock")
	eq(shown(ours()), true, "ours again")
	ours().gameButton:GetScript("OnClick")(ours().gameButton)
	eq(shown(ours()), false, "ours closes")
	eq(shown(TimeManagerFrame), true, "the game's opens")
	TimeManager_Toggle()
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), false, "the pass was for one opening only")
	eq(shown(ours()), true, "ours")
end)

test("the controls go through the game's setters; the alarm's time and message are shown", function()
	start(true)
	HB.OwnWindows.Toggle("clock")
	local w = ours()
	w:GetScript("OnShow")(w)   -- the game runs it on the show
	eq(w.localTime.text, "Local time: 21:05", "local time")
	eq(w.realmTime.text, "Realm time: 20:05", "realm time")
	eq(w.alarm.text, "Alarm at 07:30: Raid time", "alarm time and message from the game's settings")
	local byKey = {}
	for _, row in ipairs(w.rows) do byKey[row.key] = row.toggle end
	eq(byKey.military:GetChecked(), true, "24-hour as the game says")
	byKey.military:GetScript("OnClick")(byKey.military)
	eq(byKey.military:GetChecked(), false, "24-hour off")
	byKey.localTime:GetScript("OnClick")(byKey.localTime)
	byKey.stopwatch:GetScript("OnClick")(byKey.stopwatch)
	byKey.alarm:GetScript("OnClick")(byKey.alarm)
	eq(table.concat(calls, ","), "load,24h,local,check alarm,stopwatch,alarm", "each by the game's own function")
	eq(byKey.localTime:GetChecked() and byKey.stopwatch:GetChecked() and byKey.alarm:GetChecked(), true, "states read back")
	eq(w.turnOff:IsShown(), false, "no alarm firing")
	W.alarmFiring = true
	w:GetScript("OnUpdate")(w, 1)   -- the once-a-second refresh
	eq(w.turnOff:IsShown(), true, "a firing alarm can be turned off")
	w.turnOff:GetScript("OnClick")(w.turnOff)
	eq(has("turn off"), true, "by the game's function")
	eq(w.turnOff:IsShown(), false, "gone")
end)

test("the game's clock module loaded before login: the game's Toggle opens ours", function()
	clockModule()
	TimeManager_LoadUI()
	W.shift, W.combat = false, false
	login({ modules = { ownwindows = true, minimap = true }, owClock = true, mmClock = true })
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), false, "the game's hidden")
	eq(shown(ours()), true, "ours")
end)

test("one of the two at a time: Shift from our entry closes ours, our entry closes the game's", function()
	start(true)
	HB.OwnWindows.Toggle("clock")
	W.shift = true
	HB.OwnWindows.Toggle("clock")
	eq(shown(TimeManagerFrame), true, "Shift: the game's")
	eq(shown(ours()), false, "ours closed")
	W.shift = false
	HB.OwnWindows.Toggle("clock")
	eq(shown(ours()), true, "ours")
	eq(shown(TimeManagerFrame), false, "the game's closed")
	W.shift = true
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), true, "Shift on the game's own path: the game's")
	eq(shown(ours()), false, "ours closed")
end)

test("a layout change puts an open clock window at the new layout's corner", function()
	start(true)
	HB.OwnWindows.Toggle("clock")
	local placed = 0
	local put = HB.Unlock.PlaceWindow
	HB.Unlock.PlaceWindow = function(w) if w == ours() then placed = placed + 1 end return put(w) end
	HB.Notify("ProfileChanged", "x")
	HB.Unlock.PlaceWindow = put
	eq(placed, 1, "placed again")
end)

test("a failed load opens nothing", function()
	start(true, true)
	HB.OwnWindows.Toggle("clock")
	eq(has("load"), true, "tried")
	eq(ours(), nil, "no window of ours")
end)

test("the window switched off at once: ours closes and the game's clock comes through", function()
	start(true)
	HB.OwnWindows.Toggle("clock")
	HB.SetOption("owClock", false)
	eq(shown(ours()), false, "ours closed")
	TimeManager_Toggle()
	eq(shown(TimeManagerFrame), true, "the game's clock")
end)

test("the minimap clock goes through the own windows part", function()
	start(true)
	local clock = HB.Test.MinimapTexts()
	clock:GetScript("OnClick")(clock)
	eq(shown(ours()), true, "ours from the minimap clock")
	W.shift = true
	clock:GetScript("OnClick")(clock)
	eq(shown(TimeManagerFrame), true, "Shift-click: the game's clock")
	eq(shown(ours()), false, "and ours closed")
end)
