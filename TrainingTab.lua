-- The Training page on the spellbook: a tab beside the book opens HaploBox's list of
-- class spells and recipes to train (HB.Training) over the book's spell pages. Nothing of
-- the book is changed: the page is a frame of ours on top, and it closes when the
-- player picks one of the book's own tabs, pages with the controller or searches.
local HB = HaploBox
local S = HB.Style

local PAD, ROW, WIDTH_TEXT = 12, 18, 260
local LEVEL = 500   -- the page's own frame level, above the book's pages (no game value read)
local GREEN, YELLOW, GREY, ORANGE = { 0.3, 0.9, 0.3 }, { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }, { 1, 0.6, 0.2 }
local book, tab, page
local rows = {}
local warned = false

local function spellLine(s)
	return s.name .. (s.rank and ("  |cff999999" .. s.rank .. "|r") or "")
end

local function onEnter(self)
	if not self.spellID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(self.spellID)
	GameTooltip:Show()
end

local function onClick(self)
	if not (self.spellID and IsModifiedClick("CHATLINK")) then return end
	local link = C_Spell.GetSpellLink and C_Spell.GetSpellLink(self.spellID)
	if link then ChatEdit_InsertLink(link) end
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.content)
	r:SetHeight(ROW)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW - 2, ROW - 2)
	r.icon:SetPoint("LEFT")
	r.label = S.Text(r, 11)
	r.label:SetPoint("LEFT", ROW + 4, 0)
	r.label:SetWidth(WIDTH_TEXT)
	r.label:SetJustifyH("LEFT")
	r.right = S.Text(r, 11)
	r.right:SetPoint("RIGHT", -4, 0)
	r.right:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", onEnter)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", onClick)
	rows[i] = r
	return r
end

