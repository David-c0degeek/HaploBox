-- The secure layer: a window of ours with secure buttons over its rows; nothing moves or
-- changes under them in combat.

local layer, w, list, rows, key, keyPressed
-- a key press: the restricted click, then the button's own PostClick
local function press() secureClick(key) key.scripts.PostClick(key) end

local function rect(f) return f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight() end
local function over(b, row)
	local bl, bt, bw, bh = rect(b)
	local rl, rt, rw, rh = rect(row)
	return bl == rl and bt == rt and bw == rw and bh == rh
end
local function tick() for _, fn in ipairs(w.hooks.OnUpdate) do fn(w) end end
local function button(row) local e = layer.entries[row] return e and e.button end
local function inEsc() for _, n in ipairs(UISpecialFrames) do if n == "HaploBoxTestLayerWindow" then return true end end return false end
local function combat(on)
	if on then fire("PLAYER_REGEN_DISABLED") W.combat = true
	else W.combat = false fire("PLAYER_REGEN_ENABLED") end
end

local function setup(onShow)
	liveShowHide()
	W.combat = false
	login({})
	HB.layout.owCharacterPos = { 100, 500 }
	w = HB.Unlock.Window("HaploBoxTestLayerWindow", { id = "testLayer", title = "Test", posKey = "owCharacterPos", defaultPoint = { "CENTER", 0, 0 }, onShow = onShow })
	w:SetSize(300, 200)
	w.close:SetPoint("TOPRIGHT", w, "TOPRIGHT", -4, -4)   -- the stubs place anchors that name their frame
	list = CreateFrame("Frame", nil, w)
	list:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -30)
	list:SetSize(200, 100)
	rows = {}
	for i = 1, 4 do
		local r = CreateFrame("Button", nil, list)
		r:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * 30)
		r:SetSize(200, 30)
		rows[i] = r
	end
	layer = HB.SecureLayer.New(w, "HaploBoxTestLayer")
	keyPressed = 0
	key = layer:KeyButton("HaploBoxTestLayerKey", function() keyPressed = keyPressed + 1 end)
	for i = 1, 4 do layer:Set(rows[i], { type = "spell", spell = "Spell " .. i }, list) end
	w:Show()
end

test("secure layer: buttons over their rows, on a layer of their own, not in the window", function()
	setup()
	eq(layer.frame:IsShown(), true, "the window's show shows its layer")
	eq(w:IsShown(), true, "the window reads as shown")
	local b = button(rows[1])
	eq(b.attrs.type, "spell", "type")
	eq(b.attrs.spell, "Spell 1", "spell")
	eq(b:GetParent(), layer.frame, "on the layer")
	eq(over(b, rows[1]), true, "over its row")
	eq(b:IsShown(), true, "shown")
	eq(w.protected or w.protectedTree or false, false, "the window stays insecure")
	w:Hide()
	eq(layer.frame:IsShown(), false, "hiding the window hides its layer")
end)

test("secure layer: a row partly outside its list gets no button until it is wholly inside", function()
	setup()
	eq(button(rows[3]):IsShown(), true, "the third row fits")
	eq(button(rows[4]):IsShown(), false, "the fourth is cut by the list's edge")
	for i = 1, 4 do rows[i]:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 2) * 30) end   -- scrolled one row
	layer:Dirty()
	tick()
	eq(button(rows[1]):IsShown(), false, "the first is cut now")
	eq(button(rows[4]):IsShown(), true, "the fourth fits")
	eq(over(button(rows[4]), rows[4]), true, "and lies over it")
end)

test("secure layer: the buttons follow a moved window out of combat", function()
	setup()
	w:ClearAllPoints()
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 150, 450)
	tick()
	eq(over(button(rows[2]), rows[2]), true, "followed")
end)

