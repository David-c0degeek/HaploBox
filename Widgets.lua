-- The widget kit: HaploBox's own buttons, switches, dropdowns, input boxes, scroll
-- areas and section headers, drawn only with the style kit's colours and fonts, so
-- settings and other HaploBox windows look alike and follow the accent choice.
-- Each widget keeps the usual frame API (SetChecked, GetText, OnClick...), so code
-- that builds controls does not care which look they have.
local HB = HaploBox
local showNextQuestion
local S = HB.Style

local UI = {}
HB.UI = UI

local AMBER = { 1.00, 0.67, 0.00 }
UI.AMBER = AMBER

local function fill(frame, layer, r, g, b, a)
	local t = frame:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- the border's colour: a colour token ("accent" included) or r, g, b
local function edge(frame, r, g, b)
	local border = frame.hbBorder
	if not border then return end
	local a = 1
	if type(r) == "string" then r, g, b, a = S.Color(r) end
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do border[side]:SetColorTexture(r, g, b, a) end
end
UI.Edge = edge

local function label(frame, template)
	local fs = frame:CreateFontString(nil, "ARTWORK", template or "HaploBoxGameFontHighlight")
	fs:SetPoint("LEFT", 6, 0)
	fs:SetPoint("RIGHT", -6, 0)
	fs:SetWordWrap(false)
	return fs
end

-- Button heights: in a window, and on a slim title bar or in a row of a list.
UI.BUTTON_H, UI.SLIM_H = 22, 16

-- A flat button: dark fill, one-pixel edge; accent edge and text while the mouse is on it.
-- name: an optional global frame name. A caller that wants a tooltip hooks OnEnter and
-- OnLeave, so the hover paint stays.
function UI.Button(parent, text, w, h, name, template)
	local b = CreateFrame("Button", name, parent, template)
	b:SetSize(w or 120, h or UI.BUTTON_H)
	S.Border(b, "control", "unknown")
	b.label = label(b)
	b.label:SetJustifyH("CENTER")
	b.SetText = function(self, t) self.label:SetText(t) self.text = t end
	b.GetText = function(self) return self.text end
	b:SetText(text or "")
	b.highlight = false
	b.Paint = function(self)
		local hot = self:IsEnabled() and (self.hover or self.highlight)
		self.hbBorder.bg:SetColorTexture(S.Color(hot and "hover" or "control"))
		edge(self, hot and "accent" or "unknown")
		if hot then self.label:SetTextColor(S.Color("accent")) else self.label:SetTextColor(S.Color("text")) end
		self:SetAlpha(self:IsEnabled() and 1 or 0.45)
	end
	b:SetScript("OnEnter", function(self) self.hover = true self:Paint() end)
	b:SetScript("OnLeave", function(self) self.hover = false self:Paint() end)
	-- hidden under the mouse: cold again, as it shows next
	b:SetScript("OnHide", function(self) self.hover = false self:Paint() end)
	-- repaint on an enable change, so a disabled button looks dimmed and a re-enabled one does not
	for _, method in ipairs({ "SetEnabled", "Enable", "Disable" }) do
		local original = b[method]
		if original then b[method] = function(self, ...) original(self, ...) self:Paint() end end
	end
	b:Paint()
	return b
end

-- thin strokes of our own on a small button: each turn (radians) a line across its middle
local GLYPHS = { x = { math.pi / 4, -math.pi / 4 }, plus = { 0, math.pi / 2 }, minus = { 0 } }
function UI.Glyph(parent, kind)
	for _, turn in ipairs(GLYPHS[kind]) do
		local l = parent:CreateTexture(nil, "OVERLAY")
		l:SetPoint("CENTER")
		l:SetSize(10, (S.Thick(parent, 2)))
		l:SetRotation(turn)
		l:SetColorTexture(S.Color("text"))
	end
end

-- Sample only: the proposed looks for the five states, on buttons that do nothing, beside
-- one button in the look every other button has. Fill: the mouse is here (lighter) or the
-- button is held (darker). Accent edge: chosen or held. Accent text: chosen. Dim text: disabled.
local function paintStates(self)
	local on = self:IsEnabled()
	if not on then self.pressed = false end
	local down, hot = self.pressed, on and self.hover
	self.hbBorder.bg:SetColorTexture(S.Color(down and "bg" or hot and "hover" or "control"))
	edge(self, (down or self.highlight) and "accent" or "unknown")
	self.label:SetTextColor(S.Color(not on and "textDim" or (self.highlight and not down) and "accent" or "text"))
