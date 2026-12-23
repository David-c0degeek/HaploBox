-- Chat: the game's chat windows in HaploBox's look, and tools for them.

-- The game's chat windows, each wrapped so that any field write or SetScript on the
-- frame, its tab or its edit box fails the test (a typed /target runs from the edit
-- box; insecure writes there would taint it). Widget methods go to the real table.
local trapped = {}
local function trap(real, label)
	local proxy = {}
	setmetatable(proxy, {
		__index = function(_, k)
			if k == "SetScript" then return function() error("SetScript on the game's " .. label) end end
			local v = real[k]
			if type(v) == "function" then
				return function(self, ...) if self == proxy then self = real end return v(self, ...) end
			end
			return v
		end,
		__newindex = function(_, k) error("field " .. tostring(k) .. " written on the game's " .. label) end,
	})
	trapped[proxy] = real
	return proxy
end

local function texture() local t = CreateFrame("Frame") t.shown = true return t end

local function chatWindow(n, opts)
	opts = opts or {}
	local name = "ChatFrame" .. n
	local f = CreateFrame("Frame")
	f.lines, f.fade = {}, true
	-- the game's MinimalScrollBar: track, thumb and the two steppers, each with its textures
	f.ScrollBar = CreateFrame("Frame")
	local track = CreateFrame("Frame")
	track.Thumb = CreateFrame("Frame")
	for _, part in ipairs({ track, track.Thumb }) do
		for _, k in ipairs({ "Begin", "Middle", "End" }) do part[k] = texture() end
	end
	f.ScrollBar.Track = track
	for _, k in ipairs({ "Back", "Forward" }) do
		f.ScrollBar[k] = CreateFrame("Button")
		f.ScrollBar[k].Texture = texture()
	end
	f.ScrollToBottomButton = CreateFrame("Button")
	f.ScrollToBottomButton:SetNormalTexture("minimal-scrollbar-arrow-returntobottom")
	f.ScrollToBottomButton.Flash = texture()
	f.SetFading = function(self, v) self.fade = v end
	f.GetFading = function(self) return self.fade end
	f.AddMessage = function(self, text, r, g, b) table.insert(self.lines, { text, r, g, b }) end
	f.GetNumMessages = function(self) return #self.lines end
	f.GetMessageInfo = function(self, i) local l = self.lines[i] return l[1], l[2], l[3], l[4] end
	f.Clear = function(self) self.lines = {} end
	f.buttonFrame = CreateFrame("Frame")
	f.buttonFrame.parentFrame = f
	for _, s in ipairs(CHAT_FRAME_TEXTURES) do _G[name .. s] = texture() end
	local tab = CreateFrame("Frame")
	for _, k in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
		"HighlightLeft", "HighlightMiddle", "HighlightRight" }) do tab[k] = texture() end
	tab.Text = CreateFrame("Frame")
	f.Background = _G[name .. "Background"]   -- the game's background is the frame's own texture too
	_G[name .. "Tab"] = trap(tab, "tab")
	local eb = CreateFrame("Frame")
	eb.altArrows = opts.altArrows ~= false
	eb.ClearAllPoints = function(self) self.pts = {} end
	eb.SetPoint = function(self, ...) self.pts = self.pts or {} table.insert(self.pts, { ... }) end
	eb.SetAltArrowKeyMode = function(self, v) self.altArrows = v end
	eb.GetAltArrowKeyMode = function(self) return self.altArrows end
	for _, s in ipairs({ "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }) do _G[name .. "EditBox" .. s] = texture() end
	f.editBox = trap(eb, "edit box")
	local proxy = trap(f, "chat frame")
	_G[name] = proxy
	if not opts.later then table.insert(CHAT_FRAMES, name) end
	return proxy
end

local function real(p) return trapped[p] end

local function start(db, opts)
	opts = opts or {}
	CHAT_FRAME_TEXTURES = { "Background", "TopLeftTexture", "ButtonFrameBackground" }
	CHAT_FRAMES = {}
	ChatTypeInfo = { WHISPER = { sticky = 1 }, BN_WHISPER = { sticky = 1 }, CHANNEL = { sticky = 1 }, SAY = { sticky = 1 } }
	chatWindow(1, opts)
	chatWindow(2, opts)
	ChatFrameMenuButton = CreateFrame("Frame")
	ChatFrameMenuButton.parentFrame = UIParent
	db = db or {}
	if db.modules == nil then db.modules = { chat = true } end
	HaploBoxCharDB = opts.char or {}
	login(db, standardTeam("Haplo"))
end

-- what the game does: fade the shown chat textures in on mouse-over, and show the
-- selected tab's and the focused edit box's textures
local function gameFades(n)
	for _, s in ipairs(CHAT_FRAME_TEXTURES) do
		local t = _G["ChatFrame" .. n .. s]
		if t:IsShown() then t:SetAlpha(1) end
	end
	local tab = real(_G["ChatFrame" .. n .. "Tab"])
	tab.ActiveLeft:Show()
	_G["ChatFrame" .. n .. "EditBoxFocusLeft"]:Show()
end

test("switched off (the default): the game's chat is left alone", function()
	start({ modules = {} })
	eq(HB.GetModule("chat").enabled, false, "off by default")
	eq(ChatFrame1Background:IsShown(), true, "the game's background")
	eq(real(ChatFrame1).fade, true, "still fades")
	eq(ChatTypeInfo.WHISPER.sticky, 1, "whispers sticky")
end)

test("the look: the game's textures hidden, a HaploBox background, and the game's fades and tab changes do not bring them back", function()
	start()
	eq(ChatFrame1Background:IsShown(), false, "the game's background hidden")
	eq(ChatFrame2TopLeftTexture:IsShown(), false, "on every window")
	eq(HB.Test.ChatOwn(ChatFrame1).bg:IsShown(), true, "HaploBox's background")
	gameFades(1)
	eq(ChatFrame1Background:IsShown(), false, "a fade skips the hidden texture")
	eq(real(ChatFrame1Tab).ActiveLeft.alpha, 0, "the selected tab's texture shown by the game stays invisible")
	eq(ChatFrame1EditBoxFocusLeft.alpha, 0, "the focused edit box's texture too")
	HB.SetOption("chatSkin", false)
	eq(ChatFrame1Background:IsShown(), true, "switched off: the game's look back")
	eq(real(ChatFrame1Tab).ActiveLeft.alpha, 1, "tab textures back")
	eq(HB.Test.ChatOwn(ChatFrame1).bg:IsShown(), false, "HaploBox's background gone")
end)

test("the chat buttons are put away and come back", function()
	start()
	eq(ChatFrameMenuButton:GetParent() ~= UIParent, true, "the chat menu button put away")
	eq(real(ChatFrame1).buttonFrame:GetParent() ~= real(ChatFrame1), true, "the button frame too")
	HB.SetOption("chatButtons", false)
	eq(ChatFrameMenuButton:GetParent(), UIParent, "back")
	eq(real(ChatFrame1).buttonFrame:GetParent(), real(ChatFrame1), "back on its window")
end)

test("a chat button another UI takes after it was put away stays there across chat refreshes", function()
	start()
	local other = CreateFrame("Frame", nil, UIParent)
	ChatFrameMenuButton:SetParent(other)
	fire("UPDATE_CHAT_WINDOWS")
	eq(ChatFrameMenuButton:GetParent(), other, "a refresh leaves the other parent")
	HB.SetOption("chatButtons", false)
	eq(ChatFrameMenuButton:GetParent(), other, "switched off: not pulled back either")
end)

test("in combat the chat buttons wait until combat ends", function()
	W.combat = true
	start()
	eq(ChatFrameMenuButton:GetParent(), UIParent, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ChatFrameMenuButton:GetParent() ~= UIParent, true, "put away after combat")
end)

test("tools: no fade, arrow keys, not sticky, each switched back to the game's", function()
	start(nil, { altArrows = false })
	eq(real(ChatFrame1).fade, false, "no fade")
	eq(real(real(ChatFrame1).editBox).altArrows, false, "arrow keys without Alt")
	eq(ChatTypeInfo.WHISPER.sticky, 1, "whispers stay sticky")
	eq(ChatTypeInfo.BN_WHISPER.sticky, 1, "Battle.net whispers too")
	eq(ChatTypeInfo.CHANNEL.sticky, 0, "channels not sticky")
	eq(ChatTypeInfo.SAY.sticky, 1, "say left alone")
	HB.SetOption("chatNoFade", false)
	HB.SetOption("chatArrows", false)
	HB.SetOption("chatNoSticky", false)
	eq(real(ChatFrame1).fade, true, "fades again")
	eq(real(real(ChatFrame1).editBox).altArrows, false, "the game's own mode back (it was off)")
	eq(ChatTypeInfo.CHANNEL.sticky, 1, "sticky again")
end)

test("the chat box above the window, and back under it", function()
	start({ chatEditTop = true })
	local eb = real(real(ChatFrame1).editBox)
	eq(eb.pts[1][1] .. " " .. eb.pts[1][3], "BOTTOMLEFT TOPLEFT", "above the window")
	eq(eb.pts[2][1], "RIGHT", "the right edge on the scroll bar")
	HB.SetOption("chatEditTop", false)
	eq(eb.pts[1][1] .. " " .. eb.pts[1][3], "TOPLEFT BOTTOMLEFT", "under the window, the game's place")
	eq(#eb.pts, 2, "two anchors, as the game's")
end)

test("a new whisper window and a reused one get the look and the tools", function()
	start()
	local w = chatWindow(11, { later = true })
	table.insert(CHAT_FRAMES, "ChatFrame11")
	fire("UPDATE_CHAT_WINDOWS")
	eq(ChatFrame11Background:IsShown(), false, "a new window: the look")
	eq(real(w).fade, false, "and no fade")
	-- the game reuses it: it copies its settings again, then shows it
	real(w):Hide()
	real(w).fade = true
	ChatFrame11Background:Show()
	for _, fn in ipairs(real(w).hooks.OnShow) do fn(w) end
	eq(real(w).fade, false, "reused: no fade again")
	eq(ChatFrame11Background:IsShown(), false, "and the look again")
end)

test("the copy window: the lines as plain text, searchable; hidden lines left out", function()
	start()
	local f = real(ChatFrame1)
	f.lines = {
		{ "|cffff0000[Guild]|r |Hplayer:Aya|h[Aya]|h: hello" },
		{ "hidden line" },
		{ "[Party] |T123:0|tpull now" },
	}
	W.secrets = { ["hidden line"] = true }
	HB.Test.ChatOpenCopy(ChatFrame1)
	local w = HB.Test.ChatCopy()
	eq(w.text:GetText(), "[Guild] [Aya]: hello\n[Party] pull now", "plain lines, the hidden one left out")
	w.search:SetText("PULL")
	w.search.scripts.OnTextChanged(w.search)
	eq(w.text:GetText(), "[Party] pull now", "search ignores case")
	HB.SetOption("chatCopy", false)
	eq(select(2, HB.Test.ChatOwn(ChatFrame1)):IsShown(), false, "the copy button switched off")
end)

test("history: the main window's lines come back once after a /reload, without hidden or Battle.net names", function()
	start()
	local f = real(ChatFrame1)
	f.lines = { { "one", 1, 1, 1 }, { "hidden line" }, { "|Kq12|k: hi" }, { "two" } }
	W.secrets = { ["hidden line"] = true }
	fire("PLAYER_LOGOUT")
	eq(#HaploBoxCharDB.chatHistory, 2, "two lines kept")
	local saved = HaploBoxCharDB.chatHistory
	start(nil, { char = { chatHistory = saved } })
	fire("PLAYER_ENTERING_WORLD", false, true)
	local lines = real(ChatFrame1).lines
	eq(lines[1][1], "one", "restored")
	eq(lines[2][1], "two", "in order")
	eq(#lines, 3, "and a separator")
	fire("PLAYER_ENTERING_WORLD", false, false)
	eq(#real(ChatFrame1).lines, 3, "a loading screen restores nothing again")
	-- a second /reload: the separator is not kept, so only one shows
	fire("PLAYER_LOGOUT")
	eq(#HaploBoxCharDB.chatHistory, 2, "the separator is not saved")
end)

test("a fresh login does not bring back the last session's chat", function()
	start(nil, { char = { chatHistory = { { "old" } } } })
	fire("PLAYER_ENTERING_WORLD", true, false)
	eq(#real(ChatFrame1).lines, 0, "nothing restored")
	eq(HaploBoxCharDB.chatHistory, nil, "and forgotten")
end)

test("tools without the look: the game's textures untouched, and the look can be switched on later", function()
	start({ chatSkin = false })
	eq(ChatFrame1Background:IsShown(), true, "the game's background")
	eq(real(ChatFrame1Tab).ActiveLeft.alpha, nil, "tab textures never touched")
	HB.Test.UpdateChat()
	eq(real(ChatFrame1).fade, false, "a refresh keeps the tools")
	HB.SetOption("chatSkin", true)
	eq(ChatFrame1Background:IsShown(), false, "switched on: the look")
	eq(HB.Test.ChatOwn(ChatFrame1).bg:IsShown(), true, "with HaploBox's background")
end)

test("the background covers the game's background area, the chat box's lines up with it, and its opacity is set", function()
	-- every anchor of the frames HaploBox makes, kept in order
	local create = CreateFrame
	CreateFrame = function(...)
		local f = create(...)
		local setPoint = f.SetPoint
		f.SetPoint = function(self, ...)
			self.pts = self.pts or {}
			table.insert(self.pts, { ... })
			return setPoint(self, ...)
		end
		return f
	end
	start()
	CreateFrame = create
	local own = HB.Test.ChatOwn(ChatFrame1)
	local area = ChatFrame1Background
	eq(own.bg.pts[1][2] == area and own.bg.pts[2][2] == area, true, "over the game's background, scroll bar and tabs as the game has them")
	local sides = {}
	for _, p in ipairs(own.edit.pts) do sides[p[1]] = p[2] end
	eq(sides.LEFT == area and sides.RIGHT == area, true, "the chat box's background as wide as the window's")
	eq(own.bg.hbBorder.bg.alpha, 1, "solid by default")
	HB.SetOption("chatAlpha", "55")
	eq(own.bg.hbBorder.bg.alpha, 0.55, "the chosen opacity")
	eq(own.edit.hbBorder.bg.alpha, 0.55, "on the chat box too")
	eq(own.bg.hbBorder.top.alpha, nil, "the edge line stays solid")
end)

test("the scroll bar and its buttons take HaploBox's colours; the game's state changes keep them; off gives the game's back", function()
	start()
	local f = real(ChatFrame1)
	local bar = f.ScrollBar
	eq(bar.Track.Middle.alpha == 0 and bar.Track.Thumb.Begin.alpha == 0, true, "the game's track and thumb hidden")
	eq(bar.Back.Texture.alpha, 0, "the game's arrow hidden")
	local bottom = f.ScrollToBottomButton:GetNormalTexture()
	eq(bottom.desaturated, true, "the jump-to-bottom button in HaploBox's colour")
	local function hook(b, script) for _, fn in ipairs(b.hooks[script]) do fn(b) end end
	local own = HB.Test.ChatScroll(ChatFrame1)
	local up = own.arrows.Back
	eq(own.overlay.mouse, false, "HaploBox's arrows leave the clicks to the game's buttons")
	eq(up.desaturated, true, "HaploBox's arrow")
	-- the game disables the up arrow at the top and enables it again
	bar.Back.disabled = true
	hook(bar.Back, "OnDisable")
	eq(up.alpha, 0.35, "dimmed while the game's arrow is disabled")
	bar.Back.disabled = nil
	hook(bar.Back, "OnEnable")
	eq(up.alpha, 1, "back when enabled")
	eq(bar.Back.Texture.alpha, 0, "a state change does not bring the game's arrow back")
	bar.Back.mouseOver = true
	hook(bar.Back, "OnEnter")
	eq(up.vertex[1] == select(1, HB.Style.Color("accent")), true, "hover: the accent colour")
	bar.Back.mouseOver = nil
	HB.SetOption("chatSkin", false)
	eq(bar.Track.Middle.alpha == 1 and bar.Back.Texture.alpha == 1, true, "switched off: the game's scroll bar back")
	eq(bottom.desaturated, false, "and its jump-to-bottom colours")
	bar.Back.disabled = true
	hook(bar.Back, "OnDisable")
	eq(bar.Back.Texture.alpha, 1, "a later state change leaves the game's look alone")
end)

test("the copy button sits inside the window, clear of the scroll bar and the tab strip", function()
	start()
	local _, copy = HB.Test.ChatOwn(ChatFrame1)
	local p = copy.point
	eq(p[1] .. " " .. p[3], "TOPRIGHT TOPRIGHT", "the window's top-right corner")
	eq(p[2], ChatFrame1, "inside the window, under the tabs")
	eq(p[4] <= -5 and p[5] <= 0, true, "left of the up arrow's half that reaches into the window")
end)

test("the copy window drags by itself, keeps the place, and closes with Esc", function()
	start()
	HB.Test.ChatOpenCopy(ChatFrame1)
	eq(HB.Test.ChatCopy().strata, "HIGH", "on the layer every HaploBox window opens on")
	eq(HB.Test.ChatCopy().search.point[2], 8, "the windows' edge space")
	checkWindowDrag(HB.Test.ChatCopy(), "chatCopyPos")
end)

test("the copy window shown with no source yet (unlock mode) shows no lines and no error", function()
	start()
	local w = HB.Test.ChatCopy()
	eq(w.source, nil, "nothing opened it")
	w.search.scripts.OnTextChanged(w.search)
	eq(w.text:GetText(), "", "no lines")
end)

test("tab names in HaploBox's colours: selected white with an accent line, the rest dim, a whisper tab its own; the game's back once", function()
	local calls = 0
	-- the game's: the selected art shown or hidden, the name in gold or the tab's own colour
	FCFTab_UpdateColors = function(tab, selected)
		calls = calls + 1
		if selected then tab.ActiveMiddle:Show() else tab.ActiveMiddle:Hide() end
		local c = tab.selectedColorTable or { r = 1, g = 0.82, b = 0 }
		tab.Text:SetTextColor(c.r, c.g, c.b)
	end
	start({ chatSkin = false })
	local one, two = real(ChatFrame1Tab), real(ChatFrame2Tab)
	one.ActiveMiddle:Show()
	two.ActiveMiddle:Hide()
	HB.SetOption("chatSkin", true)
	local white, dim = { HB.Style.Color("text") }, { HB.Style.Color("textDim") }
	local function line(tab) return HB.Test.ChatTabLine(tab == one and ChatFrame1Tab or ChatFrame2Tab) end
	eq(one.Text.textColor[1] .. one.Text.textColor[3], white[1] .. white[3], "the selected tab's name white")
	eq(two.Text.textColor[2], dim[2], "the other dim")
	eq(line(one):IsShown(), true, "an accent line under the selected tab")
	eq(line(one).color[1], (HB.Style.Color("accent")), "in the accent colour")
	eq(line(two):IsShown(), false, "none under the other")
	-- the player picks the second tab: the game recolours both, HaploBox after it
	FCFTab_UpdateColors(ChatFrame1Tab, false)
	FCFTab_UpdateColors(ChatFrame2Tab, true)
	eq(two.Text.textColor[1], white[1], "the new selection white")
	eq(one.Text.textColor[2], dim[2], "the old one dim")
	eq(line(two):IsShown() and not line(one):IsShown(), true, "the line moved")
	-- a whisper tab's own colour stays
	two.selectedColorTable = { r = 1, g = 0.5, b = 1 }
	FCFTab_UpdateColors(ChatFrame2Tab, true)
	eq(two.Text.textColor[2], 0.5, "a whisper tab keeps its colour")
	calls = 0
	HB.SetOption("chatSkin", false)
	eq(calls, 2, "switched off: the game's colours back, once per tab")
	eq(one.Text.textColor[2], 0.82, "the game's gold back")
	eq(line(two):IsShown(), false, "the line gone")
	HB.Test.UpdateChat()
	eq(calls, 2, "a later refresh does not put them back again")
	FCFTab_UpdateColors(ChatFrame1Tab, true)
	eq(one.Text.textColor[2], 0.82, "while off, the game's colours stand")
	FCFTab_UpdateColors = nil
end)
