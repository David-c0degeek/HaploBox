-- Settings window and the team frame quick settings: one list of settings,
-- one setter, the same values everywhere.

local INTERNAL = {}  -- saved keys that are not settings (none today; position and size are dragged)

test("every saved setting appears exactly once in the settings window", function()
	login({}, standardTeam("Haplo"))
	local seen = {}
	local function count(items)
		for _, it in ipairs(items or {}) do
			-- actions and a part's own blocks (custom) hold no saved setting
			if it[2] ~= "action" and it[2] ~= "custom" then seen[it[1]] = (seen[it[1]] or 0) + 1 end
		end
	end
	for _, page in ipairs(HB.Test.SettingPages()) do
		if page.module then
			for _, g in ipairs(page.groups) do count(g.items) end
		elseif page.owner then
			count(page.items)
		else
			count(page.sec.items)
			for _, snd in ipairs(page.sec.sounds or {}) do seen["sound:" .. snd[1]] = (seen["sound:" .. snd[1]] or 0) + 1 end
		end
	end
	-- the settings of a module that is off (by default) stay out of the window
	local off = {}
	for _, m in ipairs(HB.modules) do
		if not HB.IsModuleOn(m.id) then
			for _, items in pairs(m.options or {}) do for _, it in ipairs(items) do off[it[1]] = m.id end end
		end
	end
	for key, default in pairs(HB.DEFAULTS) do
		if key == "sounds" then
			for s in pairs(default) do eq(seen["sound:" .. s], 1, "sound " .. s) end
		elseif off[key] then
			eq(seen[key], nil, off[key] .. " module off: " .. key .. " hidden")
		elseif not INTERNAL[key] then
			eq(seen[key], 1, "setting " .. key)
		end
	end
	for key in pairs(seen) do
		assert(key:match("^sound:") or HB.DEFAULTS[key] ~= nil, "unknown setting in the window: " .. key)
	end
end)

test("SetOption checks values and keeps scale finite and in range", function()
	login({}, standardTeam("Haplo"))
	eq(HB.SetOption("teamFrame", "sometimes"), nil, "unknown choice refused")
	eq(HB.db.teamFrame, "auto", "unchanged")
	eq(HB.SetOption("partyScale", "abc"), nil, "text refused")
	eq(HB.SetOption("partyScale", 0 / 0), nil, "NaN refused")
	eq(HB.SetOption("partyScale", math.huge), nil, "infinity refused")
	eq(HB.SetOption("partyScale", 5), 2, "clamped high")
	eq(HB.SetOption("partyScale", 0.1), 0.5, "clamped low")
	eq(HB.SetOption("partyScale", 1.1000001), 1.1, "rounded")
	eq(HB.SetOption("teamShowXP", nil), false, "booleans")
	eq(HB.SetOption("nonsense", true), nil, "unknown key")
	eq(HB.SetOption("sounds", {}), nil, "the sounds table is not a setting")
	SlashCmdList.HAPLOBOX("frame scale nan")
	eq(HB.Option("partyScale"), 1.1, "slash command cannot set NaN")
	eq(HB.layout.partyScale, 1.1, "kept in the layout")
end)

test("turning free-for-all loot back on looks at the group again", function()
	party("Elya", "Nyra")
	W.loot = 3
	login({ autoFFA = false }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, 3, "off: left alone")
	HB.SetOption("autoFFA", true)
	advance(3)
	eq(W.loot, 0, "on: free for all for the team")
end)

test("quick settings open from the gear and the TEAM line, and change the same settings", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local frame = HaploBoxPartyFrame
	frame.gearButton.scripts.OnClick(frame.gearButton)
	local quick = HB.Test.QuickSettingsFrame()
	assert(quick and quick:IsShown(), "opened from the gear")
	local xp = quick.controls.teamShowXP
	eq(xp.checked, true, "shows the current value")
	xp:SetChecked(false)
	xp.scripts.OnClick(xp)
	eq(HB.db.teamShowXP, false, "saved through the shared setter")
	frame.gearButton.scripts.OnClick(frame.gearButton)
	eq(quick:IsShown(), false, "the same gear closes it")
	frame.footer.scripts.OnMouseUp(frame.footer, "LeftButton")
	eq(quick:IsShown(), false, "left click on TEAM does nothing")
	frame.footer.scripts.OnMouseUp(frame.footer, "RightButton")
	eq(quick:IsShown(), true, "right click on TEAM opens it")
	SlashCmdList.HAPLOBOX("frame xp")
	eq(xp.checked, true, "a slash command refreshes the open popup")
	quick.full.scripts.OnClick(quick.full)
	eq(quick:IsShown(), false, "Open full settings closes the popup")
end)