end
local function stateSample(parent, text)
	local b = UI.Button(parent, text, 90, 22)
	b.Paint = paintStates
	b:SetScript("OnMouseDown", function(self) self.pressed = self:IsEnabled() self:Paint() end)
	b:SetScript("OnMouseUp", function(self) self.pressed = false self:Paint() end)
	b:SetScript("OnHide", function(self) self.hover, self.pressed = false, false self:Paint() end)
	b:Paint()
	return b
end

-- a settings block (y, width as a "custom" setting gets them): returns the next y, no
-- refresher, and the four buttons as one list
function UI.StateSample(parent, y, width)
	local head = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	head:SetPoint("TOPLEFT", 8, y - 4)
	head:SetWidth(width - 16)
	head:SetJustifyH("LEFT")
	head:SetText("Control states (sample): move the mouse on Normal and hold the button down. Today is how buttons look now.")
	local normal, selected, disabled = stateSample(parent, "Normal"), stateSample(parent, "Selected"), stateSample(parent, "Disabled")
	selected.highlight = true
	selected:Paint()
	disabled:SetEnabled(false)
	local list = { normal, selected, disabled, UI.Button(parent, "Today", 90, 22) }
	for i, b in ipairs(list) do b:SetPoint("TOPLEFT", 8 + (i - 1) * 96, y - 36) end
	return y - 66, nil, list
end

-- slim: for a slim title bar; else the window size (20)
function UI.CloseButton(parent, slim)
	local size = slim and UI.SLIM_H or 20
	local b = UI.Button(parent, "", size, size)
	UI.Glyph(b, "x")
	return b
end

