-- Gathering tooltips: a herb, an ore vein or a beast shows in its tooltip the skill it
-- needs, alone or with each colour step, in the game's difficulty colours. Herbs and ore
-- are known by their English name (HB.GatherSkills); a beast's need comes from its level.
local HB = HaploBox
local GS = HB.GatherSkills

local M = HB.NewModule("gathertips", {
	title = "Gathering tooltips",
	help = "Herbs, ore and beasts show the Herbalism, Mining or Skinning skill they need in their tooltip, coloured by your own skill. English herb and ore names only.",
	default = false,
	home = "trainers",
	defaults = { gatherTipShow = "steps", gatherTipHerbs = true, gatherTipOre = true, gatherTipSkin = true },
	options = { nodes = {
		{ "gatherTipShow", "cycle", "Show", choices = { "steps", "needed" },
			text = { steps = "Each colour step", needed = "The skill needed" },
			help = "Each step: red below the first number, then orange, yellow, green and grey from each number on. The name is in your own colour." },
		{ "gatherTipHerbs", "toggle", "Herbs" },
		{ "gatherTipOre", "toggle", "Ore" },
		{ "gatherTipSkin", "toggle", "Beasts (Skinning)" },
	} },
})

local SKINNING, BEAST = 393, 1   -- the Skinning skill line; UnitCreatureType's id for a beast
local KIND = { h = { "gatherTipHerbs", "Herbalism", GS.LINE.h }, o = { "gatherTipOre", "Mining", GS.LINE.o },
	s = { "gatherTipSkin", "Skinning", SKINNING } }
local STEP = { "verydifficult", "difficult", "standard", "trivial" }   -- each step's colour, from its number on

-- Skinning needs 1 up to level 10, (level - 10) x 10 up to 20, level x 5 above; the steps
-- come 25, 50 and 100 after it (counted from 0 when it is 1)
local function skinSteps(level)
	local need = level <= 10 and 1 or level <= 20 and (level - 10) * 10 or level * 5
	local from = need == 1 and 0 or need
	return { need, from + 25, from + 50, from + 100 }
end

local function paint(key, text)
	if not key then return text end
	local c = QuestDifficultyColors[key]   -- blizzard: node-skill
	return HB.Style.ColorText(c.r, c.g, c.b, text)
end

-- This toon's colour: red while its skill with bonuses is below the need; else the step
-- its skill without bonuses reached, which decides the chance of a point. nil when the
-- skill cannot be read, or when only the need is known and it is met.
local function ownColour(steps, effective, base)
	if not effective then return nil end
	if effective < steps[1] then return "impossible" end
	if #steps < 4 then return nil end
	local key = STEP[1]
	for i = 2, 4 do if base >= steps[i] then key = STEP[i] end end
	return key
end

local function text(kind, steps)
	local k = KIND[kind]
	local effective, name, base = HB.SkillRank(k[3])
	name = name or k[2]
	local own = ownColour(steps, effective, base)
	if HB.db.gatherTipShow == "needed" or #steps < 4 then
		return paint(own, "Requires " .. name .. " " .. steps[1])
	end
	local parts = { paint(own, name) }
	for i = 1, 4 do parts[i + 1] = paint(STEP[i], tostring(steps[i])) end
	return table.concat(parts, " ")
end

-- the data the game tooltip is about, not a block appended to it; nil otherwise
local function primaryData(tip, data)
	if not (M.enabled and tip == GameTooltip) then return nil end
	data = HB.Readable(data, "table")
	local primary = HB.Readable(HB.Call(tip.GetPrimaryTooltipData, tip), "table")
	return data and data == primary and data or nil
end

local function onObject(tip, data)
	data = primaryData(tip, data)
	if not data then return end
	local lines = HB.ReadField(data, "lines", "table")
	local title = lines and HB.ReadField(lines[1], "leftText", "string")
	local node = title and GS.NODES[title]
	if node and HB.db[KIND[node.kind][1]] then tip:AddLine(text(node.kind, node), 1, 1, 1) end
end

local function onUnit(tip, data)
	if not (HB.db.gatherTipSkin and primaryData(tip, data) and tip.GetUnit) then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	unit = ok and HB.Readable(unit, "string")
	if not unit or HB.Read("boolean", UnitIsPlayer, unit) ~= false then return end
	local okType, _, typeID = pcall(UnitCreatureType, unit)   -- blizzard: node-skill
	if not okType or HB.secret(typeID) or typeID ~= BEAST then return end
	local level = HB.Read("number", UnitLevel, unit)
	if level and level > 0 then tip:AddLine(text("s", skinSteps(level)), 1, 1, 1) end
end

function M:OnEnable()
	local types = Enum and Enum.TooltipDataType
	if not (types and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
	if types.Object then TooltipDataProcessor.AddTooltipPostCall(types.Object, onObject) end
	if types.Unit then TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnit) end
end
