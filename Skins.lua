-- The game's windows in the HaploBox look: the game's art faded (alpha only), our own
-- background and edge behind it, hooks that run after the game's code. Nothing is moved,
-- resized, re-scripted or written on a game frame. A /reload switches it.
local HB = HaploBox
local St, UI = HB.Style, HB.UI

local K = {}
HB.Skins = K

local skinned = setmetatable({}, { __mode = "k" })    -- game frame -> our backdrop, or true
local hot = setmetatable({}, { __mode = "k" })        -- control -> true while the mouse is on it
local held = setmetatable({}, { __mode = "k" })       -- control -> true while a mouse button is down on it
local selected = setmetatable({}, { __mode = "k" })   -- tab -> true while it is the shown one
local adapters = {}   -- "login" or an addon name -> { fn, ... }

local function field(f, key) return HB.ReadField(f, key, "table") end

-- a key path from a frame ("CommunitiesControlFrame.GuildControlButton"); nil when a step is missing
function K.Find(f, path)
	for key in path:gmatch("[^.]+") do f = field(f, key) end
	return f
end

-- f's aspects (anchors, strata, alpha) are all plain: a frame of ours may anchor to it;
-- anything unreadable counts as secret
function K.AnchorSafe(f)
	return type(f) == "table" and HB.Call(f.HasAnySecretAspect, f) == false
end

-- a frame we may touch: there, not forbidden, and its aspects readable (our frames anchor to it)
local function usable(f)
	return type(f) == "table" and HB.Call(f.IsForbidden, f) ~= true and K.AnchorSafe(f)
end

-- the regions given, as a keep list for K.Strip (a missing one left out)
function K.Keep(...)
	local t = {}
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r then t[r] = true end
	end
	return t
end

function K.Fade(region)
	if type(region) == "table" and type(region.SetAlpha) == "function" then region:SetAlpha(0) end
end

-- art frames; the Inset is stripped, not faded: some windows put content in it
local ART = { "NineSlice", "Bg", "BG", "Background", "TopTileStreaks", "PortraitContainer" }   -- blizzard: skins

-- f's own textures and its art frames faded; keep: { region = true } left as the game shows them
function K.Strip(f, keep)
	if not usable(f) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if not (keep and keep[r]) and HB.Call(r.GetObjectType, r) == "Texture" then r:SetAlpha(0) end
	end
	for _, key in ipairs(ART) do
		if not (keep and keep[field(f, key)]) then K.Fade(field(f, key)) end
	end
	K.Strip(field(f, "Inset"))
end

-- our background and edge behind f, once; out: how far outside f (negative: inside)
function K.Backdrop(f, bg, out)
	if skinned[f] ~= nil then return skinned[f] ~= true and skinned[f] or nil end
	if not usable(f) then return nil end
	out = out or 0
	local bd = CreateFrame("Frame", nil, f)
	bd.ignoreInLayout = true   -- a layout frame (a popup) sizes itself without it
	bd:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
	bd:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
	bd:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
	St.Border(bd, bg or "bg", "border")
	skinned[f] = bd
	return bd
end

-- What we draw on a skinned control. Fill: lighter while the mouse is on it, darker while
-- it is held down; neither while it is disabled. Edge: in the accent while held, and on the
-- selected tab whether enabled or not (the game disables the tab it selects). A glyph's
-- strokes are dim while the control is disabled.
local function paint(b)
	local bd = skinned[b]
	if not bd or bd == true then return end
	local on = HB.Call(b.IsEnabled, b) ~= false
	if not on then held[b] = nil end
	local down = held[b]
	UI.Edge(bd, (down or selected[b]) and "accent" or "border")
	local border = bd.hbBorder
	border.bg:SetColorTexture(St.Color(down and "bg" or (on and hot[b]) and "hover" or border.bgToken))
	if bd.glyph then UI.GlyphColor(bd.glyph, on) end
end
-- a frame that is no button (a side tab can be a plain frame) lacks some of these scripts
local function hook(b, script, fn)
	if HB.Call(b.HasScript, b, script) == true then b:HookScript(script, function(self) fn(self) paint(self) end) end
end
local function hover(b)
	hook(b, "OnEnter", function(self) hot[self] = true end)
	hook(b, "OnLeave", function(self) hot[self] = nil end)
end
-- repaints on the mouse, a press, a hide and an enable change, and once now
local function states(b)
	hover(b)
	hook(b, "OnMouseDown", function(self) held[self] = true end)
	hook(b, "OnMouseUp", function(self) held[self] = nil end)
	hook(b, "OnHide", function(self) hot[self], held[self] = nil, nil end)
	hook(b, "OnEnable", function() end)
	hook(b, "OnDisable", function() end)
	paint(b)
