-- Own windows: the add-on list as HaploBox's window, taking over the game's (a UI panel).

-- The game's add-on state: every change is pending until SaveAddOns; ResetAddOns goes back
-- to the saved state. Each add-on is on or off for this character ("me") and for the
-- others; nil asks about all characters (on for some: Some).
local ADDONS = {
	{ name = "Alpha", category = "Tools" },
	{ name = "Beta", category = "Tools" },
	{ name = "Beta_Extra", group = "Beta", category = "Tools" },
	{ name = "Gamma", lod = true, off = true },
	{ name = "Blizzard_Thing", secure = true },
	{ name = "Delta" },
	{ name = "Needs", deps = { "Delta" }, off = true },
}
local count, saved, pending, loaded

local function copy(t)
	local out = {}
	for i, s in pairs(t) do out[i] = { me = s.me, other = s.other } end
	return out
end

local function setState(i, char, on)
	local s = pending[i]
	s.me = on
	if char == nil then s.other = on end
end

local function indexOf(x)
	if type(x) == "number" then return x end
	for i, a in ipairs(ADDONS) do if a.name == x then return i end end
end

local function model()
	count = { save = 0, reset = 0, load = 0, update = 0, reload = 0 }
	saved, loaded = {}, {}
	for i, a in ipairs(ADDONS) do saved[i] = { me = not a.off, other = not a.off } end
	pending = copy(saved)
	Enum.AddOnEnableState = { None = 0, Some = 1, All = 2 }
	Enum.AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, PeakTime = 2 }
	local function state(i, char)
		local s = pending[indexOf(i)]
		if char ~= nil then return s.me and 2 or 0 end
		return (s.me and s.other) and 2 or (s.me or s.other) and 1 or 0
	end
	-- the same table the addon took at load, filled in
	local api = {
		GetNumAddOns = function() return #ADDONS end,
		GetAddOnName = function(i) return ADDONS[i].name end,
		GetAddOnTitle = function(i) return ADDONS[i].name end,
		GetAddOnNotes = function() return nil end,
		GetAddOnSecurity = function(i) return ADDONS[i].secure and "SECURE" or "INSECURE" end,
		GetAddOnMetadata = function(i, field)
			local a = ADDONS[indexOf(i)]
			if field == "Group" then return a.group or a.name end
			if field == "Category" then return a.category end
			if field == "Version" then return "1.0" end
		end,
		GetAddOnEnableState = function(i, char) return state(i, char) end,
		IsAddOnLoadable = function(i, char)
			if state(i, char) == 0 then return false, "DISABLED" end
			if ADDONS[i].lod then return false, "DEMAND_LOADED" end
			return true
		end,
		GetAddOnInfo = function(i)
			local ok, reason = C_AddOns.IsAddOnLoadable(i)
			return ADDONS[i].name, ADDONS[i].name, nil, ok, reason
		end,
		IsAddOnLoadOnDemand = function(i) return ADDONS[i].lod == true end,
		GetAddOnDependencies = function(i) return unpack(ADDONS[indexOf(i)].deps or {}) end,
		IsAddOnLoaded = function(x) return loaded[indexOf(x) or 0] == true end,
		LoadAddOn = function(i) count.load = count.load + 1 loaded[i] = true end,
		EnableAddOn = function(i, char) setState(indexOf(i), char, true) end,
		DisableAddOn = function(i, char) setState(indexOf(i), char, false) end,
		EnableAllAddOns = function(char) for i in ipairs(ADDONS) do setState(i, char, true) end end,
		DisableAllAddOns = function(char) for i in ipairs(ADDONS) do setState(i, char, false) end end,
		IsAddOnDefaultEnabled = function() return true end,
		IsAddonVersionCheckEnabled = function() return true end,
		SetAddonVersionCheck = function() end,
		SaveAddOns = function() count.save = count.save + 1 saved = copy(pending) end,
		ResetAddOns = function() count.reset = count.reset + 1 pending = copy(saved) end,
	}
	for k, v in pairs(api) do C_AddOns[k] = v end
	AddOnUtil = { SetEnableStateForAddOnAndDependencies = function(name, char, on)
		for _, dep in ipairs(ADDONS[indexOf(name)].deps or {}) do setState(indexOf(dep), char, on) end
		setState(indexOf(name), char, on)
	end }
	C_AddOnProfiler = { IsEnabled = function() return false end }
	function CreateAtlasMarkup() return "" end
	function CreateSimpleTextureMarkup() return "" end
	function ReloadUI() count.reload = count.reload + 1 end
	g_addonCategoriesCollapsed = {}
	-- the game's list: a UI panel. HideUIPanel closes it out of combat (W.panelStays: it
	-- will not), and its OnHide saves or resets the pending changes as the game's does.
	local f = CreateFrame("Frame", "AddonList", UIParent)
	f.shown = false
	function f:Show()
		if self.shown then return end
		self.shown = true
		count.update = count.update + 1   -- its own OnShow draws the list
		for _, fn in ipairs((self.hooks or {}).OnShow or {}) do fn(self) end
	end
	-- the game menu: a centre panel pushed out by another; a panel opened from it carries its
	-- context key, and its closing shows the menu again (UIPanel.FrameHidden)
	G_GameMenuFrameContextKey = "GameMenuFrame"
	local menu = CreateFrame("Frame", "GameMenuFrame", UIParent)
	menu.shown = false
	function ShowUIPanel(p, _, key)
		if p ~= menu then menu.shown = false end
		p.uiPanelContextKey = key
		p:Show()
	end
	function HideUIPanel(p)
		if W.combat or not p.shown or (p == f and W.panelStays) then return end
		p.shown = false
		if p == f then
			if p.save then C_AddOns.SaveAddOns() else C_AddOns.ResetAddOns() end
			p.save = false
		end
		local key = p.uiPanelContextKey
		p.uiPanelContextKey = nil
		if key == G_GameMenuFrameContextKey then ShowUIPanel(menu) end
	end
	function AddonList_Update() count.update = count.update + 1 end
