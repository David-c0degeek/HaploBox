-- Unit frame kit: the parts every HaploBox unit frame is built from, so the team
-- frame and the other unit frames draw and click the same way.
--   * Bars and plain textures in the style kit's colours.
--   * Painters for health, power and range. Values the game hides in combat (secrets)
--     only reach StatusBar values and SetFormattedText, never a Lua compare or sum.
--   * Secure unit buttons: left click targets, right click opens the unit's menu, and
--     click-casting finds every one of them (HB.Kit.Buttons, HB.Kit.Created).
--   * Hiding a game frame that a HaploBox frame replaces (HB.Kit.HideBlizzard).
-- Secure attributes are only set out of combat, by the caller.
local HB = HaploBox
local secret = HB.secret

local K = {}
HB.Kit = K

function K.Solid(parent, layer, c)
	local t = parent:CreateTexture(nil, layer)
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return t
end

function K.Bar(parent, fg, bg)
	local b = CreateFrame("StatusBar", nil, parent)
	b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	b:SetStatusBarColor(fg[1], fg[2], fg[3])
	b:SetMinMaxValues(0, 1)
	b:SetValue(0)
	b.back = K.Solid(b, "BACKGROUND", bg)
	b.back:SetAllPoints()
	return b
end

-- A game answer that is readable: nil when the call fails or the value is secret.
local function safe(fn, ...)
	local ok, v = pcall(fn, ...)
	if ok and not secret(v) then return v end
end

-- ---------------------------------------------------------------- painters
-- Health into a bar and its text: "offline", "dead", the percent, or with deficit the
-- missing health ("-1234"); the game's own numbers when the values are secret.
function K.PaintHealth(bar, text, u, deficit)
	if not u or not UnitExists(u) then
		bar:SetMinMaxValues(0, 1) bar:SetValue(0)
		text:SetText("")
		return
	end
	if safe(UnitIsConnected, u) == false then text:SetText("|cff999999offline|r") bar:SetValue(0) return end
	if safe(UnitIsDeadOrGhost, u) then text:SetText("|cffff5555dead|r") bar:SetValue(0) return end
	local h, m = UnitHealth(u), UnitHealthMax(u)
	bar:SetMinMaxValues(0, m)
	bar:SetValue(h)
	if deficit then
		-- missing health: plain numbers out of combat, the game's own number (display
		-- only) when they are secret; else the percent below
		if not secret(h) and not secret(m) then
			text:SetText(m - h > 0 and ("-" .. (m - h)) or "")
			return
		elseif UnitHealthMissing and pcall(function()
			local missing = UnitHealthMissing(u, true)
			local su = C_StringUtil
			-- secret: nothing at full health (no Lua comparison; both take secrets)
			if su and su.TruncateWhenZero and su.WrapString then
				text:SetFormattedText("%s", su.WrapString(su.TruncateWhenZero(missing), "-"))
			else
				text:SetFormattedText("-%d", missing)
			end
		end) then
			return
		end
	end
	if not secret(h) and not secret(m) then
		text:SetText(m > 0 and (math.floor(h / m * 100 + 0.5) .. "%") or "")
	elseif UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
		local ok = pcall(function()
			text:SetFormattedText("%.0f%%", UnitHealthPercent(u, true, CurveConstants.ScaleTo100))
		end)
		if not ok then text:SetText("") end
	else
		text:SetText("")
	end
end

-- Power into a bar, in the game's colour for the power type when it is readable.
function K.PaintPower(bar, u)
	if not u or not UnitExists(u) then bar:SetMinMaxValues(0, 1) bar:SetValue(0) return end
	local _, token = UnitPowerType(u)
	local col = token and not secret(token) and PowerBarColor and PowerBarColor[token]
	local base = HB.THEME.power
	if col then bar:SetStatusBarColor(col.r, col.g, col.b) else bar:SetStatusBarColor(base[1], base[2], base[3]) end
	bar:SetMinMaxValues(0, UnitPowerMax(u))
	bar:SetValue(UnitPower(u))
end

