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
-- Also returns the line each axis lines up with (gx, gy), nil on the grid.
local function snapped(m, l, t)
	if not U.snap then return l, t end
	local w, h = m:GetWidth(), m:GetHeight()
	local bx, by, gx, gy
	-- nl: the corner that lines up, line: where the shared edge or centre is
	local function tryX(nl, line)
		if math.abs(nl - l) <= SNAP and (not bx or math.abs(nl - l) < math.abs(bx - l)) then bx, gx = nl, line end
	end
	local function tryY(nt, line)
		if math.abs(nt - t) <= SNAP and (not by or math.abs(nt - t) < math.abs(by - t)) then by, gy = nt, line end
	end
	for _, o in pairs(movers) do
		if o ~= m and o:IsShown() then
			local ol, ot, ow, oh = o:GetLeft(), o:GetTop(), o:GetWidth(), o:GetHeight()
			if ol and ot then
				tryX(ol, ol) tryX(ol + ow, ol + ow) tryX(ol - w, ol) tryX(ol + ow - w, ol + ow)
				tryX(ol + ow / 2 - w / 2, ol + ow / 2)
				tryY(ot, ot) tryY(ot - oh, ot - oh) tryY(ot + h, ot) tryY(ot - oh + h, ot - oh)
				tryY(ot - oh / 2 + h / 2, ot - oh / 2)
			end
		end
	end
	local cx, cy = (UIParent:GetWidth() or 0) / 2, (UIParent:GetHeight() or 0) / 2
	tryX(cx - w / 2, cx)
	tryY(cy + h / 2, cy)
	-- the grid starts at the screen centre, like the lines drawn
	return bx or cx + math.floor((l - cx) / GRID + 0.5) * GRID, by or cy + math.floor((t - cy) / GRID + 0.5) * GRID, gx, gy
end

-- ---------------------------------------------------------------- guides
-- While a frame is dragged: faint lines along its edges and a red line where it
-- will line up with another frame or the screen centre (like Blizzard's Edit Mode).
local guides
local function guideLine(vertical, r, g, b, a)
	local t = guides:CreateTexture(nil, "OVERLAY")
	t:SetColorTexture(r, g, b, a)
	t.vertical = vertical
	t:Hide()
	return t
end

local function placeLine(t, at)
	t:ClearAllPoints()
	if t.vertical then
		t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at, 0)
		t:SetSize(1, UIParent:GetHeight() or 0)
	else
		t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, at)
		t:SetSize(UIParent:GetWidth() or 0, 1)
	end
	t:Show()
end

local function hideGuides()
	if not guides then return end
	for _, t in pairs(guides.lines) do t:Hide() end
end

local function showGuides(m)
	if not guides then
		guides = CreateFrame("Frame", nil, UIParent)
		guides:SetAllPoints(UIParent)
		guides:SetFrameStrata("FULLSCREEN_DIALOG")
		guides.lines = {
			left = guideLine(true, 1, 1, 1, 0.25), right = guideLine(true, 1, 1, 1, 0.25),
			top = guideLine(false, 1, 1, 1, 0.25), bottom = guideLine(false, 1, 1, 1, 0.25),
			x = guideLine(true, 1, 0.15, 0.15, 0.9), y = guideLine(false, 1, 0.15, 0.15, 0.9),
		}
	end
	hideGuides()
	if not U.snap then return end
	local l, t, w, h = m:GetLeft(), m:GetTop(), m:GetWidth(), m:GetHeight()
	if not (l and t) then return end
	local L = guides.lines
	placeLine(L.left, l) placeLine(L.right, l + w) placeLine(L.top, t) placeLine(L.bottom, t - h)
	local _, _, gx, gy = snapped(m, l, t)
	if gx then placeLine(L.x, gx) end
	if gy then placeLine(L.y, gy) end
end
U.Guides = function() return guides and guides.lines end

-- the element takes the new corner; the mover follows its frame
local function commit(m, l, t)
	m.el.place(l, t)
	lay(m)
end

local function stopHold(m) if m then m.held, m.holdTime, m.heldFor = nil, nil, nil end end

