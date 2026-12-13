-- Own windows: books, letters and plaques (item text) as HaploBox's window, in place of the game's
-- ItemTextFrame (Blizzard_UIPanels_Game's ItemTextFrame.lua and .xml). Opened from the game's item
-- text events (the "event" kind of OwnWindows); the text in the game's fonts for its material.
local HB = HaploBox
local OW = HB.OwnWindows

local SIZE = { default = { 338, 424 }, ParchmentLarge = { 520, 560 } }
local TOP, PAGER = -34, 30

local win, scroll, html, bar, pageText, prevButton, nextButton
local state = { material = "Parchment" }

-- the material's fonts (the game's ITEM_TEXT_FONTS) and its text colours, light on our dark
-- window as the game's own light-text choice (GetMaterialTextColors("Stone")); title colours for
-- the headings on the large parchment only, as the game's
-- blizzard: own-item-text
local function style()
	local fonts = ITEM_TEXT_FONTS[state.material] or ITEM_TEXT_FONTS.default
	for tag, font in pairs(fonts) do html:SetFontObject(tag, font) end
	local text, title = GetMaterialTextColors("Stone")
	local heading = state.material == "ParchmentLarge" and title or text
	html:SetTextColor("P", text[1], text[2], text[3])
	for _, tag in ipairs({ "H1", "H2", "H3" }) do html:SetTextColor(tag, heading[1], heading[2], heading[3]) end
end

-- nothing of a page shown: a new text on its way (ITEM_TEXT_BEGIN hides it all, as the game's)
local function clear()
	html:Hide()
	bar:Hide()
	prevButton:Hide()
	nextButton:Hide()
	pageText:Hide()
end

-- the page as ItemTextFrameMixin's ITEM_TEXT_READY paints it: its text, who wrote it, the pager;
-- or the translation bar
-- blizzard: own-item-text
local function paint()
	if not win then return end
	local size = SIZE[state.material] or SIZE.default
	win:SetSize(size[1], size[2])
	style()
	clear()
	if state.translating then
		bar:SetMinMaxValues(0, state.translating)
		bar:SetValue(state.elapsed or 0)
		bar:Show()
		return
	end
	if not state.ready then return end
	html:Show()
	local creator = ItemTextGetCreator()
	html:SetWidth(size[1] - 44)
	html:SetText(creator and (ItemTextGetText() .. "\n\n" .. ITEM_TEXT_FROM .. "\n" .. creator .. "\n") or ItemTextGetText())
	html:SetHeight(math.max(1, html:GetContentHeight()))
	local page, more = ItemTextGetPage(), ItemTextHasNextPage()
	pageText:SetText(page)
	pageText:SetShown(more or page > 1)
	prevButton:SetShown(page > 1)
	nextButton:SetShown(more)
	scroll:UpdateBar()
end

-- blizzard: own-item-text
local function turn(fn)
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	fn()
end

local function build(w)
	win = w
	scroll = HB.UI.ScrollArea(w)
	scroll:SetPoint("TOPLEFT", 12, TOP)
	scroll:SetPoint("BOTTOMRIGHT", -20, PAGER)
	html = CreateFrame("SimpleHTML", nil, scroll)
	scroll:SetScrollChild(html)
	bar = CreateFrame("StatusBar", nil, w)
	bar:SetSize(250, 16)
	bar:SetPoint("CENTER")
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetStatusBarColor(HB.Style.Color("accent"))
	HB.Style.Border(bar)
	bar:Hide()
	w:SetScript("OnUpdate", function(_, elapsed)
		if not state.translating then return end
		state.elapsed = (state.elapsed or 0) + elapsed
		bar:SetValue(state.elapsed)
	end)
	prevButton = HB.UI.Button(w, PREV, 80, 20)
	prevButton:SetPoint("BOTTOMLEFT", 12, 6)
	prevButton:SetScript("OnClick", function() turn(ItemTextPrevPage) end)
	nextButton = HB.UI.Button(w, NEXT, 80, 20)
	nextButton:SetPoint("BOTTOMRIGHT", -12, 6)
	nextButton:SetScript("OnClick", function() turn(ItemTextNextPage) end)
	pageText = HB.Style.Text(w, 12)
	pageText:SetPoint("BOTTOM", 0, 10)
	w:HookScript("OnShow", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPEN) end)
	w:HookScript("OnHide", function() PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE) end)
end

-- the game's item text events, as ItemTextFrameMixin:OnEvent answers them
-- blizzard: own-item-text
local function start(part)
	part:RegisterEvent("ITEM_TEXT_BEGIN", function()
		if not OW.Owns("itemtext") then return end
		state.title = ItemTextGetItem()
		state.material = ItemTextGetMaterial() or "Parchment"
		state.translating, state.ready = nil, false
		if win then
			win.title:SetText(state.title)
			clear()
		end
	end)
	part:RegisterEvent("ITEM_TEXT_TRANSLATION", function(seconds)
		if not OW.Owns("itemtext") then return end
		state.translating, state.elapsed = seconds, 0
		OW.OpenSession("itemtext")
	end)
	part:RegisterEvent("ITEM_TEXT_READY", function()
		if not OW.Owns("itemtext") then return end
		state.translating, state.ready = nil, true
		if scroll then scroll:SetVerticalScroll(0) end   -- each page from its top
		OW.OpenSession("itemtext")
	end)
	part:RegisterEvent("ITEM_TEXT_CLOSED", function() OW.EndSession("itemtext") end)
end

-- blizzard: own-item-text
OW.Register({
	id = "itemtext", kind = "event", settings = { "owItemText" }, title = "", name = "ItemText",
	posKey = "owItemTextPos", size = SIZE.default,
	routes = { { frame = "ItemTextFrame", events = { "ITEM_TEXT_BEGIN", "ITEM_TEXT_TRANSLATION", "ITEM_TEXT_READY", "ITEM_TEXT_CLOSED" } } },
	begins = { "ITEM_TEXT_BEGIN" },
	ends = { "ITEM_TEXT_CLOSED" },
	busy = function() return ItemTextFrame:IsShown() end,
	finish = function() CloseItemText() end,
	opened = function(w) w.title:SetText(state.title) end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.ItemText()
	return { html = html, bar = bar, pageText = pageText, prev = prevButton, next = nextButton, scroll = scroll, state = state }
end
