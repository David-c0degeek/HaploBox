-- Skins: the game's windows in our look; the game's art faded, our backdrop behind, state
-- art the game shows left alone, and a /reload to switch.

local function plain(f) f.HasAnySecretAspect = function() return false end return f end
local function frame(kind, name) return plain(CreateFrame(kind or "Frame", name)) end
local function tex(f) return f:CreateTexture() end

-- our backdrops: the frame made with a game frame as its parent
local made = {}
local createFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
	local f = createFrame(kind, name, parent, ...)
	if parent then made[parent] = f end
	return f
end

local function rgb(fs) return table.concat({ fs:GetTextColor() }, ",") end
local function on() login({ modules = { skins = true } }) end
local function edgeIs(f, token, what)
	local r, g, b = HB.Style.Color(token)
	local c = made[f].hbBorder.top.color
	eq(c[1] == r and c[2] == g and c[3] == b, true, what)
end

local function tradeWindow()
	local trade = frame("Frame", "TradeFrame")
	trade.art = tex(trade)
	trade.NineSlice = frame()
	local accept = frame("Button", "TradeFrameTradeButton")
	accept.Left, accept.Middle, accept.Right = tex(accept), tex(accept), tex(accept)
	accept.WarningIcon = tex(accept)
	accept.WarningIcon:Hide()
	local highlight = frame("Frame", "TradeHighlightPlayer")
	highlight.art = tex(highlight)
	local slot = frame("Frame", "TradePlayerItem1")
	TradePlayerItem1SlotTexture = tex(slot)
	local item = frame("Button", "TradePlayerItem1ItemButton")
	item.icon, item.IconBorder = tex(item), tex(item)
	return trade, accept, highlight, item
end
local function clearTrade()
	TradeFrame, TradeFrameTradeButton, TradeHighlightPlayer, TradePlayerItem1 = nil, nil, nil, nil
	TradePlayerItem1SlotTexture, TradePlayerItem1ItemButton = nil, nil
end

test("off by default: the game's windows keep their look", function()
	local trade = tradeWindow()
	login({})
	eq(trade.art.alpha, nil, "untouched")
	eq(made[trade], nil, "no backdrop")
	clearTrade()
end)

test("trade: its art faded behind our backdrop; the warning icon and accept highlight stay the game's", function()
	local trade, accept, highlight, item = tradeWindow()
	on()
	eq(trade.art.alpha, 0, "the window's own art")
	eq(trade.NineSlice.alpha, 0, "its frame")
	eq(made[trade] ~= nil, true, "our backdrop")
	eq(accept.Middle.alpha, 0, "the trade button's pieces")
	eq(accept.WarningIcon.alpha, nil, "the warning icon left alone")
	accept.WarningIcon:Show()
	eq(accept.WarningIcon:IsShown(), true, "the game shows it as before")
	eq(highlight.art.alpha, nil, "the accept highlight left alone")
	eq(TradePlayerItem1SlotTexture.alpha, 0, "the slot art")
	eq(item.IconBorder.alpha, 0, "the quality border faded")
	clearTrade()
end)

test("an item's edge follows the quality colour the game gives its border", function()
	local _, _, _, item = tradeWindow()
	on()
	item.IconBorder:SetVertexColor(0.1, 1, 0.1)
	eq(made[item].hbBorder.top.color[2], 1, "green for an uncommon item")
	item.IconBorder:Hide()
	edgeIs(item, "border", "our edge once the game hides it")
	item.IconBorder:SetVertexColor(0.6, 0.2, 1)
	item.IconBorder:SetShown(true)
	eq(made[item].hbBorder.top.color[3], 1, "a slot filled: its colour")
	item.IconBorder:SetShown(false)
	edgeIs(item, "border", "a slot cleared: our edge")
	clearTrade()
end)

test("a forbidden window is left alone", function()
	local trade = tradeWindow()
	trade.IsForbidden = function() return true end
	on()
	eq(trade.art.alpha, nil, "untouched")
	clearTrade()
end)

-- the macro window with its icon picker: rows the scroll box shows
local function macroWindow()
	local f = frame("Frame", "MacroFrame")
	f.art = tex(f)
	f.MacroSelector = frame()
	local box = frame()
	box.rows = {}
	box.ForEachFrame = function(self, fn) for _, r in ipairs(self.rows) do fn(r) end end
	box.Update = function() end
	f.MacroSelector.ScrollBox = box
	return f, box
end
local function row()
	local r = frame("CheckButton")
	r.slot = tex(r)
	r.Icon = tex(r)
	return r
end