-- An on/off switch. A CheckButton, so SetChecked, GetChecked and OnClick work as on a
-- checkbox; the game flips the state before OnClick.
function UI.Toggle(parent)
	local t = CreateFrame("CheckButton", nil, parent)
	t:SetSize(34, 16)
	t.track = fill(t, "BACKGROUND", S.Color("unknown"))
	t.knob = t:CreateTexture(nil, "ARTWORK")
	t.knob:SetSize(12, 12)
	t.Paint = function(self)
		local on = self:GetChecked()
		if on then
			local r, g, b = S.Color("accent")
			self.track:SetColorTexture(r, g, b, 1)
		else
			self.track:SetColorTexture(S.Color("unknown"))
		end
		self.knob:ClearAllPoints()
		self.knob:SetPoint(on and "RIGHT" or "LEFT", self, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
		self.knob:SetColorTexture(S.Color("text"))
	end
	local set = t.SetChecked
	t.SetChecked = function(self, v) set(self, v) self:Paint() end
	t:SetScript("PostClick", function(self) self:Paint() end)
	t:Paint()
	return t
end

-- ---------------------------------------------------------------- dropdown
-- One list is open at a time; it closes on a pick, a click elsewhere, Esc, or
-- UI.CloseMenus() (the settings window calls it when it changes page or hides).
local menu

-- Closes f on a mouse click outside it. inside(f) may return frames that count as
-- inside too (a dropdown list it opened, the button that opened it). It owns the
-- frame's OnEvent; OnShow and OnHide are hooked, so set those first.
local function anyOver(...)
	for i = 1, select("#", ...) do
		local o = select(i, ...)
		if o and o.IsMouseOver and o:IsMouseOver() then return true end
	end
	return false
end
function UI.CloseOnOutsideClick(f, inside)
	f:SetScript("OnEvent", function(self, event)
		if event ~= "GLOBAL_MOUSE_DOWN" or not self:IsShown() or self:IsMouseOver() then return end
		if inside and anyOver(inside(self)) then return end
		self:Hide()
	end)
	f:HookScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
	f:HookScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
end

local subMenu
local ROW, DIVIDER, BOX = 20, 7, 10

local function createMenu(name)
	local m = CreateFrame("Frame", name, UIParent)
	m:SetFrameStrata("FULLSCREEN_DIALOG")
	m:SetClampedToScreen(true)
	m:EnableMouse(true)
	m:Hide()
	S.Border(m, "bg", "accent")
	m.rows = {}
	if UISpecialFrames then table.insert(UISpecialFrames, name) end
	return m
end

function UI.CloseMenus()
	if menu and menu:IsShown() then menu:Hide() end
	if subMenu then subMenu:Hide() end
end
function UI.OpenMenu() return menu and menu:IsShown() and menu or nil end

local fillMenu

local function openSub(r)
	if not subMenu then
		subMenu = createMenu("HaploBoxSubMenu")
		menu.sub = subMenu
	end
	subMenu.items = r.item.submenu
	fillMenu(subMenu)
	subMenu:ClearAllPoints()
	if menu.leftward then subMenu:SetPoint("TOPRIGHT", r, "TOPLEFT", -2, 1)
	else subMenu:SetPoint("TOPLEFT", r, "TOPRIGHT", 2, 1) end
	subMenu:Show()
end

local function hot(r, on)
	if on then
		local cr, cg, cb = S.Color("accent")
		r.bg:SetColorTexture(cr, cg, cb, 0.25)
	else
		r.bg:SetColorTexture(0, 0, 0, 0)
	end
end

local function menuRow(m, i)
	local r = m.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, m)
	r.bg = fill(r, "BACKGROUND", 0, 0, 0, 0)
	r.label = label(r)
	r.box = CreateFrame("Frame", nil, r)
	r.box:SetSize(BOX, BOX)
	r.box:SetPoint("LEFT", 6, 0)
	S.Border(r.box, "bg", "unknown")
	r.box.tick = r.box:CreateTexture(nil, "ARTWORK")
	r.box.tick:SetPoint("TOPLEFT", 2, -2)
	r.box.tick:SetPoint("BOTTOMRIGHT", -2, 2)
	r.arrow = r:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	r.arrow:SetPoint("RIGHT", -6, 0)
	r.line = r:CreateTexture(nil, "ARTWORK")
	r.line:SetHeight(1)
	r.line:SetPoint("LEFT", 6, 0)
	r.line:SetPoint("RIGHT", -6, 0)
	r:SetScript("OnEnter", function(self)
		if m == menu then
			if self.item.submenu then openSub(self) elseif subMenu then subMenu:Hide() end
		end
		if self:IsEnabled() then hot(self, true) end
	end)
	r:SetScript("OnLeave", function(self) hot(self, false) end)
	r:SetScript("OnClick", function(self)
		local it = self.item
		if it.toggle then
			it.toggle()
			if menu and menu:IsShown() then fillMenu(menu) end
			if subMenu and subMenu:IsShown() then fillMenu(subMenu) end
		elseif it.pick then
			UI.CloseMenus()
			it.pick(it.value)
		elseif it.submenu then
			openSub(self)
		end
	end)
	m.rows[i] = r
	return r
end

-- paints m.items into its rows; the width fits the widest row, at least m.least
function fillMenu(m)
	local w, y = m.least or 0, -1
	for i, it in ipairs(m.items) do
		local r = menuRow(m, i)
		r.item, r.value = it, it.value
		local h = it.divider and DIVIDER or ROW
		r:SetHeight(h)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 1, y)
		y = y - h
		local left = it.checked and (BOX + 12) or 6
		r.label:ClearAllPoints()
		r.label:SetJustifyH((it.checked or it.submenu) and "LEFT" or "CENTER")
		r.label:SetPoint("LEFT", left, 0)
		r.label:SetPoint("RIGHT", it.submenu and -18 or -6, 0)
		r.label:SetText(it.divider and "" or it.title or it.text or "")
		if it.title or it.current then r.label:SetTextColor(S.Color("accent"))
		elseif it.disabled then r.label:SetTextColor(S.Color("textDim"))
		else r.label:SetTextColor(S.Color("text")) end
		r.box:SetShown(it.checked ~= nil)
		if it.checked then
			r.box.tick:SetColorTexture(S.Color("accent"))
			r.box.tick:SetShown(it.checked() == true)
		end
		r.arrow:SetText(it.submenu and (m == menu and menu.leftward and "<" or ">") or "")
		r.line:SetShown(it.divider == true)
		if it.divider then r.line:SetColorTexture(S.Color("divider")) end
		r:SetEnabled(not (it.title or it.divider or it.disabled))
		hot(r, false)
		r:Show()
		w = math.max(w, left + (r.label:GetStringWidth() or 0) + (it.submenu and 18 or 6) + 2)
	end
	for i = #m.items + 1, #m.rows do m.rows[i]:Hide() end
	for i = 1, #m.items do m.rows[i]:SetWidth(w - 2) end
	m:SetSize(w, -y + 1)
