-- Own windows: books, letters and plaques, and the event takeover of the game's ItemTextFrame.

local EVENTS = { "ITEM_TEXT_BEGIN", "ITEM_TEXT_TRANSLATION", "ITEM_TEXT_READY", "ITEM_TEXT_CLOSED" }

-- the game's item text window counting the events it is given; W.book: the open text
-- { title, material, pages = { text, ... }, creator }, W.page its page
local function bookGame(o)
	o = o or {}
	W.calls, W.gameEvents = {}, {}
	W.book = { title = o.title or "A letter", material = o.material, pages = o.pages or { "Dear friend," }, creator = o.creator }
	W.page = 1
	local function log(s) W.calls[#W.calls + 1] = s end
	ItemTextFrame = CreateFrame("Frame", "ItemTextFrame")
	for _, e in ipairs(EVENTS) do ItemTextFrame:RegisterEvent(e) end
	ItemTextFrame:SetScript("OnEvent", function(_, e) W.gameEvents[#W.gameEvents + 1] = "ItemTextFrame:" .. e end)
	ItemTextFrame:Hide()
	ItemTextGetItem = function() return W.book.title end
	ItemTextGetMaterial = function() return W.book.material end
	ItemTextGetText = function() return W.book.pages[W.page] end
	ItemTextGetCreator = function() return W.book.creator end
	ItemTextGetPage = function() return W.page end
	ItemTextHasNextPage = function() return W.page < #W.book.pages end
	ItemTextNextPage = function() log("next") W.page = W.page + 1 fire("ITEM_TEXT_READY") end
	ItemTextPrevPage = function() log("prev") W.page = W.page - 1 fire("ITEM_TEXT_READY") end
	CloseItemText = function()
		log("close")
		if W.closeFires then fire("ITEM_TEXT_CLOSED") end   -- the client answers at once
	end
	QuestFont, Fancy48Font, Game20Font, Fancy32Font = "QuestFont", "Fancy48Font", "Game20Font", "Fancy32Font"
	ITEM_TEXT_FONTS = {
		ParchmentLarge = { P = QuestFont, H1 = Fancy48Font, H2 = Game20Font, H3 = Fancy32Font },
		default = { P = QuestFont, H1 = QuestFont, H2 = QuestFont, H3 = QuestFont },
	}
	GetMaterialTextColors = function(material)
		if material == "Stone" then return { 1, 1, 1 }, { 1, 0.8, 0 } end
		return { 0.2, 0.1, 0 }, { 0, 0, 0 }
	end
	ITEM_TEXT_FROM, PREV, NEXT = "From:", "Prev", "Next"
	SOUNDKIT.IG_MAINMENU_OPEN, SOUNDKIT.IG_MAINMENU_CLOSE, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = 11, 12, 13
	W.sounds = {}
	PlaySound = function(s) W.sounds[#W.sounds + 1] = s end
end

local function start(o, db)
	bookGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owItemText == nil then db.owItemText = true end
	login(db)
	advance(0.1)
end

local function ours() return HB.Test.OwnWindow("itemtext") end
local function ui() return HB.Test.ItemText() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function gameGot() return table.concat(W.gameEvents, "|") end
local function open()
	fire("ITEM_TEXT_BEGIN")
	fire("ITEM_TEXT_READY")
end

test("item text: off (the default): the game's window keeps its events", function()
	bookGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	open()
	eq(gameGot(), "ItemTextFrame:ITEM_TEXT_BEGIN|ItemTextFrame:ITEM_TEXT_READY", "the game's window")
	eq(shown(ours()), false, "not ours")
end)

test("item text: on, ours shows the text with its title; the game's window hears nothing", function()
	start({ title = "Old letter", creator = "Elya" })
	open()
	eq(gameGot(), "", "the game's window hears nothing")
	eq(shown(ours()), true, "ours")
	eq(ours().title:GetText(), "Old letter", "the title")
	eq(ui().html.text, "Dear friend,\n\nFrom:\nElya\n", "the text with who wrote it")
	eq(shown(ui().pageText), false, "no page number for one page")
	eq(shown(ui().prev) or shown(ui().next), false, "no page buttons")
	eq(W.sounds[1], SOUNDKIT.IG_MAINMENU_OPEN, "the game's opening sound")
end)

test("item text: the material's fonts, and light colours as the game's light-text choice", function()
	start({ material = "ParchmentLarge" })
	open()
	local h = ui().html
	eq(h.tagFont.H1, "Fancy48Font", "the large parchment's heading font")
	eq(h.tagColor.P[1], 1, "light text")
	eq(h.tagColor.H1[2], 0.8, "its headings in the title colour")
	eq(ours():GetWidth(), 520, "the large size")
	fire("ITEM_TEXT_CLOSED")
	W.book.material = nil
	open()
	eq(h.tagFont.H1, "QuestFont", "a plain parchment: one font")
	eq(h.tagColor.H1[2], 1, "headings as the text")
	eq(ours():GetWidth(), 338, "the plain size")
end)

test("item text: pages forward and back, each from its top, with the page number", function()
	start({ pages = { "one", "two", "three" } })
	open()
	eq(ui().pageText.text, 1, "page 1")
	eq(shown(ui().prev), false, "no previous on the first")
	ui().scroll:SetVerticalScroll(90)
	ui().next.scripts.OnClick(ui().next)
	eq(ui().html.text, "two", "the next page")
	eq(ui().scroll:GetVerticalScroll(), 0, "from its top")
	eq(shown(ui().prev) and shown(ui().next), true, "both buttons in the middle")
	ui().next.scripts.OnClick(ui().next)
	eq(shown(ui().next), false, "no next on the last")
	ui().prev.scripts.OnClick(ui().prev)
	eq(ui().pageText.text, 2, "back to page 2")
	eq(calls(), "next|next|prev", "the game's page turns")
end)

test("item text: a new book while ours shows hides the old page until its text comes", function()
	start({ pages = { "one", "two" } })
	open()
	eq(shown(ui().next), true, "the two-page book's Next")
	W.book = { title = "Plaque", pages = { "Here lies" } }
	W.page = 1
	fire("ITEM_TEXT_BEGIN")
	eq(ours().title:GetText(), "Plaque", "the new title")
	eq(shown(ours()), true, "ours stays open")
	eq(shown(ui().html), false, "the old text hidden")
	eq(shown(ui().next) or shown(ui().pageText), false, "and the old pager")
	eq(calls(), "", "nothing closed")
	advance(1)
	fire("ITEM_TEXT_READY")
	eq(shown(ui().html), true, "the new text")
	eq(ui().html.text, "Here lies", "its text")
	eq(shown(ui().next), false, "one page")
end)

test("item text: the translation bar fills, then the text replaces it", function()
	start()
	fire("ITEM_TEXT_BEGIN")
	fire("ITEM_TEXT_TRANSLATION", 3)
	eq(shown(ours()), true, "ours shows while it translates")
	eq(shown(ui().bar), true, "the bar")
	eq(ui().bar.max, 3, "over the translation time")
	ours().scripts.OnUpdate(ours(), 1.5)
	eq(ui().bar.value, 1.5, "filling")
	fire("ITEM_TEXT_READY")
	eq(shown(ui().bar), false, "the bar goes")
	eq(ui().html.text, "Dear friend,", "the text")
end)

test("item text: closing ours closes the book once; the game's close closes ours without it", function()
	start()
	open()
	ours():Hide()
	eq(calls(), "close", "closed once")
	eq(W.sounds[#W.sounds], SOUNDKIT.IG_MAINMENU_CLOSE, "the game's closing sound")
	W.calls = {}
	fire("ITEM_TEXT_CLOSED")
	eq(calls(), "", "nothing more")
	open()
	fire("ITEM_TEXT_CLOSED")
	eq(shown(ours()), false, "the game closed it: ours closes")
	eq(calls(), "", "without closing it again")
end)

test("item text: switched on while the game's book is open, after it closes; off at once", function()
	bookGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	open()
	ItemTextFrame:Show()
	HB.SetOption("owItemText", true)
	W.gameEvents = {}
	fire("ITEM_TEXT_CLOSED")
	eq(gameGot(), "ItemTextFrame:ITEM_TEXT_CLOSED", "the game's book hears its end")
	ItemTextFrame:Hide()
	advance(0.1)
	W.gameEvents = {}
	open()
	eq(gameGot(), "", "then ours takes the route")
	eq(shown(ours()), true, "ours")
	HB.SetOption("owItemText", false)
	eq(shown(ours()), false, "switched off: ours closes")
	eq(calls(), "close", "closing the book")
	open()
	eq(gameGot(), "ItemTextFrame:ITEM_TEXT_BEGIN|ItemTextFrame:ITEM_TEXT_READY", "the game's route is back at once")
end)

test("item text: switched on between the game's begin and its text: that book stays the game's", function()
	bookGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	fire("ITEM_TEXT_BEGIN")
	HB.SetOption("owItemText", true)
	W.gameEvents = {}
	fire("ITEM_TEXT_TRANSLATION", 2)
	fire("ITEM_TEXT_READY")
	eq(gameGot(), "ItemTextFrame:ITEM_TEXT_TRANSLATION|ItemTextFrame:ITEM_TEXT_READY", "the game's window gets the rest")
	eq(shown(ours()), false, "ours stays hidden")
	fire("ITEM_TEXT_CLOSED")
	advance(0.1)
	W.gameEvents = {}
	open()
	eq(gameGot(), "", "the next book is ours")
	eq(shown(ours()), true, "ours")
end)

test("item text: switched off between our begin and its text: the book closes once, the next is the game's", function()
	start()
	W.closeFires = true
	fire("ITEM_TEXT_BEGIN")
	W.gameEvents = {}
	HB.SetOption("owItemText", false)
	eq(calls(), "close", "the half-open book closes once")
	eq(gameGot(), "", "the game's window gets no part of it")
	eq(shown(ours()), false, "ours never showed")
	open()
	eq(gameGot(), "ItemTextFrame:ITEM_TEXT_BEGIN|ItemTextFrame:ITEM_TEXT_READY", "the next book is the game's")
	eq(calls(), "close", "and nothing closed it")
end)