-- Out of range fades the frame to half; no unit dims it more; unknown range keeps it full.
function K.PaintRange(f, u)
	if not u then f:SetAlpha(0.45) return end
	if u == "player" then f:SetAlpha(1) return end
	local ok, inRange, checked = pcall(UnitInRange, u)
	if not ok then f:SetAlpha(1) return end
	if secret(inRange) then
		if f.SetAlphaFromBoolean then pcall(f.SetAlphaFromBoolean, f, inRange, 1, 0.5) else f:SetAlpha(1) end
	elseif checked == false or secret(checked) then
		f:SetAlpha(1)
	else
		f:SetAlpha(inRange and 1 or 0.5)
	end
end

-- ---------------------------------------------------------------- secure unit buttons
-- Clique and other click-casting addons bind the frames listed in ClickCastFrames
-- (also when they load after HaploBox: they read the table at load). HaploBox's own
-- click-casting takes them back while it has bindings (ClickCast.lua).
HB.ClickCastGiven = {}  -- frames HaploBox has listed there now
local buttons = {}
-- Called with each new button (fn(button)); filled by parts while they start.
K.Created = {}

-- Makes a SecureUnitButtonTemplate button a HaploBox unit button. Out of combat.
function K.UnitButton(f)
	f:RegisterForClicks("AnyUp")
	-- only set here, never by a group header: a header button this code has not
	-- set up has no click action
	f:SetAttribute("type1", "target")
	f:SetAttribute("*type2", "togglemenu")   -- right click: the unit's menu, like the game's frames
	if HB.ClickCastOwnsFrames and HB.ClickCastOwnsFrames() then
		f.hbTaken = true
	else
		ClickCastFrames = ClickCastFrames or {}
		ClickCastFrames[f] = true
		HB.ClickCastGiven[f] = true
	end
	buttons[#buttons + 1] = f   -- listed before the hooks run, so a later apply finds it
	for _, fn in ipairs(K.Created) do
		local ok, err = pcall(fn, f)
		if not ok then HB.debug("unit button hook: " .. tostring(err)) end
	end
	return f
end

-- Every unit button made so far.
function K.Buttons()
	local out = {}
	for i, f in ipairs(buttons) do out[i] = f end
	return out
end

-- ---------------------------------------------------------------- aura rows
-- A block of aura icons the game itself fills and paints (an aura container): icon, time
-- left, stacks and, on debuffs, the dispel colour, so it keeps working in combat while
-- aura data is secret. Each group (debuffs, buffs...) starts on a new line and wraps after
-- perLine icons, growing right and down from the top left corner. Out of combat: the game
-- refuses unit and filter changes in combat. nil when this client has no aura containers
-- or the game refused the setup, so a caller keeps whatever it would replace.
-- opts: name, size, perLine, groups = { { key, filter ("HELPFUL", "HARMFUL", "HARMFUL|PLAYER"),
-- max, debuff (dispel border), cancel (right click cancels the aura, as on the game's buff
-- frame; the game does it, on that exact aura) }, ... }
local function auraButton(ab, opts)
	local icon = ab:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(ab)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pcall(ab.SetIcon, ab, icon)
	local ok, cd = pcall(CreateFrame, "Cooldown", nil, ab, "CooldownFrameTemplate")
	if ok and cd then
		cd:SetAllPoints(ab)
		if cd.SetDrawEdge then cd:SetDrawEdge(false) end
		pcall(ab.SetDurationCooldown, ab, cd)
	end
	local count = ab:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	count:SetPoint("BOTTOMRIGHT", ab, "BOTTOMRIGHT", -1, 1)
	pcall(ab.SetApplicationCount, ab, count)
	if opts.debuff and ab.AddDispelTypeTexture then
		local border = ab:CreateTexture(nil, "OVERLAY")
		border:SetAllPoints(ab)
		local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
		pcall(ab.AddDispelTypeTexture, ab, border, {
			showIcon = false, showWhenHarmful = true, showWhenHelpful = false,
			showWithoutDispelType = true, style = style and style.Border or nil,
		})
	end
	if opts.cancel then pcall(ab.SetCancelAuraButtons, ab, "RightButtonUp") end
end

local GAP = 2
local function span(size, n) return n * size + (n - 1) * GAP end

local function auraLayout(size, newLine)
	return { elementWidth = size, elementHeight = size, elementSpacing = GAP, lineSpacing = GAP,
		groupLineSpacing = GAP, forceNewLine = newLine or nil }
end

-- The holder (moved in unlock mode) spans every icon the game may draw: perLine wide
-- and every group's lines high; without wrapping, each group is one long line.
local function fit(holder)
	local size, lines, widest = holder.size, 0, 0
	for _, g in ipairs(holder.groups) do
		local per = holder.wraps and holder.perLine or g.max
		lines = lines + math.ceil(g.max / per)
		widest = math.max(widest, math.min(per, g.max))
	end
	holder:SetSize(span(size, widest), span(size, lines))
end

function K.AuraRow(parent, unit, opts)
	local holder = CreateFrame("Frame", opts.name, parent)
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	if not ok or not c then holder:Hide() return nil end
	c:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	holder.container, holder.size, holder.perLine, holder.groups = c, opts.size, opts.perLine, opts.groups
	for i, g in ipairs(opts.groups) do
		local style = { debuff = g.debuff, cancel = g.cancel }
		local okGroup = pcall(c.AddAuraGroup, c, g.key, g.filter, {
			maxFrameCount = g.max, sortMethod = 0, sortDirection = 0,
			layout = auraLayout(opts.size, i > 1),
			initializeFrame = function(ab) auraButton(ab, style) end,
		})
		if not okGroup then holder:Hide() return nil end
	end
	if not pcall(c.SetUnit, c, unit) then holder:Hide() return nil end
	holder.wraps = c.SetFlowLayoutMaximumLineSize ~= nil
		and pcall(c.SetFlowLayoutMaximumLineSize, c, span(opts.size, opts.perLine) + 0.5)
	fit(holder)
	return holder
end

-- Out of combat: new filters (key -> filter) for a block K.AuraRow made. Its icon size is
-- fixed when it is made (a new size takes a /reload): the game takes each group's layout
-- and the line break one by one, and a refused part would leave the block half resized.
function K.SetAuraRow(holder, filters)
	local c = holder.container
	for key, filter in pairs(filters) do pcall(c.SetAuraGroupFilterString, c, key, filter) end
end

-- Any time: the block reads its unit again (the target or focus changed).
function K.RefreshAuraRow(holder)
	local c = holder.container
	if c.UpdateAllAuras then pcall(c.UpdateAllAuras, c) end
end

-- ---------------------------------------------------------------- the game's frames
-- The game's unit frames, cast bar and bars are Edit Mode frames: Edit Mode replaces
-- their Hide and SetShown with its own code, which lays the frames out again and can
-- be blocked in combat. So a replaced frame is muted (its events unregistered) and put
-- under one hidden frame instead, out of combat and never while Edit Mode is open; it
-- waits for both to end, and is hidden then only if still wanted (still(), when given).
-- It comes back with a /reload.
local hiddenParent
local waiting = {}
local exitHooked = false

local function editModeOpen()
	local e = EditModeManagerFrame
	return e and e.IsEditModeActive and e:IsEditModeActive() and true or false
end

local function hideNow(f)
	if not hiddenParent then
		hiddenParent = CreateFrame("Frame", nil, UIParent)
		hiddenParent:Hide()
	end
	f:UnregisterAllEvents()
	f:SetParent(hiddenParent)
	f.hbHidden = true
end

local function flush()
	if InCombatLockdown() or editModeOpen() then return end   -- both are checked again
	for f, still in pairs(waiting) do
		if still == true or still() then hideNow(f) end
	end
	wipe(waiting)
end

local function later()
	if InCombatLockdown() then HB.AfterCombat("kitHideBlizzard", function() later() end) return end
	flush()
end

function K.HideBlizzard(f, still)
	if not f or f.hbHidden then return end
	if not InCombatLockdown() and not editModeOpen() then hideNow(f) return end
	waiting[f] = still or true
	if InCombatLockdown() then HB.AfterCombat("kitHideBlizzard", later) end
	if editModeOpen() and not exitHooked and EditModeManagerFrame.ExitEditMode then
		exitHooked = true
		hooksecurefunc(EditModeManagerFrame, "ExitEditMode", later)
	end
end
