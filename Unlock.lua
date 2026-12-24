-- Unlock mode: one place to move every HaploBox frame on screen. A faint grid, one
-- mover per frame (drag it, arrow keys nudge, right-click puts it back), snapping to
-- the grid and to the other frames, and a banner with Grid, Snap, Layout (which window's
-- layout is shown and edited), Undo, Reset all and Done.
-- Frames register with HB.Unlock.Register; each keeps its position in its own saved
-- format. Not in combat: it refuses to open, and closes when combat starts.
local HB = HaploBox
local resetAll
local editLayout
local S, UI = HB.Style, HB.UI

local U = {}
HB.Unlock = U

local GRID, LINES, SNAP = 8, 32, 8  -- snap grid, grid lines and snap distance (UI units)
local elements, order = {}, {}
local movers = {}
local active, selected = false, nil
local grid, banner
local LAYOUT_TEXT = { main = "Main view", tank = "Follower view: tank", healer = "Follower view: healer", dps = "Follower view: damage" }
local gridOn = true  -- the banner's Grid switch, this session only
U.snap = true     -- the banner's Snap switch, this session only (meter windows dock only with it)
local undo        -- below

-- id: a unique name. el: { title, frame = fn() -> frame or nil, place = fn(left, top, how)
-- in UIParent units (the element saves it in its own format and moves its frame; how:
-- "drop" after a drag, "nudge" for an arrow key), reset = fn(), preview = fn(on) to
-- show the frame while unlocked (optional), resize = { start, drag(dx, dy), stop,
-- cancel } (optional), keys = list or fn() -> list of HB.layout keys the element saves
-- and apply = fn() that re-reads them (both for Undo), unit = fn() -> set of element
-- ids moved together with it (optional), extra = { text, shown = fn(), click = fn() }:
-- a small button on its mover (optional) }.
function U.Register(id, el)
	assert(not elements[id], "unlock element " .. tostring(id) .. " is already registered")
	el.id = id
	elements[id] = el
	order[#order + 1] = el
end

-- A window kept at a saved top-left corner: w.posKey names the HB.layout key holding
-- { left, top } in UIParent units, w.defaultPoint = { point, x, y } on UIParent while
-- none is saved. PlaceWindow puts it there (also after a profile change).
function U.PlaceWindow(w)
	-- a drag in progress ends without saving (a layout change while held)
	if w.dragLayout then
		w.dragLayout = nil
		w:StopMovingOrSizing()
	end
	w:ClearAllPoints()
	local p = HB.layout[w.posKey]
	if type(p) == "table" and p[1] and p[2] then
		w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	else
		w:SetPoint(w.defaultPoint[1], UIParent, w.defaultPoint[1], w.defaultPoint[2], w.defaultPoint[3])
	end
	if w.sizeKey then
		local s, d = HB.layout[w.sizeKey], w.defaultSize
		w:SetSize(s and s[1] or d[1], s and s[2] or d[2])
		if w.onSize then w.onSize(w) end
	end
end

-- The unlock element of a frame kept at a saved corner (its posKey and defaultPoint, as
-- PlaceWindow reads them); get() returns the frame, nil while it is not built. The
-- default preview shows a hidden frame while unlocked; extra's fields replace defaults.
function U.CornerElement(title, posKey, get, extra)
	local function put() local f = get() if f then U.PlaceWindow(f) end end
	local el = {
		title = title,
		frame = get,
		place = function(left, top) HB.layout[posKey] = { left, top } put() end,
		reset = function() HB.Profiles.ResetLayout({ posKey }) put() end,
		keys = { posKey },
		apply = put,
		preview = function(on)
			local w = get()
			if not w then return end
			if on then w.previewing = not w:IsShown() w:Show()
			elseif w.previewing then w.previewing = nil w:Hide() end
		end,
	}
	for k, v in pairs(extra or {}) do el[k] = v end
	return el
end

-- A corner on whole screen pixels, so one-pixel edges of frames that share a line meet.
-- A place saved before is on a pixel from its next move on.
local function onPixels(left, top)
	local px = S.Pixel()
	return math.floor(left / px + 0.5) * px, math.floor(top / px + 0.5) * px
end

-- a drag of DragBy's frame ends as a drop; nothing when none is held (ended by a layout
-- change or a hide)
local function endDrag(frame)
	if not frame.dragLayout then return end
	frame:StopMovingOrSizing()
	local same = frame.dragLayout == HB.layout
	frame.dragLayout = nil
	local el = elements[frame.dragId]
	local l, b, _, h = U.RectOf(frame)
	-- back to its saved place first: place() measures a unit's move from there
	el.apply()
	if same and l then
		local left, top = onPixels(l, b + h)
		el.place(left, top, "drop")
	end
