-- Action bars: HaploBox's own bars on the game's action slots.
-- The main bar pages like the game's (vehicle, override and temporary forms
-- first, then Shift-scroll paging, then stances, forms and stealth); the other bars sit on
-- the pages of the game's extra bars, so they show the same actions and nothing is copied
-- or moved. Keys stay the ones bound to the game's buttons: each is set again as an
-- override that presses the HaploBox button, on every binding change and out of combat.
-- Buttons are the game's secure action buttons; HaploBox only draws them (icon, count,
-- cooldown, usable and range tint, key text, and by a setting its own edge, fill and state
-- fills) and never reads an action in combat beyond the slot it already knows. Dragging is out of combat only, with Shift while locked.
-- The stance and pet bars are the game's own stance and pet buttons: their clicks are the
-- game's (a pet button's Shift-click picks its action up, as on
-- the game's pet bar). Every bar hides in pet battles; the stance bar also while the game
-- replaces the bars (possession, override bar, vehicle), the pet bar without a pet or in a
-- vehicle. While a bar is on its game bar is put away (given back when it goes off, or with
-- the game's bars switched back on); the main bar also puts away the game's vehicle bar
-- and takes the vehicle's page, so a vehicle exit button stands in for the game's.
local HB = HaploBox
local S = HB.Style
local Kit = HB.Kit
local secret = HB.secret

-- Each bar: its kind (action unless named), the game's page for it (an action bar without
-- one is the paged main bar), the game's binding names for its keys, and its default place
-- (bottom centre, above the game's bars).
-- the game's action button art is drawn for its own size: those buttons keep it and are
-- scaled to the tile; stance and pet buttons keep the game's small size (30)
local SIZE, GAP, TEMPLATE_SIZE, SMALL = 36, 2, 45, 30
local BARS = {
	{ id = "main", key = "abMain", title = "Main bar", bind = "ACTIONBUTTON", y = 160,
		help = "Pages like the game's main bar: stances, forms, stealth, Shift-scroll paging, vehicles." },
	{ id = "bottomleft", key = "abBottomLeft", title = "Bottom left bar", page = 6, bind = "MULTIACTIONBAR1BUTTON", y = 200 },
	{ id = "bottomright", key = "abBottomRight", title = "Bottom right bar", page = 5, bind = "MULTIACTIONBAR2BUTTON", y = 240 },
	{ id = "right", key = "abRight", title = "Right bar", page = 3, bind = "MULTIACTIONBAR3BUTTON", y = 280 },
	{ id = "left", key = "abLeft", title = "Left bar", page = 4, bind = "MULTIACTIONBAR4BUTTON", y = 320 },
	{ id = "bar5", key = "abBar5", title = "Bar 5", page = 13, bind = "MULTIACTIONBAR5BUTTON", y = 360 },
	{ id = "bar6", key = "abBar6", title = "Bar 6", page = 14, bind = "MULTIACTIONBAR6BUTTON", y = 400 },
	{ id = "bar7", key = "abBar7", title = "Bar 7", page = 15, bind = "MULTIACTIONBAR7BUTTON", y = 440, perRow = 3 },
	{ id = "stance", key = "abStance", title = "Stance bar", kind = "stance", bind = "SHAPESHIFTBUTTON", y = 480,
		help = "Stances, forms, auras and aspects, as the game's stance bar." },
	{ id = "pet", key = "abPet", title = "Pet bar", kind = "pet", bind = "BONUSACTIONBUTTON", y = 520,
		help = "Shown while you have a pet. Shift-click picks a pet action up, as on the game's pet bar." },
	-- no switch of its own: there whenever the game's exit buttons are put away
	{ id = "vehicle", title = "Vehicle exit", kind = "vehicle", y = 560 },
}

-- per kind: the game's template, the button count and size, and when the bar hides.
-- The secure template comes last: the last template's OnClick wins, and the action
-- template's own (from its flyout template) only opens a popup, so nothing would cast.
local KINDS = {
	action = { template = "ActionButtonTemplate, SecureActionButtonTemplate", count = 12, size = SIZE,  -- blizzard: action-button-templates, secure-templates
		vis = "[petbattle][vehicleui][overridebar]hide; show" },
	-- the main bar shows on in a vehicle: it takes the vehicle's page
	main = { vis = "[petbattle]hide; show" },
	vehicle = { template = "SmallActionButtonTemplate", count = 1, size = SMALL, vis = "[petbattle]hide; show" },  -- blizzard: action-button-templates
	stance = { template = "StanceButtonTemplate", count = 10, size = SMALL,  -- blizzard: action-button-templates
		vis = "[petbattle][possessbar][overridebar][vehicleui]hide; show" },
	pet = { template = "PetActionButtonTemplate", count = 10, size = SMALL,  -- blizzard: action-button-templates
		vis = "[petbattle][nopet][@vehicle,exists]hide; show" },
}
-- Each bar's layout: how many buttons, how many in a row (1 makes a
-- column), and their size; per profile, listed under the bar's switch.
local SIZES = { "24", "30", "36", "42", "48" }
local function numbers(n)
	local t = {}
	for i = 1, n do t[i] = tostring(i) end
	return t