end

-- shows and hides run OnShow and OnHide, as in the game
local function liveScripts()
	local meta = getmetatable(UIParent)
	local base = meta.__index
	local show, hide = base(UIParent, "Show"), base(UIParent, "Hide")
	local function run(self, k)
		if self.scripts and self.scripts[k] then self.scripts[k](self) end
		for _, fn in ipairs((self.hooks or {})[k] or {}) do fn(self) end
	end
	local live = {
		Show = function(self) local was = self.shown ~= false show(self) if not was then run(self, "OnShow") end end,
		Hide = function(self) local was = self.shown ~= false hide(self) if was then run(self, "OnHide") end end,
	}
	meta.__index = function(t, k) return live[k] or base(t, k) end
end

local function start(on)
	model()
	liveScripts()
	W.shift, W.combat, W.panelStays = false, false, false
	login({ modules = { ownwindows = on ~= false }, owAddons = on ~= false })
end

local function ours() return HB.Test.OwnWindow("addons") end
local function shown(f) return f ~= nil and f:IsShown() end
local function list() local w = ours() w.list.height = 22 * 20 w.list:SetNodes(w.list.nodes) return w.list end
local function rowOf(name)
	for _, r in ipairs(list().rows) do
		if r:IsShown() and (r.node.category == name or (r.node.index and ADDONS[r.node.index].name == name)) then return r end
	end
end
local function click(name, button) local r = rowOf(name) r.scripts.OnClick(r, button or "LeftButton") end
local function isOn(name, char) return C_AddOns.GetAddOnEnableState(indexOf(name), char) end
local function openFromGame() ShowUIPanel(AddonList) end   -- a way in with no way back (the performance warning)
local function fromMenu() ShowUIPanel(GameMenuFrame) ShowUIPanel(AddonList, nil, G_GameMenuFrameContextKey) end