test("secure layer: set and clear in combat wait for its end", function()
	setup()
	layer:Clear(rows[1])
	eq(button(rows[1]), nil, "cleared out of combat")
	combat(true)
	layer:Set(rows[1], { type = "item", item = "Hearthstone" }, list)
	layer:Clear(rows[2])
	eq(button(rows[1]), nil, "not set in combat")
	eq(button(rows[2]).attrs.spell, "Spell 2", "not cleared in combat")
	combat(false)
	eq(button(rows[1]).attrs.type, "item", "set after combat")
	eq(button(rows[1]).attrs.spell, nil, "the old spell gone from the reused button")
	eq(over(button(rows[1]), rows[1]), true, "over its row")
	eq(button(rows[2]), nil, "cleared after combat")
end)

test("secure layer: a drag held when combat starts ends as a drop; no drag starts in combat", function()
	setup()
	w.scripts.OnDragStart(w)
	w:ClearAllPoints()
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 160, 440)
	fire("PLAYER_REGEN_DISABLED")
	eq(w.dragLayout, nil, "the drag ended")
	eq(HB.layout.owCharacterPos[1], 160, "the drop kept (left)")
	eq(HB.layout.owCharacterPos[2], 440, "the drop kept (top)")
	eq(over(button(rows[1]), rows[1]), true, "the buttons followed before combat")
	W.combat = true
	w.scripts.OnDragStart(w)
	eq(w.dragLayout, nil, "no drag in combat")
	combat(false)
	w.scripts.OnDragStart(w)
	eq(w.dragLayout ~= nil, true, "drags again after combat")
end)

test("secure layer: in combat it closes and opens only by its secure buttons, frozen as it was", function()
	local shift = 0   -- the caller's refresh on show lays the rows out shift rows down
	setup(function()
		for i = 1, 4 do rows[i]:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1 + shift) * 30) end
	end)
	combat(true)
	eq(inEsc(), false, "Esc leaves it alone in combat")
	w:Hide()
	eq(layer.frame:IsShown(), true, "an insecure hide does nothing in combat")
	secureClick(layer.close)
	eq(w:IsShown(), false, "the secure close hides window and layer")
	HB.Unlock.PlaceWindow(w)   -- a profile change in combat
	eq(w.placePending, true, "placing waits")
	shift = 1
	press()
	eq(w:IsShown(), true, "the key opens it again")
	eq(keyPressed, 0, "the window's own key handling waits for the end of combat")
	eq(w:GetLeft(), 100, "not moved")
	eq(rows[1].point[5], 0, "its show refresh waits")
	for i = 1, 3 do
		eq(over(button(rows[i]), rows[i]), true, "row " .. i .. ": its button still over it")
		eq(button(rows[i]).attrs.spell, "Spell " .. i, "row " .. i .. ": its own spell")
	end
	HB.layout.owCharacterPos = { 120, 480 }
	combat(false)
	eq(w:GetLeft(), 120, "placed after combat")
	eq(rows[1].point[5], -30, "and refreshed")
	eq(button(rows[1]):IsShown(), true, "the first row still fits")
	eq(button(rows[3]):IsShown(), false, "the third is cut now")
	eq(over(button(rows[2]), rows[2]), true, "the buttons followed the reflow")
	eq(inEsc(), true, "Esc closes it again")
	press()
	eq(keyPressed, 1, "out of combat the key runs the window's own handling")
	eq(w:IsShown(), true, "and not the restricted toggle")
end)

test("secure layer: the row's own scripts run from its button", function()
	setup()
	local seen
	rows[1]:SetScript("OnEnter", function(self) seen = self end)
	button(rows[1]).scripts.OnEnter(button(rows[1]))
	eq(seen, rows[1], "the row's tooltip script")
	eq(over(layer.close, w.close), true, "the secure close lies over the window's close")
end)

test("secure layer: a button keeps the attributes it was given, not the caller's table", function()
	setup()
	local t = { type = "spell", spell = "A", unit = "focus" }
	layer:Set(rows[1], t, list)
	t.unit = nil
	layer:Set(rows[1], { type = "spell", spell = "B" }, list)
	eq(button(rows[1]).attrs.unit, nil, "the old unit cleared")
	eq(button(rows[1]).attrs.spell, "B", "the new spell")
	combat(true)
	local q = { type = "spell", spell = "C" }
	layer:Set(rows[1], q, list)
	q.spell = "D"
	combat(false)
	eq(button(rows[1]).attrs.spell, "C", "the queued set as it was asked")
end)
