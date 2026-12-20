-- The NPC's quest and gossip windows, a quest opened from the quest log, the world map with
-- its quest log, and the Legacy window. The parchments quest text sits on go, and the text on them takes the game's light
-- colours. The map canvas, the portrait, the legend and campaign pages keep the game's look.
local K = HaploBox.Skins
local HB = HaploBox

-- Quest text: QuestInfo's font strings are shared by the log popup, the map's quest details
-- and the game's NPC quest window. QuestInfo_Display colours its base set only when the
-- material or the light-text setting changes, and the per-line texts (objectives, quest type,
-- required money, spell headers) on every display. In a window of ours they take the game's
-- light "Stone" colours; when an unskinned window renders them the base set gets the colours
-- QuestInfo_Display gives that material back.
-- blizzard: skins-quest
local TITLES = { "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader", "QuestInfoRewardsFrame.Header" }
-- blizzard: skins-quest
local TEXTS = { "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoGroupSize", "QuestInfoRewardText",
	"QuestInfoTimerText", "QuestInfoSpellObjectiveLearnLabel", "QuestInfoRewardsFrame.ItemChooseText",
	"QuestInfoRewardsFrame.ItemReceiveText", "QuestInfoRewardsFrame.PlayerTitleText",
	"QuestInfoRewardsFrame.QuestSessionBonusReward", "QuestInfoRewardsFrame.XPFrame.ReceiveText" }

local ours = {}   -- the quest windows that took our look
local lit         -- the base set is in our colours
local was = {}    -- per-line text -> { was = the game's colour, ours = the colour we gave it }

local function named(path) return K.Find(_G, path) end

local function colourOf(fs)
	local called, r, g, b = HB.PCall(fs.GetTextColor, fs)
	r, g, b = HB.Readable(r, "number"), HB.Readable(g, "number"), HB.Readable(b, "number")
	if called and r and g and b then return { r, g, b } end
end

local function same(c, d)
	return c ~= nil and math.abs(c[1] - d[1]) < 0.002 and math.abs(c[2] - d[2]) < 0.002 and math.abs(c[3] - d[3]) < 0.002
end

local function colour(paths, c)
	for _, path in ipairs(paths) do
		local fs = named(path)
		if fs then pcall(fs.SetTextColor, fs, c[1], c[2], c[3]) end
	end
end

-- a per-line text in the colour pick gives for the game's colour; a text still in ours (a pass
-- of the same display that left it alone) keeps the game's colour from before
local function paintLine(fs, pick)
	local now = colourOf(fs)
	if not now then return end
	local t = was[fs]
	local game = (t and same(now, t.ours)) and t.was or now
	local c = pick(game)
	was[fs] = { was = game, ours = c }
	pcall(fs.SetTextColor, fs, c[1], c[2], c[3])
end

-- blizzard: skins-quest
local function light()
	local text, title = GetMaterialTextColors("Stone")
	colour(TITLES, title)
	colour(TEXTS, text)
	local done = { QUEST_OBJECTIVE_COMPLETED_FONT_COLOR:GetRGB() }
	local doneDark = { QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND:GetRGB() }
	local i, objective = 1, named("QuestInfoObjective1")
	while objective do
		paintLine(objective, function(c) return (same(c, done) or same(c, doneDark)) and doneDark or text end)
		i = i + 1
		objective = named("QuestInfoObjective" .. i)
	end
	local questType = named("QuestInfoQuestType")
	if questType then paintLine(questType, function() return text end) end
	-- black when the player lacks the money, near-black otherwise (QuestInfo_ShowRequiredMoney)
	local money = named("QuestInfoRequiredMoneyText")
	if money then paintLine(money, function(c) return c[1] < 0.1 and { GRAY_FONT_COLOR:GetRGB() } or text end) end
	local pool = named("QuestInfoRewardsFrame.spellHeaderPool")
	local active = pool and HB.ReadField(pool, "EnumerateActive", "function")
	if active then pcall(function() for header in active(pool) do header:SetVertexColor(text[1], text[2], text[3]) end end) end
	lit = true
end

-- the base set in the colours QuestInfo_Display gives it for this material
-- blizzard: skins-quest
local function native(material)
	local text, title = GetMaterialTextColors(material)
	if QuestTextContrast.UseLightText() then text, title = GetMaterialTextColors("Stone") end
	colour(TITLES, title)
	colour(TEXTS, text)
	lit, was = false, {}
end

-- the window of ours a QuestInfo parent sits in
local function ourWindow(parent)
	local f = parent
	while type(f) == "table" do
		if ours[f] then return f end
		f = HB.Call(f.GetParent, f)
	end
end

-- QuestInfo rendered into parent
local function displayed(parent, material)
	if ourWindow(parent) then
		light()
	elseif lit then
		native(material)   -- the game painted the per-line texts of this display itself
	end
end

-- f took our look: quest text it already shows (rendered before, e.g. while a load in combat
-- waited) is lit now
-- blizzard: skins-quest
local function took(f)
	ours[f] = true
	local header = named("QuestInfoTitleHeader")
	local parent = header and HB.Call(header.GetParent, header)
	if ourWindow(parent) == f then light() end
end

-- a text in the light quest colour; fixed, so a button's states keep it
-- blizzard: skins-quest
local function lightText(fs, title)
	if not fs then return end
	local text, titleColour = GetMaterialTextColors("Stone")
	local c = title and titleColour or text
	HB.Call(fs.SetFixedColor, fs, true)
	pcall(fs.SetTextColor, fs, c[1], c[2], c[3])
end

