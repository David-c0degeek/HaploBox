-- The Training page on the spellbook (HB.SpellbookPages): class spells and recipes to
-- train (HB.Training), with their cost.
local HB = HaploBox
local S = HB.Style

local ROW, WIDTH_TEXT = 18, 260
local C = S.COLORS
local GREEN, YELLOW, GREY, ORANGE = C.good, C.gold, C.textDim, C.warn
local rows = {}

local function dim(text) return S.ColorText(C.textDim[1], C.textDim[2], C.textDim[3], text) end

local function spellLine(s)
	return s.name .. (s.rank and ("  " .. dim(s.rank)) or "")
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

local function row(page, i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.list)
	r:SetHeight(ROW)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW - 2, ROW - 2)
	r.icon:SetPoint("LEFT")
	r.label = S.Text(r, 11, nil, true)
	r.label:SetPoint("LEFT", ROW + 4, 0)
	r.label:SetWidth(WIDTH_TEXT)
	r.label:SetJustifyH("LEFT")
	r.right = S.Text(r, 11, nil, true)
	r.right:SetPoint("RIGHT", -4, 0)
	r.right:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", onEnter)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", onClick)
	rows[i] = r
	return r
end

-- fills the page: headings and rows, top to bottom; mine and recipes as HB.Training.Mine
-- and Recipes give them, read here when not given
local function draw(page, mine, recipes)
	local n, y = 0, 0
	local function add(text, right, colour, spellID, heading)
		n = n + 1
		local r = row(page, n)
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
		r:SetPoint("RIGHT", page.list, "RIGHT")
		y = y + ROW + (heading and 4 or 0)
		r:Show()
	end
	if not recipes then mine, recipes = HB.Training.Mine(), HB.Training.Recipes() end
	local total = (mine and mine.now.cost or 0) + recipes.cost
	page.total:SetText("Available total: " .. HB.FormatMoney(total))
	if not mine then
		add("This class, faction, race or level cannot be read.", nil, GREY, nil, true)
	else
		add("Available now: " .. #mine.now.spells, nil, GREEN, nil, true)
		for _, s in ipairs(mine.now.spells) do add(spellLine(s), HB.FormatMoney(s.cost), C.text, s.id) end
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
			add((r.skill and (r.skill .. ": ") or "") .. r.name .. "  " .. dim((r.trainer or "a trainer") .. ", "
				.. HB.Training.Ago(r.at)), HB.FormatMoney(r.cost), C.text)
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	page.list:SetHeight(math.max(1, y))
	page.scroll:UpdateBar()
end

local function fill(page)
	page.total = S.Text(page, 11, nil, true)
	page.total:SetPoint("TOPRIGHT", -12, -14)
	page.scroll = HB.UI.ScrollArea(page.content)
	page.scroll:SetPoint("TOPLEFT")
	page.scroll:SetPoint("BOTTOMRIGHT", -10, 12)
	page.list = CreateFrame("Frame", nil, page.scroll)
	page.list:SetSize(WIDTH_TEXT + ROW + 120, 1)
	page.scroll:SetScrollChild(page.list)
	page.hint = S.Text(page.content, 10, GREY, true)
	page.hint:SetPoint("BOTTOMLEFT", 0, -10)
	page.hint:SetText("Hover a spell for details; Shift-click links it")
end

local page = HB.SpellbookPages.Add({
	name = "Training", title = "Training", tooltip = "HaploBox Training", offset = -214,
	icon = "Interface\\Icons\\INV_Misc_Book_11",
	shown = function() return HB.db.trainingTab and HB.IsModuleOn("training") end,
	fill = fill, draw = draw,
})
HB.Training.RedrawTab = page.Redraw
HB.Training.AttachTab = page.Attach
function HB.Test.TrainingRows() return rows end
