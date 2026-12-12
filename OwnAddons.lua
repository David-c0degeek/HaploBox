-- The add-on list as a HaploBox window (part: Own windows), built after the game's list
-- (Blizzard_AddOnList): the character choice, search, the tree of categories and groups,
-- each add-on's box (on, on for some characters, off), state, load and reload marks, its
-- menu and tooltip, Enable all, Disable all, loading out-of-date add-ons, the CPU line, and
-- Okay (Reload UI after a change) or Cancel.
-- Changes go to the game at once (C_AddOns gives the real states, dependency reasons too)
-- and are kept in a log until Okay saves them or any other close resets them. The game's own
-- list resets the same pending changes when it hides: after a redirect closed it while ours
-- is open, the log is played again. Choosing the game's list (Shift, the Game window button,
-- the game's list in combat) closes ours as a Cancel, so the game's list starts from the
-- saved state.
local HB = HaploBox
local S = HB.Style

local W, H, ROW = 600, 520, 22
local QUESTION = [[Interface\ICONS\INV_Misc_QuestionMark]]

local character          -- nil: all characters, else the player's GUID (the game's default in game)
local me                 -- the player's GUID: what loads after a reload, whatever the list shows
local startStatus, outOfDateAtStart, startOutOfDate = {}, {}, false
local log = {}           -- { fn, args } since the last save or reset
local committing = false
local blocked = {}       -- add-on name -> blocked actions seen this session
local win

-- blizzard: own-addons
local A = C_AddOns

local function count() return A.GetNumAddOns() or 0 end
local function enabledFor(i, char) return (A.GetAddOnEnableState(i, char) or 0) > Enum.AddOnEnableState.None end  -- blizzard: own-addons
local function reasonOf(i) return select(5, A.GetAddOnInfo(i)) end

local function hasOutOfDate()
	for i = 1, count() do
		local _, _, _, loadable, reason = A.GetAddOnInfo(i)
		if enabledFor(i, me) and not loadable and reason == "INTERFACE_VERSION" then return true end
	end
	return false
end

-- an add-on whose state for this character differs from its state at login, as the
-- game's rule has it
local function changedFor(i)
	local reason = reasonOf(i)
	return (enabledFor(i, me) ~= startStatus[i] and reason ~= "DEP_DISABLED")
		or (reason ~= "INTERFACE_VERSION" and outOfDateAtStart[i]) or (reason == "INTERFACE_VERSION" and not outOfDateAtStart[i])
end

-- the game's rule (AddonList_HasAnyChanged): anything that needs a reload
local function anyChanged()
	local check = A.IsAddonVersionCheckEnabled()
	if (startOutOfDate and not check) or (not startOutOfDate and check and hasOutOfDate()) then return true end
	for i = 1, count() do
		if changedFor(i) then return true end
	end
	return false
end

-- load on demand, every dependency already loaded
local function loadOnDemand(i)
	if not A.IsAddOnLoadOnDemand(i) then return false end
	for _, dep in ipairs({ A.GetAddOnDependencies(i) }) do
		if not A.IsAddOnLoaded(dep) then return false end
	end
	return true
end

local refresh

