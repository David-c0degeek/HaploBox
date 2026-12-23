-- Chat: the game's chat windows in the HaploBox look, and tools for them. The game's
-- frames keep doing the work (every channel, whisper, link, filter and its settings
-- window); HaploBox only changes how they look and a few of their settings. It writes no
-- field and sets no script on the game's chat frames, tabs or edit boxes (a typed
-- secure command such as /target runs from the edit box and must stay untainted): only
-- widget methods, post-hooks and HaploBox's own frames.
--   * Look: a HaploBox background behind each window and its edit box, the game's
--     textures hidden, the chat buttons put away.
--   * Tools: no fade, whispers and channels not sticky, arrow keys without Alt, the edit
--     box on top, a copy window with search, and the main window's lines kept across a
--     /reload.
-- Each has its own switch; new and reused whisper windows get the same.
local HB = HaploBox
local S = HB.Style
local secret = HB.secret

local M = HB.NewModule("chat", {
	title = "Chat",
	help = "The game's chat windows in the HaploBox look, with no fade, a copy window and more.",
	default = false,
	defaults = { chatSkin = true, chatAlpha = "100", chatButtons = true, chatNoFade = true, chatNoSticky = true,
		chatArrows = true, chatEditTop = false, chatCopy = true, chatHistory = true },
	options = {
		chat = {
			{ "chatSkin", "toggle", "HaploBox look for the chat windows", help = "A HaploBox background behind each chat window, its tabs and its edit box in place of the game's." },
			{ "chatAlpha", "cycle", "Chat background opacity (%)", choices = { "100", "85", "70", "55", "40" },
				help = "How solid the HaploBox chat background is; lower lets more of the world through. The edge line stays." },
			{ "chatButtons", "toggle", "Hide the chat buttons", help = "The chat menu, voice, social and minimize buttons beside the chat. The chat menu is still on a right click of a tab." },
			{ "chatNoFade", "toggle", "Chat never fades", help = "Lines stay in the window instead of fading out after a while." },
			{ "chatNoSticky", "toggle", "Channels not sticky", help = "Opening the chat box starts in say (or the last party, raid or guild chat) instead of the last channel. Whispers stay sticky: Enter answers the same player again." },
			{ "chatArrows", "toggle", "Arrow keys move in the chat box", help = "Left and right move the cursor without holding Alt; up and down still go through what you typed before." },
			{ "chatEditTop", "toggle", "Chat box above the chat window", help = "The box you type in sits above the tabs instead of under the window." },
			{ "chatCopy", "toggle", "Copy button on the chat windows", help = "Opens the window's lines as text you can search, select and copy." },
			{ "chatHistory", "toggle", "Keep the chat across /reload", help = "The main chat window's last 256 lines come back after a /reload (hidden names and Battle.net names are left out)." },
		},
	},
})

local KEEP = 256
local SEPARATOR = "|cff999999-- chat from before the /reload --|r"
local STICKY = { "CHANNEL" }   -- the only sticky value that is safe to change; whispers stay sticky
local BUTTONS = { "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton" }  -- blizzard: chat-frames
local TAB_TEXTURES = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
	"HighlightLeft", "HighlightMiddle", "HighlightRight" }
local EDIT_TEXTURES = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }

local skins = {}       -- chat frame -> HaploBox's backgrounds for it (window, edit box)
local copies = {}      -- chat frame -> its copy button
local hooked = {}      -- chat frames whose OnShow is post-hooked
local fading = {}      -- chat frame -> the game's fading before HaploBox changed it
local arrows = {}      -- edit box -> the game's Alt-arrow mode before HaploBox changed it
local sticky = {}      -- chat type -> the game's sticky value
local tabFonts = {}    -- tab text -> the game's font object before HaploBox's font
local tabLines = {}    -- tab -> HaploBox's accent line under it while it is the selected one
local tabPainted = {}  -- tab -> true while its text has HaploBox's colours
local tabsHooked
local copyWindow

-- blizzard: chat-frames
local function eachFrame(fn)
	for _, name in ipairs(CHAT_FRAMES or {}) do
		local f = _G[name]
		if f then fn(f, name) end
	end
end

