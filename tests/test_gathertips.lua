-- Gathering tooltips: the skill a herb, an ore vein or a beast needs, in its tooltip.

local HERB, MINE, SKIN = 182, 186, 393

local function setup(opts)
	party("Elya", "Nyra")
	login({ modules = { gathertips = not (opts and opts.off) } }, standardTeam("Haplo"))
end

-- the skill lines this toon has: { [line] = { rank, bonus } }
local function skills(t)
	W.skills = {}
	local names = { [HERB] = "Herbalism", [MINE] = "Mining", [SKIN] = "Skinning" }
	for line, r in pairs(t) do W.skills[line] = { name = names[line], rank = r[1], modifier = r[2] or 0 } end
end

local function hoverObject(name)
	GameTooltip.lines = {}
	local data = { lines = { { leftText = name } } }
	W.primary = data
	GameTooltip.GetPrimaryTooltipData = function() return W.primary end
	showTooltip(GameTooltip, 1, Enum.TooltipDataType.Object, data)
	return GameTooltip.lines[#GameTooltip.lines]
end

-- a unit of this creature type and level under the mouse
local function hoverUnit(typeID, level, player)
	GameTooltip.lines = {}
	GameTooltip.unit = "mouseover"
	W.levels = { mouseover = level }
	UnitCreatureType = function() return typeID == 1 and "Beast" or "Humanoid", typeID end
	UnitIsPlayer = function(u) return u == "mouseover" and player == true end
	local data = {}
	W.primary = data
	GameTooltip.GetPrimaryTooltipData = function() return W.primary end
	showTooltip(GameTooltip, 1, Enum.TooltipDataType.Unit, data)
	return GameTooltip.lines[#GameTooltip.lines]
end

local C = { red = "|cffff1919", orange = "|cffff7f3f", yellow = "|cffffd100", green = "|cff3fbf3f", grey = "|cff7f7f7f" }
local function steps(...)
	local n, out = select("#", ...), {}
	local nums = { ... }
	for i, c in ipairs({ "orange", "yellow", "green", "grey" }) do out[i] = C[c] .. nums[i] .. "|r" end
	assert(n == 4)
	return table.concat(out, " ")
end

test("a herb shows each colour step, its name in the toon's colour at every boundary", function()
	setup()
	local all = steps(150, 175, 215, 250)
	for _, c in ipairs({ { 149, "red" }, { 150, "orange" }, { 174, "orange" }, { 175, "yellow" }, { 214, "yellow" },
		{ 215, "green" }, { 249, "green" }, { 250, "grey" } }) do
		skills({ [HERB] = { c[1] } })
		eq(hoverObject("Liferoot"), C[c[2]] .. "Herbalism|r " .. all, "at " .. c[1])
	end
end)

test("the skill needed alone, and published steps that break the pattern", function()
	setup()
	skills({ [HERB] = { 1 }, [MINE] = { 300 } })
	eq(hoverObject("Dreamfoil"), C.red .. "Herbalism|r " .. steps(270, 290, 340, 370), "Dreamfoil as published")
	eq(hoverObject("Copper Vein"), C.grey .. "Mining|r " .. steps(1, 25, 65, 100), "Copper from 1")
	HB.SetOption("gatherTipShow", "needed")
	eq(hoverObject("Iron Deposit"), C.grey .. "Requires Mining 125|r", "needed alone, in the toon's colour")
end)

test("bonuses open a node; the skill without them decides the colour", function()
	setup()
	skills({ [MINE] = { 120, 10 } })
	eq(hoverObject("Iron Deposit"), C.orange .. "Mining|r " .. steps(125, 150, 190, 225), "a bonus over the need: orange, not red")
	skills({ [MINE] = { 145, 10 } })
	eq(hoverObject("Iron Deposit"), C.orange .. "Mining|r " .. steps(125, 150, 190, 225), "155 with the bonus, 145 without: still orange")
	skills({ [MINE] = { 150, 0 } })
	eq(hoverObject("Iron Deposit"), C.yellow .. "Mining|r " .. steps(125, 150, 190, 225), "150 without bonuses: yellow")
end)

test("no skill is red, an unreadable one leaves the name white; a vein only Classic lists shows its need alone", function()
	setup()
	W.skills = {}
	eq(hoverObject("Tin Vein"), C.red .. "Mining|r " .. steps(65, 90, 130, 165), "not learned: red")
	local secret = {}
	W.skills = { [MINE] = secret }
	W.secrets = { [secret] = true }
	eq(hoverObject("Tin Vein"), "Mining " .. steps(65, 90, 130, 165), "unreadable: no colour of its own")
	W.secrets = nil
	skills({ [MINE] = { 200 } })
	eq(hoverObject("Indurium Mineral Vein"), "Requires Mining 150", "need met, steps unknown: plain")
	skills({ [MINE] = { 100 } })
	eq(hoverObject("Indurium Mineral Vein"), C.red .. "Requires Mining 150|r", "too low: red")
end)

test("beasts: the need from the level, its steps; not on players, other creatures, unknown levels", function()
	setup()
	skills({ [SKIN] = { 160 } })
	eq(hoverUnit(1, 30), C.orange .. "Skinning|r " .. steps(150, 175, 200, 250), "level 30 needs 150")
	eq(hoverUnit(1, 15), C.grey .. "Skinning|r " .. steps(50, 75, 100, 150), "level 15 needs 50")
	eq(hoverUnit(1, 8), C.grey .. "Skinning|r " .. steps(1, 25, 50, 100), "up to 10 needs 1")
	eq(hoverUnit(1, 40), C.red .. "Skinning|r " .. steps(200, 225, 250, 300), "level 40 needs 200")
	eq(hoverUnit(7, 30), nil, "a humanoid: nothing")
	eq(hoverUnit(1, 30, true), nil, "a player: nothing")
	eq(hoverUnit(1, -1), nil, "a hidden level: nothing")
	local secret = {}
	W.secrets = { [secret] = true }
	local function again()
		GameTooltip.lines = {}
		showTooltip(GameTooltip, 1, Enum.TooltipDataType.Unit, W.primary)
		return GameTooltip.lines[1]
	end
	eq(hoverUnit(1, 30) ~= nil, true, "shown before")
	UnitCreatureType = function() return "Beast", secret end
	eq(again(), nil, "a secret creature type: nothing")
	hoverUnit(1, 30)
	W.levels = { mouseover = secret }
	eq(again(), nil, "a secret level: nothing")
	W.levels = nil
	GameTooltip.unit = secret
	eq(again(), nil, "a secret unit: nothing")
	GameTooltip.unit = "mouseover"
	GameTooltip.lines = {}
	showTooltip(GameTooltip, 1, Enum.TooltipDataType.Unit, {})
	eq(GameTooltip.lines[1], nil, "a unit block appended to another tooltip: nothing")
	W.secrets = nil
	UnitCreatureType, UnitIsPlayer = nil, nil
end)

test("each kind switches off; another object, another tooltip's data and the part off add nothing", function()
	setup()
	skills({ [HERB] = { 1 }, [MINE] = { 1 }, [SKIN] = { 1 } })
	HB.SetOption("gatherTipHerbs", false)
	eq(hoverObject("Peacebloom"), nil, "herbs off")
	HB.SetOption("gatherTipOre", false)
	eq(hoverObject("Copper Vein"), nil, "ore off")
	HB.SetOption("gatherTipSkin", false)
	eq(hoverUnit(1, 30), nil, "beasts off")
	HB.SetOption("gatherTipOre", true)
	eq(hoverObject("Mailbox"), nil, "not a node")
	GameTooltip.lines = {}
	W.primary = {}
	showTooltip(GameTooltip, 1, Enum.TooltipDataType.Object, { lines = { { leftText = "Copper Vein" } } })
	eq(GameTooltip.lines[1], nil, "not the tooltip's own data")
	UnitCreatureType, UnitIsPlayer = nil, nil
end)

test("switched off: no line anywhere", function()
	setup({ off = true })
	skills({ [MINE] = { 1 } })
	eq(hoverObject("Copper Vein"), nil, "off")
end)
