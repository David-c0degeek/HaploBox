-- Unit frame kit: the parts every HaploBox unit frame is built from, so the team
-- frame and the other unit frames draw and click the same way.
--   * Bars and plain textures in the style kit's colours.
--   * Painters for health, power and range. Values the game hides in combat (secrets)
--     only reach StatusBar values and SetFormattedText, never a Lua compare or sum.
--   * Secure unit buttons: left click targets, right click opens the unit's menu, and
--     click-casting finds every one of them (HB.Kit.Buttons, HB.Kit.Created).
--   * One cast bar driver (HB.Kit.ShowCast) and builder (HB.Kit.CastBar).
--   * Hiding a game frame that a HaploBox frame replaces (HB.Kit.HideBlizzard).
-- Secure attributes are only set out of combat, by the caller.
local HB = HaploBox
local S = HB.Style
local secret = HB.secret

local K = {}
HB.Kit = K

function K.Solid(parent, layer, c)
	local t = parent:CreateTexture(nil, layer)
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return t
end

function K.Bar(parent, fg, bg, name)
	local b = CreateFrame("StatusBar", name, parent)
	b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	b:SetStatusBarColor(fg[1], fg[2], fg[3])
	b:SetMinMaxValues(0, 1)
	b:SetValue(0)
	b.back = K.Solid(b, "BACKGROUND", bg)
	b.back:SetAllPoints()
	return b
end


-- ---------------------------------------------------------------- painters
-- Health into a bar and its text: "offline", "dead", the percent, or with deficit the
-- missing health ("-1234"); the game's own numbers when the values are secret.
-- stands in for a text a caller does not show (text nil)
local noText = { SetText = function() end, SetFormattedText = function() end }

-- The bar, and when given its text: percent, or missing health (deficit).
function K.PaintHealth(bar, text, u, deficit)
	text = text or noText
	if not u or not UnitExists(u) then
		bar:SetMinMaxValues(0, 1) bar:SetValue(0)
		text:SetText("")
		return
	end
	if HB.Call(UnitIsConnected, u) == false then text:SetText("|cff999999offline|r") bar:SetValue(0) return end
	if HB.Call(UnitIsDeadOrGhost, u) then text:SetText("|cffff5555dead|r") bar:SetValue(0) return end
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
-- dim: a factor (0-1) for darker colours, 1 by default
function K.PaintPower(bar, u, dim)
	if not u or not UnitExists(u) then bar:SetMinMaxValues(0, 1) bar:SetValue(0) return end
	local _, token = UnitPowerType(u)
	local col = token and not secret(token) and PowerBarColor and PowerBarColor[token]
	local base = HB.Style.COLORS.power
	local d = dim or 1
	if col then bar:SetStatusBarColor(col.r * d, col.g * d, col.b * d) else bar:SetStatusBarColor(base[1] * d, base[2] * d, base[3] * d) end
	bar:SetMinMaxValues(0, UnitPowerMax(u))
	bar:SetValue(UnitPower(u))
end

-- A unit's health or power as a text: "6663 100%" (value and percent) or the value only.
-- Values the game hides in combat go through the game's own formatting, never Lua
-- arithmetic or comparisons.
local function percentOf(u, kind)
	local v, m
	if kind == "health" then v, m = UnitHealth(u), UnitHealthMax(u) else v, m = UnitPower(u), UnitPowerMax(u) end
	if not secret(v) and not secret(m) then return (m and m > 0) and v / m * 100 or 0, true end
	local scale = CurveConstants and CurveConstants.ScaleTo100
	if not scale then return nil, false end
	local ok, p
	if kind == "health" then
		if UnitHealthPercent then ok, p = pcall(UnitHealthPercent, u, true, scale) end
	elseif UnitPowerPercent then
		ok, p = pcall(UnitPowerPercent, u, nil, false, scale)
	end
	if ok then return p, true end
	return nil, false
end

local function abbreviated(v)
	if AbbreviateNumbers then
		local ok, s = pcall(AbbreviateNumbers, v)
		if ok then return s, true end
	end
	if not secret(v) then return tostring(v), true end
	return nil, false
end

