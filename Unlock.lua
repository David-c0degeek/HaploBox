-- Unlock mode: one place to move every HaploBox frame on screen. A faint grid, one
-- mover per frame (drag it, arrow keys nudge, right-click puts it back), snapping to
-- the grid and to the other frames, and a banner with Grid, Snap, Reset all and Done.
-- Frames register with HB.Unlock.Register; each keeps its position in its own saved
-- format. Not in combat: it refuses to open, and closes when combat starts.
local HB = HaploBox
local S, UI = HB.Style, HB.UI

local U = {}
HB.Unlock = U

local GRID, LINES, SNAP = 8, 32, 8  -- snap grid, grid lines and snap distance (UI units)
local elements, order = {}, {}
local movers = {}
local active, selected = false, nil
local grid, banner
U.grid, U.snap = true, true  -- banner switches, this session only

-- id: a unique name. el: { title, frame = fn() -> frame or nil, place = fn(left, top)
-- in UIParent units (the element saves it in its own format and moves its frame),
-- reset = fn(), preview = fn(on) to show the frame while unlocked (optional),
-- resize = { start, drag(dx, dy), stop, cancel } (optional) }.
function U.Register(id, el)
	assert(not elements[id], "unlock element " .. tostring(id) .. " is already registered")
	el.id = id
	elements[id] = el
	order[#order + 1] = el
end

function U.IsActive() return active end
function U.Mover(id) return movers[id] end
function U.Banner() return banner end
function U.Grid() return grid end

-- a frame's rectangle in UIParent units, or nil
local function rectOf(f)
	if not f then return nil end
	local l, b, w, h = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight()
	if not (l and b and w and h) then return nil end
	local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	return l * k, b * k, w * k, h * k
end

local function lay(m)
	local l, b, w, h = rectOf(m.el.frame())
	if not l then
		w, h = 140, 40
		l, b = (UIParent:GetWidth() or 0) / 2 - w / 2, (UIParent:GetHeight() or 0) / 2
	end
	m:ClearAllPoints()
	m:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
	m:SetSize(math.max(w, 24), math.max(h, 16))
end

local function paint(m)
	local r, g, b = S.Color("accent")
	m.fill:SetColorTexture(r, g, b, m == selected and 0.40 or 0.22)
	UI.Edge(m, "accent")
end

-- ---------------------------------------------------------------- snapping
-- The top-left corner a drop at (l, t) snaps to: an edge or centre of another mover
-- or the screen centre within SNAP, else the grid. Off: where it was dropped.
local function snapped(m, l, t)
	if not U.snap then return l, t end
	local w, h = m:GetWidth(), m:GetHeight()
	local bx, by
	local function tryX(nl) if math.abs(nl - l) <= SNAP and (not bx or math.abs(nl - l) < math.abs(bx - l)) then bx = nl end end
	local function tryY(nt) if math.abs(nt - t) <= SNAP and (not by or math.abs(nt - t) < math.abs(by - t)) then by = nt end end
	for _, o in pairs(movers) do
		if o ~= m and o:IsShown() then
			local ol, ot, ow, oh = o:GetLeft(), o:GetTop(), o:GetWidth(), o:GetHeight()
			if ol and ot then
				tryX(ol) tryX(ol + ow) tryX(ol - w) tryX(ol + ow - w) tryX(ol + ow / 2 - w / 2)
				tryY(ot) tryY(ot - oh) tryY(ot + h) tryY(ot - oh + h) tryY(ot - oh / 2 + h / 2)
			end
		end
	end
	local cx, cy = (UIParent:GetWidth() or 0) / 2, (UIParent:GetHeight() or 0) / 2
	tryX(cx - w / 2)
	tryY(cy + h / 2)
	-- the grid starts at the screen centre, like the lines drawn
	return bx or cx + math.floor((l - cx) / GRID + 0.5) * GRID, by or cy + math.floor((t - cy) / GRID + 0.5) * GRID
end

-- the element takes the new corner; the mover follows its frame
local function commit(m, l, t)
	m.el.place(l, t)
	lay(m)
end

local function select(m)
	local old = selected
	selected = m
	for _, o in pairs(movers) do o:EnableKeyboard(o == m) end
	if old then paint(old) end
	if m then paint(m) end
end

-- ---------------------------------------------------------------- movers
local NUDGE = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

local function resizeGrip(m)
	local g = CreateFrame("Button", nil, m)
	g:SetSize(12, 12)
	g:SetPoint("BOTTOMRIGHT", -1, 1)
	g.tex = g:CreateTexture(nil, "OVERLAY")
	g.tex:SetAllPoints()
	g:SetScript("OnMouseDown", function(self)
		if InCombatLockdown() then return end
		local s = UIParent:GetEffectiveScale() or 1
		local x, y = GetCursorPosition()
		self.start = { x = x / s, y = y / s, s = s }
		self.resizing = true
		m.el.resize.start()
		self:SetScript("OnUpdate", function()
			if InCombatLockdown() then return end
			local cx, cy = GetCursorPosition()
			m.el.resize.drag(cx / self.start.s - self.start.x, cy / self.start.s - self.start.y)
			lay(m)
		end)
	end)
	g:SetScript("OnMouseUp", function(self)
		if not self.resizing then return end
		self:SetScript("OnUpdate", nil)
		self.resizing = false
		-- released after combat started: back to the size before, applied after combat
		if InCombatLockdown() then m.el.resize.cancel() else m.el.resize.stop() end
		lay(m)
	end)
	m.grip = g
end

local function createMover(el)
	local m = CreateFrame("Button", nil, UIParent)
	m.el = el
	m:SetFrameStrata("FULLSCREEN_DIALOG")
	m:SetMovable(true)
	m:SetClampedToScreen(true)
	m:EnableMouse(true)
	m:RegisterForDrag("LeftButton")
	m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	m.fill = m:CreateTexture(nil, "BACKGROUND")
	m.fill:SetAllPoints()
	S.Border(m, "none", "accent")
	m.label = m:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlight")
	m.label:SetPoint("CENTER")
	m.label:SetText(el.title)
	m:SetScript("OnDragStart", function(self)
		if InCombatLockdown() then return end
		select(self)
		self.dragging = true
		self:StartMoving()
	end)
	m:SetScript("OnDragStop", function(self)
		if not self.dragging then return end
		self.dragging = false
		self:StopMovingOrSizing()
		-- a release that comes after combat started moves nothing: the frame may be protected
		if InCombatLockdown() then lay(self) return end
		local l, t = self:GetLeft(), self:GetTop()
		if l and t then commit(self, snapped(self, l, t)) end
	end)
	m:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			if InCombatLockdown() then return end
			self.el.reset()
			lay(self)
		else
			select(self)
		end
	end)
	m:SetScript("OnKeyDown", function(self, key)
		-- the game restricts SetPropagateKeyboardInput in combat; unlock mode closes then
		if InCombatLockdown() then return end
		local d = NUDGE[key]
		if not d then
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
			return
		end
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		local step = IsShiftKeyDown() and 10 or 1
		local l, t = self:GetLeft(), self:GetTop()
		if l and t then commit(self, l + d[1] * step, t + d[2] * step) end
	end)
	m:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.el.title)
		GameTooltip:AddLine("Drag to move. Click, then arrow keys nudge (Shift: 10). Right-click: back to where it starts."
			.. (self.el.resize and " Drag the corner to resize." or ""), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	if el.resize then resizeGrip(m) end
	m:Hide()
	movers[el.id] = m
	return m
end

-- Stops every drag and resize without saving it: the frames stay where they were last
-- placed, a resize goes back to its size before the drag.
local function cancelGestures()
	for _, m in pairs(movers) do
		if m.dragging then
			m.dragging = false
			m:StopMovingOrSizing()
		end
		if m.grip and m.grip.resizing then
			m.grip:SetScript("OnUpdate", nil)
			m.grip.resizing = false
			m.el.resize.cancel()
		end
		m:EnableKeyboard(false)
	end
	selected = nil
end

-- ---------------------------------------------------------------- grid and banner
local function createGrid()
	grid = CreateFrame("Frame", nil, UIParent)
	grid:SetAllPoints(UIParent)
	grid:SetFrameStrata("BACKGROUND")
	grid.lines = {}
	local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	local function line(x, y, lw, lh, centre)
		local t = grid:CreateTexture(nil, "ARTWORK")
		t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
		t:SetSize(lw, lh)
		t.centre = centre
		grid.lines[#grid.lines + 1] = t
	end
	for i = 0, math.ceil(w / 2 / LINES) do
		line(w / 2 + i * LINES, 0, 1, h, i == 0)
		if i > 0 then line(w / 2 - i * LINES, 0, 1, h) end
	end
	for i = 0, math.ceil(h / 2 / LINES) do
		line(0, h / 2 + i * LINES, w, 1, i == 0)
		if i > 0 then line(0, h / 2 - i * LINES, w, 1) end
	end
	grid:Hide()
end

local function paintGrid()
	local r, g, b = S.Color("accent")
	for _, t in ipairs(grid.lines) do
		if t.centre then t:SetColorTexture(r, g, b, 0.5) else t:SetColorTexture(1, 1, 1, 0.07) end
	end
end

local function switch(parent, text, x, get, set)
	local t = UI.Toggle(parent)
	t:SetPoint("BOTTOMLEFT", x, 12)
	local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	l:SetPoint("LEFT", t, "RIGHT", 6, 0)
	l:SetText(text)
	t:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	t:SetChecked(get())
	return t
end

local function createBanner()
	banner = CreateFrame("Frame", "HaploBoxUnlockBanner", UIParent)
	banner:SetSize(460, 74)
	banner:SetPoint("TOP", 0, -24)
	banner:SetFrameStrata("FULLSCREEN_DIALOG")
	banner:EnableMouse(true)
	S.Border(banner, "bg", "accent")
	banner.title = banner:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalLarge")
	banner.title:SetPoint("TOPLEFT", 12, -10)
	banner.title:SetText("HaploBox unlock mode")
	local hint = banner:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	hint:SetPoint("TOPLEFT", banner.title, "BOTTOMLEFT", 0, -4)
	hint:SetText("Drag a frame. Arrow keys nudge it, right-click puts it back.")
	banner.gridSwitch = switch(banner, "Grid", 12, function() return U.grid end, function(on)
		U.grid = on
		grid:SetShown(on)
	end)
	banner.snapSwitch = switch(banner, "Snap", 90, function() return U.snap end, function(on) U.snap = on end)
	banner.done = UI.Button(banner, "Done", 80, 22)
	banner.done:SetPoint("BOTTOMRIGHT", -10, 10)
	banner.done:SetScript("OnClick", function() U.Close() end)
	banner.done.highlight = true
	banner.done:Paint()
	banner.reset = UI.Button(banner, "Reset all", 90, 22)
	banner.reset:SetPoint("RIGHT", banner.done, "LEFT", -8, 0)
	banner.reset:SetScript("OnClick", function() U.ResetAll() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxUnlockBanner") end  -- Esc closes it
	banner:SetScript("OnHide", function() if active then U.Close() end end)
	banner:Hide()
end

-- ---------------------------------------------------------------- open and close
function U.Open()
	if active then return true end
	if InCombatLockdown() then HB.print("unlock mode: not in combat") return false end
	if not grid then createGrid() end
	if not banner then createBanner() end
	active = true
	for _, el in ipairs(order) do if el.preview then el.preview(true) end end
	for _, el in ipairs(order) do
		local m = movers[el.id] or createMover(el)
		lay(m)
		paint(m)
		if m.grip then m.grip.tex:SetColorTexture(S.Color("accent")) end
		m:Show()
	end
	paintGrid()
	grid:SetShown(U.grid)
	UI.Edge(banner, "accent")
	banner.title:SetTextColor(S.Color("accent"))
	banner:Show()
	return true
end

function U.Close()
	if not active then return end
	cancelGestures()
	active = false
	for _, m in pairs(movers) do m:Hide() end
	if grid then grid:Hide() end
	if banner and banner:IsShown() then banner:Hide() end
	for _, el in ipairs(order) do if el.preview then el.preview(false) end end
end

function U.Toggle() if active then U.Close() else U.Open() end end

function U.ResetAll()
	if InCombatLockdown() then return end
	for _, el in ipairs(order) do
		el.reset()
		if movers[el.id] then lay(movers[el.id]) end
	end
end

-- combat closes it: protected frames cannot move in combat
local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function()
	if active then
		U.Close()
		HB.print("unlock mode closed: combat started")
	end
end)
pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_DISABLED")
