-- HaploBox's own widgets in the settings window: switches, dropdowns, inputs, the
-- sidebar state and the Reload UI button.


test("a switch shows its state in the accent colour and saves through the setter", function()
	login({ autoFFA = true }, standardTeam("Haplo"))
	HB.OpenOptions("loot")
	local t = HB.Test.SettingControls.autoFFA[1]
	eq(t:GetChecked(), true, "on")
	local r, g, b = HB.Style.Color("accent")
	assert(sameColor(t.track.color, r, g, b), "accent track while on")
	t:SetChecked(false)
	t.scripts.OnClick(t)
	t.scripts.PostClick(t)
	eq(HB.db.autoFFA, false, "saved")
	assert(not sameColor(t.track.color, r, g, b), "grey track while off")
end)

test("a dropdown lists the choices, saves the pick and closes", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("teamframe")
	local d = HB.Test.SettingControls.teamFrame[1]
	eq(d.value, "auto", "shows the current value")
	d.scripts.OnClick(d)
	local menu = HB.UI.OpenMenu()
	assert(menu, "the list opens")
	local pick
	for _, row in ipairs(menu.rows) do if row:IsShown() and row.value == "show" then pick = row end end
	assert(pick, "a row per choice")
	pick.scripts.OnClick(pick)
	eq(HB.db.teamFrame, "show", "saved through the setter")
	eq(HB.UI.OpenMenu(), nil, "closed after the pick")
	eq(d.value, "show", "the box shows the new value")
	d.scripts.OnClick(d)
	d.scripts.OnClick(d)
	eq(HB.UI.OpenMenu(), nil, "a second click on the box closes it")
end)

test("a disabled menu entry is greyed and cannot be picked", function()
	login({}, standardTeam("Haplo"))
	local owner = CreateFrame("Button", nil, UIParent)
	local picked
	HB.UI.ShowMenu(owner, { { text = "On", pick = function() picked = "on" end }, { text = "Off", disabled = true, pick = function() picked = "off" end } })
	local rows = HB.UI.OpenMenu().rows
	eq(rows[1]:IsEnabled(), true, "the plain entry")
	eq(rows[2]:IsEnabled(), false, "the disabled entry")
	eq(picked, nil, "nothing picked")
	HB.UI.CloseMenus()
end)

test("an open dropdown list never outlives its page or the window", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("teamframe")
	local d = HB.Test.SettingControls.teamFrame[1]
	d.scripts.OnClick(d)
	assert(HB.UI.OpenMenu(), "open")
	HB.OpenOptions("look")
	eq(HB.UI.OpenMenu(), nil, "closed by a page change")
	local font = HB.Test.SettingControls.styleFont[1]
	font.scripts.OnClick(font)
	assert(HB.UI.OpenMenu(), "open again")
	HB.Test.ShowSettingsSearch("ammo")
	eq(HB.UI.OpenMenu(), nil, "closed by a search")
	HB.OpenOptions("look")
	font.scripts.OnClick(font)
	local win = HB.Test.SettingsWindow()
	win:Hide()
	win.scripts.OnHide(win)
	eq(HB.UI.OpenMenu(), nil, "closed with the window")
	HB.OpenOptions("look")
	eq(HB.UI.OpenMenu(), nil, "reopening the window brings no list back")
end)

test("the search box shows its hint only while empty and not focused", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions()
	local box = HB.Test.SettingsWindow().search
	eq(box.placeholder.shown, true, "hint while empty")
	box:SetText("loot")
	box:Paint()
	eq(box.placeholder.shown, false, "no hint with text")
	box:SetText("")
	box.focused = true
	box:Paint()
	eq(box.placeholder.shown, false, "no hint while typing")
end)

test("sidebar dots and the Reload UI button show parts waiting for /reload", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("loot")
	local rows = HB.Test.SettingsSideRows()
	eq(rows.loot.dot.state, "on", "on")
	eq(rows.team.dot, nil, "general pages have no dot")
	eq(rows.loot.bar.shown, true, "the open page is marked")
	eq(rows.look.bar.shown, false, "the others are not")
	local win = HB.Test.SettingsWindow()
	eq(win.reload.highlight, false, "nothing waits")
	local t = HB.Test.SettingControls["module:loot"][1]
	t:SetChecked(false)
	t.scripts.OnClick(t)
	eq(rows.loot.dot.state, "reload", "waits for /reload")
	eq(win.reload.highlight, true, "the button says so")
	assert(win.status.text:find("reload"), "and the footer text")
	local reloaded = false
	ReloadUI = function() reloaded = true end
	win.reload.scripts.OnClick(win.reload)
	ReloadUI = nil
	eq(reloaded, true, "Reload UI reloads")
end)