test("off (the default): the game menu opens the game's list", function()
	model()
	login({})
	openFromGame()
	eq(shown(AddonList), true, "the game's list")
	eq(ours(), nil, "no window of ours")
end)

test("opened by the game out of combat: the game's list closed, ours shown; again keeps ours", function()
	start(true)
	openFromGame()
	eq(shown(AddonList), false, "the game's list closed through HideUIPanel")
	eq(count.reset, 1, "its close reset nothing pending")
	eq(shown(ours()), true, "ours")
	openFromGame()
	eq(shown(ours()), true, "a second opening does not close ours")
end)

test("a second opener while changes are pending: the game's reset is undone, the changes stay", function()
	start(true)
	openFromGame()
	click("Alpha")
	eq(isOn("Alpha", UnitGUID("player")), 0, "Alpha off for this character")
	eq(ours().okay.text, "Reload UI", "a change that needs a reload")
	openFromGame()
	eq(count.reset, 2, "the game's list reset again as it closed")
	eq(isOn("Alpha", UnitGUID("player")), 0, "our change played again")
	eq(shown(ours()), true, "ours still open")
	eq(count.save, 0, "nothing saved")
end)

-- the game's list opening while ours is open, and staying: ours closes as a Cancel
local function staysShown(case)
	start(true)
	openFromGame()
	click("Alpha")
	W[case] = true
	local updates = count.update
	openFromGame()
	eq(shown(AddonList), true, "the game's list")
	eq(shown(ours()), false, "ours closed")
	eq(isOn("Alpha", UnitGUID("player")), 2, "our pending change dropped")
	eq(count.update, updates + 2, "the game's list drew, then drew again after our reset")
end

test("the game's list will not close: it stays, ours closes as a Cancel", function() staysShown("panelStays") end)
test("the game's list opened in combat: it stays, ours closes as a Cancel", function() staysShown("combat") end)

test("Shift and the Game window button: the game's list from the saved state", function()
	start(true)
	openFromGame()
	click("Alpha")
	AddonList.shown = false
	W.shift = true
	openFromGame()
	eq(shown(AddonList), true, "Shift: the game's list")
	eq(shown(ours()), false, "ours closed")
	eq(isOn("Alpha", UnitGUID("player")), 2, "pending change dropped")
	W.shift = false
	HideUIPanel(AddonList)
	openFromGame()
	click("Beta")
	ours().gameButton.scripts.OnClick(ours().gameButton)
	eq(shown(AddonList), true, "Game window: the game's list")
	eq(shown(ours()), false, "ours closed")
	eq(isOn("Beta", UnitGUID("player")), 2, "pending change dropped")
end)

test("Okay saves once and reloads only after a change; Cancel and Esc drop the changes", function()
	start(true)
	openFromGame()
	ours().okay.scripts.OnClick(ours().okay)
	eq(count.save, 1, "saved")
	eq(count.reload, 0, "nothing changed: no reload")
	eq(shown(ours()), false, "closed")
	openFromGame()
	click("Alpha")
	local resets = count.reset
	ours().okay.scripts.OnClick(ours().okay)
	eq(count.save, 2, "saved once more")
	eq(count.reload, 1, "reloaded")
	eq(saved[1].me, false, "the change kept")
	eq(count.reset, resets, "no reset from our close after Okay")
	openFromGame()
	click("Delta")
	ours().cancel.scripts.OnClick(ours().cancel)
	eq(isOn("Delta", UnitGUID("player")), 2, "Cancel: dropped")
	openFromGame()
	click("Delta")
	ours():Hide()   -- Esc
	eq(isOn("Delta", UnitGUID("player")), 2, "Esc: dropped")
	eq(count.save, 2, "nothing saved by either")
end)