test("the strip above the frame keeps Send team and the gear, and moves nothing", function()
	party("Elya", "Nyra")
	login({ teamShowGold = false, teamShowBags = false }, standardTeam("Haplo"))
	local frame = HaploBoxPartyFrame
	eq(frame.handle.shown ~= false, true, "strip shown")
	eq(frame.sendButton.shown ~= false, true, "Send team")
	assert(frame.gearButton, "gear")
	eq(frame.handle.scripts and frame.handle.scripts.OnDragStart, nil, "the strip does not drag")
	eq(frame.footer.scripts.OnDragStart, nil, "nor the TEAM line")
	eq(frame.footer.shown, false, "TEAM line hidden without gold and bags")
	eq(HB.db.teamLocked, nil, "no lock setting")
end)

test("a team frame change in combat waits for the end of combat", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.combat = true
	HB.ToggleQuickSettings()
	local colors = HB.Test.QuickSettingsFrame().controls.teamClassColors
	colors:SetChecked(false)
	colors.scripts.OnClick(colors)
	eq(HB.db.teamClassColors, false, "saved")
	assert(HB.Test.QuickSettingsFrame().deferred.text:find("after combat"), "popup says it waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.Test.QuickSettingsFrame().deferred.text, "", "the open popup drops the combat note")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	assert(HB.Test.QuickSettingsFrame().deferred.text:find("after combat"), "and shows it again in combat")
end)

-- one test per module: each login builds the window once, as in the game
for _, m in ipairs(HB.modules) do
	local id = m.id
	test("module " .. id .. " switched off takes its settings out of the window; the others stay", function()
		-- every other module on, those off by default too
		local mods = {}
		for _, other in ipairs(HB.modules) do mods[other.id] = other.id ~= id end
		login({ modules = mods }, standardTeam("Haplo"))
		for _, items in pairs(HB.GetModule(id).options or {}) do
			for _, it in ipairs(items) do eq(HB.Test.FindSetting(it[1]), nil, it[1] .. " hidden") end
		end
		for _, other in ipairs(HB.modules) do
			if other.id ~= id then
				for _, items in pairs(other.options or {}) do
					for _, it in ipairs(items) do assert(HB.Test.FindSetting(it[1]), it[1] .. " still shown") end
				end
			end
		end
	end)
end

test("the Modules section switches a module for the next load only", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("modules")
	local cb = HB.Test.SettingControls["module:loot"][1]
	eq(cb:GetChecked(), true, "shows the module on")
	cb:SetChecked(false)
	cb.scripts.OnClick(cb)
	eq(HB.db.modules.loot, false, "saved off")
	eq(HB.GetModule("loot").enabled, true, "still running until /reload")
	assert(printedMatching("after |cffffff00/reload") > 0, "says when")
	reloadUI(0)
	eq(HB.GetModule("loot").enabled, false, "off after the reload")
	eq(HB.Test.FindSetting("autoFFA"), nil, "its setting is gone")
	HB.OpenOptions("modules")
	local nodes = HB.Test.SettingControls["module:nodes"][1]
	nodes:SetChecked(true)
	nodes.scripts.OnClick(nodes)
	eq(HB.IsModuleOn("nodes"), true, "a module off by default can be switched on")
end)

test("quick settings with the team frame switched off say so", function()
	login({ modules = { teamframe = false } }, standardTeam("Haplo"))
	HB.ToggleQuickSettings()
	eq(HB.Test.QuickSettingsFrame(), nil, "no popup")
	assert(printedMatching("team frame is switched off") > 0, "says why")
end)

test("a module with settings for a section that does not exist is reported", function()
	HB.NewModule("probe", { options = { nowhere = { { "probeX", "toggle", "x" } } } })
	login({}, standardTeam("Haplo"))
	assert(tostring(W.reported[1]):find("module probe: no settings section nowhere"), "reported at load: " .. tostring(W.reported[1]))
	W.reported = {}
	eq(HB.Test.FindSetting("probeX"), nil, "not added")
	local ok, err = pcall(HB.CreateOptions)
	assert(not ok and tostring(err):find("module probe: no settings section nowhere"), "the error names module and section: " .. tostring(err))
end)