local QUEST_PANELS = { "QuestFrameDetailPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel", "QuestFrameGreetingPanel" }   -- blizzard: skins-quest

-- the NPC's quest window: each panel's parchment and material faded; the panel texts and
-- greeting quest titles the game colours for the material on each show take the light colours
-- blizzard: skins-quest
local function questWindow()
	local quest = QuestFrame
	if not K.Panel(quest) then return end
	for _, name in ipairs(QUEST_PANELS) do K.Strip(named(name)) end
	K.Controls(quest, { buttons = { "QuestFrameAcceptButton", "QuestFrameDeclineButton", "QuestFrameCompleteButton",
		"QuestFrameGoodbyeButton", "QuestFrameCompleteQuestButton", "QuestFrameGreetingGoodbyeButton" },
		scrollbars = { "QuestDetailScrollFrame.ScrollBar", "QuestProgressScrollFrame.ScrollBar", "QuestRewardScrollFrame.ScrollBar",
			"QuestGreetingScrollFrame.ScrollBar" } })
	took(quest)
	hooksecurefunc("QuestFrame_SetTitleTextColor", function(fs) if ourWindow(fs) then lightText(fs, true) end end)
	hooksecurefunc("QuestFrame_SetTextColor", function(fs) if ourWindow(fs) then lightText(fs) end end)
	local greeting = named("QuestFrameGreetingPanel")
	if not greeting then return end
	-- after the panel's own OnShow fills its title buttons
	greeting:HookScript("OnShow", function(self)
		local pool = HB.ReadField(self, "titleButtonPool", "table")
		if not pool then return end
		for b in pool:EnumerateActive() do lightText(HB.Call(b.GetFontString, b)) end
	end)
end

-- the gossip window: its material faded, the greeting and options light
-- blizzard: skins-quest
local function gossipWindow()
	local gossip = GossipFrame
	if not K.Panel(gossip) then return end
	K.Strip(K.Find(gossip, "GreetingPanel"))
	K.Controls(gossip, { buttons = { "GreetingPanel.GoodbyeButton" }, scrollbars = { "GreetingPanel.ScrollBar" } })
	K.Rows(K.Find(gossip, "GreetingPanel.ScrollBox"), function(row)
		lightText(K.Find(row, "GreetingText") or HB.Call(row.GetFontString, row))
	end)
	-- each update ends with the game's theme pass, which puts every registered text back in
	-- the parchment colour
	if type(gossip.UpdateFontStrings) ~= "function" then return end
	hooksecurefunc(gossip, "UpdateFontStrings", function(self)
		local texts = HB.ReadField(self, "fontStrings", "table")
		for fs in pairs(texts or {}) do lightText(fs) end
	end)
end

-- the world map's frame and its quest log, skinned on the map itself so ours sits under its
-- canvas (its border frame is HIGH strata and would cover the map)
-- blizzard: skins-quest
local MAP_ART = { "BorderFrame.NineSlice", "BorderFrame.Bg", "BorderFrame.TopTileStreaks", "BorderFrame.InsetBorderTop",
	"QuestLog.QuestsFrame.ScrollFrame.Background", "QuestLog.QuestsFrame.ScrollFrame.BorderFrame.Border",
	"QuestLog.QuestsFrame.ScrollFrame.BorderFrame.TopDetail", "QuestLog.QuestsFrame.DetailsFrame.BorderFrame.Border",
	"QuestLog.QuestsFrame.DetailsFrame.BorderFrame.TopDetail", "QuestLog.QuestsFrame.DetailsFrame.Bg",
	"QuestLog.QuestsFrame.DetailsFrame.SealMaterialBG" }

-- blizzard: skins-quest
K.Add("login", function()
	hooksecurefunc("QuestInfo_Display", function(_, parent, _, material) displayed(parent, material) end)
	questWindow()
	gossipWindow()

	local popup = QuestLogPopupDetailFrame
	if K.Panel(popup) then
		-- Bg is the quest parchment; the seal's material lies behind a campaign quest
		K.Fade(K.Find(popup, "SealMaterialBG"))
		K.Controls(popup, { buttons = { "AbandonButton", "TrackButton", "ShareButton" }, scrollbars = { "ScrollFrame.ScrollBar" } })
		took(popup)
	end

	local map = WorldMapFrame
	if K.Backdrop(map) then
		for _, path in ipairs(MAP_ART) do K.Fade(K.Find(map, path)) end
		K.Title(K.Find(map, "BorderFrame.TitleContainer.TitleText"))
		K.Close(K.Find(map, "BorderFrame.CloseButton"))
		K.MaxMin(K.Find(map, "BorderFrame.MaximizeMinimizeFrame"))
		local log, details = "QuestLog.", "QuestLog.QuestsFrame.DetailsFrame."
		K.Controls(map, { sidetabs = { log .. "QuestsTab", log .. "EventsTab", log .. "MapLegendTab" },
			buttons = { details .. "BackFrame.BackButton", details .. "AbandonButton", details .. "ShareButton", details .. "TrackButton" },
			edits = { log .. "QuestsFrame.ScrollFrame.SearchBox" },
			scrollbars = { log .. "QuestsFrame.ScrollFrame.ScrollBar", details .. "ScrollFrame.ScrollBar" } })
		local list = K.Find(map, "QuestLog.QuestsFrame.ScrollFrame")
		if list and type(list.UpdateBackground) == "function" then
			K.Pool(list, "UpdateBackground", "headerFramePool", K.Button)
		end
		took(map)
	end
end)

-- blizzard: skins-quest
K.Add("Blizzard_LegacySystem", function()
	K.Panel(LegacySystemFrame)
end)