test("a load-on-demand add-on switched on: Load loads it once, never again on a second opener", function()
	start(true)
	openFromGame()
	eq(rowOf("Gamma").load:IsShown(), false, "off: no Load")
	click("Gamma")
	eq(rowOf("Gamma").load:IsShown(), true, "switched on: Load")
	rowOf("Gamma").load.scripts.OnClick(rowOf("Gamma").load)
	eq(count.load, 1, "loaded")
	eq(rowOf("Gamma").load:IsShown(), false, "loaded: no Load, no reload mark")
	openFromGame()
	eq(count.load, 1, "the replay loads nothing")
end)

test("the tree: categories, groups, the game's add-ons apart; a category folds and stays folded", function()
	start(true)
	openFromGame()
	local l = list()
	local seen = {}
	for _, item in ipairs(l.flat) do
		seen[#seen + 1] = string.rep(">", item.depth) .. (item.node.category or ADDONS[item.node.index].name)
	end
	eq(table.concat(seen, " "), "Tools >Alpha >Beta >>Beta_Extra Uncategorized >Blizzard_Thing Gamma Delta Needs",
		"categories first by name, then the rest in the game's order")
	click("Tools")
	eq(g_addonCategoriesCollapsed.Tools, true, "folded, kept where the game keeps it")
	eq(rowOf("Alpha"), nil, "its add-ons hidden")
	click("Tools")
	eq(g_addonCategoriesCollapsed.Tools, nil, "unfolded")
end)

test("rows are reused as the list scrolls", function()
	start(true)
	openFromGame()
	local l = ours().list
	l.height = 22 * 3
	l:SetNodes(l.nodes)
	eq(#l.rows, 4, "only the rows in view, and one more")
	l:SetVerticalScroll(22 * 4)
	for _, fn in ipairs(l.hooks.OnVerticalScroll) do fn(l) end
	eq(#l.rows, 4, "no new rows")
	eq(l.rows[1].node.category, "Uncategorized", "the first row now shows the fifth line")
	eq(l.rows[1].scripts.OnClick ~= nil, true, "the same row, made once")
end)

test("the menu: with dependencies, a whole category, back to default", function()
	start(true)
	openFromGame()
	local items
	HB.UI.ShowMenu = function(_, i) items = i end
	local function pick(row, text)
		click(row, "RightButton")
		for _, it in ipairs(items) do if it.text == text then it.pick(it.value) return end end
		error("no menu item " .. text)
	end
	local me = UnitGUID("player")
	pick("Needs", "Enable with its dependencies")
	eq(isOn("Needs", me) + isOn("Delta", me), 4, "Needs and Delta on")
	pick("Tools", "Disable the category")
	eq(isOn("Alpha", me) + isOn("Beta", me) + isOn("Beta_Extra", me), 0, "the category off, its groups' members too")
	pick("Beta", "Reset all to default")
	eq(isOn("Beta", me) + isOn("Beta_Extra", me), 4, "the group back to its default")
	pick("Tools", "Disable the category")
	openFromGame()
	eq(isOn("Needs", me) + isOn("Alpha", me) + isOn("Beta_Extra", me), 2, "menu changes played again after a second opener")
end)

test("all characters and search", function()
	start(true)
	openFromGame()
	local w = ours()
	eq(w.character.value, "me", "this character first, as the game's")
	local pickAll
	HB.UI.ShowMenu = function(_, items) for _, it in ipairs(items) do if it.value == "all" then pickAll = it end end end
	w.character.scripts.OnClick(w.character)
	pickAll.pick("all")
	click("Alpha")
	eq(isOn("Alpha", nil), 0, "off for every character")
	saved[6].other = false
	C_AddOns.ResetAddOns()
	w.list:SetNodes(w.list.nodes)
	ours().search:SetText("del")
	for _, fn in ipairs(ours().search.hooks.OnTextChanged) do fn(ours().search) end
	local names = {}
	for _, item in ipairs(list().flat) do names[#names + 1] = ADDONS[item.node.index].name end
	eq(table.concat(names, " "), "Delta", "the search")
	eq(isOn("Delta", nil), 1, "on for some characters only")
end)

test("the shown characters do not change what needs a reload: this character's state decides", function()
	start(true)
	openFromGame()
	local w = ours()
	local function choose(v)
		local pickIt
		HB.UI.ShowMenu = function(_, items) for _, it in ipairs(items) do if it.value == v then pickIt = it end end end
		w.character.scripts.OnClick(w.character)
		pickIt.pick(v)
	end
	click("Alpha")
	eq(w.okay.text, "Reload UI", "off for this character: a reload")
	choose("all")
	eq(isOn("Alpha", nil), 1, "all characters: on for some")
	eq(w.okay.text, "Reload UI", "still a reload")
	eq(rowOf("Alpha").status.text, "reload", "still marked")
	choose("me")
	click("Alpha")
	choose("all")
	eq(w.okay.text, "Okay", "back as at login: no reload, whatever is shown")
	saved[6].other = false
	C_AddOns.ResetAddOns()
	w.list:SetNodes(w.list.nodes)
	eq(isOn("Delta", nil), 1, "on for others only partly")
	eq(w.okay.text, "Okay", "another character's state needs no reload")
end)

test("HaploBox's own entry opens a panel window through the game's opener, never a raw Hide", function()
	start(true)
	local rawHides = 0
	AddonList.Hide = function(self) rawHides = rawHides + 1 self.shown = false end
	HB.OwnWindows.Toggle("addons")
	eq(shown(ours()), true, "out of combat: ours, through the game's opening")
	eq(shown(AddonList), false, "the game's closed by HideUIPanel")
	ours():Hide()
	W.combat = true
	HB.OwnWindows.Toggle("addons")
	eq(shown(AddonList), true, "in combat: the game's list")
	HB.OwnWindows.Toggle("addons")
	eq(shown(AddonList), true, "the game's list already shown stays")
	eq(shown(ours()), false, "ours not opened over it")
	eq(rawHides, 0, "no raw Hide on the panel")
end)

test("from the game menu: the menu closes while ours is open and comes back when it closes", function()
	start(true)
	fromMenu()
	eq(shown(ours()), true, "ours")
	eq(shown(GameMenuFrame), false, "the menu closed")
	eq(shown(AddonList), false, "the game's list closed")
	fromMenu()
	eq(shown(GameMenuFrame), false, "a second opening from the menu: still closed")
	openFromGame()
	eq(shown(GameMenuFrame), false, "an opener with no way back: the menu stays closed")
	local resets = count.reset
	local saw
	GameMenuFrame.Show = function(self) saw = count.reset self.shown = true end
	ours().cancel.scripts.OnClick(ours().cancel)
	eq(shown(GameMenuFrame), true, "Cancel: back to the menu, the way back kept through the mixed openers")
	eq(saw, resets + 1, "after our reset, as the game's list does")
end)

test("from the game menu, then the Game window: the game's list goes back to the menu", function()
	start(true)
	fromMenu()
	ours().gameButton.scripts.OnClick(ours().gameButton)
	eq(shown(AddonList), true, "the game's list")
	eq(shown(GameMenuFrame), false, "the menu not shown over it")
	eq(AddonList.uiPanelContextKey, G_GameMenuFrameContextKey, "it carries the menu's key")
	HideUIPanel(AddonList)
	eq(shown(GameMenuFrame), true, "closing it: back to the menu")
end)

test("not from the game menu: closing ours does not open the menu", function()
	start(true)
	openFromGame()
	ours():Hide()
	eq(shown(GameMenuFrame), false, "the menu stays closed")
	openFromGame()
	ours().gameButton.scripts.OnClick(ours().gameButton)
	HideUIPanel(AddonList)
	eq(shown(GameMenuFrame), false, "the game's list opened from ours has no way back either")
end)

test("switched off: ours closes as a Cancel and the game's list is back", function()
	start(true)
	openFromGame()
	click("Alpha")
	HB.SetOption("owAddons", false)
	eq(shown(ours()), false, "closed")
	eq(isOn("Alpha", UnitGUID("player")), 2, "dropped")
	openFromGame()
	eq(shown(AddonList), true, "the game's list")
end)
