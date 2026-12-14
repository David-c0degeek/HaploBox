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

-- the border's colour: a colour token or "accent"
local function edge(frame, token)
	local b = frame.hbBorder
	if not b then return end
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do b[side]:SetColorTexture(S.Color(token)) end
end
UI.Edge = edge

local function label(frame, template)
	local fs = frame:CreateFontString(nil, "ARTWORK", template or "HaploBoxGameFontHighlight")
	fs:SetPoint("LEFT", 6, 0)
	fs:SetPoint("RIGHT", -6, 0)
	fs:SetWordWrap(false)
	return fs
end

-- A flat button: dark fill, one-pixel edge; accent edge and text while the mouse is on it.
-- name: an optional global frame name. A caller that wants a tooltip adds it with
-- UI.Hover, which hooks, so the hover paint stays.
function UI.Button(parent, text, w, h, name)
	local b = CreateFrame("Button", name, parent)
	b:SetSize(w or 120, h or 22)
	S.Border(b, "footer", "unknown")
	b.label = label(b)
	b.label:SetJustifyH("CENTER")
	b.SetText = function(self, t) self.label:SetText(t) self.text = t end
	b.GetText = function(self) return self.text end
	b:SetText(text or "")
	b.highlight = false
	b.Paint = function(self)
		local hot = self.hover or self.highlight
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

-- a tooltip while the mouse is over f: tip(f) shows it on enter, and the caller calls it again
-- when it repaints f under the mouse (f.hover, a reused row now holding another entry); it goes
-- when the mouse leaves or f hides. A widget's own enter and leave (a button's hover paint) stay.
local function unhover(f)
	f.hover = false
	if GameTooltip:IsOwned(f) then GameTooltip:Hide() end
end

function UI.Hover(f, tip)
	local function on(k, fn)
		if f:GetScript(k) then f:HookScript(k, fn) else f:SetScript(k, fn) end
	end
	on("OnEnter", function(self) self.hover = true tip(self) end)
	on("OnLeave", unhover)
	on("OnHide", unhover)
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
		if it.divider then r.line:SetColorTexture(S.Color("unknown")) end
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

-- A box showing the current choice and an arrow; a click opens the list of choices.
function UI.Dropdown(parent, w, choices, text, pick)
	local d = UI.Button(parent, "", w or 140, 20)
	d.label:ClearAllPoints()
	d.label:SetPoint("LEFT", 6, 0)
	d.label:SetPoint("RIGHT", -16, 0)
	d.label:SetJustifyH("LEFT")
	local arrow = d:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	arrow:SetPoint("RIGHT", -6, 0)
	arrow:SetText("v")
	d.arrow = arrow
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
	S.Border(e, "footer", "unknown")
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

-- A scrolled tree of rows of one height. nodes = { { key, children = { ... }, collapsible },
-- ... } are shown in order with their depth; a collapsible node's children hide while
-- list.collapsed[key] is set (opts.collapsed: a table the caller keeps, else the list's).
-- Only the rows in view exist, reused as it scrolls (the wheel and bar of UI.ScrollArea).
-- opts = { rowHeight, make = fn(row) once per row, fill = fn(row, node, depth) }.
function UI.TreeList(parent, opts)
	local list = UI.ScrollArea(parent)
	local content = CreateFrame("Frame", nil, list)
	list:SetScrollChild(content)
	local h = opts.rowHeight
	list.rows, list.flat, list.collapsed = {}, {}, opts.collapsed or {}
	local function walk(nodes, depth)
		for _, node in ipairs(nodes) do
			list.flat[#list.flat + 1] = { node = node, depth = depth }
			if node.children and not (node.collapsible and list.collapsed[node.key]) then walk(node.children, depth + 1) end
		end
	end
	function list:Layout()
		local first = math.floor((self:GetVerticalScroll() or 0) / h) + 1
		local count = math.ceil((self:GetHeight() or 0) / h) + 1
		for k = 1, math.max(count, #self.rows) do
			local item, row = self.flat[first + k - 1], self.rows[k]
			if k <= count and item then
				if not row then
					row = CreateFrame("Button", nil, content)
					row:SetHeight(h)
					opts.make(row)
					self.rows[k] = row
				end
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(first + k - 2) * h)
				row:SetPoint("RIGHT", content, "RIGHT")
				row.node, row.depth = item.node, item.depth
				opts.fill(row, item.node, item.depth)
				row:Show()
			elseif row then
				row:Hide()
			end
		end
	end
	function list:SetNodes(nodes)
		self.nodes = nodes
		self.flat = {}
		walk(nodes, 0)
		content:SetSize(self:GetWidth() or 1, math.max(1, #self.flat * h))
		local most = math.max(0, #self.flat * h - (self:GetHeight() or 0))
		if (self:GetVerticalScroll() or 0) > most then self:SetVerticalScroll(most) end
		self:Layout()
		self:UpdateBar()
	end
	function list:Toggle(key)
		self.collapsed[key] = not self.collapsed[key] or nil
		self:SetNodes(self.nodes)
	end
	list:HookScript("OnVerticalScroll", function(self) self:Layout() end)
	list:HookScript("OnSizeChanged", function(self) if self.nodes then self:SetNodes(self.nodes) end end)
	return list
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
	line:SetColorTexture(S.Color("unknown"))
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
	f.title = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormal")
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.title:SetText("HaploBox")
	f.text = f:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	f.text:SetPoint("TOPLEFT", 12, -30)
	f.text:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	f.text:SetJustifyH("LEFT")
	f.yes = UI.Button(f, "Accept", 130, 22)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 10)
	f.yes:SetScript("OnClick", function() answer(true) end)
	f.no = UI.Button(f, "Decline", 130, 22)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 10)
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
	f:SetScript("OnHide", function()  -- Esc: no answer; the next question after this frame
		if quiet then return end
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

-- q: id, text, accept(data, value), decline(data) (a click on the second button), dismiss(data)
-- (hidden without an answer: Esc, or a newer question), acceptText, declineText, data,
-- delay (seconds before the first button can be clicked), money (true: gold, silver and
-- copper boxes under the text, their amount in copper passed to accept as value), input (the
-- most letters: a text box under the text, its text passed to accept as value; Accept and
-- Enter wait for some text).
-- Keep the text short (a few lines): the buttons stay below it.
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
	askFrame.title:SetTextColor(S.Color("accent"))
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
