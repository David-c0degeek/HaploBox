-- The collections window: HaploBox's own in place of the game's (Forever's Camelot
-- Blizzard_Collections: Shared Blizzard_Collections.lua, Mainline Blizzard_MountCollection.lua),
-- each page on its own switch. The game's journal runs its OnShow and OnHide (the micro
-- buttons' state) tainted when add-on code opens or closes it, so ours opens only from the
-- collections keys (OwnWindows kind "keys"); the micro button keeps the game's.
local HB = HaploBox

local W, H = 640, 480
local TAB_W, TAB_GAP = 90, 4
local LIST_W, ROW, ICON = 270, 40, 34
local TABS = { { key = "mounts", label = MOUNTS, setting = "owMounts" } }
local byKey = {}
for _, t in ipairs(TABS) do byKey[t.key] = t end
-- blizzard: own-collections
local FACTION_ATLAS = { [0] = "MountJournalIcons-Horde", [1] = "MountJournalIcons-Alliance" }
local FANFARE_ICON = "Interface/Icons/Item_Shop_GiftBox01"   -- COLLECTIONS_FANFARE_ICON
local UNUSABLE = { 150 / 255, 50 / 255, 50 / 255 }   -- CollectionItemListButton_SetRedOverlayShown

-- the type filter's labels, as the game's mountFilterTypeStrings (by Enum.MountType name)
local TYPE_LABELS = { Ground = "MOUNT_JOURNAL_FILTER_GROUND", Flying = "MOUNT_JOURNAL_FILTER_FLYING",
	Aquatic = "MOUNT_JOURNAL_FILTER_AQUATIC", Dragonriding = "MOUNT_JOURNAL_FILTER_DRAGONRIDING",
	RideAlong = "MOUNT_JOURNAL_FILTER_RIDEALONG" }

local selected   -- the mount shown on the right (its mountID)
local win        -- ours, once built

-- "last": the page ours showed last, or the first page on
local function tabOn(key)
	if key == "last" then
		for _, t in ipairs(TABS) do if HB.db[t.setting] == true then return true end end
		return false
	end
	return byKey[key] ~= nil and HB.db[byKey[key].setting] == true
end

local function firstOn()
	for _, t in ipairs(TABS) do if tabOn(t.key) then return t.key end end
end

local function flag(v) return HB.Readable(v, "boolean") == true end

-- one displayed mount as MountJournal_InitMountButton reads it; nil when the game keeps its
-- name, ID or spell from us (the tooltip and the link need the spell)
-- blizzard: own-collections
local function displayed(index)
	local name, spellID, icon, active, usable, _, favorite, factionOnly, faction, _, collected, mountID, steady =
		C_MountJournal.GetDisplayedMountInfo(index)
	name, mountID, spellID = HB.Readable(name, "string"), HB.Readable(mountID, "number"), HB.Readable(spellID, "number")
	if not (name and mountID and spellID) then return nil end
	return { index = index, name = name, mountID = mountID, spellID = spellID,
		icon = HB.Readable(icon, "number"), active = flag(active), usable = flag(usable), favorite = flag(favorite),
		faction = flag(factionOnly) and HB.Readable(faction, "number") or nil, collected = flag(collected),
		steady = flag(steady), fanfare = flag(C_MountJournal.NeedsFanfare(mountID)) }
end