end

-- Opens HaploBox's menu at owner; the same owner again closes it. items, in order:
-- { title = text } | { divider = true } | { text, checked = fn, toggle = fn } (a tick box;
-- the menu stays open) | { text, submenu = items } (opens beside the row on hover) |
-- { text, value, current, pick = fn(value) } (closes the menu, then picks; accent when
-- current); any of these with disabled = true is greyed and not clickable. opts: width (the least), point, relativePoint, x, y (default: under the owner,
-- left edges together); a menu anchored by a RIGHT point opens its submenu to the left.
-- It closes with its owner, on Esc, on a click outside it and its submenu, and on
-- UI.CloseMenus().
function UI.ShowMenu(owner, items, opts)
	if not menu then
		menu = createMenu("HaploBoxMenu")
		menu:SetScript("OnHide", function(self)
			self.owner = nil
			if subMenu then subMenu:Hide() end
		end)
		UI.CloseOnOutsideClick(menu, function(self) return self.owner, subMenu end)   -- its own button toggles it
	end
	if menu:IsShown() and menu.owner == owner then menu:Hide() return end
	if subMenu then subMenu:Hide() end
	if not owner.hbMenuHooked then
		owner.hbMenuHooked = true
		owner:HookScript("OnHide", function(self) if menu.owner == self then UI.CloseMenus() end end)
	end
	opts = opts or {}
	local point = opts.point or "TOPLEFT"
	menu.items, menu.least, menu.leftward = items, opts.width, point:find("RIGHT") ~= nil
	fillMenu(menu)
	menu:ClearAllPoints()
	menu:SetPoint(point, owner, opts.relativePoint or "BOTTOMLEFT", opts.x or 0, opts.y or -2)
	menu.owner = owner
	menu:Show()
end

-- A dropdown uses the right edge. A directional button centres the same two strokes.
function UI.Chevron(parent, direction)
	local strokes = {}
	local horizontal = direction == "left" or direction == "right"
	for _, side in ipairs({ -1, 1 }) do
		local stroke = parent:CreateTexture(nil, "ARTWORK")
		strokes[side] = stroke
		if horizontal then
			stroke:SetPoint("CENTER", parent, "CENTER", 0, side * 2)
		elseif direction then
			stroke:SetPoint("CENTER", parent, "CENTER", side * 2, 0)
		else
			stroke:SetPoint("CENTER", parent, "RIGHT", -10 + side * 2, 0)
		end
		stroke:SetSize(7, (S.Thick(parent, 2)))
	end
	local function paint(dir, token, alpha)
		local sign = (dir == "up" or dir == "right") and -1 or 1
		for side, stroke in pairs(strokes) do
			stroke:SetRotation(sign * side * math.pi / 4)
			stroke:SetColorTexture(S.Color(token or "textDim"))
			stroke:SetAlpha(alpha or 1)
		end
	end
	paint(direction)
	return paint
end

-- A box showing the current choice and an arrow; a click opens the list of choices.
function UI.Dropdown(parent, w, choices, text, pick)
	local d = UI.Button(parent, "", w or 140, 20)
	d.label:ClearAllPoints()
	d.label:SetPoint("LEFT", 6, 0)
	d.label:SetPoint("RIGHT", -16, 0)
	d.label:SetJustifyH("LEFT")
	UI.Chevron(d)
	d.choices, d.choiceText = choices, text
	-- reads the current choiceText, so an owner may swap the list and its labels
	d.SetValue = function(self, v)
		self.value = v
		local t = self.choiceText
		self:SetText(t and t[v] or (v == nil and "" or tostring(v)))
	end
	d:SetScript("OnClick", function(self)
		local items, t = {}, self.choiceText
		for _, v in ipairs(self.choices) do
			items[#items + 1] = { text = t and t[v] or tostring(v), value = v, current = v == self.value, pick = pick }
		end
		UI.ShowMenu(self, items, { width = self:GetWidth() or 140 })
	end)
	return d
end

-- An input box: flat fill and edge, accent edge while typing. placeholder: grey text
-- while empty and not focused.
function UI.Input(parent, w, placeholder)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 160, 20)
	e:SetAutoFocus(false)
	e:SetFontObject("HaploBoxGameFontHighlight")
	e:SetTextInsets(6, 6, 0, 0)
	S.Border(e, "control", "unknown")
	if placeholder then
		e.placeholder = e:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
		e.placeholder:SetPoint("LEFT", 6, 0)
		e.placeholder:SetText(placeholder)
	end
	local function paint(self)
		edge(self, self.focused and "accent" or "unknown")
		if self.placeholder then self.placeholder:SetShown(not self.focused and (self:GetText() or "") == "") end
	end
	e:HookScript("OnEditFocusGained", function(self) self.focused = true paint(self) end)
	e:HookScript("OnEditFocusLost", function(self) self.focused = false paint(self) end)
	e:HookScript("OnTextChanged", paint)
	e.Paint = paint
	paint(e)
	return e
