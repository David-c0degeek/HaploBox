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
	assert(ids:find("^team,profiles,look,group,sounds,modules,advanced,"), "order: " .. ids)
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
	for i = 1, 30 do HB.NewModule("probe" .. i, { title = "Probe " .. i }) end
	login({}, standardTeam("Haplo"))
	HB.OpenOptions()
	local rows, n = HB.Test.SettingsSideRows(), 0
	for _ in pairs(rows) do n = n + 1 end
	eq(n, #HB.Test.SettingPages(), "one row per page")
	assert(rows.probe30, "the last part")
	for id, row in pairs(rows) do eq(row.label.wordWrap, false, id .. ": one line, long names do not overlap the next row") end
	assert(HB.Test.SettingsWindow().sideList:GetHeight() >= n * 20, "the list is as tall as its rows")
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
