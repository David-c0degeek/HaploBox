-- TEMPORARY probe (removed once the owner's in-game run has shown which game menu calls work
-- from HaploBox code): /hb menuprobe makes, one per command, the call a button of the game's
-- menu makes (Blizzard_GameMenu's GameMenuFrameMixin:InitButtons), and logs whether it was
-- refused and whether its window showed. Nothing happens until the owner types a command (events
-- are logged only from then on, until clear).
local HB = HaploBox

local M = HB.NewModule("menuprobe", {
	title = "Game menu probe",
	help = "Temporary: /hb menuprobe tests which game menu calls a HaploBox game menu could make.",
	default = false,
})

local MAX_LOG = 500
local armed = false   -- a probe run is on: events are logged
local run = 0         -- counts clears: an observation queued before one is dropped

local function show(v)
	if HB.secret(v) then return "<secret>" end
	return tostring(v)
end

-- every line is also kept in the saved data (menuProbeLog, newest 500), to read from the
-- SavedVariables file after a logout
local function say(text)
	HB.print("menu probe: " .. text)
	local log = HB.db.menuProbeLog or {}
	HB.db.menuProbeLog = log
	log[#log + 1] = ("%.1f [%s] "):format(GetTime(), InCombatLockdown() and "combat" or "free") .. text
	while #log > MAX_LOG do table.remove(log, 1) end
end

-- whether a global window shows: "shown", "hidden", or "not observable" when it does not exist
-- blizzard: menu-probe
local function seen(name)
	local f = _G[name]
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return "not observable (" .. name .. " missing)" end
	return name .. (f:IsShown() and " shown" or " hidden")
end

local function popup(which)
	return which .. " countdown " .. (StaticPopup_Visible(which) and "shown" or "not shown")
end

-- each command: the game menu's call, and what to look at a frame later
-- blizzard: menu-probe
local CALLS = {
	options = { "SettingsPanel:Open()", function() SettingsPanel:Open() end, function() return seen("SettingsPanel") end },
	editmode = { "ShowUIPanel(EditModeManagerFrame)", function() ShowUIPanel(EditModeManagerFrame) end,
		function() return seen("EditModeManagerFrame") end },
	help = { "ToggleHelpFrame(G_GameMenuFrameContextKey)", function() ToggleHelpFrame(G_GameMenuFrameContextKey) end,
		function() return seen("HelpFrame") end },
	macros = { "ShowMacroFrame()", function() ShowMacroFrame() end, function() return seen("MacroFrame") end },
	store = { "ToggleStoreUI(G_GameMenuFrameContextKey)", function() ToggleStoreUI(G_GameMenuFrameContextKey) end,
		function() return seen("StoreFrame") .. "; " .. seen("CatalogShopFrame") end },
	news = { "C_SplashScreen.RequestLatestSplashScreen(true)", function() C_SplashScreen.RequestLatestSplashScreen(true) end,
		function() return seen("SplashFrame") end },
	logout = { "Logout()", function() Logout() end, function() return popup("CAMP") end },
	cancel = { "CancelLogout()", function() CancelLogout() end, function() return popup("CAMP") end },
	quit = { "Quit()", function() Quit() end, function() return popup("QUIT") end },
}

-- blizzard: menu-probe
local function report(why)
	say(why .. " (in combat: " .. (InCombatLockdown() and "yes" or "no") .. ")")
	say("game menu " .. seen("GameMenuFrame") .. "; edit mode allowed: "
		.. tostring(EditModeManagerFrame and EditModeManagerFrame:CanEnterEditMode())
		.. "; store enabled: " .. tostring(C_StorePublic.IsEnabled()) .. "; kiosk: " .. tostring(Kiosk.IsEnabled()))
	say(popup("CAMP") .. "; " .. popup("QUIT"))
end

-- blizzard: menu-probe
local function command(arg)
	local m = HB.Trim(arg or ""):lower():match("^(%S*)")
	if m == "" then m = "report" end
	armed = m ~= "clear"
	if m == "report" then report("report") return end
	if m == "clear" then
		run = run + 1
		HB.db.menuProbeLog = nil
		HB.print("menu probe: log cleared")
		return
	end
	local c = CALLS[m]
	if not c then
		say("commands: report; options; editmode; help; macros; store; news; logout; cancel; quit; clear")
		return
	end
	if m == "editmode" and not (EditModeManagerFrame and EditModeManagerFrame:CanEnterEditMode()) then
		say("editmode refused: the game says Edit Mode cannot be entered now")
		return
	end
	-- said before the call: a logout or exit that happens at once leaves no later line
	say("calling " .. c[1])
	local ok, err = pcall(c[2])
	say(c[1] .. (ok and " returned" or (" raised an error: " .. show(err))))
	local mine = run
	C_Timer.After(0, function() if run == mine then say("a frame later: " .. c[3]()) end end)
end

-- blizzard: menu-probe
function M:OnEnable()
	self:RegisterSlash("menuprobe", command,
		"report | options | editmode | help | macros | store | news | logout | cancel | quit | clear - game menu probe")
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		self:RegisterEvent(e, function(addon, call)
			if armed and HB.Readable(addon, "string") == "HaploBox" then say(e .. " " .. show(call)) end
		end)
	end
end
