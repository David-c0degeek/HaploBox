-- The collections window: HaploBox's own in place of the game's (Forever's Camelot
-- Blizzard_Collections: Shared Blizzard_Collections.lua, Mainline Blizzard_MountCollection.lua,
-- Classic Blizzard_PetCollection.lua, Mainline Blizzard_ToyBox.lua), each page on its own switch. The game's journal runs its
-- OnShow and OnHide (the micro buttons' state) tainted when add-on code opens or closes it, so
-- ours opens only from the collections keys (OwnWindows kind "keys"); the micro button keeps
-- the game's.
local HB = HaploBox

local W, H = 640, 480
local TAB_W, TAB_GAP = 90, 4
local LIST_W, ROW, ICON = 270, 40, 34
local TOYS_PER_PAGE, TOY_COLS, CELL_W, CELL_H, CELL_GAP = 18, 3, 200, 48, 4
local TABS = { { key = "mounts", label = MOUNTS, setting = "owMounts" },
	{ key = "pets", label = PET_JOURNAL, setting = "owPets" },
	{ key = "toys", label = TOY_BOX, setting = "owToys" } }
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
local card       -- the pet shown on the right: { petID (owned), speciesID }, as PetJournalPetCard
local win        -- ours, once built
local entering   -- a page is applying its journal state: the list updates that sends wait for its paint
local toyPage = 1          -- the toy page shown
local newToys = {}         -- toys learned this session, NEW until hovered (as the game's ToyBox.newToys)
local autoPageToy          -- a toy just learned: its page is shown next (ToyBox.autoPageToCollectedToyID)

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
local function num(v) return HB.Readable(v, "number") end
local function str(v) return HB.Readable(v, "string") end

-- ---------------------------------------------------------------- shared parts

-- a list row's common parts (the game's collection list buttons)
local function baseRow(row)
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
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 4)
	row.name:SetPoint("RIGHT", -34, 4)
	row.name:SetJustifyH("LEFT")
	row.new = HB.Style.Text(row, 10)
	row.new:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
	row.new:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	row.new:SetText(NEW_CAPS)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- a row's icon and name: desaturated, the red look of CollectionItemListButton_SetRedOverlayShown,
-- the icon's alpha, a grey name (not collected)
local function rowLook(row, desaturated, red, alpha, grey)
	row.icon:SetDesaturated(desaturated or red)
	if red then row.icon:SetVertexColor(UNUSABLE[1], UNUSABLE[2], UNUSABLE[3]) else row.icon:SetVertexColor(1, 1, 1) end
	row.icon:SetAlpha(alpha)
	row.tint:SetShown(red)
	if grey then row.name:SetTextColor(GRAY_FONT_COLOR:GetRGB()) else row.name:SetTextColor(NORMAL_FONT_COLOR:GetRGB()) end
end

-- puts a link in chat when there is one to put
local function insertLink(link)
	link = str(link)
	if link then ChatFrameUtil.InsertLink(link) end
end

-- The search box, the filter button and its reset above a page's list. The search and filters are
-- the journal's own, shared with the game's window, which never applies its search box again:
-- the page applies its text before it paints (page.enter) and gives the game's box text back,
-- and drops its new marks (fanfares) shown, when it hides.
-- api = { search = fn(text), gameBox = fn() the game's box or nil, menu = fn(page),
--   isDefault = fn(), setDefault = fn(), clearFanfares = fn() or nil, enter = fn() or nil (first) }
-- blizzard: own-collections
local function searchRow(page, api)
	page.api = api
	page.search = HB.UI.Input(page, LIST_W - 96, SEARCH)
	page.search:SetPoint("TOPLEFT", 0, 0)
	page.search:HookScript("OnTextChanged", function(self) api.search(self:GetText() or "") end)
	page.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	page.filter = HB.UI.Button(page, FILTER, 64, 20)
	page.filter:SetPoint("LEFT", page.search, "RIGHT", 4, 0)
	page.filter:SetScript("OnClick", function() api.menu(page) end)
	page.reset = HB.UI.Button(page, "x", 20, 20)
	page.reset:SetPoint("LEFT", page.filter, "RIGHT", 4, 0)
	page.reset:SetScript("OnClick", function() api.setDefault() end)
	page.reset:Hide()
	-- one filter setting only: no filter, and the journal's defaults once the page is first used
	-- (as the game's journal sets them when it loads)
	local defaults = C_CVar.GetCVarBool("onlyShowCollectedItemsInJournal")
	if defaults then
		page.filter:Hide()
		page.search:SetWidth(LIST_W)
	end
	page.enter = function()
		if api.enter then api.enter() end
		if defaults then
			defaults = false
			api.setDefault()
		end
		api.search(page.search:GetText() or "")
	end
	page:HookScript("OnHide", function()
		local box = api.gameBox()
		api.search(box and str(box:GetText()) or "")
		if api.clearFanfares then api.clearFanfares() end
	end)
	page.count = HB.Style.Text(page, 12)
	page.count:SetPoint("TOPLEFT", 2, -26)
end

local function paintReset(page)
	if page.filter:IsShown() then page.reset:SetShown(not flag(page.api.isDefault())) end
end

-- the list under the search row
local function listOf(page, make, fill)
	page.list = HB.UI.TreeList(page, { rowHeight = ROW, make = make, fill = fill })
	page.list:SetPoint("TOPLEFT", 0, -44)
	page.list:SetPoint("BOTTOMLEFT", 0, 0)
	page.list:SetWidth(LIST_W)
end

-- The right side: page.none (nothing to show), page.info (icon, name, sub-name, NEW, model) and
-- the use button, whose tooltip is tip() = its line, its error or nil.
local function detailPane(page, use, tip)
	local right = CreateFrame("Frame", nil, page)
	right:SetPoint("TOPLEFT", LIST_W + 16, 0)
	right:SetPoint("BOTTOMRIGHT")
	page.none = HB.Style.Text(right, 14)
	page.none:SetPoint("CENTER")
	page.info = CreateFrame("Frame", nil, right)
	page.info:SetAllPoints()
	page.icon = page.info:CreateTexture(nil, "ARTWORK")
	page.icon:SetSize(ICON, ICON)
	page.icon:SetPoint("TOPLEFT")
	page.star = page.info:CreateTexture(nil, "OVERLAY")
	page.star:SetAtlas("PetJournal-FavoritesIcon", true)
	page.star:SetPoint("TOPLEFT", page.icon, "TOPLEFT", -6, 6)
	page.star:Hide()
	page.name = HB.Style.Text(page.info, 16)
	page.name:SetPoint("TOPLEFT", page.icon, "TOPRIGHT", 8, 0)
	page.name:SetPoint("RIGHT")
	page.name:SetJustifyH("LEFT")
	page.sub = HB.Style.Text(page.info, 11)
	page.sub:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -2)
	page.sub:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	page.new = HB.Style.Text(page.info, 10)
	page.new:SetPoint("BOTTOMLEFT", page.icon, "BOTTOMRIGHT", 8, 0)
	page.new:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	page.new:SetText(NEW_CAPS)
	page.use = HB.UI.Button(right, "", 120, 22)
	page.use:SetPoint("BOTTOM")
	page.use:SetScript("OnClick", use)
	page.use:SetMotionScriptsWhileDisabled(true)   -- the tooltip says why it is off, as the game's
	page.use:HookScript("OnEnter", function(b)
		local line, err = tip()
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		GameTooltip:SetText(b:GetText(), HIGHLIGHT_FONT_COLOR:GetRGB())
		local r, g, bl = NORMAL_FONT_COLOR:GetRGB()
		GameTooltip:AddLine(line, r, g, bl, true)
		err = str(err)
		if err then
			r, g, bl = RED_FONT_COLOR:GetRGB()
			GameTooltip:AddLine(err, r, g, bl, true)
		end
		GameTooltip:Show()
	end)
	page.use:HookScript("OnLeave", function() GameTooltip:Hide() end)
	page.model = HB.Kit.Model(page.info)
	return right