-- ---------------------------------------------------------------- look
-- blizzard: chat-frames
local function region(name) return name and _G[name] end

-- The game's scroll bar (MinimalScrollBar) and its jump-to-bottom button in HaploBox's
-- colours, by widget methods only. The game's own state code sets the arrows' atlas and
-- desaturation on enable, hover and press, so the stepper arrows are hidden (alpha,
-- which it never sets) and drawn again on a frame of HaploBox's owned by the scroll bar,
-- out of the steppers' reach; they take no mouse, so the game's buttons keep the clicks.
local STEPPERS = { Back = "minimal-scrollbar-arrow-top", Forward = "minimal-scrollbar-arrow-bottom" }
local BOTTOM_TEXTURES = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }
local scrolls = {}     -- scroll bar -> HaploBox's overlay, track and thumb fills, arrows
local hookedSteppers = {}

local function tint(t, token) t:SetVertexColor(S.Color(token)) end

local function paintArrow(stepper, arrow)
	if not arrow then return end
	arrow:SetAlpha(stepper:IsEnabled() and 1 or 0.35)
	tint(arrow, stepper:IsMouseOver() and "accent" or "textDim")
end

local function bottomButton(b, on)
	if not b then return end
	local textures = {}
	for _, getter in ipairs(BOTTOM_TEXTURES) do
		local t = b[getter] and b[getter](b)
		if t then textures[#textures + 1] = t end
	end
	if b.Flash then textures[#textures + 1] = b.Flash end
	for _, t in ipairs(textures) do
		t:SetDesaturated(on)
		if on then tint(t, t == b.Flash and "accent" or "textDim") else t:SetVertexColor(1, 1, 1) end
	end
end

local function scrollLook(f, on)
	local bar = f.ScrollBar
	if not (bar and bar.Track and bar.Track.Thumb) then return end
	local own = scrolls[bar]
	if not on and not own then return end
	if not own then
		own = { arrows = {} }
		own.overlay = CreateFrame("Frame", nil, bar)
		own.overlay:SetAllPoints()
		own.overlay:SetFrameLevel((bar:GetFrameLevel() or 1) + 5)
		own.overlay:EnableMouse(false)
		own.track = bar.Track:CreateTexture(nil, "BACKGROUND")
		own.track:SetPoint("TOP")
		own.track:SetPoint("BOTTOM")
		own.track:SetWidth(4)
		own.thumb = bar.Track.Thumb:CreateTexture(nil, "OVERLAY")
		own.thumb:SetPoint("TOP")
		own.thumb:SetPoint("BOTTOM")
		own.thumb:SetWidth(4)
		for key, atlas in pairs(STEPPERS) do
			local stepper = bar[key]
			if stepper then
				local arrow = own.overlay:CreateTexture(nil, "OVERLAY")
				arrow:SetAtlas(atlas, true)
				arrow:SetPoint("CENTER", stepper, "CENTER")
				arrow:SetDesaturated(true)
				own.arrows[key] = arrow
			end
		end
		scrolls[bar] = own
	end
	own.overlay:SetShown(on)
	own.track:SetShown(on)
	own.thumb:SetShown(on)
	own.track:SetColorTexture(S.Color("rowBg"))
	own.thumb:SetColorTexture(S.Color("accent"))
	for _, part in ipairs({ bar.Track, bar.Track.Thumb }) do
		for _, key in ipairs({ "Begin", "Middle", "End" }) do
			if part[key] then part[key]:SetAlpha(on and 0 or 1) end
		end
	end
	for key in pairs(STEPPERS) do
		local stepper = bar[key]
		if stepper then
			if stepper.Texture then stepper.Texture:SetAlpha(on and 0 or 1) end
			if not hookedSteppers[stepper] then
				hookedSteppers[stepper] = true
				for _, script in ipairs({ "OnEnter", "OnLeave", "OnEnable", "OnDisable" }) do
					stepper:HookScript(script, function(self) paintArrow(self, own.arrows[key]) end)
				end
			end
			paintArrow(stepper, own.arrows[key])
		end
	end
	bottomButton(f.ScrollToBottomButton, on)
end

-- a tab's text in HaploBox's colours (the selected one white, the rest dim; a tab with a
-- colour of its own, a whisper's, keeps it) and an accent line under the selected one
local function tabLook(tab, selected)
	local line = tabLines[tab]
	if not line then
		line = tab:CreateTexture(nil, "ARTWORK")
		line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 2, 0)
		line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -2, 0)
		line:SetHeight(S.Thick(tab, 2))
		tabLines[tab] = line
	end
	line:SetColorTexture(S.Color("accent"))
	line:SetShown(selected)
	local text = tab.Text
	if text and not tab.selectedColorTable then text:SetTextColor(S.Color(selected and "text" or "textDim")) end
	tabPainted[tab] = true
end

-- the game sets a tab's colours and shows its selected art when the selection changes
-- blizzard: chat-frames
local function hookTabs()
	if tabsHooked or type(FCFTab_UpdateColors) ~= "function" then return end
	tabsHooked = true
	hooksecurefunc("FCFTab_UpdateColors", function(tab, selected)
		if tabPainted[tab] then tabLook(tab, selected == true) end
	end)
end

local function look(f, name, on)
	local own = skins[f]
	if not on and not own then return end   -- never skinned: the game's look untouched
	if not own then
		own = {}
		own.bg = CreateFrame("Frame", nil, f)
		-- over the game's own background (hidden below): it covers the scroll bar too, and
		-- the game docks the tabs on its top
		local area = f.Background or f
		own.bg:SetPoint("TOPLEFT", area, "TOPLEFT")
		own.bg:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT")
		own.bg:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
		S.Border(own.bg, "bg", "border")
		local eb = f.editBox
		if eb then
			own.edit = CreateFrame("Frame", nil, eb)
			-- as wide as the window's box, so the two line up
			own.edit:SetPoint("TOP", eb, "TOP", 0, -6)
			own.edit:SetPoint("BOTTOM", eb, "BOTTOM", 0, 6)
			own.edit:SetPoint("LEFT", area, "LEFT")
			own.edit:SetPoint("RIGHT", area, "RIGHT")
			own.edit:SetFrameLevel(math.max(0, (eb:GetFrameLevel() or 1) - 1))
			S.Border(own.edit, "control", "divider")
		end
		skins[f] = own
	end
	own.bg:SetShown(on)
	if own.edit then own.edit:SetShown(on) end
	-- the fill only: the edge lines stay solid
	local alpha = (tonumber(HB.db.chatAlpha) or 100) / 100
	own.bg.hbBorder.bg:SetAlpha(alpha)
	if own.edit then own.edit.hbBorder.bg:SetAlpha(alpha) end
	-- a hidden texture is left alone by the game's fades; the alpha ones the game only shows and hides
	for _, suffix in ipairs(CHAT_FRAME_TEXTURES or {}) do
		local t = region(name .. suffix)
		if t then t:SetShown(not on) end
	end
	local tab = region(name .. "Tab")
	if tab then
		for _, key in ipairs(TAB_TEXTURES) do
			local t = tab[key]
			if t then t:SetAlpha(on and 0 or 1) end
		end
		if on then
			hookTabs()
			tabLook(tab, tab.ActiveMiddle ~= nil and tab.ActiveMiddle:IsShown() == true)
		elseif tabPainted[tab] then
			-- the game's colours back, once
			tabPainted[tab] = nil
			tabLines[tab]:Hide()
			if type(FCFTab_UpdateColors) == "function" then
				FCFTab_UpdateColors(tab, tab.ActiveMiddle ~= nil and tab.ActiveMiddle:IsShown() == true)  -- blizzard: chat-frames
			end
		end
		local text = tab.Text
		if text and on then
			if tabFonts[text] == nil then tabFonts[text] = text.GetFontObject and text:GetFontObject() or false end
			S.SetFont(text, 11, "OUTLINE")
		elseif text and tabFonts[text] ~= nil then
			local object = tabFonts[text]
			if object and object.GetName and object:GetName() then S.UseFontObject(text, object:GetName()) end
			tabFonts[text] = nil
		end
	end
	for _, suffix in ipairs(EDIT_TEXTURES) do
		local t = region(name .. "EditBox" .. suffix)
		if t then t:SetAlpha(on and 0 or 1) end
	end
	scrollLook(f, on)
end

-- parked once per switch-on: a parent another UI gives it later stands across refreshes
-- blizzard: chat-frames
local function putAway(b, on)
	if not b or (on and HB.Kit.IsParked(b)) then return end
	HB.Kit.ParkBlizzard(b, function() return HB.db.chatButtons == true end)
end

-- ---------------------------------------------------------------- tools
local function placeEditBox(f)
	local eb = f.editBox
	if not eb then return end
	eb:ClearAllPoints()
	if HB.db.chatEditTop then
		eb:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -5, 24)
	else
		eb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -5, -2)   -- the game's own place
	end
	if f.ScrollBar then eb:SetPoint("RIGHT", f.ScrollBar, "RIGHT", 8, 0) end