-- a change for the chosen character, logged until a save or reset
local function change(fn, ...)
	log[#log + 1] = { fn = fn, args = { n = select("#", ...), ... } }
	fn(...)
	refresh()
end

local function setEnabled(i, enabled)
	if enabled == nil then enabled = A.IsAddOnDefaultEnabled(i) end
	change(enabled and A.EnableAddOn or A.DisableAddOn, i, character)
end

-- the tree: categories (Category metadata; the game's own add-ons under "Uncategorized"),
-- each add-on under its group's parent (Group metadata), sorted as the game sorts it
local function nodes(filter)
	local top, categories, groups, pending = {}, {}, {}, {}
	for i = 1, count() do
		local name, title = A.GetAddOnName(i), A.GetAddOnTitle(i) or A.GetAddOnName(i)
		local group = A.GetAddOnMetadata(i, "Group") or name
		local category = A.GetAddOnMetadata(i, "Category")
		local hit = filter == "" or title:lower():find(filter, 1, true) or group:lower():find(filter, 1, true)
			or (category and category:lower():find(filter, 1, true))
		if hit then
			local node = { key = "a" .. i, index = i, children = {} }
			if groups[group] then
				table.insert(groups[group].children, node)
			elseif name == group then
				if not category and A.GetAddOnSecurity(i) == "SECURE" then category = "Uncategorized" end
				if category then
					local c = categories[category]
					if not c then
						c = { key = category, category = category, collapsible = true, children = {} }
						categories[category] = c
						top[#top + 1] = c
					end
					table.insert(c.children, node)
				else
					top[#top + 1] = node
				end
				groups[group] = node
				for _, child in ipairs(pending[group] or {}) do table.insert(node.children, child) end
				pending[group] = nil
			else
				pending[group] = pending[group] or {}
				table.insert(pending[group], node)
			end
		end
	end
	for _, children in pairs(pending) do   -- a group without its parent: shown anyway
		for _, child in ipairs(children) do top[#top + 1] = child end
	end
	table.sort(top, function(a, b)
		if a.category and b.category then return a.category:lower() < b.category:lower() end
		if a.index and b.index then return a.index < b.index end
		return a.category ~= nil
	end)
	return top
end

-- blizzard: own-addons
local function iconOf(i)
	local texture, atlas = A.GetAddOnMetadata(i, "IconTexture"), A.GetAddOnMetadata(i, "IconAtlas")
	if atlas and not texture then return CreateAtlasMarkup(atlas, 16, 16) end
	return CreateSimpleTextureMarkup(texture or QUESTION, 16, 16)
end

-- blizzard: own-addons
local function warned(name)
	if (blocked[name] or 0) > 0 then return true end
	return AddOnPerformance ~= nil and AddOnPerformance:AddOnHasPerformanceWarning(name) == true
end

local function paintBox(box, state)
	local r, g, b = S.Color("accent")
	box.fill:SetShown(state ~= Enum.AddOnEnableState.None)
	box.fill:SetColorTexture(r, g, b, state == Enum.AddOnEnableState.All and 1 or 0.4)
end

-- blizzard: own-addons
local function fillAddon(row, i)
	local name, title = A.GetAddOnName(i), A.GetAddOnTitle(i)
	local loadable, reason = A.IsAddOnLoadable(i, character)
	local state = A.GetAddOnEnableState(i, character) or 0
	local enabled = state > Enum.AddOnEnableState.None
	paintBox(row.box, state)
	row.box:Show()
	row.arrow:Hide()
	if loadable or (enabled and (reason == "DEP_DEMAND_LOADED" or reason == "DEMAND_LOADED")) then
		row.title:SetTextColor(1, 0.78, 0)
	elseif enabled and reason ~= "DEP_DISABLED" then
		row.title:SetTextColor(1, 0.1, 0.1)
	else
		row.title:SetTextColor(0.5, 0.5, 0.5)
	end
	row.title:SetText(iconOf(i) .. " " .. (title or name) .. (warned(name) and " (!)" or ""))
	local changed = changedFor(i)
	local canLoad = changed and enabledFor(i, me) and loadOnDemand(i)
	row.load:SetShown(canLoad)
	if changed and not canLoad then
		row.status:SetText("reload")
	elseif changed then
		row.status:SetText("")
	else
		row.status:SetText(not loadable and reason and (_G["ADDON_" .. reason] or reason) or "")
	end
end

local function fill(row, node, depth)
	row.indent:SetWidth(4 + depth * 16)
	if node.category then
		row.box:Hide()
		row.load:Hide()
		row.arrow:Show()
		row.arrow:SetText(win.list.collapsed[node.key] and "+" or "-")
		row.title:SetTextColor(S.Color("accent"))
		row.title:SetText(node.category)
		row.status:SetText("")
	else
		fillAddon(row, node.index)
	end
end

-- the add-on and every add-on under it (a category's groups with their members)
local function setAll(node, enabled)
	if node.index then setEnabled(node.index, enabled) end
	for _, child in ipairs(node.children) do setAll(child, enabled) end
end

local function menu(row)
	local node = row.node
	local items = { { title = node.category or A.GetAddOnTitle(node.index) or A.GetAddOnName(node.index) } }
	local function add(text, fn) items[#items + 1] = { text = text, value = true, pick = fn } end
	-- blizzard: own-addons
	if node.index then
		add("Enable with its dependencies", function()
			change(AddOnUtil.SetEnableStateForAddOnAndDependencies, A.GetAddOnName(node.index), character, true)
		end)
	end
	if #node.children > 0 then
		add(node.index and "Enable the group" or "Enable the category", function() setAll(node, true) end)
		add(node.index and "Disable the group" or "Disable the category", function() setAll(node, false) end)
	end
	add(#node.children > 0 and "Reset all to default" or "Reset to default", function() setAll(node, nil) end)
	HB.UI.ShowMenu(row, items, { width = 200 })
end

-- blizzard: own-addons
local function tooltip(row)
	local i = row.node.index
	if not i then return end
	local name = A.GetAddOnName(i)
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if A.GetAddOnSecurity(i) == "BANNED" then
		GameTooltip:SetText("Banned: the game will not load it.")
	else
		GameTooltip:AddDoubleLine(A.GetAddOnTitle(i) or name, A.GetAddOnMetadata(i, "Version") or "")
		local notes = A.GetAddOnNotes(i)
		if notes then GameTooltip:AddLine(notes, 1, 1, 1, true) end
		local deps = { A.GetAddOnDependencies(i) }
		if #deps > 0 then GameTooltip:AddLine("Needs: " .. table.concat(deps, ", "), nil, nil, nil, true) end
	end
	if (blocked[name] or 0) > 0 then GameTooltip:AddLine(("Blocked actions this session: %d"):format(blocked[name])) end
	if A.IsAddOnLoaded(name) and C_AddOnProfiler.IsEnabled() then
		local app = C_AddOnProfiler.GetApplicationMetric(Enum.AddOnProfilerMetric.SessionAverageTime)
		local all = C_AddOnProfiler.GetOverallMetric(Enum.AddOnProfilerMetric.SessionAverageTime)
		local own = C_AddOnProfiler.GetAddOnMetric(name, Enum.AddOnProfilerMetric.SessionAverageTime)
		local base = app - all + own
		if base > 0 then GameTooltip:AddLine(("Average CPU: %.1f%%"):format(own / base * 100), 1, 1, 1) end
		UpdateAddOnMemoryUsage()
		local mem = GetAddOnMemoryUsage(name) or 0
		if mem > 0 then
			GameTooltip:AddLine(mem > 1024 and ("Memory: %.1f MB"):format(mem / 1024) or ("Memory: %.0f KB"):format(mem), 1, 1, 1)
		end
	end
	GameTooltip:Show()
end

-- blizzard: own-addons
local function cpuLine()
	if not C_AddOnProfiler.IsEnabled() then return "" end
	local parts = {}
	for _, m in ipairs({ { "now", "RecentAverageTime" }, { "average", "SessionAverageTime" }, { "peak", "PeakTime" } }) do
		local metric = Enum.AddOnProfilerMetric[m[2]]
		local app = C_AddOnProfiler.GetApplicationMetric(metric)
		if app > 0 then parts[#parts + 1] = ("%s %.1f%%"):format(m[1], C_AddOnProfiler.GetOverallMetric(metric) / app * 100) end
	end
	return #parts > 0 and ("Add-on CPU: " .. table.concat(parts, ", ")) or ""
end

refresh = function()
	if not win then return end
	win.character:SetValue(character and "me" or "all")
	win.list:SetNodes(nodes((win.search:GetText() or ""):lower()))
	win.forceLoad:SetChecked(not A.IsAddonVersionCheckEnabled())
	win.okay:SetText(anyChanged() and "Reload UI" or "Okay")
	win.cpu:SetText(cpuLine())
end

local function makeRow(row)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.indent = CreateFrame("Frame", nil, row)
	row.indent:SetPoint("TOPLEFT")
	row.indent:SetPoint("BOTTOMLEFT")
	row.indent:SetWidth(4)
	row.box = CreateFrame("Frame", nil, row)
	row.box:SetSize(14, 14)
	row.box:SetPoint("LEFT", row.indent, "RIGHT", 0, 0)
	S.Border(row.box, "footer", "unknown")
	row.box.fill = row.box:CreateTexture(nil, "ARTWORK")
	row.box.fill:SetPoint("TOPLEFT", 3, -3)
	row.box.fill:SetPoint("BOTTOMRIGHT", -3, 3)
	row.arrow = S.Text(row, 14)
	row.arrow:SetPoint("LEFT", row.indent, "RIGHT", 2, 0)
	row.title = S.Text(row, 12)
	row.title:SetPoint("LEFT", row.box, "RIGHT", 6, 0)
	row.title:SetPoint("RIGHT", row, "RIGHT", -150, 0)
	row.title:SetJustifyH("LEFT")
	row.status = S.Text(row, 11)
	row.status:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.load = HB.UI.Button(row, "Load", 50, 18)
	row.load:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	-- blizzard: own-addons
	row.load:SetScript("OnClick", function()
		local i = row.node.index
		if not loadOnDemand(i) then return end
		A.LoadAddOn(i)   -- not logged: a load is not a pending change
		if A.IsAddOnLoaded(i) then startStatus[i] = true end
		refresh()
	end)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then menu(self) return end
		if self.node.category then
			win.list:Toggle(self.node.key)
		else
			setEnabled(self.node.index, not enabledFor(self.node.index, character))
		end
	end)
	row:SetScript("OnEnter", tooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function build(w)
	win = w
	w.character = HB.UI.Dropdown(w, 150, { "me", "all" }, { me = "This character", all = "All characters" }, function(v)
		character = v == "me" and me or nil
		refresh()
	end)
	w.character:SetPoint("TOPLEFT", 10, -32)
	w.search = HB.UI.Input(w, 200, "search")
	w.search:SetPoint("LEFT", w.character, "RIGHT", 10, 0)
	w.search:HookScript("OnTextChanged", function() refresh() end)
	-- blizzard: own-addons
	w.list = HB.UI.TreeList(w, { rowHeight = ROW, make = makeRow, fill = fill, collapsed = g_addonCategoriesCollapsed })
	w.list:SetPoint("TOPLEFT", 10, -60)
	w.list:SetPoint("BOTTOMRIGHT", -18, 72)
	w.enableAll = HB.UI.Button(w, "Enable all", 100, 22)
	w.enableAll:SetPoint("BOTTOMLEFT", 10, 38)
	w.enableAll:SetScript("OnClick", function() change(A.EnableAllAddOns, character) end)
	w.disableAll = HB.UI.Button(w, "Disable all", 100, 22)
	w.disableAll:SetPoint("LEFT", w.enableAll, "RIGHT", 6, 0)
	w.disableAll:SetScript("OnClick", function() change(A.DisableAllAddOns, character) end)
	w.forceLoad = HB.UI.Toggle(w)
	w.forceLoad:SetPoint("LEFT", w.disableAll, "RIGHT", 14, 0)
	w.forceLoad:SetScript("OnClick", function(self)
		A.SetAddonVersionCheck(not self:GetChecked())   -- a setting of its own, not a pending change
		refresh()
	end)
	w.forceLoadLabel = S.Text(w, 12)
	w.forceLoadLabel:SetPoint("LEFT", w.forceLoad, "RIGHT", 6, 0)
	w.forceLoadLabel:SetText("Load out-of-date add-ons")
	w.cpu = S.Text(w, 11)
	w.cpu:SetPoint("BOTTOMLEFT", 10, 14)
	w.okay = HB.UI.Button(w, "Okay", 100, 22)
	w.okay:SetPoint("BOTTOMRIGHT", -10, 10)
	-- blizzard: own-addons
	w.okay:SetScript("OnClick", function()
		local reload = anyChanged()
		committing = true
		A.SaveAddOns()
		log = {}
		w:Hide()
		committing = false
		if reload then ReloadUI() end
	end)
	w.cancel = HB.UI.Button(w, "Cancel", 100, 22)
	w.cancel:SetPoint("RIGHT", w.okay, "LEFT", -6, 0)
	w.cancel:SetScript("OnClick", function() w:Hide() end)
	-- every close but Okay is a Cancel: the pending changes go
	w:HookScript("OnHide", function()
		if committing then return end
		A.ResetAddOns()
		log = {}
	end)
end

-- blizzard: own-addons
local function start(part)
	me = UnitGUID("player")
	character = me
	for i = 1, count() do
		startStatus[i] = enabledFor(i, me)
		outOfDateAtStart[i] = reasonOf(i) == "INTERFACE_VERSION"
	end
	startOutOfDate = A.IsAddonVersionCheckEnabled() and hasOutOfDate()
	part:RegisterEvent("ADDON_ACTION_BLOCKED", function(addon)
		if addon then blocked[addon] = (blocked[addon] or 0) + 1 end
	end)
end

-- the game's list closed by a redirect reset our pending changes: the same calls again
local function replay()
	for _, entry in ipairs(log) do entry.fn(unpack(entry.args, 1, entry.args.n)) end
	refresh()
end

-- blizzard: own-addons
HB.OwnWindows.Register({
	id = "addons", kind = "panel", settings = { "owAddons" }, frame = "AddonList",
	title = "Add-ons", name = "Addons", posKey = "owAddonsPos", size = { W, H },
	loaded = function() return AddonList ~= nil end,
	load = function() return AddonList ~= nil end,
	open = function(contextKey) ShowUIPanel(AddonList, nil, contextKey) end,   -- the game menu's key: back to it on close
	start = start, build = build, refresh = refresh,
	redirected = replay,
	handedOver = function() AddonList_Update() end,   -- the game's list drew before our reset
})