end

-- ---------------------------------------------------------------- scroll area
-- Plain lines of text (for a HaploBox background) laid out top down in parent from a pool of font strings of size: t:Start()
-- before each layout, t:Add(text, colour, x, width) puts one at x under the last and returns
-- it and its top, t.y is the height so far (a caller may add a gap to it), t:End() hides
-- the lines this layout did not use and returns the height. t.lines is the pool.
function UI.TextLines(parent, size, minHeight)
	local t = { lines = {}, y = 0, n = 0 }
	function t:Start() self.n, self.y = 0, 0 end
	function t:Add(text, colour, x, width)
		self.n = self.n + 1
		local fs = self.lines[self.n]
		if not fs then
			fs = S.Text(parent, size, nil, true)
			fs:SetJustifyH("LEFT")
			self.lines[self.n] = fs
		end
		fs:SetWidth(width)
		fs:SetText(text)
		fs:SetTextColor(unpack(colour))
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", x, -self.y)
		fs:Show()
		local top = self.y
		self.y = self.y + math.max(minHeight, math.ceil(fs:GetStringHeight() or 0) + 2)
		return fs, top
	end
	function t:End()
		for i = self.n + 1, #self.lines do self.lines[i]:Hide() end
		return self.y
	end
	return t
end

-- A scroll frame with the mouse wheel and a thin bar on the right: the thumb shows
-- where you are and can be dragged. The bar hides while everything fits.
function UI.ScrollArea(parent)
	local sf = CreateFrame("ScrollFrame", nil, parent)
	sf:EnableMouseWheel(true)
	local bar = CreateFrame("Slider", nil, sf)
	bar:SetOrientation("VERTICAL")
	bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 10, 0)
	bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 10, 0)
	bar:SetWidth(4)
	bar:EnableMouse(true)
	bar:SetValueStep(1)
	bar.track = fill(bar, "BACKGROUND", S.Color("rowBg"))
	bar.thumb = bar:CreateTexture(nil, "ARTWORK")
	bar.thumb:SetSize(4, 30)
	bar:SetThumbTexture(bar.thumb)
	sf.bar = bar
	local updating = false
	function sf:UpdateBar()
		local range = self:GetVerticalScrollRange() or 0
		bar.thumb:SetColorTexture(S.Color("accent"))
		bar:SetShown(range > 0)
		updating = true
		bar:SetMinMaxValues(0, range)
		bar:SetValue(self:GetVerticalScroll() or 0)
		updating = false
	end
	bar:SetScript("OnValueChanged", function(_, v) if not updating then sf:SetVerticalScroll(v) end end)
	sf:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange() or 0
		local v = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40))
		self:SetVerticalScroll(v)
		self:UpdateBar()
	end)
	sf:SetScript("OnScrollRangeChanged", function(self) self:UpdateBar() end)
	sf:SetScript("OnVerticalScroll", function(self) self:UpdateBar() end)
	return sf
end

-- A horizontal slider from lo to hi in steps of step: a track and an accent thumb.
-- pick(v) runs only for a change the player makes; a SetValue from a refresh does not.
function UI.Slider(parent, w, lo, hi, step, pick)
	local s = CreateFrame("Slider", nil, parent)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(w or 120, 14)
	s:EnableMouse(true)
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s.track = s:CreateTexture(nil, "BACKGROUND")
	s.track:SetPoint("LEFT")
	s.track:SetPoint("RIGHT")
	s.track:SetHeight(4)
	s.track:SetColorTexture(S.Color("rowBg"))
	s.thumb = s:CreateTexture(nil, "ARTWORK")
	s.thumb:SetSize(8, 14)
	s:SetThumbTexture(s.thumb)
	s.Paint = function(self) self.thumb:SetColorTexture(S.Color("accent")) end
	s:SetScript("OnShow", s.Paint)
	s:SetScript("OnValueChanged", function(_, v, byPlayer) if byPlayer then pick(v) end end)
	s:Paint()
	return s