test("the quick settings use the same widgets", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	HB.ToggleQuickSettings()
	local quick = HB.Test.QuickSettingsFrame()
	local view = quick.controls.teamFrameView
	assert(view.choices, "a dropdown for a choice")
	view.scripts.OnClick(view)
	local menu = HB.UI.OpenMenu()
	assert(menu, "opens its list")
	local other
	for _, row in ipairs(menu.rows) do if row:IsShown() and row.value ~= HB.db.teamFrameView then other = row end end
	menu.IsMouseOver = function() return true end
	quick.scripts.OnEvent(quick, "GLOBAL_MOUSE_DOWN")
	menu.IsMouseOver = nil
	eq(quick:IsShown(), true, "a click in its list keeps the popup open")
	other.scripts.OnClick(other)
	eq(HB.db.teamFrameView, other.value, "the pick saves")
	eq(HB.UI.OpenMenu(), nil, "and closes the list")
	view.scripts.OnClick(view)
	assert(HB.UI.OpenMenu(), "open again")
	HB.ToggleQuickSettings()
	eq(quick:IsShown(), false, "popup closed")
	quick.scripts.OnHide(quick)
	eq(HB.UI.OpenMenu(), nil, "its list closes with it")
end)

test("a scroll area: the bar hides while the content fits, the wheel stops at both ends, the thumb follows", function()
	login({}, standardTeam("Haplo"))
	local area = HB.UI.ScrollArea(UIParent)
	area:UpdateBar()
	eq(area.bar.shown, false, "fits: no bar")
	area.scrollRange = 200
	area.scripts.OnScrollRangeChanged(area)
	eq(area.bar.shown, true, "too long: bar")
	eq(area.bar.max, 200, "the bar spans the range")
	area.scripts.OnMouseWheel(area, -1)
	eq(area:GetVerticalScroll(), 40, "wheel down")
	eq(area.bar.value, 40, "thumb follows")
	for _ = 1, 10 do area.scripts.OnMouseWheel(area, -1) end
	eq(area:GetVerticalScroll(), 200, "stops at the end")
	for _ = 1, 10 do area.scripts.OnMouseWheel(area, 1) end
	eq(area:GetVerticalScroll(), 0, "stops at the top")
	area.bar.scripts.OnValueChanged(area.bar, 120)
	eq(area:GetVerticalScroll(), 120, "dragging the thumb scrolls")
end)

test("the close button sits on the header so its clicks are not taken by the drag area, and closes", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions()
	local win = HB.Test.SettingsWindow()
	eq(win.close:GetParent(), win.head, "on the header")
	win.close.scripts.OnClick(win.close)
	eq(win:IsShown(), false, "closed")
end)

test("one-pixel edges are drawn unsnapped so no side disappears", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("team")
	local b = HB.Test.SettingsWindow().close.hbBorder
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do eq(b[side].snap, false, side) end
end)

test("a kit button repaints when it is disabled and enabled again", function()
	login({}, standardTeam("Haplo"))
	local b = HB.UI.Button(UIParent, "Try", 60, 20)
	local S = HB.Style
	assert(sameColor(b.label.textColor, S.Color("text")), "enabled")
	b:SetEnabled(false)
	assert(sameColor(b.label.textColor, S.Color("textDim")), "dim text at once")
	eq(b.alpha == nil or b.alpha == 1, true, "the button itself is not faded")
	b:SetEnabled(true)
	assert(sameColor(b.label.textColor, S.Color("text")), "bright again")
end)

test("a dropdown list closes on a click outside it, not on its own button", function()
	login({}, standardTeam("Haplo"))
	local d = HB.UI.Dropdown(UIParent, 100, { "a", "b" }, nil, function() end)
	d.scripts.OnClick(d)
	local menu = HB.UI.OpenMenu()
	assert(menu, "open")
	d.IsMouseOver = function() return true end
	menu.scripts.OnEvent(menu, "GLOBAL_MOUSE_DOWN")
	assert(HB.UI.OpenMenu(), "a click on its button leaves it to the button")
	d.IsMouseOver = function() return false end
	menu.scripts.OnEvent(menu, "GLOBAL_MOUSE_DOWN")
	eq(HB.UI.OpenMenu(), nil, "a click elsewhere closes it")
end)

