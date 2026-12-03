-- Click-casting binding mode, set up from the spellbook: with the spellbook open,
-- hover a spell and click it with the mouse button and modifier keys that should cast
-- it on HaploBox's frames; the same click again removes it. Out of combat only.
-- HaploBox never changes Blizzard's spellbook: it reads which spell is under the
-- mouse and draws a layer of its own on top (keys and the mouse wheel pass through).
local HB = HaploBox

local BUTTON_N = { LeftButton = 1, RightButton = 2, MiddleButton = 3, Button4 = 4, Button5 = 5 }
local SHORT = { "L", "R", "M", "4", "5" }

local active = false
local overlay, toggle   -- overlay: a holder for our click targets and the banner, no mouse
local hits = {}         -- one click target of ours over each castable spell on the page
local hookedPages, hookedBook = nil, false

local function book() local f = PlayerSpellsFrame return f and f.SpellBookFrame end
local function pages() local b = book() return b and b.PagedSpellsFrame end
local function bookShown()
	local b = book()
	return b ~= nil and PlayerSpellsFrame:IsShown() and b:IsShown()
end

local function heldMods()
	local s = ""
	if IsAltKeyDown and IsAltKeyDown() then s = s .. "alt-" end
	if IsControlKeyDown and IsControlKeyDown() then s = s .. "ctrl-" end
	if IsShiftKeyDown and IsShiftKeyDown() then s = s .. "shift-" end
	return s
end

-- the castable spell a spellbook item shows: name and ID, or nil (passive, not
-- learned, another spec, a flyout or anything that is not a spell)
local function spellOf(item)
	local info = item and item.spellBookItemInfo
	if type(info) ~= "table" or item.isUnlearned or item.isOffSpec or info.isPassive then return nil end
	local T = Enum and Enum.SpellBookItemType
	if T and T.Spell ~= nil and info.itemType ~= T.Spell then return nil end
	local id = info.spellID
	if type(id) ~= "number" or HB.secret(id) then return nil end
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or info.name
	if type(name) ~= "string" or HB.secret(name) or name == "" then return nil end
	return name, id
end