-- fills the page: headings and rows, top to bottom
local function draw()
	if not (page and page:IsShown()) then return end
	local n, y = 0, 0
	local function add(text, right, colour, spellID, heading)
		n = n + 1
		local r = row(n)
		r.spellID = spellID
		r.label:SetText(text)
		r.label:SetTextColor(unpack(colour))
		r.right:SetText(right or "")
		local icon = spellID and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
		r.icon:SetTexture(icon)
		r.icon:SetShown(icon ~= nil)
		r.label:SetPoint("LEFT", heading and 0 or ROW + 4, 0)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("RIGHT", page.content, "RIGHT")
		y = y + ROW + (heading and 4 or 0)
		r:Show()
	end
	local mine, recipes = HB.Training.Mine(), HB.Training.Recipes()
	local total = (mine and mine.now.cost or 0) + recipes.cost
	page.total:SetText("Available total: " .. HB.FormatMoney(total))
	if not mine then
		add("This class, faction, race or level cannot be read.", nil, GREY, nil, true)
	else
		add("Available now: " .. #mine.now.spells, nil, GREEN, nil, true)
		for _, s in ipairs(mine.now.spells) do add(spellLine(s), HB.FormatMoney(s.cost), { 1, 1, 1 }, s.id) end
		if #mine.talent > 0 then
			add("Needs a talent first: " .. #mine.talent, nil, ORANGE, nil, true)
			for _, s in ipairs(mine.talent) do add(spellLine(s), nil, GREY, s.id) end
		end
		if #mine.missing > 0 then
			add("Needs an earlier rank first: " .. #mine.missing, nil, ORANGE, nil, true)
			for _, s in ipairs(mine.missing) do add(spellLine(s), nil, GREY, s.id) end
		end
		for l = mine.level + 1, mine.level + 2 do
			local list = mine.soon[l]
			if list then
				add("Level " .. l .. ": " .. #list, nil, YELLOW, nil, true)
				for _, s in ipairs(list) do add(spellLine(s), HB.FormatMoney(s.cost), GREY, s.id) end
			end
		end
	end
	if #recipes.now > 0 then
		add("Recipes at trainers you have seen: " .. #recipes.now, nil, GREEN, nil, true)
		for _, r in ipairs(recipes.now) do
			add((r.skill and (r.skill .. ": ") or "") .. r.name .. "  |cff999999" .. (r.trainer or "a trainer") .. ", "
				.. HB.Training.Ago(r.at) .. "|r", HB.FormatMoney(r.cost), { 1, 1, 1 })
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	page.content:SetHeight(math.max(1, y))
	page.scroll:UpdateBar()
end
HB.Training.RedrawTab = draw
function HB.Test.TrainingRows() return rows end

-- over the book's spell pages when that frame is plain, else over the book itself; false
-- when neither may be anchored to
local function place()
	local area = book.PagedSpellsFrame
	page:ClearAllPoints()
	if type(area) == "table" and HB.WindowSkin.AnchorSafe(area) then
		page:SetAllPoints(area)
	elseif HB.WindowSkin.AnchorSafe(book) then
		page:SetPoint("TOPLEFT", book, "TOPLEFT", 16, -80)
		page:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -16, 16)
	else
		return false
	end
	return true
end

local function hidePage() if page then page:Hide() end end

local function toggle()
	if page:IsShown() then page:Hide() return end
	if not place() then
		if not warned then HB.print("the training page cannot open over the spellbook right now") end
		warned = true
		return
	end
	page:SetFrameLevel(LEVEL)
	page:Show()
	draw()
end

local function build()
	page = CreateFrame("Frame", "HaploBoxTrainingPage", book)
	page:EnableMouse(true)
	page:Hide()
	S.Border(page, "bg", "border")
	page.title = S.Text(page, 14, YELLOW)
	page.title:SetPoint("TOPLEFT", PAD, -PAD)
	page.title:SetText("Training")
	page.total = S.Text(page, 11)
	page.total:SetPoint("TOPRIGHT", -PAD, -PAD - 2)
	page.scroll = HB.UI.ScrollArea(page)
	page.scroll:SetPoint("TOPLEFT", PAD, -PAD - 26)
	page.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	page.content = CreateFrame("Frame", nil, page.scroll)
	page.content:SetSize(WIDTH_TEXT + ROW + 120, 1)
	page.scroll:SetScrollChild(page.content)
	page.hint = S.Text(page, 10, GREY)
	page.hint:SetPoint("BOTTOMLEFT", PAD, 2)
	page.hint:SetText("Hover a spell for details; Shift-click links it")

	tab = CreateFrame("Button", "HaploBoxTrainingTab", book)
	tab:SetSize(32, 32)
	tab:SetNormalTexture("Interface\\Icons\\INV_Misc_Book_11")
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("HaploBox Training")
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	tab:SetScript("OnClick", toggle)

	-- the book's own navigation closes the page; its refreshes (SetTab on the book, no
	-- user flag) leave it open
	if book.CategoryTabSystem then
		hooksecurefunc(book.CategoryTabSystem, "SetTab", function(_, _, isUserAction)
			if isUserAction then hidePage() end
		end)
	end
	if type(book.SelectNextTab) == "function" then hooksecurefunc(book, "SelectNextTab", hidePage) end
	if book.SearchBox then
		book.SearchBox:HookScript("OnTextChanged", function(_, userInput) if userInput then hidePage() end end)
	end
end

-- The spellbook loads on demand: attaches once it is there. Shows or hides the tab with
-- the setting trainingTab.
-- under the Spell Macros tab, beside the spells window, or the book; false when neither
-- may be anchored to
local function placeTab()
	tab:ClearAllPoints()
	if HB.WindowSkin.AnchorSafe(PlayerSpellsFrame) then
		tab:SetPoint("LEFT", PlayerSpellsFrame, "TOPRIGHT", 0, -214)
	elseif HB.WindowSkin.AnchorSafe(book) then
		tab:SetPoint("LEFT", book, "TOPRIGHT", 0, -214)
	else
		return false
	end
	return true
end

function HB.Training.AttachTab()
	book = book or (PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame)
	if not book then return end
	if not tab and HB.db.trainingTab then build() end
	if tab then
		local shown = HB.db.trainingTab and placeTab() or false
		tab:SetShown(shown)
		if not shown then hidePage() end
	end
end
