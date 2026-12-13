-- The inspect window: HaploBox's own in place of the game's (Forever's Camelot
-- Blizzard_InspectUI), on its own switch. The game's ways in (the unit menu's Inspect,
-- /inspect) call InspectFrame_Show, which asks the server; ours takes that request and shows
-- the answer (OwnWindows kind "request"). Shift, or the switch off, leaves it to the game's.
local HB = HaploBox

local W, H = 360, 470
local TAB_W, TAB_GAP = 90, 4
local TABS = { { key = "character", label = "Character" }, { key = "pvp", label = "PvP" }, { key = "guild", label = "Guild" } }
local SLOT, SLOT_GAP = 37, 4
local GRID = { width = W - 20, size = SLOT, gap = SLOT_GAP, readOnly = true }
local BOTTOM = { "MainHandSlot", "SecondaryHandSlot", "RangedSlot" }   -- INSPECTPAPERDOLLFRAME_SLOTS: no ammo
-- blizzard: own-inspect
local FACTION_LOGO = { Alliance = "Interface\\Timer\\Alliance-Logo", Horde = "Interface\\Timer\\Horde-Logo",
	Neutral = "Interface\\Timer\\Panda-Logo" }

-- Requests made through the game's opener, ours or not, are counted: the newest owns the
-- inspect data the game shares (ClearInspectPlayer drops it). A request is { unit, guid, seq },
-- its GUID taken when it was sent.
local seq = 0
local pending   -- ours, sent, not answered yet
local current   -- the one ours shows

-- a unit's GUID, nil while the game keeps its identity secret
local function guidOf(unit) return HB.Readable(UnitGUID(unit), "string") end

-- the request's token still names the unit it was sent for
local function resolves(r) return r ~= nil and guidOf(r.unit) == r.guid end

-- the game's InspectFrame_Show has run: ours takes the request it sent (CanInspect passed);
-- a unit whose GUID cannot be read stays with the game's window
-- blizzard: own-inspect
local function accept(take, unit)
	seq = seq + 1
	pending = nil
	if not (take and unit and InspectFrame.unit == unit) then return false end
	local guid = guidOf(unit)
	if not guid then return false end
	pending = { unit = unit, guid = guid, seq = seq }
	return true
end

-- The first INSPECT_READY with the requested GUID while the token still names that unit.
-- Another addon's answer for the same unit at that moment cannot be told apart; its data is
-- that unit's too.
-- blizzard: own-inspect
local function answer(guid)
	guid = HB.Readable(guid, "string")
	if not (pending and guid and guid == pending.guid and resolves(pending)) then return false end
	current, pending = pending, nil
	return true
end

-- the game's InspectPaperDollFrameMixin:SetLevel; what the game keeps secret is left out (no
-- class: no line; a level unknown: ??; no spec: the line without it)
-- blizzard: own-inspect
local function levelText(unit)
	local classDisplayName, class = UnitClass(unit)
	classDisplayName, class = HB.Readable(classDisplayName, "string"), HB.Readable(class, "string")
	if not (class and classDisplayName and RAID_CLASS_COLORS[class]) then return "" end
	local level, effective = HB.Readable(UnitLevel(unit), "number"), HB.Readable(UnitEffectiveLevel(unit), "number")
	local specName
	local specID = HB.Readable(HB.Call(C_SpecializationInfo.GetInspectSpecialization, unit), "number")
	if specID then
		local sex = HB.Readable(UnitSex(unit), "number")
		specName = HB.Readable(select(2, GetSpecializationInfoByID(specID, sex)), "string")
	end
	if not (level and effective) or level == -1 or effective == -1 then level = "??"
	elseif effective ~= level then level = EFFECTIVE_LEVEL_FORMAT:format(effective, level) end
	local color = RAID_CLASS_COLORS[class].colorStr
	if specName and specName ~= "" and specName ~= classDisplayName then
		return PLAYER_LEVEL:format(level, color, specName, classDisplayName)
	end
	return PLAYER_LEVEL_NO_SPEC:format(level, color, classDisplayName)
end

-- blizzard: own-inspect
local function paintHeader(w)
	w.title:SetText(HB.Readable(GetUnitName(current.unit, true), "string") or "")
	w.level:SetText(levelText(current.unit))
end

-- the game's InspectPaperDollFrameMixin:OnShow and UpdateButtons: the slots, the level, the
-- model, or the faction's logo where the model cannot be drawn
-- blizzard: own-inspect
local function paint(w)
	local unit = current.unit
	paintHeader(w)
	for _, s in pairs(w.slots) do s:SetUnit(unit) end
	local drawn = w.model:SetUnit(unit)
	local logo = not drawn and FACTION_LOGO[HB.Readable(UnitFactionGroup(unit), "string") or ""]
	w.model:SetShown(drawn == true)
	w.faction:SetShown(logo ~= nil and logo ~= false)
	if logo then w.faction:SetTexture(logo) end
end

-- ours still owns the shared inspect data: no newer request through the game's opener, and
-- the token still names the unit (honour data and the guild come without a unit or GUID)
local function owns() return current ~= nil and current.seq == seq and resolves(current) end