end

-- A small dim title with a line under it across width. Returns the y below it.
function UI.SectionHeader(parent, text, y, width)
	local fs = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalSmall")
	fs:SetPoint("TOPLEFT", 8, y - 8)
	fs:SetText(text:upper())
	fs:SetTextColor(S.Color("textDim"))
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetPoint("TOPLEFT", 8, y - 24)
	line:SetSize(width - 16, 1)
	line:SetColorTexture(S.Color("divider"))
	return y - 32, fs
end

-- ---------------------------------------------------------------- questions
-- HaploBox's own popups, in HaploBox's look: a title, the question and two buttons.
-- One at a time; the others wait in line and show in turn once the shown one is
-- answered, hidden or closed with Esc (no answer). A question with the id of the shown
-- or a waiting one takes that one's place.
local askFrame, asking
local queue = {}      -- questions waiting their turn, oldest first
local quiet = false   -- our own Hide: not an Esc
local hold = 0        -- > 0: between one question and the next (an answer's callback, Esc)
local front           -- in a callback: where its own new questions go (ahead of the line)

-- runs an answer's or a dismissal's callback: its new questions go first, nothing else
-- shows meanwhile, and the next one shows afterwards, also when the callback fails
-- (the error is then raised again)
local function settle(fn, data, value)
	local outer = front
	hold, front = hold + 1, 1
	local ok, err = true, nil
	if fn then ok, err = pcall(fn, data, value) end
	hold, front = hold - 1, outer
	return ok, err
end
local answer   -- below
local function createAsk()
	local f = CreateFrame("Frame", "HaploBoxQuestion", UIParent)
	f:SetSize(380, 110)
	f:SetPoint("TOP", UIParent, "TOP", 0, -150)
	f:SetFrameStrata("FULLSCREEN_DIALOG")  -- above the settings window
	f:EnableMouse(true)
	S.Border(f, "footer", "accent")
	f.title = S.Title(f)
	f.title:SetPoint("TOPLEFT", S.INSET, -S.INSET)
	f.title:SetText("HaploBox")
	f.text = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	f.text:SetPoint("TOPLEFT", S.INSET, -30)
	f.text:SetPoint("RIGHT", f, "RIGHT", -S.INSET, 0)
	f.text:SetJustifyH("LEFT")
	f.yes = UI.Button(f, "Accept", 130)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, S.INSET)
	f.yes:SetScript("OnClick", function() answer(true) end)
	f.no = UI.Button(f, "Decline", 130)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, S.INSET)
	f.no:SetScript("OnClick", function() answer(false) end)
	-- the amount of a money question: gold, silver and copper, numbers only; Enter accepts
	f.money = CreateFrame("Frame", nil, f)
	f.money:SetSize(276, 22)
	f.money:SetPoint("BOTTOM", f, "BOTTOM", 0, 40)
	f.coins = {}
	for i, coin in ipairs({ "Gold", "Silver", "Copper" }) do
		local box = UI.Input(f.money, i == 1 and 120 or 56)
		box:SetNumeric(true)
		box:SetMaxLetters(i == 1 and 7 or 2)
		if i == 1 then box:SetPoint("LEFT") else box:SetPoint("LEFT", f.coins[i - 1].icon, "RIGHT", 8, 0) end
		box.icon = f.money:CreateTexture(nil, "ARTWORK")
		box.icon:SetSize(14, 14)
		box.icon:SetPoint("LEFT", box, "RIGHT", 3, 0)
		box.icon:SetTexture("Interface\\MoneyFrame\\UI-" .. coin .. "Icon")
		box:SetScript("OnEnterPressed", function() answer(true) end)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		f.coins[i] = box
	end
	f.money:Hide()
	-- the text of a text question: Enter accepts, Accept waits for some text
	f.input = UI.Input(f, 276)
	f.input:SetPoint("BOTTOM", f, "BOTTOM", 0, 40)
	f.input:SetScript("OnEnterPressed", function() answer(true) end)
	f.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.input:HookScript("OnTextChanged", function(self)
		if asking and asking.q.input then f.yes:SetEnabled(not asking.waiting and (self:GetText() or "") ~= "") end
	end)
	f.input:Hide()
	f:SetScript("OnHide", function(self)  -- Esc: no answer; the next question after this frame
		-- a parent hide (UIParent during a movie) runs this too, with the frame still shown
		if quiet or self:IsShown() then return end
		local a = asking
		asking = nil
		local ok, err = settle(a and a.q.dismiss, a and a.data)
		hold = hold + 1   -- the next one waits for the next frame, in line
		C_Timer.After(0, function() hold = hold - 1 showNextQuestion() end)
		if not ok then error(err, 0) end
	end)
	f:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxQuestion") end  -- Escape hides it
	askFrame = f
