-- The window skin: our look on a game window, all or nothing, without moving it,
-- replacing its scripts or writing a field on it.

local WS = HB.WindowSkin
local SPEC = { art = { "NineSlice", "Bg", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
local LAYOUT = { SetPoint = true, ClearAllPoints = true, SetAllPoints = true, SetSize = true, SetWidth = true,
	SetHeight = true, SetScale = true, SetParent = true, SetScript = true }

local function region(alpha)
	local r = CreateFrame("Frame")
	r.alpha = alpha or 1
	r.GetAlpha = function(self) return self.alpha end
	return r
end

-- a window shaped like the game's ButtonFrameTemplate; calls: layout calls on it or its art
local function window()
	local f = CreateFrame("Frame", "TestWindow")
	f.NineSlice, f.Bg, f.TopTileStreaks = region(), region(0.8), region()
	f.Inset = CreateFrame("Frame")
	f.Inset.Bg = region()
	f.TitleContainer = CreateFrame("Frame")
	f.TitleContainer.TitleText = CreateFrame("Frame")
	f.TitleContainer.TitleText.font, f.TitleContainer.TitleText.fontSize = "Fonts\\GAME.TTF", 14
	f.HasAnySecretAspect = function() return false end
	f.calls = {}
	for _, t in ipairs({ f, f.NineSlice, f.Bg, f.TopTileStreaks, f.Inset.Bg }) do
		for m in pairs(LAYOUT) do t[m] = function() f.calls[#f.calls + 1] = m end end
	end
	local keys = { keysBefore = true }
	for k in pairs(f) do keys[k] = true end
	f.keysBefore = keys
	return f
end

local function newKeys(f)
	local out = {}
	for k in pairs(f) do
		if not f.keysBefore[k] and k ~= "hooks" then out[#out + 1] = tostring(k) end   -- hooks: the stub's HookScript record
	end
	return table.concat(out, ",")
end

test("a window is skinned once: its art faded, our title font, nothing moved or written", function()
	login({})
	local f = window()
	eq(WS.Apply(f, SPEC), true, "skinned")
	eq(WS.Apply(f, SPEC), true, "again: still skinned")
	eq(f.NineSlice.alpha, 0, "edge art faded")
	eq(f.Bg.alpha, 0, "background faded")
	eq(f.Inset.Bg.alpha, 0, "an extra faded")
	eq(f.TitleContainer.TitleText.font, HB.Style.Font("bold"), "our font")
	eq(f.TitleContainer.TitleText.fontSize, 14, "the game's size")
	eq(#f.hooks.OnShow, 1, "one show hook")
	eq(#f.calls, 0, "no layout or script call on the window or its art")
	eq(newKeys(f), "", "no field written on the window")
end)

test("a protected window in combat is left alone until combat ends, then skinned once", function()
	login({})
	local f = window()
	f.IsProtected = function() return true end
	f.keysBefore.IsProtected = true
	W.combat = true
	eq(WS.Apply(f, SPEC), false, "waits")
	eq(f.NineSlice.alpha, 1, "its art untouched")
	eq(f.hooks, nil, "no hook yet")
	eq(newKeys(f), "", "nothing written")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "skinned when combat ends")
	eq(#f.hooks.OnShow, 1, "one show hook")
	-- shown again in combat after the game painted its art again: repainted after combat
	f.NineSlice.alpha = 1
	W.combat = true
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.NineSlice.alpha, 1, "not repainted in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "repainted after combat")
end)

test("a window that will not say whether it is protected counts as protected in combat; an unprotected one is skinned at once", function()
	login({})
	local f = window()
	f.IsProtected = function() error("no") end
	W.combat = true
	eq(WS.Apply(f, SPEC), false, "unreadable: waits")
	local g = window()
	eq(WS.Apply(g, SPEC), true, "not protected: skinned in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "the first skinned after combat")
end)

test("a spec that says no, now or when combat ends, leaves the window as it is", function()
	login({})
	local yes = false
	local spec = { art = SPEC.art, extra = SPEC.extra, title = SPEC.title, allowed = function() return yes end }
	local f = window()
	eq(WS.Apply(f, spec), false, "not allowed")
	eq(f.NineSlice.alpha, 1, "untouched")
	yes = true
	f.IsProtected = function() return true end
	W.combat = true
	WS.Apply(f, spec)
	yes = false
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 1, "still untouched: asked again when combat ended")
	eq(f.hooks, nil, "no hook")
end)

test("Remove puts the game's look back; a protected window in combat when combat ends, the latest ask winning", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	WS.Remove(f)
	eq(f.NineSlice.alpha, 1, "put back")
	f.IsProtected = function() return true end
	f.keysBefore.IsProtected = true
	WS.Apply(f, SPEC)
	W.combat = true
	WS.Remove(f)
	eq(f.NineSlice.alpha, 0, "protected in combat: still ours")
	WS.Apply(f, SPEC)   -- off then on in the same fight
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "the last ask, on, wins")
	W.combat = true
	WS.Remove(f)          -- queued while protected
	f.IsProtected = function() return false end
	WS.Apply(f, SPEC)     -- runs at once: the queued Remove is stale
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "a newer Apply that ran at once beats the queued Remove")
	eq(newKeys(f), "", "nothing written")
end)

-- ---------------------------------------------------------------- controls

local decoOf = {}   -- control -> the frame made with it as parent
local createFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
	local f = createFrame(kind, name, parent, ...)
	if parent then decoOf[parent] = f end
	return f
end

local function texture(alpha)
	local t = region(alpha)
	t.SetTexture = function(self, file) self.file = file end
	return t
end

-- a UIPanelButtonTemplate button: its three pieces and a highlight
local function panelButton()
	local b = CreateFrame("Button")
	b.Left, b.Middle, b.Right = texture(), texture(), texture()
	local hl = texture()
	b.GetHighlightTexture = function() return hl end
	b.highlight = hl
	b.HasAnySecretAspect = function() return false end
	return b
end

-- a UIPanelCloseButton: its four state textures
local function closeButton()
	local b = CreateFrame("Button")
	local states = { normal = texture(), pushed = texture(), highlight = texture(), disabled = texture() }
	b.GetNormalTexture = function() return states.normal end
	b.GetPushedTexture = function() return states.pushed end
	b.GetHighlightTexture = function() return states.highlight end
	b.GetDisabledTexture = function() return states.disabled end
	b.states = states
	b.HasAnySecretAspect = function() return false end
	return b
end

local function withControls()
	local f = window()
	f.keysBefore.CloseButton = true
	f.CloseButton = closeButton()
	f.keysBefore.Panel = true
	f.Panel = CreateFrame("Frame")
	f.Panel.OkButton = panelButton()
	TestWindowAcceptButton = panelButton()
	local spec = { art = SPEC.art, extra = SPEC.extra, title = SPEC.title, close = "CloseButton",
		buttons = { "Panel.OkButton", "TestWindowAcceptButton", "NoSuchButton" } }
	return f, spec
end

-- the mouse on or off a control, as our decoration sees it on its next frame
local function hover(b, on)
	b.mouseOver = on
	local d = decoOf[b]
	if d.scripts and d.scripts.OnUpdate then d.scripts.OnUpdate(d, 0.02) end
end

test("buttons and the close button in our look with the window; put back with it", function()
	login({})
	local f, spec = withControls()
	eq(WS.Apply(f, spec), true, "skinned, a missing button skipped")
	for _, b in ipairs({ f.Panel.OkButton, TestWindowAcceptButton }) do
		eq(b.Left.alpha + b.Middle.alpha + b.Right.alpha, 0, "the game's pieces faded")
		eq(b.highlight.alpha, 0, "its highlight faded")
		eq(decoOf[b]:IsShown(), true, "our button under it")
	end
	local ok = f.Panel.OkButton
	ok.Left:SetTexture("Interface\\Buttons\\UI-Panel-Button-Down")   -- the game on a press
	eq(ok.Left.alpha, 0, "a texture swap keeps it faded")
	local edgeBefore = decoOf[ok].hbBorder.top.color[1]
	hover(ok, true)
	eq(decoOf[ok].hbBorder.top.color[1], (HB.Style.Color("accent")), "accent edge on hover")
	hover(ok, false)
	eq(decoOf[ok].hbBorder.top.color[1], edgeBefore, "back on leave")
	local close = f.CloseButton
	eq(close.states.normal.alpha + close.states.pushed.alpha + close.states.highlight.alpha + close.states.disabled.alpha, 0,
		"the red close art faded")
	eq(decoOf[close]:IsShown(), true, "our close button")
	WS.Remove(f)
	eq(ok.Left.alpha + ok.highlight.alpha, 2, "button put back")
	eq(decoOf[ok]:IsShown(), false, "ours hidden")
	eq(close.states.normal.alpha, 1, "close put back")
	hover(ok, true)
	eq(decoOf[ok].hbBorder.top.color[1], edgeBefore, "no hover paint while off")
	eq(newKeys(f), "", "nothing written on the window")
	eq(ok.hooks, nil, "no script hooked on a control")
end)

test("hover follows the mouse when the game clears the control's scripts; unreadable keeps the last", function()
	login({})
	local f, spec = withControls()
	WS.Apply(f, spec)
	local ok = f.Panel.OkButton
	ok.scripts = { OnEnter = nil, OnLeave = nil }   -- the game's pool resetting them
	local accent = (HB.Style.Color("accent"))
	hover(ok, true)
	eq(decoOf[ok].hbBorder.top.color[1], accent, "lit")
	ok.IsMouseOver = function() return nil end
	hover(ok, false)
	eq(decoOf[ok].hbBorder.top.color[1], accent, "unreadable: still lit")
	ok.IsMouseOver = nil
	hover(ok, false)
	eq(decoOf[ok].hbBorder.top.color[1] ~= accent, true, "off")
	TestWindowAcceptButton = nil
end)

-- a red three-slice button (ThreeSliceButtonTemplate): Left, Center, Right
local function redButton()
	local b = CreateFrame("Button")
	b.Left, b.Center, b.Right = texture(), texture(), texture()
	b.HasAnySecretAspect = function() return false end
	return b
end

test("a red three-slice button in our look; one missing its centre keeps the game's", function()
	login({})
	local f = window()
	f.keysBefore.Red, f.keysBefore.Broken = true, true
	f.Red, f.Broken = redButton(), redButton()
	f.Broken.Center = nil
	WS.Apply(f, { art = SPEC.art, buttons = { "Red", "Broken" } })
	eq(f.Red.Left.alpha + f.Red.Center.alpha + f.Red.Right.alpha, 0, "faded")
	eq(decoOf[f.Red]:IsShown(), true, "ours under it")
	eq(f.Broken.Left.alpha, 1, "whole")
	hover(f.Red, true)
	eq(decoOf[f.Red].hbBorder.top.color[1], (HB.Style.Color("accent")), "lit under the mouse")
	WS.Remove(f)
	eq(f.Red.Center.alpha, 1, "put back")
end)

-- a frame pool (CreateFramePool): EnumerateActive gives pairs over the active members
local function pool(...)
	local p = { active = {} }
	for _, m in ipairs({ ... }) do p.active[m] = true end
	p.EnumerateActive = function(self) return pairs(self.active) end
	return p
end
local function tick(f) local d = decoOf[f] d.scripts.OnUpdate(d, 0.3) end
local function fades(b)
	b.fades = 0
	for _, k in ipairs({ "Left", "Center", "Right" }) do
		local set = b[k].SetAlpha
		b[k].SetAlpha = function(self, a) if a == 0 then b.fades = b.fades + 1 end set(self, a) end
	end
end

test("pooled buttons: painted with the window, a new member while it shows on the next tick", function()
	login({})
	local f = window()
	local one, two = redButton(), redButton()
	f.keysBefore.buttonPool = true
	f.buttonPool = pool(one)
	local spec = { art = SPEC.art, pools = { { "buttonPool", "button" } } }
	WS.Apply(f, spec)
	eq(one.Left.alpha, 0, "the active member skinned")
	fades(one)
	f.buttonPool.active[two] = true   -- the game acquires one while the menu stays open
	tick(f)
	eq(two.Center.alpha, 0, "the new member skinned")
	eq(decoOf[two]:IsShown(), true, "ours under it")
	eq(one.fades, 0, "the members already ours left as they are")
	hover(two, true)
	eq(decoOf[two].hbBorder.top.color[1], (HB.Style.Color("accent")), "lit under the mouse")
	WS.Remove(f)
	eq(one.Left.alpha + two.Left.alpha, 2, "put back")
end)

test("pooled buttons: a walk that fails paints nothing; a locked window waits", function()
	login({})
	local f = window()
	local one = redButton()
	f.keysBefore.buttonPool = true
	f.buttonPool = pool(one)
	f.buttonPool.EnumerateActive = function() error("refused") end
	eq(WS.Apply(f, { art = SPEC.art, pools = { { "buttonPool", "button" } } }), true, "the window skinned")
	eq(one.Left.alpha, 1, "no member read: none painted")
	f.buttonPool.EnumerateActive = function(self)
		local seen = false
		return function()
			if seen then error("refused mid-walk") end
			seen = true
			return one, true
		end
	end
	tick(f)
	eq(one.Left.alpha, 1, "a walk that fails part way: none painted")
	f.buttonPool = pool(one)
	f.IsProtected = function() return true end
	f.keysBefore.IsProtected = true
	W.combat = true
	tick(f)
	eq(one.Left.alpha, 1, "protected in combat: left alone")
	W.combat = false
	tick(f)
	eq(one.Left.alpha, 0, "after combat: painted on the next tick")
end)

test("a button missing a piece keeps the game's look; the window and the others are skinned", function()
	login({})
	local f, spec = withControls()
	f.Panel.OkButton.Middle = nil
	eq(WS.Apply(f, spec), true, "window skinned")
	eq(f.Panel.OkButton.Left.alpha, 1, "that button whole")
	eq(TestWindowAcceptButton.Left.alpha, 0, "the other skinned")
	eq(f.CloseButton.states.normal.alpha, 0, "close skinned")
end)

test("a control that turns protected: the window waits for the end of combat, the latest ask winning", function()
	login({})
	local f, spec = withControls()
	WS.Apply(f, spec)
	local ok = f.Panel.OkButton
	ok.IsProtected = function() return true end
	W.combat = true
	WS.Remove(f)
	eq(ok.Left.alpha, 0, "in combat: not put back")
	eq(f.NineSlice.alpha, 0, "nor the window")
	hover(ok, true)
	eq(decoOf[ok].hbBorder.top.color[1] ~= (HB.Style.Color("accent")), true, "no hover paint on a protected control in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ok.Left.alpha, 1, "put back when combat ends")
	eq(f.NineSlice.alpha, 1, "the window too")
	WS.Apply(f, spec)
	W.combat = true
	WS.Remove(f)
	WS.Apply(f, spec)   -- off then on in the same fight
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ok.Left.alpha, 0, "ends skinned")
	TestWindowAcceptButton = nil
end)

test("a close button refused halfway is finished on the next paint with a whole X", function()
	login({})
	local g, spec2 = withControls()
	local close = g.CloseButton
	local rotations, lines = 0, {}
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, ...)
		local d = create(kind, name, parent, ...)
		if parent == close then
			local make = d.CreateTexture
			d.CreateTexture = function(self, ...)
				local t = make(self, ...)
				lines[#lines + 1] = t
				t.SetRotation = function(line, r)
					rotations = rotations + 1
					if rotations == 2 then error("no") end
					line.rotation = r
				end
				return t
			end
		end
		return d
	end
	WS.Apply(g, spec2)
	eq(close.states.normal.alpha, 1, "the second stroke refused: the game's close art")
	WS.Apply(g, spec2)
	CreateFrame = create
	eq(close.states.normal.alpha, 0, "skinned on the retry")
	local turned = 0
	for _, t in ipairs(lines) do if t.rotation then turned = turned + 1 end end
	eq(turned, 2, "both strokes turned")
	TestWindowAcceptButton = nil
end)

-- a MinimalScrollBar: a track and its thumb, each of three pieces that change atlas by state
local function scrollBar()
	local bar = CreateFrame("Frame")
	bar.Track = CreateFrame("Frame")
	bar.Track.Thumb = CreateFrame("Button")
	for _, part in ipairs({ bar.Track, bar.Track.Thumb }) do
		part.Begin, part.Middle, part.End = texture(), texture(), texture()
		part.HasAnySecretAspect = function() return false end
	end
	return bar
end

test("a scroll bar's track and thumb in our look, the thumb lit under the mouse; put back with the window", function()
	login({})
	local f = window()
	f.keysBefore.ScrollFrame = true
	f.ScrollFrame = CreateFrame("Frame")
	f.ScrollFrame.ScrollBar = scrollBar()
	TestScrollFrame = CreateFrame("Frame")
	TestScrollFrame.ScrollBar = scrollBar()
	local spec = { art = SPEC.art, title = SPEC.title, scrollbars = { "ScrollFrame.ScrollBar", "TestScrollFrame.ScrollBar" } }
	eq(WS.Apply(f, spec), true, "skinned")
	for _, bar in ipairs({ f.ScrollFrame.ScrollBar, TestScrollFrame.ScrollBar }) do
		local track, thumb = bar.Track, bar.Track.Thumb
		eq(track.Begin.alpha + track.Middle.alpha + track.End.alpha, 0, "track faded")
		eq(thumb.Begin.alpha + thumb.Middle.alpha + thumb.End.alpha, 0, "thumb faded")
		eq(decoOf[track]:IsShown() and decoOf[thumb]:IsShown(), true, "ours on both")
	end
	local thumb = f.ScrollFrame.ScrollBar.Track.Thumb
	thumb.Middle.SetAtlas = function(self, a) self.atlas = a end
	thumb.Middle:SetAtlas("minimal-scrollbar-small-thumb-middle-over")
	eq(thumb.Middle.alpha, 0, "an atlas swap keeps it faded")
	local fill = decoOf[thumb].hbBorder.bg
	local before = fill.color[1]
	hover(thumb, true)
	eq(fill.color[1], (HB.Style.Color("accent")), "the thumb lit under the mouse")
	hover(thumb, false)
	eq(fill.color[1], before, "back on leave")
	WS.Remove(f)
	eq(thumb.Middle.alpha + f.ScrollFrame.ScrollBar.Track.Begin.alpha, 2, "put back")
	TestScrollFrame = nil
end)

test("a thumb missing a piece keeps the game's look; its track is still skinned", function()
	login({})
	local f = window()
	f.keysBefore.ScrollFrame = true
	f.ScrollFrame = CreateFrame("Frame")
	f.ScrollFrame.ScrollBar = scrollBar()
	f.ScrollFrame.ScrollBar.Track.Thumb.End = nil
	WS.Apply(f, { art = SPEC.art, scrollbars = { "ScrollFrame.ScrollBar" } })
	eq(f.ScrollFrame.ScrollBar.Track.Thumb.Begin.alpha, 1, "thumb whole")
	eq(f.ScrollFrame.ScrollBar.Track.Begin.alpha, 0, "track skinned")
end)

-- a PanelTabButtonTemplate tab, selected and deselected in the game's order
local function tab()
	local t = CreateFrame("Button")
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight" }) do
		t[k] = texture()
	end
	t.HasAnySecretAspect = function() return false end
	return t
end
local function select(t) t.Left:Hide() t:Disable() t.LeftActive:Show() end
local function deselect(t) t.Left:Show() t:Enable() t.LeftActive:Hide() end
local function unavailable(t) t.Left:Show() t:Disable() t.LeftActive:Hide() end
local function update(t) local d = decoOf[t] if d.scripts and d.scripts.OnUpdate then d.scripts.OnUpdate(d, 0.02) end end
local function edgeOf(t) return decoOf[t].hbBorder.top.color[1] end
local function fillOf(t) return decoOf[t].hbBorder.bg.color end

test("panel tabs in our look, following the game's selection; put back with the window", function()
	login({})
	local f = window()
	f.keysBefore.Tabs = true
	f.Tabs = { tab(), tab() }
	TestWindowTab3 = tab()
	local one, two, three = f.Tabs[1], f.Tabs[2], TestWindowTab3
	select(one) deselect(two) deselect(three)
	WS.Apply(f, { art = SPEC.art, tabs = { "Tabs", "TestWindowTab3" } })
	local accent = (HB.Style.Color("accent"))
	for _, t in ipairs({ one, two, three }) do
		eq(t.Left.alpha + t.MiddleActive.alpha + t.LeftHighlight.alpha, 0, "faded")
		eq(decoOf[t]:IsShown(), true, "ours on it")
	end
	eq(edgeOf(one), accent, "the selected tab lit")
	eq(edgeOf(two) ~= accent, true, "the others not")
	deselect(one) select(two)
	update(one) update(two)
	eq(edgeOf(two), accent, "the new selection lit")
	eq(edgeOf(one) ~= accent, true, "the old one not")
	unavailable(two)   -- still disabled: no enable change
	update(two)
	eq(edgeOf(two) ~= accent, true, "a selected tab turned unavailable is no longer lit")
	local before = fillOf(one)
	update(one)
	eq(fillOf(one), before, "no change, no repaint")
	hover(three, true)
	eq(edgeOf(three), accent, "lit under the mouse")
	hover(three, false)
	select(three)
	update(three)
	local footer = fillOf(three)[1]
	three.Left.IsShown = function() return nil end   -- unreadable now
	hover(three, true)
	hover(three, false)
	update(three)
	eq(fillOf(three)[1], footer, "unreadable: the last selection read stands, through hover and update")
	eq(edgeOf(three), accent, "still lit as selected")
	three.Left.IsShown = nil
	WS.Remove(f)
	eq(one.Left.alpha, 1, "put back")
	eq(decoOf[one]:IsShown(), false, "ours hidden")
	TestWindowTab3 = nil
end)

test("a tab missing a piece keeps the game's look", function()
	login({})
	local f = window()
	f.keysBefore.Tabs = true
	f.Tabs = { tab(), tab() }
	f.Tabs[1].RightActive = nil
	WS.Apply(f, { art = SPEC.art, tabs = { "Tabs" } })
	eq(f.Tabs[1].Left.alpha, 1, "whole")
	eq(f.Tabs[2].Left.alpha, 0, "the other skinned")
end)

-- the window turns secret and is shown: everything goes back to the game's look
local function turnSecret(f)
	f.HasAnySecretAspect = function() return true end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
end

test("put back: the game's art, alpha and title font come back, and it can be skinned again", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	turnSecret(f)
	eq(f.NineSlice.alpha, 1, "edge art back")
	eq(f.Bg.alpha, 0.8, "its own alpha")
	eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", "the game's font")
	f.HasAnySecretAspect = function() return false end
	eq(WS.Apply(f, SPEC), true, "skinned again")
	eq(f.NineSlice.alpha, 0, "faded again")
	eq(#f.hooks.OnShow, 1, "still one hook")
end)

test("anything required missing, unreadable or secret leaves the window as the game drew it", function()
	login({})
	local cases = {
		["no background"] = function(f) f.Bg = nil end,
		["a secret alpha"] = function() W.secrets = { [0.8] = true } end,
		["secret aspects"] = function(f) f.HasAnySecretAspect = function() return true end end,
		["a secret answer"] = function() W.secrets = { [false] = true } end,
		["the check errors"] = function(f) f.HasAnySecretAspect = function() error("refused") end end,
		["no check"] = function(f) f.HasAnySecretAspect = nil end,
	}
	for name, spoil in pairs(cases) do
		local f = window()
		spoil(f)
		eq(WS.Apply(f, SPEC), false, name)
		W.secrets = nil
		eq(f.NineSlice.alpha, 1, name .. ": art left")
		eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": font left")
	end
	local f = window()
	f.Inset, f.TitleContainer = nil, nil
	eq(WS.Apply(f, SPEC), true, "optional parts missing: skinned")
	eq(f.Bg.alpha, 0, "faded")
end)

test("a refusal part way puts back what changed and keeps our decoration hidden", function()
	login({})
	local f = window()
	local CF = CreateFrame
	CreateFrame = function(...)
		local d = CF(...)
		d.SetAllPoints = function() error("anchor refused") end
		return d
	end
	eq(WS.Apply(f, SPEC), false, "the decoration's anchor refused")
	CreateFrame = CF
	eq(f.NineSlice.alpha, 1, "nothing faded")
	local g = window()
	g.Bg.SetAlpha = function(self, a) if a == 0 then error("refused") end self.alpha = a end
	eq(WS.Apply(g, SPEC), false, "a fade refused")
	eq(g.NineSlice.alpha, 1, "the others back")
	eq(g.TopTileStreaks.alpha, 1, "the others back")
	for name, refuse in pairs({ throws = function() error("refused") end, ["says no"] = function() return false end }) do
		local h = window()
		h.TitleContainer.TitleText.SetFont = refuse
		eq(WS.Apply(h, SPEC), true, "a title font that " .. name .. ": skinned")
		eq(h.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": the game's font")
		turnSecret(h)
		eq(h.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": nothing put back over it")
	end
end)

test("the game painting its art again: faded on the next show, or all put back when refused", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	f.NineSlice.alpha = 1
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.NineSlice.alpha, 0, "faded again")
	f.NineSlice.alpha = 1
	f.Bg.SetAlpha = function(self, a) if a == 0 then error("refused") end self.alpha = a end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0.8, "put back")
	eq(f.TopTileStreaks.alpha, 1, "put back")
	eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", "the game's font")
end)

test("art the game replaced or a window turned secret since the last paint", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	local old = f.Bg
	f.Bg = region(0.6)
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(old.alpha, 0.8, "the old background back to its alpha")
	eq(f.Bg.alpha, 0, "the new one faded")
	f.HasAnySecretAspect = function() return true end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0.6, "secret now: the game's look")
	eq(f.NineSlice.alpha, 1, "the game's look")
	eq(WS.Apply(f, SPEC), false, "not skinned while secret")
	f.HasAnySecretAspect = function() return false end
	eq(WS.Apply(f, SPEC), true, "plain again: skinned")
	eq(f.Bg.alpha, 0, "faded")
end)

test("a refused hook or decoration leaves the game's look, and a later Apply gets its hook", function()
	login({})
	local f = window()
	local hook = f.HookScript
	f.HookScript = function() error("refused") end
	eq(WS.Apply(f, SPEC), false, "hook refused")
	eq(f.NineSlice.alpha, 1, "the game's look")
	f.HookScript = hook
	eq(WS.Apply(f, SPEC), true, "later: skinned")
	eq(#f.hooks.OnShow, 1, "with its hook")
	local g = window()
	local CF = CreateFrame
	CreateFrame = function() error("refused") end
	eq(WS.Apply(g, SPEC), false, "decoration refused")
	CreateFrame = CF
	eq(g.NineSlice.alpha, 1, "the game's look")
end)

test("the game's own new alpha or title font is kept, not overwritten with the old one", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	f.Bg.alpha = 0.6   -- the game repaints it
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0, "faded again")
	f.Bg.alpha = 0.6
	local t = f.TitleContainer.TitleText
	t.font = "Fonts\\OTHER.TTF"   -- the game sets its title font anew
	turnSecret(f)
	eq(f.Bg.alpha, 0.6, "the game's new alpha kept")
	eq(t.font, "Fonts\\OTHER.TTF", "the game's new font kept")
end)

test("only a frame that says it has no secret aspect may be anchored to; a window not loaded is not", function()
	login({})
	local f = window()
	eq(WS.AnchorSafe(f), true, "")
	f.HasAnySecretAspect = function() return true end
	eq(WS.AnchorSafe(f), false, "secret")
	f.HasAnySecretAspect = function() error("refused") end
	eq(WS.AnchorSafe(f), false, "unreadable")
	f.HasAnySecretAspect = nil
	eq(WS.AnchorSafe(f), false, "cannot tell")
	eq(WS.AnchorSafe(nil), false, "the spells window not loaded")
end)

-- a WowStyle1 drop-down: its field, its arrow and its text; a filter one with a reset button
local function dropdown(filter)
	local d = CreateFrame("Button")
	d.Background, d.Text = texture(), texture()
	if not filter then d.Arrow = texture() end
	if filter then d.ResetButton = CreateFrame("Button") end
	d.HasAnySecretAspect = function() return false end
	d.height = 25
	return d
end

test("drop-downs in our look with a thin arrow; the text and a filter's reset button left alone", function()
	login({})
	local f = window()
	f.keysBefore.Status, f.keysBefore.Filter, f.keysBefore.Broken = true, true, true
	f.Status, f.Filter, f.Broken = dropdown(), dropdown(true), dropdown()
	f.Broken.Background = nil
	WS.Apply(f, { art = SPEC.art, dropdowns = { "Status", "Filter", "Broken" } })
	eq(f.Status.Background.alpha + f.Status.Arrow.alpha, 0, "field and arrow faded")
	eq(f.Status.Text.alpha, 1, "its text stays")
	eq(f.Filter.Background.alpha, 0, "the filter's field faded")
	eq(f.Filter.ResetButton.hooks, nil, "its reset button untouched")
	eq(decoOf[f.Status]:IsShown() and decoOf[f.Filter]:IsShown(), true, "ours under both")
	eq(f.Broken.Arrow.alpha, 1, "no field: whole")
	f.Status.Arrow.SetAtlas = function(self, a) self.atlas = a end
	f.Status.Arrow:SetAtlas("common-dropdown-a-button-hover")
	eq(f.Status.Arrow.alpha, 0, "an atlas swap keeps it faded")
	hover(f.Status, true)
	eq(decoOf[f.Status].hbBorder.top.color[1], (HB.Style.Color("accent")), "lit under the mouse")
	WS.Remove(f)
	eq(f.Status.Background.alpha + f.Status.Arrow.alpha, 2, "put back")
end)

-- a large side tab: its frame art, the selected art the game shows or hides, the hover art
local function sideTab(selected)
	local t = CreateFrame("Frame")
	t.Background, t.SelectedTexture, t.HighlightTexture, t.Icon, t.TabGlow = texture(), texture(), texture(), texture(), texture()
	if not selected then t.SelectedTexture:Hide() end
	t.HasAnySecretAspect = function() return false end
	return t
end

test("pooled side tabs: our look, following the selection, re-acquired while the window shows", function()
	login({})
	local f = window()
	local one, two = sideTab(true), sideTab(false)
	f.keysBefore.socialTabPool = true
	f.socialTabPool = pool(one, two)
	WS.Apply(f, { art = SPEC.art, pools = { { "socialTabPool", "sidetab" } } })
	local accent = (HB.Style.Color("accent"))
	eq(one.Background.alpha + one.SelectedTexture.alpha + one.HighlightTexture.alpha, 0, "faded")
	eq(one.Icon.alpha + one.TabGlow.alpha, 2, "icon and glow stay")
	eq(edgeOf(one), accent, "the selected one lit")
	eq(edgeOf(two) ~= accent, true, "the other not")
	-- the game refreshes its tabs: releases all, re-acquires the same frames with the selection moved
	one.SelectedTexture:Hide() two.SelectedTexture:Show()
	update(one) update(two)
	eq(edgeOf(two), accent, "the new selection lit")
	eq(edgeOf(one) ~= accent, true, "the old one not")
	local three = sideTab(false)
	f.socialTabPool.active[three] = true
	tick(f)
	eq(three.Background.alpha, 0, "a new tab skinned on the next tick")
	two.SelectedTexture.IsShown = function() return nil end
	update(two)
	eq(edgeOf(two), accent, "unreadable: the last selection stands")
	two.SelectedTexture.IsShown = nil
	WS.Remove(f)
	eq(one.Background.alpha + three.Background.alpha, 2, "put back")
end)

-- a right side tab: an unnamed frame texture in its BORDER layer, an icon, state textures
local function rightTab(extra)
	local t = CreateFrame("CheckButton")
	local function tex(layer)
		local r = texture()
		r.GetDrawLayer = function() return layer end
		r.GetObjectType = function() return "Texture" end
		r.GetName = function() return nil end
		return r
	end
	local frameArt = tex("BORDER")
	t.Icon = tex("ARTWORK")
	local states = { normal = texture(), highlight = texture(), checked = texture() }
	t.GetNormalTexture = function() return states.normal end
	t.GetHighlightTexture = function() return states.highlight end
	t.GetCheckedTexture = function() return states.checked end
	local regions = { frameArt, t.Icon }
	if extra then
		local more = tex("BORDER")
		if extra == "named" then more.GetName = function() return "SomeTabArt" end end
		if extra == "text" then more.GetObjectType = function() return "FontString" end end
		regions[#regions + 1] = more
		t.more = more
	end
	t.GetRegions = function() return unpack(regions) end
	t.GetChecked = function(self) return self.on == true end
	t.frameArt, t.states = frameArt, states
	t.HasAnySecretAspect = function() return false end
	return t
end

test("right side tabs: the unnamed frame art faded, the checked one lit; an unclear one left whole", function()
	login({})
	local f = window()
	f.keysBefore.ChatTab, f.keysBefore.RosterTab, f.keysBefore.Odd = true, true, true
	f.ChatTab, f.RosterTab, f.Odd = rightTab(), rightTab(), rightTab(true)
	f.ChatTab.on = true
	WS.Apply(f, { art = SPEC.art, righttabs = { "ChatTab", "RosterTab", "Odd" } })
	local accent = (HB.Style.Color("accent"))
	eq(f.ChatTab.frameArt.alpha + f.ChatTab.states.checked.alpha + f.ChatTab.states.normal.alpha, 0, "faded")
	eq(f.ChatTab.Icon.alpha, 1, "the icon stays")
	eq(edgeOf(f.ChatTab), accent, "checked: lit")
	eq(edgeOf(f.RosterTab) ~= accent, true, "unchecked: not")
	f.ChatTab.on, f.RosterTab.on = false, true
	update(f.ChatTab) update(f.RosterTab)
	eq(edgeOf(f.RosterTab), accent, "the game's new choice lit")
	eq(f.Odd.frameArt.alpha + f.Odd.more.alpha, 2, "two unnamed frame textures: left whole")
	eq(f.Odd.states.normal.alpha, 1, "its state textures too")
	f.RosterTab.GetRegions = function() error("refused") end
	WS.Apply(f, { art = SPEC.art, righttabs = { "RosterTab" } })
	eq(f.RosterTab.frameArt.alpha, 1, "regions unreadable: whole")
	local g = window()
	g.keysBefore.Unclear, g.keysBefore.Named, g.keysBefore.Text = true, true, true
	g.Unclear, g.Named, g.Text = rightTab(true), rightTab("named"), rightTab("text")
	g.Unclear.more.GetDrawLayer = function() error("refused") end
	WS.Apply(g, { art = SPEC.art, righttabs = { "Unclear", "Named", "Text" } })
	eq(g.Unclear.frameArt.alpha, 1, "another region that will not say its layer: whole")
	eq(g.Named.frameArt.alpha, 0, "a named texture in the layer is not a candidate")
	eq(g.Named.more.alpha, 1, "and is left alone")
	eq(g.Text.frameArt.alpha, 0, "a font string in the layer is not a candidate")
end)

test("the maximize and minimize buttons in our look with a plus and a minus", function()
	login({})
	local f = window()
	f.keysBefore.MaximizeMinimizeFrame = true
	f.MaximizeMinimizeFrame = CreateFrame("Frame")
	f.MaximizeMinimizeFrame.MaximizeButton, f.MaximizeMinimizeFrame.MinimizeButton = closeButton(), closeButton()
	local lines = {}
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, ...)
		local d = create(kind, name, parent, ...)
		local make = d.CreateTexture
		d.CreateTexture = function(self, ...)
			local tex = make(self, ...)
			lines[parent] = (lines[parent] or 0) + 1
			return tex
		end
		return d
	end
	WS.Apply(f, { art = SPEC.art, maxmin = "MaximizeMinimizeFrame" })
	CreateFrame = create
	local max, min = f.MaximizeMinimizeFrame.MaximizeButton, f.MaximizeMinimizeFrame.MinimizeButton
	eq(max.states.normal.alpha + min.states.normal.alpha, 0, "their red art faded")
	eq(decoOf[max]:IsShown() and decoOf[min]:IsShown(), true, "ours on both")
	eq(lines[max] - lines[min], 1, "a plus has one stroke more than a minus")
	WS.Remove(f)
	eq(max.states.normal.alpha, 1, "put back")
end)

-- a search box: three pieces (SearchBoxTemplate) or one background (its nine-slice
-- variant), a magnifier, a clear button and instruction text; focus as the game says
local function searchBox(nineSlice)
	local b = CreateFrame("EditBox")
	if nineSlice then b.Background = texture() else b.Left, b.Middle, b.Right = texture(), texture(), texture() end
	b.searchIcon, b.Instructions = texture(), texture()
	b.clearButton = CreateFrame("Button")
	b.HasFocus = function(self) return self.focus end
	b.HasAnySecretAspect = function() return false end
	return b
end

test("search boxes in our look, lit while they have the focus; magnifier, clear button and text left alone", function()
	login({})
	local f = window()
	f.keysBefore.Search, f.keysBefore.Bar, f.keysBefore.Broken = true, true, true
	f.Search, f.Bar, f.Broken = searchBox(), searchBox(true), searchBox()
	f.Broken.Middle = nil
	f.Search.focus = false
	WS.Apply(f, { art = SPEC.art, searchboxes = { "Search", "Bar", "Broken" } })
	local accent = (HB.Style.Color("accent"))
	eq(f.Search.Left.alpha + f.Search.Middle.alpha + f.Search.Right.alpha + f.Bar.Background.alpha, 0, "both shapes faded")
	eq(f.Search.searchIcon.alpha + f.Search.Instructions.alpha + f.Bar.searchIcon.alpha, 3, "magnifier and text stay")
	eq(f.Search.clearButton.hooks, nil, "the clear button untouched")
	eq(decoOf[f.Search].point[2], f.Search.Right, "the three-piece one: ours spans the game's pieces")
	eq(decoOf[f.Bar].point, nil, "the nine-slice one: the box's own rect")
	eq(f.Broken.Left.alpha, 1, "a piece missing: whole")
	eq(edgeOf(f.Search) ~= accent, true, "no focus: not lit")
	f.Search.focus = true
	update(f.Search)
	eq(edgeOf(f.Search), accent, "focused, the mouse elsewhere: lit")
	f.Search.HasFocus = function() error("refused") end
	update(f.Search)
	eq(edgeOf(f.Search), accent, "unreadable: the last state stands")
	f.Search.HasFocus = function(self) return self.focus end
	WS.Apply(f, { art = SPEC.art, searchboxes = { "Search", "Bar" } })
	eq(edgeOf(f.Search), accent, "applied again while focused: still lit")
	f.Search.focus = false
	update(f.Search)
	eq(edgeOf(f.Search) ~= accent, true, "focus cleared: not lit")
	f.Search.clearButton.shown = true
	WS.Remove(f)
	eq(f.Search.Left.alpha + f.Bar.Background.alpha, 2, "put back")
	eq(f.Search.clearButton.shown, true, "a shown clear button stays shown")
end)

test("square icon buttons in our look with their icon kept, lit under the mouse", function()
	login({})
	local f = window()
	f.keysBefore.Menu = true
	f.Menu = closeButton()
	f.Menu.Icon = texture()
	WS.Apply(f, { art = SPEC.art, squares = { "Menu" } })
	eq(f.Menu.states.normal.alpha, 0, "its square art faded")
	eq(f.Menu.Icon.alpha, 1, "its icon stays")
	hover(f.Menu, true)
	eq(edgeOf(f.Menu), (HB.Style.Color("accent")), "lit under the mouse")
	WS.Remove(f)
	eq(f.Menu.states.normal.alpha, 1, "put back")
end)

-- a MinimalTabTemplate tab: three pieces; the game swaps their atlases and answers IsSelected
local function minimalTab(selected)
	local t = CreateFrame("Button")
	t.Left, t.Middle, t.Right = texture(), texture(), texture()
	t.selected = selected
	t.IsSelected = function(self) return self.selected end
	t.HasAnySecretAspect = function() return false end
	return t
end

test("minimal tabs in our look, lit as the game's IsSelected says; an unreadable answer keeps the last", function()
	login({})
	local f = window()
	f.keysBefore.GameTab, f.keysBefore.AddOnsTab = true, true
	f.GameTab, f.AddOnsTab = minimalTab(true), minimalTab(false)
	local game, addons = f.GameTab, f.AddOnsTab
	WS.Apply(f, { art = SPEC.art, minitabs = { "GameTab", "AddOnsTab" } })
	local accent = (HB.Style.Color("accent"))
	eq(game.Left.alpha + game.Middle.alpha + addons.Right.alpha, 0, "faded")
	eq(edgeOf(game), accent, "the selected one lit")
	eq(edgeOf(addons) ~= accent, true, "the other not")
	game.selected, addons.selected = false, true
	update(game) update(addons)
	eq(edgeOf(addons), accent, "the new selection lit")
	eq(edgeOf(game) ~= accent, true, "the old one not")
	addons.IsSelected = function() error("secret") end
	update(addons)
	eq(edgeOf(addons), accent, "unreadable: the last state stands")
	WS.Remove(f)
	eq(game.Left.alpha + addons.Middle.alpha, 2, "put back with the window")
end)

test("a minimal tab missing a piece keeps the game's look", function()
	login({})
	local f = window()
	f.keysBefore.GameTab = true
	f.GameTab = minimalTab(true)
	f.GameTab.Middle = nil
	WS.Apply(f, { art = SPEC.art, minitabs = { "GameTab" } })
	eq(f.GameTab.Left.alpha, 1, "whole")
	eq(decoOf[f.GameTab], nil, "nothing of ours on it")
	eq(f.NineSlice.alpha, 0, "the window still skinned")
end)

-- a nameless child frame holding textures by layer, as the character window's pane hosts
local function paneHost(...)
	local host = CreateFrame("Frame")
	local regions = {}
	for _, layer in ipairs({ ... }) do
		local r = texture()
		r.GetDrawLayer = function() return layer end
		r.GetObjectType = function() return "Texture" end
		r.GetName = function() return nil end
		regions[#regions + 1] = r
	end
	host.GetRegions = function() return unpack(regions) end
	host.regions = regions
	return host
end

test("an unnamed backdrop: the one unnamed texture in a layer faded with the window, put back with it", function()
	login({})
	local f = window()
	f.keysBefore.Left, f.keysBefore.Right = true, true
	f.Left = paneHost("BACKGROUND", "ARTWORK")
	f.Right = paneHost("BACKGROUND")
	local stone = f.Right.regions[1]
	local named = texture()
	named.GetDrawLayer = function() return "BACKGROUND" end
	named.GetObjectType = function() return "Texture" end
	named.GetName = function() return "PaneStoneBg" end
	f.Right.regions[2] = named
	WS.Apply(f, { art = SPEC.art, unnamed = { { "Left", "BACKGROUND" }, { "Right", "BACKGROUND" } } })
	eq(f.Left.regions[1].alpha, 0, "the left backdrop")
	eq(f.Left.regions[2].alpha, 1, "another layer is not it")
	eq(stone.alpha, 0, "the right backdrop")
	eq(named.alpha, 1, "a named texture in the layer is left alone")
	eq(#f.calls, 0, "nothing moved or resized")
	eq(newKeys(f), "", "nothing written on the window")
	WS.Remove(f)
	eq(f.Left.regions[1].alpha + stone.alpha, 2, "put back with the window")
end)

test("an unnamed backdrop that is not one clear texture keeps the game's look; the window is still skinned", function()
	login({})
	local f = window()
	f.keysBefore.Two, f.keysBefore.Unclear = true, true
	f.Two = paneHost("BACKGROUND", "BACKGROUND")
	f.Unclear = paneHost("BACKGROUND", "BACKGROUND")
	f.Unclear.regions[2].GetObjectType = function() error("refused") end
	WS.Apply(f, { art = SPEC.art, unnamed = { { "Two", "BACKGROUND" }, { "Unclear", "BACKGROUND" }, { "Missing", "BACKGROUND" } } })
	eq(f.Two.regions[1].alpha + f.Two.regions[2].alpha, 2, "two candidates: neither")
	eq(f.Unclear.regions[1].alpha, 1, "a region that will not say what it is: nothing chosen")
	eq(f.NineSlice.alpha, 0, "the window skinned")
end)

test("a title with only a global name is reached; a key path is still found first; both put back", function()
	login({})
	local f = window()
	local global = CreateFrame("Frame", "TestWindowTitle")
	global.font, global.fontSize = "Fonts\\GAME.TTF", 12
	TestWindowTitle = global
	WS.Apply(f, { art = SPEC.art, title = "TestWindowTitle" })
	eq(global.font, HB.Style.Font("bold"), "the global title in our font")
	WS.Remove(f)
	eq(global.font, "Fonts\\GAME.TTF", "and back")
	local g = window()
	g.keysBefore.TestWindowTitle = true
	g.TestWindowTitle = CreateFrame("Frame")
	g.TestWindowTitle.font, g.TestWindowTitle.fontSize = "Fonts\\GAME.TTF", 14
	global.font = "Fonts\\GAME.TTF"
	WS.Apply(g, { art = SPEC.art, title = "TestWindowTitle" })
	eq(g.TestWindowTitle.font, HB.Style.Font("bold"), "the window's own key wins")
	eq(global.font, "Fonts\\GAME.TTF", "the global left alone")
	TestWindowTitle = nil
end)

test("optional art with only a global name: faded with the window and put back; never a stand-in for a key", function()
	login({})
	local f = window()
	TestWindowStrip = region()
	WS.Apply(f, { art = SPEC.art, globalextra = { "TestWindowStrip", "TestWindowNothing" } })
	eq(TestWindowStrip.alpha, 0, "optional: faded, a missing one passed over")
	WS.Remove(f)
	eq(TestWindowStrip.alpha, 1, "put back")
	-- a key missing on the window is not looked up globally, required or optional
	Bg, Background = region(), region()
	local g = window()
	g.Bg = nil
	g.keysBefore.Bg = nil
	WS.Apply(g, { art = SPEC.art })
	eq(g.NineSlice.alpha, 1, "a missing required piece still refuses the window")
	eq(Bg.alpha, 1, "the same-named global untouched")
	local h = window()
	WS.Apply(h, { art = SPEC.art, extra = { "Background" } })
	eq(h.NineSlice.alpha, 0, "skinned")
	eq(Background.alpha, 1, "an optional piece missing on the window: the global untouched")
	TestWindowStrip, Bg, Background = nil, nil, nil
end)

test("required art with only a global name: all or nothing, even with no key art", function()
	login({})
	local f = window()
	TestWindowEdgeA, TestWindowEdgeB = region(), region()
	WS.Apply(f, { art = {}, globalart = { "TestWindowEdgeA", "TestWindowEdgeB", "TestWindowEdgeC" } })
	eq(TestWindowEdgeA.alpha + TestWindowEdgeB.alpha, 2, "one missing: the window refused, the present ones untouched")
	TestWindowEdgeC = region()
	WS.Apply(f, { art = {}, globalart = { "TestWindowEdgeA", "TestWindowEdgeB", "TestWindowEdgeC" } })
	eq(TestWindowEdgeA.alpha + TestWindowEdgeB.alpha + TestWindowEdgeC.alpha, 0, "all there: faded")
	WS.Remove(f)
	eq(TestWindowEdgeA.alpha + TestWindowEdgeB.alpha + TestWindowEdgeC.alpha, 3, "put back")
	TestWindowEdgeA, TestWindowEdgeB, TestWindowEdgeC = nil, nil, nil
end)

test("a shadowed texture: the one of that name its global no longer reaches is faded and put back", function()
	login({})
	local f = window()
	local function named(name)
		local r = texture()
		r.GetDrawLayer = function() return "BACKGROUND" end
		r.GetObjectType = function() return "Texture" end
		r.GetName = function() return name end
		return r
	end
	local rock, stone, other = named("TestPageBg"), named("TestPageBg"), named(nil)
	TestPageBg = stone
	local regions = { rock, stone, other }
	f.GetRegions = function() return unpack(regions) end
	WS.Apply(f, { art = SPEC.art, shadowed = { { "", "BACKGROUND", "TestPageBg" } } })
	eq(rock.alpha, 0, "the shadowed one, on the window itself")
	eq(stone.alpha + other.alpha, 2, "the global's own and an unnamed one left alone")
	WS.Remove(f)
	eq(rock.alpha, 1, "put back")
	local twice = named("TestPageBg")
	regions[3] = twice
	WS.Apply(f, { art = SPEC.art, shadowed = { { "", "BACKGROUND", "TestPageBg" } } })
	eq(rock.alpha + twice.alpha, 2, "two candidates: nothing chosen")
	eq(f.NineSlice.alpha, 0, "the window still skinned")
	TestPageBg = nil
end)

test("a bare window: our decoration without fill or edge, its art still faded", function()
	login({})
	local f = window()
	WS.Apply(f, { art = SPEC.art, bare = true })
	eq(f.NineSlice.alpha, 0, "its art faded")
	eq(decoOf[f].hbBorder.bgToken .. "/" .. decoOf[f].hbBorder.borderToken, "none/none", "no fill, no edge")
	local g = window()
	WS.Apply(g, { art = SPEC.art })
	eq(decoOf[g].hbBorder.bgToken .. "/" .. decoOf[g].hbBorder.borderToken, "bg/border", "a window as usual")
end)

test("a spec without its art list is refused; an empty one is a choice", function()
	login({})
	local f = window()
	local before = f.Bg.alpha
	eq(WS.Apply(f, { extra = { "Bg" } }), false, "no art list: refused")
	eq(f.Bg.alpha, before, "nothing faded")
	local g = window()
	eq(WS.Apply(g, { art = {}, extra = { "Bg" } }), true, "an empty art list: skinned")
	eq(g.Bg.alpha, 0, "its extra faded")
end)

-- a MinimalCheckboxTemplate tick box: its box and check mark art; the game answers GetChecked
local function tickBox(checked)
	local b = CreateFrame("CheckButton")
	b.NormalTexture, b.PushedTexture, b.HighlightTexture = texture(), texture(), texture()
	b.CheckedTexture, b.DisabledCheckedTexture = texture(), texture()
	b.checked = checked
	b.GetChecked = function(self) return self.checked end
	b.HasAnySecretAspect = function() return false end
	return b
end

test("tick boxes in our look: the game's box and check mark faded, our tick only while checked; put back", function()
	login({})
	local f = window()
	f.keysBefore.Force, f.keysBefore.Plain = true, true
	f.Force, f.Plain = tickBox(true), tickBox(false)
	local strokes = {}
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, ...)
		local d = create(kind, name, parent, ...)
		local make = d.CreateTexture
		d.CreateTexture = function(self, ...)
			local tex = make(self, ...)
			local turn = tex.SetRotation
			tex.SetRotation = function(line, r, ...)
				strokes[parent] = strokes[parent] or {}
				strokes[parent][line] = true
				if turn then return turn(line, r, ...) end
			end
			return tex
		end
		return d
	end
	WS.Apply(f, { art = SPEC.art, checks = { "Force", "Plain" } })
	CreateFrame = create
	local force, plain = f.Force, f.Plain
	local function shown(b)
		local n = 0
		for line in pairs(strokes[b] or {}) do if line:IsShown() then n = n + 1 end end
		return n
	end
	eq(force.NormalTexture.alpha + force.CheckedTexture.alpha + plain.DisabledCheckedTexture.alpha, 0,
		"the game's box and check mark faded")
	eq(shown(force), 2, "a checked box shows both strokes of our tick")
	eq(shown(plain), 0, "an unchecked one none")
	force.checked, plain.checked = false, true   -- changed by code, not a click
	update(force) update(plain)
	eq(shown(force), 0, "unchecked: the tick goes")
	eq(shown(plain), 2, "checked: the tick comes")
	hover(plain, true)
	eq(edgeOf(plain), (HB.Style.Color("accent")), "lit under the mouse")
	WS.Remove(f)
	eq(force.NormalTexture.alpha + force.CheckedTexture.alpha + plain.PushedTexture.alpha + plain.HighlightTexture.alpha, 4,
		"every piece put back")
	eq(newKeys(f), "", "nothing written on the window")
end)