-- the collected mounts not hidden on this character, as MountJournal_UpdateMountList counts them;
-- nil when there are none at all (the game's no-mounts message)
-- blizzard: own-collections
local function owned()
	if (HB.Readable(C_MountJournal.GetNumMounts(), "number") or 0) < 1 then return nil end
	local n = 0
	for _, id in ipairs(HB.Readable(C_MountJournal.GetMountIDs(), "table") or {}) do
		local _, _, _, _, _, _, _, _, _, hideOnChar, collected = C_MountJournal.GetMountInfoByID(id)
		if flag(collected) and not flag(hideOnChar) then n = n + 1 end
	end
	return n
end

-- the model's creature: the mount's own, else the first of its displays
-- blizzard: own-collections
local function displayOf(id, display)
	display = HB.Readable(display, "number")
	if display then return display end
	local all = HB.Readable(C_MountJournal.GetMountAllCreatureDisplayInfoByID(id), "table")
	return all and all[1] and HB.Readable(all[1].creatureDisplayID, "number")
end

-- the right side, as MountJournal_UpdateMountDisplay
-- blizzard: own-collections
local function paintDetail(page, count)
	local id = selected
	local name, _, icon, active, usable
	if id then name, _, icon, active, usable = C_MountJournal.GetMountInfoByID(id) end
	name = HB.Readable(name, "string")
	page.none:SetShown(count == nil)
	page.info:SetShown(name ~= nil)
	if not name then
		page.model:Hide()
		page.use:SetText(MOUNT)
		page.use:SetEnabled(false)
		return
	end
	local fanfare = flag(C_MountJournal.NeedsFanfare(id))
	local display, description, source = C_MountJournal.GetMountInfoExtraByID(id)
	page.name:SetText(name)
	page.icon:SetTexture(fanfare and FANFARE_ICON or HB.Readable(icon, "number"))
	page.new:SetShown(fanfare)
	page.source:SetText(HB.Readable(source, "string") or "")
	page.lore:SetText(HB.Readable(description, "string") or "")
	display = displayOf(id, display)
	-- the same creature keeps its view (turn, zoom), as the game's list updates skip the display
	if not display then page.model:Hide()
	elseif display ~= page.model.creature or not page.model:IsShown() then page.model:SetCreature(display) end
	page.use:SetText(fanfare and UNWRAP or flag(active) and BINDING_NAME_DISMOUNT or MOUNT)
	page.use:SetEnabled(fanfare or flag(usable))
end

-- the list and the right side, as MountJournal_FullUpdate: the first mount is picked when none is
-- blizzard: own-collections
local function paintMounts(w)
	local page = w.pages.mounts
	local nodes = {}
	for i = 1, HB.Readable(C_MountJournal.GetNumDisplayedMounts(), "number") or 0 do
		local m = displayed(i)
		if m then nodes[#nodes + 1] = { key = m.mountID, mount = m } end
	end
	if not selected and nodes[1] then selected = nodes[1].mount.mountID end
	local count = owned()
	page.count:SetText(TOTAL_MOUNTS .. ": " .. (count or 0))
	if page.filter:IsShown() then page.reset:SetShown(not flag(C_MountJournal.IsUsingDefaultFilters())) end
	page.list:SetNodes(nodes)
	paintDetail(page, count)
end

-- a row as MountJournal_InitMountButton: usable (or new) plain; collected but unusable red;
-- not collected faded
local function fillRow(row, node)
	local m = node.mount
	row.name:SetText(m.name)
	row.icon:SetTexture(m.fanfare and FANFARE_ICON or m.icon)
	row.new:SetShown(m.fanfare)
	row.steady:SetShown(m.steady)
	row.active:SetShown(m.active)
	row.favorite:SetShown(m.favorite)
	row.faction:SetShown(m.faction ~= nil)
	if m.faction then row.faction:SetAtlas(FACTION_ATLAS[m.faction], true) end
	row.selected:SetShown(m.mountID == selected)
	local plain, red = m.usable or m.fanfare, not (m.usable or m.fanfare) and m.collected
	row.icon:SetDesaturated(not plain)
	if red then row.icon:SetVertexColor(UNUSABLE[1], UNUSABLE[2], UNUSABLE[3]) else row.icon:SetVertexColor(1, 1, 1) end
	row.icon:SetAlpha(plain and 1 or red and 0.75 or 0.25)
	row.tint:SetShown(red)
	if plain or red then row.name:SetTextColor(NORMAL_FONT_COLOR:GetRGB()) else row.name:SetTextColor(GRAY_FONT_COLOR:GetRGB()) end
end

-- a click links (the spell's name into the macro being written), else picks the mount, as
-- MountListItem_OnClick
-- blizzard: own-collections
local function clickRow(w, row)
	local m = row.node.mount
	if IsModifiedClick("CHATLINK") then
		local link
		if MacroFrame and MacroFrame:IsShown() then
			link = C_Spell.GetSpellName(m.spellID)
		else
			link = C_MountJournal.GetMountLink(m.spellID)
		end
		link = HB.Readable(link, "string")
		if link then ChatFrameUtil.InsertLink(link) end
		return
	end
	if m.mountID == selected then return end
	selected = m.mountID
	paintMounts(w)
end

-- the displayed index that shows this mount now (a search or filter may have moved it)
-- blizzard: own-collections
local function indexOf(mountID)
	for i = 1, HB.Readable(C_MountJournal.GetNumDisplayedMounts(), "number") or 0 do
		if HB.Readable(select(12, C_MountJournal.GetDisplayedMountInfo(i)), "number") == mountID then return i end
	end
end

local useMount

-- the right-click menu of a collected mount, as the game's CreateContextMenu
-- blizzard: own-collections
local function rowMenu(w, row)
	local m = row.node.mount
	if not m.collected then return end
	local items = {}
	local id = m.mountID
	local text, disabled
	if m.fanfare then text = UNWRAP
	elseif m.active then text = BINDING_NAME_DISMOUNT
	else text, disabled = MOUNT, not m.usable end
	items[1] = { text = text, disabled = disabled, pick = function()
		if m.fanfare then selected = id end
		useMount(w, id)
	end }
	if not m.fanfare then
		local favorite, canFavorite = C_MountJournal.GetIsFavorite(m.index)
		favorite = flag(favorite)
		items[2] = { text = favorite and BATTLE_PET_UNFAVORITE or BATTLE_PET_FAVORITE, disabled = not flag(canFavorite),
			pick = function()
				local i = indexOf(id)
				if i then C_MountJournal.SetIsFavorite(i, not favorite) end
			end }
	end
	HB.UI.ShowMenu(row, items, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40 })
end

-- blizzard: own-collections
local function makeRow(w, row)
	row.selected = HB.Kit.Solid(row, "BACKGROUND", { 1, 1, 1, 0.12 })
	row.selected:SetAllPoints()
	row.tint = HB.Kit.Solid(row, "BACKGROUND", { 1, 0, 0, 0.15 })
	row.tint:SetAllPoints()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", 3, 0)
	row.active = row:CreateTexture(nil, "OVERLAY")
	row.active:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	row.active:SetBlendMode("ADD")
	row.active:SetAllPoints(row.icon)
	row.favorite = row:CreateTexture(nil, "OVERLAY")
	row.favorite:SetAtlas("PetJournal-FavoritesIcon", true)
	row.favorite:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -6, 6)
	row.faction = row:CreateTexture(nil, "ARTWORK")
	row.faction:SetPoint("RIGHT", -4, 0)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 4)
	row.name:SetPoint("RIGHT", -34, 4)
	row.name:SetJustifyH("LEFT")
	row.steady = HB.Style.Text(row, 10)
	row.steady:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
	row.steady:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	row.steady:SetText(MOUNT_JOURNAL_STEADY_FLIGHT_ONLY)
	row.new = HB.Style.Text(row, 10)
	row.new:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
	row.new:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	row.new:SetText(NEW_CAPS)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then rowMenu(w, self) else clickRow(w, self) end
	end)
	-- a collected mount goes to the cursor, as the game's drag button (disabled while not collected)
	row:SetScript("OnDragStart", function(self)
		local m = self.node.mount
		if m.collected or m.usable or m.fanfare then C_MountJournal.Pickup(m.index) end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetMountBySpellID(self.node.mount.spellID)
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- dismount, open a new one, or summon, as MountJournalMountButton_UseMount (without the
-- unwrap animation)
-- blizzard: own-collections
useMount = function(w, id)
	if not id then return end
	if flag(select(4, C_MountJournal.GetMountInfoByID(id))) then
		C_MountJournal.Dismiss()
	elseif flag(C_MountJournal.NeedsFanfare(id)) then
		C_MountJournal.ClearFanfare(id)
		paintMounts(w)
	else
		C_MountJournal.SummonByID(id)
	end
end

-- blizzard: own-collections
local function useTooltip(b)
	local id = selected
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	GameTooltip:SetText(b:GetText(), HIGHLIGHT_FONT_COLOR:GetRGB())
	local fanfare = id and flag(C_MountJournal.NeedsFanfare(id))
	local r, g, bl = NORMAL_FONT_COLOR:GetRGB()
	GameTooltip:AddLine(fanfare and MOUNT_UNWRAP_TOOLTIP or MOUNT_SUMMON_TOOLTIP, r, g, bl, true)
	if id then
		local _, err = C_MountJournal.GetMountUsabilityByID(id, true)
		err = HB.Readable(err, "string")
		if err then
			r, g, bl = RED_FONT_COLOR:GetRGB()
			GameTooltip:AddLine(err, r, g, bl, true)
		end
	end
	GameTooltip:Show()
end

-- the filter menu, as MountJournal_InitFilterButton; a change comes back as
-- MOUNT_JOURNAL_SEARCH_UPDATED, which repaints
-- blizzard: own-collections
local function filterMenu(page)
	local function collectedBox(text, which)
		return { text = text, checked = function() return flag(C_MountJournal.GetCollectedFilterSetting(which)) end,
			toggle = function()
				C_MountJournal.SetCollectedFilterSetting(which, not flag(C_MountJournal.GetCollectedFilterSetting(which)))
			end }
	end
	local items = {
		collectedBox(COLLECTED, LE_MOUNT_JOURNAL_FILTER_COLLECTED),
		collectedBox(NOT_COLLECTED, LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED),
		collectedBox(MOUNT_JOURNAL_FILTER_UNUSABLE, LE_MOUNT_JOURNAL_FILTER_UNUSABLE),
		{ divider = true },
		{ title = MOUNT_JOURNAL_FILTER_TYPE },
	}
	for i = 1, Enum.MountTypeMeta.NumValues do
		if flag(C_MountJournal.IsValidTypeFilter(i)) then
			local label
			for name, key in pairs(TYPE_LABELS) do if Enum.MountType[name] == i - 1 then label = _G[key] end end
			items[#items + 1] = { text = label or "", checked = function() return flag(C_MountJournal.IsTypeChecked(i)) end,
				toggle = function() C_MountJournal.SetTypeFilter(i, not flag(C_MountJournal.IsTypeChecked(i))) end }
		end
	end
	local sources = {
		{ text = CHECK_ALL, toggle = function() C_MountJournal.SetAllSourceFilters(true) end },
		{ text = UNCHECK_ALL, toggle = function() C_MountJournal.SetAllSourceFilters(false) end },
	}
	for i = 1, HB.Readable(C_PetJournal.GetNumPetSources(), "number") or 0 do
		if flag(C_MountJournal.IsValidSourceFilter(i)) then
			sources[#sources + 1] = { text = _G["BATTLE_PET_SOURCE_" .. i] or "",
				checked = function() return flag(C_MountJournal.IsSourceChecked(i)) end,
				toggle = function() C_MountJournal.SetSourceFilter(i, not flag(C_MountJournal.IsSourceChecked(i))) end }
		end
	end
	items[#items + 1] = { text = SOURCES, submenu = sources }
	HB.UI.ShowMenu(page.filter, items)
end

-- The search is the journal's own and the game's window never applies its box again: ours
-- applies its text while the page shows and hands the game's box text back when it hides.
-- blizzard: own-collections
local function gameSearch()
	local box = MountJournal and MountJournal.searchBox
	return box and HB.Readable(box:GetText(), "string") or ""
end

local function buildMounts(w, page)
	page.search = HB.UI.Input(page, LIST_W - 96, SEARCH)
	page.search:SetPoint("TOPLEFT", 0, 0)
	page.search:HookScript("OnTextChanged", function(self) C_MountJournal.SetSearch(self:GetText() or "") end)
	page.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	page.filter = HB.UI.Button(page, FILTER, 64, 20)
	page.filter:SetPoint("LEFT", page.search, "RIGHT", 4, 0)
	page.filter:SetScript("OnClick", function() filterMenu(page) end)
	page.reset = HB.UI.Button(page, "x", 20, 20)
	page.reset:SetPoint("LEFT", page.filter, "RIGHT", 4, 0)
	page.reset:SetScript("OnClick", function() C_MountJournal.SetDefaultFilters() end)
	page.reset:Hide()
	-- blizzard: own-collections
	if C_CVar.GetCVarBool("onlyShowCollectedItemsInJournal") then   -- one filter setting only: no filter
		C_MountJournal.SetDefaultFilters()
		page.filter:Hide()
		page.search:SetWidth(LIST_W)
	end
	page:HookScript("OnHide", function() C_MountJournal.SetSearch(gameSearch()) end)
	page.count = HB.Style.Text(page, 12)
	page.count:SetPoint("TOPLEFT", 2, -26)
	page.list = HB.UI.TreeList(page, { rowHeight = ROW, make = function(row) makeRow(w, row) end, fill = fillRow })
	page.list:SetPoint("TOPLEFT", 0, -44)
	page.list:SetPoint("BOTTOMLEFT", 0, 0)
	page.list:SetWidth(LIST_W)
	local right = CreateFrame("Frame", nil, page)
	right:SetPoint("TOPLEFT", LIST_W + 16, 0)
	right:SetPoint("BOTTOMRIGHT")
	page.none = HB.Style.Text(right, 14)
	page.none:SetPoint("CENTER")
	page.none:SetText(ERR_NO_RIDING_SKILL)
	page.info = CreateFrame("Frame", nil, right)
	page.info:SetAllPoints()
	page.icon = page.info:CreateTexture(nil, "ARTWORK")
	page.icon:SetSize(ICON, ICON)
	page.icon:SetPoint("TOPLEFT")
	page.name = HB.Style.Text(page.info, 16)
	page.name:SetPoint("LEFT", page.icon, "RIGHT", 8, 0)
	page.name:SetPoint("RIGHT")
	page.name:SetJustifyH("LEFT")
	page.new = HB.Style.Text(page.info, 10)
	page.new:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -2)
	page.new:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	page.new:SetText(NEW_CAPS)
	page.use = HB.UI.Button(right, MOUNT, 120, 22)
	page.use:SetPoint("BOTTOM")
	page.use:SetScript("OnClick", function() useMount(w, selected) end)
	page.use:SetMotionScriptsWhileDisabled(true)   -- the tooltip says why it is off, as the game's
	page.use:HookScript("OnEnter", useTooltip)
	page.use:HookScript("OnLeave", function() GameTooltip:Hide() end)
	page.lore = HB.Style.Text(page.info, 11)
	page.lore:SetPoint("BOTTOMLEFT", page.use, "TOPLEFT", -100, 10)
	page.lore:SetPoint("RIGHT")
	page.lore:SetJustifyH("LEFT")
	page.source = HB.Style.Text(page.info, 11)
	page.source:SetPoint("BOTTOMLEFT", page.lore, "TOPLEFT", 0, 8)
	page.source:SetPoint("RIGHT")
	page.source:SetJustifyH("LEFT")
	page.model = HB.Kit.Model(page.info)
	page.model:SetPoint("TOPLEFT", page.icon, "BOTTOMLEFT", 0, -8)
	page.model:SetPoint("BOTTOMRIGHT", page.source, "TOPRIGHT", 0, 8)
end

local PAINT = { mounts = paintMounts }
-- before a page paints on show: the mounts page's search is ours again (its hide hands it back)
local ENTER = { mounts = function(w) C_MountJournal.SetSearch(w.pages.mounts.search:GetText() or "") end }

local function showTab(w, key)
	w.tab = key
	for k, page in pairs(w.pages) do
		if k == key then page:Show() else page:Hide() end
	end
	for k, b in pairs(w.tabs) do b.highlight = k == key b:Paint() end
	ENTER[key](w)
	PAINT[key](w)
end

-- only the pages switched on have a tab
local function layoutTabs(w)
	local x = 10
	for _, t in ipairs(TABS) do
		local b = w.tabs[t.key]
		b:SetShown(tabOn(t.key))
		if tabOn(t.key) then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, -30)
			x = x + TAB_W + TAB_GAP
		end
	end