-- the spellbook items on the open page
local function items()
	local out, p = {}, pages()
	if not (p and p.EnumerateFrames) then return out end
	pcall(function()
		for _, f in p:EnumerateFrames() do
			if f.spellBookItemInfo and f:IsShown() then out[#out + 1] = f end
		end
	end)
	return out
end

local function shortOf(e)
	return e.mods:gsub("alt%-", "A-"):gsub("ctrl%-", "C-"):gsub("shift%-", "S-") .. SHORT[e.button]
end

local onMouseDown, refreshLabels

-- the spell under a click target now: the game may have put another spell in that
-- item frame since we placed the target, so it is read again every time
local function current(hit)
	local item = hit.item
	if not (item and item:IsShown()) then return nil end
	return spellOf(item)
end

local function onEnter(hit)
	local _, id = current(hit)
	if not id then refreshLabels() return end
	if not GameTooltip then return end
	GameTooltip:SetOwner(hit, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(id)
	GameTooltip:Show()
end
local function onLeave() if GameTooltip then GameTooltip:Hide() end end

local function hitFrame(n)
	local h = hits[n]
	if h then return h end
	h = CreateFrame("Button", "HaploBoxClickBindSpell" .. n, overlay)
	h:EnableMouse(true)
	h:SetScript("OnMouseDown", onMouseDown)
	h:SetScript("OnEnter", onEnter)
	h:SetScript("OnLeave", onLeave)
	h.label = h:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	h.label:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, -2)
	hits[n] = h
	return h
end

-- Our click targets sit only over the castable spells of the page (the page buttons
-- and the rest of the spellbook stay Blizzard's), each showing the bindings that cast
-- its spell ("S-L C-R").
refreshLabels = function()
	for _, h in ipairs(hits) do h:Hide() h.item = nil end
	if not active then return end
	local by, targets = {}, {}
	for _, e in ipairs(HB.ClickBindings()) do
		if e.kind == "target" then targets[#targets + 1] = shortOf(e) end
		if e.kind == "spell" then
			local k = e.value:lower()
			by[k] = (by[k] and (by[k] .. " ") or "") .. shortOf(e)
		end
	end
	overlay.target.label:SetText(#targets > 0 and ("|cff33ff99" .. table.concat(targets, " ") .. "|r") or "")
	local n = 0
	for _, f in ipairs(items()) do
		local name, id = spellOf(f)
		if name then
			n = n + 1
			local h = hitFrame(n)
			h.item, h.spellID = f, id
			h:ClearAllPoints()
			h:SetAllPoints(f)
			local text = by[name:lower()]
			h.label:SetText(text and ("|cff33ff99" .. text .. "|r") or "")
			h:Show()
		end
	end
end
HB.RefreshClickBindLabels = refreshLabels

local function say(msg) HB.print("click-casting: " .. msg) end

-- a click on a spell: bind that button and those keys to it, or remove the binding
-- when it is already exactly that
-- bind this button and the held keys to kind/value, or remove that binding when it is
-- already exactly that
local function toggleBinding(n, kind, value)
	local mods = heldMods()
	for i, e in ipairs(HB.ClickBindings()) do
		if e.button == n and e.mods == mods and e.kind == kind and e.value:lower() == value:lower() then
			HB.RemoveClickBinding(i)
			say("removed " .. HB.DescribeClickBinding(e))
			refreshLabels()
			return
		end
	end
	local e, why = HB.AddClickBinding(n, mods, kind, value)
	if e then
		say(HB.DescribeClickBinding(e))
		if n == 1 and mods == "" and kind ~= "target" then say("a plain left click on the team rows casts it now instead of targeting") end
		if n == 2 and mods == "" then say("a plain right click on the team rows no longer opens the menu") end
	else
		say(why)
	end
	refreshLabels()
end

onMouseDown = function(hit, button)
	if InCombatLockdown() then HB.StopClickBind() return end
	local n = BUTTON_N[button]
	local name = current(hit)
	if not name then refreshLabels() return end
	if not n then return end
	toggleBinding(n, "spell", name)
end

local function onTargetTile(_, button)
	if InCombatLockdown() then HB.StopClickBind() return end
	local n = BUTTON_N[button]
	if n then toggleBinding(n, "target", "") end
end

local function create()
	if overlay then return end
	overlay = CreateFrame("Frame", "HaploBoxClickBind", UIParent)
	overlay:SetFrameStrata("DIALOG")
	overlay:EnableMouse(false)
	overlay:SetScript("OnHide", onLeave)
	overlay.banner = overlay:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlight")
	overlay.banner:SetPoint("BOTTOM", overlay, "TOP", 0, 4)
	overlay.banner:SetText("|cff33ff99Click-casting:|r click a spell (or Target) with the mouse button and keys you want for the team rows. The same again removes it.")
	-- a tile for "target the row", bound the same way as a spell
	local t = HB.UI.Button(overlay, "Target", 70, 20)
	t:SetPoint("BOTTOMRIGHT", overlay, "TOPRIGHT", 0, 22)
	t:RegisterForClicks("AnyUp")
	t:SetScript("OnMouseDown", onTargetTile)
	t.label = t:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	t.label:SetPoint("RIGHT", t, "LEFT", -4, 0)
	overlay.target = t
	overlay:Hide()
end

local function setToggleText()
	if toggle then toggle:SetText(active and "|cff33ff99Done|r" or "|cff33ff99HaploBox|r click-cast") end
end

function HB.StopClickBind()
	if not active then return end
	active = false
	if overlay then overlay:Hide() end
	refreshLabels()
	setToggleText()
end

-- hooks on the spellbook, once: a page turn moves the labels, closing it ends the mode
local function hookBook()
	local p = pages()
	if p and hookedPages ~= p and p.DisplayViewsForCurrentPage then
		hookedPages = p
		local function again() if active then refreshLabels() end end
		hooksecurefunc(p, "DisplayViewsForCurrentPage", again)
		if p.SetDataProvider then hooksecurefunc(p, "SetDataProvider", again) end
		if p.RemoveDataProvider then hooksecurefunc(p, "RemoveDataProvider", again) end
	end
	local b = book()
	if b and not hookedBook then
		hookedBook = true
		b:HookScript("OnHide", HB.StopClickBind)
		PlayerSpellsFrame:HookScript("OnHide", HB.StopClickBind)
	end
end

local makeToggle
function HB.StartClickBind()
	if InCombatLockdown() then say("not in combat") return false end
	-- the spellbook loads on demand: load it the way the game does, then open it
	if not PlayerSpellsFrame and PlayerSpellsFrame_LoadUI then pcall(PlayerSpellsFrame_LoadUI) end
	makeToggle()
	if not bookShown() and PlayerSpellsUtil and PlayerSpellsUtil.OpenToSpellBookTab then
		pcall(PlayerSpellsUtil.OpenToSpellBookTab)
	end
	local p = pages()
	if not bookShown() or not (p and p.EnumerateFrames) then say("open your spellbook first") return false end
	create()
	hookBook()
	overlay:ClearAllPoints()
	overlay:SetAllPoints(pages() or book())
	active = true
	overlay:Show()
	refreshLabels()
	setToggleText()
	return true
end

function HB.ToggleClickBind()
	if active then HB.StopClickBind() else HB.StartClickBind() end
end
function HB.ClickBindActive() return active end

-- the button on the spellbook, made once the spellbook exists
makeToggle = function()
	local b = book()
	if toggle or not b then return end
	toggle = HB.UI.Button(b, "", 140, 22)
	toggle:SetPoint("TOPRIGHT", b, "TOPRIGHT", -60, -30)
	toggle:SetScript("OnClick", HB.ToggleClickBind)
	toggle:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("HaploBox click-casting")
		GameTooltip:AddLine("Click, then click spells with the mouse button and keys that should cast them on the team rows.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	toggle:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	if toggle.SetFrameStrata then toggle:SetFrameStrata("DIALOG") end
	setToggleText()
	-- the first time the spellbook opens with no bindings, one line says where to start
	b:HookScript("OnShow", function()
		HaploBoxCharDB = type(HaploBoxCharDB) == "table" and HaploBoxCharDB or {}
		if HaploBoxCharDB.clickBindHint or #HB.ClickBindings() > 0 then return end
		HaploBoxCharDB.clickBindHint = true
		say("set it up here: click |cff33ff99HaploBox click-cast|r at the top of the spellbook, then click spells with the buttons and keys you want")
	end)
end

-- called by the click-casting part when it starts
function HB.SetupClickBind(m)
	m:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_PlayerSpells" then makeToggle() end end)
	m:RegisterEvent("PLAYER_REGEN_DISABLED", HB.StopClickBind)
	-- spells learned, unlearned or changed in place: the targets follow
	m:RegisterEvent("SPELLS_CHANGED", function() if active then refreshLabels() end end)
	m:RegisterSlash("bind", HB.ToggleClickBind, "- click-casting: bind spells from the spellbook (hover a spell, click with the buttons and keys you want)")
	makeToggle()
end
