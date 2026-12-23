-- Herbs and ore veins by their English name: the kind ("h" herb, "o" ore) and the skill
-- steps WoW Forever gives them, in order the skill needed (orange from there), yellow,
-- green and grey. A vein no Forever list gives steps for has the skill needed alone.
local HB = HaploBox

local NODES = {}
HB.GatherSkills = {
	LINE = { h = 182, o = 186 },   -- the Herbalism and Mining skill lines
	SKINNING = 393,                -- the Skinning skill line
	NODES = NODES,
}

-- The skill steps of a beast of a level, in the same order. Skinning needs 1 up to level 10,
-- (level - 10) x 10 up to 20, level x 5 above; the steps come 25, 50 and 100 after it (counted
-- from 0 when it is 1).
function HB.GatherSkills.SkinSteps(level)
	local need = level <= 10 and 1 or level <= 20 and (level - 10) * 10 or level * 5
	local from = need == 1 and 0 or need
	return { need, from + 25, from + 50, from + 100 }
end

-- the highest beast level a Skinning skill takes
function HB.GatherSkills.SkinLevel(skill)
	return skill < 100 and 10 + math.floor(skill / 10) or math.floor(skill / 5)
end

local function add(kind, rows)
	for _, r in ipairs(rows) do NODES[r[1]] = { kind = kind, select(2, unpack(r)) } end
end

add("h", {
	{ "Peacebloom", 1, 25, 65, 100 }, { "Silverleaf", 1, 25, 65, 100 }, { "Earthroot", 15, 40, 80, 115 },
	{ "Mageroyal", 50, 75, 115, 150 }, { "Briarthorn", 70, 95, 135, 170 }, { "Stranglekelp", 85, 110, 150, 185 },
	{ "Bruiseweed", 100, 125, 165, 200 }, { "Wild Steelbloom", 115, 140, 180, 215 }, { "Grave Moss", 120, 145, 185, 220 },
	{ "Kingsblood", 125, 150, 190, 225 }, { "Liferoot", 150, 175, 215, 250 }, { "Fadeleaf", 160, 185, 225, 260 },
	{ "Goldthorn", 170, 195, 235, 270 }, { "Khadgar's Whisker", 185, 210, 250, 285 }, { "Wintersbite", 195, 220, 260, 295 },
	{ "Firebloom", 205, 230, 270, 305 }, { "Purple Lotus", 210, 235, 275, 310 }, { "Arthas' Tears", 220, 245, 285, 320 },
	{ "Sungrass", 230, 255, 295, 330 }, { "Blindweed", 235, 260, 300, 335 }, { "Ghost Mushroom", 245, 270, 310, 345 },
	{ "Gromsblood", 250, 275, 315, 350 }, { "Golden Sansam", 260, 285, 325, 360 }, { "Dreamfoil", 270, 290, 340, 370 },
	{ "Mountain Silversage", 280, 305, 345, 380 }, { "Plaguebloom", 285, 310, 350, 385 }, { "Icecap", 290, 315, 355, 390 },
	{ "Black Lotus", 300, 325, 365, 400 }, { "Marefoil", 300, 325, 365, 400 }, { "Demonsage", 300, 325, 365, 400 },
})
-- the steps past what Forever's lists give (Truesilver and Dark Iron grey, the thorium
-- veins' later steps) follow its pattern: +25, +65, +100
add("o", {
	{ "Copper Vein", 1, 25, 65, 100 }, { "Poor Copper Vein", 1, 25, 65, 100 }, { "Large Chunk of Amber", 1, 25, 65, 100 },
	{ "Tin Vein", 65, 90, 130, 165 }, { "Silver Vein", 75, 100, 140, 175 }, { "Iron Deposit", 125, 150, 190, 225 },
	{ "Gold Vein", 155, 180, 220, 255 }, { "Mithril Deposit", 175, 200, 240, 275 },
	{ "Truesilver Deposit", 230, 255, 295, 330 }, { "Dark Iron Deposit", 230, 255, 295, 330 },
	{ "Small Thorium Vein", 245, 270, 310, 345 }, { "Rich Thorium Vein", 275, 300, 340, 375 },
	{ "Heavy Thorium Vein", 300, 325, 365, 400 },
	{ "Incendicite Mineral Vein", 65 }, { "Ooze Covered Silver Vein", 75 }, { "Lesser Bloodstone Deposit", 75 },
	{ "Ooze Covered Iron Deposit", 125 }, { "Indurium Mineral Vein", 150 }, { "Ooze Covered Gold Vein", 155 },
	{ "Ooze Covered Mithril Deposit", 175 }, { "Ooze Covered Truesilver Deposit", 230 },
	{ "Ooze Covered Thorium Vein", 245 }, { "Ooze Covered Rich Thorium Vein", 275 },
})