end
local defaults = {
	abMain = true, abBottomLeft = true, abBottomRight = true, abRight = false, abLeft = false,
	abBar5 = false, abBar6 = false, abBar7 = true, abStance = true, abPet = true,
	abLock = true, abHideBlizzard = true, abSignals = false, abOwnLook = false,
}
local barItems = {
	{ "abLock", "toggle", "Lock buttons", help = "Locked: hold Shift to drag an action off a button. Never in combat." },
	{ "abOwnLook", "toggle", "HaploBox's button look (after /reload)",
		help = "On: every action, stance and pet button and the vehicle exit is a square icon in a black edge on a near-black tile, with flat fills for the mouse on it, held down and active. Off: the game's button art. The buttons are made once, so a change shows after /reload." },
	{ "abSignals", "toggle", "Glow on a proc, flash on the attack button",
		help = "A button whose spell the game marks as ready by a proc glows gold until the mark goes; the attack button, and a shot that repeats, flash red while they go on. On the action bars; the pet bar shows its attack as the game does." },
	{ "abHideBlizzard", "toggle", "Hide the game's action bars",
		help = "Every game action, stance and pet bar is put away while HaploBox's bars run, also those whose HaploBox bar is off (switch that one on to reach its actions); the game's main bar only while HaploBox's main bar is on. Switched off, the game's bars come back." },
}
for _, def in ipairs(BARS) do
	if def.key then
		local most = KINDS[def.kind or "action"].count
		defaults["abButtons" .. def.id] = tostring(most)
		defaults["abPerRow" .. def.id] = tostring(def.perRow or most)
		defaults["abSize" .. def.id] = def.kind and tostring(SMALL) or tostring(SIZE)
		barItems[#barItems + 1] = { def.key, "toggle", def.title, help = def.help }
		barItems[#barItems + 1] = { "abButtons" .. def.id, "cycle", def.title .. ": buttons", choices = numbers(most) }
		barItems[#barItems + 1] = { "abPerRow" .. def.id, "cycle", def.title .. ": buttons per row", choices = numbers(most),
			help = "1 makes a column." }
		barItems[#barItems + 1] = { "abSize" .. def.id, "cycle", def.title .. ": button size", choices = SIZES }
	end
end

local M = HB.NewModule("actionbars", {
	title = "Action bars",
	help = "Your own action bars in place of the game's: the same actions and keys, with stance and pet bars.",
	default = false,
	defaults = defaults,
	options = { actionbars = barItems },
})

-- the game's bars each HaploBox bar puts away while it is on
-- blizzard: action-bars-park
local GAME_BARS = {
	main = { "MainActionBar", "OverrideActionBar" }, bottomleft = { "MultiBarBottomLeft" },
	bottomright = { "MultiBarBottomRight" }, right = { "MultiBarRight" }, left = { "MultiBarLeft" },
	bar5 = { "MultiBar5" }, bar6 = { "MultiBar6" }, bar7 = { "MultiBar7" },
	stance = { "StanceBar" }, pet = { "PetActionBar" },
}
local function kindOf(def) return KINDS[def.kind or "action"] end
local function visOf(def) return (def.id == "main" and KINDS.main or kindOf(def)).vis end

-- a bar switched on; the vehicle exit while the main bar puts the game's exits away, and
-- on until they are really back (Edit Mode holds their return until it closes)
-- blizzard: action-bars-park
local function isOn(def)
	if def.kind == "vehicle" then
		return (HB.db.abMain and HB.db.abHideBlizzard) or Kit.IsParked(_G.MainActionBar)
			or Kit.IsParked(_G.OverrideActionBar) or false
	end
	return HB.db[def.key] and true or false
end
local apply   -- forward: a game bar given back redraws the bars
local bars = {}         -- id -> header frame once built
local bySlot = {}       -- slot -> buttons showing it now (fixed bars, and the main bar's page)

-- The main bar's page, as the game pages its own: vehicle, override and temporary form
-- first, in the game's order, each its own state so a change between them runs the snippet
-- again, which reads that state's page from the game's own index; then Shift-scroll
-- paging; stances and forms (a druid's prowl on page 8); else page 1.
-- Possession has no page: its controls are the game's own bar, and the main bar pages on.
-- A druid's cat and bear pages go by the form it is in: after a shift from one form into
-- another in one key press the client reports the bear form but a bonus bar of 0 (WoW
-- Forever), so [bonusbar] alone left the bar on page 1. The form numbers follow the forms
-- the character knows, so the driver is set again when they change.
local CAT_FORM, BEAR_FORM = { [768] = true }, { [5487] = true, [9634] = true }
local function druidForms(d)
	for i = 1, HB.Read("number", GetNumShapeshiftForms) or 0 do
		local ok, _, _, _, spell = pcall(GetShapeshiftFormInfo, i)
		if ok and CAT_FORM[spell] then
			d[#d + 1] = ("[form:%d,stealth:1]8;[form:%d]7"):format(i, i)
		elseif ok and BEAR_FORM[spell] then
			d[#d + 1] = ("[form:%d]9"):format(i)
		end
	end
	d[#d + 1] = "[bonusbar:1,stealth:1]8"
end

local function pageDriver()
	local d = { "[vehicleui]vehicle", "[overridebar]override", "[shapeshift]temp" }
	for i = 2, 6 do d[#d + 1] = ("[bar:%d]%d"):format(i, i) end
	if HB.MyClass() == "DRUID" then druidForms(d) end
	for i = 1, 4 do d[#d + 1] = ("[bonusbar:%d]%d"):format(i, 6 + i) end
	d[#d + 1] = "1"
	return table.concat(d, ";")
end

local PAGE_SNIPPET = [[
	if newstate == "vehicle" then newstate = GetVehicleBarIndex()
	elseif newstate == "override" then newstate = GetOverrideBarIndex()
	elseif newstate == "temp" then newstate = GetTempShapeshiftBarIndex() end
	self:SetAttribute("actionpage", tonumber(newstate))
]]

-- Auto Self Cast, written out: the game's own does not reach these buttons, and a helpful
-- spell with no friendly target went to the nearest friendly NPC instead. With the game's
-- Auto Self Cast on, a helpful spell or item with no friendly target (none, or an enemy)
-- is cast on yourself, as on the game's bars (one that can also harm, as Holy Shock, is
-- left to the game, which may aim it at an enemy); the focus-cast modifier, or a friendly
-- mouseover while mouseover casting applies (its modifier held, or none set), still picks
-- the unit. The action is read at the click, so a change in combat counts at once.
-- While the game's quick keybind mode is open a click casts nothing, as on the game's bars.
local SELF_CAST_SNIPPET = [[
	if owner:GetAttribute("hb-keybind") then return false end
	local id = self:GetID()
	local slot = self:GetAttribute("action")
	if id > 0 then slot = id + ((tonumber(owner:GetAttribute("actionpage")) or 1) - 1) * 12 end
	local unit
	if owner:GetAttribute("hb-autoself") and not SecureCmdOptionParse("[@target,help] 1")
		and not IsModifiedClick("FOCUSCAST") then
		local kind, what = GetActionInfo(slot)
		local helps = (kind == "spell" and what and IsSpellHelpful(what) and not IsSpellHarmful(what))
			or (kind == "item" and what and IsHelpfulItem(what) and not IsHarmfulItem(what))
		local mouseover = owner:GetAttribute("hb-mouseover")
		mouseover = (mouseover == "always" or (mouseover == "modifier" and IsModifiedClick("MOUSEOVERCAST")))
			and SecureCmdOptionParse("[@mouseover,help] 1")
		if helps and not mouseover then unit = "player" end
	end
	self:SetAttribute("unit", unit)
]]

-- the slot a button casts now: the paged main bar from its header's page, else its own
local function slotOf(b)
	if b.paged then return b:GetID() + ((tonumber(b.header:GetAttribute("actionpage")) or 1) - 1) * 12 end
	return b.slot
end

-- ---------------------------------------------------------------- drawing
local function keyText(key)
	if not key then return "" end
	return (key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A"):gsub("MOUSEWHEELUP", "WU")
		:gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M"):gsub("NUMPAD", "N"))
end

local function paintCooldown(b, slot)
	local ok, d = pcall(C_ActionBar.GetActionCooldownDuration, slot)
	if ok and d and b.cooldown.SetCooldownFromDurationObject then
		pcall(b.cooldown.SetCooldownFromDurationObject, b.cooldown, d, true)
	elseif b.cooldown.Clear then
		b.cooldown:Clear()
	end
end

-- a cooldown from start and duration, left as it was while the game hides them
local function setCooldown(cd, start, duration, enable)
	if secret(start) or secret(duration) or secret(enable) then return end
	CooldownFrame_Set(cd, start, duration, enable)
end

-- a stance button, as the game's stance bar paints its own
local function paintStance(b)
	local id = b:GetID()
	local texture, active, castable = GetShapeshiftFormInfo(id)
	b.icon:SetTexture(texture)
	b.cooldown:SetShown(texture ~= nil)
	setCooldown(b.cooldown, GetShapeshiftFormCooldown(id))
	if not secret(active) then b:SetChecked(active and true or false) end
	if not secret(castable) then
		if castable then b.icon:SetVertexColor(1, 1, 1) else b.icon:SetVertexColor(0.4, 0.4, 0.4) end
	end
end

-- a pet button: the game's own update for it, then its cooldown
local function paintPet(b)
	b:UpdateButtonState()
	-- that update halves the checked art while the attack is the active action; a fill of
	-- ours keeps the one strength every active button has
	if b.hbLook then b.CheckedTexture:SetAlpha(1) end
	setCooldown(b.cooldown, GetPetActionCooldown(b:GetID()))
end

-- An action button's parts, each also painted alone on the event that changes it. Usable,
-- in range and active are values the game may hide in combat (secret): never tested; the
-- tint and check then stay as they were. The count is passed on as it comes, as the game's
-- buttons do.
local function paintCount(b, slot)
	local ok, n = pcall(C_ActionBar.GetActionDisplayCount, slot)
	if ok then b.count:SetText(n) else b.count:SetText("") end
end

local function paintTint(b, slot)
	local usable, inRange = C_ActionBar.IsUsableAction(slot), C_ActionBar.IsActionInRange(slot)
	if not secret(usable) and not secret(inRange) then
		if inRange == false then b.icon:SetVertexColor(0.85, 0.2, 0.2)
		elseif usable then b.icon:SetVertexColor(1, 1, 1)
		else b.icon:SetVertexColor(0.4, 0.4, 0.4) end
	end
end

-- A proc glow and an attack flash: a texture over the icon each, with a looping fade.
-- Regions of the button, so showing one in combat changes nothing protected and nothing
-- takes the mouse. Made when first shown.
-- blizzard: action-button-signals
local SIGNALS = {   -- colour token, strength, seconds per fade
	glow = { "gold", 0.5, 0.6 },
	flash = { "bad", 0.5, 0.4 },   -- the blink time of the game's attack button
}
local function setSignal(b, kind, on)
	local t = b.hbSignals and b.hbSignals[kind]
	if not t then
		if not on then return end
		local token, strength, seconds = unpack(SIGNALS[kind])
		t = b:CreateTexture(nil, "OVERLAY")
		t:SetAllPoints(b.icon)
		local r, g, bl = S.Color(token)
		t:SetColorTexture(r, g, bl, strength)
		t:Hide()
		t.fade = t:CreateAnimationGroup()
		t.fade:SetLooping("BOUNCE")
		local fade = t.fade:CreateAnimation("Alpha")
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0)
		fade:SetDuration(seconds)
		b.hbSignals = b.hbSignals or {}
		b.hbSignals[kind] = t
	end
	if t:IsShown() == on then return end
	t:SetShown(on)
	if on then t.fade:Play() else t.fade:Stop() end
end

-- the spell a proc on this slot would name: the slot's spell, or the spell its macro casts
local function procSpell(slot)
	local kind, id, sub = GetActionInfo(slot)
	if secret(kind) or secret(id) or secret(sub) then return nil end
	if kind == "spell" or (kind == "macro" and sub == "spell") then return id end
end
-- the glow for this spell's proc, or none; the spell is kept, as the slot's may not be
-- readable when the proc ends
local function setGlow(b, spell)
	b.glowSpell = spell
	setSignal(b, "glow", spell ~= nil)
end
local function paintGlow(b, slot)
	local id = HB.db.abSignals and procSpell(slot)
	setGlow(b, id and HB.Read("boolean", C_SpellActivationOverlay.IsSpellOverlayed, id) and id or nil)
end

local function reads(v) return not secret(v) and v end   -- v when it is readable and true
-- The game's rule: flashing while auto-repeat goes on, or the attack action is current.
-- Settled only when the readable values decide it; else what shows stays.
local function paintFlash(b, slot, current, repeating)
	if not HB.db.abSignals then setSignal(b, "flash", false) return end
	local attack = C_ActionBar.IsAttackAction(slot)
	local attacking   -- nil: hidden values leave it open
	if not secret(attack) and not secret(current) then
		attacking = attack and current and true or false
	elseif (not secret(attack) and not attack) or (not secret(current) and not current) then
		attacking = false
	end
	if reads(repeating) or attacking then
		setSignal(b, "flash", true)
	elseif attacking == false and not secret(repeating) then
		setSignal(b, "flash", false)
	end
end

local function paintChecked(b, slot)
	local current, repeating = C_ActionBar.IsCurrentAction(slot), C_ActionBar.IsAutoRepeatAction(slot)
	if not secret(current) and not secret(repeating) then b:SetChecked((current or repeating) and true or false) end
	paintFlash(b, slot, current, repeating)
end

local function paintAction(b)
	local slot = slotOf(b)
	local shows = C_ActionBar.HasAction(slot) and slot or 0   -- 0: an empty slot
	-- not what was last painted here (another slot, emptied, or filled again): the tint,
	-- check, glow and flash of before go, since hidden values of the new action would
	-- leave them standing
	if b.paintedSlot and b.paintedSlot ~= shows then
		b.icon:SetVertexColor(1, 1, 1)
		setGlow(b, nil)
		setSignal(b, "flash", false)
		if shows ~= 0 then b:SetChecked(false) end   -- an empty slot is unchecked below
	end
	b.paintedSlot = shows
	if shows == 0 then
		b.icon:Hide()
		b.count:SetText("")
		if b.name then b.name:SetText("") end
		if b.cooldown.Clear then b.cooldown:Clear() end
		b:SetChecked(false)
		return
	end
	b.icon:SetTexture(C_ActionBar.GetActionTexture(slot))
	b.icon:Show()
	paintCount(b, slot)
	-- a macro's name under its icon, as the game's buttons show it
	if b.name then
		local uses, text = pcall(C_ActionBar.UsesActionText, slot)
		local got, name = pcall(C_ActionBar.GetActionText, slot)
		b.name:SetText(uses and text and got and not secret(name) and name or "")
	end
	paintCooldown(b, slot)
	paintTint(b, slot)
	paintChecked(b, slot)
	paintGlow(b, slot)
end

-- the vehicle exit: shown while there is a vehicle to leave or a flight to cut short; an
-- early landing asked on this flight shows as the game's does, checked and disabled,
-- until the flight ends
local function paintVehicle(b)
	local onTaxi = UnitOnTaxi("player")
	if not onTaxi then b.landing = nil end
	b:SetShown(CanExitVehicle() or onTaxi)
	b:SetChecked(b.landing == true)
	if b.landing then b:Disable() else b:Enable() end
end

local PAINT = { action = paintAction, stance = paintStance, pet = paintPet, vehicle = paintVehicle }
local function paint(b) PAINT[b.header.def.kind or "action"](b) end

-- a bar switched on or shown by unlock mode (its driver may hide it a while: a pet
-- battle, no pet), painted so it is right when it shows
local function active(bar) return isOn(bar.def) or bar.previewing end

-- which buttons show which slot (the main bar's change with its page); built again only
-- where that can change: a page change, a bar built, switched or previewed, a profile
local function indexSlots()
	wipe(bySlot)
	for _, bar in pairs(bars) do
		if active(bar) and not bar.def.kind then
			for _, b in ipairs(bar.buttons) do
				local s = slotOf(b)
				bySlot[s] = bySlot[s] or {}
				table.insert(bySlot[s], b)
				pcall(C_ActionBar.EnableActionRangeCheck, s, true)   -- the game then reports range changes
			end
		else
			-- out of the index nothing paints or stops them
			for _, b in ipairs(bar.buttons) do
				setGlow(b, nil)
				setSignal(b, "flash", false)
			end
		end
	end
end

local function paintBar(bar) for _, b in ipairs(bar.buttons) do paint(b) end end
local function paintAll()
	for _, bar in pairs(bars) do if active(bar) then paintBar(bar) end end
end
local function paintSlot(slot)
	for _, b in ipairs(bySlot[slot] or {}) do paint(b) end
end
-- one part (paintCooldown, paintTint, ...) on every action button shown
local function paintPart(part)
	return function()
		for slot, list in pairs(bySlot) do
			for _, b in ipairs(list) do part(b, slot) end
		end
	end
end
local function paintKind(kind)
	return function() if bars[kind] and active(bars[kind]) then paintBar(bars[kind]) end end
end

-- ---------------------------------------------------------------- keys
-- The keys bound to the game's buttons press ours: set again on every
-- binding change, out of combat (the game refuses overrides in combat).
local function bindBar(bar)
	ClearOverrideBindings(bar)
	if not isOn(bar.def) or not bar.def.bind then return end   -- a bar shown only in unlock mode takes no keys
	-- a button past the bar's count leaves its keys to the game's own button (same slot)
	for i = 1, bar.shownCount or #bar.buttons do
		local b = bar.buttons[i]
		local keys = { GetBindingKey(bar.def.bind .. i) }
		for _, key in ipairs(keys) do
			if key and key ~= "" then SetOverrideBindingClick(bar, false, key, b:GetName(), "LeftButton") end
		end
		b.hotkey:SetText(keyText(keys[1]))
	end
end

-- In a pet battle the game's main bar keys drive the battle (the game's ActionButtonDown
-- hands them to it), so for the battle they go back to the game's buttons, above our
-- overrides; a secure state handler, as a battle can start in combat.
local PET_BATTLE_SNIPPET = [[
	self:ClearBindings()
	if newstate == "battle" then
		for i = 1, 12 do
			local command = "ACTIONBUTTON" .. i
			for k = 1, select("#", GetBindingKey(command)) do
				self:SetBinding(true, select(k, GetBindingKey(command)), command)
			end
		end
	end
]]
local petBattle

local function bindAll()
	if InCombatLockdown() then HB.AfterCombat("actionbarKeys", bindAll) return end
	for _, bar in pairs(bars) do bindBar(bar) end
	-- the battle's keys read again (a binding change during a battle): the driver sets its
	-- state only when it differs, so it is cleared first (which lets go of the battle's
	-- keys). Only while the main bar, whose overrides it lifts, is on.
	petBattle:SetAttribute("state-battle", nil)
	if HB.db.abMain then RegisterStateDriver(petBattle, "battle", "[petbattle]battle; none")
	else UnregisterStateDriver(petBattle, "battle") end
end

-- ---------------------------------------------------------------- auto self-cast
-- the game's settings the click reads, on every action bar (out of combat: the bars are
-- protected): Auto Self Cast, and whether mouseover casting applies always or with its key
local function selfCastAll()
	if InCombatLockdown() then HB.AfterCombat("actionbarSelfCast", selfCastAll) return end
	local auto = HB.CVarBool("autoSelfCast") == true
	local mouseover = HB.CVarBool("enableMouseoverCast") == true
		and (GetModifiedClick("MOUSEOVERCAST") == "NONE" and "always" or "modifier") or nil
	for _, bar in pairs(bars) do
		if not bar.def.kind then
			bar:SetAttribute("hb-autoself", auto or nil)
			bar:SetAttribute("hb-mouseover", mouseover)
		end
	end
end

-- ---------------------------------------------------------------- buttons
-- Out of combat only, and Shift held while locked: the game picks the action up.
local function dragStart(b)
	if InCombatLockdown() or (HB.db.abLock and not IsShiftKeyDown()) then return end
	PickupAction(slotOf(b))
	paint(b)
end

local function receive(b)
	if InCombatLockdown() then return end
	PlaceAction(slotOf(b))
	paint(b)
end

-- a pet action: the same rules; only a pet action is taken from the cursor
local function petDragStart(b)
	if InCombatLockdown() or (HB.db.abLock and not IsShiftKeyDown()) then return end
	PickupPetAction(b:GetID())
	paint(b)
end

local function petReceive(b)
	if InCombatLockdown() or GetCursorInfo() ~= "petaction" then return end
	PickupPetAction(b:GetID())
	paint(b)
end

-- The game's quick keybind mode (/kb, or its button in the key binding settings) binds the
-- hovered button's commandName, the game's own command (ACTIONBUTTON1, ...), so the key
-- lands where bindBar already reads it. The stance and pet templates are the game's quick
-- keybind buttons; an action button gets the same mixin and highlight without that
-- template, whose scripts would replace the flyout template's.
-- blizzard: quick-keybind
local function quickKeybind(b)
	Mixin(b, QuickKeybindButtonTemplateMixin)
	local hl = b:CreateTexture(nil, "OVERLAY")
	hl:SetAllPoints()
	hl:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
	hl:SetBlendMode("ADD")
	hl:SetAlpha(0.4)
	hl:Hide()
	b.QuickKeybindHighlightTexture = hl
	b:HookScript("OnEnter", b.QuickKeybindButtonOnEnter)
	b:HookScript("OnLeave", b.QuickKeybindButtonOnLeave)
	-- a mouse button other than left or right binds, as on the game's buttons
	b:SetScript("PreClick", b.QuickKeybindButtonOnClick)
end

-- The mode's look on every button, and the action bars' click block, from the live mode;
-- the block is a protected attribute, so in combat it waits for combat's end and reads
-- the mode again then.
local function syncKeybind()
	if InCombatLockdown() then HB.AfterCombat("actionbarKeybind", syncKeybind) return end
	local on = KeybindFrames_InQuickKeybindMode() and true or false
	for _, bar in pairs(bars) do
		if not bar.def.kind then bar:SetAttribute("hb-keybind", on or nil) end
		if bar.def.kind ~= "vehicle" then
			for _, b in ipairs(bar.buttons) do
				b:DoModeChange(on)
				b:UpdateMouseWheelHandler()
			end
		end
	end
end

-- HaploBox's look in place of the game's button art, on every kind of button: a black edge
-- on a near-black fill, a square icon, and flat fills for the mouse on it, held down and
-- active. The fills are the button's own state textures, so the game shows them for the
-- mouse and for a bound key alike. Chosen by a setting, read once when the part starts:
-- taking the look off a live button would mean restoring each template's own art, so a
-- change waits for the next load and every bar, whenever it is made, wears the same.
-- blizzard: action-button-art
local ownLook
local ACTIVE_ALPHA = 0.35

local function pressedLook(b) b.PushedTexture:SetColorTexture(S.Color("press")) end

-- What follows the button's scale (the edge, the fills' insets) and the player's accent
-- (the active fill). Regions only: safe in combat.
local function fitLook(b)
	S.Border(b, "bg", "border")
	for _, t in ipairs({ b.HighlightTexture, b.PushedTexture, b.CheckedTexture }) do S.Inset(t, b) end
	local r, g, bl = S.Color("accent")
	b.CheckedTexture:SetColorTexture(r, g, bl, ACTIVE_ALPHA)
end

-- once per button, where it is made
local function lookButton(b)
	b.hbLook = true
	-- see-through, not hidden: the game's art update shows the slot background again and
	-- gives the frame round the icon its art again
	for _, t in ipairs({ b.NormalTexture, b.SlotBackground, b.SlotArt }) do t:SetAlpha(0) end
	b.icon:RemoveMaskTexture(b.IconMask)   -- the rounded corners
	-- without the icon art's own rim; the exit's art has its own crop
	if b.header.def.kind ~= "vehicle" then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	b.HighlightTexture:SetColorTexture(S.Color("wash"))
	b.CheckedTexture:SetBlendMode("BLEND")   -- the template adds its light; a fill tints
	pressedLook(b)
	-- the game's art update gives the pressed texture its art again
	hooksecurefunc(b, "UpdateButtonArt", pressedLook)  -- blizzard: action-button-art
end

local function actionText(fs)
	local _, size = fs:GetFont()
	S.SetFont(fs, size, "OUTLINE")
	S.TextShadow(fs, true)
end

-- HaploBox paints pet actions, but the game still handles stance and pet clicks.
local function makeSmallButton(bar, i)
	local kind = bar.def.kind
	local b = CreateFrame("CheckButton", "HaploBoxAction" .. bar.def.id .. i, bar, KINDS[kind].template)
	b.header = bar
	b:SetID(i)
	b.commandName = bar.def.bind .. i
	b.count, b.hotkey = b.Count, b.HotKey
	actionText(b.hotkey)
	if kind == "pet" then
		b:UnregisterAllEvents()
		b:SetScript("OnEvent", nil)
		b:SetScript("OnDragStart", petDragStart)
		b:SetScript("OnReceiveDrag", petReceive)
	end
	return b
end

-- The game's exit and early landing are not protected: a plain (non-secure) button in the
-- game's small action button frame, as the stance and pet buttons; the exit art is its icon.
local EXIT_ART = "Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up"
local function makeVehicleButton(bar)
	local b = CreateFrame("CheckButton", "HaploBoxActionvehicle1", bar, KINDS.vehicle.template)
	b.header = bar
	b:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	b:SetMotionScriptsWhileDisabled(true)
	b.icon:SetTexture(EXIT_ART)
	b.icon:SetTexCoord(0.2, 0.8, 0.2, 0.8)   -- the arrow, without the art's wooden rim
	b:SetScript("OnClick", function(self)
		if UnitOnTaxi("player") then
			TaxiRequestEarlyLanding()
			self.landing = true
		else
			VehicleExit()
		end
		paintVehicle(self)   -- after the check the click itself toggled
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if UnitOnTaxi("player") then
			GameTooltip_SetTitle(GameTooltip, TAXI_CANCEL)
			GameTooltip:AddLine(TAXI_CANCEL_DESCRIPTION, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true)
		else
			GameTooltip_SetTitle(GameTooltip, LEAVE_VEHICLE)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnDragStart", nil)
	return b
end

-- The hovered action's tooltip, placed as the game's own bars place theirs; the game calls
-- UpdateTooltip while it shows, so a new page or cooldown shows at once. The stance and
-- pet templates have their own.
local function showTooltip(b)
	if HB.CVarBool("UberTooltips") or KeybindFrames_InQuickKeybindMode() then
		GameTooltip_SetDefaultAnchor(GameTooltip, b)
	else
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	end
	b.UpdateTooltip = GameTooltip:SetAction(slotOf(b)) and showTooltip or nil
end
local function hideTooltip(b)
	b.UpdateTooltip = nil
	GameTooltip:Hide()
end

local function makeButton(bar, i)
	if bar.def.kind == "vehicle" then return makeVehicleButton(bar) end
	if bar.def.kind then return makeSmallButton(bar, i) end
	local b = CreateFrame("CheckButton", "HaploBoxAction" .. bar.def.id .. i, bar, KINDS.action.template)
	b.header = bar   -- not "bar": the game's template reads that field as one of its own bars
	b.commandName = bar.def.bind .. i
	quickKeybind(b)
	b:SetAttribute("flyoutDirection", "UP")
	b:SetAttribute("type", "action")
	-- as the game's own buttons: the self-cast, focus-cast and mouseover-cast modifiers
	-- and settings pick the unit, and a held key's release ends a press-and-hold cast
	b:SetAttribute("typerelease", "actionrelease")
	b:SetAttribute("checkselfcast", true)
	b:SetAttribute("checkfocuscast", true)
	b:SetAttribute("checkmouseovercast", true)
	if bar.def.page then
		b.slot = (bar.def.page - 1) * 12 + i
		b:SetAttribute("action", b.slot)
	else
		-- a positive ID makes the game page the click from the header's actionpage
		b.paged = true
		b:SetID(i)
		b:SetAttribute("useparent-actionpage", true)
	end
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:RegisterForDrag("LeftButton")
	-- the template's own icon, cooldown, count and key text
	b.count, b.hotkey, b.name = b.Count, b.HotKey, b.Name
	actionText(b.count)
	actionText(b.hotkey)
	if b.name then actionText(b.name) end
	b:SetScript("OnDragStart", dragStart)
	b:SetScript("OnReceiveDrag", receive)
	b:SetScript("PostClick", paint)
	b:HookScript("OnEnter", showTooltip)
	b:HookScript("OnLeave", hideTooltip)
	-- a client without click wraps keeps the game's plain cast
	if SecureHandlerWrapScript then pcall(SecureHandlerWrapScript, b, "OnClick", bar, SELF_CAST_SNIPPET) end
	return b
end

local function buildBar(def)
	local bar = CreateFrame("Frame", "HaploBoxActionBar" .. def.id, UIParent, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
	bar.def, bar.posKey = def, "abPos" .. def.id
	bar.buttons = {}
	for i = 1, kindOf(def).count do
		bar.buttons[i] = makeButton(bar, i)
		if ownLook then lookButton(bar.buttons[i]) end
	end
	if not def.page and not def.kind then
		bar:SetAttribute("actionpage", 1)
		bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
		bar.pageDriver = pageDriver()
		RegisterStateDriver(bar, "page", bar.pageDriver)
		-- the page changed (the game ran the snippet): repaint the bar's new slots; hooked,
		-- as the state template owns the script
		bar:HookScript("OnAttributeChanged", function(self, name)
			if name == "actionpage" then indexSlots() paintBar(self) end
		end)
	end
	bars[def.id] = bar
	syncKeybind()
	return bar
end

-- the bar's layout setting as a number, never more than the bar has
local function setting(bar, name, most)
	return math.min(tonumber(HB.db[name .. bar.def.id]) or most, most)
end

-- Lays the buttons out in rows from the bar's top-left corner (the corner the layout
-- keeps), each scaled from the game's art size to the chosen size; buttons past the
-- count hide (and take no key, bindBar). Out of combat.
local function layoutBar(bar)
	local def, k = bar.def, kindOf(bar.def)
	local n, size, perRow = k.count, k.size, k.count
	if def.key then
		n = setting(bar, "abButtons", k.count)
		size = tonumber(HB.db["abSize" .. def.id]) or k.size
		perRow = setting(bar, "abPerRow", n)
	end
	bar.shownCount = n
	local rows = math.ceil(n / perRow)
	bar:SetSize(perRow * size + (perRow - 1) * GAP, rows * size + (rows - 1) * GAP)
	local scale = size / (def.kind and k.size or TEMPLATE_SIZE)
	for i, b in ipairs(bar.buttons) do
		b:SetScale(scale)
		if b.hbLook then fitLook(b) end
		b:ClearAllPoints()
		local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
		b:SetPoint("TOPLEFT", bar, "TOPLEFT", col * (size + GAP) / scale, -row * (size + GAP) / scale)   -- in the button's own scale
		if def.kind ~= "stance" and def.kind ~= "vehicle" then b:SetShown(i <= n) end
	end
end

-- the stance buttons for the forms the character has, up to the bar's count (out of combat)
local function showStances()
	local bar = bars.stance
	if not bar then return end
	local n = math.min(GetNumShapeshiftForms(), bar.shownCount or KINDS.stance.count)
	for i, b in ipairs(bar.buttons) do b:SetShown(i <= n) end
end

-- A bar on (and not shown by unlock mode) shows by its visibility driver; one switched off
-- is hidden, one in unlock mode shown whatever the driver says.
local function showBar(bar, on)
	if on and not bar.previewing then
		RegisterStateDriver(bar, "visibility", visOf(bar.def))
	else
		UnregisterStateDriver(bar, "visibility")
		bar:SetShown(bar.previewing == true)
	end
end

-- In a skinned vehicle the game lays its micro menu onto its vehicle bar; while that bar is
-- put away the menu stays on screen where the game placed it, under UIParent
-- blizzard: action-bars-park, micro-menu-position
local function keepMicroMenu()
	local menu, vehicleBar = _G.MicroMenu, _G.OverrideActionBar
	if menu and vehicleBar and menu:GetParent() == vehicleBar and Kit.IsParked(vehicleBar) then
		menu:SetParent(UIParent)
	end
end
local microHooked = false

-- a game bar put away lifts the micro menu off it; one given back redraws the bars
local function gameBarMoved(f)
	if Kit.IsParked(f) then keepMicroMenu() else apply() end
end

-- the game's bars put away while their HaploBox bar is on (out of combat and outside Edit
-- Mode; the game's buttons go with their bar, events and all, so they come back working)
-- blizzard: action-bars-park
local function parkGameBars()
	for _, def in ipairs(BARS) do
		for _, name in ipairs(GAME_BARS[def.id] or {}) do
			-- every game bar goes, also one whose HaploBox bar is off; the game's main and
			-- vehicle bars only while the HaploBox main bar takes their pages
			local bound = def.id == "main"
			Kit.ParkBlizzard(_G[name], function() return HB.db.abHideBlizzard and (not bound or isOn(def)) end, gameBarMoved)
		end
	end
end

-- a bar's default place: bottom centre, stacked from def.y; with the XP and reputation
-- bars part on, the main bar right above those bars and the others as far above it
local function placeBar(bar)
	local y = bar.def.y
	if HB.DataBarsTop then y = y - BARS[1].y + HB.DataBarsTop() + GAP end
	bar.defaultPoint = { "BOTTOM", 0, y }
	HB.Unlock.PlaceWindow(bar)
end

-- Out of combat: builds, places and shows the wanted bars, binds their keys.
function apply()
	if InCombatLockdown() then HB.AfterCombat("actionbars", apply) return end
	parkGameBars()   -- first: whether the game's exits are back decides the vehicle exit
	for _, def in ipairs(BARS) do
		local on = isOn(def)
		local bar = bars[def.id] or (on and buildBar(def))
		if bar then
			layoutBar(bar)
			placeBar(bar)
			showBar(bar, on)
		end
	end
	showStances()
	bindAll()
	selfCastAll()
	indexSlots()
	paintAll()
end

-- out of combat: the stance buttons, and the main bar's paging for the forms known now
local function formsChanged()
	showStances()
	local main = bars.main
	if not (main and main.pageDriver) then return end
	local d = pageDriver()
	if d == main.pageDriver then return end
	main.pageDriver = d
	RegisterStateDriver(main, "page", d)
end

local function stancesChanged()
	if InCombatLockdown() then HB.AfterCombat("actionbarStances", formsChanged) else formsChanged() end
	paintKind("stance")()
end

-- one unlock element per bar
local function element(def)
	local function get() return bars[def.id] end
	local function place() if get() then placeBar(get()) end end
	return {
		title = def.title,
		frame = get,
		place = function(left, top) HB.layout["abPos" .. def.id] = { left, top } place() end,
		reset = function() HB.Profiles.ResetLayout({ "abPos" .. def.id }) place() end,
		keys = { "abPos" .. def.id },
		apply = place,
		preview = function(on)
			if InCombatLockdown() then
				-- unlock mode closed by combat: the bar goes back to its switch after combat
				if not on and get() and get().previewing then
					get().previewing = nil
					HB.AfterCombat("actionbars", apply)
				end
				return
			end
			local bar = get() or (on and buildBar(def))
			if not bar then return end
			bar.previewing = on or nil
			layoutBar(bar)   -- a bar first made here gets its set layout before it is measured
			showBar(bar, isOn(def))
			placeBar(bar)
			indexSlots()
			if on then paintBar(bar) end
		end,
	}
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, value, switching)
		if key == "abSignals" then   -- regions only: at once, also in combat
			paintPart(paintGlow)()
			paintPart(paintChecked)()
		elseif key == "abOwnLook" then
			if (value == true) ~= ownLook then HB.print("the button look changes after /reload") end
		elseif key:match("^ab") and not switching then
			apply()
		end
	end)
	ownLook = HB.db.abOwnLook == true
	HB.Test.UpdateActionBars = apply
	petBattle = CreateFrame("Frame", "HaploBoxActionBarsPetBattle", UIParent, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
	petBattle:SetAttribute("_onstate-battle", PET_BATTLE_SNIPPET)
	self:RegisterEvent("ACTIONBAR_SLOT_CHANGED", function(slot)
		if slot == 0 or not slot then paintAll() else paintSlot(slot) end
	end)
	self:RegisterEvent("ACTION_RANGE_CHECK_UPDATE", function(slot) if slot then paintSlot(slot) end end)
	-- these three carry no slot (the API documentation): one part on every button
	self:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN", paintPart(paintCooldown))
	self:RegisterEvent("ACTIONBAR_UPDATE_USABLE", paintPart(paintTint))
	self:RegisterEvent("ACTIONBAR_UPDATE_STATE", paintPart(paintChecked))
	-- The game's bars start and stop a proc glow and the flash on these events, each from
	-- the one value the event is about; a hidden other value then cannot leave one standing.
	local function signal(act)
		return function(spell)
			if not HB.db.abSignals then return end
			for slot, list in pairs(bySlot) do
				for _, b in ipairs(list) do act(b, slot, spell) end
			end
		end
	end
	-- an event whose spell is hidden: every button asks the game instead
	local function proc(act)
		local byId, ask = signal(act), signal(paintGlow)
		return function(spell) if HB.Readable(spell, "number") then byId(spell) else ask() end end
	end
	self:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", proc(function(b, slot, spell)
		if procSpell(slot) == spell then setGlow(b, spell) end
	end))
	self:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", proc(function(b, _, spell)
		if b.glowSpell == spell then setGlow(b, nil) end
	end))
	local function flash(on, wanted)
		return signal(function(b, slot) if wanted(slot) then setSignal(b, "flash", on) end end)
	end
	local function attack(slot) return reads(C_ActionBar.IsAttackAction(slot)) end
	self:RegisterEvent("PLAYER_ENTER_COMBAT", flash(true, attack))
	self:RegisterEvent("PLAYER_LEAVE_COMBAT", flash(false, attack))
	self:RegisterEvent("START_AUTOREPEAT_SPELL", flash(true, function(slot)
		return reads(C_ActionBar.IsAutoRepeatAction(slot))
	end))
	-- a shot's end leaves an attack that goes on flashing
	self:RegisterEvent("STOP_AUTOREPEAT_SPELL", flash(false, function(slot) return not attack(slot) end))
	-- the game's buttons take their usable state from this one, with the slots that changed,
	-- and their count from SPELL_UPDATE_CHARGES (ActionButton.lua)
	self:RegisterEvent("ACTION_USABLE_CHANGED", function(changes)
		for _, c in ipairs(type(changes) == "table" and changes or {}) do
			for _, b in ipairs(bySlot[c.slot] or {}) do paintTint(b, c.slot) end
		end
	end)
	self:RegisterEvent("SPELL_UPDATE_CHARGES", paintPart(paintCount))
	for _, e in ipairs({ "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
		self:RegisterEvent(e, paintAll)
	end
	self:RegisterEvent("UPDATE_SHAPESHIFT_FORMS", stancesChanged)
	for _, e in ipairs({ "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN" }) do
		self:RegisterEvent(e, paintKind("stance"))
	end
	-- the game's pet bar's own events (PetActionBar.lua)
	for _, e in ipairs({ "PET_BAR_UPDATE", "PET_UI_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "PET_BAR_UPDATE_USABLE",
		"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_TARGET_CHANGED", "PLAYER_FARSIGHT_FOCUS_CHANGED",
		"UPDATE_VEHICLE_ACTIONBAR", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
		self:RegisterEvent(e, paintKind("pet"))
	end
	self:RegisterEvent("UNIT_PET", function(unit) if unit == "player" then paintKind("pet")() end end)
	for _, e in ipairs({ "UPDATE_BONUS_ACTIONBAR", "UPDATE_MULTI_CAST_ACTIONBAR", "UNIT_ENTERED_VEHICLE",
		"UNIT_EXITED_VEHICLE", "VEHICLE_UPDATE" }) do
		self:RegisterEvent(e, paintKind("vehicle"))
	end
	for _, e in ipairs({ "UNIT_FLAGS", "UNIT_AURA" }) do
		self:RegisterEvent(e, function(unit) if unit == "pet" then paintKind("pet")() end end)
	end
	-- a binding change may be the mouseover-cast key
	self:RegisterEvent("UPDATE_BINDINGS", function() bindAll() selfCastAll() end)
	self:RegisterEvent("CVAR_UPDATE", function(name)
		name = type(name) == "string" and name:lower()
		if name == "autoselfcast" or name == "enablemouseovercast" then selfCastAll() end
	end)
	-- another layout (profile, window, unlock mode's preview) places the bars again
	self:RegisterCallback("StyleChanged", function()   -- the accent may be another
		for _, bar in pairs(bars) do
			for _, b in ipairs(bar.buttons) do if b.hbLook then fitLook(b) end end
		end
	end)
	self:RegisterCallback("ProfileChanged", apply)
	self:RegisterCallback("MainViewChanged", apply)
	-- the XP and reputation bars grew or shrank: the bars at their default place follow
	self:RegisterCallback("DataBarsPlaced", function()
		if InCombatLockdown() then HB.AfterCombat("actionbars", apply) return end
		for _, bar in pairs(bars) do placeBar(bar) end
	end)
	for _, def in ipairs(BARS) do HB.Unlock.Register("actionbar-" .. def.id, element(def)) end
	EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeEnabled", syncKeybind, M)
	EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeDisabled", syncKeybind, M)
	-- /kb (and /hb kb) opens the game's quick keybind mode
	local function openKeybind()
		if InCombatLockdown() then HB.print("quick keybind mode: not in combat") return end
		QuickKeybindFrame:Show()  -- blizzard: quick-keybind
	end
	SLASH_HAPLOBOXKB1 = "/kb"
	SlashCmdList.HAPLOBOXKB = openKeybind
	self:RegisterSlash("kb", openKeybind, "(or /kb) - the game's quick keybind mode: hover a button, press a key")
	-- blizzard: micro-menu-position
	if not microHooked and MicroMenu and MicroMenu.OverrideMicroMenuPosition then
		microHooked = true
		hooksecurefunc(MicroMenu, "OverrideMicroMenuPosition", keepMicroMenu)
	end
	apply()
end
