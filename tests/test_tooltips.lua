-- The tooltip look (Tooltips.lua): flat background, one-pixel edge, HaploBox's font
-- on each tooltip's own lines and class-coloured player names. Cosmetic hooks only.

local FIRA = "Interface\\AddOns\\HaploBox\\Media\\Fonts\\FiraSans-Medium.ttf"

test("a shown tooltip gets the kit's background, edge and font, keeping each line's size", function()
	login({}, standardTeam("Haplo"))
	showTooltip(GameTooltip, 2)
	local ns = GameTooltip.NineSlice
	eq(ns.center[1], 0.06, "kit background after the game's own style")
	eq(ns.borderColor[4], 0, "the game's border hidden")
	assert(ns.hbBorder, "one-pixel edge drawn")
	eq(GameTooltipTextLeft1.font, FIRA, "first line in Fira Sans")
	eq(GameTooltipTextLeft1.fontSize, 14, "its own size kept")
	eq(GameTooltipTextRight2.font, FIRA, "right column too")
	eq(GameTooltipTextLeft3.font, STANDARD_TEXT_FONT, "lines past NumLines untouched")
	eq(W.gameFontChanged, nil, "no shared Font object changed")
end)

test("switching to the game font puts the game's font back on a styled tooltip", function()
	login({}, standardTeam("Haplo"))
	showTooltip(GameTooltip, 1)
	eq(GameTooltipTextLeft1.font, FIRA, "styled")
	HB.SetOption("styleFont", "game")
	eq(GameTooltipTextLeft1.font, STANDARD_TEXT_FONT, "restored at once while shown")
end)

test("a player's name is class-coloured; a secret unit is left as the game shows it", function()
	login({}, standardTeam("Haplo"))
	GameTooltip.unit = "party1"
	showTooltip(GameTooltip, 2, Enum.TooltipDataType.Unit)
	eq(GameTooltipTextLeft1.color[1], 0.25, "mage colour")
	GameTooltipTextLeft1.color = nil
	W.secrets = { party1 = true }
	showTooltip(GameTooltip, 2, Enum.TooltipDataType.Unit)
	eq(GameTooltipTextLeft1.color, nil, "secret unit: no colour")
	W.secrets = nil
	GameTooltip.unit = nil
end)

test("tooltips switched off: the game's look stays", function()
	login({ modules = { tooltips = false } }, standardTeam("Haplo"))
	showTooltip(GameTooltip, 2)
	eq(GameTooltip.NineSlice.center[1], 0.1, "the game's background")
	eq(GameTooltip.NineSlice.hbBorder, nil, "no edge")
	eq(GameTooltipTextLeft1.font, STANDARD_TEXT_FONT, "the game's font")
end)

test("a tooltip HaploBox does not manage is left alone", function()
	login({}, standardTeam("Haplo"))
	local other = CreateFrame("GameTooltip", "SomeAddonTooltip")
	other.NineSlice = CreateFrame("Frame")
	other.NumLines = function() return 1 end
	showTooltip(other, 1)
	eq(other.NineSlice.hbBorder, nil, "not styled")
end)

test("a line the game gives another font while styled gets that font back with the game font choice", function()
	login({}, standardTeam("Haplo"))
	showTooltip(GameTooltip, 1)
	eq(GameTooltipTextLeft1.font, FIRA, "styled")
	-- the game reuses the line with another font object (as the auction house does)
	GameTooltipTextLeft1:SetFont("Fonts\\ARIALN.TTF", 13)
	showTooltip(GameTooltip, 1)
	eq(GameTooltipTextLeft1.font, FIRA, "restyled")
	eq(GameTooltipTextLeft1.fontSize, 13, "the new size kept")
	HB.SetOption("styleFont", "game")
	eq(GameTooltipTextLeft1.font, "Fonts\\ARIALN.TTF", "the newest game font comes back, not the first")
	-- after a restore the record is gone: a later game change is left alone
	GameTooltipTextLeft1:SetFont("Fonts\\SKURRI.TTF", 13)
	showTooltip(GameTooltip, 1)
	eq(GameTooltipTextLeft1.font, "Fonts\\SKURRI.TTF", "nothing to restore")
end)