-- prefix: text before the percent instead of the value (the level: "60 100%")
function K.PaintValue(text, u, kind, withPercent, prefix)
	if not u or not UnitExists(u) then text:SetText("") return end
	if kind == "health" then
		if HB.Call(UnitIsConnected, u) == false then text:SetText("|cff999999offline|r") return end
		if HB.Call(UnitIsDeadOrGhost, u) then text:SetText("|cffff5555dead|r") return end
	end
	local s, hasValue
	if prefix then s, hasValue = prefix, true
	elseif kind == "health" then s, hasValue = abbreviated(UnitHealth(u))
	else s, hasValue = abbreviated(UnitPower(u)) end
	local p, hasPercent = nil, false
	if withPercent then p, hasPercent = percentOf(u, kind) end
	local ok = pcall(function()
		if hasValue and hasPercent then text:SetFormattedText("%s %.0f%%", s, p)
		elseif hasValue then text:SetFormattedText("%s", s)
		else text:SetText("") end
	end)
	if not ok then text:SetText("") end
end

-- A unit's face: the 3D model when the client has one, else the game's 2D portrait.
-- a 3D face, with a flat one on the same spot for when the game refuses the model
function K.Portrait(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexCoord(0.15, 0.85, 0.15, 0.85)
	local ok, m = pcall(CreateFrame, "PlayerModel", nil, parent)
	if ok and m and m.SetUnit then
		t:SetAllPoints(m)
		t:Hide()
		return { model = m, texture = t, frame = m }
	end
	return { texture = t, frame = t }
end

-- The model needs the unit's identity, which the game hides in combat for some units:
-- then the flat face, and never the last unit's face.
function K.PaintPortrait(p, u)
	local has = u and UnitExists(u)
	if p.model then
		local ok, set = false, false
		if has then ok, set = pcall(p.model.SetUnit, p.model, u) end
		if ok and set then   -- SetUnit answers whether it took the unit
			if p.model.SetPortraitZoom then pcall(p.model.SetPortraitZoom, p.model, 1) end
			p.model:Show()
			p.texture:Hide()
			return
		end
		p.model:Hide()
	end
	p.texture:SetShown(has and SetPortraitTexture ~= nil and pcall(SetPortraitTexture, p.texture, u) or false)
end

-- ---------------------------------------------------------------- model viewer
-- A unit's whole model. The player is drawn as the game's character sheet draws it
-- (its ModelScene camera, shapeshift forms included); another unit as the game's inspect
-- window draws it (a PlayerModel). Turn by dragging or the arrow buttons, zoom with the
-- wheel, put back with Reset. The kit equips nothing; a caller may take drops (opts.onDrop).
local TURN = 2            -- radians a second while an arrow is held (a drag across the viewer: half a turn)
local ZOOM_STEP = 0.1

-- blizzard: model-kit
local function sceneFor(holder)
	if holder.scene ~= nil then return holder.scene or nil end
	local ok, s = pcall(CreateFrame, "ModelScene", nil, holder, "PanningModelSceneMixinTemplate")
	holder.scene = ok and s and ModelSceneUtil and s or false
	if holder.scene then
		holder.scene:SetAllPoints(holder)
		holder.scene:Hide()
		if holder.onDrop then
			holder.scene:SetScript("OnReceiveDrag", holder.onDrop)
			holder.scene:HookScript("OnMouseUp", function(_, button) if button == "LeftButton" then holder.onDrop() end end)
		end
	end
	return holder.scene or nil
end

local function modelFor(holder)
	if holder.model ~= nil then return holder.model or nil end
	local ok, m = pcall(CreateFrame, "PlayerModel", nil, holder)
	holder.model = ok and m and m.SetUnit and m or false
	if holder.model then
		local m2 = holder.model
		m2:SetAllPoints(holder)
		m2:EnableMouse(true)
		m2:EnableMouseWheel(true)
		m2:Hide()
		m2:SetScript("OnMouseDown", function(self, button)
			if button == "LeftButton" then self.dragX = GetCursorPosition() end
		end)
		m2:SetScript("OnMouseUp", function(self, button)
			self.dragX = nil
			if holder.onDrop and button == "LeftButton" then holder.onDrop() end
		end)
		if holder.onDrop then m2:SetScript("OnReceiveDrag", holder.onDrop) end
		m2:SetScript("OnMouseWheel", function(self, delta)
			holder.zoom = math.max(0, math.min(1, (holder.zoom or 0) + delta * ZOOM_STEP))
			self:SetPortraitZoom(holder.zoom)
		end)
	end
	return holder.model or nil
end

local function turnModel(holder, by)
	holder.facing = ((holder.facing or 0) + by) % (2 * math.pi)
	holder.model:SetFacing(holder.facing)
end

-- ends a turn in progress: an arrow held, the scene's camera yaw, a drag
local function stopTurning(holder)
	holder.turning = nil
	if holder.scene then holder.scene:StopCameraYaw() end
	if holder.model then holder.model.dragX = nil end
end

local function refuse(holder)
	holder.active = nil
	holder:Hide()
	return false
end

-- player: the scene path; another unit, or a creature display (a mount), the model path.
-- False, and nothing shown, when the unit is gone or the game refuses it.
local function show(holder)
	stopTurning(holder)
	local u, creature = holder.unit, holder.creature
	if not (creature or (u and UnitExists(u))) then return refuse(holder) end
	local scene = not creature and UnitIsUnit(u, "player") and sceneFor(holder)
	if scene then
		if not pcall(ModelSceneUtil.SetUpCharacterSheetScene, scene) then scene:Hide() return refuse(holder) end
		if holder.model then holder.model:Hide() end
		scene:Show()
		holder.active = scene
	else
		local m = modelFor(holder)
		local ok, took = false, false
		if m and creature then
			ok = pcall(m.SetDisplayInfo, m, creature)
			took = ok
		elseif m then
			ok, took = pcall(m.SetUnit, m, u)
		end
		if not (ok and took) then return refuse(holder) end
		if holder.scene then holder.scene:Hide() end
		holder.facing, holder.zoom = 0, 0
		m:SetFacing(0)
		m:SetPortraitZoom(0)
		m:Show()
		holder.active = m
	end
	holder:Show()
	return true
end

local function arrow(holder, text, dir)
	local b = HB.UI.Button(holder, text, 22, 20)
	b:SetScript("OnMouseDown", function()
		holder.turning = dir
		if holder.active == holder.scene then holder.scene:AdjustCameraYaw(dir < 0 and "left" or "right", 0.05) end
	end)
	b:SetScript("OnMouseUp", function() stopTurning(holder) end)
	return b
end

-- opts.onDrop: called for a drop on the model and a left click on it (the caller decides
-- what a held item does); without it nothing happens
function K.Model(parent, opts)
	local holder = CreateFrame("Frame", nil, parent)
	holder.onDrop = opts and opts.onDrop
	holder:Hide()
	holder.left = arrow(holder, "<", -1)
	holder.left:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 4, 4)
	holder.right = arrow(holder, ">", 1)
	holder.right:SetPoint("LEFT", holder.left, "RIGHT", 2, 0)
	holder.reset = HB.UI.Button(holder, "Reset", 46, 20)
	holder.reset:SetPoint("LEFT", holder.right, "RIGHT", 2, 0)
	holder.reset:SetScript("OnClick", function() holder:Reset() end)
	holder:SetScript("OnUpdate", function(self, elapsed)
		local m = self.active
		if not (m and m == self.model) then return end
		if self.turning then turnModel(self, self.turning * TURN * elapsed) end
		if m.dragX then
			local x = GetCursorPosition()
			turnModel(self, (x - m.dragX) / math.max(1, self:GetWidth() or 0) * math.pi)
			m.dragX = x
		end
	end)
	holder:SetScript("OnHide", stopTurning)
	holder:RegisterEvent("UNIT_MODEL_CHANGED")
	holder:SetScript("OnEvent", function(self, _, u)
		if self.unit and u and self:IsShown() and UnitIsUnit(u, self.unit) then show(self) end
	end)
	function holder:SetUnit(u) self.unit, self.creature = u, nil return show(self) end
	function holder:SetCreature(displayID) self.unit, self.creature = nil, displayID return show(self) end
	function holder:Reset() return show(self) end
	return holder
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
-- the game lays the buttons out but never sizes them: each is sized here. As on the game's
-- buff frame: the icon on top, the time left under it in small yellow text.
local TIME_H = 12   -- the line under each icon for its time
-- the look a block's icons share (shadow under their text); later icons take it too
local function lookButton(ab, look)
	S.TextShadow(ab.hbTime, look.textShadow)
	S.TextShadow(ab.hbCount, look.textShadow)
