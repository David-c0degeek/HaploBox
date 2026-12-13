-- Secure buttons for a window of ours (click to cast from it). The window goes under a
-- layer of its own, a protected frame on UIParent that also holds the secure buttons, so
-- the window itself stays insecure: it may change, move and refresh out of combat as any
-- other. Each button lies over its row by screen position, never anchored to it.
-- In combat nothing moves or changes: the window cannot be dragged, placed, shown or hidden
-- apart from its layer (whose close button and key buttons are secure), and every set, clear
-- and layout waits for the end of combat, so each button stays over the row it was set for.
-- An overlay (L.Overlay) leaves its window free in combat instead: its buttons work out of
-- combat only.
local HB = HaploBox

local L = {}
HB.SecureLayer = L

local FORWARD = { "OnEnter", "OnLeave", "OnDragStart", "PostClick" }   -- the row's own scripts
local EDGE = 0.5   -- rounding allowed at a clip frame's edges
local NO_COMBAT = [[ if PlayerInCombat() then return false end ]]

-- shown itself and every parent below top
local function shownUpTo(f, top)
	while f and f ~= top do
		if not f:IsShown() then return false end
		f = f:GetParent()
	end
	return f == top
end

-- region's rectangle when it lies wholly inside clip (or there is none), else nil
local function placeOf(region, clip)
	local rl, rb, rw, rh = HB.Unlock.RectOf(region)
	if not rl then return nil end
	if clip then
		local cl, cb, cw, ch = HB.Unlock.RectOf(clip)
		if not cl or rl < cl - EDGE or rb < cb - EDGE or rl + rw > cl + cw + EDGE or rb + rh > cb + ch + EDGE then
			return nil
		end
	end
	return rl, rb, rw, rh
end

local function newButton(frame)
	local b = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")  -- blizzard: secure-templates
	b:RegisterForClicks("AnyUp")
	b:RegisterForDrag("LeftButton")
	b:SetAttribute("useOnKeyDown", false)
	b:Hide()
	for _, k in ipairs(FORWARD) do
		b:SetScript(k, function(self, ...)
			local r = self.region
			local fn = r and r:GetScript(k)
			if fn then fn(r, ...) end
		end)
	end
	return b
end

local Layer = {}
Layer.__index = Layer

-- In combat (lockdown): set, clear and layout wait for its end.
function Layer:Locked() return InCombatLockdown() end

local function later(self)
	HB.AfterCombat(self, function() self:Thaw() end)
end

local function copy(t)
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	return c
end

-- region gets a secure button with attrs (type spell, item or toy and its value; any other
-- attribute such as "shift-type1"), shown only while region lies wholly inside clip.
function Layer:Set(region, attrs, clip)
	attrs = copy(attrs)   -- the caller's table may change; the button keeps what was asked
	if self:Locked() then
		self.queue[region] = { attrs = attrs, clip = clip }
		later(self)
		return
	end
	local e = self.entries[region]
	if not e then
		local b = table.remove(self.pool)
		if not b then
			b = newButton(self.frame)
			-- an overlay's button refuses a click in combat: the game hides the overlay only at its
			-- next state update, and the page under it may have changed by then
			if self.overlay then SecureHandlerWrapScript(b, "OnClick", self.frame, NO_COMBAT) end  -- blizzard: secure-templates
		end
		e = { button = b }
		b.region = region
		self.entries[region] = e
	end
	local b = e.button
	for k in pairs(e.attrs or {}) do b:SetAttribute(k, nil) end
	for k, v in pairs(attrs) do b:SetAttribute(k, v) end
	e.attrs, e.clip = attrs, clip
	self:Dirty()
end

-- region loses its button
function Layer:Clear(region)
	if self:Locked() then
		self.queue[region] = false
		later(self)
		return
	end
	local e = self.entries[region]
	if not e or not e.attrs then return end   -- none, or the close button
	local b = e.button
	for k in pairs(e.attrs) do b:SetAttribute(k, nil) end
	b.region = nil
	b:Hide()
	self.pool[#self.pool + 1] = b
	self.entries[region] = nil
end

-- the rows moved (a layout or a scroll): the buttons follow at the next frame, or now
-- while the layer or the window is hidden (no frames run then), so a closed window stays ready
function Layer:Dirty()
	self.dirty = true
	if self:Locked() then later(self)
	elseif not (self.frame:IsShown() and self.window:IsVisible()) then self:Sync() end
end

-- every button over its region now, or hidden while its region is not wholly visible
function Layer:Sync()
	if self:Locked() then self:Dirty() return end
	self.dirty = false
	local level = self.window:GetFrameLevel() + 20
	for region, e in pairs(self.entries) do
		local b = e.button
		local l, bottom, w, h
		if shownUpTo(region, self.window) and (not self.overlay or self.window:IsVisible()) then
			l, bottom, w, h = placeOf(region, e.clip)
		end
		if l then
			b:ClearAllPoints()
			b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, bottom)
			b:SetSize(w, h)
			b:SetFrameLevel(level)
			b:Show()
		else
			b:Hide()
		end
	end
	self.at = { HB.Unlock.RectOf(self.window) }