end

-- the same creature keeps its view (turn, zoom), as the game's list updates skip the display
local function showCreature(page, display)
	if not display then page.model:Hide()
	elseif display ~= page.model.creature or not page.model:IsShown() then page.model:SetCreature(display) end
end

-- ---------------------------------------------------------------- mounts

-- one displayed mount as MountJournal_InitMountButton reads it; nil when the game keeps its
-- name, ID or spell from us (the tooltip and the link need the spell)
-- blizzard: own-collections
local function displayed(index)
	local name, spellID, icon, active, usable, _, favorite, factionOnly, faction, _, collected, mountID, steady =
		C_MountJournal.GetDisplayedMountInfo(index)
	name, mountID, spellID = str(name), num(mountID), num(spellID)
	if not (name and mountID and spellID) then return nil end
	return { index = index, name = name, mountID = mountID, spellID = spellID,
		icon = num(icon), active = flag(active), usable = flag(usable), favorite = flag(favorite),
		faction = flag(factionOnly) and num(faction) or nil, collected = flag(collected),
		steady = flag(steady), fanfare = flag(C_MountJournal.NeedsFanfare(mountID)) }
end

-- the collected mounts not hidden on this character, as MountJournal_UpdateMountList counts them;
-- nil when there are none at all (the game's no-mounts message)
-- blizzard: own-collections
local function owned()
	if (num(C_MountJournal.GetNumMounts()) or 0) < 1 then return nil end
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
	display = num(display)
	if display then return display end
	local all = HB.Readable(C_MountJournal.GetMountAllCreatureDisplayInfoByID(id), "table")
	return all and all[1] and num(all[1].creatureDisplayID)
end

-- the right side, as MountJournal_UpdateMountDisplay
-- blizzard: own-collections
local function paintMountDetail(page, count)
	local id = selected
	local name, _, icon, active, usable
	if id then name, _, icon, active, usable = C_MountJournal.GetMountInfoByID(id) end
	name = str(name)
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
	page.icon:SetTexture(fanfare and FANFARE_ICON or num(icon))
	page.new:SetShown(fanfare)
	page.source:SetText(str(source) or "")
	page.lore:SetText(str(description) or "")
	showCreature(page, displayOf(id, display))
	page.use:SetText(fanfare and UNWRAP or flag(active) and BINDING_NAME_DISMOUNT or MOUNT)
	page.use:SetEnabled(fanfare or flag(usable))
end

-- the list and the right side, as MountJournal_FullUpdate: the first mount is picked when none is
-- blizzard: own-collections
local function paintMounts(w)
	local page = w.pages.mounts
	local nodes = {}
	for i = 1, num(C_MountJournal.GetNumDisplayedMounts()) or 0 do
		local m = displayed(i)
		if m then nodes[#nodes + 1] = { key = m.mountID, mount = m } end
	end
	if not selected and nodes[1] then selected = nodes[1].mount.mountID end
	local count = owned()
	page.count:SetText(TOTAL_MOUNTS .. ": " .. (count or 0))
	paintReset(page)
	page.list:SetNodes(nodes)
	paintMountDetail(page, count)
end

-- a row as MountJournal_InitMountButton: usable (or new) plain; collected but unusable red;
-- not collected faded
local function fillMount(row, node)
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
	local plain = m.usable or m.fanfare
	local red = not plain and m.collected
	rowLook(row, not plain, red, plain and 1 or red and 0.75 or 0.25, not (plain or red))
end

-- the displayed index that shows this mount now (a search or filter may have moved it)
-- blizzard: own-collections
local function indexOf(mountID)
	for i = 1, num(C_MountJournal.GetNumDisplayedMounts()) or 0 do
		if num(select(12, C_MountJournal.GetDisplayedMountInfo(i))) == mountID then return i end
	end
end

-- dismount, open a new one, or summon, as MountJournalMountButton_UseMount (without the
-- unwrap animation)
-- blizzard: own-collections
local function useMount(w, id)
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

-- the right-click menu of a collected mount, as the game's CreateContextMenu
-- blizzard: own-collections
local function mountMenu(w, row)
	local m = row.node.mount
	if not m.collected then return end
	local id = m.mountID
	local text, disabled
	if m.fanfare then text = UNWRAP
	elseif m.active then text = BINDING_NAME_DISMOUNT
	else text, disabled = MOUNT, not m.usable end
	local items = { { text = text, disabled = disabled, pick = function()
		if m.fanfare then selected = id end
		useMount(w, id)
	end } }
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

-- a click links (the spell's name into the macro being written), else picks the mount, as
-- MountListItem_OnClick
-- blizzard: own-collections
local function clickMount(w, row, button)
	if button == "RightButton" then mountMenu(w, row) return end
	local m = row.node.mount
	if IsModifiedClick("CHATLINK") then
		if MacroFrame and MacroFrame:IsShown() then insertLink(C_Spell.GetSpellName(m.spellID))
		else insertLink(C_MountJournal.GetMountLink(m.spellID)) end
		return
	end
	if m.mountID == selected then return end
	selected = m.mountID
	paintMounts(w)
end

-- blizzard: own-collections
local function makeMount(w, row)
	baseRow(row)
	row.faction = row:CreateTexture(nil, "ARTWORK")
	row.faction:SetPoint("RIGHT", -4, 0)
	row.steady = HB.Style.Text(row, 10)
	row.steady:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
	row.steady:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	row.steady:SetText(MOUNT_JOURNAL_STEADY_FLIGHT_ONLY)
	row:SetScript("OnClick", function(self, button) clickMount(w, self, button) end)
	-- a collected mount goes to the cursor, as the game's drag button (disabled while not collected)
	row:SetScript("OnDragStart", function(self)
		local m = self.node.mount
		if m.collected or m.usable or m.fanfare then C_MountJournal.Pickup(m.index) end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetMountBySpellID(self.node.mount.spellID)
	end)
end

-- the filter menu, as MountJournal_InitFilterButton; a change comes back as
-- MOUNT_JOURNAL_SEARCH_UPDATED, which repaints
-- blizzard: own-collections
local function mountFilter(page)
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
	for i = 1, num(C_PetJournal.GetNumPetSources()) or 0 do
		if flag(C_MountJournal.IsValidSourceFilter(i)) then
			sources[#sources + 1] = { text = _G["BATTLE_PET_SOURCE_" .. i] or "",
				checked = function() return flag(C_MountJournal.IsSourceChecked(i)) end,
				toggle = function() C_MountJournal.SetSourceFilter(i, not flag(C_MountJournal.IsSourceChecked(i))) end }
		end
	end
	items[#items + 1] = { text = SOURCES, submenu = sources }
	HB.UI.ShowMenu(page.filter, items)
end

-- blizzard: own-collections
local function buildMounts(w, page)
	searchRow(page, { search = function(text) C_MountJournal.SetSearch(text) end, menu = mountFilter,
		gameBox = function() return MountJournal and MountJournal.searchBox end,
		isDefault = function() return C_MountJournal.IsUsingDefaultFilters() end,
		setDefault = function() C_MountJournal.SetDefaultFilters() end,
		clearFanfares = function() C_MountJournal.ClearRecentFanfares() end })
	listOf(page, function(row) makeMount(w, row) end, fillMount)
	local right = detailPane(page, function() useMount(w, selected) end, function()
		local id = selected
		local fanfare = id and flag(C_MountJournal.NeedsFanfare(id))
		return fanfare and MOUNT_UNWRAP_TOOLTIP or MOUNT_SUMMON_TOOLTIP,
			id and select(2, C_MountJournal.GetMountUsabilityByID(id, true))
	end)
	page.none:SetText(ERR_NO_RIDING_SKILL)
	page.lore = HB.Style.Text(page.info, 11)
	page.lore:SetPoint("BOTTOMLEFT", page.use, "TOPLEFT", -100, 10)
	page.lore:SetPoint("RIGHT", right)
	page.lore:SetJustifyH("LEFT")
	page.source = HB.Style.Text(page.info, 11)
	page.source:SetPoint("BOTTOMLEFT", page.lore, "TOPLEFT", 0, 8)
	page.source:SetPoint("RIGHT", right)
	page.source:SetJustifyH("LEFT")
	page.model:SetPoint("TOPLEFT", page.icon, "BOTTOMLEFT", 0, -8)
	page.model:SetPoint("BOTTOMRIGHT", page.source, "TOPRIGHT", 0, 8)
end

-- ---------------------------------------------------------------- pets

-- the game links battle pets by GUID where battle pets exist (BATTLEPETS_SUPPORTED)
-- blizzard: own-collections
local function battlePets() return GetClassicExpansionLevel() >= LE_EXPANSION_MISTS_OF_PANDARIA end

-- one listed pet as PetJournal_InitPetButton reads it; nil when the game keeps its name or
-- species from us, or an owned pet's GUID (every action on an owned pet needs it)
-- blizzard: own-collections
local function petAt(index)
	local petID, speciesID, isOwned, customName, _, favorite, revoked, name, icon = C_PetJournal.GetPetInfoByIndex(index)
	speciesID, name, petID, isOwned = num(speciesID), str(name), str(petID), flag(isOwned)
	if not (speciesID and name) or (isOwned and not petID) then return nil end
	local p = { index = index, speciesID = speciesID, owned = isOwned, petID = isOwned and petID or nil,
		name = str(customName) or name, favorite = flag(favorite), revoked = flag(revoked), icon = num(icon) }
	if p.petID then
		p.fanfare = flag(C_PetJournal.PetNeedsFanfare(p.petID))
		if not p.revoked then
			-- only a pet you can never summon gets the red look
			p.foreign = num(select(2, C_PetJournal.GetPetSummonInfo(p.petID))) == Enum.PetJournalError.InvalidFaction
		end
	end
	return p
end

-- the card's pet in this row: an owned one by GUID, one not owned by species (PetJournal_FindPetCardIndex)
local function isCard(p)
	if not card then return false end
	if card.petID then return p.petID == card.petID end
	return not p.owned and p.speciesID == card.speciesID
end

-- the card, as PetJournal_UpdatePetCard and PetJournal_UpdateSummonButtonState
-- blizzard: own-collections
local function paintPetCard(page)
	page.none:SetShown(card == nil)
	page.info:SetShown(card ~= nil)
	local id = card and card.petID
	if card then
		local customName, displayID, favorite, name, icon, source, description, tradable, unique
		local _
		if id then
			_, customName, _, _, _, displayID, favorite, name, icon, _, _, source, description, _, _, tradable, unique =
				C_PetJournal.GetPetInfoByPetID(id)
		else
			name, icon, _, _, source, description, _, _, tradable, unique, _, displayID =
				C_PetJournal.GetPetInfoBySpeciesID(card.speciesID)
		end
		name, customName = str(name), str(customName)
		local fanfare = id ~= nil and flag(C_PetJournal.PetNeedsFanfare(id))
		page.star:SetShown(flag(favorite))
		page.name:SetText(customName or name or "")
		page.sub:SetText(name or "")
		page.sub:SetShown(customName ~= nil)
		page.new:SetShown(fanfare)
		page.icon:SetTexture(fanfare and FANFARE_ICON or num(icon))
		description = str(description)
		page.tip = { name = name, source = str(source), tradable = flag(tradable), unique = flag(unique),
			description = description and description ~= "" and ('"' .. description .. '"') or nil }
		showCreature(page, num(displayID))
	else
		page.model:Hide()
	end
	local fanfare = id ~= nil and flag(C_PetJournal.PetNeedsFanfare(id))
	page.use:SetEnabled(id ~= nil and (flag(C_PetJournal.PetIsSummonable(id)) or fanfare))
	if id and flag(C_PetJournal.IsCurrentlySummoned(id)) then page.use:SetText(PET_DISMISS)
	elseif fanfare then page.use:SetText(UNWRAP)
	else page.use:SetText(BATTLE_PET_SUMMON) end
end

-- blizzard: own-collections
local function paintPets(w)
	local page = w.pages.pets
	local nodes = {}
	for i = 1, num(C_PetJournal.GetNumPets()) or 0 do
		local p = petAt(i)
		if p then nodes[#nodes + 1] = { key = i, pet = p } end
	end
	if not card and nodes[1] then card = { petID = nodes[1].pet.petID, speciesID = nodes[1].pet.speciesID } end
	page.count:SetText(BATTLE_PETS_TOTAL_PETS .. ": " .. (num(select(2, C_PetJournal.GetNumPets())) or 0))
	paintReset(page)
	page.list:SetNodes(nodes)
	paintPetCard(page)
end

-- a row as PetJournal_InitPetButton: owned plain, revoked desaturated, another faction's red,
-- not owned desaturated and grey; the summoned one marked; its cooldown
-- blizzard: own-collections
local function fillPet(row, node)
	local p = node.pet
	row.name:SetText(p.name)
	row.icon:SetTexture(p.fanfare and FANFARE_ICON or p.icon)
	row.new:SetShown(p.fanfare == true)
	row.favorite:SetShown(p.favorite)
	rowLook(row, not p.owned or p.revoked, p.foreign == true, 1, not p.owned)
	row.active:SetShown(p.petID ~= nil and p.petID == str(C_PetJournal.GetSummonedPetGUID()))
	row.selected:SetShown(isCard(p))
	row.cooldown:Clear()
	if p.petID then
		local start, duration, enable = C_PetJournal.GetPetCooldownByGUID(p.petID)
		if num(start) then CooldownFrame_Set(row.cooldown, start, duration, enable) end
	end
end

-- open a new pet (without the game's unwrap animation)
-- blizzard: own-collections
local function unwrapPet(w, id)
	card = { petID = id, speciesID = num((C_PetJournal.GetPetInfoByPetID(id))) }
	C_PetJournal.ClearFanfare(id)
	paintPets(w)
end

-- dismiss, open or summon the card's pet, as PetJournalSummonButton_OnClick
-- blizzard: own-collections
local function usePet(w)
	local id = card and card.petID
	if not id then return end
	if flag(C_PetJournal.IsCurrentlySummoned(id)) then
		C_PetJournal.DismissSummonedPet(id)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		return
	end
	if flag(C_PetJournal.PetNeedsFanfare(id)) then unwrapPet(w, id) else C_PetJournal.SummonPetByGUID(id) end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
end

-- the right-click menu of an owned pet, as the game's CreateContextMenu
-- blizzard: own-collections
local function petMenu(w, row)
	local id = row.node.pet.petID
	if not id then return end
	local items = {}
	if flag(C_PetJournal.PetNeedsFanfare(id)) then
		items[1] = { text = UNWRAP, pick = function() unwrapPet(w, id) end }
	else
		local free = not flag(C_PetJournal.PetIsRevoked(id)) and not flag(C_PetJournal.PetIsLockedForConvert(id))
		if free then
			items[#items + 1] = { text = flag(C_PetJournal.IsCurrentlySummoned(id)) and PET_DISMISS or BATTLE_PET_SUMMON,
				disabled = not flag(C_PetJournal.PetIsSummonable(id)), pick = function() C_PetJournal.SummonPetByGUID(id) end }
		end
		local favorite = flag(C_PetJournal.PetIsFavorite(id))
		if favorite or free then
			items[#items + 1] = { text = favorite and BATTLE_PET_UNFAVORITE or BATTLE_PET_FAVORITE,
				disabled = not flag(C_PetJournal.IsJournalUnlocked()),
				pick = function() C_PetJournal.SetFavorite(id, favorite and 0 or 1) end }
		end
	end
	if #items > 0 then HB.UI.ShowMenu(row, items, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40 }) end
end

-- link, spell target, cursor drop or pick, as PetJournalListItem_OnClick
-- blizzard: own-collections
local function clickPet(w, row, button)
	local p = row.node.pet
	if IsModifiedClick("CHATLINK") then
		if MacroFrame and MacroFrame:IsShown() then return end   -- the game puts nothing in a macro
		if p.petID and battlePets() then insertLink(C_PetJournal.GetBattlePetLink(p.petID))
		else insertLink(C_PetJournal.GetNonBattlePetLinkByIndex(p.index)) end
	elseif button == "RightButton" then
		if p.owned then petMenu(w, row) end
	elseif SpellIsTargeting() then
		if p.petID then C_PetJournal.SpellTargetBattlePet(p.petID) end
	elseif GetCursorInfo() == "battlepet" then
		ClearCursor()
	else
		card = { petID = p.petID, speciesID = p.speciesID }
		paintPets(w)
	end
end

-- blizzard: own-collections
local function makePet(w, row)
	baseRow(row)
	row.cooldown = CreateFrame("Cooldown", nil, row, "CooldownFrameTemplate")
	row.cooldown:SetAllPoints(row.icon)
	row:SetScript("OnClick", function(self, button) clickPet(w, self, button) end)
	row:SetScript("OnDragStart", function(self)
		local p = self.node.pet
		if p.petID and not p.revoked then C_PetJournal.PickupPet(p.petID) end
	end)
	row:SetScript("OnEnter", function(self)
		local id = self.node.pet.petID
		if not id then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetCompanionPet(id)
		GameTooltip:Show()
	end)
end

-- the filter menu, as PetJournal_InitFilterDropdown on Camelot: collected and not collected; a
-- change comes back as PET_JOURNAL_LIST_UPDATE
-- blizzard: own-collections
local function petFilter(page)
	local function box(text, which)
		return { text = text, checked = function() return flag(C_PetJournal.IsFilterChecked(which)) end,
			toggle = function() C_PetJournal.SetFilterChecked(which, not flag(C_PetJournal.IsFilterChecked(which))) end }
	end
	HB.UI.ShowMenu(page.filter, { box(COLLECTED, LE_PET_JOURNAL_FILTER_COLLECTED),
		box(NOT_COLLECTED, LE_PET_JOURNAL_FILTER_NOT_COLLECTED) })
end

-- the card's tooltip, as PetJournalPetCard's: only with a source
-- blizzard: own-collections
local function cardTip(owner, page)
	local t = page.tip
	if not (t and t.source and t.source ~= "") then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(t.name or "", 1, 1, 1)
	GameTooltip:AddLine(t.source, 1, 1, 1, true)
	if not t.tradable then GameTooltip:AddLine(BATTLE_PET_NOT_TRADABLE, 1, 0.1, 0.1, true) end
	if t.unique then GameTooltip:AddLine(ITEM_UNIQUE, 1, 1, 1, true) end
	if t.description then GameTooltip:AddLine(t.description, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true) end
	GameTooltip:Show()
end

-- blizzard: own-collections
local function buildPets(w, page)
	searchRow(page, { search = function(text) C_PetJournal.SetSearchFilter(text) end, menu = petFilter,
		gameBox = function() return PetJournal and PetJournal.searchBox end,
		isDefault = function() return C_PetJournal.IsUsingDefaultFilters() end,
		setDefault = function() C_PetJournal.SetDefaultFilters() end,
		clearFanfares = function() C_PetJournal.ClearRecentFanfares() end })
	listOf(page, function(row) makePet(w, row) end, fillPet)
	detailPane(page, function() usePet(w) end, function()
		local id = card and card.petID
		local fanfare = id and flag(C_PetJournal.PetNeedsFanfare(id))
		return fanfare and BATTLE_PETS_UNWRAP_TOOLTIP or BATTLE_PETS_SUMMON_TOOLTIP,
			id and select(3, C_PetJournal.GetPetSummonInfo(id))
	end)
	page.none:SetText(PET_JOURNAL_CARD_NAME_DEFAULT)
	page.hover = CreateFrame("Frame", nil, page.info)
	page.hover:SetPoint("TOPLEFT", page.icon)
	page.hover:SetPoint("BOTTOMRIGHT", page.name, "BOTTOMRIGHT", 0, -16)
	page.hover:SetScript("OnEnter", function(self) cardTip(self, page) end)
	page.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	page.model:SetPoint("TOPLEFT", page.icon, "BOTTOMLEFT", 0, -24)
	page.model:SetPoint("BOTTOMRIGHT", page.use, "TOPRIGHT", 100, 10)
end

-- ---------------------------------------------------------------- toys

-- one toy on the page as ToySpellButton_UpdateButton reads it; nil for an empty cell or one
-- the game keeps from us
-- blizzard: own-collections
local function toyAt(index)
	local id = num(C_ToyBox.GetToyFromIndex(index))
	if not id or id == -1 then return nil end
	local itemID, name, icon, favorite, fanfare = C_ToyBox.GetToyInfo(id)
	name = str(name)
	if num(itemID) == nil or name == nil then return nil end
	fanfare = flag(fanfare)
	if fanfare then newToys[id] = true end   -- a new toy to open is new too
	return { id = id, name = name ~= "" and name or tostring(id), icon = num(icon), favorite = flag(favorite),
		fanfare = fanfare, owned = flag(PlayerHasToy(id)) }
end

local function toyPages() return 1 + math.floor(math.max((num(C_ToyBox.GetNumFilteredToys()) or 0) - 1, 0) / TOYS_PER_PAGE) end

-- what a click on an owned toy does (UseToy through the secure "toy" action); Shift and Ctrl
-- clicks link or do nothing (the cell's PostClick), the right button opens the menu
local function toyAttrs(t)
	if not t.owned or t.fanfare then return nil end
	return { type1 = "toy", toy = t.id, ["shift-type1"] = "none", ["ctrl-type1"] = "none" }
end

-- the cooldown, as CollectionsSpellButton_UpdateCooldown
-- blizzard: own-collections
local function toyCooldown(cell)
	local t = cell.toy
	cell.cooldown:Clear()
	if not t or t.fanfare then return end
	local info = HB.Readable(C_Spell.GetItemCooldown(t.id), "table")
	if info and num(info.startTime) then CooldownFrame_Set(cell.cooldown, info.startTime, info.duration, info.isEnabled) end
end

-- a cell: collected gold, not collected desaturated and dim; NEW; the favourite star
-- blizzard: own-collections
local function fillToy(cell, t)
	cell.toy = t
	cell:SetShown(t ~= nil)
	if not t then return end
	cell.name:SetText(t.name)
	cell.icon:SetTexture(t.fanfare and FANFARE_ICON or t.icon)
	cell.icon:SetDesaturated(not (t.owned or t.fanfare))
	if t.owned or t.fanfare then cell.name:SetTextColor(1, 0.82, 0) else cell.name:SetTextColor(0.33, 0.27, 0.20) end
	cell.new:SetShown(newToys[t.id] == true)
	cell.favorite:SetShown(t.favorite and not t.fanfare)
	toyCooldown(cell)
end

-- the page, as ToyBox_UpdatePages, ToyBox_UpdateProgress and ToyBox_UpdateButtons; the
-- secure buttons follow (and wait for the end of combat)
-- blizzard: own-collections
local function paintToys(w)
	local page = w.pages.toys
	local pages = toyPages()
	if autoPageToy then
		for i = 1, num(C_ToyBox.GetNumFilteredToys()) or 0 do
			if num(C_ToyBox.GetToyFromIndex(i)) == autoPageToy then toyPage = math.floor((i - 1) / TOYS_PER_PAGE) + 1 end
		end
		autoPageToy = nil
	end
	toyPage = math.max(1, math.min(toyPage, pages))
	for k, cell in ipairs(page.cells) do
		local t = toyAt((toyPage - 1) * TOYS_PER_PAGE + k)
		fillToy(cell, t)
		if page.layer then
			local a = t and toyAttrs(t)
			if a then page.layer:Set(cell, a, page.grid) else page.layer:Clear(cell) end
		end
	end
	if page.layer then page.layer:Dirty() end
	page.count:SetText(TOTAL_TOYS .. ": " .. (num(C_ToyBox.GetNumLearnedDisplayedToys()) or 0))
	page.pageText:SetFormattedText(PAGE_NUMBER, toyPage)
	page.prev:SetEnabled(toyPage > 1)
	page.next:SetEnabled(toyPage < pages)
	paintReset(page)
end

local function turnToys(w, delta)
	local was = toyPage
	toyPage = math.max(1, math.min(toyPage + delta, toyPages()))
	if toyPage == was then return end
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
	paintToys(w)
end

-- the favourite of an owned toy, as ToySpellButton_CreateContextMenu
-- blizzard: own-collections
local function toyMenu(w, cell)
	local id = cell.toy.id
	local favorite = flag(C_ToyBox.GetIsFavorite(id))
	HB.UI.ShowMenu(cell, { { text = favorite and BATTLE_PET_UNFAVORITE or BATTLE_PET_FAVORITE, pick = function()
		C_ToyBox.SetIsFavorite(id, not favorite)
		paintToys(w)
	end } }, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40 })
end

-- every click ends here (the secure button passes its PostClick on): link, the menu, or open
-- a new toy (without the game's unwrap animation); a plain click on an owned toy was its use
-- blizzard: own-collections
local function clickToy(w, cell, button)
	local t = cell.toy
	if not t then return end
	if IsModifiedClick("CHATLINK") then insertLink(C_ToyBox.GetToyLink(t.id))
	elseif button == "RightButton" then
		if t.owned then toyMenu(w, cell) end
	elseif t.fanfare then
		newToys[t.id] = nil
		C_ToyBoxInfo.ClearFanfare(t.id)
		paintToys(w)
	end
end

-- blizzard: own-collections
local function makeToy(w, grid, k)
	local cell = CreateFrame("Button", nil, grid)
	cell:SetSize(CELL_W, CELL_H)
	local col, row = (k - 1) % TOY_COLS, math.floor((k - 1) / TOY_COLS)
	cell:SetPoint("TOPLEFT", grid, "TOPLEFT", col * (CELL_W + CELL_GAP), -row * (CELL_H + CELL_GAP))
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetSize(ICON + 6, ICON + 6)
	cell.icon:SetPoint("LEFT", 2, 0)
	cell.cooldown = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
	cell.cooldown:SetAllPoints(cell.icon)
	cell.favorite = cell:CreateTexture(nil, "OVERLAY")
	cell.favorite:SetAtlas("PetJournal-FavoritesIcon", true)
	cell.favorite:SetPoint("TOPLEFT", cell.icon, "TOPLEFT", -6, 6)
	cell.name = HB.Style.Text(cell, 11)
	cell.name:SetPoint("LEFT", cell.icon, "RIGHT", 6, 0)
	cell.name:SetPoint("RIGHT", -2, 0)
	cell.name:SetJustifyH("LEFT")
	cell.new = HB.Style.Text(cell, 10)
	cell.new:SetPoint("BOTTOMLEFT", cell.icon, "BOTTOMRIGHT", 6, 0)
	cell.new:SetTextColor(GREEN_FONT_COLOR:GetRGB())
	cell.new:SetText(NEW_CAPS)
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cell:RegisterForDrag("LeftButton")
	cell:SetScript("PostClick", function(self, button) clickToy(w, self, button) end)
	cell:SetScript("OnDragStart", function(self) if self.toy then C_ToyBox.PickupToyBoxItem(self.toy.id) end end)
	-- the tooltip; a new toy that is open is no longer new once seen, as ToySpellButton_OnEnter
	cell:SetScript("OnEnter", function(self)
		local t = self.toy
		if not t then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetToyByItemID(t.id)
		if newToys[t.id] and not t.fanfare then
			newToys[t.id] = nil
			self.new:Hide()
		end
	end)
	cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return cell
end

-- the filter menu, as ToyBox_InitFilterDropdown; every change repaints, as its update callback
-- blizzard: own-collections
local function toyFilter(page)
	local w = page:GetParent()
	local function box(text, get, set)
		return { text = text, checked = function() return flag(get()) end,
			toggle = function() set(not flag(get())) paintToys(w) end }
	end
	local function all(fn)
		return { { text = CHECK_ALL, toggle = function() fn(true) paintToys(w) end },
			{ text = UNCHECK_ALL, toggle = function() fn(false) paintToys(w) end } }
	end
	local sources = all(C_ToyBox.SetAllSourceTypeFilters)
	for i = 1, num(C_PetJournal.GetNumPetSources()) or 0 do
		if flag(C_ToyBoxInfo.IsToySourceValid(i)) then
			sources[#sources + 1] = box(_G["BATTLE_PET_SOURCE_" .. i] or "",
				function() return C_ToyBox.IsSourceTypeFilterChecked(i) end,
				function(v) C_ToyBox.SetSourceTypeFilter(i, v) end)
		end
	end
	local expansions = all(C_ToyBox.SetAllExpansionTypeFilters)
	for i = 1, num(GetNumExpansions()) or 0 do
		expansions[#expansions + 1] = box(_G["EXPANSION_NAME" .. (i - 1)] or "",
			function() return C_ToyBox.IsExpansionTypeFilterChecked(i) end,
			function(v) C_ToyBox.SetExpansionTypeFilter(i, v) end)
	end
	HB.UI.ShowMenu(page.filter, {
		box(COLLECTED, C_ToyBox.GetCollectedShown, C_ToyBox.SetCollectedShown),
		box(NOT_COLLECTED, C_ToyBox.GetUncollectedShown, C_ToyBox.SetUncollectedShown),
		-- usable only is the unusable filter turned round
		box(PET_JOURNAL_FILTER_USABLE_ONLY, function() return not flag(C_ToyBox.GetUnusableShown()) end,
			function(v) C_ToyBox.SetUnusableShown(not v) end),
		{ text = SOURCES, submenu = sources },
		{ text = EXPANSION_FILTER_TEXT, submenu = expansions },
	})
end

-- The secure buttons, made out of combat: a toys page first shown in combat is a grid to look
-- at until combat ends.
local function toyLayer(w)
	local page = w.pages.toys
	if page.layer or page.layerPending then return end
	local function make()
		page.layerPending = nil
		page.layer = HB.SecureLayer.Overlay(w, "HaploBoxOwnCollectionsToyLayer")
		if page:IsVisible() then paintToys(w) end
	end
	if InCombatLockdown() then
		page.layerPending = true
		HB.AfterCombat("ownCollectionsToys", make)
	else
		make()
	end
end

-- blizzard: own-collections
local function buildToys(w, page)
	local function repaint() if not entering and page:IsVisible() then paintToys(w) end end
	searchRow(page, { search = function(text) C_ToyBox.SetFilterString(text) repaint() end, menu = toyFilter,
		gameBox = function() return ToyBox and ToyBox.searchBox end,
		isDefault = function() return C_ToyBoxInfo.IsUsingDefaultFilters() end,
		setDefault = function() C_ToyBoxInfo.SetDefaultFilters() repaint() end,
		enter = function()
			toyLayer(w)
			C_ToyBox.ForceToyRefilter()
		end })
	page.grid = CreateFrame("Frame", nil, page)
	page.grid:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -44)
	page.grid:SetSize(TOY_COLS * CELL_W + (TOY_COLS - 1) * CELL_GAP, 6 * CELL_H + 5 * CELL_GAP)
	page.cells = {}
	for k = 1, TOYS_PER_PAGE do page.cells[k] = makeToy(w, page.grid, k) end
	page.prev = HB.UI.Button(page, "<", 24, 20)
	page.prev:SetPoint("BOTTOMRIGHT", -40, 0)
	page.prev:SetScript("OnClick", function() turnToys(w, -1) end)
	page.next = HB.UI.Button(page, ">", 24, 20)
	page.next:SetPoint("LEFT", page.prev, "RIGHT", 4, 0)
	page.next:SetScript("OnClick", function() turnToys(w, 1) end)
	page.pageText = HB.Style.Text(page, 12)
	page.pageText:SetPoint("RIGHT", page.prev, "LEFT", -8, 0)
	page:EnableMouseWheel(true)
	page:SetScript("OnMouseWheel", function(_, delta) turnToys(w, delta > 0 and -1 or 1) end)
	-- leaving the page takes its buttons away now, not at the next frame
	page:HookScript("OnHide", function() if page.layer and not page.layer:Locked() then page.layer:Sync() end end)
end

-- ---------------------------------------------------------------- the window

local PAINT = { mounts = paintMounts, pets = paintPets, toys = paintToys }

local function showTab(w, key)
	w.tab = key
	for k, page in pairs(w.pages) do
		if k == key then page:Show() else page:Hide() end
	end
	for k, b in pairs(w.tabs) do b.highlight = k == key b:Paint() end
	entering = true
	w.pages[key].enter()   -- the page's own search (and first defaults) again before it paints
	entering = false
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
		page:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -58)
		page:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -10, 10)
		page:Hide()
		w.pages[t.key] = page
		local b = HB.UI.Button(w, t.label, TAB_W, 20)
		b:SetScript("OnClick", function() PlaySound(SOUNDKIT.UI_TOYBOX_TABS) showTab(w, t.key) end)
		w.tabs[t.key] = b
	end
	buildMounts(w, w.pages.mounts)
	buildPets(w, w.pages.pets)
	buildToys(w, w.pages.toys)
end

-- blizzard: own-collections
local function start(part)
	local function repaint(key)
		if win and not entering and win:IsShown() and win.tab == key then PAINT[key](win) end
	end
	local function mounts() repaint("mounts") end
	local function pets() repaint("pets") end
	for _, e in ipairs({ "COMPANION_LEARNED", "COMPANION_UNLEARNED", "MOUNT_JOURNAL_USABILITY_CHANGED",
		"MOUNT_JOURNAL_SEARCH_UPDATED", "PLAYER_REGEN_ENABLED" }) do
		part:RegisterEvent(e, mounts)
	end
	part:RegisterEvent("COMPANION_UPDATE", function(kind)
		if kind == nil or kind == "MOUNT" then mounts() end
		if kind == "CRITTER" then pets() end
	end)
	part:RegisterEvent("PET_JOURNAL_LIST_UPDATE", pets)
	part:RegisterEvent("PET_JOURNAL_PET_DELETED", function(guid)
		if card and card.petID ~= nil and card.petID == str(guid) then card = nil end   -- the first pet instead
		pets()
	end)
	part:RegisterEvent("SPELL_UPDATE_COOLDOWN", function()
		if not (win and win:IsShown()) then return end
		if win.tab == "pets" then win.pages.pets.list:Layout() end
		if win.tab == "toys" then for _, cell in ipairs(win.pages.toys.cells) do toyCooldown(cell) end end
	end)
	-- a toy just learned is NEW and its page shown next, as ToyBox_OnEvent
	part:RegisterEvent("TOYS_UPDATED", function(itemID, isNew)
		itemID = num(itemID)
		if itemID and flag(isNew) then
			newToys[itemID] = true
			autoPageToy = itemID
		end
		repaint("toys")
	end)
end

-- blizzard: own-collections
HB.OwnWindows.Register({
	id = "collections", kind = "keys", settings = { "owMounts", "owPets", "owToys" }, frame = "CollectionsJournal",
	addon = "Blizzard_Collections",
	title = COLLECTIONS, name = "Collections", posKey = "owCollectionsPos", size = { W, H },
	loaded = function() return C_AddOns.IsAddOnLoaded("Blizzard_Collections") end,
	load = function() return CollectionsJournal ~= nil end,
	bindings = { TOGGLECOLLECTIONS = "last", TOGGLECOLLECTIONSMOUNTJOURNAL = "mounts", TOGGLECOLLECTIONSPETJOURNAL = "pets",
		TOGGLECOLLECTIONSTOYBOX = "toys" },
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
