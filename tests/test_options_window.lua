-- The settings window: core pages, one page per part, search, the old section names
-- and the Blizzard Settings button.

local function pageIds()
	local ids = {}
	for _, p in ipairs(HB.Test.SettingPages()) do ids[#ids + 1] = p.id end
	return table.concat(ids, ",")
end

test("pages: the core's pages first, then one per part by title", function()
	login({}, standardTeam("Haplo"))
	local ids = pageIds()
	assert(ids:find("^team,profiles,look,buffwatch,group,sounds,modules,advanced,"), "order: " .. ids)
	local last
	for _, p in ipairs(HB.Test.SettingPages()) do
		if p.module then
			local t = p.title:lower()
			assert(not last or last <= t, "alphabetical: " .. tostring(last) .. " before " .. t)
			last = t
		end
	end
	assert(last, "part pages")
end)

test("the parts list shows the switches by title", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("modules")
	local rows = {}
	for _, m in ipairs(HB.modules) do
		local row = HB.Test.SettingControls["module:" .. m.id][1]:GetParent()
		rows[#rows + 1] = { t = (m.title or m.id):lower(), y = row.point[3] }
	end
	table.sort(rows, function(a, b) return a.y > b.y end)
	for i = 2, #rows do assert(rows[i - 1].t <= rows[i].t, rows[i - 1].t .. " above " .. rows[i].t) end
end)

test("a part with settings in several sections shows them in section order", function()
	login({}, standardTeam("Haplo"))
	for _, p in ipairs(HB.Test.SettingPages()) do
		if p.id == "teamframe" then
			eq(p.groups[1].sec.id, "frame", "team frame settings first")
			eq(p.groups[2].sec.id, "advanced", "then the advanced one")
		end
	end
end)

test("every page opens without errors and a part's page holds its switch and its settings", function()
	login({ debug = true }, standardTeam("Haplo"))
	for _, p in ipairs(HB.Test.SettingPages()) do
		HB.OpenOptions(p.id)
		-- "nodes" is also the old Gathering section name: while that part is off it
		-- opens the parts list
		local want = (p.id == "nodes" and not HB.GetModule("nodes").enabled) and "modules" or p.id
		eq(HB.Test.SettingsPage(), want, "opened " .. p.id)
	end
	HB.OpenOptions("loot")
	local box = HB.Test.SettingControls.autoFFA[1]
	box:SetChecked(false)
	box.scripts.OnClick(box)
	eq(HB.db.autoFFA, false, "a setting on a part's page saves")
	local switch = HB.Test.SettingControls["module:loot"][1]
	switch:SetChecked(false)
	switch.scripts.OnClick(switch)
	eq(HB.db.modules.loot, false, "the part's switch saves for the next load")
	eq(printedMatching("%.lua:%d+:"), 0, "no errors")
end)

test("a part that is off shows its switch and a note, no settings", function()
	login({ modules = { loot = false } }, standardTeam("Haplo"))
	HB.OpenOptions("loot")
	eq(HB.Test.SettingsPage(), "loot", "its page opens")
	eq(HB.Test.SettingControls.autoFFA, nil, "no settings")
	assert(HB.Test.SettingControls["module:loot"], "its switch")
end)

test("old section names and the quick settings button open the page that holds those settings", function()
	party("Elya", "Nyra")
	login({ teamFrame = "show" }, standardTeam("Haplo"))
	SlashCmdList.HAPLOBOX("options frame")
	eq(HB.Test.SettingsPage(), "teamframe", "/hb options frame")
	SlashCmdList.HAPLOBOX("options follow")
	eq(HB.Test.SettingsPage(), "alerts", "follow & alerts")
	SlashCmdList.HAPLOBOX("options nodes")
	eq(HB.Test.SettingsPage(), "modules", "gathering is off: the parts list")
	SlashCmdList.HAPLOBOX("options group")
	eq(HB.Test.SettingsPage(), "group", "core page by id")
	SlashCmdList.HAPLOBOX("options nonsense")
	eq(HB.Test.SettingsPage(), "group", "unknown: the last page")
	HB.Test.SettingsWindow():Hide()
	HB.ToggleQuickSettings()
	local quick = HB.Test.QuickSettingsFrame()
	quick.full.scripts.OnClick(quick.full)
	eq(HB.Test.SettingsPage(), "teamframe", "quick settings: all team frame settings")
	assert(HB.Test.SettingsWindow():IsShown(), "window shown")
end)

test("search finds settings by label, help text and page, and a result opens its page", function()
	login({}, standardTeam("Haplo"))
	local function keys(q)
		local t = {}
		for _, hit in ipairs(HB.Test.SearchSettings(q)) do t[#t + 1] = hit.item[1] end
		return table.concat(t, ",")
	end
	assert(keys("free-for-all"):find("autoFFA"), "label")
	assert(keys("SHOTS LEFT"):find("ammoLow"), "help text, any case")
	local w = keys("whispers")
	assert(w:find("forwardWhispers") and w:find("relayReplies"), "page title: " .. w)
	eq(keys("zzz no such thing"), "", "nothing")
	assert(keys("make this character"):find("team:"), "the Team & roles page")
	assert(keys("tooltip look"):find("module:tooltips"), "a part by its name")
	local many = HB.Test.SearchSettings("e")
	assert(#many > 20, "a broad search: " .. #many)
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("free-for-all")
	eq(HB.Test.SettingsPage(), nil, "results shown")
	HB.Test.ShowSettingsSearch("e")
	local rows = HB.Test.SettingsResults().rows
	local last = rows[#many]
	assert(last and last:IsShown(), "every result has a row, the last one too")
	last.scripts.OnClick(last)
	eq(HB.Test.SettingsPage(), many[#many].page.id, "clicking a result opens its page")
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("tooltip look")
	HB.Test.SettingsResults().rows[1].scripts.OnClick(HB.Test.SettingsResults().rows[1])
	eq(HB.Test.SettingsPage(), "tooltips", "a part found by name opens its page")
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("x")
	HB.Test.ShowSettingsSearch("")
	eq(HB.Test.SettingsPage(), "look", "empty search: back to the last page")
end)

test("a long list of parts scrolls in the sidebar, every part has a row", function()
	for i = 1, 30 do HB.NewModule("probe" .. i, { home = "advanced", title = "Probe " .. i }) end
	login({}, standardTeam("Haplo"))
	HB.OpenOptions()
	local rows, n = HB.Test.SettingsSideRows(), 0
	for _ in pairs(rows) do n = n + 1 end
	eq(n, #HB.Test.SettingPages(), "one row per page")
	assert(rows.probe30, "the last part")
	for id, row in pairs(rows) do eq(row.label.wordWrap, false, id .. ": one line, long names do not overlap the next row") end
	eq(rows.probe30:IsShown(), false, "other categories start collapsed")
	rows.advanced.category.scripts.OnClick()
	local count = 0
	for _, row in pairs(rows) do if row:IsShown() then count = count + 1 end end
	assert(count >= 31 and count < n, "all advanced rows and no other categories")
	assert(HB.Test.SettingsWindow().sideList:GetHeight() >= count * 20, "expanded rows fit the scroll child")
	HB.OpenOptions("probe30")
	eq(HB.Test.SettingsPage(), "probe30", "and opens")
end)

test("the entry under Esc > Options opens the window", function()
	login({}, standardTeam("Haplo"))
	eq(HB.Test.SettingsWindow(), nil, "built on first use")
	HaploBoxOptions.open.scripts.OnClick(HaploBoxOptions.open)
	assert(HB.Test.SettingsWindow() and HB.Test.SettingsWindow():IsShown(), "opened")
	eq(HB.Test.SettingsPage(), "team", "first page")
end)

test("the entry under Esc > Options closes the game's settings, and in combat leaves them open", function()
	login({}, standardTeam("Haplo"))
	SettingsPanel = CreateFrame("Frame")
	SettingsPanel:Show()
	W.panelRefused = 0
	HaploBoxOptions.open.scripts.OnClick(HaploBoxOptions.open)
	eq(SettingsPanel:IsShown(), false, "closed out of combat")
	HB.Test.SettingsWindow():Hide()
	SettingsPanel:Show()
	W.combat = true
	HaploBoxOptions.open.scripts.OnClick(HaploBoxOptions.open)
	eq(W.panelRefused, 0, "no hide the game would refuse")
	assert(HB.Test.SettingsWindow():IsShown(), "HaploBox's window still opens")
	W.combat, SettingsPanel, W.panelRefused = false, nil, nil
end)

test("a text setting saves once when it loses focus and keeps its own focus painting", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("teamframe")
	local eb
	local list = HB.Test.SettingControls.teamHotNames or {}
	eb = list[#list]
	assert(eb and eb.hooks and eb.hooks.OnEditFocusLost, "the text box")
	-- the game runs a frame's script, then its hooks
	local function run(k)
		if eb.scripts and eb.scripts[k] then eb.scripts[k](eb) end
		for _, fn in ipairs(eb.hooks[k] or {}) do fn(eb) end
	end
	local saves, set = 0, HB.SetOption
	HB.SetOption = function(...) saves = saves + 1 return set(...) end
	run("OnEditFocusGained")
	eq(eb.focused, true, "painted as focused")
	eb:SetText("Renew")
	run("OnEnterPressed")
	run("OnEditFocusLost")   -- what ClearFocus makes the game do
	eq(saves, 1, "saved once")
	eq(eb.focused, false, "painted as not focused")
	HB.SetOption = set
end)

test("navigation groups settings by task and reveals disabled parts and search hits", function()
	login({ modules = { skins = false } }, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local rows = HB.Test.SettingsSideRows()
	eq(rows.skins.category, rows.look.category, "skins under appearance")
	eq(rows.skins:IsShown(), true, "off but discoverable")
	eq(rows.teamframe:IsShown(), false, "other groups collapsed")
	HB.Test.ShowSettingsSearch("Mini Heal red edge")
	eq(HB.Test.SettingsResults().rows[1].key, "teamMiniAggro", "search uses the section heading")
	for _, row in ipairs(HB.Test.SettingsResults().rows) do
		if row.pageId == "teamframe" then row.scripts.OnClick(row) break end
	end
	eq(HB.Test.SettingsPage(), "teamframe", "search opens the page")
	eq(rows.teamframe:IsShown(), true, "search expands the right group")
	eq(rows.teamframe.category, rows.team.category, "team settings together")
	eq(rows.skins:IsShown(), false, "previous group collapsed")
end)

test("a switch without a home is reported when options are registered", function()
	login({}, standardTeam("Haplo"))
	HB.NewModule("unplaced", { title = "Unplaced" })
	local ok, err = pcall(HB.CreateOptions)
	assert(not ok and tostring(err):find("module unplaced: no settings category"), tostring(err))
end)

test("a category click during search reveals its pages even for the previous category", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("teamframe")
	local rows = HB.Test.SettingsSideRows()
	HB.Test.ShowSettingsSearch("aggro")
	rows.team.category.scripts.OnClick()
	eq(rows.teamframe:IsShown(), true, "still expanded")
	eq(HB.Test.SettingsResults():IsShown(), false, "left search")
	eq(HB.Test.SettingsPage(), "teamframe", "returned to the last page in that category")
end)

test("sidebar labels distinguish the category from the page and keep long titles searchable", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("team")
	local rows = HB.Test.SettingsSideRows()
	eq(rows.team.label.text, "Leader & roles", "distinct from Team & roles")
	eq(rows.profiles.label.text, "Manage profiles", "distinct from Profiles")
	eq(rows.lead.label.text, "Lead & follow", "short label")
	eq(rows.loadout.label.text, "Bars, keys & macros", "short label")
	assert(#HB.Test.SearchSettings("Leader handover") > 0, "full name")
	assert(#HB.Test.SearchSettings("Lead & follow") > 0, "short name")
end)

test("streamer mode lists both bindings and updates the assigned keys", function()
	login({ modules = { streamer = true } }, standardTeam("Haplo"))
	W.bindings = { HAPLOBOX_STREAMER = { "ALT-A", "ALT-B" } }
	HB.OpenOptions("streamer")
	local rows = HB.Test.SettingsSideRows()
	eq(HB.Test.StreamerBindings.HAPLOBOX_STREAMER.text, "ALT-A / ALT-B", "both local keys")
	eq(HB.Test.StreamerBindings.HAPLOBOX_STREAMER_TEAM.text, "Unbound", "team key")
	W.bindings.HAPLOBOX_STREAMER_TEAM = { "ALT-C" }
	HB.RefreshSettingsViews()
	eq(HB.Test.StreamerBindings.HAPLOBOX_STREAMER_TEAM.text, "ALT-C", "team binding refreshed")
	eq(rows.advanced.label.text, "General", "distinct from the category")
	assert(#HB.Test.SearchSettings("Keybindings") > 0, "binding directions searchable")
end)

test("search opens the world map switch without changing either map", function()
	login({ questPinMinimap = true, questPinWorldMap = false }, standardTeam("Haplo"))
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("Also on the world map")
	local hit = HB.Test.SettingsResults().rows[1]
	hit.scripts.OnClick(hit)
	eq(HB.Test.SettingsPage(), "questpins", "quest pin settings")
	local body = HB.Test.SettingControls.questPinWorldMap[1]:GetParent():GetParent()
	local scroll = body:GetParent():GetParent()
	local offset = scroll:GetVerticalScroll()
	assert(offset > 0 and offset <= body.offsets.questPinWorldMap, "scrolled to the map switch")
	eq(HB.db.questPinWorldMap, false, "map still off")
	eq(HB.db.questPinMinimap, true, "minimap still on")
end)

test("a part's own page: shown with its settings while the part runs, a note while it is off", function()
	login({}, standardTeam("Haplo"))
	local page
	for _, p in ipairs(HB.Test.SettingPages()) do if p.id == "buffwatch" then page = p end end
	eq(page.owner.id, "teamframe", "the team frame's")
	eq(page.items[1][1], "teamBuffOverview", "its settings")
	for _, p in ipairs(HB.Test.SettingPages()) do
		if p.id == "teamframe" then
			for _, g in ipairs(p.groups) do eq(g.sec.id ~= "buffwatch", true, "not on the team frame's page too") end
		end
	end
	login({ modules = { teamframe = false } }, standardTeam("Haplo"))
	for _, p in ipairs(HB.Test.SettingPages()) do if p.id == "buffwatch" then page = p end end
	eq(page.items, nil, "the part off: no settings")
end)