local function select(m)
	local old = selected
	stopHold(old)
	selected = m
	for _, o in pairs(movers) do o:EnableKeyboard(o == m) end
	if old then paint(old) end
	if m then paint(m) end
end

-- ---------------------------------------------------------------- movers
local NUDGE = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local REPEAT_DELAY, REPEAT_STEP = 0.35, 0.04  -- a held arrow key: first repeat, then every step
local FAST_AFTER, FAST_STEP = 2, 3  -- held this many seconds: plain steps grow to FAST_STEP

-- one step (Shift: ten) in direction d; fast: a key held for a while
local function nudge(m, d, fast)
	local step = IsShiftKeyDown() and 10 or (fast and FAST_STEP or 1)
	local l, t = m:GetLeft(), m:GetTop()
	if l and t then commit(m, l + d[1] * step, t + d[2] * step) end
end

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
		stopHold(self)
		self.dragging = true
		self:StartMoving()
	end)
	m:SetScript("OnDragStop", function(self)
		if not self.dragging then return end
		self.dragging = false
		self:StopMovingOrSizing()
		hideGuides()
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
		if self.dragging then return end
		nudge(self, d)
		self.held, self.holdTime, self.heldFor = key, 0, 0  -- held down: repeats after REPEAT_DELAY
	end)
	m:SetScript("OnKeyUp", function(self, key) if self.held == key then stopHold(self) end end)
	-- runs every frame: repeats a held arrow key, draws guides while dragging
	m:SetScript("OnUpdate", function(self, elapsed)
		if InCombatLockdown() then return end
		if self.dragging then showGuides(self) return end
		if not self.held then return end
		self.holdTime = self.holdTime + (elapsed or 0)
		self.heldFor = self.heldFor + (elapsed or 0)
		local n = 0
		while self.held and self.holdTime >= REPEAT_DELAY and n < 5 do  -- at most 5 steps after a stutter
			self.holdTime = self.holdTime - REPEAT_STEP
			nudge(self, NUDGE[self.held], self.heldFor >= FAST_AFTER)
			n = n + 1
		end
		if n == 5 then self.holdTime = REPEAT_DELAY - REPEAT_STEP end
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
		stopHold(m)
		m:EnableKeyboard(false)
	end
	hideGuides()
	selected = nil
end

-- ---------------------------------------------------------------- grid and banner
-- Lays the grid lines out for the screen size now; textures are reused, spares hidden.
-- Called again when unlock mode opens after a resolution or UI scale change.
local function layoutGrid()
	local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	grid.w, grid.h = w, h
	local n = 0
	local function line(x, y, lw, lh, centre)
		n = n + 1
		local t = grid.lines[n]
		if not t then
			t = grid:CreateTexture(nil, "ARTWORK")
			grid.lines[n] = t
		end
		t:ClearAllPoints()
		t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
		t:SetSize(lw, lh)
		t.centre = centre or nil
		t:Show()
	end
	for i = 0, math.ceil(w / 2 / LINES) do
		line(w / 2 + i * LINES, 0, 1, h, i == 0)
		if i > 0 then line(w / 2 - i * LINES, 0, 1, h) end
	end
	for i = 0, math.ceil(h / 2 / LINES) do
		line(0, h / 2 + i * LINES, w, 1, i == 0)
		if i > 0 then line(0, h / 2 - i * LINES, w, 1) end
	end
	for i = n + 1, #grid.lines do grid.lines[i]:Hide() end
end

local function createGrid()
	grid = CreateFrame("Frame", nil, UIParent)
	grid:SetAllPoints(UIParent)
	grid:SetFrameStrata("BACKGROUND")
	grid.lines = {}
	layoutGrid()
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
	if not grid then createGrid()
	elseif grid.w ~= (UIParent:GetWidth() or 0) or grid.h ~= (UIParent:GetHeight() or 0) then layoutGrid() end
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
	-- a profile switch that waited for unlock mode, looked at again after the cleanup
	-- (in combat it waits for the end of combat)
	if HB.Profiles and HB.Profiles.Waiting() then HB.Profiles.Check() end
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