end

local function hideQuietly()
	quiet = true
	askFrame:Hide()
	quiet = false
end

local function present(a)
	asking = a
	askFrame.text:SetText(a.q.text)
	askFrame.yes:SetText(a.q.acceptText or ACCEPT or "Accept")
	askFrame.no:SetText(a.q.declineText or DECLINE or "Decline")
	a.waiting = a.q.delay ~= nil
	askFrame.money:SetShown(a.q.money == true)
	for _, box in ipairs(askFrame.coins) do box:SetText("") end
	if a.q.money then askFrame.coins[1]:SetFocus() end
	askFrame.input:SetShown(a.q.input ~= nil)
	askFrame.input:SetMaxLetters(a.q.input or 0)
	askFrame.input:SetText("")
	if a.q.input then askFrame.input:SetFocus() end
	askFrame.yes:SetEnabled(not a.q.delay and not a.q.input)
	if a.q.delay then
		C_Timer.After(a.q.delay, function()
			a.waiting = nil
			if asking == a then askFrame.yes:SetEnabled(not a.q.input or (askFrame.input:GetText() or "") ~= "") end
		end)
	end
	askFrame:SetHeight(math.max(100, (askFrame.text:GetStringHeight() or 14) + 80 + ((a.q.money or a.q.input) and 30 or 0)))

	edge(askFrame, "accent")
	askFrame:Show()
end

-- the next waiting question, when none is shown
function showNextQuestion()
	if asking or hold > 0 or #queue == 0 or not askFrame then return end
	present(table.remove(queue, 1))
end

-- a replaced question is told (dismiss), unless both carry the same data object
local function replaced(old, new)
	if old.q.dismiss and not (new.data ~= nil and old.data == new.data) then old.q.dismiss(old.data) end
end