end

local function build(w)
	win = w
	w.pages, w.tabs = {}, {}
	for _, t in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, w)
		page:SetPoint("TOPLEFT", 10, -58)
		page:SetPoint("BOTTOMRIGHT", -10, 10)
		page:Hide()
		w.pages[t.key] = page
		local b = HB.UI.Button(w, t.label, TAB_W, 20)
		b:SetScript("OnClick", function() PlaySound(SOUNDKIT.UI_TOYBOX_TABS) showTab(w, t.key) end)
		w.tabs[t.key] = b
	end
	buildMounts(w, w.pages.mounts)
	-- blizzard: own-collections
	w:HookScript("OnHide", function() C_MountJournal.ClearRecentFanfares() end)
end

-- blizzard: own-collections
local function start(part)
	local function repaint()
		if win and win:IsShown() and win.tab == "mounts" then paintMounts(win) end
	end
	for _, e in ipairs({ "COMPANION_LEARNED", "COMPANION_UNLEARNED", "MOUNT_JOURNAL_USABILITY_CHANGED",
		"MOUNT_JOURNAL_SEARCH_UPDATED", "PLAYER_REGEN_ENABLED" }) do
		part:RegisterEvent(e, repaint)
	end
	part:RegisterEvent("COMPANION_UPDATE", function(kind) if kind == nil or kind == "MOUNT" then repaint() end end)
end

-- blizzard: own-collections
HB.OwnWindows.Register({
	id = "collections", kind = "keys", settings = { "owMounts" }, frame = "CollectionsJournal",
	addon = "Blizzard_Collections",
	title = COLLECTIONS, name = "Collections", posKey = "owCollectionsPos", size = { W, H },
	loaded = function() return C_AddOns.IsAddOnLoaded("Blizzard_Collections") end,
	load = function() return CollectionsJournal ~= nil end,
	bindings = { TOGGLECOLLECTIONS = "last", TOGGLECOLLECTIONSMOUNTJOURNAL = "mounts" },
	tabOf = function(w) return w.tab end,
	tabOn = tabOn,
	select = function(w, tab)
		if tab == "last" then tab = w.tab and tabOn(w.tab) and w.tab or firstOn() end
		showTab(w, tab)
	end,
	start = start, build = build,
	switched = layoutTabs,
	refresh = function(w)
		layoutTabs(w)
		showTab(w, w.tab and tabOn(w.tab) and w.tab or firstOn())
	end,
})
