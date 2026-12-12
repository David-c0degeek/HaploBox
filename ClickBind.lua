-- Click-casting binding mode, set up from the spellbook: with the spellbook open,
-- hover a spell and click it with the mouse button and modifier keys that should cast
-- it on HaploBox's frames; the same click again removes it. Out of combat only.
-- HaploBox never changes Blizzard's spellbook: it reads which spell is under the
-- mouse and draws a layer of its own on top (keys and the mouse wheel pass through).
local HB = HaploBox
local stopClickBind

local PANEL_W = 220
local MAX_LINES = 12   -- the list stops here, so the panel stays on screen
local BUTTON_N = { LeftButton = 1, RightButton = 2, MiddleButton = 3, Button4 = 4, Button5 = 5 }
local SHORT = { "L", "R", "M", "4", "5" }

local active = false
local held = false      -- our own spellbook's rows are held (no spell casts while binding)
local overlay, toggle   -- overlay: holds our click targets (no mouse of its own) and the side panel
local hits = {}         -- one click target of ours over each castable spell on the page
local hookedPages, hookedBook = nil, false

-- the book: HaploBox's own spellbook while it is in use, else the game's
local OWN = HB.OwnSpellbook
local function own() return OWN.InUse() end
local function book() local f = PlayerSpellsFrame return f and f.SpellBookFrame end  -- blizzard: spellbook-frame
local function pages() local b = book() return b and b.PagedSpellsFrame end
local function bookShown()
	if own() then return OWN.Visible() end
	local b = book()
	return b ~= nil and PlayerSpellsFrame:IsShown() and b:IsShown()
end
-- the window the panel and the entry button dock beside
local function bookWindow() if own() then return OWN.Window() end return PlayerSpellsFrame end  -- blizzard: spellbook-frame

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
	local name = HB.SpellName(id) or info.name
	if type(name) ~= "string" or HB.secret(name) or name == "" then return nil end
	return name, id
end

