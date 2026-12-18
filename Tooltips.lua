-- The tooltip look: the game's tooltips get the style kit's flat background, a
-- one-pixel edge, HaploBox's font and class-coloured player names.
-- Cosmetic only. It hooks after the game's own code (hooksecurefunc, HookScript,
-- TooltipDataProcessor post-calls) and never replaces a tooltip method. It never
-- touches the shared Font objects (GameTooltipText and others, also used by other
-- UI): only each tooltip's own line strings. The unit health bar under a tooltip has
-- a secure mixin and is left alone.
local HB = HaploBox

local M = HB.NewModule("tooltips", {
	home = "look", title = "Tooltip look",
	help = "The game's tooltips in the HaploBox look, with class-coloured names." })

-- the comparison tooltips next to a linked item are ItemRefShoppingTooltip1/2
local TIPS = { GameTooltip = true, ItemRefTooltip = true, ShoppingTooltip1 = true, ShoppingTooltip2 = true,
	ItemRefShoppingTooltip1 = true, ItemRefShoppingTooltip2 = true }
-- line string -> { base = the game's font file under ours, ours = the file we set };
-- addon-owned and weak, so nothing on the game's strings is written
local applied = setmetatable({}, { __mode = "k" })

local function managed(tip)
	local name = tip and tip.GetName and tip:GetName()
	return name and TIPS[name] and name or nil
end

local secret = HB.secret

-- One line string: the kit font at the string's own size, or with the game font
-- chosen, the game's font back. The game can give a reused line another font at any
-- time; a face that is not ours is the newest base and is recorded as such.
local function styleString(fs, path)
	local cur, size, flags = fs:GetFont()
	if not size then return end
	local rec = applied[fs]
	if path then
		if cur == path then return end
		local base = (rec and cur == rec.ours) and rec.base or cur
		if fs:SetFont(path, size, flags) then
			applied[fs] = { base = base, ours = path }
		else
			applied[fs] = nil
		end
	elseif rec then
		if cur == rec.ours then fs:SetFont(rec.base, size, flags) end
		applied[fs] = nil
	end
end

-- blizzard: tooltip-style
local function styleLines(tip, name)
	local path = HB.Style.Font("normal")
	for i = 1, tip:NumLines() or 0 do
		for _, side in ipairs({ "Left", "Right" }) do
			local fs = _G[name .. "Text" .. side .. i]
			if fs then styleString(fs, path) end
		end
	end
end

-- tooltips whose background is ours since the game last set its own; weak
local painted = setmetatable({}, { __mode = "k" })
local backdropHook = false   -- the game tells us when it sets a tooltip's background

local function styleBackdrop(tip)
	if not managed(tip) then return end
	local ns = tip.NineSlice
	if ns and ns.SetCenterColor then
		ns:SetCenterColor(HB.Style.Color("bg"))
		ns:SetBorderColor(0, 0, 0, 0)
		HB.Style.Border(ns, "none", "border")
		painted[tip] = true
	end
end
local function restyleLines(tip)
	local name = managed(tip)
	if name then styleLines(tip, name) end
end
local function restyle(tip)
	styleBackdrop(tip)
	restyleLines(tip)
end
-- a show: the lines, and the background unless the game's hook already gave it ours
-- (the game sets a background at load, before any hook: the first show paints it)
local function onShow(tip)
	if not (backdropHook and painted[tip]) then styleBackdrop(tip) end
	restyleLines(tip)
end

-- a player's name in its class colour; nothing when the game keeps the unit secret
-- blizzard: tooltip-style
local function colourName(tip)
	local name = managed(tip)
	if not name or not tip.GetUnit then return end
	local _, unit = tip:GetUnit()
	if not unit or secret(unit) then return end
	local isPlayer = UnitIsPlayer(unit)
	if secret(isPlayer) or not isPlayer then return end
	local _, classFile = UnitClass(unit)
	local r, g, b = HB.Style.ClassColor(classFile)
	local line = _G[name .. "TextLeft1"]
	if r and line then line:SetTextColor(r, g, b) end
end

-- The linked-item tooltip's close X in the kit look: art of ours over the game's
-- button, which stays the one thing clicked (its own script closes the tooltip); the
-- game's red X fades only once our art sits on it. Anything refused: the game's X stays.
-- blizzard: tooltip-style
local function styleCloseButton()
	local tip = ItemRefTooltip
	local close = tip and tip.CloseButton
	if type(close) ~= "table" or not HB.Skins.AnchorSafe(close) then return end
	local okLevel, level = pcall(close.GetFrameLevel, close)
	level = okLevel and HB.Readable(level, "number")
	if not level then return end
	local art = CreateFrame("Frame", nil, tip)
	art:Hide()
	local placed = pcall(function()
		art:SetAllPoints(close)
		art:SetFrameLevel(level + 1)
	end)
	if not placed then return end
	HB.Style.Border(art, "control", "unknown")
	art.label = HB.Style.Text(art, 12)
	art.label:SetPoint("CENTER", 0, 1)
	art.label:SetText("x")
	art.label:SetTextColor(HB.Style.Color("text"))
	local hovered = pcall(function()
		close:HookScript("OnEnter", function() art.label:SetTextColor(HB.Style.Color("accent")) end)
		close:HookScript("OnLeave", function() art.label:SetTextColor(HB.Style.Color("text")) end)
	end)
	if not hovered or not pcall(close.SetAlpha, close, 0) then return end
	art:Show()
	HB.Test.TooltipCloseArt = art
end

function M:OnEnable()
	styleCloseButton()
	self:RegisterCallback("StyleChanged", function()
		for name in pairs(TIPS) do
			local tip = _G[name]  -- blizzard: tooltip-style
			if tip and tip:IsShown() then restyle(tip) end
		end
	end)
	-- each hook does its own part once: the game setting a background (ours follows),
	-- a show (lines; the background when ours is not on yet), new lines (lines only)
	if SharedTooltip_SetBackdropStyle then
		backdropHook = true
		hooksecurefunc("SharedTooltip_SetBackdropStyle", styleBackdrop)  -- blizzard: tooltip-style
	end
	for name in pairs(TIPS) do
		local tip = _G[name]  -- blizzard: tooltip-style
		if tip and tip.HookScript then tip:HookScript("OnShow", onShow) end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes or "ALL", restyleLines)
		local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
		if unitType then TooltipDataProcessor.AddTooltipPostCall(unitType, colourName) end
	end
end