end

local function tools(f)
	if HB.db.chatNoFade then
		if fading[f] == nil and f.GetFading then fading[f] = f:GetFading() and true or false end
		f:SetFading(false)
	elseif fading[f] ~= nil then
		f:SetFading(fading[f])
		fading[f] = nil
	end
	local eb = f.editBox
	if eb and eb.SetAltArrowKeyMode then
		if HB.db.chatArrows then
			if arrows[eb] == nil then
				local mode = true
				if eb.GetAltArrowKeyMode then mode = eb:GetAltArrowKeyMode() == true end
				arrows[eb] = mode
			end
			eb:SetAltArrowKeyMode(false)
		elseif arrows[eb] ~= nil then
			eb:SetAltArrowKeyMode(arrows[eb])
			arrows[eb] = nil
		end
	end
	placeEditBox(f)
end

-- the game's own chat type settings, put back as they were when switched off
-- blizzard: chat-frames
local function stickyTypes()
	if not ChatTypeInfo then return end
	for _, t in ipairs(STICKY) do
		local info = ChatTypeInfo[t]
		if info then
			if HB.db.chatNoSticky then
				if sticky[t] == nil then sticky[t] = info.sticky or false end
				info.sticky = 0
			elseif sticky[t] ~= nil then
				info.sticky = sticky[t] or nil
				sticky[t] = nil
			end
		end
	end
