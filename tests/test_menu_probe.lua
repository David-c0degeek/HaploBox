-- The temporary game menu probe: it makes the game menu's calls from HaploBox code, one per
-- command, and logs what came of each.

local function start()
	W.mp = { calls = {}, off = W.mpOff }
	local function call(s) W.mp.calls[#W.mp.calls + 1] = s end
	local function window(name)
		local f = CreateFrame("Frame", name)
		f.shown = false
		return f
	end
	SettingsPanel = window("SettingsPanel")
	function SettingsPanel:Open() call("settings") self:Show() end
	EditModeManagerFrame = window("EditModeManagerFrame")
	function EditModeManagerFrame:CanEnterEditMode() return W.mp.editOk ~= false end
	HelpFrame = window("HelpFrame")
	G_GameMenuFrameContextKey = "GameMenuFrame"
	function ShowUIPanel(f) call("show " .. f:GetName()) f:Show() end
	function ToggleHelpFrame(key) call("help " .. tostring(key)) HelpFrame:Show() end
	function ShowMacroFrame() call("macros") end
	function ToggleStoreUI(key) call("store " .. tostring(key)) error("blocked") end
	C_SplashScreen = { RequestLatestSplashScreen = function(fromMenu) call("news " .. tostring(fromMenu)) end }
	function Logout() call("logout") W.mp.camp = true end
	function CancelLogout() call("cancel") W.mp.camp = false end
	function Quit() call("quit") end
	function StaticPopup_Visible(which) return which == "CAMP" and W.mp.camp == true end
	C_StorePublic = { IsEnabled = function() return true end }
	Kiosk = { IsEnabled = function() return false end }
	login({ modules = { menuprobe = W.mp.off ~= true } }, standardTeam("Haplo"))
end
local function probe(arg) SlashCmdList.HAPLOBOX("menuprobe " .. arg) end
local function called(s) for _, c in ipairs(W.mp.calls) do if c == s then return true end end return false end
local function logged(s)
	for _, line in ipairs(HB.db.menuProbeLog or {}) do if line:find(s, 1, true) then return true end end
	return false
end

test("menu probe: nothing is called or logged until a command asks", function()
	start()
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "x")
	eq(#W.mp.calls, 0, "no call")
	eq(HB.db.menuProbeLog, nil, "nothing saved")
end)

test("menu probe: each command makes its one call and logs what showed a frame later", function()
	start()
	probe("options")
	eq(table.concat(W.mp.calls, "|"), "settings", "SettingsPanel:Open, once")
	eq(logged("calling SettingsPanel:Open()"), true, "the attempt logged first")
	advance(0.1)
	eq(logged("a frame later: SettingsPanel shown"), true, "then what showed")
	probe("help")
	eq(called("help GameMenuFrame"), true, "the help frame with the game menu's context key")
	probe("editmode")
	eq(called("show EditModeManagerFrame"), true, "Edit Mode through ShowUIPanel")
	probe("news")
	eq(called("news true"), true, "the splash screen as from the menu")
	probe("logout")
	advance(0.1)
	eq(logged("CAMP countdown shown"), true, "the logout countdown observed")
	probe("cancel")
	eq(called("cancel"), true, "cancelled")
	probe("store")
	eq(logged("raised an error"), true, "a refused call logged as refused")
	advance(0.1)
	eq(logged("not observable (CatalogShopFrame missing)"), true, "a window that does not exist is not taken for refused")
end)

test("menu probe: Edit Mode not entered when the game says it cannot be", function()
	start()
	W.mp.editOk = false
	probe("editmode")
	eq(called("show EditModeManagerFrame"), false, "not called")
	eq(logged("editmode refused"), true, "said why")
end)

test("menu probe: blocked actions logged only while armed and only for HaploBox; clear empties", function()
	start()
	probe("report")
	fire("ADDON_ACTION_BLOCKED", "Other", "x")
	fire("ADDON_ACTION_FORBIDDEN", "HaploBox", "Quit()")
	eq(logged("ADDON_ACTION_FORBIDDEN Quit()"), true, "ours logged")
	eq(logged("Other"), false, "another addon's not")
	probe("clear")
	eq(HB.db.menuProbeLog, nil, "cleared")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "y")
	eq(HB.db.menuProbeLog, nil, "not armed after clear")
end)

test("menu probe: off unless switched on; no command then", function()
	W.mpOff = true
	start()
	W.mpOff = nil
	eq(HB.IsModuleOn("menuprobe"), false, "off")
	eq(SlashCmdList.HAPLOBOX ~= nil, true, "the HaploBox command")
	probe("options")
	eq(#W.mp.calls, 0, "the probe command does nothing")
end)

test("menu probe: an observation queued before clear is dropped, even after a new command", function()
	start()
	probe("options")
	probe("clear")
	probe("report")
	advance(0.1)
	eq(logged("a frame later"), false, "the old observation not logged")
end)