end

local function auraButton(ab, opts)
	ab:SetSize(opts.size, opts.size + TIME_H)
	-- the icon's square: a one-pixel HaploBox edge round the icon, inset by that pixel
	local face = CreateFrame("Frame", nil, ab)
	face:SetSize(opts.size, opts.size)
	face:SetPoint("TOP", ab, "TOP", 0, 0)
	S.Border(face, "bg", "border")
	local icon = face:CreateTexture(nil, "ARTWORK", nil, 0)
	S.Inset(icon, face)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local okIcon, err = pcall(ab.SetIcon, ab, icon)
	if not okIcon then opts.broken = true HB.debug("aura icon refused: " .. tostring(err)) return end
	-- time left under the icon (the game's formatting: 53m, 1h), no swipe
	local left = ab:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormalSmall")
	left:SetPoint("TOP", icon, "BOTTOM", 0, -1)
	local okLeft, errLeft = pcall(ab.SetDurationText, ab, left)
	if not okLeft then HB.debug("aura time text refused: " .. tostring(errLeft)) end
	-- stacks big and outlined as on the game's buff frame (14 on its 30 pixel icons)
	local count = face:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	S.SetFont(count, math.max(11, math.floor(opts.size * 0.5 + 0.5)), "OUTLINE")
	count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
	pcall(ab.SetApplicationCount, ab, count)
	ab.hbFace, ab.hbTime, ab.hbCount = face, left, count
	opts.look.buttons[#opts.look.buttons + 1] = ab
	lookButton(ab, opts.look)
	-- debuffs: the edge in the dispel type's colour. A flat square under the icon the game
	-- tints itself (secret-safe); hidden until the game takes it, so a refusal leaves the
	-- HaploBox edge
	if opts.debuff and ab.AddDispelTypeTexture then
		local tint = face:CreateTexture(nil, "ARTWORK", nil, -1)
		tint:SetAllPoints(face)
		tint:SetColorTexture(1, 1, 1, 1)
		tint:Hide()
		local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
		local okTint, errTint = pcall(ab.AddDispelTypeTexture, ab, tint, {
			showIcon = false, showWhenHarmful = true, showWhenHelpful = false,
			showWithoutDispelType = true, style = style and style.PreserveAsset or nil,
		})
		if not okTint then HB.debug("aura dispel colour refused: " .. tostring(errTint)) end
	end
	if opts.cancel then pcall(ab.SetCancelAuraButtons, ab, "RightButtonUp") end
end

local GAP = 4
local function span(size, n) return n * size + (n - 1) * GAP end
local function high(size, lines) return span(size + TIME_H, lines) end

-- how many icons of a size fit in a width, with the gaps between them
function K.AuraPerLine(width, size) return math.max(1, math.floor((width + GAP) / (size + GAP))) end

local function auraLayout(size, newLine)
	return { elementWidth = size, elementHeight = size + TIME_H, elementSpacing = GAP, lineSpacing = GAP,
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
	holder:SetSize(span(size, widest), high(size, lines))
end

function K.AuraRow(parent, unit, opts)
	local holder = CreateFrame("Frame", opts.name, parent)
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")  -- blizzard: aura-templates
	if not ok or not c then holder:Hide() return nil end
	-- as wide as the holder, so icons can start from either side of it (K.SetAuraRowGrowth)
	c:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	c:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
	holder.container, holder.size, holder.perLine, holder.groups = c, opts.size, opts.perLine, opts.groups
	holder.look = { textShadow = opts.textShadow ~= false, buttons = {} }
	for i, g in ipairs(opts.groups) do
		local style = { debuff = g.debuff, cancel = g.cancel, size = opts.size, look = holder.look }
		local okGroup = pcall(c.AddAuraGroup, c, g.key, g.filter, {
			maxFrameCount = g.max, sortMethod = 0, sortDirection = 0,
			layout = auraLayout(opts.size, i > 1),
			initializeFrame = function(ab) auraButton(ab, style) end,
		})
		-- the game makes the first buttons at once: one it would not give an icon fails the block
		if not okGroup or style.broken then holder:Hide() return nil end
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

-- Out of combat: icons start at the right edge and grow left (a block on the right of the
-- screen), or start at the left and grow right.
function K.SetAuraRowGrowth(holder, fromRight)
	if holder.fromRight == fromRight then return end
	local c, dir = holder.container, AnchorUtil and AnchorUtil.FlowDirection
	if not (dir and c.SetFlowLayoutAnchorPoint and c.SetFlowLayoutGrowthDirection) then return end
	local okA = pcall(c.SetFlowLayoutAnchorPoint, c, fromRight and "TOPRIGHT" or "TOPLEFT")
	local okG = pcall(c.SetFlowLayoutGrowthDirection, c, fromRight and dir.Left or dir.Right, dir.Down)
	if okA and okG then holder.fromRight = fromRight return end
	-- half taken: back to what it was, so icons never start on one side and grow from the other
	pcall(c.SetFlowLayoutAnchorPoint, c, holder.fromRight and "TOPRIGHT" or "TOPLEFT")
	pcall(c.SetFlowLayoutGrowthDirection, c, holder.fromRight and dir.Left or dir.Right, dir.Down)
end

-- Any time: the shadow under a block's icon texts on or off
function K.SetAuraRowLook(holder, textShadow)
	local look = holder.look
	look.textShadow = textShadow
	for _, ab in ipairs(look.buttons) do lookButton(ab, look) end
end

-- Any time: the block reads its unit again (the target or focus changed).
function K.RefreshAuraRow(holder)
	local c = holder.container
	if c.UpdateAllAuras then pcall(c.UpdateAllAuras, c) end
end

-- ---------------------------------------------------------------- cast bars
-- One cast bar driver for every HaploBox cast bar (the cast bars and the team rows'
-- slim bars): a cast fills, a channel drains, from the game's start and end times; a
-- pushback (DELAYED, CHANNEL_UPDATE) reads them again. A cast whose timing the game hides
-- (secret, in combat) runs on the game's own timer (UnitCastingDuration or
-- UnitChannelDuration into a timer bar).
local CAST_COLOR, CHANNEL_COLOR = { 1.00, 0.82, 0.30 }, { 0.40, 0.85, 0.45 }
local LOCKED_COLOR, FAIL_COLOR = { 0.60, 0.60, 0.60 }, { 0.85, 0.20, 0.20 }
local FLASH_SECONDS = 1

local function readable(v) return type(v) == "number" and not secret(v) end

-- The unit's cast or channel as { kind, name, icon, start, stop, locked, id }; one the
-- game hides as { kind, name, icon, secret = true, lockedRaw } (its values only go to the
-- game's display calls); nil when there is none. Whether a value is secret is asked
-- before any comparison.
local function readCast(u)
	for _, kind in ipairs({ "cast", "channel" }) do
		local ok, name, _, icon, startMS, endMS, _, seventh, eighth = pcall(kind == "cast" and UnitCastingInfo or UnitChannelInfo, u)
		if ok then
			local lockedRaw   -- notInterruptible
			if kind == "cast" then lockedRaw = eighth else lockedRaw = seventh end
			if secret(name) or (name ~= nil and not (readable(startMS) and readable(endMS))) then
				return { kind = kind, name = name, icon = icon, secret = true, lockedRaw = lockedRaw }
			end
			if name ~= nil then
				if endMS <= startMS then return nil end
				return { kind = kind, name = name, icon = icon, start = startMS / 1000, stop = endMS / 1000,
					locked = not secret(lockedRaw) and lockedRaw == true,
					id = kind == "cast" and not secret(seventh) and seventh or nil }
			end
		end
	end
end

local function setColor(bar, c) bar:SetStatusBarColor(c[1], c[2], c[3]) end

-- The game's timer runs on a bar of its own over the cast bar (under its texts): a status
-- bar has no call that clears a timer, so the timer bar is hidden instead.
local function timerOf(bar)
	if not bar.timer then
		local t = CreateFrame("StatusBar", nil, bar)
		t:SetAllPoints()
		t:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		t:SetFrameLevel(bar:GetFrameLevel() + 1)
		if t.EnableMouse then t:EnableMouse(false) end
		bar.timer = t
	end
	return bar.timer
end
local function hideTimer(bar) if bar.timer then bar.timer:Hide() end end

-- forget: also drop what the bar knew of the last cast (another unit on the same token)
function K.StopCast(bar, forget)
	bar:SetScript("OnUpdate", nil)
	hideTimer(bar)
	bar:Hide()
	bar.castInfo = nil
	if forget then bar.lastCast, bar.flashUntil = nil, nil end
end

local function castTick(bar)
	local info, now = bar.castInfo, GetTime()
	if not info or now >= info.stop then return K.StopCast(bar) end
	local part = (now - info.start) / (info.stop - info.start)
	bar:SetValue(info.kind == "channel" and (1 - part) or part)
	if bar.timeText then bar.timeText:SetFormattedText("%.1f", info.stop - now) end
end

local function flashTick(bar)
	if GetTime() >= bar.flashUntil then K.StopCast(bar) end
end

-- the game's word for a cast that ended early, in red, for a moment
local function flash(bar, event)
	bar.castInfo = nil
	hideTimer(bar)
	bar.flashUntil = GetTime() + FLASH_SECONDS
	setColor(bar, FAIL_COLOR)
	bar:SetValue(1)
	if bar.nameText then
		bar.nameText:SetText(event == "UNIT_SPELLCAST_FAILED" and FAILED or INTERRUPTED)
	end
	if bar.timeText then bar.timeText:SetText("") end
	bar:Show()
	bar:SetScript("OnUpdate", flashTick)
end

-- did this event end the cast the bar showed early (the game's own tests): a cast by an
-- interrupt or failure with the same cast id; a channel by an interrupt, or by a stop
-- that names who interrupted it
local function endedEarly(last, event, castGUID, interruptedBy)
	if GetTime() >= last.stop then return false end
	if last.kind == "channel" then
		if event == "UNIT_SPELLCAST_INTERRUPTED" then return true end
		return event == "UNIT_SPELLCAST_CHANNEL_STOP" and (secret(interruptedBy) or interruptedBy ~= nil)
	end
	if event ~= "UNIT_SPELLCAST_INTERRUPTED" and event ~= "UNIT_SPELLCAST_FAILED" then return false end
	return last.id ~= nil and not secret(castGUID) and castGUID == last.id
end

-- Shows the unit's cast on a StatusBar (min 0, max 1) and keeps it running. event,
-- castGUID and interruptedBy: the unit event that asked and its arguments, if any. A bar
-- built with flash shows its cast interrupted or failed for a moment; others just go.
-- A hidden cast or channel on the game's timer (a cast fills, a channel drains, as the
-- readable ones do); a refused timer shows nothing. Not interruptible: grey, the game
-- choosing when that too is hidden.
local function showTimed(bar, u, info)
	local t = timerOf(bar)
	local channel = info.kind == "channel"
	local ok, dur = pcall(channel and UnitChannelDuration or UnitCastingDuration, u)
	if not ok or not pcall(t.SetTimerDuration, t, dur, Enum.StatusBarInterpolation.Immediate,
		channel and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime) then
		bar.lastCast = nil
		return K.StopCast(bar)
	end
	bar:SetScript("OnUpdate", nil)
	bar.castInfo, bar.lastCast, bar.flashUntil = info, info, nil
	bar:SetValue(0)
	local own = channel and CHANNEL_COLOR or CAST_COLOR
	setColor(t, own)
	if secret(info.lockedRaw) then
		local tex = t:GetStatusBarTexture()
		pcall(tex.SetVertexColorFromBoolean, tex, info.lockedRaw,
			CreateColor(LOCKED_COLOR[1], LOCKED_COLOR[2], LOCKED_COLOR[3], 1), CreateColor(own[1], own[2], own[3], 1))
	elseif info.lockedRaw == true then
		setColor(t, LOCKED_COLOR)
	end
	if bar.nameText then bar.nameText:SetText(info.name) end
	if bar.icon then bar.icon:SetTexture(info.icon) end
	if bar.timeText then bar.timeText:SetText("") end   -- no number the game hides
	t:Show()
	bar:Show()
end

function K.ShowCast(bar, u, event, castGUID, interruptedBy)
	local last = bar.lastCast
	if bar.flash and last and not last.secret and endedEarly(last, event, castGUID, interruptedBy) then
		bar.lastCast = nil
		return flash(bar, event)
	end
	local info = u and UnitExists(u) and readCast(u)
	-- a hidden cast has no id to match: an interrupt flashes it unless a new cast is already
	-- on; a hidden channel also by a stop that names who interrupted it
	if bar.flash and last and last.secret and not info and (event == "UNIT_SPELLCAST_INTERRUPTED"
		or last.kind == "channel" and event == "UNIT_SPELLCAST_CHANNEL_STOP" and (secret(interruptedBy) or interruptedBy ~= nil)) then
		bar.lastCast = nil
		return flash(bar, event)
	end
	if info and info.secret then return showTimed(bar, u, info) end
	-- a hidden cast ended without an interrupt: the game's own bar takes an interrupt only
	-- while its cast is on (CastingBarFrame.lua HandleInterruptOrSpellFailed), so later ones
	-- are another cast's
	if not info and last and last.secret then bar.lastCast = nil end
	if not info or GetTime() >= info.stop then
		if not (bar.flashUntil and GetTime() < bar.flashUntil) then K.StopCast(bar) end
		return
	end
	hideTimer(bar)
	bar.castInfo, bar.lastCast, bar.flashUntil = info, info, nil
	setColor(bar, info.locked and LOCKED_COLOR or info.kind == "channel" and CHANNEL_COLOR or CAST_COLOR)
	if bar.nameText then bar.nameText:SetText(info.name) end
	if bar.icon then bar.icon:SetTexture(info.icon) end
	bar:Show()
	bar:SetScript("OnUpdate", castTick)
	castTick(bar)
end

-- A cast bar with a background, named name when given; opts = { text (spell name and
-- time), icon (the spell's icon left of the bar, as tall as it; the caller sets its
-- width), flash }. The caller sizes and places it.
function K.CastBar(parent, name, opts)
	local b = K.Bar(parent, CAST_COLOR, HB.Style.COLORS.rowBg, name)
	b:Hide()
	b.flash = opts.flash
	if opts.text then
		-- above the game's timer bar
		local texts = CreateFrame("Frame", nil, b)
		texts:SetAllPoints()
		texts:SetFrameLevel(b:GetFrameLevel() + 2)
		b.nameText = texts:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		b.nameText:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.nameText:SetPoint("RIGHT", b, "RIGHT", -40, 0)
		b.nameText:SetJustifyH("LEFT")
		b.timeText = texts:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		b.timeText:SetPoint("RIGHT", b, "RIGHT", -4, 0)
	end
	if opts.icon then
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPRIGHT", b, "TOPLEFT", -2, 0)
		b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -2, 0)
	end
	return b
end

-- ---------------------------------------------------------------- the game's frames
-- The game's unit frames, cast bar and bars are Edit Mode frames: Edit Mode replaces
-- their Hide and SetShown with its own code, which lays the frames out again and can
-- be blocked in combat. So a replaced frame is muted (its events unregistered) and put
-- under one hidden frame instead, out of combat and never while Edit Mode is open; it
-- waits for both to end, and is hidden then only if still wanted (still(), when given).
-- It comes back with a /reload. (K.ParkBlizzard: a frame covered only for a while.)
local hiddenParent
local waiting = {}   -- HideBlizzard: frame -> still() or true
local hideStill = {} -- HideBlizzard: frame -> still() or true, kept to hide it again
local parks = {}     -- ParkBlizzard: frame -> { want, changed }
local pending = {}   -- WhenSafe: key -> fn
local parkedFrom = {} -- a parked frame -> the parent it had
local exitHooked = false
local parkNow, later, waitForCombatAndEditMode

-- blizzard: edit-mode-exit
local function editModeOpen()
	local e = EditModeManagerFrame
	return e and e.IsEditModeActive and e:IsEditModeActive() and true or false
end

local function hidden()
	if not hiddenParent then
		hiddenParent = CreateFrame("Frame", nil, UIParent)
		hiddenParent:Hide()
	end
	return hiddenParent
end

local function hideNow(f)
	hidden()
	f:UnregisterAllEvents()
	f:SetParent(hiddenParent)
	if f.hbHidden then return end
	f.hbHidden = true
	-- the game can move a hidden frame out again (Edit Mode re-parents the player's cast bar
	-- on every layout): it is hidden again a frame later, outside the game's call
	-- blizzard: cast-bars-hide
	hooksecurefunc(f, "SetParent", function(_, parent)
		if parent == hiddenParent then return end
		waiting[f] = hideStill[f]
		C_Timer.After(0, later)
	end)
end

-- park (want true) under the hidden frame, events kept, or give back to the parent it had,
-- only while it is still ours: another UI that moved it keeps its choice
parkNow = function(f, want, changed)
	if want then
		if f:GetParent() == hidden() then return end
		parkedFrom[f] = f:GetParent()
		f:SetParent(hiddenParent)
		if changed then pcall(changed, f) end
	elseif parkedFrom[f] then
		local from = parkedFrom[f]
		parkedFrom[f] = nil   -- given back before changed() asks
		if f:GetParent() == hiddenParent then
			f:SetParent(from)
			if changed then pcall(changed, f) end
		end
	end
end

local function flush()
	if InCombatLockdown() or editModeOpen() then return end   -- both are checked again
	-- by a list of the frames: what they run may hide or park another frame (a new key) or
	-- replace a waiting one (taken out here, so it is not run twice)
	local function each(t, fn)
		local keys = {}
		for f in pairs(t) do keys[#keys + 1] = f end
		for _, f in ipairs(keys) do
			local v = t[f]
			if v ~= nil then t[f] = nil fn(f, v) end
		end
	end
	each(waiting, function(f, still) if still == true or still() then hideNow(f) end end)
	each(parks, function(f, p) parkNow(f, p.want(), p.changed) end)
	local run = pending
	pending = {}
	for _, fn in pairs(run) do fn() end
end

later = function()
	if InCombatLockdown() then HB.AfterCombat("kitHideBlizzard", function() later() end) return end
	if editModeOpen() then waitForCombatAndEditMode() return end
	flush()
end

-- blizzard: edit-mode-exit
waitForCombatAndEditMode = function()
	if InCombatLockdown() then HB.AfterCombat("kitHideBlizzard", later) end
	if editModeOpen() and not exitHooked and EditModeManagerFrame.ExitEditMode then
		exitHooked = true
		hooksecurefunc(EditModeManagerFrame, "ExitEditMode", later)
	end
end

-- A game frame HaploBox covers for a while (the party or raid frames): want() true puts
-- it under the hidden frame, false gives it back; changed(f) runs after either (K.IsParked
-- tells which, so a given-back frame can redraw). Its
-- events stay, so it comes back working without a /reload. Out of combat and not while
-- Edit Mode is open; otherwise want() is asked again when both have ended.
function K.ParkBlizzard(f, want, changed)
	if not f then return end
	if not InCombatLockdown() and not editModeOpen() then parks[f] = nil parkNow(f, want(), changed) return end
	parks[f] = { want = want, changed = changed }
	waitForCombatAndEditMode()
end

-- is the frame parked under the hidden frame now (not only wanted there)
function K.IsParked(f) return f ~= nil and parkedFrom[f] ~= nil end

-- Runs fn now when out of combat and Edit Mode is closed, else once both have ended
-- (only the newest fn per key): for moving game frames Edit Mode lays out.
-- The player's map (or the given one) and position on it (0..1), as the world map
-- counts it, or nil where the game gives none (most instances, a map the player is not on).
function K.PlayerMapPosition(onMap)
	if IsInInstance and IsInInstance() then return end
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
	local mapID = onMap or C_Map.GetBestMapForUnit("player")
	if not mapID then return end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos or not pos.x or not pos.y or (pos.x == 0 and pos.y == 0) then return end
	return mapID, pos.x, pos.y
end

function K.WhenSafe(key, fn)
	if not InCombatLockdown() and not editModeOpen() then pending[key] = nil fn() return end
	pending[key] = fn
	waitForCombatAndEditMode()
end

function K.HideBlizzard(f, still)
	if not f or f.hbHidden then return end
	hideStill[f] = still or true
	if not InCombatLockdown() and not editModeOpen() then hideNow(f) return end
	waiting[f] = still or true
	waitForCombatAndEditMode()
end