end

-- ---------------------------------------------------------------- copy
-- a line as plain text: no colours, icons or link codes, the link's own text kept
local function plain(text)
	return (text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
		:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|K.-|k", "?"))
end

-- the window's readable lines, oldest first; a hidden (secret) line is left out
local function readLines(f)
	local out = {}
	local ok, n = pcall(f.GetNumMessages, f)
	if not ok or secret(n) or type(n) ~= "number" then return out end
	for i = 1, n do
		local got, text, r, g, b = pcall(f.GetMessageInfo, f, i)
		if got and type(text) == "string" and not secret(text) then
			out[#out + 1] = { text = text, r = not secret(r) and r or nil, g = not secret(g) and g or nil, b = not secret(b) and b or nil }
		end
	end
	return out
end

local function fillCopy()
	local w = copyWindow
	local find = (w.search:GetText() or ""):lower()
	local shown = {}
	for _, l in ipairs(w.source and readLines(w.source) or {}) do   -- unlock mode shows it with none
		local text = plain(l.text)
		if find == "" or text:lower():find(find, 1, true) then shown[#shown + 1] = text end
	end
	w.text:SetText(table.concat(shown, "\n"))
end

local function buildCopy()
	local INSET = HB.Style.INSET
	local w = HB.Unlock.Window("HaploBoxChatCopy", { id = "chatcopy", title = "Copy chat",
		posKey = "chatCopyPos", defaultPoint = { "CENTER", 0, 0 } })
	w:SetSize(560, 420)
	w.search = HB.UI.Input(w, 240, "search")
	w.search:SetPoint("TOPLEFT", INSET, -40)
	w.search:SetSize(240, 22)
	w.search:SetScript("OnTextChanged", fillCopy)
	w.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local area = HB.UI.ScrollArea(w)
	area:SetPoint("TOPLEFT", INSET, -72)
	area:SetPoint("BOTTOMRIGHT", -INSET - 10, INSET)   -- clear of its scroll bar
	w.text = CreateFrame("EditBox", nil, area)
	w.text:SetMultiLine(true)
	w.text:SetAutoFocus(false)
	w.text:SetFontObject("HaploBoxGameFontHighlight")
	w.text:SetWidth(522)
	w.text:SetScript("OnEscapePressed", function() w:Hide() end)
	area:SetScrollChild(w.text)
	w:SetToplevel(true)
	copyWindow = w
end

local function openCopy(f)
	copyWindow.source = f
	copyWindow.search:SetText("")
	fillCopy()
	copyWindow:Show()
end

local function copyButton(f, on)
	if on and not copies[f] then
		local b = CreateFrame("Button", nil, f)
		b:SetSize(18, 18)
		-- in the window's top-right corner, left of the scroll bar's up arrow (17 wide on
		-- the 8 wide bar) and below the tab strip, whose right end holds the tab overflow
		b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, 0)
		b:SetAlpha(0.4)
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetAtlas("communities-icon-notification")
		b:SetScript("OnEnter", function(self)
			self:SetAlpha(1)
			GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
			GameTooltip:SetText("Copy chat")
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function(self)
			self:SetAlpha(0.4)
			GameTooltip:Hide()
		end)
		b:SetScript("OnClick", function() openCopy(f) end)
		copies[f] = b
	end
	if copies[f] then copies[f]:SetShown(on) end
end

-- ---------------------------------------------------------------- history
local function saveHistory()
	if not HB.db.chatHistory or not ChatFrame1 then return end
	local lines = readLines(ChatFrame1)
	local keep = {}
	for i = math.max(1, #lines - KEEP + 1), #lines do
		local l = lines[i]
		if not l.text:find("|K", 1, true) and l.text ~= SEPARATOR then keep[#keep + 1] = { l.text, l.r, l.g, l.b } end
	end
	HaploBoxCharDB.chatHistory = keep
end

local function restoreHistory(isReload)
	local saved = HaploBoxCharDB.chatHistory
	HaploBoxCharDB.chatHistory = nil
	if not (isReload and HB.db.chatHistory and type(saved) == "table" and #saved > 0 and ChatFrame1) then return end
	for _, l in ipairs(saved) do
		if type(l[1]) == "string" then ChatFrame1:AddMessage(l[1], l[2], l[3], l[4]) end
	end
	ChatFrame1:AddMessage(SEPARATOR)
end

-- ---------------------------------------------------------------- applying
local function apply(f, name)
	look(f, name, HB.db.chatSkin == true)
	copyButton(f, HB.db.chatCopy == true)
	tools(f)
	putAway(f.buttonFrame, HB.db.chatButtons == true)
	if not hooked[f] then
		hooked[f] = true
		-- a reused whisper window gets the game's settings copied again before it shows
		f:HookScript("OnShow", function(self) apply(self, name) end)
	end
end

local function applyAll()
	eachFrame(apply)
	for _, b in ipairs(BUTTONS) do putAway(_G[b], HB.db.chatButtons == true) end  -- blizzard: chat-frames
	stickyTypes()
end

function HB.Test.ChatCopy() return copyWindow end
function HB.Test.ChatOwn(f) return skins[f], copies[f] end
function HB.Test.ChatScroll(f) return scrolls[f.ScrollBar] end
function HB.Test.ChatTabLine(tab) return tabLines[tab] end
function HB.Test.ChatOpenCopy(f) openCopy(f) end

function M:OnEnable()
	buildCopy()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^chat") and not switching then applyAll() end
	end)
	self:RegisterCallback("StyleChanged", applyAll)
	self:RegisterEvent("UPDATE_CHAT_WINDOWS", applyAll)
	self:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS", applyAll)
	-- the saved lines are taken on the first loading screen, so later ones find none
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isReload) restoreHistory(isReload == true) end)
	self:RegisterEvent("PLAYER_LOGOUT", saveHistory)
	HB.Test.UpdateChat = applyAll
	self:RegisterCallback("ProfileChanged", function()
		HB.Unlock.PlaceWindow(copyWindow)
		applyAll()
	end)
	self:RegisterSlash("copy", function() openCopy(SELECTED_CHAT_FRAME or ChatFrame1) end, "- copy the chat window's lines")
	applyAll()
end
