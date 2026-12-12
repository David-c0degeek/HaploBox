-- HaploBox pages on the spellbook: a tab beside the book opens a page of ours over the
-- book's spell pages. Nothing of the book is changed: each page is a frame of ours on
-- top. One page shows at a time, and every page closes when the book hides or the
-- player picks one of the book's own tabs, pages with the controller or searches.
-- The book is HaploBox's own spellbook while it is in use (HB.OwnSpellbook), else the
-- game's; a page on ours takes its rows (no spell casts under it), and opens out of combat.
local HB = HaploBox
local S = HB.Style

local PB = {}
HB.SpellbookPages = PB

local PAD = 12
local LEVEL = 500   -- the pages' own frame level, above the book's pages (no game value read)
local TOP_GAP = 14  -- the book's category tabs reach a little into its spell pages: start under them
local YELLOW = { 1, 0.82, 0 }
local book
local pages = {}
local hooked, warned = false, false
local openTab   -- the book's category when a page opened

-- the book's category tab ID, nil when it cannot be read
local function activeTab()
	return HB.Readable(HB.Call(book.GetTab, book), "number")
end

local function closeAll()
	for _, p in pairs(pages) do
		if p.frame then p.frame:Hide() end
	end
end

local OWN = HB.OwnSpellbook
local function own() return OWN.InUse() end
-- the frame the pages sit on: our spellbook's window, or the game's book
local function host() if own() then return OWN.Window() end return book end

-- our book: its navigation and hiding close the pages; its showing puts the tabs beside it
OWN.OnNavigate(closeAll)
OWN.OnHide(closeAll)
OWN.OnShow(function() for _, p in ipairs(pages) do p.Attach() end end)

-- the book's own navigation and hiding close the pages; its refreshes (SetTab on the
-- book, no user flag) leave them open
-- blizzard: spellbook-tab-hooks
local function hookBook()
	if hooked then return end
	hooked = true
	if book.CategoryTabSystem then
		hooksecurefunc(book.CategoryTabSystem, "SetTab", function(_, _, isUserAction)
			if isUserAction then closeAll() end
		end)
	end
	if type(book.SelectNextTab) == "function" then hooksecurefunc(book, "SelectNextTab", closeAll) end
	if book.SearchBox then
		book.SearchBox:HookScript("OnTextChanged", function(_, userInput) if userInput then closeAll() end end)
	end
	book:HookScript("OnHide", closeAll)
	-- however a category was picked: another one closes the pages, the same one (the
	-- book refreshing its spells) does not
	if type(book.OnActiveCategoryChanged) == "function" then
		hooksecurefunc(book, "OnActiveCategoryChanged", function()
			local id = activeTab()
			if id and openTab and id ~= openTab then closeAll() end
		end)
	end
end

-- over the book's spell pages when that frame is plain, else over the book itself; false
-- when neither may be anchored to
local function place(frame)
	frame:ClearAllPoints()
	frame:SetParent(host())
	if own() then
		frame:SetPoint("TOPLEFT", OWN.Area(), "TOPLEFT")
		frame:SetPoint("BOTTOMRIGHT", OWN.Area(), "BOTTOMRIGHT")
		return true
	end
	local area = book.PagedSpellsFrame
	if type(area) == "table" and HB.WindowSkin.AnchorSafe(area) then
		frame:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -TOP_GAP)
		frame:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT")
	elseif HB.WindowSkin.AnchorSafe(book) then
		frame:SetPoint("TOPLEFT", book, "TOPLEFT", 16, -80)
		frame:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -16, 16)
	else
		return false
	end
	return true
end

-- beside the spells window, or the book; false when neither may be anchored to
local function placeTab(tab, offset)
	tab:ClearAllPoints()
	tab:SetParent(host())
	if own() then
		tab:SetPoint("LEFT", OWN.Window(), "TOPRIGHT", 0, offset)
		return true
	end
	if HB.WindowSkin.AnchorSafe(PlayerSpellsFrame) then
		tab:SetPoint("LEFT", PlayerSpellsFrame, "TOPRIGHT", 0, offset)
	elseif HB.WindowSkin.AnchorSafe(book) then
		tab:SetPoint("LEFT", book, "TOPRIGHT", 0, offset)
	else
		return false
	end
	return true
end

-- A page on the spellbook. spec: name (globals HaploBox<name>Tab and HaploBox<name>Page),
-- title, icon, tooltip, offset (the tab's height beside the book), shown() (whether the
-- tab is wanted), fill(page) once, draw(page) on each opening and Redraw. page.content
-- is the area under the title. Returns { Attach, Open, IsOpen, Toggle, Redraw }.
function PB.Add(spec)
	local p = {}
	pages[#pages + 1] = p

	local function build()
		local frame = CreateFrame("Frame", "HaploBox" .. spec.name .. "Page", host())
		frame:EnableMouse(true)
		frame:Hide()
		S.Border(frame, "bg", "border")
		frame.title = S.Text(frame, 14, YELLOW)
		frame.title:SetPoint("TOPLEFT", PAD, -PAD)
		frame.title:SetText(spec.title)
		frame.content = CreateFrame("Frame", nil, frame)
		frame.content:SetPoint("TOPLEFT", PAD, -PAD - 26)
		frame.content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		spec.fill(frame)
		-- a page on our book holds its rows until it closes
		frame:SetScript("OnHide", function()
			if p.held then p.held = false OWN.Hold("page", false) end
		end)
		p.frame = frame

		local tab = CreateFrame("Button", "HaploBox" .. spec.name .. "Tab", host())
		tab:SetSize(32, 32)
		tab:SetNormalTexture(spec.icon)
		tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local edge = tab:CreateTexture(nil, "BACKGROUND")
		edge:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
		edge:SetSize(64, 64)
		edge:SetPoint("TOPLEFT", -3, 11)
		tab:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(spec.tooltip)
			GameTooltip:Show()
		end)
		tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tab:SetScript("OnClick", function() p.Toggle() end)
		p.tab = tab
	end

	function p.Redraw()
		if p.frame and p.frame:IsShown() then spec.draw(p.frame) end
	end

	-- shows the page; false when it cannot sit on the book
	function p.Open()
		if own() and InCombatLockdown() then HB.print("HaploBox pages open on the spellbook out of combat") return false end
		if not place(p.frame) then
			if not warned then HB.print("HaploBox pages cannot open over the spellbook right now") end
			warned = true
			return false
		end
		closeAll()
		if own() then
			p.held = OWN.Hold("page", true)
		else
			openTab = activeTab()
		end
		p.frame:SetFrameLevel(LEVEL)
		p.frame:Show()
		spec.draw(p.frame)
		return true
	end

	function p.IsOpen() return p.frame ~= nil and p.frame:IsShown() end

	function p.Toggle()
		if p.frame:IsShown() then p.frame:Hide() else p.Open() end
	end

	-- The spellbook loads on demand: builds once it is there and the tab is wanted, and
	-- shows or hides the tab as shown() says.
	function p.Attach()
		book = book or (PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame)  -- blizzard: spellbook-frame
		if not host() then return false end
		if not p.tab and spec.shown() then build() end
		if book and p.tab then hookBook() end   -- only for a page that exists
		if not p.tab then return false end
		local on = spec.shown() and placeTab(p.tab, spec.offset) or false
		p.tab:SetShown(on)
		if not on then p.frame:Hide() end
		return on
	end

	return p
end

-- the book the pages sit on is open
function PB.BookVisible()
	if own() then return OWN.Visible() end
	local b = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame  -- blizzard: spellbook-frame
	return b ~= nil and b:IsVisible() and true or false
end