-- the game's InspectPVPFrameMixin:Update; unreadable values count as 0
-- blizzard: own-inspect
local function paintPvp(w)
	local p, unit = w.pages.pvp, current.unit
	local function n(v) return HB.Readable(v, "number") or 0 end
	local today, _, _, _, lifetime, _, level, honor, nextLevel = GetInspectHonorData()
	today, lifetime, level, honor, nextLevel = n(today), n(lifetime), n(level), n(honor), n(nextLevel)
	local season = n(GetCurrentArenaSeason())
	p.season:SetText(EXPANSION_SEASON_NAME:format("", season))
	p.season:SetShown(season > 0)
	p.rank:SetText(level > 0 and PVP_RANK_NUMBER_AND_TITLE:format(level, HB.PvPRankTitle(level, unit)) or PVP_RANK_0_NAME)
	p.bar:SetMinMaxValues(0, math.max(nextLevel, 1))
	p.bar:SetValue(nextLevel > 0 and honor or 0)
	p.progress:SetText(PVP_RANK_CURRENT_PROGRESS:format(honor, nextLevel))
	p.lifetime:SetText(("%s: %d"):format(HONOR_LIFETIME, lifetime))
	p.today:SetText(("%s: %d"):format(HONOR_TODAY, today))
end

-- the unit's guild name, nil without a guild or when it cannot be read
-- blizzard: own-inspect
local function guildName(unit)
	local name = HB.Readable(select(3, C_PaperDollInfo.GetInspectGuildInfo(unit)), "string")
	return name ~= "" and name or nil
end

-- the game's InspectGuildFrame_Update: the name, faction and members, and the banner painted
-- by the game's SetDoubleGuildTabardTextures on our textures
-- blizzard: own-inspect
local function paintGuild(w)
	local p, unit = w.pages.guild, current.unit
	local members = HB.Readable(select(2, C_PaperDollInfo.GetInspectGuildInfo(unit)), "number")
	local factionName = HB.Readable(select(2, UnitFactionGroup(unit)), "string")
	p.name:SetText(guildName(unit) or "")
	p.faction:SetText(members and factionName and INSPECT_GUILD_FACTION:format(factionName) or "")
	p.members:SetText(members and factionName and INSPECT_GUILD_NUM_MEMBERS:format(members) or "")
	SetDoubleGuildTabardTextures(unit, p.left, p.right, p.banner, p.border)
end

-- blizzard: own-inspect
local function showTab(w, key)
	w.tab = key
	for _, t in ipairs(TABS) do
		w.pages[t.key]:SetShown(t.key == key)
		w.tabs[t.key].highlight = t.key == key
		w.tabs[t.key]:Paint()
	end
	if key == "pvp" and owns() then paintPvp(w) end
	if key == "guild" and owns() then paintGuild(w) end
end