test("every item tooltip is styled, also the comparison tooltips next to a linked item", function()
	login({}, standardTeam("Haplo"))
	for _, n in ipairs({ "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
		showTooltip(_G[n], 1, Enum.TooltipDataType.Item)
		assert(_G[n].NineSlice.hbBorder, n .. " styled")
		eq(_G[n .. "TextLeft1"].font, FIRA, n .. " font")
	end
end)

local function countPaints(tip)
	local ns = tip.NineSlice
	local real = ns.SetCenterColor
	local n = 0
	ns.SetCenterColor = function(self, r, ...)
		if r == 0.06 then n = n + 1 end
		return real(self, r, ...)
	end
	return function() return n end, function() ns.SetCenterColor = real end
end

test("each show paints the background once; new lines from the data are styled too", function()
	login({}, standardTeam("Haplo"))
	local paints, undo = countPaints(GameTooltip)
	showTooltip(GameTooltip, 1)
	eq(paints(), 1, "once, after the game's own style")
	showTooltip(GameTooltip, 1)
	eq(paints(), 2, "once per show")
	GameTooltip.numLines = 3
	for _, fn in ipairs(W.tipPostCalls.ALL or {}) do fn(GameTooltip) end
	eq(paints(), 2, "new lines alone: no background paint")
	eq(GameTooltipTextLeft3.font, FIRA, "the new line is styled")
	undo()
end)

test("a first show the game's background hook never saw still gets the background", function()
	login({}, standardTeam("Haplo"))
	local tip = ItemRefTooltip
	local paints, undo = countPaints(tip)
	tip.numLines, tip.shown = 1, true
	for _, fn in ipairs((tip.hooks or {}).OnShow or {}) do fn(tip) end   -- a plain show
	eq(paints(), 1, "painted on its first show")
	eq(tip.NineSlice.center[1], 0.06, "the kit background")
	for _, fn in ipairs((tip.hooks or {}).OnShow or {}) do fn(tip) end
	eq(paints(), 1, "a second plain show: already ours")
	undo()
end)

-- the linked-item tooltip's close button as the game builds it (ItemRef.xml)
local function closeButton()
	local close = CreateFrame("Button", nil, ItemRefTooltip)
	close.HasAnySecretAspect = function() return false end
	close.GetFrameLevel = function() return 5 end
	close:SetScript("OnClick", function() HideUIPanel(ItemRefTooltip) end)
	ItemRefTooltip.CloseButton = close
	return close
end

test("the linked item's close X wears the kit look; the game's button stays the one clicked", function()
	local close = closeButton()
	local gameClick = close.scripts.OnClick
	local createFrame = CreateFrame
	function CreateFrame(...)
		local f = createFrame(...)
		f.SetAllPoints = function(self, to) self.over = to end
		f.SetFrameLevel = function(self, l) self.lvl = l end
		return f
	end
	login({}, standardTeam("Haplo"))
	CreateFrame = createFrame
	local art = assert(HB.Test.TooltipCloseArt, "art over the X")
	eq(art:GetParent(), ItemRefTooltip, "on the tooltip")
	eq(art.over, close, "over the game's button")
	eq(art.lvl, 6, "just above it")
	eq(art.mouse, nil, "takes no mouse: clicks reach the game's button")
	eq(art.label.text, "x")
	eq(close.alpha, 0, "the red X faded")
	eq(close.scripts.OnClick, gameClick, "the game's click script kept")
	local hidden
	HideUIPanel = function(f) hidden = f end
	close.scripts.OnClick(close)
	eq(hidden, ItemRefTooltip, "its click still closes the tooltip")
	for _, fn in ipairs(close.hooks.OnEnter) do fn(close) end
	eq(art.label.textColor[1], HB.Style.Color("accent"), "hover: accent")
	for _, fn in ipairs(close.hooks.OnLeave) do fn(close) end
	eq(art.label.textColor[1], HB.Style.Color("text"), "and back")
end)

test("a close X HaploBox may not sit on keeps the game's X", function()
	local close = closeButton()
	close.HasAnySecretAspect = function() return true end
	login({}, standardTeam("Haplo"))
	eq(HB.Test.TooltipCloseArt, nil, "secret: no art")
	eq(close.alpha, nil, "the game's X untouched")
end)

test("a refused frame level keeps the game's X", function()
	local close = closeButton()
	close.GetFrameLevel = function() error("refused") end
	login({}, standardTeam("Haplo"))
	eq(HB.Test.TooltipCloseArt, nil, "no art")
	eq(close.alpha, nil, "the game's X untouched")
end)

local function refusing(method)
	local createFrame = CreateFrame
	function CreateFrame(kind, name, parent, ...)
		local f = createFrame(kind, name, parent, ...)
		if parent == ItemRefTooltip then f[method] = function() error("refused") end end
		return f
	end
	return function() CreateFrame = createFrame end
end

test("a refused placement keeps the game's X and the tooltip look", function()
	local close = closeButton()
	local restore = refusing("SetAllPoints")
	login({}, standardTeam("Haplo"))
	restore()
	eq(HB.Test.TooltipCloseArt, nil, "placement refused: no art")
	eq(close.alpha, nil, "the game's X untouched")
	eq(HB.GetModule("tooltips").enabled, true, "the tooltip look still runs")
end)

test("a refused hover hook keeps the game's X and the tooltip look", function()
	local close = closeButton()
	close.HookScript = function() error("refused") end
	login({}, standardTeam("Haplo"))
	eq(HB.Test.TooltipCloseArt, nil, "no art")
	eq(close.alpha, nil, "the game's X untouched")
	eq(HB.GetModule("tooltips").enabled, true, "the tooltip look still runs")
end)

test("tooltips switched off: the game's close X is left alone", function()
	local close = closeButton()
	login({ modules = { tooltips = false } }, standardTeam("Haplo"))
	reloadUI(1)
	eq(HB.Test.TooltipCloseArt, nil, "no art")
	eq(close.alpha, nil, "untouched")
end)
