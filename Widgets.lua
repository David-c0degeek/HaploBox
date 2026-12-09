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
-- HookScript, so the hover paint stays.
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
	-- repaint on an enable change, so a disabled button looks dimmed and a re-enabled one does not
	for _, method in ipairs({ "SetEnabled", "Enable", "Disable" }) do
		local original = b[method]
		if original then b[method] = function(self, ...) original(self, ...) self:Paint() end end
	end
	b:Paint()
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

local function createMenu()
	menu = CreateFrame("Frame", "HaploBoxMenu", UIParent)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:Hide()
	S.Border(menu, "bg", "accent")
	menu.rows = {}
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxMenu") end
	menu:SetScript("OnHide", function(self) self.owner = nil end)
	UI.CloseOnOutsideClick(menu, function(self) return self.owner end)   -- its own button toggles it
end

function UI.CloseMenus() if menu and menu:IsShown() then menu:Hide() end end
function UI.OpenMenu() return menu and menu:IsShown() and menu or nil end

-- choices: list of values; text: value -> shown text; current: value; pick(value)
local function openMenu(owner, choices, text, current, pick)
	if not menu then createMenu() end
	if menu:IsShown() and menu.owner == owner then menu:Hide() return end
	local w = owner:GetWidth() or 140
	for i, v in ipairs(choices) do
		local row = menu.rows[i]
		if not row then
			row = CreateFrame("Button", nil, menu)
			row:SetHeight(20)
			row.bg = fill(row, "BACKGROUND", 0, 0, 0, 0)
			row.label = label(row)
			row:SetScript("OnEnter", function(self) local r, g, b = S.Color("accent") self.bg:SetColorTexture(r, g, b, 0.25) end)
			row:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0, 0, 0, 0) end)
			row:SetScript("OnClick", function(self)
				menu:Hide()
				self.pick(self.value)
			end)
			menu.rows[i] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 20)
		row:SetWidth(w - 2)
		row.value, row.pick = v, pick
		row.label:SetText(text and text[v] or tostring(v))
		if v == current then row.label:SetTextColor(S.Color("accent")) else row.label:SetTextColor(S.Color("text")) end
		row:Show()
	end
	for i = #choices + 1, #menu.rows do menu.rows[i]:Hide() end
	menu:SetSize(w, #choices * 20 + 2)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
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
	d:SetScript("OnClick", function(self) openMenu(self, self.choices, self.choiceText, self.value, pick) end)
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
local function settle(fn, data)
	local outer = front
	hold, front = hold + 1, 1
	local ok, err = true, nil
	if fn then ok, err = pcall(fn, data) end
	hold, front = hold - 1, outer
	return ok, err
end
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
	f.yes:SetScript("OnClick", function() UI.Answer(true) end)
	f.no = UI.Button(f, "Decline", 130, 22)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 10)
	f.no:SetScript("OnClick", function() UI.Answer(false) end)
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

-- q: id, text, accept(data), decline(data) (a click on the second button), dismiss(data)
-- (hidden without an answer: Esc, or a newer question), acceptText, declineText, data.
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
	askFrame:SetHeight(math.max(100, (askFrame.text:GetStringHeight() or 14) + 80))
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

function UI.Answer(yes)
	local a = asking
	if not a then return end
	asking = nil
	hideQuietly()
	local ok, err = settle(yes and a.q.accept or (not yes and a.q.decline), a.data)
	showNextQuestion()   -- after the answer: its own new question first
	if not ok then error(err, 0) end
end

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
