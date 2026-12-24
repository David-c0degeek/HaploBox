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
	assert(offset > 0 and offset <= body.targets.questPinWorldMap.top, "scrolled to the map switch")
	eq(HB.db.questPinWorldMap, false, "map still off")
	eq(HB.db.questPinMinimap, true, "minimap still on")
end)

test("search lists the settings named by the query ahead of those that only mention it, each in page order", function()
	login({}, standardTeam("Haplo"))
	local index = {}
	for i, p in ipairs(HB.Test.SettingPages()) do index[p.id] = i end
	local hits = HB.Test.SearchSettings("leader")
	local named, mentioned, lastPage = 0, 0, 0
	for _, hit in ipairs(hits) do
		local inLabel = hit.item[3]:lower():find("leader", 1, true) ~= nil
		if inLabel then
			eq(mentioned, 0, "a setting named by the query comes before every one that only mentions it: " .. hit.item[3])
			named = named + 1
		else
			if mentioned == 0 then lastPage = 0 end
			mentioned = mentioned + 1
		end
		assert(index[hit.page.id] >= lastPage, "page order kept within each kind: " .. hit.item[3])
		lastPage = index[hit.page.id]
	end
	assert(named > 0 and mentioned > 0, "both kinds found: " .. named .. ", " .. mentioned)
end)

-- the height of the settings page's view (the window less its head, foot and margins)
local VIEW = 464

local function openResult(query)
	HB.Test.ShowSettingsSearch(query)
	local hit = HB.Test.SettingsResults().rows[1]
	hit.scripts.OnClick(hit)
	return HB.Test.SettingsPane(), HB.Test.SettingsPane():GetParent():GetVerticalScroll()
end

-- the mark lies over the rows of key, and the view holds them
local function marked(pane, key, offset, what)
	local t, m = pane.targets[key], pane.mark
	assert(t, what .. ": the page knows where " .. key .. " is")
	assert(m and m:IsShown() and m.bar:IsShown(), what .. ": marked")
	eq(m.point[3] .. " " .. m.height, -t.top .. " " .. t.height, what .. ": the mark's top and height")
	eq(offset, math.min(t.top, math.max(0, pane:GetHeight() - VIEW)), what .. ": scrolled to it, or as far as the page goes")
	assert(offset <= 30 + t.top and 30 + t.top + t.height <= offset + VIEW, what .. ": in view")
end

