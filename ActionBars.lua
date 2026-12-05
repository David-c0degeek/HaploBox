-- Action bars: HaploBox's own bars on the game's action slots, behaving like Bartender4.
-- The main bar pages like the game's (vehicle, override and temporary forms
-- first, then Shift-scroll paging, then stances, forms and stealth); the other bars sit on
-- the pages of the game's extra bars, so they show the same actions and nothing is copied
-- or moved. Keys stay the ones bound to the game's buttons: each is set again as an
-- override that presses the HaploBox button, on every binding change and out of combat.
-- Buttons are the game's secure action buttons; HaploBox only draws them (icon, count,
-- cooldown, usable and range tint, key text) and never reads an action in combat beyond
-- the slot it already knows. Dragging is out of combat only, with Shift while locked.
local HB = HaploBox
local S = HB.Style
local secret = HB.secret

local M = HB.NewModule("actionbars", {
	title = "Action bars",
	default = false,
	defaults = {
		abMain = true, abBottomLeft = true, abBottomRight = true, abRight = false, abLeft = false,
		abBar5 = false, abBar6 = false, abBar7 = false,
		abLock = true,
	},
	options = {
		actionbars = {
			{ "abMain", "toggle", "Main bar", help = "Pages like the game's main bar: stances, forms, stealth, Shift-scroll paging, vehicles." },
			{ "abBottomLeft", "toggle", "Bottom left bar" },
			{ "abBottomRight", "toggle", "Bottom right bar" },
			{ "abRight", "toggle", "Right bar" },
			{ "abLeft", "toggle", "Left bar" },
			{ "abBar5", "toggle", "Bar 5" },
			{ "abBar6", "toggle", "Bar 6" },
			{ "abBar7", "toggle", "Bar 7" },
			{ "abLock", "toggle", "Lock buttons", help = "Locked: hold Shift to drag an action off a button. Never in combat." },
		},
	},
})