end

-- the window is in UISpecialFrames (Esc closes it) out of combat only
function Layer:Escape(on)
	local name = self.window:GetName()
	if not (name and UISpecialFrames and self.esc) then return end
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == name then table.remove(UISpecialFrames, i) end
	end
	if on then table.insert(UISpecialFrames, name) end
end

-- the end of combat: what waited is applied, then the buttons follow
function Layer:Thaw()
	local queue = self.queue
	self.queue = {}
	for region, q in pairs(queue) do
		if q then self:Set(region, q.attrs, q.clip) else self:Clear(region) end
	end
	local w = self.window
	if w.showPending then   -- shown in combat: placed and filled now, as on any show
		w.showPending, w.placePending = nil, nil
		if w:IsShown() then w:GetScript("OnShow")(w) end
	elseif w.placePending then
		w.placePending = nil
		HB.Unlock.PlaceWindow(w)
	end
	self:Sync()
	self:Escape(true)
	if self.overlay then self.frame:Show() end   -- hidden by the game since combat began
end

-- A button for a key binding (an override binding click): in combat it shows or hides the
-- layer (restricted code), out of combat it runs onClick, the window's own key handling.
function Layer:KeyButton(name, onClick)
	local b = CreateFrame("Button", name, UIParent, "SecureHandlerClickTemplate")  -- blizzard: secure-templates
	b:RegisterForClicks("AnyDown")
	SecureHandlerSetFrameRef(b, "layer", self.frame)
	b:SetAttribute("_onclick", [[
		if PlayerInCombat() then
			local l = self:GetFrameRef("layer")
			if l:IsShown() then l:Hide() else l:Show() end
		end
	]])
	b:SetScript("PostClick", function() if not InCombatLockdown() then onClick() end end)
	return b
end

-- The layer for window (an Unlock.Window); name names the layer.
function L.New(window, name)
	local frame = CreateFrame("Frame", name, UIParent, "SecureHandlerBaseTemplate")  -- blizzard: secure-templates
	frame:SetAllPoints(UIParent)
	frame:SetFrameStrata(window:GetFrameStrata())
	frame:Hide()
	local self = setmetatable({ frame = frame, window = window, entries = {}, pool = {}, queue = {} }, Layer)
	for _, n in ipairs(UISpecialFrames or {}) do if n == window:GetName() then self.esc = true end end

	-- the window stays shown; its layer shows and hides it
	local show = window.Show
	window:SetParent(frame)
	window.combatFrozen = true
	show(window)
	function window.Show() if not InCombatLockdown() then frame:Show() end end
	function window.Hide() if not InCombatLockdown() then frame:Hide() end end
	function window.SetShown(w, on) if on then w:Show() else w:Hide() end end
	function window.IsShown() return frame:IsShown() end

	local close = CreateFrame("Button", nil, frame, "SecureHandlerClickTemplate")  -- blizzard: secure-templates
	close:RegisterForClicks("AnyUp")
	close:SetAttribute("_onclick", [[self:GetParent():Hide()]])
	close.region = window.close
	self.entries[window.close] = { button = close }
	self.close = close

	frame:HookScript("OnShow", function() self:Sync() end)
	window:HookScript("OnUpdate", function()
		if self:Locked() then return end
		local l, b = HB.Unlock.RectOf(window)
		if self.dirty or not self.at or l ~= self.at[1] or b ~= self.at[2] then self:Sync() end
	end)
	-- combat starts after this event: a drag held now ends as a drop, and the buttons
	-- follow the window before it freezes
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_REGEN_DISABLED")
	ev:SetScript("OnEvent", function()
		HB.Unlock.EndDrag(window)
		self:Sync()
		self:Escape(false)
		later(self)
	end)
	return self
end

-- Secure buttons over a window that stays free in combat (it shows, hides, moves and repaints
-- as any other), out of combat only. The game itself hides their frame as combat starts (a
-- state handler, so it holds however late PLAYER_REGEN_DISABLED comes); it shows again after
-- combat only once every button is set and placed for what the window shows then. Make it
-- out of combat. window: an Unlock.Window; name names the frame.
function L.Overlay(window, name)
	local frame = CreateFrame("Frame", name, UIParent, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
	frame:SetAllPoints(UIParent)
	frame:SetFrameStrata(window:GetFrameStrata())
	frame:SetAttribute("_onstate-combat", [[ if newstate == 1 then self:Hide() end ]])
	RegisterStateDriver(frame, "combat", "[combat] 1; 0")
	local self = setmetatable({ frame = frame, window = window, entries = {}, pool = {}, queue = {}, overlay = true }, Layer)
	window:HookScript("OnShow", function() self:Dirty() end)
	window:HookScript("OnHide", function() self:Dirty() end)
	window:HookScript("OnUpdate", function()
		if self:Locked() then return end
		local l, b = HB.Unlock.RectOf(window)
		if self.dirty or not self.at or l ~= self.at[1] or b ~= self.at[2] then self:Sync() end
	end)
	frame:HookScript("OnHide", function() later(self) end)   -- hidden for combat: back after it
	return self
end