test("the kit menu: a title takes no click, a tick row stays open and repaints, a submenu counts as inside, the width fits", function()
	login({}, standardTeam("Haplo"))
	W.textWidth = function(t) return #t * 7 end
	local on, picked = false, nil
	local owner = HB.UI.Button(UIParent, "menu", 50, 20)
	HB.UI.ShowMenu(owner, {
		{ title = "Title" },
		{ text = "Tick", checked = function() return on end, toggle = function() on = not on end },
		{ divider = true },
		{ text = "More", submenu = { { text = "A much longer row", value = 3, pick = function(v) picked = v end } } },
	})
	local menu = HB.UI.OpenMenu()
	local title, tick, line, more = menu.rows[1], menu.rows[2], menu.rows[3], menu.rows[4]
	eq(title:IsEnabled(), false, "the title takes no click")
	eq(line:IsEnabled(), false, "nor the divider")
	eq(line.height < title.height, true, "the divider is thin")
	eq(tick.box.tick:IsShown(), false, "unticked")
	tick.scripts.OnClick(tick)
	eq(on, true, "toggled")
	eq(HB.UI.OpenMenu(), menu, "still open")
	eq(tick.box.tick:IsShown(), true, "and repainted")
	more.scripts.OnEnter(more)
	local sub = menu.sub
	eq(sub:IsShown(), true, "the submenu opens on hover")
	eq(sub.point[1] .. ">" .. sub.point[3], "TOPLEFT>TOPRIGHT", "to the right of a left-anchored menu")
	eq(sub.width >= #"A much longer row" * 7, true, "as wide as its widest row")
	eq(menu.width >= 50 and menu.width < sub.width, true, "each menu its own width")
	sub.IsMouseOver = function() return true end
	menu.scripts.OnEvent(menu, "GLOBAL_MOUSE_DOWN")
	eq(HB.UI.OpenMenu(), menu, "a click in the submenu is inside")
	sub.IsMouseOver = function() return false end
	tick.scripts.OnEnter(tick)
	eq(sub:IsShown(), false, "another row closes the submenu")
	more.scripts.OnEnter(more)
	sub.rows[1].scripts.OnClick(sub.rows[1])
	eq(picked, 3, "a pick gets its value")
	eq(HB.UI.OpenMenu(), nil, "and closes the menu")
	eq(sub:IsShown(), false, "with its submenu")
	W.textWidth = nil
end)

test("a button hidden while hovered is cold again for its next showing", function()
	login({}, standardTeam("Haplo"))
	local b = HB.UI.Button(UIParent, "x", 50, 20)
	b.scripts.OnEnter(b)
	assert(sameColor(b.hbBorder.bg.color, HB.Style.Color("hover")), "lighter while hovered")
	b.scripts.OnHide(b)
	assert(sameColor(b.hbBorder.bg.color, HB.Style.Color("control")), "cold again for its next showing")
end)

test("window titles follow the accent and buttons return to graphite after hover", function()
	login({}, standardTeam("Haplo"))
	HB.OpenOptions("look")
	local win = HB.Test.SettingsWindow()
	HB.SetOption("styleAccent", "class")
	assert(sameColor(win.title.textColor, HB.Style.Color("accent")))
	local b = win.reload
	b.scripts.OnEnter(b)
	assert(sameColor(b.hbBorder.bg.color, HB.Style.Color("hover")))
	b.scripts.OnLeave(b)
	assert(sameColor(b.hbBorder.bg.color, HB.Style.Color("control")))
end)

test("a kit button's states: hover, held, chosen and disabled each look their own", function()
	login({}, standardTeam("Haplo"))
	local UI, S = HB.UI, HB.Style
	local normal, selected, disabled = UI.Button(UIParent, "Normal", 90), UI.Button(UIParent, "Selected", 90), UI.Button(UIParent, "Disabled", 90)
	selected.highlight = true
	selected:Paint()
	disabled:SetEnabled(false)
	local function look(b, fill, edge, text, what)
		assert(sameColor(b.hbBorder.bg.color, S.Color(fill)), what .. ": fill " .. fill)
		assert(sameColor(b.hbBorder.top.color, S.Color(edge)), what .. ": edge " .. edge)
		assert(sameColor(b.label.textColor, S.Color(text)), what .. ": text " .. text)
		eq(b.alpha == nil or b.alpha == 1, true, what .. ": not faded")
	end
	look(normal, "control", "unknown", "text", "normal")
	look(selected, "control", "accent", "accent", "chosen")
	look(disabled, "control", "unknown", "textDim", "disabled")

	normal.scripts.OnEnter(normal)
	look(normal, "hover", "unknown", "text", "hover")
	look(selected, "control", "accent", "accent", "chosen while another is hovered")
	normal.scripts.OnMouseDown(normal)
	look(normal, "bg", "accent", "text", "held over hover")
	normal.scripts.OnMouseUp(normal)
	look(normal, "hover", "unknown", "text", "released: hover again")
	normal.scripts.OnLeave(normal)
	look(normal, "control", "unknown", "text", "left")

	selected.scripts.OnEnter(selected)
	look(selected, "hover", "accent", "accent", "chosen and hovered")
	selected.scripts.OnLeave(selected)
	look(selected, "control", "accent", "accent", "chosen after the mouse left")

	disabled.scripts.OnEnter(disabled)
	disabled.scripts.OnMouseDown(disabled)
	look(disabled, "control", "unknown", "textDim", "disabled takes no hover or press")

	normal.scripts.OnEnter(normal)
	normal.scripts.OnMouseDown(normal)
	normal.scripts.OnHide(normal)
	look(normal, "control", "unknown", "text", "hidden while held: cold")
	normal.scripts.OnMouseDown(normal)
	normal:SetEnabled(false)
	look(normal, "control", "unknown", "textDim", "disabled while held: the press is gone")
	normal:SetEnabled(true)
	look(normal, "control", "unknown", "text", "enabled again: no stale press")
end)

test("a glyph button dims its strokes while disabled", function()
	login({}, standardTeam("Haplo"))
	local b = HB.UI.CloseButton(UIParent)
	local S = HB.Style
	eq(#b.glyph, 2, "the x is two strokes")
	for _, l in ipairs(b.glyph) do assert(sameColor(l.color, S.Color("text")), "enabled: text colour") end
	b:SetEnabled(false)
	for _, l in ipairs(b.glyph) do assert(sameColor(l.color, S.Color("textDim")), "disabled: dim") end
	b:SetEnabled(true)
	for _, l in ipairs(b.glyph) do assert(sameColor(l.color, S.Color("text")), "enabled again") end
end)

test("close buttons: 20 in a window, 16 on a slim title bar; the settings' one keeps its old click area", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	HB.OpenOptions()
	local close = HB.Test.SettingsWindow().close
	eq(close.width .. "x" .. close.height, "20x20", "settings")
	eq(close.point[2] .. "," .. close.point[3], "-12,-12", "centred where the 24 one was")
	eq(table.concat(close.hitInsets, ","), "-2,-2,-2,-2", "and taking clicks on the same 24")
	HB.ToggleQuickSettings()
	local quick = HB.Test.QuickSettingsFrame().close
	eq(quick.width .. "x" .. quick.height, "20x20", "quick settings")
	local slim = HB.UI.CloseButton(UIParent, true)
	eq(slim.width .. "x" .. slim.height, "16x16", "slim")
	local win = HB.Unlock.Window("HaploBoxTestCloseWindow", { id = "testclose", title = "t", posKey = "testClosePos", defaultPoint = { "CENTER", 0, 0 } })
	eq(win.close.width .. "x" .. win.close.height, "20x20", "a window")
end)

test("buttons are 22 high in a window by default; the settings' lower ones keep their click area", function()
	login({}, standardTeam("Haplo"))
	eq(HB.UI.BUTTON_H .. "," .. HB.UI.SLIM_H, "22,16", "the two heights")
	eq(HB.UI.Button(UIParent, "x", 50).height, 22, "the default")
	HB.OpenOptions("frame")
	for _, b in ipairs(HB.Test.SettingControls.partyScale) do eq(b.height, 22, "a scale's " .. b:GetText()) end
	local reload = HB.Test.SettingsWindow().reload
	eq(reload.height, 22, "Reload UI")
	eq(table.concat(reload.hitInsets, ","), "0,0,-1,-1", "takes clicks on the 24 it had")
	local open = HaploBoxOptions.open
	eq(open.height, 22, "the entry in the game's settings")
	eq(open.point[5], -13, "centred where the 24 one was")
	eq(table.concat(open.hitInsets, ","), "0,0,-1,-1", "takes clicks on the 24 it had")
end)

test("windows keep one edge space: quick settings, a question, the unlock bar", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local inset = HB.Style.INSET
	eq(inset, 8, "the windows' edge space")
	HB.ToggleQuickSettings()
	local quick = HB.Test.QuickSettingsFrame()
	eq(quick.title.point[2], inset, "quick settings: the title")
	eq(quick.full.point[2] .. "," .. quick.full.width, inset .. "," .. 360 - 2 * inset, "its last button from edge to edge")
	eq(quick.height + quick.full.point[3] - quick.full.height, inset, "and the same space under it")
	HB.UI.Ask({ id = "edge", text = "?", accept = function() end })
	eq(HaploBoxQuestion.title.point[2] .. "," .. HaploBoxQuestion.title.point[3], inset .. "," .. -inset, "a question: the title")
	eq(HaploBoxQuestion.yes.point[5], inset, "its buttons over the bottom edge")
	HB.UI.HideAsk("edge")
	HB.Unlock.Open()
	eq(HaploBoxUnlockBanner.title.point[2] .. "," .. HaploBoxUnlockBanner.title.point[3], inset .. "," .. -inset, "the unlock bar: the title")
	eq(HaploBoxUnlockBanner.done.point[2] .. "," .. HaploBoxUnlockBanner.done.point[3], -inset .. "," .. inset, "Done in its corner")
	HB.Unlock.Close()
end)