-- q: id, text, accept(data, value), decline(data) (a click on the second button), dismiss(data)
-- (hidden without an answer: Esc, or a newer question), acceptText, declineText, data,
-- delay (seconds before the first button can be clicked), money (true: gold, silver and
-- copper boxes under the text, their amount in copper passed to accept as value), input (the
-- most letters: a text box under the text, its text passed to accept as value; Accept and
-- Enter wait for some text).
-- Keep the text short (a few lines): the buttons stay below it.
function UI.Ask(q)
	if not askFrame then createAsk() end
	local item = { which = q.id, text = q.text, data = q.data, q = q }
	if q.id ~= nil and asking and asking.which == q.id then
		local old = asking
		present(item)
		replaced(old, item)
		return
	end
	if q.id ~= nil then
		for i, w in ipairs(queue) do
			if w.which == q.id then
				queue[i] = item
				replaced(w, item)
				return
			end
		end
	end
	if front then   -- asked in a callback: ahead of the line, in its own order
		table.insert(queue, front, item)
		front = front + 1
		return
	end
	if asking or hold > 0 then queue[#queue + 1] = item return end
	present(item)
end

function answer(yes)
	local a = asking
	if not a or (yes and a.waiting) then return end
	local value
	if a.q.money then
		local c = askFrame.coins
		value = (tonumber(c[1]:GetText()) or 0) * 10000 + (tonumber(c[2]:GetText()) or 0) * 100 + (tonumber(c[3]:GetText()) or 0)
	elseif a.q.input then
		value = askFrame.input:GetText() or ""
		if yes and value == "" then return end
	end
	asking = nil
	hideQuietly()
	local ok, err = settle(yes and a.q.accept or (not yes and a.q.decline), a.data, value)
	showNextQuestion()   -- after the answer: its own new question first
	if not ok then error(err, 0) end
end
HB.Test.Answer = answer

-- hides the question with this id (any question without one) without an answer,
-- and drops waiting ones with that id; the next one then shows
function UI.HideAsk(id)
	if asking and (id == nil or asking.which == id) then
		asking = nil
		hideQuietly()
	end
	if id ~= nil then
		for i = #queue, 1, -1 do
			if queue[i].which == id then
				table.remove(queue, i)
				if front and i < front then front = front - 1 end   -- a callback's own question went
			end
		end
	end
	showNextQuestion()
end

function HB.Test.UIAsking() return asking end

-- ---------------------------------------------------------------- arrows
-- An arrow to a place: the guide arrow and the next-node arrow draw theirs with these.
local ARROW_SIZE = 40
local ARROW_ARRIVED = 10   -- yards that count as there
local ARROW_GREEN, ARROW_YELLOW, ARROW_RED, ARROW_GREY = S.COLORS.good, S.COLORS.gold, S.COLORS.bad, S.COLORS.textDim

-- green straight ahead, yellow to the side, red behind
local function arrowColour(turn)
	local a = math.abs(turn)
	if a <= math.rad(30) then return ARROW_GREEN end
	if a <= math.rad(90) then return ARROW_YELLOW end
	return ARROW_RED
end

-- A hidden arrow frame (icon, distance, a grey line under it, .where) at the saved corner
-- posKey (default: top middle, down by top), movable in unlock mode as id and by dragging.
function UI.Arrow(name, posKey, top, id, title)
	local a = CreateFrame("Frame", name, UIParent)
	a:SetSize(110, ARROW_SIZE + 34)
	a:SetFrameStrata("MEDIUM")
	a:SetClampedToScreen(true)
	a:EnableMouse(true)
	a.posKey, a.defaultPoint = posKey, { "TOP", 0, top }
	a.icon = a:CreateTexture(nil, "ARTWORK")
	a.icon:SetSize(ARROW_SIZE, ARROW_SIZE)
	a.icon:SetPoint("TOP", 0, 0)
	a.distance = S.Text(a, 12)
	a.distance:SetPoint("TOP", a.icon, "BOTTOM", 0, -2)
	a.where = S.Text(a, 10)
	a.where:SetPoint("TOP", a.distance, "BOTTOM", 0, -2)
	a.where:SetTextColor(unpack(ARROW_GREY))
	a:Hide()
	HB.Unlock.Register(id, HB.Unlock.CornerElement(title, posKey, function() return a end))
	HB.Unlock.DragBy(a, a, id)
	return a
end

-- Paints an arrow made by UI.Arrow: yards to the target (a text instead: shown grey with
-- no direction; nil: "?") and the turn to it (nil: the facing is not known). Within 10
-- yards of a target that counts as reached (atPlace) it shows a check. With seconds (the
-- time to get there) the yards or the text are followed by that time ("81 yd 0:12").
-- blizzard: guide-arrow-frame
function UI.PaintArrow(a, yards, turn, atPlace, seconds)
	local icon = a.icon
	local eta = type(seconds) == "number" and seconds >= 0 and " " .. HB.MinSec(math.ceil(seconds)) or ""
	if type(yards) ~= "number" then
		icon:Hide()
		a.distance:SetText((yards or "?") .. eta)
		a.distance:SetTextColor(unpack(ARROW_GREY))
		return
	end
	local text = math.floor(yards + 0.5) .. " yd"
	if atPlace and yards <= ARROW_ARRIVED then
		a.distance:SetText(text)
		icon:SetAtlas("common-icon-checkmark")
		icon:SetRotation(0)
		icon:SetVertexColor(unpack(ARROW_GREEN))
		icon:Show()
		a.distance:SetTextColor(unpack(ARROW_GREEN))
		return
	end
	a.distance:SetText(text .. eta)
	if not turn then   -- no facing: no direction rather than an old one
		icon:Hide()
		a.distance:SetTextColor(unpack(ARROW_GREY))
		return
	end
	local colour = arrowColour(turn)
	icon:SetAtlas("Navigation-Tracked-Arrow")
	icon:SetRotation(turn)
	icon:SetVertexColor(unpack(colour))
	icon:Show()
	a.distance:SetTextColor(unpack(colour))
end