-- Each bar: the game's page for it (nil: the paged main bar), the game's binding names for
-- its keys, and its default place (bottom centre, above the game's bars).
-- the game's button art is drawn for its own size: buttons keep it and are scaled to the tile
local SIZE, GAP, TEMPLATE_SIZE = 36, 2, 45
local BARS = {
	{ id = "main", key = "abMain", title = "Main bar", bind = "ACTIONBUTTON", y = 160 },
	{ id = "bottomleft", key = "abBottomLeft", title = "Bottom left bar", page = 6, bind = "MULTIACTIONBAR1BUTTON", y = 200 },
	{ id = "bottomright", key = "abBottomRight", title = "Bottom right bar", page = 5, bind = "MULTIACTIONBAR2BUTTON", y = 240 },
	{ id = "right", key = "abRight", title = "Right bar", page = 3, bind = "MULTIACTIONBAR3BUTTON", y = 280 },
	{ id = "left", key = "abLeft", title = "Left bar", page = 4, bind = "MULTIACTIONBAR4BUTTON", y = 320 },
	{ id = "bar5", key = "abBar5", title = "Bar 5", page = 13, bind = "MULTIACTIONBAR5BUTTON", y = 360 },
	{ id = "bar6", key = "abBar6", title = "Bar 6", page = 14, bind = "MULTIACTIONBAR6BUTTON", y = 400 },
	{ id = "bar7", key = "abBar7", title = "Bar 7", page = 15, bind = "MULTIACTIONBAR7BUTTON", y = 440 },
}
local bars = {}         -- id -> header frame once built
local bySlot = {}       -- slot -> buttons showing it now (fixed bars, and the main bar's page)

-- The main bar's page, as the game pages its own: vehicle, override and temporary form
-- first, in the game's order, each its own state so a change between them runs the snippet
-- again, which reads that state's page from the game's own index; then Shift-scroll
-- paging; stances and forms (a druid's prowl on page 8, as Bartender4); else page 1.
-- Possession has no page: its controls are the game's own bar, and the main bar pages on.
local function pageDriver()
	local d = { "[vehicleui]vehicle", "[overridebar]override", "[shapeshift]temp" }
	for i = 2, 6 do d[#d + 1] = ("[bar:%d]%d"):format(i, i) end
	if HB.MyClass() == "DRUID" then d[#d + 1] = "[bonusbar:1,stealth:1]8" end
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

local function paint(b)
	local slot = slotOf(b)
	if not C_ActionBar.HasAction(slot) then
		b.icon:Hide()
		b.count:SetText("")
		if b.cooldown.Clear then b.cooldown:Clear() end
		b:SetChecked(false)
		return
	end
	b.icon:SetTexture(C_ActionBar.GetActionTexture(slot))
	b.icon:Show()
	-- passed on as it comes (the game may hide it in combat), as the game's buttons do
	local ok, n = pcall(C_ActionBar.GetActionDisplayCount, slot)
	if ok then b.count:SetText(n) else b.count:SetText("") end
	paintCooldown(b, slot)
	-- usable, in range and active: values the game may hide in combat (secret) are never
	-- tested; the tint and check then stay as they were
	local usable, inRange = C_ActionBar.IsUsableAction(slot), C_ActionBar.IsActionInRange(slot)
	if not secret(usable) and not secret(inRange) then
		if inRange == false then b.icon:SetVertexColor(0.85, 0.2, 0.2)
		elseif usable then b.icon:SetVertexColor(1, 1, 1)
		else b.icon:SetVertexColor(0.4, 0.4, 0.4) end
	end
	local current, repeating = C_ActionBar.IsCurrentAction(slot), C_ActionBar.IsAutoRepeatAction(slot)
	if not secret(current) and not secret(repeating) then b:SetChecked((current or repeating) and true or false) end
end

-- which buttons show which slot (the main bar's change with its page)
local function indexSlots()
	wipe(bySlot)
	for _, bar in pairs(bars) do
		if bar:IsShown() then
			for _, b in ipairs(bar.buttons) do
				local s = slotOf(b)
				bySlot[s] = bySlot[s] or {}
				table.insert(bySlot[s], b)
				pcall(C_ActionBar.EnableActionRangeCheck, s, true)   -- the game then reports range changes
			end
		end
	end
end

local function paintBar(bar) for _, b in ipairs(bar.buttons) do paint(b) end end
local function paintAll()
	indexSlots()
	for _, bar in pairs(bars) do if bar:IsShown() then paintBar(bar) end end
end
local function paintSlot(slot)
	for _, b in ipairs(bySlot[slot] or {}) do paint(b) end
end

-- ---------------------------------------------------------------- keys
-- The keys bound to the game's buttons press ours (Bartender4's way): set again on every
-- binding change, out of combat (the game refuses overrides in combat).
local function bindBar(bar)
	ClearOverrideBindings(bar)
	if not HB.db[bar.def.key] then return end   -- a bar shown only in unlock mode takes no keys
	for i, b in ipairs(bar.buttons) do
		local keys = { GetBindingKey(bar.def.bind .. i) }
		for _, key in ipairs(keys) do
			if key and key ~= "" then SetOverrideBindingClick(bar, false, key, b:GetName(), "LeftButton") end
		end
		b.hotkey:SetText(keyText(keys[1]))
	end
end

local function bindAll()
	if InCombatLockdown() then HB.AfterCombat("actionbarKeys", bindAll) return end
	for _, bar in pairs(bars) do bindBar(bar) end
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

local function makeButton(bar, i)
	local b = CreateFrame("CheckButton", "HaploBoxAction" .. bar.def.id .. i, bar, "SecureActionButtonTemplate, ActionButtonTemplate")
	b.header = bar   -- not "bar": the game's template reads that field as one of its own bars
	local scale = SIZE / TEMPLATE_SIZE
	b:SetScale(scale)
	b:SetPoint("LEFT", bar, "LEFT", (i - 1) * (SIZE + GAP) / scale, 0)   -- in the button's own scale
	b:SetAttribute("flyoutDirection", "UP")
	b:SetAttribute("type", "action")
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
	b.count, b.hotkey = b.Count, b.HotKey
	S.TextShadow(b.count, true)
	S.TextShadow(b.hotkey, true)
	b:SetScript("OnDragStart", dragStart)
	b:SetScript("OnReceiveDrag", receive)
	b:SetScript("PostClick", paint)
	return b
end

local function buildBar(def)
	local bar = CreateFrame("Frame", "HaploBoxActionBar" .. def.id, UIParent, "SecureHandlerStateTemplate")
	bar.def, bar.posKey = def, "abPos" .. def.id
	bar.defaultPoint = { "BOTTOM", 0, def.y }
	bar:SetSize(12 * SIZE + 11 * GAP, SIZE)
	bar.buttons = {}
	for i = 1, 12 do bar.buttons[i] = makeButton(bar, i) end
	if not def.page then
		bar:SetAttribute("actionpage", 1)
		bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
		RegisterStateDriver(bar, "page", pageDriver())
		-- the page changed (the game ran the snippet): repaint the bar's new slots; hooked,
		-- as the state template owns the script
		bar:HookScript("OnAttributeChanged", function(self, name)
			if name == "actionpage" then indexSlots() paintBar(self) end
		end)
	end
	bars[def.id] = bar
	return bar
end

-- Out of combat: builds, places and shows the wanted bars, binds their keys.
local function apply()
	if InCombatLockdown() then HB.AfterCombat("actionbars", apply) return end
	for _, def in ipairs(BARS) do
		local on = HB.db[def.key] and true or false
		local bar = bars[def.id] or (on and buildBar(def))
		if bar then
			HB.Unlock.PlaceWindow(bar)
			bar:SetShown(on or bar.previewing == true)
		end
	end
	bindAll()
	paintAll()
end

-- one unlock element per bar
local function element(def)
	local function get() return bars[def.id] end
	local function place() if get() then HB.Unlock.PlaceWindow(get()) end end
	return {
		title = def.title,
		frame = get,
		place = function(left, top) HB.layout["abPos" .. def.id] = { left, top } place() end,
		reset = function() HB.layout["abPos" .. def.id] = nil place() end,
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
			bar:SetShown(on or HB.db[def.key] and true or false)
			HB.Unlock.PlaceWindow(bar)
		end,
	}
end

function M:OnEnable()
	HB.UpdateActionBars = apply
	for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED" }) do
		self:RegisterEvent(e, function(slot)
			if slot == 0 or not slot then paintAll() else paintSlot(slot) end
		end)
	end
	self:RegisterEvent("ACTION_RANGE_CHECK_UPDATE", function(slot) if slot then paintSlot(slot) end end)
	for _, e in ipairs({ "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_UPDATE_STATE",
		"UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
		self:RegisterEvent(e, paintAll)
	end
	self:RegisterEvent("UPDATE_BINDINGS", bindAll)
	for _, def in ipairs(BARS) do HB.Unlock.Register("actionbar-" .. def.id, element(def)) end
	apply()
end