test("a load-on-demand window is skinned when its addon loads, after combat when it loads in combat", function()
	local f = macroWindow()
	on()
	eq(f.art.alpha, nil, "not loaded yet")
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_MacroUI")
	eq(f.art.alpha, nil, "waits for the end of combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.art.alpha, 0, "skinned then")
	MacroFrame = nil
end)

test("scroll box rows: each skinned once; in combat after it ends; an unreadable one when readable", function()
	local _, box = macroWindow()
	local first = row()
	box.rows = { first }
	on()
	fire("ADDON_LOADED", "Blizzard_MacroUI")
	eq(first.slot.alpha, 0, "a shown row's slot art")
	eq(first.Icon.alpha, nil, "its icon stays")
	local backdrop = made[first]
	box:Update()
	eq(made[first], backdrop, "skinned once")
	W.combat = true
	local late, gone = row(), row()
	box.rows = { first, late, gone }
	box:Update()
	eq(late.slot.alpha, nil, "a row made in combat waits")
	box.rows = { first, late }
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(late.slot.alpha, 0, "skinned when combat ends")
	eq(gone.slot.alpha, nil, "a row released before then is left")
	W.combat = true
	local queued = row()
	box.rows = { queued }
	box:Update()
	box.IsForbidden = function() return true end
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(queued.slot.alpha, nil, "a box forbidden before combat ends is left")
	box.IsForbidden = nil
	local secret = row()
	secret.HasAnySecretAspect = function() return true end
	box.rows = { secret }
	box:Update()
	eq(secret.slot.alpha, nil, "an unreadable row is skipped")
	secret.HasAnySecretAspect = function() return false end
	box:Update()
	eq(secret.slot.alpha, 0, "and skinned once readable")
	MacroFrame = nil
end)

local function runHooks(b, script) for _, fn in ipairs(b.hooks and b.hooks[script] or {}) do fn(b) end end
local function fillIs(f, token, what)
	local r, g, b = HB.Style.Color(token)
	local c = made[f].hbBorder.bg.color
	eq(c[1] == r and c[2] == g and c[3] == b, true, what)
end

test("a tab's edge shows which tab is selected, as the game selects them", function()
	PanelTemplates_SelectTab = function(t) t.LeftActive:Show() end
	PanelTemplates_DeselectTab = function(t) t.LeftActive:Hide() end
	macroWindow()
	local tab = frame("Button", "MacroFrameTab1")
	tab.Left, tab.LeftActive = tex(tab), tex(tab)
	on()
	fire("ADDON_LOADED", "Blizzard_MacroUI")
	eq(tab.Left.alpha + tab.LeftActive.alpha, 0, "its art faded")
	edgeIs(tab, "accent", "selected")
	PanelTemplates_DeselectTab(tab)
	edgeIs(tab, "border", "deselected")
	PanelTemplates_SelectTab(tab)
	edgeIs(tab, "accent", "selected again")
	tab.disabled = true   -- the game disables the tab it selects
	runHooks(tab, "OnDisable")
	edgeIs(tab, "accent", "the selected tab keeps its edge while disabled")
	runHooks(tab, "OnEnter")
	fillIs(tab, "footer", "and takes no hover fill")
	tab.disabled = nil
	runHooks(tab, "OnEnable")
	PanelTemplates_DeselectTab(tab)
	edgeIs(tab, "border", "deselected under the mouse: the border edge")
	fillIs(tab, "hover", "with the hover fill")
	MacroFrame, MacroFrameTab1, PanelTemplates_SelectTab, PanelTemplates_DeselectTab = nil, nil, nil, nil
end)

test("a skinned button: lighter under the mouse, darker with the accent edge while held, neither while disabled", function()
	local p = frame("Frame", "StaticPopup1")
	p.BG, p.ButtonContainer = frame(), frame()
	local b = frame("Button")
	p.ButtonContainer.Button1 = b
	on()
	fillIs(b, "control", "cold") edgeIs(b, "border", "cold: the border edge")
	runHooks(b, "OnEnter")
	fillIs(b, "hover", "hover") edgeIs(b, "border", "hover keeps the border edge")
	runHooks(b, "OnMouseDown")
	fillIs(b, "bg", "held") edgeIs(b, "accent", "held: the accent edge")
	runHooks(b, "OnMouseUp")
	fillIs(b, "hover", "released under the mouse") edgeIs(b, "border", "released")
	runHooks(b, "OnMouseDown")
	b.disabled = true
	runHooks(b, "OnDisable")
	fillIs(b, "control", "disabled while held and hovered") edgeIs(b, "border", "disabled: no accent")
	b.disabled = nil
	runHooks(b, "OnEnable")
	fillIs(b, "hover", "enabled again under the mouse: no stale press") edgeIs(b, "border", "enabled again")
	runHooks(b, "OnMouseDown")
	runHooks(b, "OnHide")
	fillIs(b, "control", "hidden while held: cold") edgeIs(b, "border", "hidden")
	StaticPopup1 = nil
end)

test("a skinned glyph button dims its strokes while disabled, also when it starts disabled", function()
	on()
	local c = frame("Button")
	c.disabled = true
	HB.Skins.Close(c)
	local function strokes(token, what)
		local r, g, b = HB.Style.Color(token)
		eq(#made[c].glyph, 2, "two strokes")
		for _, l in ipairs(made[c].glyph) do eq(l.color[1] == r and l.color[2] == g and l.color[3] == b, true, what) end
	end
	strokes("textDim", "skinned while disabled")
	c.disabled = nil
	runHooks(c, "OnEnable")
	strokes("text", "enabled")
	c.disabled = true
	runHooks(c, "OnDisable")
	strokes("textDim", "disabled again")
end)

test("a skinned edit box has the accent edge while it has the keyboard focus", function()
	on()
	local e = frame("EditBox")
	HB.Skins.Edit(e)
	edgeIs(e, "border", "no focus")
	e.focused = true
	runHooks(e, "OnEditFocusGained")
	edgeIs(e, "accent", "focus")
	e.focused = false
	runHooks(e, "OnEditFocusLost")
	edgeIs(e, "border", "focus gone")
	-- skinned later than it took the focus (a pass put off until combat ends)
	local late = frame("EditBox")
	late.focused = true
	HB.Skins.Edit(late)
	edgeIs(late, "accent", "already focused when skinned")
	late.focused = false
	runHooks(late, "OnEditFocusLost")
	edgeIs(late, "border", "lost")
	late.focused = true
	runHooks(late, "OnEditFocusGained")
	edgeIs(late, "accent", "regained")
end)

test("a side tab that is a plain frame takes the look without the scripts only a button has", function()
	on()
	local t = frame("Frame")
	t.SetChecked = function() end
	eq(t:HasScript("OnDisable"), false, "the test double: a plain frame has no enable scripts")
	HB.Skins.SideTab(t)
	eq(made[t] ~= nil, true, "skinned")
	eq(t.hooks.OnDisable, nil, "no hook on a script it lacks")
	runHooks(t, "OnEnter")
	fillIs(t, "hover", "its hover still paints")
end)

test("popups: the frame art and buttons in our look; the alert icon stays", function()
	local p = frame("Frame", "StaticPopup1")
	p.BG, p.AlertIcon = frame(), tex(p)
	p.ButtonContainer = frame()
	local b = frame("Button")
	b:SetNormalTexture("up")
	p.ButtonContainer.Button1 = b
	on()
	eq(p.BG.alpha, 0, "the dialog art")
	eq(p.AlertIcon.alpha, nil, "the alert icon")
	eq(b:GetNormalTexture().alpha, 0, "the button's art")
	eq(made[b] ~= nil, true, "the button's backdrop")
	eq(made[p].ignoreInLayout, true, "the popup sizes itself without our backdrop")
	StaticPopup1 = nil
end)

test("the roster's column headers: skinned as laid out; in combat after it ends; a released one left", function()
	local f = frame("Frame", "CommunitiesFrame")
	f.MemberList = frame()
	local columns = frame()
	columns.active = {}
	columns.columnHeaders = { EnumerateActive = function() return pairs(columns.active) end }
	columns.LayoutColumns = function() end
	f.MemberList.ColumnDisplay = columns
	local function header()
		local h = frame("Button")
		h.Middle = tex(h)
		return h
	end
	local first = header()
	columns.active = { [first] = true }
	on()
	fire("ADDON_LOADED", "Blizzard_Communities")
	eq(first.Middle.alpha, 0, "a header shown at load")
	W.combat = true
	local late, gone = header(), header()
	columns.active = { [first] = true, [late] = true, [gone] = true }
	columns:LayoutColumns()
	eq(late.Middle.alpha, nil, "a header laid out in combat waits")
	columns.active = { [first] = true, [late] = true }
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(late.Middle.alpha, 0, "skinned when combat ends")
	eq(gone.Middle.alpha, nil, "one released before then is left")
	CommunitiesFrame = nil
end)

test("guild window: its list, chat, member, info and news areas on our inner background; the chat input's pieces faded", function()
	local f = frame("Frame", "CommunitiesFrame")
	f.CommunitiesList = frame()
	f.CommunitiesList.ScrollBox = frame()
	f.CommunitiesList.ScrollBox.Update = function() end
	f.Chat, f.MemberList, f.ChatEditBox = frame(), frame(), frame("EditBox")
	f.GuildDetailsFrame = frame()
	f.GuildDetailsFrame.Info, f.GuildDetailsFrame.News = frame(), frame()
	local info, news = f.GuildDetailsFrame.Info, f.GuildDetailsFrame.News
	local parchment, header, label = tex(info), tex(news), info:CreateFontString()
	f.ChatEditBox.Left, f.ChatEditBox.Mid, f.ChatEditBox.Right = tex(f.ChatEditBox), tex(f.ChatEditBox), tex(f.ChatEditBox)
	on()
	fire("ADDON_LOADED", "Blizzard_Communities")
	eq(f.ChatEditBox.Left.alpha .. f.ChatEditBox.Mid.alpha .. f.ChatEditBox.Right.alpha, "000", "the chat input's border art")
	edgeIs(f.ChatEditBox, "border", "the chat input's backdrop")
	eq(parchment.alpha .. header.alpha, "00", "the info and news parchment and headers")
	eq(label.alpha ~= 0, true, "a header's label stays")
	for _, area in ipairs({ f.CommunitiesList.ScrollBox, f.Chat, f.MemberList, info, news }) do
		eq(made[area] ~= nil, true, "an area's backdrop")
		eq(made[area].hbBorder.bgToken, "footer", "the inner background")
	end
	CommunitiesFrame = nil
end)

-- the character window: a mode side tab (a frame: selection from its SelectedTexture, then
-- SetChecked), a sidebar check button, a gear slot and the stats rows
test("character: side tabs follow the game's selection, gear slots and stat rows in our look", function()
	local f = frame("Frame", "CharacterFrame")
	f.TitleContainer = { TitleText = frame() }
	f.UpdateTitle = function(self) self.TitleContainer.TitleText:SetTextColor(1, 1, 0) end
	f.RightPaneToggleButton = frame("Button")
	f.RightPaneToggleButton.normalTex = tex(f.RightPaneToggleButton)
	f.IsRightPaneCollapsed = function(self) return self.collapsed end
	f.UpdateRightPaneToggleButton = function() end
	f.LeftPaneHost = frame()
	local doll = tex(f.LeftPaneHost)
	f.ModeTabs = frame()
	local function modeTab(shown)
		local t = frame()
		t.Background, t.Icon, t.SelectedTexture, t.TabGlow = tex(t), tex(t), tex(t), tex(t)
		t.SelectedTexture:SetShown(shown)
		t.SetChecked = function(self, checked) self.SelectedTexture:SetShown(checked) end
		return t
	end
	local chosen, other = modeTab(true), modeTab(false)
	f.ModeTabs.Tabs = { chosen, other }
	local side = frame("CheckButton", "PaperDollSidebarTab1")
	side.Icon, side.art = tex(side), tex(side)
	side.SetChecked = function(self, checked) self.checked = checked end
	side.checked = true
	local slot = frame("Button", "CharacterHeadSlot")
	slot.icon, slot.IconBorder = tex(slot), tex(slot)
	slot.BorderFrame = frame()
	local box = frame("Frame", "CharacterStatsPaneScrollBox")
	box.ClassBackground, box.Border = tex(box), tex(box)
	box.ScrollBox = frame()
	local heading, line = frame(), frame()
	heading.Background, heading.Title = tex(heading), frame()
	line.Background = tex(line)
	box.ScrollBox.ForEachFrame = function(_, fn) fn(heading) fn(line) end
	box.ScrollBox.Update = function() end
	on()
	f:UpdateTitle()
	eq(f.TitleContainer.TitleText:GetTextColor(), HB.Style.Color("accent"), "title after page switch")
	local b = f.RightPaneToggleButton
	eq(b.normalTex.alpha, 0, "gold button faded")
	local left = b.textures[2].rotation
	f.collapsed = true
	f:UpdateRightPaneToggleButton()
	eq(b.textures[2].rotation, -left, "reopen arrow")
	eq(doll.alpha, 0, "the paper doll's backdrop")
	eq(chosen.Background.alpha .. chosen.SelectedTexture.alpha, "00", "a mode tab's art")
	eq(chosen.Icon.alpha, nil, "its icon stays")
	eq(chosen.TabGlow.alpha, nil, "its notice glow stays the game's")
	edgeIs(chosen, "accent", "the tab shown selected before any click")
	edgeIs(other, "border", "the other one")
	other:SetChecked(true)
	chosen:SetChecked(false)
	edgeIs(other, "accent", "selection moves with SetChecked")
	edgeIs(chosen, "border", "and leaves the old one")
	eq(side.art.alpha, 0, "a sidebar tab's frame art")
	edgeIs(side, "accent", "a checked sidebar tab")
	eq(slot.BorderFrame.alpha .. slot.IconBorder.alpha, "00", "the gear slot's gold frame and quality border")
	eq(made[slot] ~= nil, true, "the slot's edge")
	eq(box.Border.alpha, 0, "the stats pane's frame")
	eq(heading.Background.alpha .. line.Background.alpha, "00", "the rows' line art")
	eq(made[heading] ~= nil and made[line] == nil, true, "a category heading on our footer, a stat line bare")
	CharacterFrame, PaperDollSidebarTab1, CharacterHeadSlot, CharacterStatsPaneScrollBox = nil, nil, nil, nil
end)

-- the mail windows: a letter's stationery, its body as a SimpleHTML, what is written, an inbox
-- row with a COD mark, an edit box with globally named pieces
test("mail: the stationery goes, letters' text lit, inbox rows and edit boxes in our look", function()
	frame("Frame", "MailFrame")
	local open = frame("Frame", "OpenMailFrame")
	local scroll = frame("ScrollFrame", "OpenMailScrollFrame")
	local paper = tex(scroll)
	paper:SetPoint("TOPLEFT")
	local body = plain(CreateFrame("SimpleHTML", "OpenMailBodyText"))
	local written = frame("EditBox", "SendMailBodyEditBox")
	local item = frame("Frame", "MailItem1")
	local itemArt = tex(item)
	item.Button = frame("CheckButton")
	local slotArt = tex(item.Button)
	item.Button.Icon = tex(item.Button)
	MailItem1ButtonCODBackground = tex(item.Button)
	local name = frame("EditBox", "SendMailNameEditBox")
	SendMailNameEditBoxLeft = tex(name)
	-- a send slot as SendMailAttachment builds it, already holding an item
	local send = frame("Button", "SendMailAttachment1")
	local slotBg = tex(send)
	send.IconBorder = tex(send)
	send:SetNormalTexture("item")
	send:GetNormalTexture().objectType = "Texture"
	table.insert(send.textures, send:GetNormalTexture())   -- a region of the button, as in the game
	on()
	eq(made[open] ~= nil, true, "the opened mail's backdrop")
	eq(paper.alpha, 0, "the stationery")
	eq(paper.point[1], "TOPLEFT", "its anchor left as the game set it")
	local r, g, b = HB.Style.Color("text")
	local light = table.concat({ r, g, b }, ",")
	eq(table.concat({ body:GetTextColor("P") }, ","), light, "the letter's body")
	eq(table.concat(written.textColor, ","), light, "what is written")
	eq(itemArt.alpha .. slotArt.alpha, "00", "the inbox row's art and its slot")
	eq(item.Button.Icon.alpha, nil, "the letter's icon stays")
	eq(MailItem1ButtonCODBackground.alpha, nil, "the COD mark stays")
	eq(SendMailNameEditBoxLeft.alpha, 0, "the name box's piece")
	eq(made[name] ~= nil, true, "the name box's backdrop")
	eq(slotBg.alpha, 0, "a send slot's background")
	eq(send:GetNormalTexture().alpha, nil, "the item it holds stays")
	eq(made[send] ~= nil, true, "the send slot's edge")
	send:SetNormalTexture(nil)
	send:SetNormalTexture("other item")
	eq(send:GetNormalTexture().alpha, nil, "an item put in later shows")
	MailFrame, OpenMailFrame, OpenMailScrollFrame, OpenMailBodyText, SendMailBodyEditBox = nil, nil, nil, nil, nil
	MailItem1, MailItem1ButtonCODBackground, SendMailNameEditBox, SendMailNameEditBoxLeft = nil, nil, nil, nil
	SendMailAttachment1 = nil
end)

-- the character window's other parts: the model's backdrop (the game sets the race overlay's
-- alpha on show), its control buttons, a list page's header and bar, a detail pane, currency
test("character pages: model backdrop, list headers and bars, detail panes and currency in our look", function()
	frame("Frame", "CharacterFrame")
	local scene = frame("ModelScene", "CharacterModelScene")
	scene.BackgroundTopLeft, scene.BackgroundOverlay = tex(scene), tex(scene)
	scene.ControlFrame = frame()
	local zoom = frame("Button")
	zoom.Icon = tex(zoom)
	zoom:SetNormalTexture("square")
	scene.ControlFrame.GetChildren = function() return zoom end
	local other = frame("ModelScene")
	other.BackgroundOverlay = tex(other)
	SetPaperDollBackground = function(model) model.BackgroundOverlay:SetAlpha(0.7) end
	local stats = frame("Frame", "CharacterStatsPaneScrollBox")
	stats.ClassBackground = tex(stats)
	local rep = frame("Frame", "ReputationFrame")
	rep.ScrollBox = frame()
	local header, entry = frame("Button"), frame("Button")
	local headerArt = tex(header)
	header.StateIcon = tex(header)
	entry.Content = frame()
	local b = frame()
	entry.Content.ReputationBar = b
	local track = tex(b)
	b.Fill, b.Mask, b.FillArea = tex(b), tex(b), frame()
	b.Mask.objectType = "MaskTexture"
	rep.ScrollBox.ForEachFrame = function(_, fn) fn(header) fn(entry) end
	rep.ScrollBox.Update = function() end
	local detail = frame()
	rep.ReputationDetailFrame = detail
	detail.Divider = tex(detail)
	detail.AtWarCheckbox = frame("CheckButton")
	detail.AtWarCheckbox:SetNormalTexture("box")
	local token = frame("Frame", "TokenFrame")
	token.ScrollBox = frame()
	local currencyHead = frame("Button")
	currencyHead.StateIcon = tex(currencyHead)
	token.ScrollBox.ForEachFrame = function(_, fn) fn(currencyHead) end
	token.ScrollBox.Update = function() end
	on()
	eq(scene.BackgroundTopLeft.alpha .. scene.BackgroundOverlay.alpha, "00", "the model's backdrop")
	SetPaperDollBackground(scene, "player")
	eq(scene.BackgroundOverlay.alpha, 0, "its overlay faded again when the game sets it")
	SetPaperDollBackground(other, "player")
	eq(other.BackgroundOverlay.alpha, 0.7, "another model's left alone")
	eq(zoom:GetNormalTexture().alpha, 0, "a control button's square")
	eq(zoom.Icon.alpha, nil, "its icon stays")
	eq(made[zoom] ~= nil, true, "the control button's backdrop")
	eq(stats.ClassBackground.alpha, 0, "the class crest behind the stats")
	eq(headerArt.alpha, 0, "a header's art")
	eq(header.StateIcon.alpha, nil, "its plus or minus stays")
	header.StateIcon:SetAtlas("plus")
	eq(header.StateIcon.desaturated, true, "in grey, as the game changes it")
	eq(made[header] ~= nil, true, "the header's backdrop")
	eq(track.alpha, 0, "a bar's track")
	eq(b.Fill.alpha or b.Mask.alpha or b.FillArea.alpha, nil, "its fill, mask and fill area stay")
	eq(made[b] ~= nil, true, "the bar's backdrop")
	eq(detail.Divider.alpha, 0, "the detail pane's divider")
	eq(detail.AtWarCheckbox:GetNormalTexture().alpha, 0, "a detail check box's art")
	eq(currencyHead.StateIcon.desaturated, nil, "currency waits for its addon")
	fire("ADDON_LOADED", "Blizzard_TokenUI")
	eq(currencyHead.StateIcon.desaturated, true, "currency's header when it loads")
	CharacterFrame, CharacterModelScene, SetPaperDollBackground = nil, nil, nil
	CharacterStatsPaneScrollBox, ReputationFrame, TokenFrame = nil, nil, nil
end)

-- the vendor windows: a merchant slot and repair button, the tabard's emblem, a charter's
-- text, the flight master's route map, the bank given away and back
test("vendors: merchant, tabard, charter, flight master and bank in our look; their own pictures kept", function()
	frame("Frame", "MerchantFrame")
	local slot = frame("Frame", "MerchantItem1")
	MerchantItem1SlotTexture = tex(slot)
	local ware = frame("Button", "MerchantItem1ItemButton")
	ware.icon, ware.IconBorder = tex(ware), tex(ware)
	local repair = frame("Button", "MerchantRepairAllButton")
	local ring = tex(repair)
	repair.Icon = tex(repair)
	local tabard = frame("Frame", "TabardFrame")
	local outer = tex(tabard)
	TabardFrameEmblemTopRight = tex(tabard)
	local pattern = frame("Frame", "TabardFrameCustomization1")
	TabardFrameCustomization1Middle = tex(pattern)
	frame("Frame", "PetitionFrame")
	PetitionFrameCharterName = frame("Frame")
	PetitionFrameCharterName:SetTextColor(0.18, 0.12, 0.06)
	local taxi = frame("Frame", "TaxiFrame")
	local corner = tex(taxi)
	taxi.InsetBg = tex(taxi)
	taxi.TitleText = frame()
	local bank = frame("Frame", "BankFrame")
	local bankArt = tex(bank)
	on()
	eq(MerchantItem1SlotTexture.alpha, 0, "a merchant slot's art")
	eq(made[ware] ~= nil, true, "its item edged")
	eq(ring.alpha, 0, "the repair button's ring")
	eq(repair.Icon.alpha or repair.Icon.texCoord, nil, "its icon as the game cuts it")
	eq(outer.alpha .. TabardFrameCustomization1Middle.alpha, "00", "the tabard window's frame and a pattern bar")
	eq(TabardFrameEmblemTopRight.alpha, nil, "the emblem drawn on it stays")
	local r, g, b = HB.Style.Color("text")
	eq(rgb(PetitionFrameCharterName), table.concat({ r, g, b }, ","), "a charter's text lit")
	eq(corner.alpha, 0, "the flight master's frame")
	eq(taxi.InsetBg.alpha, nil, "the route map kept")
	eq(taxi.TitleText.font, HB.Style.Font("bold"), "its title in our font")
	local ours = made[bank]
	local away = frame()
	bank:SetParent(away)
	bank:SetParent(UIParent)
	eq(bankArt.alpha, 0, "the bank's art, after the bags part took it and gave it back")
	eq(made[bank], ours, "our backdrop still on it")
	eq(ours:GetParent(), bank, "and moved with it")
	MerchantFrame, MerchantItem1, MerchantItem1SlotTexture, MerchantItem1ItemButton = nil, nil, nil, nil
	MerchantRepairAllButton, TabardFrame, TabardFrameEmblemTopRight, TabardFrameCustomization1 = nil, nil, nil, nil
	TabardFrameCustomization1Middle, PetitionFrame, PetitionFrameCharterName, TaxiFrame, BankFrame = nil, nil, nil, nil, nil
end)

-- the auction house, loaded while another addon parks it off screen at a tiny scale
test("auction house: skinned when its addon loads, also while parked off screen; its scale, place and showing left alone", function()
	local f = frame("Frame", "AuctionHouseFrame")
	local art = tex(f)
	f:SetScale(0.001)
	f:SetPoint("CENTER")
	f.BuyTab = frame("Button")
	f.BuyTab.Left = tex(f.BuyTab)
	f.SearchBar = frame()
	f.SearchBar.SearchBox = frame("EditBox")
	f.SearchBar.SearchBox.Middle = tex(f.SearchBar.SearchBox)
	local fav = frame("Button")
	fav:SetNormalTexture("square")
	fav.Icon = tex(fav)
	f.SearchBar.FavoritesSearchButton = fav
	f.SearchBar.FilterButton = frame("Button")
	f.SearchBar.FilterButton.Background = tex(f.SearchBar.FilterButton)
	f.SearchBar.SearchButton = frame("Button")
	f.SearchBar.SearchButton.Middle = tex(f.SearchBar.SearchButton)
	on()
	eq(art.alpha, nil, "not before its addon loads")
	fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
	eq(art.alpha, 0, "the window, parked")
	f:SetScale(1)
	eq(art.alpha, 0, "and when shown again")
	eq(made[f] ~= nil, true, "our backdrop")
	eq(f.BuyTab.Left.alpha .. f.SearchBar.SearchBox.Middle.alpha .. fav:GetNormalTexture().alpha, "000",
		"a tab, the search box and the favourites square")
	eq(fav.Icon.alpha, nil, "the star stays")
	eq(f.SearchBar.FilterButton.Background.alpha .. f.SearchBar.SearchButton.Middle.alpha, "00", "the filter and search button")
	eq(f.scale .. " " .. f.point[1] .. " " .. tostring(f:IsShown()), "1 CENTER true", "its scale, place and showing as the game left them")
	AuctionHouseFrame = nil
end)

-- the social windows: the friends window, the social window's pooled side tabs and search bar,
-- the group finder's pages, guild control and the guild log
test("social: friends, social, group finder, guild control and guild log in our look", function()
	local friends = frame("Frame", "FriendsFrame")
	local friendsArt = tex(friends)
	local tab = frame("Button")
	tab.Left = tex(tab)
	friends.Tabs = { tab }
	FriendsFrameAddFriendButton = frame("Button")
	FriendsFrameAddFriendButton.Middle = tex(FriendsFrameAddFriendButton)
	local social = frame("Frame", "SocialUIFrame")
	social.FriendsList = frame()
	social.FriendsList.FilterBar = frame()
	social.FriendsList.FilterBar.SearchBar = frame("EditBox")
	social.FriendsList.FilterBar.SearchBar.Background = tex(social.FriendsList.FilterBar.SearchBar)
	local side = frame("Button")
	side.Icon, side.SelectedTexture = tex(side), tex(side)
	side.SetChecked = function() end
	local active = {}
	social.socialTabPool = { EnumerateActive = function() return pairs(active) end }
	social.RefreshTabs = function() active[side] = true end
	local lfg = frame("Frame", "LFGParentFrame")
	local pages = {}
	for _, name in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
		local p = frame("Frame", name)
		p.NineSlice, p.Bg = frame(), tex(p)
		p.Inset = frame()
		p.Inset.Bg, p.Inset.picture = tex(p.Inset), tex(p.Inset)
		p.TitleContainer = frame()
		p.TitleContainer.TitleText = frame()
		pages[name] = p
	end
	local browse = pages.LFGBrowseFrame
	local function named(layer)
		local t = browse:CreateTexture(nil, layer)
		t.GetName = function() return "LFGBrowseFrameBg" end
		t.GetDrawLayer = function() return layer end
		return t
	end
	local rock, art = named("BACKGROUND"), named("ARTWORK")
	browse.Bg = named("BACKGROUND")
	local control = frame("Frame", "GuildControlUI")
	GuildControlUITopBg, GuildControlUITitle = tex(control), frame()
	local log = frame("Frame", "CommunitiesGuildLogFrame")
	local logArt = tex(log)
	CommunitiesGuildLogFrameTitle = frame()
	frame("Frame", "CommunitiesFrame")
	on()
	eq(friendsArt.alpha .. tab.Left.alpha .. FriendsFrameAddFriendButton.Middle.alpha, "000", "the friends window, a tab and a button")
	eq(social.FriendsList.FilterBar.SearchBar.Background.alpha, 0, "the social window's search bar")
	eq(made[side], nil, "a side tab not made yet")
	social:RefreshTabs()
	eq(made[side] ~= nil, true, "a side tab its pool made, once the tabs are refreshed")
	eq(made[lfg], nil, "the group finder waits for its addon")
	fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
	eq(made[lfg] ~= nil, true, "its frame's backdrop")
	local listing = pages.LFGListingFrame
	eq(listing.NineSlice.alpha .. listing.Bg.alpha .. listing.Inset.Bg.alpha, "000", "a page's art")
	eq(listing.Inset.picture.alpha, nil, "a picture in its inset kept")
	eq(listing.TitleContainer.TitleText.font, HB.Style.Font("bold"), "a page's title")
	eq(made[listing], nil, "no backdrop of its own")
	eq(rock.alpha, 0, "the browse page's rock, found by its name and layer")
	eq(browse.Bg.alpha, nil, "its stone header strip kept")
	eq(art.alpha, nil, "art of the same name on another layer kept")
	fire("ADDON_LOADED", "Blizzard_GuildControlUI")
	eq(GuildControlUITopBg.alpha, 0, "guild control's top strip, by its global name")
	eq(GuildControlUITitle.font, HB.Style.Font("bold"), "its title, by its global name")
	fire("ADDON_LOADED", "Blizzard_Communities")
	eq(logArt.alpha, 0, "the guild log's frame")
	eq(CommunitiesGuildLogFrameTitle.font, HB.Style.Font("bold"), "its title, by its global name")
	FriendsFrame, FriendsFrameAddFriendButton, SocialUIFrame, LFGParentFrame = nil, nil, nil, nil
	LFGListingFrame, LFGBrowseFrame, LFGWhoListFrame, GuildControlUI, GuildControlUITopBg = nil, nil, nil, nil, nil
	GuildControlUITitle, CommunitiesGuildLogFrame, CommunitiesGuildLogFrameTitle, CommunitiesFrame = nil, nil, nil, nil
end)

-- the system windows: the dressing room, the game menu with its pooled buttons, the loot and
-- help windows, the settings with minimal tabs, and the click-binding window
test("system: dressing room, game menu, loot, help, settings and click binding in our look", function()
	local dress = frame("Frame", "DressUpFrame")
	local dressArt = tex(dress)
	-- no Cancel button: the ones after it still skinned
	DressUpFrameResetButton = frame("Button")
	DressUpFrameResetButton.Middle = tex(DressUpFrameResetButton)
	dress.LinkButton = frame("Button")
	dress.LinkButton.Middle = tex(dress.LinkButton)
	local menu = frame("Frame", "GameMenuFrame")
	menu.Border = tex(menu)
	menu.Header = frame()
	menu.Header.CenterBG, menu.Header.Text = tex(menu.Header), frame()
	local first, second = frame("Button"), frame("Button")
	first.caption = frame()
	first.GetFontString = function(self) return self.caption end
	first.Center, second.Center = tex(first), tex(second)
	local active = { [first] = true }
	menu.buttonPool = { EnumerateActive = function() return pairs(active) end }
	menu.InitButtons = function() end
	local loot = frame("Frame", "LootFrame")
	local lootArt = tex(loot)
	local help = frame("Frame", "HelpFrame")
	local helpArt = tex(help)
	local settings = frame("Frame", "SettingsPanel")
	local divider, otherArt = tex(settings), tex(settings)
	divider.GetAtlas = function() return "Options_InnerFrame" end
	local function box(settingRow)
		local b = frame()
		b.ForEachFrame = function(_, fn) fn(settingRow) end
		b.Update = function() end
		return b
	end
	local header, settingRow = frame(), frame()
	header.Background, header.Label = tex(header), frame()
	settings.CategoryList = { ScrollBox = box(header) }
	settings.Container = { SettingsList = { ScrollBox = box(settingRow) } }
	settingRow.Checkbox = frame("CheckButton")
	settingRow.Checkbox.normalTex = tex(settingRow.Checkbox)
	settingRow.Control = { Dropdown = frame(), DecrementButton = frame("Button"), IncrementButton = frame("Button") }
	local prev = settingRow.Control.DecrementButton
	prev.Icon = tex(prev)
	local slider = frame("Slider")
	slider.Middle, slider.Thumb = tex(slider), tex(slider)
	settingRow.SliderWithSteppers = { Slider = slider, Back = frame("Button"), Forward = frame("Button") }
	settings.NineSlice = frame()
	local edge = tex(settings.NineSlice)
	settings.NineSlice.Text = frame()
	local function miniTab(selected)
		local t = frame("Button")
		t.Left, t.Middle, t.Right = tex(t), tex(t), tex(t)
		t.selected = selected
		t.IsSelected = function(self) return self.selected end
		t.SetSelectedState = function(self, v) self.selected = v end
		t.SetSelected = function(self, v) if self.selected ~= v then self:SetSelectedState(v) end end
		return t
	end
	settings.GameTab, settings.AddOnsTab = miniTab(true), miniTab(false)
	local addons = frame("Frame", "AddonList")
	local addonArt = tex(addons)
	on()
	eq(dressArt.alpha .. DressUpFrameResetButton.Middle.alpha .. dress.LinkButton.Middle.alpha, "000", "the dressing room and its buttons")
	eq(menu.Border.alpha .. menu.Header.CenterBG.alpha, "00", "the game menu's border and header")
	eq(menu.Header.Text.font, HB.Style.Font("bold"), "its title in our font")
	eq(menu.Header.Text.fontSize, 16, "menu title")
	eq(first.caption.fontSize, 14, "menu button")
	eq(first.Center.alpha, 0, "a pooled button")
	active[second] = true
	menu:InitButtons()
	eq(second.Center.alpha, 0, "a button the menu adds when it fills again")
	eq(lootArt.alpha .. helpArt.alpha, "00", "the loot and help windows")
	eq(edge.alpha, 0, "a settings edge piece")
	eq(settings.NineSlice.alpha, nil, "the edge frame, which holds the title, kept")
	eq(settings.NineSlice.Text.font, HB.Style.Font("bold"), "the title in our font")
	eq(divider.alpha, 0, "inner gold border")
	eq(otherArt.alpha, nil, "other art untouched")
	eq(header.Background.alpha, 0, "category header")
	eq(settingRow.Checkbox.normalTex.alpha, 0, "checkbox")
	eq(prev.Icon.alpha, 0, "previous choice")
	eq(slider.Middle.alpha, 0, "slider track")
	eq(slider.Thumb.alpha, nil, "interactive thumb")
	settings.Container.SettingsList.ScrollBox:Update()
	eq(#slider.textures, 3, "one track after recycling")
	local game, other = settings.GameTab, settings.AddOnsTab
	eq(game.Middle.alpha, 0, "a minimal tab's piece")
	edgeIs(game, "accent", "the selected tab lit")
	edgeIs(other, "border", "the other not")
	game:SetSelected(false)
	other:SetSelected(true)
	edgeIs(game, "border", "deselected")
	edgeIs(other, "accent", "selected")
	eq(addonArt.alpha, nil, "the add-on list left alone")
	local click = frame("Frame", "ClickBindingFrame")
	local clickArt = tex(click)
	fire("ADDON_LOADED", "Blizzard_ClickBindingUI")
	eq(clickArt.alpha, 0, "the click-binding window on its addon's load")
	DressUpFrame, DressUpFrameResetButton, GameMenuFrame, LootFrame, HelpFrame = nil, nil, nil, nil, nil
	SettingsPanel, AddonList, ClickBindingFrame = nil, nil, nil
end)

-- gem socketing, item upgrades and achievements, each on its addon's load; their own pictures
-- and the achievement banner kept
test("item windows and achievements: their art faded piece by piece, each on its addon's load", function()
	local sockets = frame("Frame", "ItemSocketingFrame")
	sockets.Bg, sockets["ParchmentFrame-Top"] = tex(sockets), tex(sockets)
	local socket = tex(sockets)
	sockets.SocketingContainer = frame()
	sockets.SocketingContainer.ApplySocketsButton = frame("Button")
	sockets.SocketingContainer.ApplySocketsButton.Middle = tex(sockets.SocketingContainer.ApplySocketsButton)
	local upgrade = frame("Frame", "ItemUpgradeFrame")
	upgrade.UpgradeButton = frame("Button")
	upgrade.UpgradeButton.Middle = tex(upgrade.UpgradeButton)
	local achieve = frame("Frame", "AchievementFrame")
	achieve.Background, achieve.TopEdge = tex(achieve), tex(achieve)
	-- one of the metal corners missing: the rest still skinned
	AchievementFrameMetalBorderRight = tex(achieve)
	achieve.Tab1 = frame("Button")
	achieve.Tab1.LeftActive = tex(achieve.Tab1)
	achieve.HeaderDetails = frame()
	achieve.HeaderDetails.Back = frame("Button")
	achieve.HeaderDetails.Back.Middle = tex(achieve.HeaderDetails.Back)
	achieve.HeaderDetails.Header = frame()
	achieve.HeaderDetails.Header.Left = tex(achieve.HeaderDetails.Header)
	achieve.HeaderDetails.Header.Title = frame()
	achieve.HeaderDetails.Header.Title.font = "Fonts\\GAME.TTF"
	on()
	eq(sockets.Bg.alpha, nil, "not before its addon loads")
	fire("ADDON_LOADED", "Blizzard_ItemSocketingUI")
	eq(sockets.Bg.alpha .. sockets["ParchmentFrame-Top"].alpha, "00", "socketing art and its parchment edge")
	eq(sockets.SocketingContainer.ApplySocketsButton.Middle.alpha, 0, "its Apply button")
	eq(socket.alpha, nil, "a socket picture kept")
	eq(made[sockets] ~= nil, true, "our backdrop")
	fire("ADDON_LOADED", "Blizzard_ItemUpgradeUI")
	eq(upgrade.UpgradeButton.Middle.alpha, 0, "the upgrade button")
	fire("ADDON_LOADED", "Blizzard_AchievementUI")
	eq(achieve.Background.alpha .. achieve.TopEdge.alpha .. AchievementFrameMetalBorderRight.alpha, "000", "rock, wood edge and metal")
	eq(achieve.Tab1.LeftActive.alpha .. achieve.HeaderDetails.Back.Middle.alpha, "00", "a tab and the Back button")
	eq(achieve.HeaderDetails.Header.Left.alpha, nil, "the banner kept")
	eq(achieve.HeaderDetails.Header.Title.font, "Fonts\\GAME.TTF", "and its title in the game's font")
	ItemSocketingFrame, ItemUpgradeFrame, AchievementFrame, AchievementFrameMetalBorderRight = nil, nil, nil, nil
end)

-- a window that cannot take our backdrop (a secret aspect) keeps all its art, also art the
-- adapter reaches by a global name
test("a window that cannot take our backdrop: nothing of it faded", function()
	local sockets = frame("Frame", "ItemSocketingFrame")
	sockets.Bg = tex(sockets)
	sockets.HasAnySecretAspect = function() return true end
	local control = frame("Frame", "GuildControlUI")
	GuildControlUITopBg = tex(control)
	control.HasAnySecretAspect = function() return true end
	local menu = frame("Frame", "GameMenuFrame")
	menu.Border = tex(menu)
	menu.HasAnySecretAspect = function() return true end
	on()
	fire("ADDON_LOADED", "Blizzard_ItemSocketingUI")
	fire("ADDON_LOADED", "Blizzard_GuildControlUI")
	eq(sockets.Bg.alpha, nil, "socketing art kept")
	eq(GuildControlUITopBg.alpha, nil, "guild control's global strip kept")
	eq(menu.Border.alpha, nil, "the game menu's border kept")
	ItemSocketingFrame, GuildControlUI, GuildControlUITopBg, GameMenuFrame = nil, nil, nil, nil
end)

-- the client's AddButton sets a pooled button's enter and leave scripts on every build of the
-- menu (to nil for an enabled button, to a tooltip for a disabled one with a reason)
test("the game menu's buttons keep their hover look when the menu is built again", function()
	local menu = frame("Frame", "GameMenuFrame")
	local b, late = frame("Button"), frame("Button")
	local active = { [b] = true }
	menu.buttonPool = { EnumerateActive = function() return pairs(active) end }
	local tip = function() end
	local mode = "enabled"
	menu.InitButtons = function()
		if mode == "untouched" then return end
		for m in pairs(active) do
			m:SetScript("OnEnter", mode == "disabled" and tip or nil)
			m:SetScript("OnLeave", mode == "disabled" and tip or nil)
		end
	end
	on()
	local function count(m, script) return #(m.hooks and m.hooks[script] or {}) end
	local function hovers(m, what)
		runHooks(m, "OnEnter")
		fillIs(m, "hover", what .. ": lit under the mouse")
		runHooks(m, "OnLeave")
		fillIs(m, "control", what .. ": plain again")
	end
	hovers(b, "first build")
	for i = 1, 3 do
		menu:InitButtons()
		eq(count(b, "OnEnter") .. " " .. count(b, "OnLeave"), "1 1", "one pair of hooks after rebuild " .. i)
		hovers(b, "rebuild " .. i)
	end
	mode = "untouched"
	menu:InitButtons()
	eq(count(b, "OnEnter"), 1, "a pass that leaves the scripts alone adds nothing")
	mode = "enabled"
	active[late] = true
	menu:InitButtons()
	eq(count(late, "OnEnter") .. " " .. count(late, "OnLeave"), "1 1", "a button skinned in this pass gets one pair")
	local odd = frame("Button")
	odd.IsForbidden = function() return true end
	active[odd] = true
	menu:InitButtons()
	eq(count(odd, "OnEnter"), 0, "a button the skin left alone gets no hook")
	active[odd] = nil
	local fill, paints = made[b].hbBorder.bg, 0
	local set = fill.SetColorTexture
	fill.SetColorTexture = function(...) paints = paints + 1 return set(...) end
	runHooks(b, "OnEnter")
	eq(paints, 1, "one repaint for one enter")
	runHooks(b, "OnLeave")
	fill.SetColorTexture = set
	mode = "disabled"
	menu:InitButtons()
	eq(count(b, "OnEnter"), 0, "the client's tooltip script on a disabled button is left alone")
	eq(b:GetScript("OnEnter"), tip, "and is still the client's")
	mode = "enabled"
	menu:InitButtons()
	hovers(b, "enabled again")
	local get = b.GetScript
	b.GetScript = function() error("refused") end
	menu:InitButtons()
	eq(count(b, "OnEnter"), 0, "a script that cannot be read is not taken for an empty one")
	b.GetScript = get
	W.combat = true
	menu:InitButtons()
	eq(count(b, "OnEnter"), 0, "in combat nothing is hooked")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	hovers(b, "after combat")
	eq(count(b, "OnEnter"), 1, "one pair after combat")
	GameMenuFrame = nil
end)

-- a context menu as the client builds it: a pooled frame, one background texture from a
-- shared pool, shown and hidden through the client's callbacks
local function contextMenu(atlas)
	local menu = frame("Frame")
	local art = tex(menu)
	art.GetAtlas = function() return atlas end
	art:SetAlpha(0.925)
	menu:SetFrameLevel(7)
	return menu, art
end
local function keys(f)
	local t = {}
	for k in pairs(f) do t[#t + 1] = tostring(k) end
	table.sort(t)
	return table.concat(t, " ")
end

test("a context menu: our backdrop for as long as it shows, the client's background back when it hides", function()
	on()
	local menu, art = contextMenu("common-dropdown-bg")
	local before = keys(menu)
	fireRegistry("MenuProxy.OnShow", menu)
	local bd = made[menu]
	eq(bd ~= nil and bd.shown ~= false, true, "our backdrop on the menu")
	edgeIs(menu, "unknown", "with a gray edge, seen against a dark scene")
	eq(bd.ignoreInLayout, true, "left out of the menu's own layout")
	eq(bd:GetFrameLevel(), 7, "at the menu's level, under its entries")
	eq(bd.points.TOPLEFT[2] == menu and bd.points.TOPLEFT[4] == -3 and bd.points.TOPLEFT[5] == 3, true, "the outline a gap outside the menu's own rectangle")
	eq(bd.points.BOTTOMRIGHT[2] == menu and bd.points.BOTTOMRIGHT[4] == 3 and bd.points.BOTTOMRIGHT[5] == 4, true, "on every side, the bottom raised with the fill")
	eq(bd.fill.points.TOPLEFT[2] == menu and bd.fill.points.BOTTOMRIGHT[2] == menu, true, "our fill on the menu's own rectangle, not on the wider one of the client's background")
	eq(bd.fill.points.BOTTOMRIGHT[5], 7, "its bottom raised: the same room under the entries as above them")
	eq(bd.hbBorder.bg.color[4], 0, "nothing drawn in the gap")
	eq(art.alpha, 0, "the client's background see-through")
	fireRegistry("MenuProxy.OnShow", menu)
	eq(art.alpha, 0, "a second show changes nothing")
	fireRegistry("MenuProxy.OnHide", menu)
	eq(art.alpha, 0.925, "its alpha as it was, also after two shows")
	eq(bd.shown, false, "our backdrop hidden")
	eq(bd:GetParent(), nil, "and off the menu")
	eq(bd.points == nil and bd.fill.points == nil, true, "no anchor of ours left on the menu")
	eq(keys(menu), before, "nothing written on the menu frame")
	menu:SetFrameLevel(12)
	made[menu] = nil
	fireRegistry("MenuProxy.OnShow", menu)
	eq(made[menu], nil, "the same frame shown again makes no second backdrop")
	eq(bd:GetParent(), menu, "the one backdrop is back on it")
	eq(bd:GetFrameLevel(), 12, "at the level the menu has now")
	fireRegistry("MenuProxy.OnHide", menu)
	local other, otherArt = contextMenu("some-other-style")
	fireRegistry("MenuProxy.OnShow", other)
	eq(otherArt.alpha, 0.925, "a menu of another style is left whole")
	eq(made[other], nil, "and gets no backdrop")
	local barred, barredArt = contextMenu("common-dropdown-bg")
	barred.IsForbidden = function() return true end
	fireRegistry("MenuProxy.OnShow", barred)
	eq(barredArt.alpha, 0.925, "a forbidden menu is not read")
	W.combat = true
	local fight, fightArt = contextMenu("common-dropdown-bg")
	fireRegistry("MenuProxy.OnShow", fight)
	eq(fightArt.alpha, 0, "a menu opened in combat too")
	fireRegistry("MenuProxy.OnHide", fight)
	W.combat = false
end)

test("off: a context menu keeps the client's look", function()
	login({})
	local menu, art = contextMenu("common-dropdown-bg")
	fireRegistry("MenuProxy.OnShow", menu)
	eq(art.alpha, 0.925, "untouched")
	eq(made[menu], nil, "no backdrop")
end)

test("the group manager panel: background, leave buttons and drop-downs; the rest keeps the game's look", function()
	local panel = frame("Frame", "CompactRaidFrameManager")
	panel.Background = tex(panel)
	panel.toggleButtonForward = frame("Button")
	panel.toggleButtonForward.art = tex(panel.toggleButtonForward)
	panel.displayFrame = frame()
	local mode = frame("Button")
	mode.Background = tex(mode)
	panel.displayFrame.ModeControlDropdown = mode
	panel.displayFrame.raidMarkers = frame()
	local marker = frame("Button")
	marker.backgroundTexture = tex(marker)
	panel.displayFrame.raidMarkers.raidMarker1 = marker
	local leave = frame("Button", "CompactRaidFrameManagerLeavePartyButton")
	leave.Middle = tex(leave)
	local before, markerBefore = keys(panel), keys(marker)
	W.combat = true
	on()
	eq(panel.Background.alpha, nil, "in combat it waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(panel.Background.alpha, 0, "its background")
	eq(made[panel] ~= nil, true, "our backdrop")
	eq(leave.Middle.alpha, 0, "the leave button")
	eq(made[mode] ~= nil, true, "a drop-down")
	eq(panel.toggleButtonForward.art.alpha, nil, "the toggle tab kept")
	eq(marker.backgroundTexture.alpha, nil, "a marker button kept")
	eq(keys(marker), markerBefore, "nothing written on a marker button")
	eq(keys(panel), before, "nothing written on the panel")
	CompactRaidFrameManager, CompactRaidFrameManagerLeavePartyButton = nil, nil
end)

-- the collections journal (protected, so skinned out of combat only) and the transmogrifier
-- with its tab system's pooled tabs
test("collections: the journal after combat when it loads in combat; the wardrobe's pooled tabs follow their selection", function()
	local journal = frame("Frame", "CollectionsJournal")
	local journalArt = tex(journal)
	journal.TabContainer = frame()
	local mounts = frame("CheckButton")
	mounts.Icon, mounts.art = tex(mounts), tex(mounts)
	journal.TabContainer.MountsTab = mounts
	journal.MountJournal = frame()
	journal.MountJournal.searchBox = frame("EditBox")
	journal.MountJournal.searchBox.Left = tex(journal.MountJournal.searchBox)
	local transmog = frame("Frame", "TransmogFrame")
	transmog.WardrobeCollection = frame()
	local headers = frame()
	transmog.WardrobeCollection.TabHeaders = headers
	local function tab(selected)
		local t = frame("Button")
		t.Left, t.LeftActive = tex(t), tex(t)
		t.LeftActive:SetShown(selected)
		t.SelectedHighlight = frame()
		t.SetTabSelected = function(self, v) self.isSelected = v end
		return t
	end
	local first, second = tab(true), tab(false)
	local active = { [first] = true }
	headers.tabPool = { EnumerateActive = function() return pairs(active) end }
	headers.AddTab = function() active[second] = true end
	on()
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_Collections")
	eq(journalArt.alpha == nil and made[mounts] == nil, true, "loaded in combat: the journal and its side tab untouched")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(journalArt.alpha .. mounts.art.alpha .. journal.MountJournal.searchBox.Left.alpha, "000",
		"after combat: its art, a side tab and a search box")
	fire("ADDON_LOADED", "Blizzard_Transmog")
	eq(first.Left.alpha, 0, "a tab already added")
	edgeIs(first, "accent", "selected as it shows")
	headers:AddTab()
	eq(second.Left.alpha, 0, "a tab added later")
	edgeIs(second, "border", "not selected")
	first:SetTabSelected(false)
	second:SetTabSelected(true)
	edgeIs(first, "border", "deselected")
	edgeIs(second, "accent", "selected")
	eq(first.SelectedHighlight.alpha, nil, "the wardrobe's own selected bar kept")
	CollectionsJournal, TransmogFrame = nil, nil
end)

-- the spellbook and talents window (protected): its two tab bars from tab system pools; the
-- spellbook page's category tabs and search box keep the game's look
test("spells: the window and talents tab bars, a tab added later and one added in combat; the spellbook page kept", function()
	local f = frame("Frame", "PlayerSpellsFrame")
	local art = tex(f)
	f.MaximizeMinimizeButton = frame()
	f.MaximizeMinimizeButton.MaximizeButton = frame("Button")
	local function bar()
		local b = frame()
		local active = {}
		b.tabPool = { EnumerateActive = function() return pairs(active) end }
		b.AddTab = function(_, t) active[t] = true end
		return b, active
	end
	local function tab(selected)
		local t = frame("Button")
		t.Left, t.LeftActive = tex(t), tex(t)
		t.LeftActive:SetShown(selected)
		t.SetTabSelected = function() end
		return t
	end
	local main, mainActive = bar()
	local first = tab(true)
	mainActive[first] = true
	f.TabSystem = main
	f.TalentsFrame = frame()
	local talents, talentsActive = bar()
	local talentTab = tab(false)
	talentsActive[talentTab] = true
	f.TalentsFrame.TabSystem = talents
	f.TalentsFrame.ApplyButton = frame("Button")
	f.TalentsFrame.ApplyButton.Middle = tex(f.TalentsFrame.ApplyButton)
	f.SpellBookFrame = frame()
	f.SpellBookFrame.CategoryTabSystem = frame()
	local category = tab(true)
	f.SpellBookFrame.CategoryTabSystem.tab = category
	f.SpellBookFrame.SearchBox = frame("EditBox")
	f.SpellBookFrame.SearchBox.Left = tex(f.SpellBookFrame.SearchBox)
	on()
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	eq(art.alpha, nil, "loaded in combat: untouched")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(art.alpha .. first.Left.alpha .. talentTab.Left.alpha .. f.TalentsFrame.ApplyButton.Middle.alpha, "0000",
		"its art, a tab in each bar and a talents button")
	edgeIs(first, "accent", "the selected tab lit")
	eq(made[f.MaximizeMinimizeButton.MaximizeButton] ~= nil, true, "the maximize button")
	local later = tab(false)
	main:AddTab(later)
	eq(later.Left.alpha, 0, "a tab added later")
	local inCombat = tab(false)
	W.combat = true
	talents:AddTab(inCombat)
	eq(inCombat.Left.alpha, nil, "a tab added in combat waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(inCombat.Left.alpha, 0, "skinned when combat ends")
	eq(category.Left.alpha == nil and f.SpellBookFrame.SearchBox.Left.alpha == nil, true,
		"the spellbook page's category tab and search box kept")
	PlayerSpellsFrame = nil
end)

-- the profession window and a linked recipe (one addon), and customer orders (its own)
test("professions: the profession window and a linked recipe, customer orders on its own addon's load", function()
	local f = frame("Frame", "ProfessionsFrame")
	local art = tex(f)
	local overview = frame("Frame")
	overview.Background, overview.SelectedTexture, overview.Icon = tex(overview), tex(overview), tex(overview)
	overview.SetChecked = function() end
	f.ProfessionsOverviewTab = overview
	f.CraftingPage = frame()
	f.CraftingPage.CreateButton = frame("Button")
	f.CraftingPage.CreateButton.Middle = tex(f.CraftingPage.CreateButton)
	f.CraftingPage.RecipeList = frame()
	f.CraftingPage.RecipeList.SearchBox = frame("EditBox")
	f.CraftingPage.RecipeList.SearchBox.Left = tex(f.CraftingPage.RecipeList.SearchBox)
	local page, list = f.CraftingPage, f.CraftingPage.RecipeList
	list.Background, list.BackgroundNineSlice = tex(list), frame()
	list.ScrollBox = frame()
	local category, recipeRow = frame("Button"), frame("Button")
	category.CollapseButton, category.normal = frame("Button"), tex(category)
	category.GetNormalTexture = function(self) return self.normal end
	recipeRow.SelectedOverlay = tex(recipeRow)
	recipeRow.Label, recipeRow.Count = plain(frame("FontString")), plain(frame("FontString"))
	recipeRow.Count:SetText(" [7] ")
	recipeRow.Count:Hide()
	recipeRow.SetCraftableCount = function(self, shown)
		self.Count:SetText(" [1234] ")
		if shown then self.Count:Show() else self.Count:Hide() end
	end
	list.ScrollBox.ForEachFrame = function(_, fn) fn(category) fn(recipeRow) end
	list.ScrollBox.Update = function() end
	page.SchematicForm = frame()
	local form = page.SchematicForm
	local formArt = tex(form)
	local slot, slots = frame(), {}
	slot.Button = frame("Button")
	slot.Button.icon = tex(slot.Button)
	form.reagentSlotPool = { EnumerateActive = function() return pairs(slots) end }
	form.Init = function() slots[slot] = true end
	form.OutputIcon = frame("Button")
	form.OutputIcon.Icon = tex(form.OutputIcon)
	form.TrackRecipeCheckbox = frame("CheckButton")
	local track = form.TrackRecipeCheckbox
	track.normal, track.checked = tex(track), tex(track)
	track.GetNormalTexture = function(self) return self.normal end
	track.GetCheckedTexture = function(self) return self.checked end
	page.CreateMultipleInputBox = frame("EditBox")
	local count = page.CreateMultipleInputBox
	count.Left, count.DecrementButton, count.IncrementButton = tex(count), frame("Button"), frame("Button")
	page.RankBar = frame()
	page.RankBar.Background, page.RankBar.Border, page.RankBar.Fill = tex(page.RankBar), tex(page.RankBar), plain(tex(page.RankBar))
	f.BookPage = frame()
	f.BookPage.ProfessionsContentFrame = frame()
	local card, spell = frame(), frame("CheckButton")
	card.Background, card.StatusBar, card.UnlearnButton = tex(card), frame(), frame("Button")
	card.UnlearnButton.Icon = tex(card.UnlearnButton)
	card.StatusBar.Background, card.StatusBar.Border, card.StatusBar.Fill = tex(card.StatusBar), tex(card.StatusBar), plain(tex(card.StatusBar))
	spell.IconTexture, spell.IconBorder = tex(spell), tex(spell)
	card.spellButtons = { spell }
	f.BookPage.ProfessionsContentFrame.SecondaryProfession2 = card
	local recipe = frame("Frame", "InspectRecipeFrame")
	local recipeArt = tex(recipe)
	recipe.SchematicForm = frame()
	local schematic = tex(recipe.SchematicForm)
	local orders = frame("Frame", "ProfessionsCustomerOrdersFrame")
	orders.BrowseTab, orders.OrdersTab = frame("Button"), frame("Button")
	for _, t in ipairs({ orders.BrowseTab, orders.OrdersTab }) do t.Left, t.LeftActive = tex(t), tex(t) end
	orders.OrdersTab.LeftActive:Hide()
	orders.BrowseOrders = frame()
	orders.BrowseOrders.SearchBar = frame()
	local fav = frame("Button")
	fav.Icon = tex(fav)
	fav.Left = tex(fav)
	orders.BrowseOrders.SearchBar.FavoritesSearchButton = fav
	PanelTemplates_SelectTab = function(t) t.LeftActive:Show() end
	PanelTemplates_DeselectTab = function(t) t.LeftActive:Hide() end
	on()
	fire("ADDON_LOADED", "Blizzard_Professions")
	eq(art.alpha .. overview.Background.alpha .. f.CraftingPage.CreateButton.Middle.alpha
		.. f.CraftingPage.RecipeList.SearchBox.Left.alpha, "0000", "its art, a side tab, a Create button and the search box")
	edgeIs(overview, "accent", "the shown side tab lit")
	eq(list.Background.alpha .. list.BackgroundNineSlice.alpha .. formArt.alpha .. page.RankBar.Background.alpha
		.. page.RankBar.Border.alpha, "00000", "the recipe list's, the recipe's and the rank bar's art")
	eq(page.RankBar.Fill.alpha, nil, "the rank bar's fill kept")
	local edge = made[page.RankBar].points
	eq(edge.TOPLEFT[2] == page.RankBar.Fill and edge.BOTTOMRIGHT[2] == page.RankBar, true,
		"the rank bar's edge from its fill's corner to the bar's own right end")
	eq(edge.BOTTOMRIGHT[5], -4, "down with the fill, which the game draws 3 px below the bar's frame")
	eq(made[card.StatusBar].points.BOTTOMRIGHT[2], card.StatusBar, "a card's bar ends at its own width, not its wider fill")
	eq(card.Background.alpha .. card.StatusBar.Background.alpha .. card.StatusBar.Border.alpha .. spell.IconBorder.alpha, "0000",
		"the overview page: a profession's card, its rank bar and its spell button's slot frame")
	eq(made[card] ~= nil and made[card.StatusBar] ~= nil and made[spell] ~= nil, true, "each on our background")
	eq(card.StatusBar.Fill.alpha == nil and card.UnlearnButton.Icon.alpha == nil, true, "the fill and the unlearn mark kept")
	eq(spell.IconTexture.texCoord ~= nil, true, "the spell's icon cropped")
	eq(category.normal.alpha, 0, "a category header's art")
	eq(made[category] ~= nil, true, "a category header on our background")
	eq(made[recipeRow] == nil and recipeRow.SelectedOverlay.alpha == nil, true, "a recipe row kept")
	eq(recipeRow.Count.text, "", "a count already hidden takes no room")
	local countAt, nameEnd = recipeRow.Count.points.RIGHT, recipeRow.Label.points.RIGHT
	eq(countAt and countAt[2] == recipeRow and countAt[4] <= -17, true,
		"its craftable count at the row's end, clear of a disabled recipe's lock icon")
	eq(nameEnd and nameEnd[2] == recipeRow.Count and nameEnd[3] == "LEFT", true, "the name ends where the count begins, however wide")
	recipeRow:SetCraftableCount(true)
	eq(recipeRow.Count.text, " [1234] ", "a shown count keeps its text")
	recipeRow:SetCraftableCount(false)
	eq(recipeRow.Count.text, "", "a hidden count takes no room from the name")
	eq(made[form.OutputIcon] ~= nil and form.OutputIcon.Icon.texCoord ~= nil, true, "the output slot")
	eq(track.normal.alpha, 0, "Track Recipe's box art")
	eq(track.checked.alpha, nil, "its tick kept")
	eq(made[track] ~= nil, true, "the box on our background")
	eq(count.Left.alpha, 0, "the create count's art")
	eq(made[count] ~= nil and made[count.DecrementButton] ~= nil and made[count.IncrementButton] ~= nil, true,
		"the create count and its two step buttons")
	eq(made[count.DecrementButton].points.TOPLEFT[4], 3, "a step button's edge inside its art, clear of Create All")
	eq(made[slot.Button], nil, "no reagent slot before a recipe shows")
	form:Init()
	eq(made[slot.Button] ~= nil and slot.Button.icon.texCoord ~= nil, true, "a reagent slot once a recipe shows")
	overview:SetChecked(false)
	edgeIs(overview, "border", "and unlit as the game unchecks it")
	eq(recipeArt.alpha, 0, "the linked recipe's art")
	eq(schematic.alpha, nil, "its schematic kept")
	eq(made[orders], nil, "customer orders wait for their addon")
	fire("ADDON_LOADED", "Blizzard_ProfessionsCustomerOrders")
	eq(orders.BrowseTab.Left.alpha .. fav.Left.alpha, "00", "a tab and the favorites button")
	eq(fav.Icon.alpha, nil, "its icon kept")
	edgeIs(orders.BrowseTab, "accent", "the shown tab lit")
	PanelTemplates_SelectTab(orders.OrdersTab)
	PanelTemplates_DeselectTab(orders.BrowseTab)
	edgeIs(orders.OrdersTab, "accent", "selection follows the game")
	edgeIs(orders.BrowseTab, "border", "the other unlit")
	ProfessionsFrame, InspectRecipeFrame, ProfessionsCustomerOrdersFrame = nil, nil, nil
	PanelTemplates_SelectTab, PanelTemplates_DeselectTab = nil, nil
end)

-- the quest windows: a quest opened from the log, and the world map with the quest log the game
-- attaches to it before any addon loads (WorldMapMixin:AttachQuestLog)
local function questWindows()
	local popup = frame("Frame", "QuestLogPopupDetailFrame")
	popup.Bg, popup.SealMaterialBG = tex(popup), tex(popup)
	popup.AbandonButton = frame("Button")
	popup.AbandonButton.Middle = tex(popup.AbandonButton)
	local map = frame("Frame", "WorldMapFrame")
	map.ScrollContainer = frame()
	local canvas = tex(map.ScrollContainer)
	local b = frame("Frame")
	b.NineSlice, b.Bg = frame(), tex(b)
	b.TitleContainer = frame()
	b.TitleContainer.TitleText = frame()
	map.BorderFrame = b
	local log = frame("Frame", "QuestMapFrame")
	log.QuestsTab = frame("Frame")
	log.QuestsTab.Background, log.QuestsTab.SelectedTexture = tex(log.QuestsTab), tex(log.QuestsTab)
	log.QuestsFrame = frame()
	log.QuestsFrame.ScrollFrame = frame()
	log.QuestsFrame.ScrollFrame.Background = tex(log.QuestsFrame.ScrollFrame)
	log.QuestsFrame.DetailsFrame = frame()
	log.QuestsFrame.DetailsFrame.Bg = tex(log.QuestsFrame.DetailsFrame)
	log.QuestsFrame.DetailsFrame.AbandonButton = frame("Button")
	log.QuestsFrame.DetailsFrame.AbandonButton.Middle = tex(log.QuestsFrame.DetailsFrame.AbandonButton)
	map.QuestLog = log
	return popup, map, canvas
end
local function clearQuestWindows()
	QuestLogPopupDetailFrame, WorldMapFrame, QuestMapFrame = nil, nil, nil
end

-- QuestInfo, as the game's QuestInfo_Display colours it: the base set when the material or the
-- light-text setting changes, the per-line texts on each display; its title moved to the window
local DARK, DONE, DONE_DARK, NEAR_BLACK = { 0.18, 0.12, 0.06 }, { 0.25, 0.25, 0.25 }, { 0.6, 0.8, 0.6 }, { 0.2, 0.2, 0.2 }
local STONE_TEXT, STONE_TITLE = { 0.9, 0.85, 0.7 }, { 1, 0.9, 0.6 }
local QUEST_BASE = { "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader", "QuestInfoDescriptionText",
	"QuestInfoObjectivesText", "QuestInfoGroupSize", "QuestInfoRewardText", "QuestInfoTimerText", "QuestInfoSpellObjectiveLearnLabel" }
local DETAILS, REWARDS = { details = true }, { rewards = true }
local function c(t) return table.concat(t, ",") end
local function darkText()
	local fs = CreateFrame("Frame")
	fs:SetTextColor(DARK[1], DARK[2], DARK[3])
	return fs
end
local function questInfo()
	GetMaterialTextColors = function(material)
		if material == "Stone" then return { unpack(STONE_TEXT) }, { unpack(STONE_TITLE) } end
		return { unpack(DARK) }, { 0, 0, 0 }
	end
	QUEST_OBJECTIVE_COMPLETED_FONT_COLOR = CreateColor(unpack(DONE))
	QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND = CreateColor(unpack(DONE_DARK))
	QuestTextContrast = { UseLightText = function() return W.lightText == true end }
	GRAY_FONT_COLOR = CreateColor(0.5, 0.5, 0.5)
	for _, name in ipairs(QUEST_BASE) do _G[name] = darkText() end
	QuestInfoObjective1, QuestInfoObjective2, QuestInfoQuestType, QuestInfoRequiredMoneyText = darkText(), darkText(), darkText(), darkText()
	local rewards = CreateFrame("Frame")
	for _, key in ipairs({ "Header", "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" }) do
		rewards[key] = darkText()
	end
	rewards.XPFrame = CreateFrame("Frame")
	rewards.XPFrame.ReceiveText = darkText()
	local header = CreateFrame("Frame")
	header.SetVertexColor = function(self, r, g, b) self.vertex = r .. "," .. g .. "," .. b end
	rewards.spellHeaderPool = { header = header, EnumerateActive = function(pool)
		return function(_, last) if not last then return pool.header end end, pool, nil
	end }
	QuestInfoRewardsFrame = rewards
	local last, lastLight = {}, nil
	QuestInfo_Display = function(template, parent, _, material)
		if last ~= material or lastLight ~= QuestTextContrast.UseLightText() then
			last, lastLight = material, QuestTextContrast.UseLightText()
			local text, title = GetMaterialTextColors(material)
			if lastLight then text, title = GetMaterialTextColors("Stone") end
			for i = 1, 3 do _G[QUEST_BASE[i]]:SetTextColor(unpack(title)) end
			rewards.Header:SetTextColor(unpack(title))
			for i = 4, #QUEST_BASE do _G[QUEST_BASE[i]]:SetTextColor(unpack(text)) end
			rewards.spellHeaderPool.textR, rewards.spellHeaderPool.textG, rewards.spellHeaderPool.textB = unpack(text)
		end
		QuestInfoTitleHeader:SetParent(parent)
		if template.details then
			QuestInfoObjective1:SetTextColor(unpack(DONE))
			QuestInfoObjective2:SetTextColor(unpack(DARK))
			QuestInfoQuestType:SetTextColor(unpack(DARK))
			if W.short then QuestInfoRequiredMoneyText:SetTextColor(0, 0, 0) else QuestInfoRequiredMoneyText:SetTextColor(unpack(NEAR_BLACK)) end
		end
		if template.rewards then
			local pool = rewards.spellHeaderPool
			pool.header:SetVertexColor(pool.textR, pool.textG, pool.textB)
		end
	end
end
local function noQuestInfo()
	for _, name in ipairs(QUEST_BASE) do _G[name] = nil end
	QuestInfoObjective1, QuestInfoObjective2, QuestInfoQuestType, QuestInfoRequiredMoneyText = nil, nil, nil, nil
	QuestInfoRewardsFrame, QuestInfo_Display, QuestTextContrast, W.lightText, W.short = nil, nil, nil, nil, nil
	GRAY_FONT_COLOR = nil
end

test("quest: the NPC's quest and gossip windows; art and parchment faded, their texts in the light colours", function()
	questInfo()
	local quest = frame("Frame", "QuestFrame")
	local questArt = tex(quest)
	local detail = frame("Frame", "QuestFrameDetailPanel")
	detail:SetParent(quest)
	local parchment = tex(detail)
	local accept = frame("Button", "QuestFrameAcceptButton")
	accept.Middle = tex(accept)
	local greeting = frame("Frame", "QuestFrameGreetingPanel")
	greeting:SetParent(quest)
	local fixed = function(self, kept) self.fixed = kept end
	local titleButton, titleText = frame("Button"), darkText()
	titleText.SetFixedColor = fixed
	titleButton.GetFontString = function() return titleText end
	greeting.titleButtonPool = { EnumerateActive = function() return pairs({ [titleButton] = true }) end }
	local panelText = darkText()
	panelText:SetParent(detail)
	local elsewhere = darkText()
	QuestFrame_SetTextColor = function(fs) fs:SetTextColor(unpack(DARK)) end
	QuestFrame_SetTitleTextColor = function(fs) fs:SetTextColor(0, 0, 0) end
	local gossip = frame("Frame", "GossipFrame")
	gossip.Background = tex(gossip)
	gossip.GreetingPanel = frame()
	local gossipArt = tex(gossip.GreetingPanel)
	local greetingRow, optionRow, optionText = frame(), frame("Button"), darkText()
	greetingRow.GreetingText = darkText()
	greetingRow.GreetingText.SetFixedColor = fixed
	optionText.SetFixedColor = fixed
	-- the game's theme pass: every registered font string back to the parchment colour
	gossip.fontStrings = { [greetingRow.GreetingText] = true, [optionText] = true }
	gossip.UpdateFontStrings = function(self)
		for fs in pairs(self.fontStrings) do
			fs:SetFixedColor(false)
			fs:SetTextColor(unpack(DARK))
		end
	end
	optionRow.GetFontString = function() return optionText end
	gossip.GreetingPanel.ScrollBox = frame()
	gossip.GreetingPanel.ScrollBox.ForEachFrame = function(_, fn) fn(greetingRow) fn(optionRow) end
	gossip.GreetingPanel.ScrollBox.Update = function() end
	on()
	eq(questArt.alpha .. parchment.alpha .. accept.Middle.alpha .. gossip.Background.alpha .. gossipArt.alpha, "00000",
		"the quest window's art, a panel's parchment, Accept, the gossip window's art and its panel's material")
	eq(made[quest] ~= nil and made[gossip] ~= nil, true, "both on our background")
	QuestFrame_SetTextColor(panelText, "Parchment")
	QuestFrame_SetTitleTextColor(elsewhere, "Parchment")
	eq(c({ panelText:GetTextColor() }), c(STONE_TEXT), "a panel text the game colours for the parchment, light")
	eq(c({ elsewhere:GetTextColor() }), "0,0,0", "a text outside our window keeps the game's colour")
	for _, fn in ipairs(greeting.hooks.OnShow) do fn(greeting) end
	eq(c({ titleText:GetTextColor() }) .. tostring(titleText.fixed), c(STONE_TEXT) .. "true", "a greeting quest title, light and kept")
	eq(c({ greetingRow.GreetingText:GetTextColor() }) .. "|" .. c({ optionText:GetTextColor() }) .. tostring(optionText.fixed),
		c(STONE_TEXT) .. "|" .. c(STONE_TEXT) .. "true", "the gossip greeting and an option, light")
	gossip:UpdateFontStrings()
	eq(c({ greetingRow.GreetingText:GetTextColor() }) .. "|" .. c({ optionText:GetTextColor() }) .. tostring(optionText.fixed),
		c(STONE_TEXT) .. "|" .. c(STONE_TEXT) .. "true", "light again after the game's theme pass on each update")
	QuestFrame, QuestFrameDetailPanel, QuestFrameAcceptButton, QuestFrameGreetingPanel, GossipFrame = nil, nil, nil, nil, nil
	QuestFrame_SetTextColor, QuestFrame_SetTitleTextColor = nil, nil
	noQuestInfo()
end)

test("quest: a quest opened from the log and the world map with its quest log; the map canvas kept", function()
	questInfo()
	local popup, map, canvas = questWindows()
	local scroll = map.QuestLog.QuestsFrame.ScrollFrame
	local headers = {}
	scroll.headerFramePool = { EnumerateActive = function() return pairs(headers) end }
	scroll.UpdateBackground = function() end
	on()
	local header = frame("Button")
	header:SetNormalTexture("header")
	headers[header] = true
	scroll:UpdateBackground()
	eq(header:GetNormalTexture().alpha, 0, "pooled quest header art faded")
	eq(popup.Bg.alpha .. popup.SealMaterialBG.alpha .. popup.AbandonButton.Middle.alpha, "000", "the popup's parchment, seal and button")
	local b, log = map.BorderFrame, map.QuestLog
	eq(b.NineSlice.alpha .. b.Bg.alpha .. log.QuestsFrame.ScrollFrame.Background.alpha .. log.QuestsFrame.DetailsFrame.Bg.alpha,
		"0000", "the map's border and the quest log's parchments")
	eq(log.QuestsTab.Background.alpha .. log.QuestsFrame.DetailsFrame.AbandonButton.Middle.alpha, "00", "its side tab and button")
	eq(canvas.alpha, nil, "the map canvas untouched")
	eq(made[map] ~= nil, true, "our backdrop on the map itself")
	eq(made[b], nil, "none on the border frame, which sits over the map")
	eq(b.TitleContainer.TitleText:GetFont(), HB.Style.Font("bold"), "the title in our font")
	clearQuestWindows()
	noQuestInfo()
end)

test("quest text in our windows: the game's light colours; an unskinned window gets the game's back", function()
	questInfo()
	local popup, map = questWindows()
	on()
	local inPopup = CreateFrame("Frame", nil, popup)
	QuestInfo_Display(DETAILS, inPopup, nil, nil)
	QuestInfo_Display(REWARDS, inPopup, nil, nil)
	eq(rgb(QuestInfoTitleHeader) .. ";" .. rgb(QuestInfoRewardsFrame.Header), c(STONE_TITLE) .. ";" .. c(STONE_TITLE), "titles")
	eq(rgb(QuestInfoDescriptionText) .. ";" .. rgb(QuestInfoRewardsFrame.XPFrame.ReceiveText), c(STONE_TEXT) .. ";" .. c(STONE_TEXT), "text")
	eq(rgb(QuestInfoObjective1) .. ";" .. rgb(QuestInfoObjective2), c(DONE_DARK) .. ";" .. c(STONE_TEXT), "a done objective in the game's dark-background colour")
	eq(rgb(QuestInfoRequiredMoneyText) .. ";" .. rgb(QuestInfoQuestType), c(STONE_TEXT) .. ";" .. c(STONE_TEXT), "required money and quest type")
	eq(QuestInfoRewardsFrame.spellHeaderPool.header.vertex, c(STONE_TEXT), "a spell header")
	W.short = true
	local inMap = CreateFrame("Frame", nil, map.QuestLog.QuestsFrame.DetailsFrame)
	map.QuestLog.QuestsFrame.DetailsFrame:SetParent(map.QuestLog)
	map.QuestLog:SetParent(map)
	QuestInfo_Display(DETAILS, inMap, nil, nil)
	QuestInfo_Display(REWARDS, inMap, nil, nil)
	eq(rgb(QuestInfoObjective1), c(DONE_DARK), "the map's details: the done objective keeps its colour on the rewards pass")
	eq(rgb(QuestInfoRequiredMoneyText), "0.5,0.5,0.5", "money the player lacks: grey, not black")
	QuestInfo_Display(DETAILS, CreateFrame("Frame", nil, frame("Frame")), nil, "Parchment")
	eq(rgb(QuestInfoTitleHeader) .. ";" .. rgb(QuestInfoDescriptionText) .. ";" .. rgb(QuestInfoObjective2),
		"0,0,0;" .. c(DARK) .. ";" .. c(DARK), "the NPC quest window: the game's colours")
	clearQuestWindows()
	noQuestInfo()
end)

test("quest text with the player's light-text contrast: the game's light text back in an unskinned window", function()
	questInfo()
	W.lightText = true
	local popup = questWindows()
	on()
	QuestInfo_Display(DETAILS, CreateFrame("Frame", nil, popup), nil, nil)
	QuestInfo_Display(DETAILS, CreateFrame("Frame", nil, frame("Frame")), nil, "Parchment")
	eq(rgb(QuestInfoDescriptionText), c(STONE_TEXT), "the game's light text for this setting")
	eq(W.lightText, true, "the contrast setting untouched")
	clearQuestWindows()
	noQuestInfo()
end)

test("a /reload in combat: a quest shown before the window takes our look is lit when it does", function()
	questInfo()
	local popup = questWindows()
	W.combat = true
	on()
	QuestInfo_Display(DETAILS, CreateFrame("Frame", nil, popup), nil, nil)
	eq(rgb(QuestInfoDescriptionText) .. ";" .. tostring(popup.Bg.alpha), c(DARK) .. ";nil", "in combat: the game's look and colours")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(popup.Bg.alpha, 0, "combat over: the parchment gone")
	eq(rgb(QuestInfoDescriptionText) .. ";" .. rgb(QuestInfoObjective1), c(STONE_TEXT) .. ";" .. c(DONE_DARK), "and the quest shown lit")
	QuestInfo_Display(DETAILS, CreateFrame("Frame", nil, frame("Frame")), nil, "Parchment")
	eq(rgb(QuestInfoDescriptionText), c(DARK), "the next NPC quest: the game's colours")
	clearQuestWindows()
	noQuestInfo()
end)

test("the Legacy window: skinned when the game loads it", function()
	local f = frame("Frame", "LegacySystemFrame")
	f.Bg = tex(f)
	on()
	eq(f.Bg.alpha, nil, "not loaded yet")
	fire("ADDON_LOADED", "Blizzard_LegacySystem")
	eq(f.Bg.alpha, 0, "skinned")
	LegacySystemFrame = nil
end)

test("character pane keeps other child art and guild selection remains visible", function()
	local f = frame("Frame", "CharacterFrame")
	f.RightPaneHost = frame()
	local child = frame()
	f.RightPaneHost.GetChildren = function() return child end
	local divider, keep = tex(child), tex(child)
	divider.GetAtlas = function() return "common-framedivider" end
	keep.GetAtlas = function() return "other" end
	local guild, box, entry = frame("Frame", "CommunitiesFrame"), frame(), frame()
	guild.CommunitiesList = { ScrollBox = box }
	box.ForEachFrame = function(_, visit) visit(entry) end
	box.Update = function() end
	entry.Selection = tex(entry)
	on()
	fire("ADDON_LOADED", "Blizzard_Communities")
	eq(divider.alpha, 0, "divider faded")
	eq(keep.alpha, nil, "unrelated texture left alone")
	assert(entry.Selection.alpha > 0 and entry.Selection.alpha < 1, "selection dimmed")
end)

test("guild preferences use styled dropdowns and apply buttons", function()
	local f = frame("Frame", "CommunitiesFrame")
	local p = frame()
	f.GuildPreferredPlaySettingsFrame = p
	for _, key in ipairs({ "Locale", "Datacenter" }) do
		local d, b = frame("DropdownButton"), frame("Button")
		d.Background, d.Arrow, b.Middle = tex(d), tex(d), tex(b)
		p[key .. "Dropdown"], p[key .. "ApplyButton"] = d, b
	end
	on()
	fire("ADDON_LOADED", "Blizzard_Communities")
	for _, key in ipairs({ "Locale", "Datacenter" }) do
		local d = p[key .. "Dropdown"]
		eq(d.Background.alpha, 0, "gold frame faded")
		eq(d.Arrow.alpha, 0, "gold arrow replaced")
		eq(p[key .. "ApplyButton"].Middle.alpha, 0, "apply button")
	end
end)

test("scroll buttons keep the native actions and update chevrons with button state", function()
	local sb, back, forward = frame(), frame("Button"), frame("Button")
	sb.Back, sb.Forward = back, forward
	for _, b in ipairs({ back, forward }) do
		b.Texture, b.Overlay = tex(b), tex(b)
		b.OnButtonStateChanged = function(self) self.ran = true end
	end
	HB.Skins.ScrollBar(sb)
	eq(back.Texture.alpha, 0, "native arrow")
	eq(forward.Overlay.alpha, 0, "trim highlight")
	local up, down = back.textures[3], forward.textures[3]
	eq(up.rotation, -down.rotation, "opposite directions")
	back.over = true
	back:OnButtonStateChanged()
	eq(back.ran, true, "game still handles state")
	eq(up.color[1], HB.Style.Color("accent"), "hover")
	back.disabled = true
	back:OnButtonStateChanged()
	assert(up.alpha < 1, "disabled")
	HB.Skins.ScrollBar(sb)
	eq(#back.textures, 4, "only one chevron")
end)

test("statistics uses the character lists and PvP dresses only reward rows", function()
	local page = frame("Frame", "StatisticsFrame")
	page.ScrollBox, page.ScrollBar = frame(), frame()
	local h, child = frame("Button"), frame()
	h.StateIcon = tex(h)
	page.ScrollBox.ForEachFrame = function(_, fn) fn(h) end
	page.ScrollBox.Update = function() end
	page.ScrollBox.GetChildren = function() return child end
	local line, other = tex(child), tex(child)
	line.GetAtlas = function() return "UI-Character-Info-ScrollLine-Long" end
	local btn = frame("Button")
	page.ScrollBar.Back = btn
	btn.Texture = tex(btn)
	local pvp = frame("Frame", "PVPRankFrame")
	local dial = tex(pvp)
	local detail, heading, reward = frame(), frame(), frame()
	pvp.DetailFrame = detail
	heading.Background, heading.Label = tex(heading), frame()
	reward.IconSlot, reward.Icon = tex(reward), tex(reward)
	local active = { [heading] = true }
	detail.rowPools = { EnumerateActive = function() return pairs(active) end }
	detail.LayoutRows = function() end
	on()
	fire("ADDON_LOADED", "Blizzard_Statistics")
	eq(btn.Texture.alpha, 0, "native scrollbar arrow")
	eq(h.StateIcon.desaturated, true, "expand state preserved")
	eq(line.alpha, 0, "scroll decoration")
	eq(other.alpha, nil, "unrelated art stays")
	eq(heading.Background.alpha, 0, "PvP reward header")
	active[reward] = true
	detail:LayoutRows()
	eq(reward.IconSlot.alpha, 0, "item surround")
	eq(reward.Icon.alpha, nil, "item icon stays")
	eq(dial.alpha, nil, "rank dial stays")
	StatisticsFrame, PVPRankFrame = nil, nil
end)

test("windows on their addons' load: inspect, the class trainer, the pet stable, chat channels and the clock", function()
	local inspect = frame("Frame", "InspectFrame")
	local inspectArt = tex(inspect)
	local tab = frame("Button", "InspectFrameTab1")
	tab.Left = tex(tab)
	local side = frame("Frame", "InspectFrameModeTab1")
	side.Background, side.SelectedTexture, side.Icon = tex(side), tex(side), tex(side)
	side.SetChecked = function() end
	local doll = frame("Frame", "InspectPaperDollFrame")
	local slot = frame("Button")
	slot.icon, slot.IconBorder, slot.BorderFrame = tex(slot), tex(slot), frame()
	doll.LeftEquipmentSlots = { slot }
	local trainer = frame("Frame", "ClassTrainerFrame")
	trainer.TrainButton = frame("Button")
	trainer.TrainButton.Middle = tex(trainer.TrainButton)
	trainer.bottomInset = frame()
	local insetArt = tex(trainer.bottomInset)
	local bar = frame("StatusBar", "ClassTrainerStatusBar")
	ClassTrainerStatusBarLeft = tex(bar)
	local stable = frame("Frame", "PetStableFrame")
	local stableArt = tex(stable)
	stable.purchaseButton = frame("Button")
	stable.purchaseButton.Middle = tex(stable.purchaseButton)
	local channels = frame("Frame", "ChannelFrame")
	channels.LeftInset = frame()
	local leftArt = tex(channels.LeftInset)
	channels.NewButton = frame("Button")
	channels.NewButton.Middle = tex(channels.NewButton)
	local clock = frame("Frame", "TimeManagerFrame")
	local clockArt = tex(clock)
	TimeManagerGlobe = tex(clock)
	on()
	eq(made[inspect], nil, "nothing before its addon loads")
	for _, addon in ipairs({ "Blizzard_InspectUI", "Blizzard_TrainerUI", "Blizzard_StableUI", "Blizzard_Channels", "Blizzard_TimeManager" }) do
		fire("ADDON_LOADED", addon)
	end
	eq(inspectArt.alpha .. tab.Left.alpha .. side.Background.alpha .. slot.BorderFrame.alpha .. slot.IconBorder.alpha, "00000",
		"inspect: its art, a tab, a side tab and a gear slot's frame and border")
	eq(made[slot] ~= nil, true, "the gear slot in our edge")
	eq(trainer.TrainButton.Middle.alpha .. insetArt.alpha .. ClassTrainerStatusBarLeft.alpha, "000", "the trainer's Train button, inset and bar art")
	eq(made[bar] ~= nil, true, "the trainer's bar on our background")
	eq(stableArt.alpha .. stable.purchaseButton.Middle.alpha, "00", "the stable's art and Purchase")
	eq(leftArt.alpha .. channels.NewButton.Middle.alpha, "00", "the channels' inset and New")
	eq(clockArt.alpha, 0, "the clock's art")
	eq(TimeManagerGlobe.alpha, nil, "its globe kept")
	InspectFrame, InspectFrameTab1, InspectFrameModeTab1, InspectPaperDollFrame = nil, nil, nil, nil
	ClassTrainerFrame, ClassTrainerStatusBar, ClassTrainerStatusBarLeft, PetStableFrame = nil, nil, nil, nil
	ChannelFrame, TimeManagerFrame, TimeManagerGlobe = nil, nil, nil
end)

test("a book or letter read from an item: its art faded, the page text light after the game colours it", function()
	questInfo()
	local f = frame("Frame", "ItemTextFrame")
	local art = tex(f)
	local page = frame("Frame", "ItemTextPageText")
	page.SetTextColor = function(self, part, r, g, b)
		self.colours = self.colours or {}
		self.colours[part] = c({ r, g, b })
	end
	on()
	eq(art.alpha, 0, "the page and frame art")
	page:SetTextColor("P", unpack(DARK))
	for _, fn in ipairs(f.hooks.OnEvent) do fn(f, "ITEM_TEXT_READY") end
	eq(page.colours.P, c(DARK), "a page laid out keeps what the game gave it")
	for _, fn in ipairs(f.hooks.OnEvent) do fn(f, "ITEM_TEXT_BEGIN") end
	eq(page.colours.P .. "|" .. page.colours.H1, c(STONE_TEXT) .. "|" .. c(STONE_TITLE), "the page text and headings light")
	ItemTextFrame, ItemTextPageText = nil, nil
	noQuestInfo()
end)

test("the guild bank and the calendar with its dialogs on their addons' load", function()
	local bank = frame("Frame", "GuildBankFrame")
	local bankArt = tex(bank)
	bank.Portrait, bank.BlackBG, bank.RedMarbleBG = tex(bank), tex(bank), tex(bank)
	GuildBankFrameLeftOuter = tex(bank)
	local tab = frame("Button", "GuildBankFrameTab1")
	tab.Left = tex(tab)
	local cal = frame("Frame", "CalendarFrame")
	local weekday = tex(cal)
	CalendarFrameTopLeftTexture, CalendarMonthBackground = tex(cal), tex(cal)
	local dialog = frame("Frame", "CalendarViewEventFrame")
	dialog.Border, dialog.Header = frame(), frame()
	dialog.Header.LeftBG = tex(dialog.Header)
	local accept = frame("Button", "CalendarViewEventAcceptButton")
	accept.Middle = tex(accept)
	on()
	fire("ADDON_LOADED", "Blizzard_GuildBankUI")
	fire("ADDON_LOADED", "Blizzard_Calendar")
	eq(bankArt.alpha .. bank.RedMarbleBG.alpha .. GuildBankFrameLeftOuter.alpha .. tab.Left.alpha, "0000",
		"the guild bank's frame, marble and edge art and a tab")
	eq(bank.Portrait.alpha == nil and bank.BlackBG.alpha == nil, true, "its portrait and the black fill behind the slots kept")
	eq(CalendarFrameTopLeftTexture.alpha .. CalendarMonthBackground.alpha .. dialog.Border.alpha .. dialog.Header.LeftBG.alpha
		.. accept.Middle.alpha, "00000", "the calendar's frame art and month banner, a dialog's border, header and button")
	eq(made[cal] ~= nil and made[dialog] ~= nil, true, "the calendar and a dialog on our background")
	eq(weekday.alpha, nil, "the calendar's other art, the weekday headers among it, kept")
	GuildBankFrame, GuildBankFrameLeftOuter, GuildBankFrameTab1 = nil, nil, nil
	CalendarFrame, CalendarFrameTopLeftTexture, CalendarMonthBackground, CalendarViewEventFrame, CalendarViewEventAcceptButton = nil, nil, nil, nil, nil
end)

test("an adapter that fails is reported once and the ones after it still run", function()
	local ran = {}
	HB.Skins.Add("login", function() ran[#ran + 1] = "first" error("first adapter broke") end)
	HB.Skins.Add("login", function() ran[#ran + 1] = "second" end)
	on()
	eq(table.concat(ran, " "), "first second", "both ran")
	eq(#W.reported, 1, "one report")
	assert(W.reported[1]:find("first adapter broke", 1, true), "the adapter's error: " .. W.reported[1])
	W.reported = {}
end)