end

-- Drag frame by handle (the frame itself, or its title) outside unlock mode too; the drop
-- goes to unlock element id's place(left, top, "drop"), so it is saved as an unlock move
-- saves it. A layout change or a hide while held drops the move without saving.
function U.DragBy(handle, frame, id)
	frame:SetMovable(true)
	frame.dragId = id
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if active then return end   -- unlock mode moves it with its mover
		frame.dragLayout = HB.layout
		frame:StartMoving()
	end)
	handle:SetScript("OnDragStop", function() endDrag(frame) end)
	frame:HookScript("OnHide", function()
		if frame.dragLayout then
			frame.dragLayout = nil
			frame:StopMovingOrSizing()
		end
	end)
end

-- A HaploBox window (the bag, bank, cheapest items, item search, chat copy and loadout windows): border,
-- title, close button, at its saved corner on every show, draggable, closed by Esc,
-- and moved in unlock mode. opts = { id (unlock element id), title, label (the unlock
-- mover's name; default title), posKey, defaultPoint, onShow = fn(w) after placing, stays (a
-- window that stays on the screen: Esc leaves it open and the game's windows cover it) }.
-- The caller adds its content and sets its size.
-- A window's size in unlock mode (its grip): { width, height } under opts.sizeKey, within
-- opts.minSize and opts.maxSize, its top-left corner kept (saved at the start while still
-- at its default place, as the minimap does).
local function resizable(w, opts)
	local key, pos, lo, hi = opts.sizeKey, opts.posKey, opts.minSize, opts.maxSize
	local sizing
	local function clamp(v, a, b) return math.floor(math.min(b, math.max(a, v)) + 0.5) end
	return {
		keys = { pos, key },
		reset = function() HB.Profiles.ResetLayout({ pos, key }) U.PlaceWindow(w) end,
		resize = {
			start = function()
				sizing = { w = w:GetWidth(), h = w:GetHeight(), old = HB.layout[key], oldPos = HB.layout[pos] }
				if not HB.layout[pos] then
					local l, b, _, h = U.RectOf(w)
					if l then HB.layout[pos] = { l, b + h } end
				end
			end,
			-- dx, dy: how far the corner moved, in UIParent units (y up)
			drag = function(dx, dy)
				if not sizing then return end
				HB.layout[key] = { clamp(sizing.w + dx, lo[1], hi[1]), clamp(sizing.h - dy, lo[2], hi[2]) }
				U.PlaceWindow(w)
			end,
			stop = function() sizing = nil end,
			cancel = function()
				if not sizing then return end
				HB.layout[key], HB.layout[pos] = sizing.old, sizing.oldPos
				sizing = nil
				U.PlaceWindow(w)
			end,
		},
	}
end

-- opts: id, title, posKey, defaultPoint, onShow; for a window resized in unlock mode also
-- sizeKey, size (the default { width, height }), minSize, maxSize and onSize(w), run after
-- each size is set
function U.Window(name, opts)
	local w = CreateFrame("Frame", name, UIParent)
	w.posKey, w.defaultPoint = opts.posKey, opts.defaultPoint
	w.sizeKey, w.defaultSize, w.onSize = opts.sizeKey, opts.size, opts.onSize
	w:SetFrameStrata(opts.stays and "LOW" or "HIGH")
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:Hide()
	S.Border(w)
	w.title = HB.Style.Title(w)
	w.title:SetPoint("TOPLEFT", S.INSET, -S.INSET)
	w.title:SetText(opts.title)
	w.close = UI.CloseButton(w)
	w.close:SetPoint("TOPRIGHT", -4, -4)
	w.close:SetScript("OnClick", function() w:Hide() end)
	w:SetScript("OnShow", function(self)
		U.PlaceWindow(self)
		if opts.onShow then opts.onShow(self) end
	end)
	if UISpecialFrames and not opts.stays then table.insert(UISpecialFrames, name) end
	U.Register(opts.id, U.CornerElement(opts.label or opts.title, w.posKey, function() return w end,
		opts.sizeKey and resizable(w, opts) or nil))
	U.DragBy(w, w, opts.id)
	return w
end

function U.IsActive() return active end
function HB.Test.UnlockMover(id) return movers[id] end
function HB.Test.UnlockBanner() return banner end
function HB.Test.UnlockGrid() return grid end

-- a frame's rectangle in UIParent units, or nil
local function rectOf(f)
	if not f then return nil end
	local l, b, w, h = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight()
	if not (l and b and w and h) then return nil end
	local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	return l * k, b * k, w * k, h * k
end

U.RectOf = rectOf   -- the one place that turns a frame's position into UIParent units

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

-- every mover follows its frame again (a move may carry others with it), and each
-- extra button shows when it applies
local function layAll()
	for _, m in pairs(movers) do
		if m:IsShown() or active then lay(m) end
		if m.extra then m.extra:SetShown(m.el.extra.shown() and true or false) end
	end
end

-- ---------------------------------------------------------------- undo
-- One step per finished action (a drop, one arrow key press, a resize, a right-click,
-- Reset all, an extra button): copies of the elements' saved keys before it, for the
-- profile they belong to. A step that changed nothing is not kept. One unlock session.
local history = {}
local function copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = copy(x) end
	return t
end
local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
local function raw(k) return rawget(HB.layout, k) end   -- the saved value, not a default
local function keysOf(el)
	local k = el.keys
	if type(k) == "function" then k = k() end
	return type(k) == "table" and k or nil
end
local function refreshUndo()
	if banner and banner.undo then banner.undo:SetEnabled(#history > 0) end
end
-- a new step before an action on these elements (nil: none of them can be undone)
local function begin(els)
	local step = { db = HB.layout, keys = {}, vals = {}, els = {} }
	for _, el in ipairs(els) do
		local ks = keysOf(el)
		if ks then
			step.els[#step.els + 1] = el
			for _, k in ipairs(ks) do
				if step.vals[k] == nil then
					step.keys[#step.keys + 1] = k
					step.vals[k] = copy(raw(k))
				end
			end
		end
	end
	if #step.els == 0 then return nil end
	history[#history + 1] = step
	refreshUndo()
	return step
end
local function changed(step)
	if step.db ~= HB.layout then return true end
	for _, k in ipairs(step.keys) do
		if not same(step.vals[k], raw(k)) then return true end
	end
	return false
end
-- after the action: a step that changed nothing goes
local function settle(step)
	if step and not changed(step) then
		for n = #history, 1, -1 do
			if history[n] == step then table.remove(history, n) break end
		end
	end
	refreshUndo()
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
	local unit = m.el.unit and m.el.unit()   -- frames that move with it are not targets
	-- nl: the corner that lines up, line: where the shared edge or centre is
	local function tryX(nl, line)
		if math.abs(nl - l) <= SNAP and (not bx or math.abs(nl - l) < math.abs(bx - l)) then bx, gx = nl, line end
	end
	local function tryY(nt, line)
		if math.abs(nt - t) <= SNAP and (not by or math.abs(nt - t) < math.abs(by - t)) then by, gy = nt, line end
	end
	for _, o in pairs(movers) do
		if o ~= m and o:IsShown() and not (unit and unit[o.el.id]) then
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
HB.Test.UnlockGuides = function() return guides and guides.lines end

-- the element takes the new corner; the movers follow their frames
local function commit(m, l, t, how)
	l, t = onPixels(l, t)
	m.el.place(l, t, how)
	layAll()
end

-- a held arrow key ends: its one undo step is settled
local function stopHold(m)
	if not m then return end
	m.held, m.holdTime, m.heldFor = nil, nil, nil
	if m.step then settle(m.step) m.step = nil end
end

-- one change at a time: a drag or resize in progress blocks the others
local function busy()
	for _, o in pairs(movers) do
		if o.dragging or (o.grip and o.grip.resizing) then return true end
	end
	return false
end
-- a held arrow key ends (and its step is settled) before another change starts
local function endHolds() for _, o in pairs(movers) do stopHold(o) end end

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
local FAST_AFTER, FAST_STEP = 2, 3  -- held this many seconds: plain steps grow to FAST_STEP pixels

-- one screen pixel (Shift: ten) in direction d; fast: a key held for a while
local function nudge(m, d, fast)
	local step = (IsShiftKeyDown() and 10 or (fast and FAST_STEP or 1)) * S.Pixel()
	local l, t = m:GetLeft(), m:GetTop()
	if l and t then commit(m, l + d[1] * step, t + d[2] * step, "nudge") end
end

local function resizeGrip(m)
	local g = CreateFrame("Button", nil, m)
	g:SetSize(12, 12)
	g:SetPoint("BOTTOMRIGHT", -1, 1)
	g.tex = g:CreateTexture(nil, "OVERLAY")
	g.tex:SetAllPoints()
	g:SetScript("OnMouseDown", function(self)
		if InCombatLockdown() or busy() then return end
		endHolds()
		local s = UIParent:GetEffectiveScale() or 1
		local x, y = GetCursorPosition()
		self.start = { x = x / s, y = y / s, s = s }
		self.resizing = true
		self.step = begin({ m.el })
		m.el.resize.start()
		self:SetScript("OnUpdate", function()
			if InCombatLockdown() then return end
			local cx, cy = GetCursorPosition()
			m.el.resize.drag(cx / self.start.s - self.start.x, cy / self.start.s - self.start.y)
			layAll()
		end)
	end)
	g:SetScript("OnMouseUp", function(self)
		if not self.resizing then return end
		self:SetScript("OnUpdate", nil)
		self.resizing = false
		-- released after combat started: back to the size before, applied after combat
		if InCombatLockdown() then m.el.resize.cancel() else m.el.resize.stop() end
		layAll()
		settle(self.step)
		self.step = nil
	end)
	m.grip = g
end

-- the element's extra button (Unlink for a docked meter): one undo step
local function extraButton(m)
	local b = UI.Button(m, m.el.extra.text, 56, UI.SLIM_H)
	b:SetPoint("TOPRIGHT", m, "TOPRIGHT", -2, -2)
	b:SetScript("OnClick", function()
		if InCombatLockdown() or busy() then return end
		endHolds()
		local step = begin({ m.el })
		m.el.extra.click()
		layAll()
		settle(step)
	end)
	b:Hide()
	m.extra = b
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
		if InCombatLockdown() or busy() then return end
		endHolds()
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
		if l and t then
			local step = begin({ self.el })
			local sl, st = snapped(self, l, t)
			commit(self, sl, st, "drop")
			settle(step)
		else
			lay(self)
		end
	end)
	m:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			if InCombatLockdown() or busy() then return end
			endHolds()
			local step = begin({ self.el })
			self.el.reset()
			layAll()
			settle(step)
		else
			select(self)
		end
	end)
	m:SetScript("OnKeyDown", function(self, key)
		-- the game restricts SetPropagateKeyboardInput in combat; unlock mode closes then
		if InCombatLockdown() then return end
		if key == "Z" and IsControlKeyDown and IsControlKeyDown() then   -- Ctrl+Z: undo
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
			undo()
			return
		end
		local d = NUDGE[key]
		if not d then
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
			return
		end
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		if busy() then return end
		endHolds()   -- another key's hold ends with its own step
		self.step = begin({ self.el })   -- one step for this press and its repeats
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
			.. (self.el.resize and " Drag the corner to resize." or "") .. " Ctrl+Z: undo.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	if el.resize then resizeGrip(m) end
	if el.extra then extraButton(m) end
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
			settle(m.grip.step)
			m.grip.step = nil
		end
		stopHold(m)
		m:EnableKeyboard(false)
	end
	hideGuides()
	selected = nil
end

-- Puts back what the newest step changed (a gesture still going is stopped first:
-- a drag where it was, a resize back to its size, a held key ends). Steps taken on
-- another layout (another window, or another one being edited) are dropped.
function undo()
	if not active or InCombatLockdown() then return end
	local keep = selected
	cancelGestures()
	if keep then select(keep) end
	local step = table.remove(history)
	if step and step.db ~= HB.layout then
		history = {}
		step = nil
	end
	if step then
		for _, k in ipairs(step.keys) do HB.layout[k] = copy(step.vals[k]) end
		for _, el in ipairs(step.els) do if el.apply then el.apply() end end
	end
	layAll()   -- also after a cancelled resize with no step left
	refreshUndo()
end
function HB.Test.UnlockCanUndo() return #history > 0 end
HB.Test.UnlockUndo = undo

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
	t:SetPoint("BOTTOMLEFT", x, S.INSET + 3)   -- centred on the buttons of the same row
	local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	l:SetPoint("LEFT", t, "RIGHT", 6, 0)
	l:SetText(text)
	t:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	t:SetChecked(get())
	return t
end

-- the layout being moved, in the banner's title and its drop-down
local function showLayout()
	if not banner then return end
	local kind = HB.Profiles.LayoutKind()
	banner.title:SetText("Moving: " .. LAYOUT_TEXT[kind])
	banner.layout:SetValue(kind)
end

local function createBanner()
	banner = CreateFrame("Frame", "HaploBoxUnlockBanner", UIParent)
	banner:SetSize(460, 102)
	banner:SetPoint("TOP", 0, -24)
	banner:SetFrameStrata("FULLSCREEN_DIALOG")
	banner:EnableMouse(true)
	S.Border(banner, "bg", "accent")
	banner.title = HB.Style.Title(banner, "Large")
	banner.title:SetPoint("TOPLEFT", S.INSET, -S.INSET)
	local hint = banner:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	hint:SetPoint("TOPLEFT", banner.title, "BOTTOMLEFT", 0, -4)
	hint:SetText("Drag a frame. Arrow keys nudge it, right-click puts it back, Undo (Ctrl+Z) takes back a step.")
	banner.gridSwitch = switch(banner, "Grid", S.INSET, function() return gridOn end, function(on)
		gridOn = on
		grid:SetShown(on)
	end)
	banner.snapSwitch = switch(banner, "Snap", S.INSET + 78, function() return U.snap end, function(on) U.snap = on end)
	-- which layout is shown and edited: this character's own, or another one (a
	-- Follower view's per role, or the Main view's) seen here
	local label = banner:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	label:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
	label:SetText("Layout")
	banner.layout = UI.Dropdown(banner, 170, HB.Profiles.LAYOUTS, LAYOUT_TEXT, function(kind) editLayout(kind) end)
	banner.layout:SetPoint("LEFT", label, "RIGHT", 8, 0)
	banner.done = UI.Button(banner, "Done", 80)
	banner.done:SetPoint("BOTTOMRIGHT", -S.INSET, S.INSET)
	banner.done:SetScript("OnClick", function() U.Close() end)
	banner.done.highlight = true
	banner.done:Paint()
	banner.reset = UI.Button(banner, "Reset all", 90)
	banner.reset:SetPoint("RIGHT", banner.done, "LEFT", -8, 0)
	banner.reset:SetScript("OnClick", function() resetAll() end)
	banner.undo = UI.Button(banner, "Undo", 70)
	banner.undo:SetPoint("RIGHT", banner.reset, "LEFT", -8, 0)
	banner.undo:SetScript("OnClick", function() undo() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxUnlockBanner") end  -- Esc closes it
	banner:SetScript("OnHide", function() if active then U.Close() end end)
	banner:Hide()
end

-- ---------------------------------------------------------------- which layout
-- Shows and edits another layout: the frames move to its places (the team frame in
-- that window's view), and Undo keeps only the steps taken on it.
function editLayout(kind)
	if not active or InCombatLockdown() then return end
	if busy() then
		showLayout()
		return
	end
	endHolds()
	local P = HB.Profiles
	P.SetPreviewLayout(kind ~= P.OwnLayout() and kind or nil)
	for _, el in ipairs(order) do if el.apply then el.apply() end end
	layAll()
	refreshUndo()
	showLayout()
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
	history = {}
	for _, el in ipairs(order) do
		local m = movers[el.id] or createMover(el)
		paint(m)
		if m.grip then m.grip.tex:SetColorTexture(S.Color("accent")) end
		m:Show()
	end
	layAll()
	refreshUndo()
	paintGrid()
	grid:SetShown(gridOn)
	UI.Edge(banner, "accent")

	showLayout()
	banner:Show()
	return true
end

function U.Close()
	if not active then return end
	cancelGestures()
	active = false
	history = {}
	for _, m in pairs(movers) do m:Hide() end
	if grid then grid:Hide() end
	if banner and banner:IsShown() then banner:Hide() end
	for _, el in ipairs(order) do if el.preview then el.preview(false) end end
	HB.Profiles.SetPreviewLayout(nil)   -- this window's own layout again
	-- a profile switch that waited for unlock mode, looked at again after the cleanup
	-- (in combat it waits for the end of combat)
	if HB.Profiles and HB.Profiles.Waiting() then HB.Profiles.Check() end
end

function U.Toggle() if active then U.Close() else U.Open() end end

function resetAll()
	if InCombatLockdown() then return end
	if active then
		if busy() then return end
		endHolds()
	end
	local step = active and begin(order)
	for _, el in ipairs(order) do el.reset() end
	layAll()
	if step then settle(step) end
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
HB.Test.EditLayout = editLayout