test("a search result's rows are marked without the mouse, the mark moves, and other ways in clear it", function()
	login({ questPinMinimap = true, questPinWorldMap = false }, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local pane, offset = openResult("Also on the world map")
	marked(pane, "questPinWorldMap", offset, "a switch")
	eq(pane.targets.questPinWorldMap.height, 26, "one row high")
	eq(HB.db.questPinWorldMap, false, "the switch itself untouched")
	local mark = pane.mark

	-- the last result of a broad search on the same page, then the first again: one mark, moved
	local last, first
	for i, hit in ipairs(HB.Test.SearchSettings("e")) do
		if hit.page.id == "questpins" then first = first or i last = i end
	end
	local function open(i)
		HB.Test.ShowSettingsSearch("e")
		local row = HB.Test.SettingsResults().rows[i]
		row.scripts.OnClick(row)
		return HB.Test.SettingsPane(), HB.Test.SettingsPane():GetParent():GetVerticalScroll(), row.key
	end
	local p2, o2, k2 = open(last)
	eq(p2 == pane and p2.mark == mark, true, "the same page, the same mark")
	marked(p2, k2, o2, "the page's last setting")
	local _, o3, k3 = open(first)
	marked(pane, k3, o3, "the page's first setting")
	assert(k2 ~= k3 and pane.targets[k2].top ~= pane.targets[k3].top, "the mark moved")

	HB.Test.ShowSettingsSearch("map")
	HB.Test.ShowSettingsSearch("")
	eq(HB.Test.SettingsPage(), "questpins", "search cleared: the page again")
	eq(mark:IsShown() or mark.bar:IsShown(), false, "without a mark")
	open(first)
	local side = HB.Test.SettingsSideRows().questpins
	side.scripts.OnClick(side)
	eq(mark:IsShown(), false, "opened from the sidebar: no mark")
	open(first)
	HB.OpenOptions("questpins")
	eq(mark:IsShown(), false, "opened again: no mark")
end)

test("another accent colours the mark too, as it colours the open page's row", function()
	W.class = "MAGE"
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local pane = openResult("Accent colour")
	local r, g, b = HB.Style.Color("accent")
	assert(sameColor(pane.mark.color, r, g, b) and sameColor(pane.mark.bar.color, r, g, b), "marked in the accent")
	HB.SetOption("styleAccent", "class")   -- what the row's own control does on a pick
	local r2, g2, b2 = HB.Style.Color("accent")
	eq(sameColor({ r, g, b }, r2, g2, b2), false, "another accent")
	assert(pane.mark:IsShown(), "the row is still marked")
	assert(sameColor(pane.mark.color, r2, g2, b2), "the mark's fill in the new accent")
	assert(sameColor(pane.mark.bar.color, r2, g2, b2), "and its bar")
	eq(pane.mark.color[4], 0.12, "as a wash")
	local side = HB.Test.SettingsSideRows().look
	assert(sameColor(side.bar.color, r2, g2, b2) and sameColor(side.bg.color, r2, g2, b2), "the open page's row in the new accent")
	W.class = nil
end)

test("a result on a long page that cannot scroll further still shows which rows it means", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local found
	for i, hit in ipairs(HB.Test.SearchSettings("e")) do
		HB.Test.ShowSettingsSearch("e")
		local row = HB.Test.SettingsResults().rows[i]
		row.scripts.OnClick(row)
		local pane, offset = HB.Test.SettingsPane(), HB.Test.SettingsPane():GetParent():GetVerticalScroll()
		local t = pane.targets[hit.item[1]]
		if t and offset > 0 and t.top > offset then
			marked(pane, hit.item[1], offset, hit.item[3])
			found = true
			break
		end
	end
	eq(found, true, "a page longer than the view with a setting near its end")
end)

test("search reaches the team, profile and sound rows it names, and presses nothing", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local leader, profiles = HB.Leader(), #HB.Profiles.List()
	local pane, offset = openResult("Make this character the leader")
	eq(HB.Test.SettingsPage(), "team", "the team page")
	marked(pane, "team:makeleader", offset, "the leader button")
	eq(HB.Leader(), leader, "not pressed")
	pane, offset = openResult("My role: tank")
	marked(pane, "team:role", offset, "the role buttons")
	pane, offset = openResult("Leader and team")
	marked(pane, "team:leader", offset, "the leader and team lines")

	for label, key in pairs({ ["Export or import a profile string"] = "profile:string", ["Profile in use on this character"] = "profile:pick",
		["Profile by role"] = "profile:roles", ["Main view or Follower view"] = "profile:view", ["New, rename, delete"] = "profile:manage" }) do
		pane, offset = openResult(label)
		eq(HB.Test.SettingsPage(), "profiles", label)
		marked(pane, key, offset, label)
	end
	assert(pane.targets["profile:string"].top > pane.targets["profile:manage"].top, "the string is below the profile's buttons")
	eq(#HB.Profiles.List(), profiles, "no profile made")
	eq(HB.Test.SettingControls["profile:string"][1]:GetText() or "", "", "nothing exported")

	pane, offset = openResult("Quest share failed")
	eq(HB.Test.SettingsPage(), "sounds", "the sounds page")
	marked(pane, "sound:shareError", offset, "a sound's row")
end)

test("opening every result of a broad search changes no setting", function()
	login({}, standardTeam("Haplo"))
	local function scalars(t, into, prefix)
		for k, v in pairs(t) do
			if type(v) ~= "table" then into[prefix .. tostring(k)] = v end
		end
		return into
	end
	local function saved() return scalars(HB.db.sounds, scalars(HB.db, {}, ""), "sounds.") end
	local before, leader, profiles = saved(), HB.Leader(), #HB.Profiles.List()
	HB.OpenOptions("look")
	local hits = HB.Test.SearchSettings("e")
	for i = 1, #hits do
		HB.Test.ShowSettingsSearch("e")
		local row = HB.Test.SettingsResults().rows[i]
		row.scripts.OnEnter(row)
		row.scripts.OnClick(row)
		eq(HB.Test.SettingsPage(), hits[i].page.id, "opened: " .. hits[i].item[3])
	end
	local after = saved()
	for k, v in pairs(before) do eq(after[k], v, "unchanged: " .. k) end
	for k in pairs(after) do assert(before[k] ~= nil, "nothing new saved: " .. k) end
	eq(HB.Leader() .. " " .. #HB.Profiles.List(), leader .. " " .. profiles, "leader and profiles as they were")
end)

test("a result row clicked under the pointer is not highlighted when the list returns", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("free-for-all")
	local row = HB.Test.SettingsResults().rows[1]
	row.scripts.OnEnter(row)
	eq(row.hl.color[4] > 0, true, "highlighted under the pointer")
	row.scripts.OnClick(row)
	-- the list hides with the pointer still on the row; the game's hide runs the row's OnHide
	row.scripts.OnHide(row)
	HB.Test.ShowSettingsSearch("e")
	eq(row:IsShown() and row.hl.color[4], 0, "the reused row is clear")
end)

test("a search with no match says so, shows no row and no page; clearing it returns to the page unmarked", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	HB.Test.ShowSettingsSearch("free-for-all")
	local row = HB.Test.SettingsResults().rows[1]
	row.scripts.OnClick(row)
	local pane = HB.Test.SettingsPane()
	assert(pane.mark:IsShown(), "a result's rows marked")
	local page = HB.Test.SettingsPage()
	HB.Test.ShowSettingsSearch("zzz no such thing")
	local results = HB.Test.SettingsResults()
	eq(results.head.text, "Nothing found", "says so")
	for i, r in ipairs(results.rows) do eq(r:IsShown(), false, "no row " .. i) end
	eq(HB.Test.SettingsPage(), nil, "no page")
	eq(pane:IsShown(), false, "the page is hidden")
	HB.Test.ShowSettingsSearch("")
	eq(HB.Test.SettingsPage(), page, "cleared: the last page again")
	eq(results:IsShown(), false, "the list is gone")
	eq(pane.mark:IsShown(), false, "and nothing is marked")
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