-- the spellbook items on the open page
local function items()
	if own() then return OWN.Rows() end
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
	local by, targets, menus = {}, {}, {}
	for _, e in ipairs(HB.ClickBindings()) do
		if e.kind == "target" then targets[#targets + 1] = shortOf(e) end
		if e.kind == "menu" then menus[#menus + 1] = shortOf(e) end
		if e.kind == "spell" then
			local k = e.value:lower()
			by[k] = (by[k] and (by[k] .. " ") or "") .. shortOf(e)
		end
	end
	overlay.target.label:SetText(#targets > 0 and ("|cff33ff99" .. table.concat(targets, " ") .. "|r") or "")
	overlay.menu.label:SetText(#menus > 0 and ("|cff33ff99" .. table.concat(menus, " ") .. "|r") or "")
	local lines, all = {}, HB.ClickBindings()
	for i, e in ipairs(all) do
		if i > MAX_LINES then lines[#lines + 1] = "... and " .. (#all - MAX_LINES) .. " more (/hb click list)" break end
		lines[#lines + 1] = HB.DescribeClickBinding(e)
	end
	local panel = overlay.panel
	panel.list:SetText(#lines > 0 and table.concat(lines, "\n") or "No bindings yet: a left click targets, a right click opens the menu.")
	panel:SetHeight(134 + 12 * math.max(1, #lines))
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
		if n == 2 and mods == "" and kind ~= "menu" then say("a plain right click on the team rows no longer opens the menu (click Menu with Shift+Right, for example, to put it there)") end
	else
		say(why)
	end
	refreshLabels()
end

onMouseDown = function(hit, button)
	if InCombatLockdown() then stopClickBind() return end
	local n = BUTTON_N[button]
	local name = current(hit)
	if not name then refreshLabels() return end
	if not n then return end
	toggleBinding(n, "spell", name)
end

local function onTargetTile(_, button)
	if InCombatLockdown() then stopClickBind() return end
	local n = BUTTON_N[button]
	if n then toggleBinding(n, "target", "") end
end
local function onMenuTile(_, button)
	if InCombatLockdown() then stopClickBind() return end
	local n = BUTTON_N[button]
	if n then toggleBinding(n, "menu", "") end
end

local function create()
	if overlay then return end
	overlay = CreateFrame("Frame", "HaploBoxClickBind", UIParent)
	overlay:SetFrameStrata("DIALOG")
	overlay:EnableMouse(false)
	overlay:SetScript("OnHide", onLeave)
	-- the side panel: what to do, Target, the bindings and Done, beside the spellbook
	local p = CreateFrame("Frame", "HaploBoxClickBindPanel", UIParent)
	p:SetFrameStrata("DIALOG")
	p:SetSize(PANEL_W, 120)
	p:SetClampedToScreen(true)
	p:EnableMouse(true)
	HB.Style.Border(p, "bg", "border")
	p.title = p:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal")
	p.title:SetPoint("TOPLEFT", 8, -8)
	p.title:SetText("|cff33ff99HaploBox|r click-casting")
	p.done = HB.UI.Button(p, "Done", 60, 20)
	p.done:SetPoint("TOPRIGHT", -6, -5)
	p.done:SetScript("OnClick", function() stopClickBind() end)
	p.help = p:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	p.help:SetPoint("TOPLEFT", 8, -32)
	p.help:SetWidth(PANEL_W - 16)
	p.help:SetJustifyH("LEFT")
	p.help:SetText("Click a spell in the spellbook with the mouse button and keys that should cast it on the team rows. Target and Menu work the same way. The same click again removes it.")
	-- a tile for "target the row", bound the same way as a spell
	local t = HB.UI.Button(p, "Target", 70, 20)
	t:SetPoint("TOPLEFT", p.help, "BOTTOMLEFT", 0, -8)
	t:RegisterForClicks("AnyUp")
	t:SetScript("OnMouseDown", onTargetTile)
	t.label = t:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	t.label:SetPoint("LEFT", t, "RIGHT", 6, 0)
	overlay.target = t
	-- and one for the unit's menu (trade, whisper, inspect)
	local mt = HB.UI.Button(p, "Menu", 70, 20)
	mt:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
	mt:RegisterForClicks("AnyUp")
	mt:SetScript("OnMouseDown", onMenuTile)
	mt.label = mt:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	mt.label:SetPoint("LEFT", mt, "RIGHT", 6, 0)
	overlay.menu = mt
	p.list = p:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	p.list:SetPoint("TOPLEFT", mt, "BOTTOMLEFT", 0, -8)
	p.list:SetWidth(PANEL_W - 16)
	p.list:SetJustifyH("LEFT")
	p:Hide()
	overlay.panel = p
	overlay:Hide()
end

-- beside the spellbook, on the side with room (right first); clamped to the screen
-- blizzard: spellbook-frame
local function dock(f, gap)
	local spells = bookWindow()
	if not (spells and f) then return end
	f:ClearAllPoints()
	local right = spells.GetRight and spells:GetRight()
	local screen = UIParent:GetWidth()
	local w = f:GetWidth() or PANEL_W
	local scale = (spells.GetEffectiveScale and spells:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	if type(right) == "number" and type(screen) == "number" and right * scale + gap + w > screen then
		f:SetPoint("TOPRIGHT", spells, "TOPLEFT", -gap, -10)
	else
		f:SetPoint("TOPLEFT", spells, "TOPRIGHT", gap, -10)
	end
end

local function setToggleText()
	if toggle then toggle:SetText(active and "|cff33ff99Done|r" or "|cff33ff99HaploBox|r click-cast") end
end

function stopClickBind()
	if not active then return end
	active = false
	if held then held = false OWN.Hold("bind", false) end
	if overlay then overlay:Hide() overlay.panel:Hide() end
	if toggle and bookShown() then dock(toggle, 4) toggle:Show() end
	refreshLabels()
	setToggleText()
end

-- hooks on the spellbook, once: a page turn moves the labels, closing it ends the mode
-- blizzard: click-bind-hooks
local function hookBook()
	local p = pages()
	if type(p) == "table" and hookedPages ~= p and p.DisplayViewsForCurrentPage then
		hookedPages = p
		local function again() if active then refreshLabels() end end
		hooksecurefunc(p, "DisplayViewsForCurrentPage", again)
		if p.SetDataProvider then hooksecurefunc(p, "SetDataProvider", again) end
		if p.RemoveDataProvider then hooksecurefunc(p, "RemoveDataProvider", again) end
	end
	local b = book()
	if b and not hookedBook then
		hookedBook = true
		b:HookScript("OnHide", stopClickBind)
		PlayerSpellsFrame:HookScript("OnHide", stopClickBind)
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
	local area = own() and OWN.Area() or pages()
	if not bookShown() or not (area and (own() or area.EnumerateFrames)) then say("open your spellbook first") return false end
	create()
	hookBook()
	overlay:ClearAllPoints()
	overlay:SetAllPoints(area)
	active = true
	if own() then held = OWN.Hold("bind", true) end
	overlay:Show()
	dock(overlay.panel, 4)
	overlay.panel:Show()
	if toggle then toggle:Hide() end
	refreshLabels()
	setToggleText()
	return true
end

local function ToggleClickBind()
	if active then stopClickBind() else HB.StartClickBind() end
end
function HB.Test.ClickBindActive() return active end
function HB.Test.ClickBindEntryShown() return toggle ~= nil and toggle:IsShown() end

-- the button beside the spellbook, made once a book exists
local hookedGame = false
local function showEntry()
	if not toggle then return end
	if bookShown() and not active then dock(toggle, 4) toggle:Show() else toggle:Hide() end
end
-- the first time a book opens with no bindings, one line says where to start
local function hint()
	if HaploBoxCharDB.clickBindHint or #HB.ClickBindings() > 0 then return end
	HaploBoxCharDB.clickBindHint = true
	say("set it up here: click |cff33ff99HaploBox click-cast|r beside the spellbook, then click spells with the buttons and keys you want")
end

makeToggle = function()
	local b = book()
	if not toggle and (b or own()) then
		toggle = HB.UI.Button(UIParent, "", 150, 22)
		toggle:SetClampedToScreen(true)
		toggle:Hide()
		toggle:SetScript("OnClick", ToggleClickBind)
		toggle:HookScript("OnEnter", function(self)   -- hooked: the button keeps its hover look
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine("HaploBox click-casting")
			GameTooltip:AddLine("Click, then click spells with the mouse button and keys that should cast them on the team rows.", 1, 1, 1, true)
			GameTooltip:Show()
		end)
		toggle:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		if toggle.SetFrameStrata then toggle:SetFrameStrata("DIALOG") end
		setToggleText()
	end
	-- the game's book, once it exists: the entry shows only with its spellbook page (not
	-- talents), and not while binding
	if b and not hookedGame then
		hookedGame = true
		PlayerSpellsFrame:HookScript("OnShow", showEntry)  -- blizzard: click-bind-hooks
		PlayerSpellsFrame:HookScript("OnHide", showEntry)  -- blizzard: click-bind-hooks
		b:HookScript("OnShow", showEntry)
		b:HookScript("OnHide", showEntry)
		b:HookScript("OnShow", hint)
	end
	showEntry()
end

-- called by the click-casting part when it starts
local ownHooked = false
function HB.SetupClickBind(m)
	-- our book: a page change moves the labels, closing it ends a mode held on it (also
	-- when it closes because it was switched off), the entry follows it
	if not ownHooked then
		ownHooked = true
		OWN.OnRefill(function() if held then refreshLabels() end end)
		OWN.OnHide(function() if held then stopClickBind() end showEntry() end)
		OWN.OnShow(function() makeToggle() showEntry() hint() end)
	end
	m:RegisterEvent("ADDON_LOADED", function(name) if name == "Blizzard_PlayerSpells" then makeToggle() end end)
	m:RegisterEvent("PLAYER_REGEN_DISABLED", stopClickBind)
	-- spells learned, unlearned or changed in place: the targets follow
	m:RegisterEvent("SPELLS_CHANGED", function() if active then refreshLabels() end end)
	m:RegisterSlash("bind", ToggleClickBind, "- click-casting: bind spells from the spellbook (hover a spell, click with the buttons and keys you want)")
	makeToggle()
end
HB.Test.StopClickBind = stopClickBind
