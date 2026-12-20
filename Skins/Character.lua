-- The character window: its panes, tabs, model backdrop, gear slots, stats and the
-- reputation, skills, statistics, currency and PvP pages. The model and
-- the PvP rank dial keep the game's look.
local K = HaploBox.Skins

local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs",
	"Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }

-- a stats row: its line art faded; a category heading on our footer
-- blizzard: skins-character
local function stat(row)
	K.Fade(K.Find(row, "Background"))
	if K.Find(row, "Title") then K.Backdrop(row, "footer") end
end

-- a progress bar (ColoredProgressBarTemplate): its track art faded; the fill, its mask and the
-- text stay
-- blizzard: skins-character
local function bar(b)
	if not b then return end
	K.Strip(b, K.Keep(K.Find(b, "Fill")))
	K.Backdrop(b, "footer", -6)
end

local function grey(tex)
	if tex then tex:SetDesaturated(true) end
end

-- a list page's row: a header on our footer with its plus or minus in grey; an entry's bar
-- blizzard: skins-character
local function row(r)
	local state = K.Find(r, "StateIcon")
	if state then
		K.Strip(r, K.Keep(state))
		grey(state)
		K.Button(r)
		return
	end
	bar(K.Find(r, "Content.ReputationBar") or K.Find(r, "Content.SkillsBar"))
	local toggle = K.Find(r, "ToggleCollapseButton")
	grey(toggle and HaploBox.Call(toggle.GetNormalTexture, toggle))
end

-- The dividers sit in unnamed children alongside other artwork.
-- blizzard: skins-character
local function fadeChildAtlas(parent, atlas)
	if K.AnchorSafe(parent) then
		for _, child in ipairs({ parent:GetChildren() }) do
			if K.AnchorSafe(child) then
				for _, region in ipairs({ child:GetRegions() }) do
					if HaploBox.Read("string", region.GetAtlas, region) == atlas then K.Fade(region) end
				end
			end
		end
	end
end

-- blizzard: skins-character
local function list(page)
	K.ScrollBar(K.Find(page, "ScrollBar"))
	local box = K.Find(page, "ScrollBox")
	fadeChildAtlas(box, "UI-Character-Info-ScrollLine-Long")
	K.Rows(box, row)
end

-- a page's detail pane (CharacterFrameSidePaneTemplate)
-- blizzard: skins-character
local function pane(p)
	K.Fade(K.Find(p, "Divider"))
	K.ScrollBar(K.Find(p, "DescriptionScrollBar"))
end

-- blizzard: skins-character
K.Add("login", function()
	if K.Panel(CharacterFrame) then
		local f = CharacterFrame
		if f.UpdateTitle then
			hooksecurefunc(f, "UpdateTitle", function() K.Title(K.Find(f, "TitleContainer.TitleText")) end)
		end
		local arrow = K.Arrow(K.Find(f, "RightPaneToggleButton"), "left")
		if arrow then
			local function refresh()
				arrow(HaploBox.Call(f.IsRightPaneCollapsed, f) and "right" or "left")
			end
			hooksecurefunc(f, "UpdateRightPaneToggleButton", refresh)
			refresh()
		end
	end
	K.Strip(K.Find(CharacterFrame, "LeftPaneHost"))
	local right = K.Find(CharacterFrame, "RightPaneHost")
	K.Strip(right)
	fadeChildAtlas(right, "common-framedivider")
	for _, tab in ipairs(K.Find(CharacterFrame, "ModeTabs.Tabs") or {}) do K.SideTab(tab) end
	for i = 1, 4 do K.SideTab(_G["PaperDollSidebarTab" .. i]) end
	for _, slot in ipairs(SLOTS) do
		local b = _G["Character" .. slot .. "Slot"]
		K.Fade(K.Find(b, "BorderFrame"))
		K.Item(b)
	end
	for _, name in ipairs({ "CharacterStatsPaneScrollBox", "CharacterStatsPanePetScrollBox" }) do
		local box = _G[name]
		K.Strip(box)
		K.ScrollBar(K.Find(box, "ScrollBar"))
		K.Rows(K.Find(box, "ScrollBox"), stat)
	end

	local scene = CharacterModelScene
	K.Strip(scene)
	-- the game sets the race overlay's alpha each time the paper doll shows
	hooksecurefunc("SetPaperDollBackground", function(model)
		if model == scene then K.Fade(K.Find(model, "BackgroundOverlay")) end
	end)
	local controls = K.Find(scene, "ControlFrame")
	for _, b in ipairs(controls and { controls:GetChildren() } or {}) do K.Button(b) end
	K.Strip(K.Find(PaperDollFrame, "TopBackgroundStripHost"))
	for _, key in ipairs({ "TitleManagerPane", "EquipmentManagerPane" }) do
		local p = K.Find(PaperDollFrame, key)
		K.Strip(p)
		K.ScrollBar(K.Find(p, "ScrollBar"))
	end
	K.Button(K.Find(PaperDollFrame, "EquipmentManagerPane.EquipSet"))
	K.Button(K.Find(PaperDollFrame, "EquipmentManagerPane.SaveSet"))
	bar(PetPaperDollFrameExpBar)

	list(ReputationFrame)
	K.Dropdown(K.Find(ReputationFrame, "filterDropdown"))
	local rep = K.Find(ReputationFrame, "ReputationDetailFrame")
	pane(rep)
	bar(K.Find(rep, "StandingBar"))
	for _, key in ipairs({ "AtWarCheckbox", "MakeInactiveCheckbox", "WatchFactionCheckbox" }) do K.Check(K.Find(rep, key)) end
	K.Button(K.Find(rep, "ViewRenownButton"))

	list(SkillsFrame)
	local skill = K.Find(SkillsFrame, "SkillDetailFrame")
	pane(skill)
	bar(K.Find(skill, "RankBar"))

	local pvp = K.Find(PVPRankFrame, "DetailFrame")
	pane(pvp)
	if K.Find(pvp, "rowPools") then
		K.Pool(pvp, "LayoutRows", "rowPools", function(r)
			K.Fade(K.Find(r, "IconSlot"))
			if K.Find(r, "Background") and K.Find(r, "Label") then
				K.Fade(r.Background)
				K.Backdrop(r, "footer")
			end
		end)
	end
end)

-- blizzard: skins-character
K.Add("Blizzard_TokenUI", function()
	list(TokenFrame)
	local detail = K.Find(TokenFrame, "DetailFrame")
	pane(detail)
	K.Check(K.Find(detail, "InactiveCheckbox"))
	K.Check(K.Find(detail, "BackpackCheckbox"))
end)

-- blizzard: skins-character
K.Add("Blizzard_Statistics", function() list(StatisticsFrame) end)

-- inspecting someone: its tabs, side tabs, gear slots and View button; the model and pages keep
-- the game's look
-- blizzard: skins-character
K.Add("Blizzard_InspectUI", function()
	if not K.Panel(InspectFrame) then return end
	K.Controls(InspectFrame, { tabs = { "InspectFrameTab1", "InspectFrameTab2", "InspectFrameTab3" },
		sidetabs = { "InspectFrameModeTab1", "InspectFrameModeTab2", "InspectFrameModeTab3" },
		buttons = { "InspectPaperDollFrame.ViewButton" } })
	for _, key in ipairs({ "LeftEquipmentSlots", "RightEquipmentSlots", "WeaponSlots" }) do
		for _, b in ipairs(K.Find(InspectPaperDollFrame, key) or {}) do
			K.Fade(K.Find(b, "BorderFrame"))
			K.Item(b)
		end
	end
end)