end

-- The hover hooks once more, for a skinned control whose owner sets its enter and leave
-- scripts again (a new script drops the hooks on the old one). Only onto an enter script
-- read as empty, so a pair is never added to a pair.
-- blizzard: skins
function K.Hover(b)
	if type(skinned[b]) ~= "table" or not usable(b) then return end
	local ok, script = HB.PCall(b.GetScript, b, "OnEnter")
	if ok and script == nil then hover(b) end
end

local STATES = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }
local function fadeStates(b)
	for _, get in ipairs(STATES) do K.Fade(HB.Call(b[get], b)) end
end

-- a panel button (UIPanelButtonTemplate's three pieces) or a plain state-texture button; out
-- as K.Backdrop's
-- blizzard: skins
function K.Button(b, out)
	if not usable(b) or skinned[b] then return end
	for _, key in ipairs({ "Left", "Middle", "Right", "Center" }) do K.Fade(field(b, key)) end
	fadeStates(b)
	if K.Backdrop(b, "control", out) then states(b) end
end

local function glyph(b, kind)
	fadeStates(b)
	local bd = K.Backdrop(b, "control", -4)
	if not bd then return end
	bd.glyph = UI.Glyph(bd, kind)
	states(b)
end

-- blizzard: skins
function K.Close(b)
	if usable(b) and not skinned[b] then glyph(b, "x") end
end

-- a window's maximize and minimize buttons (MaximizeMinimizeButtonFrameTemplate)
-- blizzard: skins
function K.MaxMin(frame)
	for key, kind in pairs({ MaximizeButton = "plus", MinimizeButton = "minus" }) do
		local b = field(frame, key)
		if usable(b) and not skinned[b] then glyph(b, kind) end
	end
end

local TAB_ART = { "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive",
	"LeftHighlight", "MiddleHighlight", "RightHighlight" }
local tabsHooked
local function tabState(tab, on)
	if not skinned[tab] then return end
	selected[tab] = on or nil
	paint(tab)
end
-- a tab (PanelTabButtonTemplate, PanelTopTabButtonTemplate, or a tab system's button):
-- selected while its active pieces show, as PanelTemplates_SelectTab and
-- PanelTemplates_DeselectTab set them, or a tab system's SetTabSelected
-- blizzard: skins
function K.Tab(tab)
	if not usable(tab) or skinned[tab] then return end
	for _, key in ipairs(TAB_ART) do K.Fade(field(tab, key)) end
	K.Fade(HB.Call(tab.GetHighlightTexture, tab))
	if not K.Backdrop(tab, "footer") then return end
	states(tab)
	if not tabsHooked then
		hooksecurefunc("PanelTemplates_SelectTab", function(t) tabState(t, true) end)
		hooksecurefunc("PanelTemplates_DeselectTab", function(t) tabState(t, false) end)
		tabsHooked = true
	end
	if type(tab.SetTabSelected) == "function" then
		hooksecurefunc(tab, "SetTabSelected", function(self, on) tabState(self, on) end)
	end
	local active = field(tab, "LeftActive")
	tabState(tab, active and HB.Call(active.IsShown, active) == true)
end

-- a side tab (a check button, or LargeSideTabButtonTemplate's frame): selected while checked;
-- a frame has no GetChecked, so it starts from its SelectedTexture; its notice glow stays
-- blizzard: skins
function K.SideTab(tab)
	if not usable(tab) or skinned[tab] then return end
	K.Strip(tab, K.Keep(field(tab, "Icon"), field(tab, "IconOverlay"), field(tab, "TabGlow")))
	if not K.Backdrop(tab, "footer") then return end
	states(tab)
	hooksecurefunc(tab, "SetChecked", function(self, on) tabState(self, on) end)
	local on = HB.Call(tab.GetChecked, tab)
	local mark = field(tab, "SelectedTexture")
	if on == nil and mark then on = HB.Call(mark.IsShown, mark) end
	tabState(tab, on == true)
end

-- a minimal tab (MinimalTabTemplate): selected as SelectableButtonMixin:SetSelected sets it
-- blizzard: skins
function K.MiniTab(tab)
	if not usable(tab) or skinned[tab] then return end
	for _, key in ipairs({ "Left", "Middle", "Right" }) do K.Fade(field(tab, key)) end
	if not K.Backdrop(tab, "footer") then return end
	states(tab)
	hooksecurefunc(tab, "SetSelectedState", function(self, on) tabState(self, on) end)
	tabState(tab, HB.Call(tab.IsSelected, tab) == true)
end

-- EventButton steppers redraw their atlas through OnButtonStateChanged. Ordinary
-- buttons expose the same states through scripts. The game owns the repeat action.
-- blizzard: skins
function K.Arrow(b, direction, out)
	if not usable(b) or skinned[b] then return end
	local stepper = field(b, "Texture") and type(b.OnButtonStateChanged) == "function"
	if stepper then
		K.Fade(field(b, "Texture"))
		K.Fade(field(b, "Overlay"))
		skinned[b] = true
	else
		K.Strip(b)
		K.Button(b, out)
	end
	local draw = UI.Chevron(b, direction)
	local function update(dir)
		if not usable(b) then return end
		if dir then direction = dir end
		local enabled = HB.Call(b.IsEnabled, b) ~= false
		local over = hot[b] or (stepper and HB.ReadField(b, "over", "boolean"))
		draw(direction, enabled and over and "accent" or "textDim", enabled and 1 or 0.4)
	end
	local function refresh() update() end
	if stepper then
		hooksecurefunc(b, "OnButtonStateChanged", refresh)
	else
		for _, event in ipairs({ "OnEnter", "OnLeave", "OnEnable", "OnDisable" }) do b:HookScript(event, refresh) end
	end
	update()
	return update
end

-- blizzard: skins
function K.ScrollBar(sb)
	if not usable(sb) or skinned[sb] then return end
	K.Strip(sb)
	local track = field(sb, "Track")
	K.Strip(track)
	local thumb = field(track, "Thumb")
	K.Strip(thumb)
	local horizontal = HB.ReadField(thumb, "isHorizontal", "boolean")
	K.Arrow(field(sb, "Back"), horizontal and "left" or "up")
	K.Arrow(field(sb, "Forward"), horizontal and "right" or "down")
	if K.Backdrop(thumb, "border") then states(thumb) end
	skinned[sb] = true
end

-- an edit box (InputBoxTemplate's three pieces, a chat input's Left/Mid/Right, a backdrop
-- template's NineSlice, or a search bar's one Background)
-- blizzard: skins
function K.Edit(e)
	if not usable(e) or skinned[e] then return end
	for _, key in ipairs({ "Left", "Middle", "Mid", "Right", "NineSlice", "Background" }) do K.Fade(field(e, key)) end
	local bd = K.Backdrop(e, "control")
	if not bd then return end
	-- the edge in the accent while it has the keyboard focus (a search bar's frame has no such scripts)
	local function focus(self) UI.Edge(bd, HB.Call(self.HasFocus, self) == true and "accent" or "border") end
	for _, script in ipairs({ "OnEditFocusGained", "OnEditFocusLost" }) do
		if HB.Call(e.HasScript, e, script) == true then e:HookScript(script, focus) end
	end
	focus(e)
end

-- the gold, silver and copper boxes of a money input (MoneyInputFrameTemplate)
-- blizzard: skins
function K.MoneyInput(m)
	for _, key in ipairs({ "gold", "silver", "copper" }) do K.Edit(field(m, key)) end
end

-- WowStyle1DropdownTemplate anchors its text to the arrow even when the art is faded.
-- blizzard: skins
function K.Dropdown(d)
	if not usable(d) or skinned[d] then return end
	local bd = K.Backdrop(d, "control")
	if not bd then return end
	K.Fade(field(d, "Background"))
	local arrow = field(d, "Arrow")
	if arrow then
		K.Fade(arrow)
		UI.Chevron(bd)
	end
	states(d)
end

-- a check box (UICheckButtonTemplate): its box art faded; the tick stays
-- blizzard: skins
function K.Check(c)
	if not usable(c) or skinned[c] then return end
	fadeStates(c)
	if K.Backdrop(c, "footer", -4) then states(c) end
end

-- an item button: the icon cropped inside our edge, the slot art faded, and our edge in
-- the quality colour while the game shows its IconBorder (faded); a button without an icon
-- key draws its item as its normal texture, which stays
-- blizzard: skins
function K.Item(b)
	if not usable(b) or skinned[b] then return end
	local icon = field(b, "icon") or field(b, "Icon")
	if icon then
		local normal = HB.Call(b.GetNormalTexture, b)
		if normal ~= icon then K.Fade(normal) end
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	local bd = K.Backdrop(b, "footer", 1)
	local border = field(b, "IconBorder")
	if not (bd and border) then return end
	border:SetAlpha(0)
	local function sync()
		if HB.Call(border.IsForbidden, border) == true then return end
		local ok, r, g, bl = pcall(border.GetVertexColor, border)
		local readable = ok and HB.Readable(r, "number") and HB.Readable(g, "number") and HB.Readable(bl, "number")
		if HB.Read("boolean", border.IsShown, border) and readable then UI.Edge(bd, r, g, bl) else UI.Edge(bd, "border") end
	end
	for _, method in ipairs({ "SetVertexColor", "Show", "Hide", "SetShown" }) do hooksecurefunc(border, method, sync) end
	sync()
end

-- an icon button: its slot art faded; the icon, its overlays, the selected, checked and
-- mouse-over glows and the regions given stay
-- blizzard: skins
function K.Icon(b, ...)
	if not usable(b) then return end
	K.Strip(b, K.Keep(field(b, "Icon"), field(b, "IconOverlay"), field(b, "IconOverlay2"), field(b, "SelectedTexture"),
		HB.Call(b.GetHighlightTexture, b), HB.Call(b.GetCheckedTexture, b), ...))
	K.Item(b)
end

-- a text the game draws dark for art the skin fades, in our text colour (a SimpleHTML's
-- body is its "P" text)
-- blizzard: skins
function K.Text(fs)
	if not usable(fs) then return end
	local r, g, b = St.Color("text")
	if HB.Call(fs.GetObjectType, fs) == "SimpleHTML" then fs:SetTextColor("P", r, g, b) else fs:SetTextColor(r, g, b) end
end

-- each member owner shows (forEach(owner, visit)), given to fn once, again after every call
-- of owner's method; in combat after it ends, an unreadable member at the next call
-- blizzard: skins
local function members(owner, method, forEach, fn)
	if not usable(owner) then return end
	local function pass()
		if not usable(owner) then return end
		forEach(owner, function(m)
			if not skinned[m] and usable(m) then
				fn(m)
				skinned[m] = skinned[m] or true
			end
		end)
	end
	local function update()
		if InCombatLockdown() then HB.AfterCombat(owner, pass) else pass() end
	end
	hooksecurefunc(owner, method, update)
	update()
end

-- the rows a scroll box shows
-- blizzard: skins
function K.Rows(box, fn)
	members(box, "Update", function(b, visit) HB.Call(b.ForEachFrame, b, visit) end, fn)
end

-- the active members of owner's frame pool at key, after each call of owner's method
function K.Pool(owner, method, key, fn)
	members(owner, method, function(o, visit)
		local pool = field(o, key)
		if pool then
			for m in pool:EnumerateActive() do visit(m) end
		end
	end, fn)
end

-- a window's controls by kind (buttons, sidetabs, tabs, edits, dropdowns, scrollbars), each a
-- list of key paths from f, a path missing on f read as a global name followed by keys
-- blizzard: skins
function K.Controls(f, c)
	local function at(path) return K.Find(f, path) or K.Find(_G, path) end
	for kind, skin in pairs({ buttons = K.Button, sidetabs = K.SideTab, tabs = K.Tab, edits = K.Edit,
		dropdowns = K.Dropdown, scrollbars = K.ScrollBar }) do
		for _, path in ipairs(c[kind] or {}) do skin(at(path)) end
	end
end

-- a window: its art faded, our background, the title in our font, our close button; returns
-- our backdrop, nil when f cannot take it
-- blizzard: skins
function K.Panel(f, keep)
	if not usable(f) then return nil end
	K.Strip(f, keep)
	local bd = K.Backdrop(f)
	K.Title(K.Find(f, "TitleContainer.TitleText") or field(f, "TitleText"))
	K.Close(field(f, "CloseButton"))
	return bd
end

-- Titles keep their flags and use the native size unless a height is given.
-- blizzard: skins
function K.Title(fs, height)
	local font = St.Font("bold")
	if not usable(fs) then return end
	fs:SetTextColor(St.Color("accent"))
	if not font then return end
	local _, size, flags = fs:GetFont()
	fs:SetFont(font, height or size, flags)
end

-- fn skins a window at login ("login") or when the game's addon that makes it loads
function K.Add(addon, fn)
	adapters[addon] = adapters[addon] or {}
	table.insert(adapters[addon], fn)
end

-- a window that loads in combat is skinned when it ends; an adapter that fails is reported
-- and the others still run (after combat the shared queue does the same)
local function run(addon)
	for _, fn in ipairs(adapters[addon] or {}) do
		if InCombatLockdown() then
			HB.AfterCombat(fn, fn)
		else
			local ok, err = HB.PCall(fn)
			if not ok then HB.ReportError("skins", err) end
		end
	end
	adapters[addon] = nil
end

local M = HB.NewModule("skins", {
	home = "look", title = "Skins", default = false,
	help = "The game's windows in the HaploBox look. A /reload switches it." })

function M:OnEnable()
	self:RegisterEvent("ADDON_LOADED", run)
	run("login")
	for addon in pairs(adapters) do
		if C_AddOns.IsAddOnLoaded(addon) then run(addon) end   -- blizzard: skins
	end
end