-- the pages read from the shared inspect data, and the Guild tab only with a guild (the
-- game's UpdateTabs); only while ours owns that data
local function paintShared(w)
	if not owns() then return end
	paintPvp(w)
	paintGuild(w)
	w.tabs.guild:SetShown(guildName(current.unit) ~= nil)
	if w.tab == "guild" and not w.tabs.guild:IsShown() then showTab(w, "character") end
end

-- an answer taken: every page painted for this unit, on Character (as InspectFrame_Show)
local function answered(w)
	paint(w)
	paintShared(w)
	showTab(w, "character")
end

-- ours no longer shows that unit (the target or the group changed, the token moved on)
local function stale(w)
	if resolves(current) then return false end
	w:Hide()
	return true
end

-- blizzard: own-inspect
local function onEvent(w, event, a)
	if not (w:IsShown() and current) then return end
	if event == "INSPECT_READY" then
		if HB.Readable(a, "string") == current.guid and not stale(w) then
			paint(w)
			paintShared(w)
		end
	elseif event == "INSPECT_HONOR_UPDATE" then
		if owns() then paintPvp(w) end
	elseif event == "UNIT_LEVEL" or event == "UNIT_NAME_UPDATE" then
		if a == current.unit and not stale(w) then paintHeader(w) end
	elseif event == "PLAYER_TARGET_CHANGED" then   -- the game's: its unit changed, it hides
		if current.unit == "target" then w:Hide() end
	elseif event == "GROUP_ROSTER_UPDATE" then
		if current.unit ~= "target" then w:Hide() end
	end
end

local function newPage(w)
	local page = CreateFrame("Frame", nil, w)
	page:SetPoint("TOPLEFT", 10, -58)
	page:SetPoint("BOTTOMRIGHT", -10, 10)
	page:Hide()
	return page
end

-- the PvP page's lines, centred top down
local function buildPvp(page)
	local y = 0
	local function line(size, gap)
		local t = HB.Style.Text(page, size)
		y = y - gap
		t:SetPoint("TOP", 0, y)
		return t
	end
	page.season = line(13, 8)
	page.rank = line(16, 28)
	page.bar = HB.Kit.Bar(page, { 0.2, 0.4, 1 }, { 0, 0, 0, 0.5 })
	page.bar:SetSize(GRID.width - 60, 14)
	page.bar:SetPoint("TOP", 0, y - 34)
	page.progress = line(12, 56)
	page.kills = line(12, 28)
	page.kills:SetText(HONORABLE_KILLS)
	page.lifetime = line(12, 20)
	page.today = line(12, 20)
end

-- the Guild page: the banner and border from the game's GuildInspect-Parts, the emblem twice
-- (the left one mirrored), as InspectGuildFrame.xml
-- blizzard: own-inspect
local function buildGuild(page)
	local PARTS = "Interface\\GuildFrame\\GuildInspect-Parts"
	page.banner = page:CreateTexture(nil, "BACKGROUND", nil, 1)
	page.banner:SetTexture(PARTS)
	page.banner:SetTexCoord(0.23632813, 0.46679688, 0.70117188, 0.98242188)
	page.banner:SetSize(118, 144)
	page.banner:SetPoint("TOP", 0, -8)
	page.border = page:CreateTexture(nil, "BACKGROUND", nil, 2)
	page.border:SetTexture(PARTS)
	page.border:SetTexCoord(0.00195313, 0.23242188, 0.70117188, 0.98242188)
	page.border:SetSize(118, 144)
	page.border:SetPoint("TOPLEFT", page.banner)
	page.left = page:CreateTexture(nil, "ARTWORK")
	page.left:SetSize(50, 125)
	page.left:SetTexCoord(1, 0, 0, 1)
	page.left:SetPoint("TOPLEFT", page.banner, 10, -1)
	page.right = page:CreateTexture(nil, "ARTWORK")
	page.right:SetSize(50, 125)
	page.right:SetPoint("LEFT", page.left, "RIGHT", -1, 0)
	page.name = HB.Style.Text(page, 16)
	page.name:SetPoint("TOP", page.banner, "BOTTOM", 0, -12)
	page.faction = HB.Style.Text(page, 12)
	page.faction:SetPoint("TOP", page.name, "BOTTOM", 0, -5)
	page.members = HB.Style.Text(page, 12)
	page.members:SetPoint("TOP", page.faction, "BOTTOM", 0, -8)
end

-- blizzard: own-inspect
local function build(w)
	w.pages, w.tabs = {}, {}
	for i, t in ipairs(TABS) do
		w.pages[t.key] = newPage(w)
		local b = HB.UI.Button(w, t.label, TAB_W, 20)
		b:SetPoint("TOPLEFT", 10 + (i - 1) * (TAB_W + TAB_GAP), -30)
		b:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			showTab(w, t.key)
		end)
		w.tabs[t.key] = b
	end
	buildPvp(w.pages.pvp)
	buildGuild(w.pages.guild)
	local page = w.pages.character
	w.level = page:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlight")
	w.level:SetPoint("TOP", 0, 0)
	w.slots = HB.Kit.GearSlots(page, "player", BOTTOM, GRID)
	HB.Kit.LayoutGearRow(page, w.slots, BOTTOM, GRID)
	w.model = HB.Kit.Model(page)
	w.model:SetPoint("TOPLEFT", SLOT + 10, -18)
	w.model:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", GRID.width - SLOT - 10, SLOT + 30)
	w.faction = page:CreateTexture(nil, "ARTWORK")
	w.faction:SetSize(160, 160)
	w.faction:SetPoint("CENTER", w.model, "CENTER")
	w.faction:Hide()
	w.view = HB.UI.Button(page, VIEW_IN_DRESSUP_FRAME, 140, 20)
	w.view:SetPoint("BOTTOM", 0, SLOT + 6)
	w.view:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		DressUpItemTransmogInfoList(C_TransmogCollection.GetInspectItemTransmogInfoList())
	end)
	w:HookScript("OnShow", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end)
	-- the game's OnHide, only while ours owns the newest request and the talents window is
	-- not inspecting: a newer request (Shift to the game's, a second inspect) keeps its data
	w:HookScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
		local inspecting = PlayerSpellsFrame and PlayerSpellsFrame.IsInspecting and PlayerSpellsFrame:IsInspecting()
		if current and current.seq == seq and not inspecting then ClearInspectPlayer() end
		current = nil
	end)
	local events = CreateFrame("Frame", nil, w)
	for _, e in ipairs({ "INSPECT_READY", "INSPECT_HONOR_UPDATE", "UNIT_LEVEL", "UNIT_NAME_UPDATE", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE" }) do
		events:RegisterEvent(e)
	end
	events:SetScript("OnEvent", function(_, event, a) onEvent(w, event, a) end)
end

-- blizzard: own-inspect
HB.OwnWindows.Register({
	id = "inspect", kind = "request", settings = { "owInspect" }, frame = "InspectFrame", addon = "Blizzard_InspectUI",
	request = "InspectFrame_Show", event = "INSPECT_READY",
	title = "Inspect", name = "Inspect", posKey = "owInspectPos", size = { W, H },
	loaded = function() return C_AddOns.IsAddOnLoaded("Blizzard_InspectUI") end,
	accept = accept, answer = answer, cancel = function() pending = nil end, show = answered, build = build,
})
